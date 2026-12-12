extends Node3D

const Bus := preload("res://county_transit_vehicle.gd")
const Props := preload("res://prop_mesh.gd")
const FARE := 2
const DWELL := 11.0
const SEATS := 8
var world: Node3D
var lines: Array[Dictionary] = []
var riders := {}
var _roads: Node3D
var _land: Node3D
var _sync_at := 0.0
var _traffic: Array[Node] = []
var _traffic_at := 0.0


func setup(host: Node3D) -> void:
	world = host
	_land = world.get_node("Landscape")
	_roads = _land.roads
	# Stops are on blocks, away from crosswalks. The tram uses the centre of its avenue.
	_line("B1", "Innenstadt • Ring", false, [Vector2(-65,34),Vector2(64,34),Vector2(151,34),Vector2(151,117),Vector2(64,117),Vector2(-65,117),Vector2(-65,34)], ["Zentrum","Marktstraße","Parkallee","Ostpark","Rathaus","Westpark"])
	_line("T1", "Zentrum ↔ Gewerbe", true, [Vector2(-235,34),Vector2(-140,34),Vector2(-65,34),Vector2(64,34),Vector2(151,34),Vector2(257,34),Vector2(392,34)], ["West","Lindenstraße","Zentrum","Marktstraße","Ost","Gewerbe"])
	reset_session()


func _line(code: String, title: String, tram: bool, junctions: Array, names: Array) -> void:
	var route: Array[Dictionary] = []
	var stops: Array[Dictionary] = []
	var road_ids: Dictionary = _roads.travel.point_ids
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_count := 0
	var edges := junctions.size() - 1
	# A tram returns on the same pair of rails. The bus stays in the right lane on its circuit.
	for i in (edges * 2 if tram else edges):
		var reverse := i >= edges
		var edge := 2 * edges - 1 - i if reverse else i
		var start: Vector2 = _roads._junction(junctions[edge+1 if reverse else edge].x, junctions[edge+1 if reverse else edge].y)
		var end: Vector2 = _roads._junction(junctions[edge if reverse else edge+1].x, junctions[edge if reverse else edge+1].y)
		if not road_ids.has(start) or not road_ids.has(end):
			return
		var curve: PackedVector2Array = _roads.travel.lanes[Vector2i(road_ids[start],road_ids[end])]
		var middle := curve.size() / 2
		for j in range(1, curve.size() - 1):
			var direction := curve[j-1].direction_to(curve[j+1])
			var normal := -direction.orthogonal()
			var point := curve[j] + normal * (0.0 if tram else 3.2)
			if j == middle:
				var at := point + normal * (2.55 if tram else 3.05) + direction * 2.45
				var stop := {"name": names[edge], "at": at, "index": route.size()}
				stops.append(stop)
				_add_waypoint(route, point, direction, stops.size()-1)
			elif j == curve.size() - 2 and _roads.travel.intersections.has(end):
				var incoming := curve[curve.size()-2].direction_to(end)
				var offset := 22.4 if tram else 21.0
				_add_waypoint(route, end - incoming * offset - incoming.orthogonal() * (0.0 if tram else 3.2), incoming, -1, true)
			elif curve[j].distance_to(start) > 10.0 and curve[j].distance_to(end) > 24.0:
				_add_waypoint(route, point, direction)
		if not tram:
			var leaving: Vector2 = _roads._junction(junctions[(i+2)%edges].x, junctions[(i+2)%edges].y)
			var incoming := curve[curve.size()-2].direction_to(end)
			var outgoing := end.direction_to(leaving)
			_add_waypoint(route, end - incoming * 4.0 - incoming.orthogonal() * 3.2 - outgoing.orthogonal() * 1.1, incoming)
			_add_waypoint(route, end + outgoing * 5.0 - outgoing.orthogonal() * 3.2, outgoing)
		if tram and not reverse:
			for j in curve.size() - 1:
				var a := curve[j]
				var b := curve[j+1]
				var na := curve[maxi(0,j-1)].direction_to(b).orthogonal() * -1.0
				var nb := a.direction_to(curve[mini(curve.size()-1,j+2)]).orthogonal() * -1.0
				for offset in [-0.72, 0.72]:
					_rail(rails,a,b,na,nb,float(offset))
					rail_count += 1
	if route.size() < 3 or stops.is_empty():
		return
	var vehicle := Bus.new()
	vehicle.name = code
	vehicle.line_name = code
	add_child(vehicle)
	vehicle.build(tram)
	for stop in stops:
		_stop_sign(code, stop)
	if rail_count > 0:
		rails.generate_normals()
		var track := MeshInstance3D.new()
		track.name = "TramTracks"
		track.mesh = rails.commit()
		track.material_override = Props.material("#777d81", 0.65, 0.42)
		add_child(track)
	lines.append({"code": code, "title": title, "tram": tram, "stops": stops, "route": route,
		"car": vehicle, "step": 0, "stop": -1, "dwell": 0.0, "speed": 0.0,
		"position": Vector2.ZERO, "heading": 0.0, "display": Vector2.ZERO, "display_yaw": 0.0})


