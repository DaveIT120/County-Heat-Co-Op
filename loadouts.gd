extends Node
## Loadouts: die ganze Kleidung samt Farben, Mustern und Aufklebern und die Waffen aus Platz 1 bis 4 samt Aufsätzen und
## Lack unter einem Namen merken. Übers Handy (Shop → Loadouts) kommt alles als ein Paket nach Hause; wer es aufhebt,
## trägt sofort alles. Gespeichert im Konto des Spielers (county_market.gd), geprüft und abgerechnet beim Host.

const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Kit := preload("res://paint_kit.gd")
const Coat := preload("res://crew_coat.gd")
const MOST := 6
## Aufschlag für das Zusammenstellen und die Lieferung in einem Stück
const SERVICE := 1.15

var world: Node3D


func setup(owner: Node3D) -> void:
	world = owner
	name = "Loadouts"


func mine() -> Array:
	return world.market.account(multiplayer.get_unique_id()).get("loadouts",[])


## Was der Spieler gerade trägt: {name, outfit, dyes, guns:[{item,state}], belt:[Wurfwaffe, Nahkampfwaffe]}
func snapshot(player: CharacterBody3D, title: String) -> Dictionary:
	var gear: Node = player.gear
	var worn := {}
	var dyes := {}
	for slot: StringName in gear.outfit:
		var id: StringName = gear.outfit[slot]
		if id==&"" or Outfits.item(id).has("rags"):
			continue
		worn[slot] = id
		for key in [id,Coat.key(id)]:
			if gear.dyes.has(key):
				dyes[key] = gear.dyes[key]
	var guns := []
	for index in 2:
		var id: StringName = gear.belt_item(index)
		if id!=&"":
			var state: Dictionary = gear._weapons.get(id,{}).duplicate(true)
			guns.append({"item":id,"parts":state.get("parts",Catalog.factory_parts(id)),"paint":state.get("paint",{})})
	return {"name":title,"outfit":worn,"dyes":dyes,"guns":guns,"belt":[gear.belt_item(2),gear.belt_item(3)]}


static func empty(kit: Dictionary) -> bool:
	return kit.get("outfit",{}).is_empty() and kit.get("guns",[]).is_empty() and kit.get("belt",[&"",&""]).all(func(id): return id==&"")


## Nur, was es wirklich gibt; Farben und Muster werden geprüft wie im Laden.
static func clean(kit: Variant) -> Dictionary:
	var result := {"name":"Loadout","outfit":{},"dyes":{},"guns":[],"belt":[&"",&""]}
	if not kit is Dictionary:
		return result
	result.name = str(kit.get("name","Loadout")).strip_edges().left(24)
	if result.name=="":
		result.name = "Loadout"
	var worn: Variant = kit.get("outfit",{})
	if worn is Dictionary:
		for slot: Variant in worn:
			var id := StringName(str(worn[slot]))
			if Outfits.ITEMS.has(id) and Outfits.item(id).slot==StringName(str(slot)) and not Outfits.item(id).has("rags"):
				result.outfit[StringName(str(slot))] = id
	var dyes: Variant = kit.get("dyes",{})
	if dyes is Dictionary:
		var own := {}
		for id: StringName in result.outfit.values():
			for key in [id,Coat.key(id)]:
				if dyes.has(key):
					own[key] = dyes[key]
		result.dyes = Coat.clean(own)
	var guns: Variant = kit.get("guns",[])
	if guns is Array:
		for gun: Variant in guns.slice(0,2):
			if gun is Dictionary and Catalog.WEAPONS.has(StringName(str(gun.get("item","")))):
				var id := StringName(str(gun.item))
				var parts := Catalog.factory_parts(id)
				var wanted: Variant = gun.get("parts",{})
				if wanted is Dictionary:
					wanted = Catalog.tidy_parts(wanted.duplicate())
					for slot: StringName in parts:
						var part := StringName(str(wanted.get(slot,"")))
						if part==&"" or Catalog.PARTS.has(part):
							parts[slot] = part
				var paint: Variant = gun.get("paint",{})
				result.guns.append({"item":id,"parts":parts,"paint":Kit.clean(paint,512) if paint is Dictionary else {}})
	var belt: Variant = kit.get("belt",[])
	if belt is Array and belt.size()==2:
		var bomb := StringName(str(belt[0]))
		var blade := StringName(str(belt[1]))
		result.belt = [bomb if Catalog.THROWN.has(bomb) else &"",blade if blade in Catalog.Valuables.MELEE else &""]
	return result


