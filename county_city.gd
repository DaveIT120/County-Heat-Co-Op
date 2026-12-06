extends Node3D

const Building := preload("res://county_building.gd")
const CENTRES := [Vector2.ZERO, Vector2(-1040,-150), Vector2(970,210), Vector2(510,-620), Vector2(-400,920), Vector2(-810,410)]
const LANDMARKS := [
	["cafe","jeweler","bank","police","fuel","cafe"],
	["fuel","garage","cafe"], ["police","fuel","market"],
	["market","cafe","jeweler"], ["fuel","garage"], ["cafe","market"]
]
const SIZE := {"house": Vector2(10,9), "villa": Vector2(17,12), "cafe": Vector2(13,10),
	"jeweler": Vector2(14,11), "bank": Vector2(21,15), "police": Vector2(33,22),
	"fuel": Vector2(15,9), "garage": Vector2(16,12), "market": Vector2(18,12),
	"apartment": Vector2(17,19), "office": Vector2(20,23), "terrace": Vector2(14,14)}
var occupied: Array[Rect2] = []
var multilevel_buildings: Array[Node3D] = []
var residential_towers: Array[Vector2] = []
var office_towers := 0
var room_timer := 0.0


func build(land, roads) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92315
	_reserve_parking(roads)
	for target: Vector2 in [Vector2(-410,-185),Vector2(12,75),Vector2(425,195)]:
		_district_frontage(roads,target,"police")
	for target: Vector2 in [Vector2(-460,220),Vector2(125,-330),Vector2(435,-100)]:
		_district_frontage(roads,target,"apartment",34 + int(absf(target.x))%11)
	for target: Vector2 in [Vector2(-315,155),Vector2(345,-190)]:
		_district_frontage(roads,target,"market")
	_build_high_street(roads)
	for district in CENTRES.size():
		var centre: Vector2 = CENTRES[district]
		var nearby: Array[Dictionary] = []
		for frontage in roads.frontages:
			if frontage.urban:
				continue
			if centre.distance_to(frontage.point) < (385.0 if district == 0 else 205.0):
				nearby.append(frontage)
		nearby.sort_custom(func(a,b): return centre.distance_squared_to(a.point) < centre.distance_squared_to(b.point))
		var count := 0
		for frontage in nearby:
			for side in [-1, 1]:
				var kind := "villa" if rng.randf() < 0.22 else "house"
				if count % 3 == 0 and count / 3 < LANDMARKS[district].size():
					kind = LANDMARKS[district][count / 3]
				var size_xz: Vector2 = SIZE[kind]
				var apron := 13.0 if kind == "fuel" else rng.randf_range(3.0, 7.0)
				var outward: Vector2 = frontage.normal * side
				var center: Vector2 = frontage.point + outward * (frontage.radius + 9.0 + size_xz.x * 0.5 + apron + size_xz.y / 2)
				var face := -outward
				var side_axis := face.orthogonal()
				var half := (side_axis.abs() * (size_xz.x + 2.0) + face.abs() * (size_xz.y + apron + 1.0)) * 0.5
				var lot := Rect2(center + face * apron * 0.5 - half, half * 2).grow(2.0)
				var garage_side := 0
				if kind in ["house","villa"]:
					var right := Vector2(face.y,-face.x)
					for side_sign in [1,-1]:
						var extension := right*5.2*float(side_sign)
						var combined := lot.merge(Rect2(lot.position+extension,lot.size))
						if _available(combined,roads):
							garage_side = side_sign
							lot = combined
							break
				if not _available(lot, roads):
					continue
				var y: float = land._ground_y(center.x, center.y)
				var flat := true
				for corner in [lot.position, lot.end, Vector2(lot.end.x,lot.position.y), Vector2(lot.position.x,lot.end.y)]:
					if absf(land._ground_y(corner.x, corner.y) - y) > 0.13:
						flat = false
				if not flat:
					continue
				var building := Building.new()
				building.name = "%s_%d_%03d" % [kind, district, count]
				building.position = Vector3(center.x, y, center.y)
				building.rotation.y = atan2(face.x, face.y)
				add_child(building)
				building.garage_side = garage_side
				building.build(kind, size_xz, rng.randi_range(0, 999), apron)
				occupied.append(lot)
				roads.atlas.fill_rect(Rect2i(lot.position.floor() + Vector2.ONE * roads.HALF, lot.size.ceil()), Color.BLUE)
				count += 1
	_build_blocks(roads,rng)
	for building in get_children():
		if building.storeys > 0:
			multilevel_buildings.append(building)
	_fill_public_spaces(roads)


