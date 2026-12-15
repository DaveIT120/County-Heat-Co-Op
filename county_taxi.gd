extends Node3D

const Sedan := preload("res://citizen_car.gd")
const Crew := preload("res://crew_model.gd")
const CountyMap := preload("res://county_map.gd")
const SpawnSpace := preload("res://vehicle_spawn_space.gd")
const WAITING := 1
const SELECTING := 2
const DRIVING := 3
const ARRIVED := 4
const DEPARTING := 5
const DEPART_DISTANCE := 105.0
const MAX_ROAD_DISTANCE := 130.0
const BOARD_REACH := 3.2
var stands: Array[Transform3D] = []
var stand_positions := PackedVector2Array()

var world: Node3D
var rides := {}
var cars := {}
var dialog: PanelContainer
var _chart: CountyMap
var _start: Button
var _status: Label
var _destination := Vector2.INF
var _network_tick := 0.0
var _remote_poses := {}
var _parked_poses := {}
var _horn_sound: AudioStreamWAV
const OBSTACLE_WAIT := 18.0


func setup(host: Node3D, interface: Node) -> void:
	world = host
	_build_stands()
	dialog = PanelContainer.new()
	interface.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.offset_left = 22
	dialog.offset_right = -22
	dialog.offset_top = 18
	dialog.offset_bottom = -18
	var layout := VBoxContainer.new()
	dialog.add_child(layout)
	var header := Label.new()
	header.text = "County Taxi"
	header.add_theme_font_size_override("font_size",24)
	layout.add_child(header)
	_chart = CountyMap.new()
	_chart.world = world
	_chart.configure_taxi()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_chart)
	_chart.destination_picked.connect(_pick)
	_chart.destination_cleared.connect(func(): _pick(Vector2.INF))
	_status = Label.new()
	layout.add_child(_status)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	_start = Button.new()
	_start.text = "Fahrt starten"
	_start.pressed.connect(_send.bind("drive"))
	buttons.add_child(_start)
	var exit := Button.new()
	exit.text = "Aussteigen"
	exit.pressed.connect(_send.bind("leave"))
	buttons.add_child(exit)
	dialog.hide()
	multiplayer.peer_disconnected.connect(_finish)


func call_taxi() -> void:
	_send("call")


func leave() -> void:
	_send("leave")


func _pick(at: Vector2) -> void:
	_destination = at
	_chart.taxi_destination = at
	_start.disabled = not at.is_finite()
	_status.text = "Ziel gewählt. Das Taxi hält an der nächsten erreichbaren Straße." if at.is_finite() else "Ziel auf der Karte markieren."


func _send(command: String) -> void:
	if multiplayer.is_server():
		_dispatch(multiplayer.get_unique_id(),command,_destination)
	else:
		_request.rpc_id(1,command,_destination)


@rpc("any_peer","call_remote","reliable")
func _request(command: String, destination: Vector2) -> void:
	_dispatch(multiplayer.get_remote_sender_id(),command,destination)


func _dispatch(peer: int, command: String, destination: Vector2) -> void:
	if not multiplayer.is_server() or not world.in_game:
		return
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if not player or player.health <= 0:
		return
	var ride: Dictionary = rides.get(peer,{})
	match command:
		"call":
			if ride.is_empty() and player.car_pose <= 0.03 and player.transit_seat.x < 0:
				_call(peer,player)
			else:
				_feedback(peer,"Dein Taxi ist bereits unterwegs oder du bist in einem Fahrzeug.")
		"board":
			if ride.get("phase",-1) == WAITING and player.car_pose <= 0.03 and _can_board(player,peer):
				ride.phase = SELECTING
				_publish_state(peer,SELECTING)
		"drive":
			if ride.get("phase",-1) == SELECTING:
				_drive_to(peer,ride,destination)
		"leave":
			if ride.get("phase",-1) == ARRIVED:
				_depart(peer,ride)
			elif ride.get("phase",-1) == SELECTING:
				_finish(peer)


