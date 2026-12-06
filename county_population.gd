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
var _parking: Array[Dictionary] = []
var _collision_reports := {}
var _patrol_at := 16.0
var _event_at := 48.0
var _fights: Array[Dictionary] = []
var _actor_states := {}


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
		if building.has_method("parking_slots"):
			_parking.append_array(building.parking_slots())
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
		if is_instance_valid(data.get("occupant")):
			data.occupant.queue_free()
		data.car.queue_free()
	_dispatches.clear()
	_reports.clear()
	_collision_reports.clear()
	_fights.clear()
	_actor_states.clear()
	_patrol_at = 16.0
	_event_at = 48.0
	for slot in _parking:
		slot.erase("car")
	for record in _homes:
		var car: Node3D = record.home.parked_car
		if is_instance_valid(car):
			car.traffic_mode = true
			car.reset_session()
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


func _physics_process(delta: float) -> void:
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
	if multiplayer.is_server():
		_tick_incidents()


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
		var id := NodePath("Resident%d" % index)
		if score < 250.0*250.0 and (_active.has(index) or int(_actor_states.get(id,{}).get("health",100)) > 0):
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
	model.name = "Resident%d" % index
	add_child(model)
	model.build(record.home.profile)
	model.global_position = _inside(record.home)
	var saved: Dictionary = _actor_states.get(NodePath(String(model.name)),{})
	if not saved.is_empty():
		model.health = saved.health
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
	data.erase("idle_center")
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
		data.walking.append(_walk(_driver_side(data.parked)))
		data.car_destination = building
		return
	if current == home and _can_use_car(home.parked_car) and _entrance(home).distance_to(_entrance(building)) > 60.0:
		data.walking.append(_walk(_driver_side(home.parked_car)))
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
	var avatar: Citizen = data.avatar
	if avatar.health <= 0:
		avatar.pose(delta,Vector3.ZERO,"",false)
		return
	if is_instance_valid(data.car):
		if data.car.player_owned or data.car.wrecked:
			_exit_driver(data)
			return
		if _drive(data,delta,11.0,pedestrians):
			var target: Node3D = data.car_destination
			_park(data)
			data.car_destination = null
			_travel(data,target)
			if data.task != activity_at(data.record,clock.minutes):
				_plan(data,activity_at(data.record,clock.minutes))
		return
	var rival := _fight_rival(avatar)
	if is_instance_valid(rival):
		var offset := avatar.global_position.direction_to(rival.global_position)
		var steps := avatar.walk_to(rival.global_position-offset*1.35,2.1,delta) if avatar.global_position.distance_to(rival.global_position) > 1.4 else Vector3.ZERO
		avatar.rotation.y = atan2(-offset.x,-offset.z)
		avatar.pose(delta,steps,"Streitet",false)
		return
	var motion := Vector3.ZERO
	if not data.walking.is_empty():
		var waypoint: Dictionary = data.walking.front()
		if waypoint.controlled and not data.crossing and not clock.walk_signal():
			avatar.pose(delta,motion,ACTIVITY[data.task],false)
			return
		data.crossing = waypoint.controlled
		_open_door(waypoint.door)
		motion = avatar.walk_to(waypoint.p,3.25 if data.crossing else 2.65,delta)
		var obstructed: float = data.get("obstructed",0.0)
		data.obstructed = obstructed+delta if motion.length_squared() < delta*delta*0.20 else 0.0
		if avatar.global_position.distance_to(waypoint.p) < 0.13:
			data.walking.pop_front()
			data.crossing = false
		elif data.obstructed > 1.0 and not data.crossing:
			var heading: Vector3 = (waypoint.p-avatar.global_position).slide(Vector3.UP).normalized()
			var side := heading.cross(Vector3.UP) * (-1.0 if int(avatar.profile.seed)%2 else 1.0)
			var avoid: Vector3 = avatar.global_position + side*0.95
			if not waypoint.get("avoid",false):
				var recovery := _walk(avoid)
				recovery.avoid = true
				data.walking.push_front(recovery)
			else:
				data.walking.pop_front()
				if not data.walking.is_empty():
					data.walking.pop_front()
			data.obstructed = 0.0
	elif is_instance_valid(data.car_destination):
		_depart(data,data.car_destination)
	elif data.task in ["home","park","market","work"] and clock.seconds() >= float(data.get("idle_at",0.0)):
		data.idle_at = clock.seconds()+4.0+float(int(avatar.profile.seed)%7)
		var angle := avatar.idle_time*0.52+float(int(avatar.profile.seed)%9)
		var offset := Vector3(cos(angle),0,sin(angle))*1.18
		if not data.has("idle_center"):
			data.idle_center = avatar.global_position
		data.walking.append(_walk(data.idle_center+offset))
	var resting: bool = data.task == "sleep" and data.walking.is_empty()
	var activity: String = ACTIVITY.calling if data.until > clock.seconds() else ACTIVITY[data.task]
	avatar.pose(delta,motion,activity,resting)


