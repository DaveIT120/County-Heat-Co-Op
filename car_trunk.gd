extends Node

signal changed
const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")
var inventory := Inventory.new()
var revision := 0

func accessible(player: Node3D) -> bool:
	var car = get_parent()
	return player != null and not car.wrecked and absf(car.speed)<0.6 and player.global_position.distance_to(car.to_global(Vector3(0,0.8,2)))<4.2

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
	else:
		if index < 0 or index >= gear.inventory.slots.size():
			return
		var slot: Dictionary = gear.inventory.slots[index]
		item = slot.item
		quantity = slot.quantity
		state = gear._weapons.get(item,{}).duplicate(true)
	if inventory.capacity_for(item)<quantity:
		gear.notice("Trunk full")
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
	var site = get_parent().get_parent()
	var player = site._pickup_player(peer)
	var spec := Catalog.item(item)
	if player == null or spec.is_empty() or quantity < 1 or quantity > int(spec.stack):
		return
	state = site._pickup_weapon_state(item,state)
	# If the car moved or another player filled it in transit, return the reserved stack to the world.
	if not accessible(player) or inventory.capacity_for(item)<quantity:
		site.spawn_collectible(item,quantity,state,player.global_position+Vector3.UP*0.25)
		return
	inventory.add(item,quantity)
	if Catalog.WEAPONS.has(item):
		inventory.slots.back()["weapon_state"] = state
	_publish()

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
	var site = car.get_parent()
	if not accessible(site._pickup_player(peer)) or revision != expected_revision:
		return
	var index := inventory.index_at(cell)
	if index < 0:
		return
	var slot := inventory.slots[index]
	inventory.slots.remove_at(index)
	site.spawn_collectible(slot.item,slot.quantity,slot.get("weapon_state",{}),car.to_global(Vector3(0,0.75,2.7)))
	_publish()

func _publish() -> void:
	revision += 1
	if not multiplayer.get_peers().is_empty():
		snapshot.rpc(inventory.slots,revision)
	changed.emit()

@rpc("authority","call_remote","reliable")
func snapshot(slots: Array,version: int) -> void:
	inventory.slots.assign(slots)
	revision = version
	changed.emit()
