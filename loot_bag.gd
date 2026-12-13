extends Node3D

const Props := preload("res://prop_mesh.gd")
const Storage := preload("res://loot_bag_storage.gd")
const ITEM := &"loot_bag"
var storage := Storage.new()
var holder := 0
var vehicle_path := NodePath()
var start := Vector3.ZERO
var _last_at := Vector3.ZERO
var _interaction: Area3D
var _vehicle: Node3D
var _check := 0.0


func _ready() -> void:
	start = global_position
	_last_at = start
	add_to_group("loot_bags")
	preload("res://item_models.gd").build(self,ITEM)
	Props.box(self,Vector3(0.19,0.06,0.032),Vector3(0,0.14,0),Props.material("#212821"))
	_interaction = Props.area(self,Vector3(0.62,0.40,0.47),Vector3.ZERO,StringName(name))
	add_to_group(StringName(name))
	storage.name = "Storage"
	add_child(storage)


func world_site() -> Node3D:
	return get_parent()


func cargo_position() -> Vector3:
	return Vector3(0,0.10,0)


func nearby(player: Node3D) -> bool:
	return is_instance_valid(player) and player.health>0 and player.car_pose<0.03 and player.global_position.distance_to(global_position)<3.2


func reset() -> void:
	_vehicle = null
	storage.snapshot([],0)
	_sync_state(0,NodePath(),start)


func sync_peer(peer: int) -> void:
	_sync_state.rpc_id(peer,holder,vehicle_path,global_position)
	storage.snapshot.rpc_id(peer,storage.inventory.slots,storage.revision)


func request(action: StringName, path := NodePath()) -> void:
	if multiplayer.is_server():
		_use(multiplayer.get_unique_id(),action,path)
	else:
		_request.rpc_id(1,action,path)


@rpc("any_peer","call_remote","reliable")
func _request(action: StringName, path: NodePath) -> void:
	if multiplayer.is_server():
		_use(multiplayer.get_remote_sender_id(),action,path)


func _use(peer: int, action: StringName, path: NodePath) -> void:
	var player = world_site()._pickup_player(peer)
	if not player or player.health<=0 or player.car_pose>=0.03:
		return
	if action==&"drop":
		if holder==peer:
			_set_state(0,NodePath(),_drop_position(player.global_position-player.global_basis.z*0.85))
		return
	var car := get_node_or_null(path) if not path.is_empty() else null
	if action==&"deposit":
		if holder==peer and car in world_site().get_parent().market.vans.values() and car.trunk.accessible(player):
			_deposit_contents(peer,car.trunk)
		return
	if action in [&"take",&"retrieve"] and peer==multiplayer.get_unique_id() and player.gear.carrying_cargo():
		return
	if action==&"take":
		if holder==0 and vehicle_path.is_empty() and nearby(player) and not world_site().held_loot_bag(peer):
			_set_state(peer,NodePath(),global_position)
	elif car and car.is_in_group("county_vehicle") and car.trunk.accessible(player):
		if action==&"stow" and holder==peer and not world_site().stowed_loot_bag(path):
			_vehicle = car
			_set_state(0,path,car.global_position)
		elif action==&"retrieve" and vehicle_path==path and not world_site().held_loot_bag(peer):
			_vehicle = null
			_set_state(peer,NodePath(),car.global_position)


func _deposit_contents(peer: int, trunk: Node) -> void:
	var moved := false
	for index in range(storage.inventory.slots.size()-1,-1,-1):
		var slot: Dictionary = storage.inventory.slots[index]
		var state: Dictionary = slot.get("weapon_state",{}).duplicate(true)
		if slot.has("provenance"):
			state["loot_token"] = slot.provenance
		if trunk.accept_loot(peer,slot.item,state,slot.quantity):
			storage.inventory.slots.remove_at(index)
			moved = true
	if moved:
		storage._publish()

func _drop_position(at: Vector3) -> Vector3:
	var hit: Dictionary = world_site()._ray(at+Vector3.UP*0.5,at-Vector3.UP*3.0)
	return hit.position+Vector3.UP*0.15 if not hit.is_empty() else at


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_check -= delta
	if _check>0.0:
		return
	_check = 0.20
	if holder!=0:
		var player = world_site()._pickup_player(holder)
		if player:
			_last_at = player.global_position
		if not player or player.health<=0:
			_set_state(0,NodePath(),_drop_position(_last_at))
	elif not vehicle_path.is_empty():
		if is_instance_valid(_vehicle):
			_last_at = _vehicle.to_global(_vehicle.cargo_position()+Vector3.BACK)
		if not is_instance_valid(_vehicle) or _vehicle.wrecked:
			_vehicle = null
			_set_state(0,NodePath(),_drop_position(_last_at))


func _set_state(peer: int, path: NodePath, at: Vector3) -> void:
	_sync_state(peer,path,at)
	if not multiplayer.get_peers().is_empty():
		_sync_state.rpc(peer,path,at)


@rpc("authority","call_remote","reliable")
func _sync_state(peer: int, path: NodePath, at: Vector3) -> void:
	var local := multiplayer.get_unique_id()
	var was_local := holder==local
	holder = peer
	vehicle_path = path
	global_position = at
	_last_at = at
	visible = holder==0 and vehicle_path.is_empty()
	_interaction.set_deferred("collision_layer",2 if visible else 0)
	var player = world_site()._pickup_player(local)
	if player and (was_local or holder==local):
		if holder==local:
			player.gear.equipped = false
			player.gear.rig.set_equipped(false)
			player.gear._set_carried_item(ITEM)
		elif player.gear.held_item==ITEM:
			player.gear._set_carried_item(&"")
		player.gear._refresh()
	var menu = world_site().get_parent().field_menu
	if is_instance_valid(menu) and menu.visible and menu.trunk:
		menu._populate()