func _build_stands() -> void:
	var land: Node3D = world.city.get_parent()
	var roads: Node3D = land.roads
	var station := preload("res://county_station.gd")
	var railway: Rect2 = station.SITE.merge(station.PLAZA).merge(station.UPPER).merge(station.NORTH_PLAZA).grow(12.0)
	for segment in roads.travel.street_segments:
		if segment.rural:
			continue
		var curve: PackedVector2Array = segment.curve
		if curve.size() < 10:
			continue
		for fraction in [0.35,0.65,0.5]:
			var index := clampi(roundi((curve.size()-1)*fraction),2,curve.size()-3)
			var tangent := curve[index-1].direction_to(curve[index+1])
			var right := Vector2(-tangent.y,tangent.x)
			var point := curve[index]+right*(float(segment.width)-1.4)
			if not roads.CITY_BOUNDS.grow(-8.0).has_point(point) or railway.has_point(point):
				continue
			if _near_stand(point) or _in_bus_bay(roads,point):
				continue
			var ground: Vector3 = world.population._ground(point)
			if absf(ground.y) > 0.6:
				continue
			var basis := Basis(Vector3.UP,atan2(-tangent.x,-tangent.y))
			stands.append(Transform3D(basis,ground))
			stand_positions.append(point)
			break


func _near_stand(point: Vector2) -> bool:
	for existing in stand_positions:
		if existing.distance_squared_to(point) < 90.0*90.0:
			return true
	return false


func _in_bus_bay(roads: Node3D, point: Vector2) -> bool:
	for bay in roads.bus_bays.values():
		if bay.bounds.grow(4.0).has_point(point):
			return true
	return false


func _call(peer: int, player: Node3D) -> void:
	var at := _xz(player.global_position)
	var roads: Node3D = world.city.get_parent().roads
	var rural: bool = not roads.CITY_BOUNDS.has_point(at)
	var candidates := _roadside_pickups(roads,at) if rural else stands.duplicate()
	candidates.sort_custom(func(a: Transform3D,b: Transform3D):
		return at.distance_squared_to(_xz(a.origin)) < at.distance_squared_to(_xz(b.origin)))
	for candidate: Transform3D in candidates:
		var surface := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(candidate.origin+Vector3.UP*0.52,candidate.origin-Vector3.UP*0.24,1))
		if surface.is_empty() or surface.normal.y < 0.75:
			continue
		var normal: Vector3 = surface.normal
		var forward := (-candidate.basis.z).slide(normal).normalized()
		var pose := Transform3D(Basis.looking_at(forward,normal),surface.position+Vector3.UP*0.085)
		if not SpawnSpace.clear_at(self,pose,world.players,null) or not _stand_exit_clear(pose):
			continue
		_spawn(peer,pose)
		if not multiplayer.get_peers().is_empty():
			_spawn.rpc(peer,pose)
		var ride := {"car":cars[peer],"phase":WAITING,"pickup":pose.origin}
		rides[peer] = ride
		var place := "am Straßenrand" if rural else "am Taxistand"
		_wait_for_rider(peer,ride,"Dein Taxi wartet %s. Der gelbe Marker zeigt den Abholpunkt." % place)
		return
	_feedback(peer,"Kein freier Abholpunkt am Straßenrand." if rural else "Momentan ist kein Taxistand frei.")


func _roadside_pickups(roads: Node3D, at: Vector2) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	var nearest: Dictionary = roads.travel.start_edge(at)
	if nearest.is_empty():
		return poses
	var center: Vector2 = nearest.at
	var heading: Vector2 = nearest.direction
	var checked := PackedVector2Array()
	for distance in [0.0,-12.0,12.0,-24.0,24.0,-42.0,42.0,-64.0,64.0,-90.0,90.0]:
		var probe := center+heading*float(distance)
		var edge: Dictionary = roads.travel.start_edge(probe)
		if edge.is_empty() or probe.distance_to(edge.at)>18.0:
			continue
		var point: Vector2 = edge.at
		var tangent: Vector2 = edge.direction
		var shoulder := maxf(2.4,float(edge.segment.width)-1.65)
		for side in [-1.0,1.0]:
			var road_right := Vector2(-tangent.y,tangent.x)*float(side)
			var stop := point+road_right*shoulder
			if maxf(absf(stop.x),absf(stop.y)) > 2036.0 or stop in checked:
				continue
			checked.append(stop)
			var travel := tangent*float(side)
			var ground: Vector3 = world.population._ground(stop)
			poses.append(Transform3D(Basis(Vector3.UP,atan2(-travel.x,-travel.y)),ground))
	return poses