## Posten für Posten: [[Name, Preis], …]
func bill(kit: Dictionary) -> Array:
	var market: Node3D = world.market
	var rows := []
	for id: StringName in kit.outfit.values():
		var cost: int = int(Outfits.STORE.get(id,0))
		if cost<=0:
			cost = 250*maxi(1,int(Outfits.item(id).get("rarity",1)))
		var dyed: bool = kit.dyes.has(id) or kit.dyes.has(Coat.key(id))
		rows.append([Outfits.item(id).name+(" (gestaltet)" if dyed else ""),cost+(market.DYE_PRICE if dyed else 0)])
	for gun: Dictionary in kit.guns:
		var cost: int = market.price(gun.item)
		var standard := Catalog.factory_parts(gun.item)
		for slot in gun.parts:
			if gun.parts[slot]!=&"" and gun.parts[slot]!=standard.get(slot,&""):
				cost += int(market.price(gun.parts[slot]))
		if not gun.paint.is_empty():
			cost += market.GUN_PAINT
		var ammo: StringName = Catalog.weapon(gun.item).ammo
		rows.append([Catalog.item(gun.item).name+(" (lackiert)" if not gun.paint.is_empty() else ""),cost])
		rows.append(["%s ×%d" % [Catalog.item(ammo).name,2*int(market.stock_quantity(ammo))],2*int(market.price(ammo))])
	for id: StringName in kit.belt:
		if id!=&"":
			rows.append([Catalog.item(id).name+(" ×3" if Catalog.THROWN.has(id) else ""),_belt_price(id)])
	return rows


func _belt_price(id: StringName) -> int:
	if Catalog.THROWN.has(id):
		return 3*int(world.market.price(id))
	return maxi(40,int(Catalog.Valuables.ITEMS[id][5]) if Catalog.Valuables.ITEMS.has(id) else 80)


func price(kit: Dictionary) -> int:
	var sum := 0
	for row in bill(kit):
		sum += int(row[1])
	return ceili(sum*SERVICE/5.0)*5


# ---------------------------------------------------------------- Speichern, Löschen, Bestellen

func save(title: String, index := -1) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or player.health<=0:
		return
	var kit := snapshot(player,title)
	if multiplayer.is_server():
		_save(multiplayer.get_unique_id(),kit,index)
	else:
		_ask_save.rpc_id(1,kit,index)


@rpc("any_peer","call_remote","reliable")
func _ask_save(kit: Dictionary, index: int) -> void:
	if multiplayer.is_server():
		_save(multiplayer.get_remote_sender_id(),kit,index)


func _save(peer: int, raw: Dictionary, index: int) -> void:
	var kit := clean(raw)
	var skipped := _drop_locked(peer,kit)
	if empty(kit):
		world.market._workshop_feedback(peer,"Du trägst nichts, was man speichern könnte." if skipped.is_empty() else "%s: gefunden, aber für dich noch nicht zu kaufen. Das kommt nicht ins Loadout." % ", ".join(skipped))
		return
	var wallet: Dictionary = world.market.account(peer)
	var list: Array = wallet.get("loadouts",[]).duplicate(true)
	if index>=0 and index<list.size():
		list[index] = kit
	elif list.size()>=MOST:
		world.market._workshop_feedback(peer,"Mehr als %d Loadouts gehen nicht. Überschreib oder lösch eins." % MOST)
		return
	else:
		list.append(kit)
	wallet["loadouts"] = list
	world.market._publish(peer,wallet)
	world.market._workshop_feedback(peer,"Loadout „%s“ gespeichert.%s" % [kit.name,"" if skipped.is_empty() else " Ohne %s: Die kannst du noch nicht kaufen." % ", ".join(skipped)])