func _district_frontage(roads,target: Vector2,kind: String,levels := 0) -> void:
	var streets: Array = roads.frontages.filter(func(f): return f.urban)
	streets.sort_custom(func(a,b): return target.distance_squared_to(a.point) < target.distance_squared_to(b.point))
	var dims: Vector2 = SIZE[kind]
	for street in streets:
		for side in [-1,1]:
			var face: Vector2 = street.normal*side
			var center: Vector2 = street.point-face*(street.radius+13+dims.y/2)
			var extent := face.abs()*(dims.y/2+3) + face.orthogonal().abs()*(dims.x/2+1)
			var lot := Rect2(center-extent,2*extent)
			if roads.CITY_BOUNDS.encloses(lot) and _available(lot,roads):
				_place(kind,center,face,dims,int(absf(target.x)),lot,roads,levels)
				return


func _reserve_parking(roads) -> void:
	for target: Vector2 in [Vector2(-320,-190),Vector2(220,95),Vector2(-170,290)]:
		var candidates: Array = roads.frontages.filter(func(f): return f.urban)
		candidates.sort_custom(func(a,b): return target.distance_squared_to(a.point) < target.distance_squared_to(b.point))
		var placed := false
		for street in candidates:
			for side in [-1,1]:
				var face: Vector2 = street.normal * side
				var center: Vector2 = street.point-face*(street.radius+29)
				var extent := face.abs()*19 + face.orthogonal().abs()*22
				var lot := Rect2(center-extent,extent*2).grow(2)
				if not _available(lot,roads):
					continue
				var garage := preload("res://city_parking.gd").new()
				garage.name = "Parking%d" % (occupied.size()+1)
				garage.position = Vector3(center.x,0,center.y)
				garage.rotation.y = atan2(face.x,face.y)
				add_child(garage)
				garage.build_garage(occupied.size()+1)
				occupied.append(lot)
				roads.public_lots.append(lot)
				placed = true
				break
			if placed:
				break


func _fill_public_spaces(roads) -> void:
	var amenities := preload("res://city_public_spaces.gd").new()
	var serial := 0
	# Search block interiors as well as the less crowded edges of each district.
	var offsets: Array[Vector2] = []
	for dz in range(-440,441,8):
		for dx in range(-440,441,8):
			offsets.append(Vector2(dx,dz))
	offsets.sort_custom(func(a,b): return a.length_squared() < b.length_squared())
	for z in range(-360,400,180):
		for x in range(-540,600,180):
			for offset in offsets:
				var centre := Vector2(x,z) + offset
				var lot := Rect2(centre-Vector2(18,13),Vector2(36,26))
				if not roads.CITY_BOUNDS.encloses(lot) or not _available(lot,roads):
					continue
				var site_overlap := false
				for site: Rect2 in roads.SITES.values():
					if site.intersects(lot):
						site_overlap = true
				if site_overlap:
					continue
				amenities.build(self,centre,serial)
				occupied.append(lot)
				roads.public_lots.append(lot)
				serial += 1
				break


func _physics_process(delta: float) -> void:
	room_timer -= delta
	if room_timer > 0:
		return
	room_timer = 0.25
	var visitors := PackedVector3Array()
	for player in get_node("../../Players").get_children():
		visitors.append(player.global_position)
	for building in multilevel_buildings:
		building.update_rooms(visitors)


func _build_high_street(roads) -> void:
	# Frontages on the original trunk road continue through the spawn neighborhood.
	# Read its actual centreline between junctions so the façades follow the bend.
	var uses := ["office","cafe","apartment","bank","terrace","jeweler","market"]
	for n in range(-14, 10):
		var z := float(n * 23)
		var closest := INF
		var street: Dictionary
		for candidate in roads.frontages:
			if candidate.urban or candidate.radius != 9 or absf(candidate.point.x) > 160:
				continue
			var distance := absf(candidate.point.y - z)
			if distance < closest:
				closest = distance
				street = candidate
		if closest > 25:
			continue
		var normal: Vector2 = street.normal
		var tangent := normal.orthogonal()
		if absf(tangent.y) < 0.6:
			continue
		var edge: Vector2 = street.point + tangent * ((z - street.point.y)/tangent.y)
		for side in [-1,1]:
			var face: Vector2 = normal * side
			var kind: String = uses[posmod(n + side*2, uses.size())]
			var dims: Vector2 = SIZE[kind]
			var center := edge - face*(17 + dims.y/2)
			var half := (face.orthogonal().abs()*(dims.x+1.5) + face.abs()*(dims.y+4.0))*0.5
			var lot := Rect2(center+face*1.5-half, half*2)
			_place_frontage(kind,center,face,dims,absi(43*n + 17*side),lot,roads)