func _route(from: Vector2, stop: Dictionary) -> Array:
	var route: Array = world.city.get_parent().roads.travel.route(from,stop.approach)
	if not route.is_empty():
		var final: Dictionary = world.population._car_waypoint(stop.at)
		# A curbside stop is a forward approach, not a reverse-parking maneuver.
		final.erase("parking")
		route.append(final)
	return _smooth_route(route)


func _smooth_route(route: Array) -> Array:
	if route.size() < 3:
		return route
	var smooth: Array = [route.front()]
	for index in range(1,route.size()-1):
		var waypoint: Dictionary = route[index]
		if waypoint.controlled:
			smooth.append(waypoint)
			continue
		var point: Vector2 = waypoint.at
		var before: Vector2 = route[index-1].at
		var after: Vector2 = route[index+1].at
		var incoming := before.direction_to(point)
		var outgoing := point.direction_to(after)
		var bend := incoming.dot(outgoing)
		if bend < -0.75 and before.distance_to(after) < 3.0:
			continue
		if bend > 0.95 or bend < -0.55:
			smooth.append(waypoint)
			continue
		var inset := minf(2.4,minf(before.distance_to(point),point.distance_to(after))*0.30)
		var entry := point-incoming*inset
		var exit := point+outgoing*inset
		for sample in 4:
			var t := float(sample)/3.0
			smooth.append({"at":entry.lerp(point,t).lerp(point.lerp(exit,t),t),"controlled":false,"east":false})
	smooth.append(route.back())
	return smooth


func _drive_to(peer: int, ride: Dictionary, destination: Vector2) -> void:
	if not destination.is_finite() or maxf(absf(destination.x),absf(destination.y)) > 2048.0:
		_feedback(peer,"Markiere zuerst ein Ziel auf der Karte.")
		return
	var roads: Node3D = world.city.get_parent().roads
	var edge: Dictionary = roads.travel.start_edge(destination)
	if edge.is_empty() or destination.distance_to(edge.at) > MAX_ROAD_DISTANCE:
		_feedback(peer,"Wähle ein Ziel in der Nähe einer Straße.")
		return
	var ground: Vector3 = world.population._ground(destination)
	var stop: Dictionary = world.population._response_stop(ride.car,ground)
	var route := [] if stop.is_empty() else _route_from_stand(ride.car,stop)
	if route.size() < 2:
		_feedback(peer,"Für dieses Ziel ist keine Taxiroute verfügbar.")
		return
	ride.driving = route
	ride.step = 0
	ride.blocked = 0.0
	ride.detours = 0
	ride.dropoff = stop.at
	ride.phase = DRIVING
	ride.deadline = Time.get_ticks_msec()+600000
	_publish_state(peer,DRIVING)
	_feedback(peer,"Die Fahrt beginnt.")


func _stand_exit_clear(pose: Transform3D) -> bool:
	var forward := -pose.basis.z
	for distance in [3.0,6.0]:
		var next := pose.origin+forward*float(distance)
		var ground: Vector3 = world.population._ground(_xz(next))
		if not SpawnSpace.clear_at(self,Transform3D(pose.basis,ground),world.players,null):
			return false
	return true


func _route_from_stand(car: Node3D, stop: Dictionary, departure_heading := Vector2.ZERO) -> Array:
	var roads: Node3D = world.city.get_parent().roads
	var origin := _xz(car.global_position)
	var forward := -_xz(car.global_basis.z).normalized() if departure_heading.is_zero_approx() else departure_heading
	var exit := origin+forward*3.4
	var best: Array = []
	var shortest := INF
	for length in [12.0,18.0,24.0,32.0,8.0,42.0]:
		var ahead := origin+forward*float(length)
		var edge: Dictionary = roads.travel.start_edge(ahead)
		if edge.is_empty() or ahead.distance_to(edge.at)>11.0:
			continue
		var tangent: Vector2 = edge.direction
		if tangent.dot(forward)<0.0:
			tangent = -tangent
		var right := Vector2(-tangent.y,tangent.x)
		var center: Vector2 = edge.at
		var merge := center+right*2.65
		if (merge-origin).dot(forward) < 6.0:
			continue
		for turnaround in [false,true]:
			var lead: Array[Vector2] = [exit,merge]
			var route_heading := tangent
			if turnaround:
				lead.append_array([center+tangent*2.4+right*1.5,center+tangent*3.1,
					center+tangent*2.4-right*1.5,center-right*2.65])
				route_heading = -tangent
			var join := lead.back() as Vector2
			var route := _route(join,stop)
			while not route.is_empty() and not route[0].controlled and join.distance_to(route[0].at)<3.0:
				route.pop_front()
			if route.is_empty() or join.direction_to(route[0].at).dot(route_heading)<-0.18:
				continue
			var points: Array = []
			for point in lead:
				points.append({"at":point,"controlled":false,"east":false})
			points.append_array(route)
			var cost := 0.0
			var previous := origin
			for waypoint in points:
				cost += previous.distance_to(waypoint.at)
				previous = waypoint.at
			if cost < shortest and world.population._response_path_clear(car,origin,lead):
				shortest = cost
				best = points
	return _smooth_route(best)