func _depart(data: Dictionary, destination: Node3D) -> void:
	var home: Node3D = data.record.home
	var car: Vehicle = data.parked if is_instance_valid(data.parked) else home.parked_car
	if not _can_use_car(car):
		data.car_destination = null
		_travel(data,destination)
		return
	var source := roads.travel.start_edge(_xy(car.global_position)) as Dictionary
	if source.is_empty() or car.global_position.distance_to(_ground(source.at)) > 48.0:
		data.car_destination = null
		_travel(data,destination)
		return
	var parking: Dictionary = _select_parking(car,destination) if destination != home else {}
	if parking.is_empty() and destination != home:
		data.car_destination = null
		_travel(data,destination)
		return
	var exit_points := PackedVector3Array()
	var previous: Dictionary = data.get("parking",{})
	var bay: Vector3 = car._initial_transform.origin
	var driveway: Vector3 = bay + home.global_basis.z * 7.5
	if previous.is_empty():
		exit_points.append(driveway)
	else:
		var approach: PackedVector3Array = previous.route
		for i in range(approach.size()-2,-1,-1):
			exit_points.append(approach[i])
		previous.erase("car")
	if not parking.is_empty():
		parking.car = car
	var arrival: PackedVector3Array = parking.get("route",PackedVector3Array([driveway,bay]))
	var drive: Array[Dictionary] = []
	for point in exit_points:
		drive.append(_car_waypoint(point))
	drive.append_array(roads.travel.route(_xy(exit_points[-1]),_xy(arrival[0])))
	for point in arrival:
		drive.append(_car_waypoint(point))
	data.parking = parking
	data.parked = null
	data.car = car
	data.car_destination = destination
	data.driving = drive
	data.step = 0
	data.turn = 0
	data.committed = false
	data.blocked = 0.0
	car.traffic_driver = data.avatar
	data.avatar.occupy_vehicle(true)


func _can_use_car(car: Node3D) -> bool:
	return is_instance_valid(car) and not car.player_owned and not car.wrecked and car.driver_id == 0


func _select_parking(car: Node3D, destination: Node3D) -> Dictionary:
	var best := {}
	var distance := 260.0*260.0
	var vehicles := get_tree().get_nodes_in_group("county_vehicle")
	for slot in _parking:
		if float(slot.get("blocked_until",0.0)) > clock.seconds() or is_instance_valid(slot.get("car")) and slot.car != car:
			continue
		var spot: Vector3 = slot.route[-1]
		var distance_sq := spot.distance_squared_to(destination.global_position)
		if distance_sq >= distance:
			continue
		var blocked := false
		for other in vehicles:
			if other != car and other.global_position.distance_squared_to(spot) < 5.2:
				blocked = true
				break
		if not blocked:
			best = slot
			distance = distance_sq
	if not best.is_empty():
		best.car = car
	return best


func _car_waypoint(at: Vector3) -> Dictionary:
	return {"at":_xy(at),"controlled":false,"east":false,"turn":0,"parking":true}


