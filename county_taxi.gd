extends Node3D

const Sedan := preload("res://citizen_car.gd")
const Crew := preload("res://crew_model.gd")
const CountyMap := preload("res://county_map.gd")
const SpawnSpace := preload("res://vehicle_spawn_space.gd")
const PICKUP := 0
const WAITING := 1
const SELECTING := 2
const DRIVING := 3
const MAX_ROAD_DISTANCE := 130.0
const BOARD_REACH := 3.2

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


func setup(host: Node3D, interface: Node) -> void:
	world = host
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
			if ride.get("phase",-1) == SELECTING:
				_finish(peer)


func _call(peer: int, player: Node3D) -> void:
	var position := _xz(player.global_position)
	var edge: Dictionary = world.city.get_parent().roads.travel.start_edge(position)
	if edge.is_empty() or position.distance_to(edge.at) > MAX_ROAD_DISTANCE:
		_feedback(peer,"Hier gibt es keine erreichbare Straße für das Taxi.")
		return
	var population: Node3D = world.population
	var stop: Dictionary = population._response_stop(null,player.global_position)
	if stop.is_empty():
		_feedback(peer,"Für das Taxi ist kein freier Halteplatz verfügbar.")
		return
	var heading: Vector2 = edge.direction
	var across: Vector2 = (stop.approach - edge.at).normalized()
	var approach := -heading if across.dot(heading) > 0 else heading
	for distance in [55.0,80.0,38.0]:
		var origin: Vector2 = edge.at - approach * distance
		var route: Array = _route(origin,stop)
		if route.size() < 3:
			continue
		var first: Vector2 = route[0].at
		var next: Vector2 = route[1].at
		var direction := first.direction_to(next)
		var at: Vector3 = population._ground(first)
		var pose := Transform3D(Basis(Vector3.UP,atan2(-direction.x,-direction.y)),at)
		if not SpawnSpace.clear_at(self,pose,world.players,null):
			continue
		_spawn(peer,pose)
		if not multiplayer.get_peers().is_empty():
			_spawn.rpc(peer,pose)
		rides[peer] = {"car":cars[peer],"phase":PICKUP,"driving":route,"step":1,
			"committed":false,"deadline":Time.get_ticks_msec()+120000}
		_feedback(peer,"Taxi bestellt. Es hält an der nächsten Straße.")
		return
	_feedback(peer,"Ein Taxi konnte gerade nicht ausrücken.")


func _route(from: Vector2, stop: Dictionary) -> Array:
	var route: Array = world.city.get_parent().roads.travel.route(from,stop.approach)
	if not route.is_empty():
		route.append(world.population._car_waypoint(stop.at))
	return route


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
	var route := [] if stop.is_empty() else _route(_xz(ride.car.global_position),stop)
	if route.size() < 2:
		_feedback(peer,"Für dieses Ziel ist keine Taxiroute verfügbar.")
		return
	ride.driving = route
	ride.step = 0
	ride.committed = false
	ride.phase = DRIVING
	ride.deadline = Time.get_ticks_msec()+600000
	_publish_state(peer,DRIVING)
	_feedback(peer,"Die Fahrt beginnt.")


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
		if not player or player.health <= 0 or Time.get_ticks_msec() > ride.deadline or ride.car.wrecked:
			_finish(peer)
			continue
		if ride.phase not in [PICKUP,DRIVING]:
			continue
		if world.population._drive(ride,delta,11.0,PackedVector2Array()):
			ride.car.speed = 0.0
			if ride.phase == PICKUP:
				ride.phase = WAITING
				ride.deadline = Time.get_ticks_msec()+180000
				_publish_state(peer,WAITING)
				_feedback(peer,"Dein Taxi wartet. Steige hinten ein.")
			else:
				_feedback(peer,"Du bist am Ziel.")
				_finish(peer)
				continue
		if _network_tick <= 0.0 and not multiplayer.get_peers().is_empty():
			_move_taxi.rpc(peer,ride.car.global_transform,ride.car.speed)
	if _network_tick <= 0.0:
		_network_tick = 0.08


@rpc("authority","call_remote","unreliable_ordered")
func _move_taxi(peer: int, pose: Transform3D, speed: float) -> void:
	var car: Node3D = cars.get(peer)
	if is_instance_valid(car):
		_remote_poses[peer] = pose
		car.speed = speed


func _publish_state(peer: int, phase: int) -> void:
	_state(peer,phase)
	if not multiplayer.get_peers().is_empty():
		_state.rpc(peer,phase)


@rpc("authority","call_remote","reliable")
func _state(peer: int, phase: int) -> void:
	var car: Node3D = cars.get(peer)
	if not car:
		return
	car.set_meta("taxi_phase",phase)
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


func _can_board(player: Node3D, peer: int) -> bool:
	var car: Node3D = cars.get(peer)
	if not is_instance_valid(car) or car.get_meta("taxi_phase",-1) != WAITING:
		return false
	var position: Vector3 = car.to_local(player.global_position)
	return absf(position.x) <= BOARD_REACH and absf(position.y) < 1.8 and position.z > -0.15 and position.z < 2.45


func prompt(player: Node3D, peer: int) -> String:
	return "Hinten ins Taxi einsteigen" if is_instance_valid(player) and _can_board(player,peer) else ""


func board(player: Node3D) -> bool:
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
	if is_instance_valid(car) and ride.phase in [SELECTING,DRIVING]:
		var beside: Vector3 = car.to_global(Vector3(1.9,0,0.92))
		exit = world.population._ground(_xz(beside)) + Vector3.UP*0.82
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


func reset() -> void:
	for peer: int in cars.keys():
		_remove(peer,Vector3.INF)
	rides.clear()


func sync_peer(peer: int) -> void:
	for id: int in rides:
		_spawn.rpc_id(peer,id,rides[id].car.global_transform)
		_state.rpc_id(peer,id,rides[id].phase)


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
