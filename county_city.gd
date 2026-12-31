extends Node3D

const Building := preload("res://county_building.gd")
const FIREHOUSES := ["garage_0418","garage_0204","garage_0293"]
## Wohnhäuser, an deren Stelle eine Tankstelle steht: je drei in beiden Städten an großen Straßen. Die Nummer bleibt.
const STATIONS := ["apartment_0235","apartment_0197","apartment_0343","apartment_0641","apartment_0653","apartment_0631"]
const START_CAFE := Vector2(-27,8)
const START_COURT := Rect2(-57,-6,22,25)
const CENTRES := [Vector2.ZERO, Vector2(-1040,-150), Vector2(970,210), Vector2(510,-620), Vector2(-400,920), Vector2(-810,410)]
const LANDMARKS := [
	["cafe","jeweler","bank","police","fuel","cafe"],
	["fuel","garage","cafe"], ["police","fuel","market"],
	["market","cafe","jeweler"], ["fuel","garage"], ["cafe","market"]
]
const SIZE := {"house": Vector2(16,14), "villa": Vector2(21,17), "cafe": Vector2(13,10),
	"jeweler": Vector2(14,11), "bank": Vector2(21,15), "police": Vector2(33,22),
	"casino": Vector2(44,34), "guns": Vector2(16,12), "clothing": Vector2(16,12), "hospital": Vector2(20,15), "fuel": Vector2(15,9), "garage": Vector2(22,17), "dealer": Vector2(27,21), "market": Vector2(18,12),
	"apartment": Vector2(23,21), "office": Vector2(27,24), "hotel": Vector2(29,25), "terrace": Vector2(18,16)}
var occupied: Array[Rect2] = []
var multilevel_buildings: Array[Node3D] = []
var office_towers := 0
var room_timer := 0.0
var buildings: Array[Node3D] = []
var residences: Array[Node3D] = []
var estate_listings := {}
var _house_count := 0
var _next_render_check := 0.0
var _last_render_center := Vector2.INF
var _crowd_render := false
const PROPERTY_CELL := 44.0
var _garage_cells := {}
var _property_cells := {}


func build(land, roads) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92315
	_place("cafe",START_CAFE,Vector2.DOWN,SIZE.cafe,386,Rect2(-34,1,14,16),roads)
	# Krankenhaus auf dem früheren Startplatz (county_hospital.gd), davor die Rettungswagen.
	_place("hospital",Vector2(-46,2),Vector2.DOWN,SIZE.hospital,511,START_COURT,roads)
	roads.public_lots.append(START_COURT)
	var helipads: Rect2 = preload("res://field_site.gd").HOSPITAL_YARD
	occupied.append(helipads)
	roads.public_lots.append(helipads)
	_reserve_parking(roads)
	# Lawn between the central viaduct and the next east-side intersection.
	var bridge_lawn := Rect2(87,-17,38,31)
	occupied.append(bridge_lawn)
	occupied.append(preload("res://county_station.gd").SITE)
	occupied.append(preload("res://county_station.gd").PLAZA)
	occupied.append(preload("res://county_station.gd").NORTH_PLAZA)
	occupied.append(preload("res://county_station.gd").UPPER)
	roads.public_lots.append(bridge_lawn)
	_reserve_parking_lots(roads)
	_district_frontage(roads,Vector2(-245,-135),"casino")
	_district_frontage(roads,Vector2(-100,55),"guns")
	for target: Vector2 in [Vector2(-410,-185),Vector2(12,75),Vector2(425,195)]:
		_district_frontage(roads,target,"police")
	for target: Vector2 in [Vector2(-460,220),Vector2(125,-330),Vector2(435,-100)]:
		_district_frontage(roads,target,"hotel" if target.x != 125 else "office",34 + int(absf(target.x))%11)
	for target: Vector2 in [Vector2(-315,155),Vector2(345,-190)]:
		_district_frontage(roads,target,"market")
	for target: Vector2 in [Vector2(-315,-100),Vector2(350,145)]:
		_district_frontage(roads,target,"dealer")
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
				var placement := _rural_parcel(center,lot,face,kind,roads,land)
				if placement.is_empty():
					continue
				center = placement.center
				lot = placement.lot
				var garage_side: int = placement.garage
				var y: float = placement.y
				var building := Building.new()
				building.name = "%s_%d_%03d" % [kind, district, count]
				building.position = Vector3(center.x, y, center.y)
				building.rotation.y = atan2(face.x, face.y)
				add_child(building)
				building.garage_side = garage_side
				building.build(kind, size_xz, rng.randi_range(0, 999), apron)
				_register(building,kind)
				occupied.append(lot)
				roads.atlas.fill_rect(Rect2i(lot.position.floor() + Vector2.ONE * roads.HALF, lot.size.ceil()), Color.BLUE)
				count += 1
	_build_stashes(roads,land)
	_build_blocks(roads,rng)
	_find_mod_garage(roads)
	# Erst jetzt, damit sich an keinem anderen Haus Platz oder Name ändert (Spielstände).
	_district_frontage(roads,Vector2(-60,40),"clothing")
	_list_estates()
	for building in get_children():
		if building.storeys > 0:
			multilevel_buildings.append(building)
		if building.parking_ramp.has_area():
			_index_garage(building)
	_fill_public_spaces(roads)
	preload("res://city_public_spaces.gd").new().bridge_park(self,bridge_lawn.get_center())
	# Parks, Plätze und Sportfelder bestehen aus rund 1000 festen Einzelteilen.
	preload("res://static_merge.gd").plain(self)
	preload("res://static_merge.gd").merge(self)
	_build_old_town(roads)


