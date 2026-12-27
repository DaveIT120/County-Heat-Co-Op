extends RefCounted
## Enzyklopädie: alles, was man aufheben kann, und was dieses Profil schon gefunden hat. Liegt auf dem eigenen
## Rechner. Sammlerwaffen sind hier „freigeschaltet“, sobald man sie einmal aufgehoben hat (collectors.gd).

const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const FILE := "user://county_encyclopedia.cfg"
enum State { LOCKED, BUYABLE, MISSING, FOUND }
const TABS := ["Sammlerstücke","Waffen","Aufsätze","Munition","Kleidung","Beute","Fahrzeugteile"]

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


static func entries(tab: String) -> Array[StringName]:
	var result: Array[StringName] = []
	match tab:
		"Sammlerstücke": result.assign(Catalog.COLLECTORS.keys())
		"Waffen":
			result.assign(Catalog.WEAPONS.keys().filter(func(id): return not Catalog.COLLECTORS.has(id)))
			result.sort_custom(func(a,b): return Catalog.WEAPON_RARITY.get(a,1)<Catalog.WEAPON_RARITY.get(b,1))
			result.append_array([&"knife",&"brass_knuckles",&"flashlight",&"grenade"])
		"Aufsätze": result.assign(Catalog.PARTS.keys())
		"Munition": result.assign(Catalog.AMMO.keys())
		"Kleidung": result.assign(Outfits.ITEMS.keys())
		"Beute":
			result.assign(Catalog.Valuables.ITEMS.keys().filter(func(id): return id not in Catalog.Valuables.MELEE))
			result.append_array([&"loot_bag",&"basketball"])
			result.sort_custom(func(a,b): return int(Catalog.item(a).rarity)<int(Catalog.item(b).rarity))
		"Fahrzeugteile": result.assign(VehicleParts.item_ids())
	return result


static func all() -> Array[StringName]:
	var result: Array[StringName] = []
	for tab: String in TABS:
		result.append_array(entries(tab))
	return result


## Stand eines Gegenstands und wo man ihn bekommt: {state, note}.
static func status(id: StringName, market: Node, peer: int) -> Dictionary:
	if found(id):
		return {"state":State.FOUND,"note":"Nachkaufen bei County Guns · $%d" % market.price(id) if Catalog.COLLECTORS.has(id) else ""}
	if Catalog.COLLECTORS.has(id):
		return {"state":State.MISSING,"note":"Sammlerstück · irgendwo in County Heat"}
	if Catalog.WEAPONS.has(id) or Catalog.PARTS.has(id) or Catalog.AMMO.has(id) or id==&"grenade":
		var required: int = market.weapon_level(id)
		if market.level(peer)<required:
			return {"state":State.LOCKED,"note":"Gesperrt bis Level %d" % required}
		return {"state":State.BUYABLE,"note":"County Guns · $%d" % market.price(id)}
	if market.WORKSHOP_PRICES.has(id):
		return {"state":State.BUYABLE,"note":"Werkstatt · $%d" % market.WORKSHOP_PRICES[id]}
	if id==&"vespers_hat":
		return {"state":State.LOCKED,"note":"Gesperrt · Belohnung einer Mission"}
	if Outfits.STORE.has(id):
		if not market.clothing_unlocked(market.account(peer),id):
			return {"state":State.LOCKED,"note":"Gesperrt · Stoffmuster beim Schwarzmarkt abgeben"}
		return {"state":State.BUYABLE,"note":"Kleidungsladen · $%d" % int(Outfits.STORE[id])}
	return {"state":State.MISSING,"note":"Noch nicht gefunden"}


static func progress(tab: String) -> Vector2i:
	var list := entries(tab)
	return Vector2i(list.filter(func(id): return found(id)).size(),list.size())
