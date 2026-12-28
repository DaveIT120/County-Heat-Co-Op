extends Node3D
## Lieferwagen und Bote für eine Bestellung (county_furniture.gd). Alles folgt aus der Uhr, deshalb sehen alle
## Mitspieler dasselbe, ohne dass etwas übertragen wird: vorfahren, Pakete zur Tür tragen, wieder wegfahren.

const Vehicle := preload("res://citizen_car.gd")
const Crew := preload("res://crew_model.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
## Ein Gang zur Tür und zurück, dabei trägt der Bote bis zu drei Pakete.
const TRIP := 9.0
const LOAD := 3
const CRUISE := 11.0

var world: Node3D
var site: Node3D
var order := {}
var _van: Node3D
var _man: Node3D
var _load: Node3D
var _path := PackedVector3Array()
var _length := 0.0
var _whole := 0.0
var _knocked := 0


static func trips(count: int) -> int:
	return clampi(ceili(count/float(LOAD)),1,6)


## Sekunden nach der Ankunft, bis dieses Paket liegt.
static func drop_time(number: int, count: int) -> float:
	var each := ceili(count/float(trips(count)))
	return (number/each)*TRIP+1.2+TRIP*0.42


static func along(points: PackedVector2Array, meters: float, share: float) -> Vector2:
	if points.is_empty():
		return Vector2.INF
	var rest := meters*clampf(share,0.0,1.0)
	for i in range(1,points.size()):
		var piece := points[i-1].distance_to(points[i])
		if rest<=piece and piece>0.001:
			return points[i-1].lerp(points[i],rest/piece)
		rest -= piece
	return points[-1]


func setup(host: Node3D, house: Node3D, entry: Dictionary) -> void:
	world = host
	site = house
	order = entry
	# Die letzten Meter der Strecke, dort sieht man den Wagen fahren.
	var road: PackedVector2Array = order.path
	var back := PackedVector2Array()
	var reach := 0.0
	for i in range(road.size()-1,-1,-1):
		if not back.is_empty():
			reach += back[-1].distance_to(road[i])
		back.append(road[i])
		if reach>150.0:
			break
	back.reverse()
	# Der letzte Punkt ist der Bordstein vor dem Haus; geparkt wird am Straßenrand davor.
	if back.size()>2:
		var road_end: Vector2 = back[-2]
		back[-1] = road_end.lerp(back[-1],0.35)
	for point in back:
		var at := Vector3(point.x,world.population._ground(point).y,point.y)
		if _path.is_empty() or _path[-1].distance_to(at)>0.2:
			_path.append(at)
	for i in range(1,_path.size()):
		_length += _path[i-1].distance_to(_path[i])
	_whole = _length
	for point: Vector2 in order.get("away",PackedVector2Array()):
		var at := Vector3(point.x,world.population._ground(point).y,point.y)
		if _path[-1].distance_to(at)>0.2:
			_whole += _path[-1].distance_to(at)
			_path.append(at)
	_van = Node3D.new()
	add_child(_van)
	var car := Vehicle.new()
	car.civilian_style = "van"
	car.process_mode = Node.PROCESS_MODE_DISABLED
	_van.add_child(car)
	car.collision_layer = 0
	car.collision_mask = 0
	for group in car.get_groups():
		car.remove_from_group(group)
	car.build(3)
	car.set_mods({})
	car.set_paint_job({})
	car.set_body_paint(Color("#e8a31c"))
	car._condition_display.hide()
	for side in [-1,1]:
		var text := Label3D.new()
		text.text = "KARTON EXPRESS"
		text.font_size = 52
		text.pixel_size = 0.0045
		text.modulate = Color("#3a2413")
		text.outline_size = 0
		text.position = Vector3(side*0.955,1.55,0.75)
		text.rotation.y = side*PI*0.5
		text.visibility_range_end = 60.0
		car.add_child(text)
	var solid := AnimatableBody3D.new()
	solid.sync_to_physics = false
	_van.add_child(solid)
	Props.solid_box(solid,Vector3(1.86,2.1,4.1),Vector3(0,1.15,0.05))
	_man = Crew.new()
	_man.npc_render = true
	add_child(_man)
	_man.build(Color("#8a4f1c"),false,"",{"skin":1,"hair":2,"cut":0,"pants":3})
	_load = Node3D.new()
	_man.add_child(_load)
	for i in LOAD:
		Props.box(_load,Vector3(0.44,0.26,0.36),Vector3(0,i*0.262,0),Props.material("#af8158"))
		Props.box(_load,Vector3(0.065,0.006,0.365),Vector3(0,i*0.262+0.13,0),Props.material("#e6bc85"))
	_pose(0.0)


func _at(way: float) -> Transform3D:
	way = clampf(way,0.0,_whole)
	for i in range(1,_path.size()):
		var piece := _path[i-1].distance_to(_path[i])
		if way<=piece or i==_path.size()-1:
			var toward := (_path[i]-_path[i-1]).normalized()
			var right := toward.cross(Vector3.UP).normalized()
			return Transform3D(Basis.looking_at(toward,Vector3.UP),_path[i-1]+toward*minf(way,piece)+right*1.9+Vector3.UP*0.02)
		way -= piece
	return Transform3D(Basis.IDENTITY,_path[0])


func _process(delta: float) -> void:
	_pose(delta)


func _pose(delta: float) -> void:
	var now: float = world.clock.seconds()
	var since: float = now-float(order.at)
	var busy: float = float(order.trips)*TRIP
	# Vorfahren und am Ende bremsen; danach auf der Straße weiter und weg.
	var way := _length
	if since<0.0:
		way = _length-(CRUISE*-since if since<-2.0 else CRUISE*2.0*pow(-since/2.0,1.6))
	elif since>busy+2.0:
		var leaving := since-busy-2.0
		way = _length+minf(leaving*leaving*1.6,leaving*CRUISE)
	var spot := _at(way)
	if way>_length:
		if order.has("away") and _whole>_length+4.0:
			# Weiche Kurven: Die Nase schaut schon ein Stück voraus.
			var ahead := _at(minf(way+4.5,_whole)).origin-_at(maxf(way-1.5,0.0)).origin
			if ahead.length_squared()>0.5:
				spot.basis = Basis.looking_at(ahead.normalized(),Vector3.UP)
			_van.visible = way<_whole-1.0
		else:
			_van.visible = false
	else:
		_van.visible = way>=0.0
	_van.global_transform = spot
	var out := since>=0.6 and since<busy+1.4
	_man.visible = out
	if not out:
		return
	# Gang zur Tür: hin mit Paketen, abstellen, leer zurück.
	var parked := _at(_length)
	var start := parked*Vector3(-1.45,0,1.6)
	var door: Vector3 = site.front_door.to_global(Vector3(1.0,0.10,2.05))
	var share := clampf(fposmod(since-0.6,TRIP)/TRIP,0.0,1.0)
	if since-0.6>=busy:
		share = 1.0
	var there := smoothstep(0.02,0.44,share) if share<0.5 else 1.0-smoothstep(0.54,0.96,share)
	var at := start.lerp(door,there)
	at.y = lerpf(start.y,door.y,smoothstep(0.55,0.95,there))
	var moving := share>0.03 and share<0.43 or share>0.55 and share<0.95
	var toward := (door-start) if share<0.5 else (start-door)
	toward.y = 0.0
	_man.global_position = at+Vector3.UP*0.84
	_man.rotation.y = lerp_angle(_man.rotation.y,atan2(-toward.x,-toward.z),1.0-exp(-10.0*delta))
	_load.visible = share<0.42
	var trip := int(maxf(0.0,since-0.6)/TRIP)
	var count := 0
	for item in order.items:
		count += int(order.items[item])
	var each := ceili(count/float(order.trips))
	for i in LOAD:
		var there_is := i<mini(each,count-trip*each)
		_load.get_child(i*2).visible = there_is
		_load.get_child(i*2+1).visible = there_is
	_man.animate(delta,Vector2(0,-minf(3.4,start.distance_to(door)/(TRIP*0.4))) if moving else Vector2.ZERO,true,0.0,0.0,0.0)
	if share<0.42:
		_man._reach_hand(0,Vector3(-0.20,0.16,-0.30),1.0)
		_man._reach_hand(1,Vector3(0.20,0.16,-0.30),1.0)
		_load.position = Vector3(0,0.12,-0.40)
	elif share<0.54:
		_man._hips.rotation.x = -0.75*sin(PI*clampf((share-0.42)/0.12,0.0,1.0))
	if share>=0.44 and _knocked<=trip:
		_knocked = trip+1
		Sounds.play_at(self,&"heist_grate_bolt",door,18.0,-14.0,0.55)
