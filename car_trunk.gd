extends Node

## Laderaum eines Wagens. Größe je nach Wagentyp, in fünf Stufen ausbaubar (field_car.storage_level).
## Körper liegen als {"item":&"stowed_body","body":Kennung} darin (county_body_storage.gd).

signal changed
## Felder ab Werk. Jede Stufe hängt abwechselnd eine Spalte und eine Reihe an.
const ROOM := {"supercar":Vector2i(4,3),"sport":Vector2i(4,3),"hatchback":Vector2i(5,3),"muscle":Vector2i(5,4),"":Vector2i(6,4),
	"offroad":Vector2i(7,4),"wagon":Vector2i(7,5),"pickup":Vector2i(8,5),"van":Vector2i(8,6),"bigvan":Vector2i(10,6)}
const CABIN := [Vector2i(3,1),Vector2i(4,1),Vector2i(4,2),Vector2i(5,2),Vector2i(6,2)]
const TOP := 5
const PRICES := [0,0,150,350,700,1400]
const CABIN_PRICES := [0,0,60,140,280,560]
const BODY := &"stowed_body"
const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")
var inventory := Inventory.new()
var revision := 0
var cabin := false
var _claim: Dictionary = {}


static func room_of(style: String, level: int, small: bool) -> Vector2i:
	if small:
		return CABIN[clampi(level,1,TOP)-1]
	var steps := clampi(level,1,TOP)-1
	return (ROOM.get(style,ROOM[""]) as Vector2i)+Vector2i(ceili(steps/2.0),floori(steps/2.0))


## Größe an Wagen und Stufe anpassen. Was aus älteren Spielständen weiter draußen liegt, bleibt erreichbar.
func measure() -> void:
	var car := get_parent()
	if not car or not car.get("storage_level") is Vector2i:
		return
	var room := room_of(str(car.get("civilian_style")),car.storage_level.y if cabin else car.storage_level.x,cabin)
	for slot in inventory.slots:
		room = room.max(slot.cell+slot.size)
	inventory.width = room.x
	inventory.height = room.y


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
	measure()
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
	if not _claim.is_empty():
		return
	if slot.has("body"):
		site.get_parent().storage.unload_body(peer,car,slot.body)
		return
	# Alles wandert ins Inventar. Was nicht hineinpasst, bleibt liegen.
	var state: Dictionary = slot.get("weapon_state",{}).duplicate(true)
	if slot.has("provenance"):
		state["loot_token"] = slot.provenance
	if peer == multiplayer.get_unique_id():
		_taken(peer,cell,_store_in_bag(slot.item,slot.quantity,state),state)
	else:
		_claim = {"peer": peer, "slot": slot, "state": state}
		_offer.rpc_id(peer,slot.item,slot.quantity,state)


## Im selben Behälter verschieben, drehen oder zusammenlegen.
func arrange(from: Vector2i, to: Vector2i, turned: bool, expected_revision: int) -> void:
	if multiplayer.is_server():
		_arrange(multiplayer.get_unique_id(),from,to,turned,expected_revision)
	else:
		request_arrange.rpc_id(1,from,to,turned,expected_revision)


@rpc("any_peer","call_remote","reliable")
func request_arrange(from: Vector2i, to: Vector2i, turned: bool, expected_revision: int) -> void:
	if multiplayer.is_server():
		_arrange(multiplayer.get_remote_sender_id(),from,to,turned,expected_revision)


func _arrange(peer: int, from: Vector2i, to: Vector2i, turned: bool, expected_revision: int) -> void:
	if not accessible(get_parent().world_site()._pickup_player(peer)) or revision!=expected_revision or not _claim.is_empty():
		return
	var index := inventory.index_at(from)
	if inventory.move_slot(index,to,turned) or not turned and inventory.merge_slot(index,to):
		_publish()


func _taken(peer: int, cell: Vector2i, amount: int, state: Dictionary) -> void:
	inventory.remove_from_slot(inventory.index_at(cell),amount)
	if amount>0 and state.has("loot_token"):
		get_parent().world_site().get_parent().crime.loot_taken(peer,state)
	_publish()


func _store_in_bag(item: StringName, quantity: int, state: Dictionary) -> int:
	var player = get_parent().world_site()._pickup_player(multiplayer.get_unique_id())
	return player.gear.receive_stack(item,quantity,state) if accessible(player) else 0


@rpc("authority", "call_remote", "reliable")
func _offer(item: StringName, quantity: int, state: Dictionary) -> void:
	_accept.rpc_id(1, _store_in_bag(item,quantity,state))


@rpc("any_peer", "call_remote", "reliable")
func _accept(quantity: int) -> void:
	if not multiplayer.is_server() or _claim.get("peer") != multiplayer.get_remote_sender_id():
		return
	var claim := _claim.duplicate()
	_claim.clear()
	_taken(claim.peer,claim.slot.cell,clampi(quantity,0,int(claim.slot.quantity)),claim.state)


func release(peer: int) -> void:
	if _claim.get("peer") == peer:
		_claim.clear()


func _publish() -> void:
	measure()
	revision += 1
	if not multiplayer.get_peers().is_empty():
		snapshot.rpc(inventory.slots,revision)
	changed.emit()

@rpc("authority","call_remote","reliable")
func snapshot(slots: Array,version: int) -> void:
	_claim.clear()
	inventory.slots.assign(slots)
	measure()
	revision = version
	changed.emit()