## Alles, was zwischen Straße und Häusern frei war: dichte Häuser und Gassen (city_infill.gd). Ein paar davon sind
## ganz normale begehbare Wohnhäuser. Ganz am Schluss, damit sich sonst kein Haus und kein Name ändert.
var infill: Node3D


func _build_old_town(roads) -> void:
	infill = preload("res://city_infill.gd").new()
	infill.prepare(roads)
	for home in infill.homes:
		var building := Building.new()
		building.name = "apartment_old_%02d" % infill.homes.find(home)
		building.position = Vector3(float(home[0]),0,float(home[1]))
		building.rotation.y = float(home[2])
		add_child(building)
		building.build("apartment",Vector2(18,16),int(home[3]),3.0)
		_register(building,"apartment")
		if building.storeys>0:
			multilevel_buildings.append(building)
	add_child(infill)
	infill.build()


## Kurogane: Läden, Türme und Wohnhäuser an den Straßen; alles dazwischen füllt kurogane.gd.
var kuro: Node3D
var _styled := ""
const KURO_PLAN := [["police",-820,790],["police",70,1450],["bank",-250,1165],["jeweler",-150,1250],["jeweler",-640,1240],
	["market",-560,1120],["market",-60,1000],["market",-830,1390],["market",110,1200],["cafe",-330,1230],["cafe",-200,1080],["cafe",-700,900],["cafe",40,860],["cafe",-420,1420],
	["garage",-880,1220],["garage",140,1000],["dealer",-640,1450],["fuel",-60,760]]
const SUBURB_PLAN := [["market",-800,-100],["cafe",-740,-40],["garage",-850,20],["market",300,-600],["cafe",250,-560],["market",800,-240],["cafe",770,-330],["fuel",830,-180],
	["market",760,360],["cafe",700,480],["garage",840,470],["market",240,560],["cafe",-20,560]]
const KURO_TOWERS := [["hotel",-210,1240,18],["office",-330,1120,31],["office",-90,1170,24],["office",-280,1330,20],["office",-560,1230,16],["office",20,1090,14]]


