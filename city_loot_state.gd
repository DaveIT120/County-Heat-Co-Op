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
	var security = get_parent().get_parent().security
	if fixture.kind=="deposit_locker" and fixture.opened:
		return
	if fixture.kind=="vault":
		security.open_keypad(fixture)
		return
	var crime = get_parent().get_parent().crime
	if fixture.has_meta("casino_stockroom") and not fixture.opened and not crime.masked(multiplayer.get_unique_id()):
		gear.notice("Maske aufsetzen, um das Getränkelager zu öffnen.")
		return
	if fixture.kind != "door" and fixture.reward != &"" and crime.viable(security.owner_of(fixture)) and not crime.masked(multiplayer.get_unique_id()):
		gear.notice("Maske aufsetzen, um die Beute zu nehmen.")
		return
	if security and security.is_locked(fixture) and not (fixture.kind == "safe" and has_key):
		if (fixture.has_meta("bank_gate") or fixture.kind=="deposit_locker") and not has_pick:
			gear.notice("Dietrich benötigt.")
			return
		security.begin_lock(action,gear)
		return
	if not fixture.opened and (fixture.kind in ["closet","cabinet","drawer","vent"] or (fixture.kind=="safe" and not security.is_locked(fixture))):
		security.begin_timed(action)
		return
	if multiplayer.is_server():
		use(multiplayer.get_unique_id(),action,has_key,has_pick)
	else:
		request.rpc_id(1,action,has_key,has_pick)

@rpc("any_peer","call_remote","reliable")
func request(action: StringName, has_key: bool, has_pick := false) -> void:
	if multiplayer.is_server():
		use(multiplayer.get_remote_sender_id(),action,has_key,has_pick)

func use(peer: int,action: StringName,has_key: bool,has_pick := false,solved := false) -> void:
	var actor = get_parent()._pickup_player(peer)
	var prop = get_tree().get_first_node_in_group(action)
	if actor == null or prop == null or prop.has_meta("casino_entrance") or not str(action).begins_with("interior_"):
		return
	if prop.kind=="vault":
		return
	if actor.global_position.distance_to(prop.global_position) > 4.5:
		return
	var world := get_parent().get_parent()
	if world.security and world.security.is_locked(prop) and not solved and not (prop.kind == "safe" and has_key):
		return
	if prop.kind == "safe" and not states.has(action) and not has_key and not solved:
		if not has_pick:
			return
		if peer == multiplayer.get_unique_id():
			_consume_pick()
		else:
			_consume_pick.rpc_id(peer)
	activate(prop,peer)


@rpc("authority","call_remote","reliable")
func _consume_pick() -> void:
	var player = get_parent()._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.inventory.remove(&"lockpick",1)
		player.gear._refresh()