func _driver_side(car: Node3D) -> Vector3:
	return car.exit_position() - Vector3.UP*0.85


func _park(data: Dictionary) -> void:
	var car: Vehicle = data.car
	var parking: Dictionary = data.get("parking",{})
	car.global_rotation.y = parking.get("yaw",car._initial_transform.basis.get_euler().y)
	car.blink(0,0)
	car._traffic_end()
	data.parked = car
	data.avatar.global_position = _driver_side(car)
	data.car = null
	data.avatar.occupy_vehicle(false)


func _exit_driver(data: Dictionary) -> void:
	if not is_instance_valid(data.car):
		return
	var car: Vehicle = data.car
	data.avatar.global_position = _driver_side(car)
	car._traffic_end()
	data.car = null
	data.car_destination = null
	data.walking = []
	data.avatar.occupy_vehicle(false)
	data.get("parking",{}).erase("car")
	data.parking = {}


func eject_driver(vehicle: Node3D, peer: int) -> void:
	for data: Dictionary in _active.values():
		if data.car == vehicle:
			_exit_driver(data)
			data.avatar.suffer(5,vehicle.global_position,peer,3.8)
			_report_incident(data.avatar.global_position,peer,false)
			return
	for data in _dispatches:
		if data.car == vehicle and is_instance_valid(data.get("occupant")):
			var occupant: Citizen = data.occupant
			occupant.occupy_vehicle(false)
			occupant.global_position = _driver_side(vehicle)
			occupant.suffer(5,vehicle.global_position,peer,3.8)
			data.occupant = null
			data.officer = occupant
			return
	vehicle.traffic_driver = null


func _release_car(data: Dictionary) -> void:
	for key in ["car","parked"]:
		var car: Vehicle = data.get(key)
		if _can_use_car(car):
			car.global_transform = car._initial_transform
			car._traffic_end()
		data[key] = null
	data.get("parking",{}).erase("car")
	data.car_destination = null
	data.avatar.occupy_vehicle(false)


func _crossing_people() -> PackedVector2Array:
	var positions := PackedVector2Array()
	for data: Dictionary in _active.values():
		if data.crossing:
			positions.append(_xy(data.avatar.global_position))
	return positions


func _drive(data: Dictionary, delta: float, speed: float, pedestrians: PackedVector2Array) -> bool:
	var car: Vehicle = data.car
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
	if car.headlights_on != clock.night:
		car.headlights_on = clock.night
		car._refresh_dashboard()
	if waypoint.controlled and not data.committed:
		if not clock.cars_may_cross(waypoint.east) and distance < 13.0:
			car.speed = 0.0
			return false
		if distance < 10.0:
			data.committed = true
	var direction := location.direction_to(target)
	for person in pedestrians:
		if _in_lane(location,direction,person,12.0,2.4):
			car.speed = 0.0
			return false
	for player in world.players.get_children():
		if player.car_pose < 0.03 and absf(player.global_position.y-car.global_position.y) < 2.0 and _in_lane(location,direction,_xy(player.global_position),7.0,1.9):
			car.speed = 0.0
			return false
	for other: Dictionary in _active.values():
		if not is_instance_valid(other.car) or other.car == car:
			continue
		if _in_lane(location,direction,_xy(other.car.global_position),5.2,1.42):
			car.speed = 0.0
			return false
	var limit := minf(speed,3.5) if waypoint.get("parking",false) else speed
	car.speed = move_toward(car.speed,limit,delta*8.0)
	var next := location.move_toward(target,car.speed*delta)
	if distance > 0.05:
		car.rotation.y = lerp_angle(car.rotation.y,atan2(-direction.x,-direction.y),1.0-exp(-4.2*delta))
	var destination := _ground(next)
	var ground_ray := PhysicsRayQueryParameters3D.create(destination+Vector3.UP*0.65,destination-Vector3.UP*0.25,1)
	ground_ray.exclude = [car.get_rid()]
	var ground := car.get_world_3d().direct_space_state.intersect_ray(ground_ray)
	if not ground.is_empty() and ground.normal.y > 0.55 and not ground.collider.is_in_group("county_vehicle"):
		destination.y = float(ground.position.y) + 0.075
	var lost_speed := car.speed
	var hit := car.move_and_collide(destination-car.global_position)
	if hit and absf(hit.get_normal().y) < 0.66:
		car.speed = 0.0
		data.blocked = float(data.get("blocked",0.0))+delta
		if hit.get_collider().is_in_group("county_vehicle") and lost_speed > 3.8:
			car._damage(lost_speed,0.2)
			hit.get_collider()._damage(lost_speed*0.63,0.1)
			traffic_collision(car,hit.get_collider(),lost_speed)
		if data.blocked > 6.0 and waypoint.get("parking",false):
			_retry_parking(data)
	else:
		data.blocked = 0.0
	if _xy(car.global_position).distance_to(target) < 0.44:
		data.step += 1
		data.committed = false
	return false


