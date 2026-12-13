extends "res://car_trunk.gd"

func is_black_market() -> bool:
	return true


func _ready() -> void:
	super._ready()
	inventory.width = 7
	inventory.height = 4


func _can_deposit(peer: int, item: StringName, quantity: int, state: Dictionary) -> bool:
	var spec := Catalog.item(item)
	if item in [&"basketball",&"loot_bag"] or spec.is_empty() or quantity<1 or quantity>int(spec.stack):
		return false
	var token: Dictionary = state.get("loot_token",{})
	if not token.is_empty():
		var market: Node3D = get_parent().market
		if market.sold.has(token.id):
			return false
		if inventory.slots.any(func(slot): return slot.get("provenance",{}).get("id")==token.id):
			return false
	return inventory.capacity_for(item,token,peer)>=quantity


func accept_loot(peer: int, item: StringName, state: Dictionary, quantity := 1) -> bool:
	var van := get_parent()
	var clean: Dictionary = van.world_site()._pickup_weapon_state(item,state)
	var token: Dictionary = clean.get("loot_token",{})
	if state.has("loot_token") and (token.is_empty() or van.market.world.crime._loot_owner.get(token.id)!=peer):
		return false
	if not _can_deposit(peer,item,quantity,clean):
		return false
	if inventory.add(item,quantity,token,peer)!=quantity:
		return false
	if Catalog.WEAPONS.has(item):
		inventory.slots.back()["weapon_state"] = clean
	_publish()
	return true


func _store(peer: int,item: StringName,quantity: int,state: Dictionary) -> void:
	var site = get_parent().world_site()
	var player = site._pickup_player(peer)
	var spec := Catalog.item(item)
	if not player or spec.is_empty() or quantity<1 or quantity>int(spec.stack):
		return
	if not accessible(player) or not accept_loot(peer,item,state,quantity):
		site.spawn_collectible(item,quantity,site._pickup_weapon_state(item,state),player.global_position+Vector3.UP*0.25)


func _unload(peer: int,cell: Vector2i,expected_revision: int) -> void:
	var index := inventory.index_at(cell)
	if index>=0 and inventory.slots[index].get("seller")==peer:
		super._unload(peer,cell,expected_revision)