@rpc("authority","call_remote","reliable")
func _spawn(peer: int, pose: Transform3D) -> void:
	if cars.has(peer):
		return
	var car := Sedan.new()
	car.name = "Taxi_%d" % peer
	car.transform = pose
	add_child(car)
	car.build(Sedan.TAXI_SEED)
	car.set_meta("county_taxi",true)
	car.set_physics_process(false)
	var driver := Crew.new()
	driver.npc_render = true
	car.add_child(driver)
	driver.build(Color("#354346"))
	driver.position = car.to_local(car.crew_seat_position(0))
	driver.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0)
	cars[peer] = car


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	for peer in _parked_poses:
		var parked: Node3D = cars.get(peer)
		if is_instance_valid(parked):
			parked.global_transform = _parked_poses[peer]
			parked.velocity = Vector3.ZERO
			parked.speed = 0.0
	if not multiplayer.is_server():
		for peer in _remote_poses:
			var car: Node3D = cars.get(peer)
			if car:
				car.global_transform = car.global_transform.interpolate_with(_remote_poses[peer],1.0-exp(-14.0*delta))
		return
	_network_tick -= delta
	for peer: int in rides.keys():
		var ride: Dictionary = rides[peer]
		var player := world.players.get_node_or_null(str(peer)) as Node3D
		if not player or player.health <= 0 or (ride.deadline > 0 and Time.get_ticks_msec() > ride.deadline) or ride.car.wrecked:
			_finish(peer)
			continue
		if ride.phase == DEPARTING:
			if _departure_is_distant(ride.car):
				_finish(peer)
				continue
			if ride.driving.is_empty():
				_retry_departure(ride)
				continue
		elif ride.phase != DRIVING:
			continue
		var reached := _follow_route(ride,delta)
		if not reached and float(ride.get("blocked",0.0)) >= OBSTACLE_WAIT:
			if ride.phase == DEPARTING:
				ride.driving = []
				ride.retry_departure = Time.get_ticks_msec()+2500
			else:
				_handle_blocked_route(peer,ride)
			continue
		if reached:
			ride.car.speed = 0.0
			if ride.phase == DEPARTING:
				ride.driving = []
				ride.retry_departure = Time.get_ticks_msec()
			else:
				ride.phase = ARRIVED
				ride.deadline = 0
				ride.dropoff = Vector3.INF
				_publish_state(peer,ARRIVED)
				_feedback(peer,"Du bist am Ziel. Steige aus, wenn du bereit bist.")
			continue
		if _network_tick <= 0.0 and not multiplayer.get_peers().is_empty():
			_move_taxi.rpc(peer,ride.phase,ride.car.global_transform,ride.car.speed)
	if _network_tick <= 0.0:
		_network_tick = 0.08


func _departure_is_distant(car: Node3D) -> bool:
	for player in world.players.get_children():
		if player.global_position.distance_squared_to(car.global_position) < DEPART_DISTANCE*DEPART_DISTANCE:
			return false
	return true


func _depart(peer: int, ride: Dictionary) -> void:
	var exit := _exit_point(ride.car)
	_step_out(peer,exit)
	if peer != multiplayer.get_unique_id():
		_step_out.rpc_id(peer,peer,exit)
	ride.phase = DEPARTING
	ride.deadline = 0
	ride.driving = []
	ride.retry_departure = 0
	ride.stop_at = ride.car.global_position
	_publish_state(peer,DEPARTING)
	_retry_departure(ride)


