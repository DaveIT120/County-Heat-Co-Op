extends Node

var states := {}

func _ready() -> void:
	add_to_group("city_loot_state")

func reset() -> void:
	for id in states:
		_apply(id,0)
	states.clear()

func interact(action: StringName,gear) -> void:
	var has_key: bool = gear.inventory.count(&"safe_key") > 0
	var has_pick: bool = gear.inventory.count(&"lockpick") > 0
	var fixture = get_tree().get_first_node_in_group(action)
	if fixture == null:
		return
	if fixture.kind == "safe" and not has_key and not has_pick and not states.has(action):
		gear.notice("Locked. Find a safe key or lockpick.")
		return
	if multiplayer.is_server():
		use(multiplayer.get_unique_id(),action,has_key,has_pick)
	else:
		request.rpc_id(1,action,has_key,has_pick)

@rpc("any_peer","call_remote","reliable")
func request(action: StringName, has_key: bool, has_pick := false) -> void:
	if multiplayer.is_server():
		use(multiplayer.get_remote_sender_id(),action,has_key,has_pick)

func use(peer: int,action: StringName,has_key: bool,has_pick := false) -> void:
	var actor = get_parent()._pickup_player(peer)
	var prop = get_tree().get_first_node_in_group(action)
	if actor == null or prop == null or not str(action).begins_with("interior_"):
		return
	if actor.global_position.distance_to(prop.global_position) > 4.5:
		return
	if prop.kind == "safe" and not states.has(action) and not has_key:
		if not has_pick:
			return
		if peer == multiplayer.get_unique_id():
			_consume_pick()
		else:
			_consume_pick.rpc_id(peer)
	activate(prop)
	if prop.kind != "door":
		get_parent().get_parent().population.report_suspicion(actor.global_position, peer)


@rpc("authority","call_remote","reliable")
func _consume_pick() -> void:
	var player = get_parent()._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.inventory.remove(&"lockpick",1)
		player.gear._refresh()

func activate(prop) -> void:
	var previous: int = states.get(prop.action,0)
	if previous == 1 and not prop.door:
		return
	var value := 2 if previous == 1 else 1
	_apply(prop.action,value)
	if not multiplayer.get_peers().is_empty():
		_apply.rpc(prop.action,value)
	if previous == 0 and prop.reward != &"":
		var at: Vector3 = prop.to_global(Vector3(0,0.5,0.85))
		get_parent().spawn_collectible(prop.reward,1,{},at)

@rpc("authority","call_remote","reliable")
func _apply(action: StringName,value: int) -> void:
	states[action] = value
	var prop = get_tree().get_first_node_in_group(action)
	if prop:
		prop.apply(value)

@rpc("authority","call_remote","reliable")
func snapshot(entries: Dictionary) -> void:
	for action in entries:
		_apply(action,entries[action])
