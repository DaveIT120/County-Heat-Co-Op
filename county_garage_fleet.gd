extends Node3D

const Sedan := preload("res://citizen_car.gd")
const Space := preload("res://vehicle_spawn_space.gd")
const CAR_LIMIT := 18
const LOAD_DISTANCE := 92.0
const UNLOAD_DISTANCE := 128.0

var world: Node3D
var _records := {}
var _spawner: MultiplayerSpawner


func setup(host: Node3D, homes: Array[Dictionary]) -> void:
	world = host
	var vehicles := Node3D.new()
	vehicles.name = "Vehicles"
	add_child(vehicles)
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "GarageSpawner"
	_spawner.spawn_path = NodePath("../Vehicles")
	_spawner.spawn_limit = CAR_LIMIT
	_spawner.spawn_function = _make_sedan
	add_child(_spawner)
	for record in homes:
		var home: Node3D = record.home
		if is_instance_valid(home.garage_bay):
			_register(String(home.name),home.garage_bay.global_transform,int(home.profile.seed),home)
	for site in world.city.get_children():
		if site.has_method("public_car_bays"):
			var bays: Array = site.public_car_bays()
			for i in bays.size():
				var id := "%s_Bay%d" % [site.name,i]
				_register(id,bays[i],hash(id),null)


func _register(id: String, pose: Transform3D, seed_value: int, home: Node3D) -> void:
	_records[id] = {"id":id,"home":home,"initial":pose,"pose":pose,"seed":seed_value,"car":null,"state":{}}


func _make_sedan(data: Dictionary) -> Node:
	var record: Dictionary = _records[data.home]
	var car := Sedan.new()
	car.name = "Sedan_" + data.home
	car.transform = data.pose
	car.ready.connect(_finish_spawn.bind(car,record,data.state))
	car.tree_exiting.connect(_show_proxy.bind(car,record))
	return car


func _finish_spawn(car: Sedan, record: Dictionary, state: Dictionary) -> void:
	record.car = car
	if record.home:
		record.home.parked_car = car
		record.home.garage_proxy.hide()
	car._initial_transform = record.initial
	car.build(record.seed)
	restore_state(car,state)


func restore_state(car: Node3D,state: Dictionary) -> void:
	if state.is_empty():
		return
	car._receive_condition(state.condition,state.fuel,false,state.tires,state.tire_parts,state.parts,state.burning,state.wrecked)
	car.trunk.snapshot(state.trunk,state.trunk_revision)
	car.glovebox.snapshot(state.glovebox,state.glovebox_revision)
	car.needs_hotwire = state.get("hotwire",false)
	car.player_owned = state.owned
	car.traffic_mode = not car.player_owned


func _show_proxy(car: Sedan, record: Dictionary) -> void:
	if record.car==car:
		record.car = null
	var home = record.home
	if not is_instance_valid(home):
		return
	if home.parked_car == car:
		home.parked_car = null
	if home.garage_proxy.is_inside_tree():
		if multiplayer.is_server():
			_position_proxy(record.id,record.pose,not record.state.get("wrecked",false))
		else:
			home.garage_proxy.show()


@rpc("authority","call_remote","reliable")
func _position_proxy(id: String, pose: Transform3D, shown: bool) -> void:
	if _records.has(id) and _records[id].home:
		var proxy: MeshInstance3D = _records[id].home.garage_proxy
		proxy.global_transform = pose
		proxy.visible = shown and not is_instance_valid(_records[id].home.parked_car)


func update(visitors: PackedVector3Array, actors: Dictionary, projected := {}) -> void:
	if not multiplayer.is_server():
		return
	var protected := {}
	for resident: Dictionary in actors.values():
		for key in ["car","parked"]:
			if is_instance_valid(resident.get(key)):
				protected[resident[key]] = true
	var occupied := 0
	var nearby := []
	var optional := []
	for id in _records:
		var record: Dictionary = _records[id]
		var car: Sedan = record.car
		if not is_instance_valid(car) and projected.has(id) and not record.state.get("owned",false) and not record.state.get("wrecked",false):
			record.pose = projected[id]
		var pose: Transform3D = car.global_transform if is_instance_valid(car) else record.pose
		var distance := INF
		for visitor in visitors:
			distance = minf(distance,visitor.distance_squared_to(pose.origin))
		if is_instance_valid(car):
			if car.despawned:
				_retire(record,car)
				continue
			if car.wrecked:
				occupied += 1
				continue
			if car.driver_id != 0 or car.burning or protected.has(car) or distance < UNLOAD_DISTANCE*UNLOAD_DISTANCE:
				occupied += 1
				if car.driver_id == 0 and not car.burning and not protected.has(car):
					optional.append([distance,record,car])
				continue
			_retire(record,car)
		if distance < LOAD_DISTANCE*LOAD_DISTANCE and not record.state.get("wrecked",false):
			nearby.append([distance,id])
	nearby.sort_custom(func(a,b): return a[0]<b[0])
	optional.sort_custom(func(a,b): return a[0]<b[0])
	for candidate in nearby:
		if occupied >= CAR_LIMIT and (optional.is_empty() or float(candidate[0])*1.5 >= float(optional.back()[0])):
			break
		var id: String = candidate[1]
		var record: Dictionary = _records[id]
		if not Space.clear_at(self,record.pose,world.players):
			continue
		if occupied >= CAR_LIMIT:
			var distant: Array = optional.pop_back()
			_retire(distant[1],distant[2])
			occupied -= 1
		var data := {"home":id,"pose":record.pose,"state":record.state}
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			$Vehicles.add_child(_make_sedan(data))
		else:
			_spawner.spawn(data)
		occupied += 1


func _retire(record: Dictionary, car: Sedan) -> void:
	record.pose = car.global_transform
	record.state = car_state(car)
	var id: String = record.id
	car.get_parent().remove_child(car)
	car.queue_free()
	if record.home and not multiplayer.get_peers().is_empty():
		_position_proxy.rpc(id,record.pose,not record.state.wrecked)


func reset_session() -> void:
	for id in _records:
		var record: Dictionary = _records[id]
		record.pose = record.initial
		record.state = {}
		var car: Sedan = record.car
		if is_instance_valid(car):
			car.get_parent().remove_child(car)
			car.queue_free()
		_position_proxy(id,record.pose,true)


func car_state(car: Node3D) -> Dictionary:
	return {"condition":car.condition,"fuel":car.fuel,"tires":car._wheel_health(),"tire_parts":car._wheel_parts(),
		"parts":car.installed_parts.duplicate(),"burning":car.burning,"wrecked":car.wrecked,"owned":car.player_owned,"hotwire":car.needs_hotwire,
		"trunk":car.trunk.inventory.slots.duplicate(true),"trunk_revision":car.trunk.revision,
		"glovebox":car.glovebox.inventory.slots.duplicate(true),"glovebox_revision":car.glovebox.revision}
