extends Node3D

const Citizen := preload("res://city_resident.gd")
const Vehicle := preload("res://citizen_car.gd")
const Property := preload("res://property_profile.gd")
const ACTIVITY := {"sleep":"Schläft","bath":"Im Bad","home":"Zu Hause","park":"Spaziert","market":"Kauft ein","parking":"Unterwegs","work":"Arbeitet","calling":"Ruft die Polizei"}
const MAX_ACTIVE := 44

var world: Node3D
var clock: Node
var city: Node3D
var land: Node3D
var roads
var _homes: Array[Dictionary] = []
var _active := {}
var _destinations := {"park": [], "market": [], "parking": [], "work": [], "police": []}
var _refresh := 0.0
var _dispatches: Array[Dictionary] = []
var _reports := {}


func build(host: Node3D, landscape: Node3D, county: Node3D, county_clock: Node) -> void:
	world = host
	land = landscape
	city = county
	clock = county_clock
	roads = land.roads
	for building in city.get_children():
		var kind: String = building.get_meta("kind","")
		if kind == "market" or kind == "police":
			_destinations[kind].append(building)
		elif kind in ["office","hotel"]:
			_destinations.work.append(building)
		elif String(building.name).begins_with("Parking"):
			_destinations.parking.append(building)
		elif String(building.name).begins_with("PondGarden"):
			_destinations.park.append(building)
	for home in city.residences:
		var options := {}
		for task in ["park","market","parking","work"]:
			options[task] = _nearest(_destinations[task],home.global_position)
		_homes.append({"home": home, "destinations": options, "day": -1, "routine": []})


func _nearest(options: Array, from: Vector3) -> Node3D:
	var best := INF
	var result: Node3D
	for entry: Node3D in options:
		var distance := entry.global_position.distance_squared_to(from)
		if distance < best:
			best = distance
			result = entry
	return result


func reset_session() -> void:
	for data: Dictionary in _active.values():
		_remove(data)
	_active.clear()
	for data in _dispatches:
		if is_instance_valid(data.officer):
			data.officer.queue_free()
		data.car.queue_free()
	_dispatches.clear()
	_reports.clear()
	_refresh = 0.0


func _routine(record: Dictionary, day: int) -> Array:
	if record.day == day:
		return record.routine
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([record.home.profile.seed, day])
	var routine := [[0,"sleep"],[rng.randi_range(345,485),"bath"],[rng.randi_range(495,535),"home"],
		[rng.randi_range(540,570),"work" if rng.randf()<0.64 else "park"],
		[rng.randi_range(650,725),"market"],[rng.randi_range(755,820),"home"],
		[rng.randi_range(910,990),"park" if rng.randf()<0.65 else "parking"],
		[rng.randi_range(1035,1110),"home"],[rng.randi_range(1215,1330),"sleep"]]
	if rng.randf() < 0.39:
		var wake := rng.randi_range(25,285)
		routine.append([wake,"bath" if rng.randf()<0.84 else "market"])
		routine.append([wake+rng.randi_range(10,45),"sleep"])
	routine.sort_custom(func(a,b): return a[0] < b[0])
	record.day = day
	record.routine = routine
	return routine


func activity_at(record: Dictionary, minute: float) -> String:
	var routine := _routine(record,floori(minute/1440.0))
	var hour := fposmod(minute,1440.0)
	for index in range(routine.size()-1,-1,-1):
		if hour >= routine[index][0]:
			return routine[index][1]
	return "sleep"


func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.55
		_stream()
	var crossing_people := _crossing_people()
	for data: Dictionary in _active.values():
		_update_resident(data,delta,crossing_people)
	for data in _dispatches.duplicate():
		_update_dispatch(data,delta,crossing_people)


func _stream() -> void:
	var visitors := PackedVector3Array()
	for player in world.players.get_children():
		visitors.append(player.global_position)
	var candidates := []
	for index in _homes.size():
		var home: Node3D = _homes[index].home
		var score := INF
		for visitor in visitors:
			var source: Vector3 = home.global_position
			score = minf(score,Vector2(source.x,source.z).distance_squared_to(Vector2(visitor.x,visitor.z)))
			if _active.has(index):
				var avatar: Node3D = _active[index].avatar
				var vehicle: Node3D = _active[index].get("car")
				var position := vehicle.global_position if is_instance_valid(vehicle) else avatar.global_position
				score = minf(score,position.distance_squared_to(visitor))
		if score < 250.0*250.0:
			candidates.append([score,index])
	candidates.sort_custom(func(a,b): return a[0]<b[0])
	var wanted := {}
	for item in candidates.slice(0,MAX_ACTIVE):
		var index: int = item[1]
		wanted[index] = true
		if not _active.has(index):
			_spawn(index)
		var data: Dictionary = _active[index]
		var task := activity_at(data.record,clock.minutes)
		if data.task != task:
			_plan(data,task)
	for index in _active.keys():
		if wanted.has(index):
			continue
		_remove(_active[index])
		_active.erase(index)