func _retry_departure(ride: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now < ride.retry_departure:
		return
	ride.retry_departure = now+2500
	var car: Node3D = ride.car
	var origin := _xz(car.global_position)
	var away := _xz(ride.stop_at).direction_to(origin)
	if away.is_zero_approx():
		away = -_xz(car.global_basis.z)
	var target := origin+away*155.0
	var roads: Node3D = world.city.get_parent().roads
	var candidates := stands.duplicate() if roads.CITY_BOUNDS.has_point(origin) else _roadside_pickups(roads,target)
	candidates.sort_custom(func(a: Transform3D,b: Transform3D):
		return target.distance_squared_to(_xz(a.origin)) < target.distance_squared_to(_xz(b.origin)))
	for candidate: Transform3D in candidates.slice(0,8):
		if _xz(candidate.origin).distance_to(origin) < 70.0:
			continue
		var approach := _xz(candidate.origin+candidate.basis.z*5.8)
		var stop := {"at":candidate.origin,"approach":approach}
		var road: Dictionary = world.city.get_parent().roads.travel.start_edge(origin)
		var heading: Vector2 = road.get("direction",away)
		if heading.dot(away) < 0.0:
			heading = -heading
		var route := _route_from_stand(car,stop,heading)
		if route.is_empty():
			route = _route_from_stand(car,stop,-heading)
		if route.is_empty():
			route = _route(origin,stop)
			if not route.is_empty():
				var first: Vector2 = route[0].at
				var connection: Array[Vector2] = [first]
				if not world.population._response_path_clear(car,origin,connection):
					route.clear()
		if route.size() >= 2:
			ride.driving = route
			ride.step = 0
			ride.blocked = 0.0
			return


func _exit_point(car: Node3D) -> Vector3:
	var side: Vector3 = car.to_global(Vector3(1.9,0,0.92))
	return world.population._ground(_xz(side))+Vector3.UP*0.82


@rpc("authority","call_remote","reliable")
func _step_out(peer: int, exit: Vector3) -> void:
	if peer != multiplayer.get_unique_id():
		return
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if player and is_instance_valid(player.taxi_vehicle):
		player.set_taxi_seat(null,exit if player.health > 0 else Vector3.INF)


func _wait_for_rider(peer: int, ride: Dictionary, message: String) -> void:
	ride.car.speed = 0.0
	ride.phase = WAITING
	ride.pickup = ride.car.global_position
	ride.deadline = Time.get_ticks_msec()+300000
	_publish_state(peer,WAITING)
	_feedback(peer,message)


func _handle_blocked_route(peer: int, ride: Dictionary) -> void:
	ride.blocked = 0.0
	if _try_detour(ride):
		_feedback(peer,"Das Taxi umgeht ein Hindernis.")
		return
	ride.phase = SELECTING
	ride.dropoff = Vector3.INF
	ride.deadline = Time.get_ticks_msec()+300000
	_publish_state(peer,SELECTING)
	_feedback(peer,"Die Straße ist blockiert. Wähle ein neues Ziel oder steige aus.")


func _try_detour(ride: Dictionary) -> bool:
	if int(ride.get("detours",0)) >= 3:
		return false
	var car: Node3D = ride.car
	var route: Array = ride.driving
	var index: int = ride.step
	if index >= route.size()-1 or route[index].controlled:
		return false
	var origin := _xz(car.global_position)
	var target: Vector2 = route[index].at
	var forward := origin.direction_to(target)
	if forward.is_zero_approx():
		return false
	var across := Vector2(-forward.y,forward.x)
	for offset in [-3.1,3.1,-5.0,5.0]:
		var points: Array[Vector2] = [origin+across*float(offset)+forward*2.0,
			origin+across*float(offset)+forward*9.0,target]
		if not world.population._response_path_clear(car,origin,points):
			continue
		var detour: Array = []
		for point in points:
			detour.append({"at":point,"controlled":false,"east":false})
		detour.append_array(route.slice(index+1))
		ride.driving = _smooth_route(detour)
		ride.step = 0
		ride.detours = int(ride.get("detours",0))+1
		return true
	return false


func _follow_route(ride: Dictionary, delta: float) -> bool:
	var car: Node3D = ride.car
	var route: Array = ride.driving
	var origin := _xz(car.global_position)
	while ride.step < route.size():
		var waypoint: Dictionary = route[ride.step]
		var distance := origin.distance_to(waypoint.at)
		if waypoint.controlled and distance <= 0.65 and not world.clock.cars_may_cross(waypoint.east):
			car.speed = 0.0
			return false
		if distance > 0.33:
			break
		ride.step += 1
	if ride.step >= route.size():
		return true

	var waypoint: Dictionary = route[ride.step]
	var target: Vector2 = waypoint.at
	var heading := origin.direction_to(target)
	var distance := origin.distance_to(target)
	var limit := 15.0
	if waypoint.controlled and not world.clock.cars_may_cross(waypoint.east):
		limit = clampf(sqrt(2.0*5.0*maxf(0.0,distance-0.35)),1.0,limit)
	elif ride.step == route.size()-1:
		limit = clampf(sqrt(2.0*5.0*distance),2.0,limit)
	else:
		var next: Vector2 = route[ride.step+1].at
		var bend := heading.dot(target.direction_to(next))
		var corner_speed := lerpf(5.5,15.0,smoothstep(0.0,0.96,bend))
		limit = minf(limit,sqrt(corner_speed*corner_speed+2.0*5.0*distance))

	var speed := move_toward(float(car.speed),limit,delta*(7.0 if limit < car.speed else 5.2))
	var next_position := origin.move_toward(target,speed*delta)
	var next_ground: Vector3 = world.population._traffic_destination(car,next_position)
	world.population._move_traffic_car(car,next_ground)
	var actual := _xz(car.global_position)-origin
	var expected := origin.distance_to(next_position)
	if actual.dot(heading) <= maxf(0.00005,expected*0.12):
		car.speed = 0.0
		ride.blocked = float(ride.get("blocked",0.0))+delta
		return false
	ride.blocked = 0.0
	car.speed = actual.length()/delta
	# Face the direction actually traveled instead of steering toward an old waypoint while stopped.
	var travel := actual.normalized()
	car.rotation.y = rotate_toward(car.rotation.y,atan2(-travel.x,-travel.y),1.85*delta)
	return false


@rpc("authority","call_remote","unreliable_ordered")
func _move_taxi(peer: int, phase: int, pose: Transform3D, speed: float) -> void:
	var car: Node3D = cars.get(peer)
	if is_instance_valid(car) and car.get_meta("taxi_phase",-1) == phase and phase in [DRIVING,DEPARTING]:
		_remote_poses[peer] = pose
		car.speed = speed


func _publish_state(peer: int, phase: int) -> void:
	var ride: Dictionary = rides[peer]
	var pose: Transform3D = ride.car.global_transform
	var pickup: Vector3 = ride.pickup
	var dropoff: Vector3 = ride.get("dropoff",Vector3.INF)
	_state(peer,phase,pose,pickup,dropoff)
	if not multiplayer.get_peers().is_empty():
		_state.rpc(peer,phase,pose,pickup,dropoff)


@rpc("authority","call_remote","reliable")
func _state(peer: int, phase: int, pose: Transform3D, pickup: Vector3, dropoff: Vector3) -> void:
	var car: Node3D = cars.get(peer)
	if not car:
		return
	var previous: int = car.get_meta("taxi_phase",-1)
	car.set_meta("taxi_phase",phase)
	car.set_meta("taxi_pickup",pickup)
	car.set_meta("taxi_dropoff",dropoff)
	_remote_poses.erase(peer)
	if phase in [WAITING,SELECTING,ARRIVED]:
		car.global_transform = pose
		car.velocity = Vector3.ZERO
		car.speed = 0.0
		car.brake_lights = true
		_parked_poses[peer] = pose
	else:
		_parked_poses.erase(peer)
		car.brake_lights = false
	if phase == WAITING and previous < 0 and peer == multiplayer.get_unique_id():
		_honk(car)
	if peer != multiplayer.get_unique_id():
		return
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if not player:
		return
	if phase == SELECTING:
		player.set_taxi_seat(car,Vector3.INF)
		_pick(Vector2.INF)
		_chart.center_on_player()
		world._show_panel(dialog)
	elif phase == DRIVING:
		world._show_panel(null)


func _honk(car: Node3D) -> void:
	if not _horn_sound:
		const RATE := 22050
		var pcm := PackedByteArray()
		pcm.resize(roundi(RATE * 0.38) * 2)
		for frame in pcm.size()/2:
			var time := float(frame)/RATE
			var beat := time if time < 0.19 else time - 0.19
			var envelope := smoothstep(0.0,0.015,beat) * (1.0-smoothstep(0.108,0.151,beat))
			var tone := sin(TAU*395.0*time)*0.46 + sin(TAU*495.0*time)*0.31 + sin(TAU*790.0*time)*0.11
			pcm.encode_s16(frame*2,roundi(tone*envelope*22000.0))
		_horn_sound = AudioStreamWAV.new()
		_horn_sound.format = AudioStreamWAV.FORMAT_16_BITS
		_horn_sound.mix_rate = RATE
		_horn_sound.data = pcm
	var audio := AudioStreamPlayer3D.new()
	audio.stream = _horn_sound
	audio.max_distance = 65.0
	audio.unit_size = 8.0
	car.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


func _can_board(player: Node3D, peer: int) -> bool:
	var car: Node3D = cars.get(peer)
	if not is_instance_valid(car) or car.get_meta("taxi_phase",-1) != WAITING:
		return false
	var position: Vector3 = car.to_local(player.global_position)
	return absf(position.x) <= BOARD_REACH and absf(position.y) < 1.8 and position.z > -0.15 and position.z < 2.45


func dropoff_on_map(peer: int) -> Vector3:
	var car: Node3D = cars.get(peer)
	return car.get_meta("taxi_dropoff",Vector3.INF) if is_instance_valid(car) else Vector3.INF


func pickup_on_map(peer: int) -> Dictionary:
	var car: Node3D = cars.get(peer)
	if not is_instance_valid(car) or car.get_meta("taxi_phase",-1) != WAITING:
		return {}
	return {"car":car.global_position,"stop":car.global_position,"waiting":true}


func prompt(player: Node3D, peer: int) -> String:
	if not is_instance_valid(player):
		return ""
	if _can_exit(player,peer):
		return "Taxi verlassen"
	return "Hinten ins Taxi einsteigen" if _can_board(player,peer) else ""


func _can_exit(player: Node3D, peer: int) -> bool:
	var car: Node3D = cars.get(peer)
	return is_instance_valid(car) and player.taxi_vehicle == car and car.get_meta("taxi_phase",-1) == ARRIVED


func board(player: Node3D) -> bool:
	if is_instance_valid(player) and _can_exit(player,multiplayer.get_unique_id()):
		leave()
		return true
	if not is_instance_valid(player) or not _can_board(player,multiplayer.get_unique_id()):
		return false
	_send("board")
	return true


func _finish(peer: int) -> void:
	if not multiplayer.is_server() or not rides.has(peer):
		return
	var ride: Dictionary = rides[peer]
	var car: Node3D = ride.car
	var exit := Vector3.INF
	if is_instance_valid(car) and ride.phase in [SELECTING,DRIVING,ARRIVED]:
		exit = _exit_point(car)
	rides.erase(peer)
	_remove(peer,exit)
	if not multiplayer.get_peers().is_empty():
		_remove.rpc(peer,exit)


@rpc("authority","call_remote","reliable")
func _remove(peer: int, exit: Vector3) -> void:
	var car: Node3D = cars.get(peer)
	if peer == multiplayer.get_unique_id():
		var player := world.players.get_node_or_null(str(peer)) as Node3D
		if player and is_instance_valid(player.taxi_vehicle):
			player.set_taxi_seat(null,exit if player.health > 0 else Vector3.INF)
		if world._active_panel == dialog:
			world._show_panel(null)
	if is_instance_valid(car):
		car.queue_free()
	cars.erase(peer)
	_remote_poses.erase(peer)
	_parked_poses.erase(peer)


func reset() -> void:
	for peer: int in cars.keys():
		_remove(peer,Vector3.INF)
	rides.clear()


func sync_peer(peer: int) -> void:
	for id: int in rides:
		_spawn.rpc_id(peer,id,rides[id].car.global_transform)
		_state.rpc_id(peer,id,rides[id].phase,rides[id].car.global_transform,rides[id].pickup,rides[id].get("dropoff",Vector3.INF))


func _feedback(peer: int, message: String) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_feedback(message)
	else:
		_receive_feedback.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _receive_feedback(message: String) -> void:
	if dialog.visible:
		_status.text = message
	world.phone.show_taxi_status(message)
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if player:
		player.gear.notice(message)


func _process(delta: float) -> void:
	for car in cars.values():
		for wheel in car._wheels:
			wheel.rotation.x -= car.speed * delta / 0.34


static func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)