func _add_waypoint(route: Array[Dictionary], at: Vector2, direction: Vector2, stop := -1, controlled := false) -> void:
	route.append({"at": at, "direction": direction, "stop": stop, "controlled": controlled})


func _rail(surface: SurfaceTool, a: Vector2, b: Vector2, na: Vector2, nb: Vector2, offset: float) -> void:
	var left := _ground(a + na * (offset - 0.047), 0.091)
	var right := _ground(b + nb * (offset - 0.047), 0.091)
	var back := _ground(a + na * (offset + 0.047), 0.091)
	var end := _ground(b + nb * (offset + 0.047), 0.091)
	for point in [left,right,back,right,end,back]:
		surface.add_vertex(point)


func _stop_sign(code: String, stop: Dictionary) -> void:
	var post := Node3D.new()
	post.position = _ground(stop.at, 0.22)
	add_child(post)
	Props.cylinder(post, 0.06, 2.4, Vector3.UP * 1.2, Props.material("#596a72"))
	var sign := Label3D.new()
	sign.text = "%s  %s" % [code,stop.name]
	sign.font_size = 44
	sign.pixel_size = 0.006
	sign.position.y = 2.42
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end = 70
	post.add_child(sign)


func _ground(at: Vector2, lift: float) -> Vector3:
	return Vector3(at.x, _land._ground_y(at.x, at.y) + lift, at.y)


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	if multiplayer.is_server():
		_traffic_at -= delta
		if _traffic_at <= 0.0:
			_traffic_at = 0.25
			_traffic = get_tree().get_nodes_in_group("county_vehicle")
		for line in lines:
			_drive(line, delta)
		for id in riders.keys():
			var player: Node3D = world.players.get_node_or_null(str(id))
			if not player or player.health <= 0:
				_clear_ride(id, Vector3.INF)
		_sync_at -= delta
		if _sync_at <= 0.0 and not multiplayer.get_peers().is_empty():
			_sync_at = 0.10
			var snapshot := []
			for line in lines:
				snapshot.append([line.position,line.heading,line.stop,line.dwell,line.step,line.speed])
			_receive_lines.rpc(snapshot)
	for line in lines:
		var factor := 1.0 if multiplayer.is_server() else 1.0 - exp(-12.0 * delta)
		line.display = line.display.lerp(line.position, factor)
		line.display_yaw = lerp_angle(line.display_yaw, line.heading, factor)
		_place(line)


func _place(line: Dictionary) -> void:
	var vehicle: Bus = line.car
	vehicle.position = _ground(line.display, 0.08)
	vehicle.rotation.y = line.display_yaw
	vehicle.doors_open = line.stop >= 0 and line.dwell > 0.7
	vehicle.update_doors(get_physics_process_delta_time())


func _drive(line: Dictionary, delta: float) -> void:
	if line.stop >= 0:
		line.dwell -= delta
		if line.dwell > 0.0:
			return
		line.stop = -1
	var point: Dictionary = line.route[line.step]
	var from: Vector2 = line.position
	var distance: float = from.distance_to(point.at)
	var direction: Vector2 = from.direction_to(point.at) if distance > 0.02 else point.direction
	var east := absf(point.direction.x) > absf(point.direction.y)
	var wait: bool = point.controlled and not world.clock.cars_may_cross(east)
	var limit := 9.5 if line.tram else 8.0
	if point.stop >= 0 or wait:
		limit = minf(limit, sqrt(7.0 * distance))
	var blocked := _blocked(line, direction)
	line.speed = move_toward(float(line.speed), 0.0 if blocked else limit, delta * (8.0 if blocked else 3.8))
	if not blocked:
		line.position = from.move_toward(point.at, line.speed * delta)
	var target_yaw := atan2(-direction.x, -direction.y)
	line.heading = lerp_angle(float(line.heading), target_yaw, 1.0 - exp(-4.5 * delta))
	if (line.position as Vector2).distance_squared_to(point.at) > 0.03 or wait:
		return
	if point.stop >= 0:
		line.heading = atan2(-point.direction.x, -point.direction.y)
		line.speed = 0.0
		line.stop = point.stop
		line.dwell = DWELL
	line.step = (line.step + 1) % line.route.size()


func _blocked(line: Dictionary, direction: Vector2) -> bool:
	var car: Bus = line.car
	for other_line in lines:
		var other: Node3D = other_line.car
		if other != car and _in_front(line, direction, other.global_position, 2.4 if not line.tram else 1.65):
			return true
	for other in _traffic:
		if is_instance_valid(other) and absf(car.global_position.y-other.global_position.y) < 2.0 and _in_front(line, direction, other.global_position, 2.35):
			return true
	for player in world.players.get_children():
		if not riders.has(player.get_multiplayer_authority()) and player.health > 0 and absf(car.global_position.y-player.global_position.y) < 2.0 and _in_front(line, direction, player.global_position, 1.65):
			return true
	return false