func _spawn(index: int) -> void:
	var record: Dictionary = _homes[index]
	var model := Citizen.new()
	add_child(model)
	model.build(record.home.profile)
	model.global_position = _inside(record.home)
	_active[index] = {"record":record,"avatar":model,"task":"","walking":[],"car":null,"parked":null,"location":record.home,
		"driving":[],"step":0,"crossing":false,"until":0.0,"car_destination":null}


func _remove(data: Dictionary) -> void:
	_release_car(data)
	data.avatar.queue_free()


func _inside(home: Node3D) -> Vector3:
	return home.to_global(Vector3(0,0.10,home.footprint.y*0.18))


func _entrance(building: Node3D) -> Vector3:
	if not is_instance_valid(building):
		return Vector3.ZERO
	var toward := float(building.footprint.y)*0.5+1.6 if building.get("footprint") != null else 17.0
	return building.to_global(Vector3(0,0.1,toward))


func _xy(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x,land._ground_y(p.x,p.y)+0.085,p.y)


func _pavement(p: Vector2) -> Vector3:
	var location := _ground(p)
	var surface: Color = roads.atlas.get_pixelv(Vector2i(p.round()) + Vector2i.ONE*roads.HALF)
	if surface.r < 0.1 and surface.g > 0.4 and surface.b > 0.9:
		location.y += 0.14
	return location


func _walk(at: Vector3, controlled := false, door: Node3D = null) -> Dictionary:
	return {"p":at,"controlled":controlled,"door":door}


func _open_door(door: Node3D) -> void:
	if is_instance_valid(door) and not door.opened:
		door.apply(1)


func _plan(data: Dictionary, task: String) -> void:
	var home: Node3D = data.record.home
	var avatar: Node3D = data.avatar
	var building: Node3D = data.record.destinations.get(task)
	var previous: String = data.task
	data.task = task
	if is_instance_valid(data.car):
		data.task = previous
		return
	data.walking = []
	data.crossing = false
	data.until = 0.0
	if building == null:
		building = home
	var current: Node3D = data.location
	if current and current.get("footprint") != null:
		var local := current.to_local(avatar.global_position)
		if absf(local.x) < current.footprint.x/2 and absf(local.z) < current.footprint.y/2:
			if current == home and previous in ["sleep","bath"]:
				var room: Node3D = home.ground_room
				var name_value := "bed_entry" if previous == "sleep" else "bath_entry"
				_room_entry(data,room,room.get_meta(name_value))
				data.walking.append(_walk(_inside(home)))
			if building == current:
				_append_inside(data,home,home.ground_room)
				return
			data.walking.append(_walk(_entrance(current),false,current.front_door))
	if is_instance_valid(data.parked):
		data.walking.append(_walk(data.parked.global_position))
		data.car_destination = building
		return
	if current == home and is_instance_valid(home.parked_car) and _entrance(home).distance_to(_entrance(building)) > 60.0:
		data.walking.append(_walk(home.parked_car.global_position))
		data.car_destination = building
	else:
		_travel(data,building)


func _append_inside(data: Dictionary, home: Node3D, room: Node3D) -> void:
	data.walking.append(_walk(_inside(home)))
	var room_name: String = "bed" if data.task == "sleep" else "bath" if data.task == "bath" else ""
	if room_name.is_empty():
		return
	var waypoint: Vector3 = room.get_meta(room_name+"_waypoint")
	var entry: Vector3 = room.get_meta(room_name+"_entry")
	_room_entry(data,room,entry)
	data.walking.append(_walk(room.to_global(waypoint)))


func _room_entry(data: Dictionary, room: Node3D, entry: Vector3) -> void:
	for door in room.get_children():
		if door.get("kind") == "door" and door.position.distance_to(entry) < 0.9:
			data.walking.append(_walk(room.to_global(entry),false,door))
			return
	data.walking.append(_walk(room.to_global(entry)))


func _travel(data: Dictionary, building: Node3D) -> void:
	var avatar: Node3D = data.avatar
	var destination := _entrance(building)
	var from := avatar.global_position as Vector3
	if not data.walking.is_empty():
		from = data.walking.back().p
	for crossing in roads.travel.foot_route(_xy(from),_xy(destination)):
		if _xy(from).distance_to(_xy(destination)) < 16.0:
			break
		data.walking.append(_walk(_pavement(crossing.at),crossing.controlled))
	data.walking.append(_walk(destination,false,building.get("front_door")))
	if building == data.record.home:
		_append_inside(data,building,building.ground_room)
	elif building.get("footprint") != null:
		data.walking.append(_walk(_inside(building)))
	data.location = building


