extends Node

signal changed
const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")
var inventory := Inventory.new()
var revision := 0
var cabin := false
var _claim: Dictionary = {}


func is_black_market() -> bool:
	return false


func _ready() -> void:
	inventory.allow_bulky = not cabin
	if cabin:
		inventory.width = 3
		inventory.height = 1

func _cargo_position() -> Vector3:
	return Vector3(0,0.83,1.8) if is_black_market() else get_parent().cargo_position()


func accessible(player: Node3D) -> bool:
	var car = get_parent()
	if car.has_meta("county_taxi"):
		return false
	if cabin:
		return player != null and not car.wrecked and car.driver_id == player.get_multiplayer_authority() and player.car_pose > 0.88
	return player != null and not car.wrecked and absf(car.speed)<0.6 and player.global_position.distance_to(car.to_global(_cargo_position()+Vector3(0,-0.03,0.2)))<4.2

func deposit(gear,index: int) -> void:
	if not accessible(gear.player):
		return
	var item: StringName
	var quantity := 1
	var state := {}
	if index == -1:
		if not gear.carrying_cargo():
			return
		item = gear.held_item
		state = gear.carried_state()
	else:
		if index < 0 or index >= gear.inventory.slots.size():
			return
		var slot: Dictionary = gear.inventory.slots[index]
		item = slot.item
		quantity = slot.quantity
		state = gear.transfer_state(slot)
	if not _can_deposit(gear.player.get_multiplayer_authority(),item,quantity,state):
		gear.notice("Nur kleine Gegenstände passen ins Handschuhfach." if cabin else "Kofferraum voll.")
		return
	if index == -1:
		gear._set_carried_item(&"")
		gear._refresh()
	else:
		gear.remove_for_transfer(index)
	if multiplayer.is_server():
		_store(multiplayer.get_unique_id(),item,quantity,state)
	else:
		request_store.rpc_id(1,item,quantity,state)

@rpc("any_peer","call_remote","reliable")
func request_store(item: StringName,quantity: int,state: Dictionary) -> void:
	if multiplayer.is_server():
		_store(multiplayer.get_remote_sender_id(),item,quantity,state)

func _store(peer: int,item: StringName,quantity: int,state: Dictionary) -> void:
	var site = get_parent().world_site()
	var player = site._pickup_player(peer)
	var spec := Catalog.item(item)
	if item==&"loot_bag" or player == null or spec.is_empty() or quantity < 1 or quantity > int(spec.stack):
		return
	state = site._pickup_weapon_state(item,state)
	# If the car moved or another player filled it in transit, return the reserved stack to the world.
	if not accessible(player) or not _fits(item, quantity):
		if cabin:
			if peer == multiplayer.get_unique_id():
				_return_small_stack(item, quantity,state.get("loot_token",{}))
			else:
				_return_small_stack.rpc_id(peer,item,quantity,state.get("loot_token",{}))
		else:
			site.spawn_collectible(item,quantity,state,player.global_position+Vector3.UP*0.25)
		return
	inventory.add(item,quantity,state.get("loot_token",{}))
	if Catalog.WEAPONS.has(item):
		inventory.slots.back()["weapon_state"] = state
	_publish()


func _can_deposit(_peer: int,item: StringName,quantity: int,_state: Dictionary) -> bool:
	return _fits(item,quantity)


func _fits(item: StringName, quantity: int) -> bool:
	return (not cabin or (Catalog.item(item).get("size", Vector2i.ONE) == Vector2i.ONE and not Catalog.Valuables.bulky(item))) and inventory.capacity_for(item) >= quantity


@rpc("authority", "call_remote", "reliable")
func _return_small_stack(item: StringName, quantity: int, token: Dictionary) -> void:
	var player = get_parent().world_site()._pickup_player(multiplayer.get_unique_id())
	if player != null:
		var amount: int = player.gear.inventory.add(item,quantity,token)
		if amount<quantity:
			get_parent().world_site().drop_item(player,item,quantity-amount,{"loot_token":token} if not token.is_empty() else {})
		player.gear._refresh()

func unload(cell: Vector2i,expected_revision: int) -> void:
	if multiplayer.is_server():
		_unload(multiplayer.get_unique_id(),cell,expected_revision)
	else:
		request_unload.rpc_id(1,cell,expected_revision)

@rpc("any_peer","call_remote","reliable")
func request_unload(cell: Vector2i,expected_revision: int) -> void:
	if multiplayer.is_server():
		_unload(multiplayer.get_remote_sender_id(),cell,expected_revision)

func _unload(peer: int,cell: Vector2i,expected_revision: int) -> void:
	var car = get_parent()
	var site = car.world_site()
	if not accessible(site._pickup_player(peer)) or revision != expected_revision:
		return
	var index := inventory.index_at(cell)
	if index < 0:
		return
	var slot := inventory.slots[index]
	if cabin:
		if not _claim.is_empty():
			return
		var player = site._pickup_player(peer)
		if peer == multiplayer.get_unique_id():
			_store_in_bag(player,slot.item,slot.quantity,cell,slot.get("provenance",{}))
		else:
			_claim = {"peer": peer, "slot": slot}
			_offer.rpc_id(peer,slot.item,slot.quantity,slot.get("provenance",{}))
		return
	inventory.slots.remove_at(index)
	var state: Dictionary = slot.get("weapon_state",{}).duplicate(true)
	if slot.has("provenance"):
		state["loot_token"] = slot.provenance
	site.spawn_collectible(slot.item,slot.quantity,state,car.to_global(_cargo_position()+Vector3(0,-0.08,0.9)))
	_publish()


func _store_in_bag(player: Node, item: StringName, quantity: int, cell: Vector2i, token: Dictionary) -> void:
	var amount: int = player.gear.inventory.add(item,quantity,token)
	inventory.remove_from_slot(inventory.index_at(cell), amount)
	player.gear._refresh()
	_publish()


@rpc("authority", "call_remote", "reliable")
func _offer(item: StringName, quantity: int, token: Dictionary) -> void:
	var player = get_parent().world_site()._pickup_player(multiplayer.get_unique_id())
	var amount: int = player.gear.inventory.add(item,quantity,token) if accessible(player) else 0
	if amount > 0:
		player.gear._refresh()
	_accept.rpc_id(1, amount)


@rpc("any_peer", "call_remote", "reliable")
func _accept(quantity: int) -> void:
	if not multiplayer.is_server() or _claim.get("peer") != multiplayer.get_remote_sender_id():
		return
	var index := inventory.slots.find(_claim.slot)
	inventory.remove_from_slot(index, quantity)
	_claim.clear()
	_publish()


func release(peer: int) -> void:
	if _claim.get("peer") == peer:
		_claim.clear()


func _publish() -> void:
	revision += 1
	if not multiplayer.get_peers().is_empty():
		snapshot.rpc(inventory.slots,revision)
	changed.emit()

@rpc("authority","call_remote","reliable")
func snapshot(slots: Array,version: int) -> void:
	_claim.clear()
	inventory.slots.assign(slots)
	revision = version
	changed.emit()