func _retry_parking(data: Dictionary) -> void:
	var previous: Dictionary = data.get("parking",{})
	if previous.is_empty():
		return
	previous.blocked_until = clock.seconds()+28.0
	previous.erase("car")
	var car: Vehicle = data.car
	var parking := _select_parking(car,data.car_destination)
	if parking.is_empty():
		previous.car = car
		data.blocked = 0.0
		return
	var escape := car.global_position+car.global_basis.z*3.1
	var next: Array[Dictionary] = [_car_waypoint(escape)]
	next.append_array(roads.travel.route(_xy(escape),_xy(parking.route[0])))
	for point in parking.route:
		next.append(_car_waypoint(point))
	data.parking = parking
	data.driving = next
	data.step = 0
	data.blocked = 0.0
	data.committed = false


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
			_report_incident(at,peer,false)
		return


func _report_incident(at: Vector3, peer: int, medical: bool, subject := NodePath()) -> void:
	if not multiplayer.is_server():
		return
	var station := _nearest(_destinations.police,at)
	if station:
		_dispatch_unit(station,at,clock.seconds()+4.0,"police",peer,subject)
		if medical:
			_dispatch_unit(station,at,clock.seconds()+7.0,"medical",0,subject)


func actor_hurt(actor: Citizen, peer: int) -> void:
	if not multiplayer.is_server() or actor.health > 65 or clock.seconds() < float(_reports.get(actor.name,-1.0)):
		return
	_reports[actor.name] = clock.seconds()+90.0
	var path := get_path_to(actor)
	var station := _nearest(_destinations.police,actor.global_position)
	if station:
		_dispatch_unit(station,actor.global_position,clock.seconds()+8.0,"medical",0,path)
		if not _reports.has(peer):
			_dispatch_unit(station,actor.global_position,clock.seconds()+4.0,"police",peer,path)


func _dispatch_unit(station: Node3D, at: Vector3, departure: float, role: String, peer := 0, subject := NodePath()) -> void:
	dispatch(String(station.name),at,departure,role,peer,subject)
	if not multiplayer.get_peers().is_empty():
		dispatch.rpc(String(station.name),at,departure,role,peer,subject)


func traffic_collision(first: Node3D, second: Node3D, momentum: float) -> void:
	if not multiplayer.is_server() or momentum < 3.6:
		return
	var site := (first.global_position+second.global_position)*0.5
	var cell := Vector2i((_xy(site)/22.0).floor())
	if clock.seconds() < float(_collision_reports.get(cell,0.0)):
		return
	_collision_reports[cell] = clock.seconds()+90.0
	var participants: Array[Citizen] = []
	for data: Dictionary in _active.values():
		if data.car == first or data.car == second:
			_exit_driver(data)
			if data.avatar.suffer(roundi(momentum*2.0),site,0,1.3):
				participants.append(data.avatar)
	if participants.size() > 1:
		_start_fight(participants[0],participants[1])
	_report_incident(site,0,true,get_path_to(participants[0]) if not participants.is_empty() else NodePath())