func _place(kind: String, pos: Vector2, facing: Vector2, size_xz: Vector2, variation: int, lot: Rect2, roads, levels := 0) -> void:
	var building := Building.new()
	if levels > 0:
		building.tower_levels = levels
	elif kind == "office" and office_towers < 4:
		building.tower_levels = 30 + variation%13
		office_towers += 1
	elif kind == "apartment" and pos.length() < 350 and residential_towers.size() < 2:
		if residential_towers.all(func(other): return pos.distance_squared_to(other) > 160*160):
			building.tower_levels = 32 + residential_towers.size()*5
			residential_towers.append(pos)
	building.name = "%s_%04d" % [kind, occupied.size()]
	building.position = Vector3(pos.x,0,pos.y)
	building.rotation.y = atan2(facing.x,facing.y)
	add_child(building)
	building.build(kind,size_xz,variation,3.0)
	occupied.append(lot)
	roads.atlas.fill_rect(Rect2i(lot.position.floor()+Vector2.ONE*roads.HALF,lot.size.ceil()),Color.BLUE)


func _build_blocks(roads, rng: RandomNumberGenerator) -> void:
	for frontage in roads.frontages:
		if not frontage.urban:
			continue
		for side in [-1,1]:
			var facing: Vector2 = frontage.normal * side
			var p: Vector2 = frontage.point
			var kind := "apartment"
			var roll := rng.randf()
			if p.abs().x < 270 and p.abs().y < 230:
				kind = "office" if roll < 0.50 else "apartment"
			elif p.x < -290 or p.y > 270:
				kind = "terrace" if roll < 0.72 else "apartment"
			if roll > 0.88:
				kind = ["cafe","market","garage"][rng.randi_range(0,2)]
			var size_xz: Vector2 = SIZE[kind]
			var apron := 3.0
			var pos := p - facing * (float(frontage.radius) + 8.5 + size_xz.y/2)
			var half := (facing.orthogonal().abs() * (size_xz.x+1.5) + facing.abs() * (size_xz.y+apron+1)) * 0.5
			var lot := Rect2(pos + facing * apron/2 - half, 2*half)
			_place_frontage(kind,pos,facing,size_xz,rng.randi_range(0,999),lot,roads)


func _place_frontage(kind: String, center: Vector2, facing: Vector2, dims: Vector2, variation: int, lot: Rect2, roads) -> void:
	# A curved sidewalk can clip the corner of the parcel at its nominal setback.
	# Try the nearest clear position on the same frontage before dropping the building.
	for setback in range(0,17,2):
		var offset := -facing * setback
		var candidate := Rect2(lot.position + offset, lot.size)
		if _available(candidate,roads):
			_place(kind,center + offset,facing,dims,variation,candidate,roads)
			return


func _available(lot: Rect2, roads) -> bool:
	if lot.intersects(Rect2(-10,-5,22,22)):
		return false
	var field := preload("res://field_site.gd")
	if lot.intersects(Rect2(field.RANGE_CENTER - field.RANGE_SIZE / 2, field.RANGE_SIZE).grow(5)):
		return false
	for span: Rect2 in roads.SPANS:
		if lot.intersects(span.grow(5)):
			return false
	for other in occupied:
		if lot.intersects(other.grow(2)):
			return false
	# Check the entire parcel against the asphalt, including curved junctions.
	for z in range(floori(lot.position.y)-1, ceili(lot.end.y)+2, 2):
		for x in range(floori(lot.position.x)-1, ceili(lot.end.x)+2, 2):
			var surface: Color = roads.atlas.get_pixel(x + roads.HALF, z + roads.HALF)
			if surface.r > 0.5 or surface.g > 0.4:
				return false
	return true
