extends Node3D

const Building := preload("res://county_building.gd")
const CENTRES := [Vector2.ZERO, Vector2(-1040,-150), Vector2(970,210), Vector2(510,-620), Vector2(-400,920), Vector2(-810,410)]
const LANDMARKS := [
	["cafe","jeweler","bank","police","fuel","cafe"],
	["fuel","garage","cafe"], ["police","fuel","market"],
	["market","cafe","jeweler"], ["fuel","garage"], ["cafe","market"]
]
const SIZE := {"house": Vector2(10,9), "villa": Vector2(17,12), "cafe": Vector2(13,10),
	"jeweler": Vector2(14,11), "bank": Vector2(21,15), "police": Vector2(20,14),
	"fuel": Vector2(15,9), "garage": Vector2(16,12), "market": Vector2(18,12)}
var occupied: Array[Rect2] = []


func build(land, roads) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92315
	for district in CENTRES.size():
		var centre: Vector2 = CENTRES[district]
		var nearby: Array[Dictionary] = []
		for frontage in roads.frontages:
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
				building.build(kind, size_xz, rng.randi_range(0, 999), apron)
				occupied.append(lot)
				roads.atlas.fill_rect(Rect2i(lot.position.floor() + Vector2.ONE * roads.HALF, lot.size.ceil()), Color.BLUE)
				count += 1


func _available(lot: Rect2, roads) -> bool:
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
			if roads.atlas.get_pixel(x + roads.HALF, z + roads.HALF).r > 0.5:
				return false
	return true