func _start_fight(first: Citizen, second: Citizen) -> void:
	if _fights.any(func(f): return first in [f.first,f.second] or second in [f.first,f.second]):
		return
	_fights.append({"first":first,"second":second,"ends":clock.seconds()+31.0,"next":0.0,"side":false})


func _fight_rival(actor: Citizen) -> Citizen:
	for fight in _fights:
		if is_instance_valid(fight.first) and is_instance_valid(fight.second):
			if actor == fight.first:
				return fight.second
			if actor == fight.second:
				return fight.first
	return null


func publish_actor(actor: Citizen) -> void:
	if not multiplayer.is_server():
		return
	var path := get_path_to(actor)
	var state := {"health":actor.health,"reaction":actor.reaction,"knock":actor.knock}
	_actor_states[path] = state
	if not multiplayer.get_peers().is_empty():
		_receive_actor.rpc(path,state)


@rpc("authority","call_remote","reliable")
func _receive_actor(path: NodePath, state: Dictionary) -> void:
	_actor_states[path] = state
	var actor := get_node_or_null(path) as Citizen
	if actor:
		actor.health = state.health
		actor.reaction = state.reaction
		actor.knock = state.knock
		if actor.health == 0:
			actor.collision_layer = 0
			actor.nameplate.hide()


func _tick_incidents() -> void:
	var now: float = clock.seconds()
	if now >= _patrol_at:
		_patrol_at = now+65.0
		var visitors: Array[Node] = world.players.get_children()
		if not visitors.is_empty():
			var station := _nearest(_destinations.police,visitors[0].global_position)
			if station:
				var street: Vector2 = roads.signal_junctions[posmod(int(now)*7,roads.signal_junctions.size())].centre
				var patrol_target := _ground(street)
				_dispatch_unit(station,patrol_target,now+1.0,"patrol_police")
				_dispatch_unit(station,patrol_target,now+15.0,"patrol_medical")
	if now >= _event_at:
		_event_at = now+78.0
		var nearby: Array[Citizen] = []
		for data: Dictionary in _active.values():
			var actor: Citizen = data.avatar
			if actor.visible and actor.health > 65 and data.task in ["park","market","parking"]:
				for other in nearby:
					if other.global_position.distance_to(actor.global_position) < 11.0:
						_start_fight(actor,other)
						_report_incident(actor.global_position,0,true,get_path_to(actor))
						return
				nearby.append(actor)
	for fight in _fights.duplicate():
		var first: Citizen = fight.first
		var second: Citizen = fight.second
		if now > fight.ends or not is_instance_valid(first) or not is_instance_valid(second) or first.health <= 0 or second.health <= 0:
			_fights.erase(fight)
			continue
		if now >= fight.next:
			fight.next = now+1.05
			fight.side = not fight.side
			var attacker := first if fight.side else second
			var target := second if fight.side else first
			if target.global_position.distance_to(attacker.global_position) < 2.3 and _can_see(attacker,target.global_position+Vector3.UP):
				attacker.strike = 0.30
				target.suffer(10,attacker.global_position,0,1.4)


func _can_see(actor: Citizen, target: Vector3) -> bool:
	var start := actor.global_position+Vector3.UP*1.41
	var ray := PhysicsRayQueryParameters3D.create(start,target,1)
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


@rpc("authority","call_remote","reliable")
func dispatch(station_name: String, at: Vector3, departure: float, role := "police", peer := 0, subject := NodePath()) -> void:
	var station := city.get_node_or_null(NodePath(station_name)) as Node3D
	if station == null:
		return
	var medical := role.ends_with("medical")
	var start := _entrance(station) + station.global_basis.x*(4.2 if medical else -2.0)
	var building: Node3D = city.nearest_building(at,1.3)
	var approach := _entrance(building) if building else _ground(_xy(at))
	var car := Vehicle.new()
	car.name = "%s_%d_%d" % [role,roundi(departure*1000),roundi(at.x)]
	car.position = to_local(start)
	car.rotation.y = station.global_rotation.y+PI
	add_child(car)
	car.build(0,not medical,medical)
	var occupant := Citizen.new()
	occupant.name = String(car.name)+"_Crew"
	add_child(occupant)
	occupant.build({"owner":"County EMS" if medical else "County Police","description":"Rettungsdienst" if medical else "Streife","seed":32},not medical)
	occupant.global_position = start
	occupant.occupy_vehicle(true)
	car.traffic_driver = occupant
	_dispatches.append({"car":car,"driving":roads.travel.route(_xy(start),_xy(at)),"step":0,"committed":false,
		"turn":0,"departure":departure,"arrival":0.0,"officer":null,"target":approach,"response_time":0.0,
		"role":role,"peer":peer,"subject":subject,"next_shot":0.0,"occupant":occupant})


