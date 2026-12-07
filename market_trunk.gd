extends "res://car_trunk.gd"

func is_black_market() -> bool:
	return true


func _ready() -> void:
	super._ready()
	inventory.width = 7
	inventory.height = 4


func deposit(gear, index: int) -> void:
	var transfer: Dictionary
	if index==-1:
		transfer = gear.carried_state()
	elif index>=0 and index<gear.inventory.slots.size():
		transfer = gear.transfer_state(gear.inventory.slots[index])
	if not transfer.has("loot_token"):
		gear.notice("Der Händler nimmt nur Beute aus Gebäuden an.")
		return
	super.deposit(gear,index)


func accept_loot(peer: int, item: StringName, state: Dictionary) -> bool:
	var van := get_parent()
	var clean: Dictionary = van.world_site()._pickup_weapon_state(item,state)
	var token: Dictionary = clean.get("loot_token",{})
	if token.is_empty() or van.market.world.crime._loot_owner.get(token.id)!=peer or van.market.sold.has(token.id) or not _fits(item,1):
		return false
	if inventory.slots.any(func(slot): return slot.get("provenance",{}).get("id")==token.id):
		return false
	if inventory.add(item,1,token)!=1:
		return false
	inventory.slots.back()["seller"] = peer
	_publish()
	return true


func _store(peer: int,item: StringName,quantity: int,state: Dictionary) -> void:
	var site = get_parent().world_site()
	var player = site._pickup_player(peer)
	if not player or quantity!=1:
		return
	if not accessible(player) or not accept_loot(peer,item,state):
		site.spawn_collectible(item,quantity,site._pickup_weapon_state(item,state),player.global_position+Vector3.UP*0.25)


func _unload(peer: int,cell: Vector2i,expected_revision: int) -> void:
	var index := inventory.index_at(cell)
	if index>=0 and inventory.slots[index].get("seller")==peer:
		super._unload(peer,cell,expected_revision)
