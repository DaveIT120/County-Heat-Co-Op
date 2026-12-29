extends RefCounted
## Enzyklopädie: alles, was man aufheben kann, und was dieses Profil schon gefunden hat. Liegt auf dem eigenen
## Rechner. Sammlerwaffen sind hier „freigeschaltet“, sobald man sie einmal aufgehoben hat (collectors.gd).

const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const FILE := "user://county_encyclopedia.cfg"
enum State { LOCKED, BUYABLE, MISSING, FOUND }
const TABS := ["Sammlerstücke","Waffen","Aufsätze","Munition","Kleidung","Beute","Fahrzeugteile","Anbauteile"]

static var _profile := ""
static var _found := {}
static var _loaded := false
## Für Tests: nichts auf die Platte schreiben.
static var dry := false


static func use(profile: String) -> void:
	if profile.is_empty():
		profile = "gast"
	if _loaded and profile==_profile:
		return
	_loaded = true
	_profile = profile
	_found = {}
	var file := ConfigFile.new()
	if file.load(FILE)==OK:
		_found = file.get_value(profile,"found",{})


static func found(id: StringName) -> bool:
	return _found.has(String(id))


## Meldet true, wenn der Gegenstand neu ist.
static func find(id: StringName) -> bool:
	if id==&"" or found(id) or String(id).begins_with("vault_note_"):
		return false
	_found[String(id)] = true
	if not dry:
		var file := ConfigFile.new()
		file.load(FILE)
		file.set_value(_profile,"found",_found)
		file.save(FILE)
	return true


## Wie found, aber ein Fahrzeugteil gilt als gefunden, sobald man es in irgendeiner Seltenheit hatte.
static func known(id: StringName) -> bool:
	return not levels(id).is_empty() if VehicleParts.PARTS.has(id) else found(id)


## Gefundene Seltenheiten eines Fahrzeugteils, aufsteigend.
static func levels(base: StringName) -> Array[int]:
	var result: Array[int] = []
	for level in range(1,6):
		if found(VehicleParts.id_for(base,level)):
			result.append(level)
	return result


## Seltenheit für den Rahmen; Fahrzeugteile zeigen die beste gefundene.
static func rarity(id: StringName) -> int:
	if VehicleParts.PARTS.has(id):
		var have := levels(id)
		return have[-1] if not have.is_empty() else 1
	return int(Catalog.item(id).get("rarity",1))


static func entries(tab: String) -> Array[StringName]:
	var result: Array[StringName] = []
	match tab:
		"Sammlerstücke": result.assign(Catalog.COLLECTORS.keys()+Catalog.KEEPSAKES.keys()+Catalog.GADGETS.keys())
		"Waffen":
			result.assign(Catalog.WEAPONS.keys())
			result.append_array(Catalog.Valuables.MELEE.filter(func(id): return not Catalog.GADGETS.has(id))+Catalog.THROWN.keys())
			_by_rarity(result)
		"Aufsätze": result.assign(Catalog.PARTS.keys())
		"Munition": result.assign(Catalog.AMMO.keys())
		"Kleidung":
			result.assign(Outfits.ITEMS.keys().filter(func(id): return not Outfits.ITEMS[id].has("old")))
			_by_rarity(result)
		"Beute":
			result.assign(Catalog.Valuables.ITEMS.keys().filter(func(id): return id not in Catalog.Valuables.MELEE))
			result.append_array([&"loot_bag",&"basketball"])
			_by_rarity(result)
		"Fahrzeugteile": result.assign(VehicleParts.PARTS.keys())
		"Anbauteile":
			result.assign(Catalog.CarMods.ITEMS.keys())
			_by_rarity(result)
	return result


static func _by_rarity(list: Array[StringName]) -> void:
	var order := list.duplicate()
	list.sort_custom(func(a,b): return rarity(a)*1000+order.find(a)<rarity(b)*1000+order.find(b))


## Jeder Eintrag einmal; Sammlerstücke stehen in zwei Reitern.
static func all() -> Array[StringName]:
	var result: Array[StringName] = []
	for tab: String in TABS:
		for id in entries(tab):
			if id not in result:
				result.append(id)
	return result


## Stand eines Gegenstands und wo man ihn bekommt: {state, note}.
static func status(id: StringName, market: Node, peer: int) -> Dictionary:
	if VehicleParts.PARTS.has(id) and known(id):
		return {"state":State.FOUND,"note":"%d von 5 Seltenheiten" % levels(id).size()}
	if found(id):
		return {"state":State.FOUND,"note":"Nachkaufen · $%d" % market.price(id) if Catalog.COLLECTORS.has(id) else ""}
	if Catalog.COLLECTORS.has(id):
		return {"state":State.MISSING,"note":"Irgendwo in County Heat"}
	if Catalog.CarMods.is_mod(id):
		return {"state":State.MISSING,"note":"Werkstätten, Autohäuser, getunte Autos"}
	if Catalog.GADGETS.has(id):
		return {"state":State.MISSING,"note":"Irgendwo in County Heat"}
	if Catalog.KEEPSAKES.has(id):
		return {"state":State.MISSING,"note":"Belohnung einer Mission"}
	if Catalog.WEAPONS.has(id) or Catalog.PARTS.has(id) or Catalog.AMMO.has(id) or Catalog.THROWN.has(id):
		var required: int = market.weapon_level(id)
		if market.level(peer)<required:
			return {"state":State.LOCKED,"note":"Gesperrt bis Level %d" % required}
		return {"state":State.BUYABLE,"note":"County Guns · $%d" % market.price(id)}
	if market.WORKSHOP_PRICES.has(id):
		return {"state":State.BUYABLE,"note":"Werkstatt · $%d" % market.WORKSHOP_PRICES[id]}
	if Outfits.STORE.has(id):
		if not market.clothing_unlocked(market.account(peer),id):
			return {"state":State.LOCKED,"note":"Gesperrt · Stoffmuster beim Schwarzmarkt abgeben"}
		return {"state":State.BUYABLE,"note":"Kleidungsladen · $%d" % int(Outfits.STORE[id])}
	return {"state":State.MISSING,"note":"Noch nicht gefunden"}


static func progress(tab: String) -> Vector2i:
	var list := entries(tab)
	return Vector2i(list.filter(func(id): return known(id)).size(),list.size())