func _update_dispatch(data: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var now: float = clock.seconds()
	if data.car.player_owned or data.car.wrecked:
		data.car.siren.stop()
		if is_instance_valid(data.occupant):
			var occupant: Citizen = data.occupant
			occupant.global_position = _driver_side(data.car)
			occupant.occupy_vehicle(false)
			data.officer = occupant
			data.occupant = null
		if data.arrival == 0.0:
			data.arrival = now
			if is_instance_valid(data.officer):
				data.target = data.officer.global_position
			else:
				_dispatches.erase(data)
				return
	if data.arrival == 0.0:
		data.response_time += delta
	if now < data.departure:
		return
	if data.arrival == 0.0:
		if not data.role.begins_with("patrol") and not data.car.siren.playing:
			data.car.siren.play()
		if _drive(data,delta,19.5,pedestrians):
			if data.role.begins_with("patrol"):
				data.occupant.queue_free()
				data.car.queue_free()
				_dispatches.erase(data)
				return
			data.arrival = now
			data.car.siren.stop()
			var officer: Citizen = data.occupant
			officer.occupy_vehicle(false)
			officer.global_position = _driver_side(data.car)
			data.car._traffic_end()
			data.officer = officer
			data.occupant = null
	else:
		if now-data.arrival > 65.0:
			data.officer.queue_free()
			if not data.car.player_owned and not data.car.wrecked:
				data.car.queue_free()
			_dispatches.erase(data)
			return
		var officer: Citizen = data.officer
		data.car.blink(0,now)
		var subject := get_node_or_null(data.subject) as Citizen if not data.subject.is_empty() else null
		var suspect := world.players.get_node_or_null(str(data.peer)) as CharacterBody3D
		var target: Vector3 = data.target
		if officer.health > 0 and data.role == "medical" and subject != null and subject.health > 0:
			target = subject.global_position
			if multiplayer.is_server() and officer.global_position.distance_to(target) < 2.1:
				if subject.health < 100:
					subject.health = 100
					publish_actor(subject)
				_fights = _fights.filter(func(f): return subject not in [f.first,f.second])
		if officer.health > 0 and data.role == "police" and now-data.arrival > 3.0:
			var suspect_point: Vector3 = Vector3.INF
			if suspect and suspect.health > 0:
				suspect_point = suspect.global_position + Vector3.UP*0.3
			elif subject and subject.health > 0 and _fights.any(func(f): return subject in [f.first,f.second]):
				suspect_point = subject.global_position+Vector3.UP*1.0
			if suspect_point.is_finite() and suspect_point.distance_to(officer.global_position) < 30.0 and _can_see(officer,suspect_point):
				officer.armed = true
				var heading := officer.global_position.direction_to(suspect_point)
				officer.rotation.y = atan2(-heading.x,-heading.z)
				target = officer.global_position
				if now >= float(data.next_shot) and multiplayer.is_server():
					data.next_shot = now+0.9
					world.field_site.police_shot(officer,suspect_point,suspect,subject)
			else:
				officer.armed = false
		var motion := officer.walk_to(target,3.4,delta) if officer.global_position.distance_to(target) > 1.0 else Vector3.ZERO
		officer.pose(delta,motion,"Versorgt Verletzte" if data.role == "medical" else "Im Einsatz" if officer.armed else "Ermittelt",false)