## Waffen über dem eigenen Level darf man finden und benutzen, aber nicht nachkaufen: raus aus dem Loadout.
func _drop_locked(peer: int, kit: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for i in range(kit.guns.size()-1,-1,-1):
		if not world.market.may_buy(peer,kit.guns[i].item):
			names.append(str(Catalog.item(kit.guns[i].item).name))
			kit.guns.remove_at(i)
	return names


func remove(index: int) -> void:
	if multiplayer.is_server():
		_remove(multiplayer.get_unique_id(),index)
	else:
		_ask_remove.rpc_id(1,index)


@rpc("any_peer","call_remote","reliable")
func _ask_remove(index: int) -> void:
	if multiplayer.is_server():
		_remove(multiplayer.get_remote_sender_id(),index)


func _remove(peer: int, index: int) -> void:
	var wallet: Dictionary = world.market.account(peer)
	var list: Array = wallet.get("loadouts",[]).duplicate(true)
	if index<0 or index>=list.size():
		return
	list.remove_at(index)
	wallet["loadouts"] = list
	world.market._publish(peer,wallet)


func order(key: String, index: int) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_unique_id(),key,index)
	else:
		_ask_order.rpc_id(1,key,index)


@rpc("any_peer","call_remote","reliable")
func _ask_order(key: String, index: int) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_remote_sender_id(),key,index)


func _order(peer: int, key: String, index: int) -> void:
	var list: Array = world.market.account(peer).get("loadouts",[])
	if index<0 or index>=list.size():
		return
	var kit := clean(list[index])
	_drop_locked(peer,kit)
	if empty(kit):
		world.market._workshop_feedback(peer,"Davon kannst du noch nichts kaufen.")
		return
	world.furniture.ship(peer,key,{"loadout:%s" % kit.name:1},price(kit),kit)


# ---------------------------------------------------------------- Auspacken

func hand_over(peer: int, kit: Dictionary) -> void:
	if peer==multiplayer.get_unique_id():
		_put_on(kit)
	else:
		_put_on.rpc_id(peer,kit)


## Alles anziehen und einstecken. Was dafür weichen muss, kommt in den Rucksack oder liegt daneben.
@rpc("authority","call_remote","reliable")
func _put_on(raw: Dictionary) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	var kit := clean(raw)
	var gear: Node = player.gear
	if gear.rig.action!=&"":
		gear.rig.cancel_action()
	gear.set_equipped(false)
	for slot: StringName in kit.outfit:
		var old: StringName = gear.outfit.get(slot,&"")
		var fresh: StringName = kit.outfit[slot]
		gear.outfit[slot] = fresh
		if old!=&"" and old!=fresh and not Outfits.item(old).has("rags"):
			_stow(gear,old,1,{})
		for key in [fresh,Coat.key(fresh)]:
			gear.dyes.erase(key)
			if kit.dyes.has(key):
				gear.dyes[key] = kit.dyes[key]
	for gun: Dictionary in kit.guns:
		var state := {"loaded":Catalog.capacity(gun.item,gun.parts.get(&"magazine",&"")),"parts":gun.parts.duplicate(),"paint":gun.paint.duplicate(true)}
		var slot: int = Catalog.weapon(gun.item).slot
		if gear.inventory.count(gun.item)>0:
			gear._weapons[gun.item] = state
			gear._assigned[slot] = gun.item
		else:
			var before: StringName = gear._assigned[slot]
			gear._assigned[slot] = &""
			gear._refresh()
			if gear.receive_stack(gun.item,1,state)>0:
				gear._assigned[slot] = gun.item
			else:
				gear._assigned[slot] = before
				world.field_site.drop_item(player,gun.item,1,state)
		var ammo: StringName = Catalog.weapon(gun.item).ammo
		_stow(gear,ammo,2*int(world.market.stock_quantity(ammo)),{})
	for i in 2:
		var id: StringName = kit.belt[i]
		if id==&"":
			continue
		if i==0 or gear.inventory.count(id)==0:
			_stow(gear,id,3 if i==0 else 1,{})
		if gear.inventory.count(id)>0:
			gear._picks[i] = id
	gear._outfit_changed()
	gear._play_sound(&"cloth")
	gear.notice("Loadout „%s“ angelegt." % kit.name)


func _stow(gear: Node, id: StringName, amount: int, state: Dictionary) -> void:
	var taken: int = gear.inventory.add(id,amount,{})
	if taken<amount:
		world.field_site.drop_item(gear.player,id,amount-taken,state)