func _update_resident(data: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var avatar: Node3D = data.avatar
	if is_instance_valid(data.car):
		if _drive(data,delta,11.0,pedestrians):
			var target: Node3D = data.car_destination
			if target == data.record.home and is_instance_valid(target.parked_car):
				avatar.global_position = target.parked_car.global_position + target.global_basis.z * 2.4
				_release_car(data)
			else:
				avatar.global_position = data.car.global_position + data.car.global_basis.x * 1.2
				_park(data,target)
			data.car_destination = null
			_travel(data,target)
			if data.task != activity_at(data.record,clock.minutes):
				_plan(data,activity_at(data.record,clock.minutes))
		return
	var motion := Vector3.ZERO
	if not data.walking.is_empty():
		var waypoint: Dictionary = data.walking.front()
		if waypoint.controlled and not data.crossing and not clock.walk_signal():
			avatar.pose(delta,motion,ACTIVITY[data.task],false)
			return
		data.crossing = waypoint.controlled
		_open_door(waypoint.door)
		var previous := avatar.global_position
		avatar.global_position = previous.move_toward(waypoint.p, delta*(3.25 if data.crossing else 2.65))
		motion = avatar.global_position - previous
		if avatar.global_position.distance_to(waypoint.p) < 0.13:
			data.walking.pop_front()
			data.crossing = false
	elif is_instance_valid(data.car_destination):
		_depart(data,data.car_destination)
	var resting: bool = data.task == "sleep" and data.walking.is_empty()
	var activity: String = ACTIVITY.calling if data.until > clock.seconds() else ACTIVITY[data.task]
	avatar.pose(delta,motion,activity,resting)


func _depart(data: Dictionary, destination: Node3D) -> void:
	var home: Node3D = data.record.home
	var car: Node3D = data.parked
	if not is_instance_valid(car):
		car = Vehicle.new()
		add_child(car)
		car.build(int(home.profile.seed))
		car.global_position = home.parked_car.global_position
		car.global_rotation = home.global_rotation + Vector3.UP*PI
	data.parked = null
	data.car = car
	data.driving = roads.travel.route(_xy(car.global_position),_xy(_entrance(destination)))
	var spot := destination.to_global(Vector3(2.7,0.12,15.2))
	var parking_garage: bool = destination.get_meta("kind") == "parking"
	if parking_garage:
		for local in [Vector3(0,0,26),Vector3(0,0,16),Vector3(-15,0,16)]:
			data.driving.append(_car_waypoint(destination.to_global(local),0.22))
		spot = destination.to_global(Vector3(-17.8,0.3,14))
	elif destination.get("footprint") != null:
		spot = destination.to_global(Vector3(destination.footprint.x*0.27,0.12,destination.footprint.y/2+2.7))
	if destination == home and is_instance_valid(home.parked_car):
		var bay: Vector3 = home.parked_car.global_position
		data.driving.append(_car_waypoint(bay+home.global_basis.z*7.0))
		spot = bay
	data.driving.append(_car_waypoint(spot,0.22 if parking_garage else 0.0))
	data.step = 0
	data.turn = 0
	data.committed = false
	data.avatar.hide()
	_set_parked(home.parked_car,false)


func _car_waypoint(at: Vector3, elevation := 0.0) -> Dictionary:
	return {"at":_xy(at),"controlled":false,"east":false,"turn":0,"elevation":elevation}


func _set_parked(car: Node3D, visible_car: bool) -> void:
	if is_instance_valid(car):
		car.visible = visible_car
		car.collision_layer = 1 if visible_car else 0


func _park(data: Dictionary, destination: Node3D) -> void:
	data.car.blink(0,0)
	data.car.global_rotation.y = destination.global_rotation.y + PI
	if is_instance_valid(data.get("parked")):
		data.parked.queue_free()
	data.parked = data.car
	data.car = null
	data.avatar.show()


func _release_car(data: Dictionary) -> void:
	for key in ["car","parked"]:
		if is_instance_valid(data.get(key)):
			data[key].queue_free()
			data[key] = null
	data.car_destination = null
	data.avatar.show()
	_set_parked(data.record.home.parked_car,true)


func _crossing_people() -> PackedVector2Array:
	var positions := PackedVector2Array()
	for data: Dictionary in _active.values():
		if data.crossing:
			positions.append(_xy(data.avatar.global_position))
	return positions


func _drive(data: Dictionary, delta: float, speed: float, pedestrians: PackedVector2Array) -> bool:
	var car: Node3D = data.car
	var path: Array = data.driving
	if data.step >= path.size():
		return true
	var waypoint: Dictionary = path[data.step]
	var location := _xy(car.global_position)
	var target: Vector2 = waypoint.at
	var distance := location.distance_to(target)
	var turn: int = waypoint.turn
	if turn == 0 and data.step+1 < path.size():
		turn = path[data.step+1].turn
	car.blink(turn,clock.seconds())
	if waypoint.controlled and not data.committed:
		if not clock.cars_may_cross(waypoint.east) and distance < 13.0:
			return false
		if distance < 10.0:
			data.committed = true
	var direction := location.direction_to(target)
	for person in pedestrians:
		if _in_lane(location,direction,person,12.0,2.4):
			return false
	for player in world.players.get_children():
		if player.car_pose < 0.03 and absf(player.global_position.y-car.global_position.y) < 2.0 and _in_lane(location,direction,_xy(player.global_position),7.0,1.9):
			return false
	for other: Dictionary in _active.values():
		if not is_instance_valid(other.car) or other.car == car:
			continue
		if _in_lane(location,direction,_xy(other.car.global_position),5.2,1.42):
			return false
	var next := location.move_toward(target,speed*delta)
	if distance > 0.05:
		car.rotation.y = lerp_angle(car.rotation.y,atan2(-direction.x,-direction.y),1.0-exp(-4.2*delta))
	car.global_position = _ground(next) + Vector3.UP*float(waypoint.get("elevation",0.0))
	if next.distance_to(target) < 0.40:
		data.step += 1
		data.committed = false
	return false


func _in_lane(from: Vector2, forward: Vector2, point: Vector2, length: float, half_width: float) -> bool:
	var difference := point-from
	var ahead := forward.dot(difference)
	return ahead > 0 and ahead < length and absf(forward.cross(difference)) < half_width


func report_suspicion(at: Vector3, peer: int) -> void:
	if not multiplayer.is_server() or not is_instance_valid(world) or clock.seconds() < float(_reports.get(peer,-1.0)):
		return
	for data: Dictionary in _active.values():
		var resident: Node3D = data.avatar
		var radius := 22.0 + float(data.record.home.profile.difficulty)*1.6
		if not resident.visible or data.task == "sleep" and data.walking.is_empty() or resident.global_position.distance_to(at) > radius:
			continue
		var eye := resident.global_position + Vector3.UP*1.53
		var target := at+Vector3.UP*0.48
		var ray := PhysicsRayQueryParameters3D.create(eye,target,1)
		var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
		if player:
			ray.exclude = [player.get_rid()]
		if not resident.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var station := _nearest(_destinations.police,at)
		if station:
			_reports[peer] = clock.seconds()+105.0
			data.until = clock.seconds()+6.0
			dispatch(String(station.name),at,clock.seconds()+4.0)
			if not multiplayer.get_peers().is_empty():
				dispatch.rpc(String(station.name),at,clock.seconds()+4.0)
		return


@rpc("authority","call_remote","reliable")
func dispatch(station_name: String, at: Vector3, departure: float) -> void:
	var station := city.get_node_or_null(NodePath(station_name)) as Node3D
	if station == null:
		return
	var start := _entrance(station)
	var building: Node3D = city.nearest_building(at,1.3)
	var approach := _entrance(building) if building else _ground(_xy(at))
	var car := Vehicle.new()
	add_child(car)
	car.build(0,true)
	car.global_position = start
	car.global_rotation = station.global_rotation + Vector3.UP*PI
	_dispatches.append({"car":car,"driving":roads.travel.route(_xy(start),_xy(at)),"step":0,"committed":false,
		"turn":0,"departure":departure,"arrival":0.0,"officer":null,"target":approach,"response_time":0.0})


func _update_dispatch(data: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var now: float = clock.seconds()
	if data.arrival == 0.0:
		data.response_time += delta
	if now < data.departure:
		return
	if data.arrival == 0.0:
		if not data.car.siren.playing:
			data.car.siren.play()
		if _drive(data,delta,19.5,pedestrians):
			data.arrival = now
			data.car.siren.stop()
			var officer := Citizen.new()
			add_child(officer)
			officer.build({"owner":"County Police","description":"Streife","seed":32},true)
			officer.global_position = data.car.global_position + data.car.global_basis.x * 1.4
			data.officer = officer
	else:
		if now-data.arrival > 65.0:
			data.officer.queue_free()
			data.car.queue_free()
			_dispatches.erase(data)
			return
		var officer: Node3D = data.officer
		data.car.blink(0,now)
		var prior := officer.global_position
		officer.global_position = prior.move_toward(data.target,delta*3.4)
		officer.pose(delta,officer.global_position-prior,"Ermittelt",false)