func _in_front(line: Dictionary, direction: Vector2, target: Vector3, width: float) -> bool:
	var offset: Vector2 = Vector2(target.x, target.z) - line.position
	var ahead := offset.dot(direction)
	return ahead > 0.0 and ahead < line.car.length_m * 0.5 + 2.1 + line.speed * 0.32 and absf(offset.cross(direction)) < width


func reset_session() -> void:
	riders.clear()
	for line in lines:
		line.stop = 0
		line.dwell = DWELL
		var stop: Dictionary = line.stops[0]
		var point: Dictionary = line.route[stop.index]
		line.step = int(stop.index) + 1
		line.position = point.at
		line.display = point.at
		line.heading = atan2(-point.direction.x, -point.direction.y)
		line.display_yaw = line.heading
		line.speed = 0.0
		_place(line)


func _available(player: Node3D) -> int:
	for index in lines.size():
		var line := lines[index]
		if line.stop >= 0 and line.dwell > 0.9 and player.global_position.distance_to(line.car.boarding_point()) < 2.65:
			return index
	return -1


func prompt(player: Node3D, peer: int) -> String:
	if riders.has(peer):
		var line: Dictionary = lines[riders[peer].x]
		return "%s   %s" % [line.code, "Aussteigen" if line.stop >= 0 and line.dwell > 0.9 else "Nächster Halt: " + stop_name(line)]
	if player.car_pose <= 0.03 and _available(player) >= 0:
		return "Einsteigen · %d $" % FARE
	return ""


func stop_name(line: Dictionary) -> String:
	if line.stop >= 0:
		return line.stops[line.stop].name
	for offset in line.route.size():
		var point: Dictionary = line.route[(line.step + offset) % line.route.size()]
		if point.stop >= 0:
			return line.stops[point.stop].name
	return ""


func eta(line: Dictionary, index: int) -> int:
	if line.stop == index:
		return 0
	var distance := 0.0
	var dwell := maxf(0.0, float(line.dwell)) if line.stop >= 0 else 0.0
	var from: Vector2 = line.position
	for offset in line.route.size():
		var point: Dictionary = line.route[(line.step + offset) % line.route.size()]
		distance += from.distance_to(point.at)
		from = point.at
		if point.stop == index:
			break
		if point.stop >= 0:
			dwell += DWELL
	return ceili(distance / (9.5 if line.tram else 8.0) + dwell)


func interact() -> void:
	if multiplayer.is_server():
		_use(multiplayer.get_unique_id())
	else:
		_request_use.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_use() -> void:
	if multiplayer.is_server() and world.in_game:
		_use(multiplayer.get_remote_sender_id())


func _use(peer: int) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if not player or player.health <= 0:
		return
	if riders.has(peer):
		var line: Dictionary = lines[riders[peer].x]
		if line.stop >= 0 and line.dwell > 0.9:
			_clear_ride(peer, line.car.boarding_point() + Vector3.UP * 0.87)
		return
	if player.car_pose > 0.03 or world.field_site.driven_car(peer):
		return
	var index := _available(player)
	if index < 0:
		return
	var wallet: Dictionary = world.market.account(peer)
	if wallet.money < FARE:
		_feedback(peer, "Fahrt kostet %d $. Guthaben zu niedrig." % FARE)
		return
	for seat in SEATS:
		var assignment := Vector2i(index, seat)
		if assignment in riders.values():
			continue
		wallet.money -= FARE
		world.market._publish(peer,wallet)
		_publish_ride(peer, assignment, Vector3.INF)
		return
	_feedback(peer, "Dieses Fahrzeug ist voll.")


func _feedback(peer: int, message: String) -> void:
	if peer == multiplayer.get_unique_id():
		_show_feedback(message)
	else:
		_show_feedback.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _show_feedback(message: String) -> void:
	world.hint.text = message
	get_tree().create_timer(2.4).timeout.connect(world._refresh_hint)


func _clear_ride(peer: int, exit_at: Vector3) -> void:
	_publish_ride(peer, Vector2i(-1, -1), exit_at)


func _publish_ride(peer: int, assignment: Vector2i, exit_at: Vector3) -> void:
	_receive_ride(peer, assignment, exit_at)
	if peer in multiplayer.get_peers():
		_receive_ride.rpc_id(peer, peer, assignment, exit_at)


@rpc("authority","call_remote","reliable")
func _receive_ride(peer: int, assignment: Vector2i, exit_at: Vector3) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if assignment.x >= 0:
		riders[peer] = assignment
	else:
		riders.erase(peer)
	if player and peer == multiplayer.get_unique_id():
		player.set_transit_seat(assignment, exit_at)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_lines(snapshot: Array) -> void:
	for i in mini(lines.size(), snapshot.size()):
		var state: Array = snapshot[i]
		var line := lines[i]
		line.position = state[0]
		line.heading = state[1]
		line.stop = state[2]
		line.dwell = state[3]
		line.step = state[4]
		line.speed = state[5]