func build_kurogane(roads) -> void:
	_styled = "japan"
	kuro = preload("res://kurogane.gd").new()
	kuro.name = "Kurogane"
	occupied.append_array(kuro.PLACES)
	for rail in roads.KURO_RAILS:
		var length: float = rail[0].distance_to(rail[1])
		for step in range(0,ceili(length),8):
			var at: Vector2 = rail[0].move_toward(rail[1],step)
			if roads.in_city(at,60.0):
				# Am Bahnsteig samt Treppe mehr Platz.
				occupied.append(Rect2(at-Vector2.ONE*7.0,Vector2(20.0 if at.x>0.0 and at.y>850.0 and at.y<1056.0 else 14.0,14)))
	for place: Rect2 in kuro.PLACES:
		roads.public_lots.append(place)
		roads.atlas.fill_rect(Rect2i(place.position.floor()+Vector2.ONE*roads.HALF,place.size.ceil()),Color.BLUE)
	_parking_spots(roads,[Vector2(-610,830),Vector2(-160,1380),Vector2(-760,1290),Vector2(90,930)],1,7)
	for entry in KURO_TOWERS:
		_district_frontage(roads,Vector2(entry[1],entry[2]),entry[0],entry[3],1)
	for entry in KURO_PLAN:
		_district_frontage(roads,Vector2(entry[1],entry[2]),entry[0],0,1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7781
	for column in 7:
		for row in 5:
			_district_frontage(roads,Vector2(-1040+column*185+rng.randf_range(-40,40),760+row*195+rng.randf_range(-40,40)),"apartment",0,1)
	# Vororte von County Heat: Läden, Tankstellen und Mietshäuser an den neuen Straßen.
	_styled = "vorort"
	for entry in SUBURB_PLAN:
		_district_frontage(roads,Vector2(entry[1],entry[2]),entry[0],0,2)
	for street in roads.plan.county.streets:
		for spot in street.points:
			_district_frontage(roads,Vector2(float(spot[0])+rng.randf_range(-30,30),float(spot[1])+rng.randf_range(-30,30)),"apartment",0,2)
	for building in buildings:
		if building.get_meta("style","")!="":
			if building.storeys>0:
				multilevel_buildings.append(building)
			if building.parking_ramp.has_area():
				_index_garage(building)
	infill.free_forecourts(buildings.filter(func(building): return building.has_meta("forecourt")))
	infill.stamp(roads,infill.KURO_PART)
	add_child(kuro)
	kuro.build(self,roads)


func _list_estates() -> void:
	for stash in stash_sites:
		estate_listings[String(stash.name)] = stash
	var quotas := {"house":5,"terrace":3,"villa":4}
	for kind in quotas:
		var candidates := residences.filter(func(home):
			return home.get_meta("kind","") == kind and not home.get_meta("underground_bar",false))
		candidates.sort_custom(func(a,b):
			if a.global_position.x == b.global_position.x:
				return String(a.name) < String(b.name)
			return a.global_position.x < b.global_position.x)
		var count := mini(quotas[kind],candidates.size())
		for index in count:
			var home: Node3D = candidates[floori((index + 0.5) * candidates.size() / count)]
			estate_listings[String(home.name)] = home


func _rural_parcel(center: Vector2,lot: Rect2,face: Vector2,kind: String,roads,land) -> Dictionary:
	for setback in [0.0,6.0,12.0,20.0]:
		for lateral in [0.0,-5.0,5.0]:
			var shift: Vector2 = -face*setback+face.orthogonal()*lateral
			var at := center+shift
			var candidate := Rect2(lot.position+shift,lot.size)
			var garage_side := 0
			if kind in ["house","villa"]:
				candidate = candidate.merge(Rect2(candidate.position-face*6.2,candidate.size))
				if _house_count % 10 != 9:
					garage_side = _garage_side(candidate,face,roads)
					if garage_side==0:
						continue
					var extension := Vector2(face.y,-face.x)*5.2*garage_side
					candidate = candidate.merge(Rect2(candidate.position+extension,candidate.size))
			if not _available(candidate,roads):
				continue
			var y: float = land._ground_y(at.x,at.y)
			var flat := true
			for corner in [candidate.position,candidate.end,Vector2(candidate.end.x,candidate.position.y),Vector2(candidate.position.x,candidate.end.y)]:
				if absf(land._ground_y(corner.x,corner.y)-y)>0.13:
					flat = false
					break
			if flat:
				return {"center":at,"lot":candidate,"garage":garage_side,"y":y}
	return {}


func _district_frontage(roads,target: Vector2,kind: String,levels := 0,city := 0) -> bool:
	var streets: Array = roads.frontages.filter(func(f): return f.urban and int(f.get("city",0))==city)
	var order := []
	for i in streets.size():
		order.append([target.distance_squared_to(streets[i].point),i])
	order.sort()
	var dims: Vector2 = SIZE[kind]
	for entry in order:
		var street: Dictionary = streets[entry[1]]
		for side in [-1,1]:
			var face: Vector2 = street.normal*side
			var center: Vector2 = street.point-face*(street.radius+13+dims.y/2)
			var extent := face.abs()*(dims.y/2+3) + face.orthogonal().abs()*(dims.x/2+1)
			var lot := Rect2(center-extent,2*extent)
			if roads.town_holds(city,lot) and _available(lot,roads):
				_place(kind,center,face,dims,int(absf(target.x)),lot,roads,levels)
				return true
	return false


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
				var driveway_center := center+face*23.0
				var driveway_extent := face.abs()*4.0+face.orthogonal().abs()*5.0
				var driveway := Rect2(driveway_center-driveway_extent,driveway_extent*2.0)
				if roads.bus_bays.values().any(func(bay): return driveway.intersects(bay.bounds.grow(0.35))):
					continue
				var garage := preload("res://city_parking.gd").new()
				garage.name = "Parking%d" % (occupied.size()+1)
				garage.position = Vector3(center.x,0,center.y)
				garage.rotation.y = atan2(face.x,face.y)
				add_child(garage)
				garage.build_garage(occupied.size()+1)
				_register(garage,"parking")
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


func _reserve_parking_lots(roads) -> void:
	_parking_spots(roads,[Vector2(-440,-90),Vector2(-300,140),Vector2(350,-170),Vector2(490,120),Vector2(-180,-300),Vector2(140,310),Vector2(12,104)],0,0)


func _parking_spots(roads,targets: Array,city: int,first: int) -> void:
	for index in targets.size():
		var target: Vector2 = targets[index]
		var candidates: Array = roads.frontages.filter(func(f): return f.urban and int(f.get("city",0))==city)
		candidates.sort_custom(func(a,b): return target.distance_squared_to(a.point) < target.distance_squared_to(b.point))
		var placed := false
		for street in candidates:
			for side in [-1,1]:
				var facing: Vector2 = street.normal*side
				var center: Vector2 = street.point-facing*(street.radius+19.5)
				var half := facing.abs()*12.1+facing.orthogonal().abs()*13.8
				var lot := Rect2(center+facing*0.8-half,2.0*half)
				if not _available(lot,roads):
					continue
				var parking := preload("res://city_parking_lot.gd").new()
				parking.name = "SurfaceParking%d" % (index+first)
				parking.position = Vector3(center.x,0,center.y)
				parking.rotation.y = atan2(facing.x,facing.y)
				add_child(parking)
				parking.build_lot(index+first+1)
				occupied.append(lot)
				roads.public_lots.append(lot)
				_register(parking,"parking")
				placed = true
				break
			if placed:
				break


func _physics_process(delta: float) -> void:
	_next_render_check -= delta
	if _next_render_check<=0.0:
		_next_render_check = 0.15
		_update_render_distance()
	room_timer -= delta
	if room_timer > 0:
		return
	room_timer = 0.25
	var visitors := _layout_visitors()
	var hours = get_parent().get_parent().clock
	if infill and hours and infill.stream(self,visitors,hours.layout_epoch()):
		room_timer = 0.05
	for row in infill.rows.values() if infill else []:
		var empty: bool = not is_instance_valid(row.ground_room)
		row.stream_ground_room(visitors)
		if empty and is_instance_valid(row.ground_room):
			room_timer = 0.0
			return
		if row.update_rooms(visitors):
			room_timer = 0.0
	# Ein Raum kostet mehrere Millisekunden. Höchstens einer pro Schritt, der nächste gleich im
	# folgenden Bild, damit beim Rennen durch die Stadt nichts ruckelt.
	var near := _around(visitors)
	for building in near:
		var had_room: bool = is_instance_valid(building.ground_room)
		building.stream_ground_room(visitors)
		if not had_room and is_instance_valid(building.ground_room):
			room_timer = 0.0
			return
	for building in near:
		if building.storeys>0 and building.update_rooms(visitors):
			room_timer = 0.0
	var clock = get_parent().get_parent().clock
	if clock and multiplayer.is_server():
		for building in buildings:
			if building._refit_pending:
				renew_property(building,clock.layout_epoch(),visitors)


const BLOCK := 64.0
var _blocks := {}
var _blocks_for := -1
var _roomy := {}
var _full_round := 0


## Häuser, um die es gerade geht: rund um die Besucher und alle, die noch Räume gebaut haben. Bei über 500 Häusern
## kostete der volle Durchgang alle Viertelsekunde ein bis zwei Millisekunden; den gibt es nur noch jedes achte Mal.
func _around(visitors: PackedVector3Array) -> Array:
	_full_round = (_full_round+1)%8
	if _full_round==0:
		_roomy.clear()
		for building in buildings:
			if is_instance_valid(building.ground_room) or not building.loaded_rooms.is_empty():
				_roomy[building] = true
	if _blocks_for!=buildings.size():
		_blocks_for = buildings.size()
		_blocks.clear()
		for building in buildings:
			var key := Vector2i(floori(building.global_position.x/BLOCK),floori(building.global_position.z/BLOCK))
			_blocks.get_or_add(key,[]).append(building)
	var near := _roomy.duplicate()
	for visitor in visitors:
		var middle := Vector2i(floori(visitor.x/BLOCK),floori(visitor.z/BLOCK))
		for x in range(-1,2):
			for z in range(-1,2):
				for building in _blocks.get(middle+Vector2i(x,z),[]):
					near[building] = true
					_roomy[building] = true
	return near.keys()


func _layout_visitors() -> PackedVector3Array:
	var visitors := PackedVector3Array()
	var world := get_parent().get_parent()
	for player in world.players.get_children():
		visitors.append(world.vents.whereabouts(player) if world.vents else player.global_position)
	var population = world.population
	if is_instance_valid(population):
		for unit: Dictionary in population._dispatches:
			for responder in unit.crew:
				if is_instance_valid(responder) and responder.health>0 and not is_instance_valid(responder.seated_car):
					visitors.append(responder.global_position)
	return visitors


var _far_roads := false


## Aus der Luft sieht man Gehwege und Linien viel weiter als von der Straße.
func _show_far_roads(on: bool) -> void:
	if on==_far_roads:
		return
	_far_roads = on
	var roads := get_parent().get_node_or_null("RoadGeometry")
	if not roads:
		return
	for piece in roads.get_children():
		if piece is MeshInstance3D and (piece.visibility_range_end>0.0 or piece.has_meta("near_range")):
			if not piece.has_meta("near_range"):
				piece.set_meta("near_range",piece.visibility_range_end)
			piece.visibility_range_end = 0.0 if on else piece.get_meta("near_range")


func _update_render_distance() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	_show_far_roads(camera.global_position.y>40.0)
	var camera_at := Vector2(camera.global_position.x,camera.global_position.z)
	var clock = get_parent().get_parent().clock
	var crowded: bool = is_instance_valid(clock) and clock.crowded_combat
	if crowded==_crowd_render and camera_at.distance_squared_to(_last_render_center)<6.0*6.0:
		return
	_last_render_center = camera_at
	_crowd_render = crowded
	for building in buildings:
		var position := Vector2(building.global_position.x,building.global_position.z)
		var range_end := 980.0 if building.storeys>=10 else 285.0 if building.storeys>=4 else 184.0
		if crowded and building.storeys<10:
			range_end *= 0.80
		var threshold := range_end+14.0 if building.visible else range_end
		var show := position.distance_squared_to(camera_at)<threshold*threshold
		if show!=building.visible:
			building.visible = show
		if show and building.has_meta("exterior_visual"):
			var visual: MultiMeshInstance3D = building.get_meta("exterior_visual")
			var shadows := position.distance_squared_to(camera_at)<26.0*26.0
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func redesign_near(peer: int) -> String:
	if not multiplayer.is_server():
		return ""
	var world := get_parent().get_parent()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0:
		return "Kein aktiver Spieler."
	var site := nearest_building(player.global_position,12.0)
	if not site or not site.uses_generated_rooms():
		return "Kein Gebäude mit Zufallsgrundriss in Reichweite."
	var before: int = site.room_generation()
	world.crime.finish_restock(str(site.name))
	renew_property(site,world.clock.layout_epoch(),_layout_visitors())
	if site.room_generation()!=before:
		return "%s wurde neu aufgebaut." % site.profile.title
	return "Neuaufbau vorgemerkt: %s. Halte den Bereich um das Gebäude frei." % site.profile.title


@rpc("any_peer","call_remote","reliable")
func request_redesign() -> void:
	if multiplayer.is_server():
		var peer := multiplayer.get_remote_sender_id()
		_redesign_result.rpc_id(peer,redesign_near(peer))


@rpc("authority","call_remote","reliable")
func _redesign_result(result: String) -> void:
	get_parent().get_parent().chat.record_result("/redesign",result)


func renew_property(site: Node3D, epoch: int, visitors: PackedVector3Array) -> void:
	if not multiplayer.is_server() or not site._refit_pending or site.get_meta("underground_bar",false):
		return
	var world := get_parent().get_parent()
	if world.property_owners.has(str(site.name)):
		site._refit_pending = false
		return
	var crime = world.crime
	if crime and crime.remaining(site)>0.0:
		return
	var before: int = site.room_generation()
	site.renew_layout(epoch,visitors)
	if site.room_generation()!=before and not multiplayer.get_peers().is_empty():
		_receive_layouts.rpc([[String(site.name),site.layout_epoch,site._refit_revision]])


func sync_layouts(peer: int) -> void:
	var updates := []
	for building in buildings:
		if building.has_method("room_generation") and building.room_generation()!=0:
			updates.append([String(building.name),building.layout_epoch,building._refit_revision])
	if not updates.is_empty():
		_receive_layouts.rpc_id(peer,updates)


@rpc("authority","call_remote","reliable")
func _receive_layouts(updates: Array) -> void:
	for info in updates:
		var site := get_node_or_null(NodePath(info[0])) as Node3D
		if site and site.has_method("apply_layout"):
			site.apply_layout(info[1],info[2])


## Lackierwerkstatt: Gasse neben einem zufälligen Haus, an ihrem Ende die Garage (mod_garage.gd). Für alle Spieler dasselbe Haus.
var mod_garage := {}
const ALLEY := 7.4


func _find_mod_garage(roads) -> void:
	var options: Array[Dictionary] = []
	for building in buildings:
		# Eine Tankstelle zählt hier noch als das Wohnhaus, das sie ersetzt, sonst zöge die Lackierwerkstatt um.
		var station: bool = building.has_meta("before")
		var size_was: Vector2 = SIZE.apartment if station else building.footprint
		if building.get_meta("kind","") not in ["apartment","office","terrace","cafe","market"] and not station or size_was.y<15.0 or absf(building.position.y)>0.3:
			continue
		var center: Vector2 = building.get_meta("before")[0] if station else Vector2(building.position.x,building.position.z)
		if center.length()>560.0:
			continue
		var forward := Vector2(sin(building.rotation.y),cos(building.rotation.y))
		var right := Vector2(forward.y,-forward.x)
		if absf(forward.x)>0.02 and absf(forward.y)>0.02:
			continue
		for side in [1,-1]:
			if side==building.garage_side or side==(building.get_meta("before")[1] if station else building.basement_side):
				continue
			var axis: Vector2 = center+right*side*(size_was.x*0.5+0.35+ALLEY*0.5)
			var back: float = -size_was.y*0.5
			var front: float = size_was.y*0.5+4.0
			var strip := Rect2(axis+forward*back,Vector2.ZERO).expand(axis+forward*front)
			strip = strip.merge(Rect2(strip.position+right.abs()*ALLEY*0.5,strip.size)).merge(Rect2(strip.position-right.abs()*ALLEY*0.5,strip.size))
			var own := occupied.filter(func(other: Rect2): return other.has_point(center))
			if own.is_empty() or not _available(strip,roads,own[0]):
				continue
			# Vorn muss eine Straße sein.
			var street := -1.0
			for step in range(2,16):
				var probe := axis+forward*(front+step)
				if roads.atlas.get_pixelv(Vector2i(probe.round())+Vector2i.ONE*int(roads.HALF)).r>0.5:
					street = step
					break
			if street>0.0:
				options.append({"building":building,"side":side,"axis":axis,"forward":forward,"back":back,"front":front,"street":street,"lot":strip})
	if options.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 70411
	mod_garage = options[rng.randi_range(0,options.size()-1)]
	occupied.append(mod_garage.lot)
	roads.atlas.fill_rect(Rect2i(mod_garage.lot.position.floor()+Vector2.ONE*roads.HALF,mod_garage.lot.size.ceil()),Color.BLUE)
	var mouth: Vector2 = mod_garage.axis+mod_garage.forward*(mod_garage.front+4.0)
	roads.keep_clear.append(Rect2(mouth-Vector2.ONE*6.5,Vector2.ONE*13.0))


func _register(building: Node3D, kind: String) -> void:
	buildings.append(building)
	var center := Vector2(building.global_position.x,building.global_position.z)
	var half: Vector2 = building.footprint*0.5
	var angle := building.global_rotation.y
	var right := Vector2.from_angle(angle).abs()
	var forward := right.orthogonal().abs()
	var extent := right*half.x+forward*half.y
	var low := Vector2i(((center-extent)/PROPERTY_CELL).floor())
	var high := Vector2i(((center+extent)/PROPERTY_CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			if not _property_cells.has(cell):
				_property_cells[cell] = []
			_property_cells[cell].append(building)
	building.add_to_group("county_property")
	if kind in preload("res://property_profile.gd").HOMES:
		residences.append(building)
	if kind in ["house","villa","terrace"]:
		_house_count += 1


## Haus der Altstadt, das gerade begehbar gebaut wurde: für alle auffindbar, die nach dem nächsten Gebäude fragen.
func adopt(building: Node3D) -> void:
	building.add_to_group("county_property")
	building.set_meta("cells",_cells_of(building))
	for cell in building.get_meta("cells"):
		if not _property_cells.has(cell):
			_property_cells[cell] = []
		_property_cells[cell].append(building)


func release(building: Node3D) -> void:
	building.remove_from_group("county_property")
	for cell in building.get_meta("cells"):
		_property_cells[cell].erase(building)
	get_parent().get_parent().security.forget(building)


## Leben dort noch Leute oder steht jemand davor, der das Haus kennt?
func in_use(building: Node3D) -> bool:
	return building.has_meta("pinned") or get_parent().get_parent().security.watches(building)


func _cells_of(building: Node3D) -> Array:
	var center := Vector2(building.global_position.x,building.global_position.z)
	var angle := building.global_rotation.y
	var right := Vector2.from_angle(angle).abs()
	var extent: Vector2 = right*building.footprint.x*0.5+right.orthogonal().abs()*building.footprint.y*0.5
	var low := Vector2i(((center-extent)/PROPERTY_CELL).floor())
	var high := Vector2i(((center+extent)/PROPERTY_CELL).floor())
	var cells := []
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			cells.append(Vector2i(x,z))
	return cells


func _garage_side(lot: Rect2, face: Vector2, roads) -> int:
	for side in [1,-1]:
		var extension: Vector2 = Vector2(face.y,-face.x)*5.2*side
		if _available(lot.merge(Rect2(lot.position+extension,lot.size)),roads):
			return side
	return 0


func nearest_building(point: Vector3, reach: float) -> Node3D:
	var best := reach
	var closest: Node3D
	var center := Vector2(point.x,point.z)
	var low := Vector2i(((center-Vector2.ONE*reach)/PROPERTY_CELL).floor())
	var high := Vector2i(((center+Vector2.ONE*reach)/PROPERTY_CELL).floor())
	var nearby := {}
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			for building in _property_cells.get(Vector2i(x,z),[]):
				nearby[building] = true
	for building in nearby:
		var local: Vector3 = building.to_local(point)
		var offset: Vector2 = Vector2(local.x,local.z).abs() - building.footprint*0.5
		var distance := offset.max(Vector2.ZERO).length() + Vector2(local.x,local.z).length()*0.012
		if distance < best:
			best = distance
			closest = building
	return closest


func _index_garage(building: Node3D) -> void:
	var local_bounds := Rect2(-building.footprint*0.5,building.footprint).merge(building.parking_ramp).grow(4.0)
	var minimum := Vector2.INF
	var maximum := -Vector2.INF
	for corner: Vector2 in [local_bounds.position,local_bounds.end,Vector2(local_bounds.end.x,local_bounds.position.y),Vector2(local_bounds.position.x,local_bounds.end.y)]:
		var point := building.to_global(Vector3(corner.x,0,corner.y))
		minimum = minimum.min(Vector2(point.x,point.z))
		maximum = maximum.max(Vector2(point.x,point.z))
	var low := Vector2i((minimum/PROPERTY_CELL).floor())
	var high := Vector2i((maximum/PROPERTY_CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector2i(x,z)
			if not _garage_cells.has(key):
				_garage_cells[key] = []
			_garage_cells[key].append(building)


func garage_at(point: Vector3, approach := false) -> Node3D:
	if point.y > (1.95 if approach else 0.70):
		return null
	var cell := Vector2i((Vector2(point.x,point.z)/PROPERTY_CELL).floor())
	for building in _garage_cells.get(cell,[]):
		if building.parking_contains(point,approach):
			return building
	return null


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


func _place(kind: String, pos: Vector2, facing: Vector2, size_xz: Vector2, variation: int, lot: Rect2, roads, levels := 0, garage_side := 0, pad := Vector3.ZERO) -> void:
	var building := Building.new()
	if kind in ["office","hotel","apartment"]:
		var lateral := Vector2(facing.y,-facing.x)
		for side in [1,-1]:
			var extension: Vector2 = lateral*(Building.RAMP_WIDTH+0.8)*side
			var extended := lot.merge(Rect2(lot.position+extension,lot.size))
			if _available(extended,roads):
				building.basement_side = side
				lot = extended
				break
	if levels > 0:
		building.tower_levels = levels
	elif kind == "office" and office_towers < 4:
		building.tower_levels = 30 + variation%13
		office_towers += 1
	building.name = "%s_%04d" % [kind, occupied.size()]
	# Drei der Werkstätten sind Feuerwachen; der Name bleibt, damit alte Spielstände passen.
	if str(building.name) in FIREHOUSES:
		kind = "firehouse"
	var forecourt := str(building.name) in STATIONS
	if forecourt:
		kind = "fuel"
		building.name = str(building.name).replace("apartment","fuel")
		building.set_meta("before",[pos,building.basement_side])
		building.basement_side = 0
		building.set_meta("forecourt",true)
		# In Kurogane rückt sie an die Straße vor, wo zwei Häuser gewichen sind (city_infill.gd GONE).
		pos += facing*(1.5 if _styled=="japan" else (SIZE.fuel.y-size_xz.y)*0.5)
		size_xz = SIZE.fuel
	building.position = Vector3(pos.x,pad.x,pos.y)
	if kind=="stash":
		building.set_meta("stash_pad",pad)
		stash_sites.append(building)
	building.rotation.y = atan2(facing.x,facing.y)
	add_child(building)
	building.garage_side = garage_side
	if _styled!="":
		building.set_meta("style",_styled)
	building.build(kind,size_xz,variation,Building.STASH_APRON if kind=="stash" else 13.0 if forecourt else 3.0)
	_register(building,kind)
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


var stash_sites: Array[Node3D] = []


func _build_stashes(roads,land) -> void:
	var rural: Array = roads.frontages.filter(func(f): return not f.urban and f.point.length()>1250.0)
	var targets := [Vector2(-1570,220),Vector2(-1240,-1230),Vector2(420,-1700),
		Vector2(1630,450),Vector2(1260,1410),Vector2(-1160,1510)]
	var sizes := [Vector2(20,18),Vector2(26,22),Vector2(36,28)]
	var tiers := [1,2,3,1,2,3]
	for index in targets.size():
		var target: Vector2 = targets[index]
		rural.sort_custom(func(a,b): return target.distance_squared_to(a.point)<target.distance_squared_to(b.point))
		var tier: int = tiers[index]
		var dims: Vector2 = sizes[tier-1]
		var placed := false
		for frontage in rural:
			if frontage.point.distance_squared_to(target)>620.0*620.0:
				break
			for side in [-1,1]:
				if _place_stash_frontage(roads,land,frontage,dims,tier,side):
					placed = true
					break
			if placed:
				break


func _place_stash_frontage(roads,land,frontage: Dictionary,dims: Vector2,tier: int,side: int) -> bool:
	var facing: Vector2 = frontage.normal*side
	var extent := facing.abs()*(dims.y*0.5+Building.STASH_APRON*0.5+0.4)+facing.orthogonal().abs()*(dims.x*0.5+1.6)
	var apron_center := facing*Building.STASH_APRON*0.5
	var ramp_margin := facing*(dims.y*0.5+Building.STASH_APRON+Building.STASH_RAMP-1.6)
	var reach := maxf(extent.dot(facing.abs())+apron_center.length(),ramp_margin.length()+4.0)
	for setback in [0.0,7.0,17.0,28.0]:
		var center: Vector2 = frontage.point-facing*(float(frontage.radius)+reach+4.0+setback)
		if stash_sites.any(func(site): return Vector2(site.position.x,site.position.z).distance_squared_to(center)<450.0*450.0):
			continue
		var lot := Rect2(center+apron_center-extent,2*extent).merge(Rect2(center+ramp_margin-Vector2.ONE*3.2,Vector2.ONE*6.4))
		if not _available(lot,roads):
			continue
		var grade := _stash_grade(land,center,facing,dims)
		if not grade.is_finite():
			continue
		_place("stash",center,facing,dims,tier,lot,roads,0,0,grade)
		return true
	return false


func _stash_grade(land, center: Vector2, facing: Vector2, dims: Vector2) -> Vector3:
	var side := facing.orthogonal()
	var low := INF
	var high := -INF
	# Sample the building and apron in local coordinates so a hillside cannot cross the floor.
	for i in range(-ceili(dims.x/2.0)-1,ceili(dims.x/2.0)+2,2):
		for j in range(-ceili(dims.y/2.0)-1,ceili(dims.y/2.0+Building.STASH_APRON)+2,2):
			var point := center+side*i+facing*j
			var y: float = land._ground_y(point.x,point.y)
			low = minf(low,y)
			high = maxf(high,y)
	var ramp_end := center+facing*(dims.y*0.5+Building.STASH_APRON+Building.STASH_RAMP)
	var grade: float = land._ground_y(ramp_end.x,ramp_end.y)
	var floor_y := maxf(high+0.12,grade-0.8)
	if floor_y-low>9.0 or absf(floor_y-grade)>4.1:
		return Vector3.INF
	return Vector3(floor_y,floor_y-low+0.25,floor_y-grade)


func _place_frontage(kind: String, center: Vector2, facing: Vector2, dims: Vector2, variation: int, lot: Rect2, roads) -> void:
	# A curved sidewalk can clip the corner of the parcel at its nominal setback.
	# Try the nearest clear position on the same frontage before dropping the building.
	for setback in range(0,27,3):
		for lateral in [0.0,-4.0,4.0,-8.0,8.0]:
			var offset: Vector2 = -facing*setback+facing.orthogonal()*lateral
			var candidate := Rect2(lot.position+offset,lot.size)
			var garage_side := 0
			if kind == "terrace":
				candidate = candidate.merge(Rect2(candidate.position-facing*6.2,candidate.size))
				if _house_count % 10 != 9:
					garage_side = _garage_side(candidate,facing,roads)
					if garage_side == 0:
						continue
					var extension := Vector2(facing.y,-facing.x)*5.2*garage_side
					candidate = candidate.merge(Rect2(candidate.position+extension,candidate.size))
			if _available(candidate,roads):
				_place(kind,center+offset,facing,dims,variation,candidate,roads,0,garage_side)
				return


const EARLY := [Vector2.ZERO,Vector2.ONE,Vector2(1,0),Vector2(0,1),Vector2(0.5,0.5),Vector2(0.5,0),Vector2(0,0.5),Vector2(1,0.5),Vector2(0.5,1)]


func _available(lot: Rect2, roads, own := Rect2()) -> bool:
	var heist_layout: Script = get_parent().heist_layout
	if heist_layout and lot.intersects(heist_layout.SITE.grow(15)):
		return false
	if lot.intersects(preload("res://county_military_base.gd").SITE.grow(15)):
		return false
	var edge := float(roads.HALF)-2.0
	if not Rect2(-edge,-edge,edge*2.0,edge*2.0).encloses(lot):
		return false
	if lot.intersects(Rect2(-10,-5,22,22)):
		return false
	var field := preload("res://field_site.gd")
	if lot.intersects(Rect2(field.RANGE_CENTER - field.RANGE_SIZE / 2, field.RANGE_SIZE).grow(5)):
		return false
	# Zuerst ein paar der Bildpunkte von unten: Meist scheitert es an der Straße, und das ist schnell geprüft.
	var first := Vector2i(floori(lot.position.x)-1,floori(lot.position.y)-1)
	var steps := Vector2i((ceili(lot.end.x)+1-first.x)/2,(ceili(lot.end.y)+1-first.y)/2)
	for share: Vector2 in EARLY:
		var spot := first+Vector2i(int(steps.x*share.x),int(steps.y*share.y))*2
		var early: Color = roads.atlas.get_pixel(spot.x+roads.HALF,spot.y+roads.HALF)
		if early.r>0.5 or early.g>0.4:
			return false
	for span: Rect2 in roads.SPANS:
		if lot.intersects(span.grow(5)):
			return false
	for other in occupied:
		if other!=own and lot.intersects(other.grow(2)):
			return false
	# Check the entire parcel against the asphalt, including curved junctions.
	for z in range(floori(lot.position.y)-1, ceili(lot.end.y)+2, 2):
		for x in range(floori(lot.position.x)-1, ceili(lot.end.x)+2, 2):
			var surface: Color = roads.atlas.get_pixel(x + roads.HALF, z + roads.HALF)
			if surface.r > 0.5 or surface.g > 0.4:
				return false
	return true