func activate(prop, peer := 0) -> void:
	var world := get_parent().get_parent()
	if peer != 0 and prop.reward != &"" and world.crime and world.security:
		if world.crime.viable(world.security.owner_of(prop)) and not world.crime.masked(peer):
			return
	if prop.has_meta("casino_stockroom") and not prop.opened and not world.crime.masked(peer):
		return
	var previous: int = states.get(prop.action,0)
	if previous == 1 and (not prop.door or prop.kind=="deposit_locker"):
		return
	var value := 2 if previous == 1 else 1
	_apply(prop.action,value)
	if not multiplayer.get_peers().is_empty():
		_apply.rpc(prop.action,value)
	if previous==0 and prop.kind=="vase":
		world.security.hear(prop.global_position+Vector3.UP*0.52,10.5,peer)
	if previous == 0 and prop.reward != &"":
		# Roll once on the host. Replicas receive the resulting pickup through spawn_collectible.
		if prop.has_meta("locker_loot"):
			var pool: Array = prop.get_meta("locker_loot")
			prop.reward = pool.pick_random()
		var at: Vector3 = prop.global_position if prop.kind=="loose" else prop.to_global(Vector3(0,0.27,0.55))
		if prop.has_meta("loot_shelf"):
			var shelf: float = prop.get_meta("loot_shelf")
			var item: Dictionary = preload("res://weapon_catalog.gd").item(prop.reward)
			if not preload("res://city_valuables.gd").bulky(prop.reward) and item.get("size",Vector2i.ONE)==Vector2i.ONE:
				at = prop.to_global(Vector3(0,shelf,.10))
		var token: Dictionary = world.crime.stamp_loot(world.security.owner_of(prop),prop)
		if is_instance_valid(world.bar.cast):
			world.bar.cast.loot_taken(world.security.owner_of(prop))
		var pickup: StringName = get_parent().spawn_collectible(prop.reward,1,{"loot_token":token} if not token.is_empty() else {},at)
		# Mit etwas Glück liegt noch ein Anbauteil fürs Auto dabei.
		if prop.kind!="loose":
			var owner_site: Node = world.security.owner_of(prop)
			var tuned: StringName = preload("res://car_mods.gd").find(str(owner_site.get_meta("kind","")) if is_instance_valid(owner_site) else "")
			if tuned!=&"":
				get_parent().spawn_collectible(tuned,1,{},at+prop.global_basis.orthonormalized()*Vector3(0.42,0.12,0.30))
		if prop.has_meta("bonus_loot"):
			var extras: Array = prop.get_meta("bonus_loot")
			for i in extras.size():
				var drop: Vector3 = at + prop.global_basis.orthonormalized()*Vector3((i-1.5)*0.43,0,0.82)
				var extra_token: Dictionary = world.crime.stamp_loot(world.security.owner_of(prop),prop)
				extra_token.item = extras[i]
				get_parent().spawn_collectible(extras[i],1,{"loot_token":extra_token},drop)
		if prop.kind=="loose" and peer>0:
			if peer==multiplayer.get_unique_id():
				get_parent().collect_spawned(pickup)
			else:
				get_parent().collect_spawned.rpc_id(peer,pickup)


func set_casino_entrance(action: StringName, opened: bool) -> void:
	if multiplayer.is_server():
		_set_casino_entrance(multiplayer.get_unique_id(),action,opened)
	else:
		_request_casino_entrance.rpc_id(1,action,opened)


@rpc("any_peer","call_remote","reliable")
func _request_casino_entrance(action: StringName, opened: bool) -> void:
	_set_casino_entrance(multiplayer.get_remote_sender_id(),action,opened)


func _set_casino_entrance(peer: int, action: StringName, opened: bool) -> void:
	if not multiplayer.is_server():
		return
	var player: Node3D = get_parent()._pickup_player(peer)
	var door := get_tree().get_first_node_in_group(action) as Node3D
	if not player or not door or not door.has_meta("casino_entrance"):
		return
	if door.global_position.distance_squared_to(player.global_position) > 4.5 * 4.5 or door.opened == opened:
		return
	if opened and door.to_local(player.global_position).z <= 0.0:
		return
	var value := 1 if opened else 2
	_apply(action,value)
	if not multiplayer.get_peers().is_empty():
		_apply.rpc(action,value)


func open_response_door(prop: Node3D) -> void:
	if prop.has_meta("bank_gate") or prop.has_meta("casino_entrance"):
		return
	if not multiplayer.is_server() or states.get(prop.action,0)==1:
		prop.apply(1)
		return
	_apply(prop.action,1)
	if not multiplayer.get_peers().is_empty():
		_apply.rpc(prop.action,1)

@rpc("authority","call_remote","reliable")
func _apply(action: StringName,value: int) -> void:
	states[action] = value
	var prop = get_tree().get_first_node_in_group(action)
	if prop:
		prop.apply(value)
		if value>0 and prop.kind!="loose":
			var sound := &"glass" if prop.kind=="vase" else &"lockpick"
			preload("res://field_audio.gd").play_at(get_parent(),sound,prop.global_position,15.0)

@rpc("authority","call_remote","reliable")
func snapshot(entries: Dictionary) -> void:
	for action in entries:
		_apply(action,entries[action])
