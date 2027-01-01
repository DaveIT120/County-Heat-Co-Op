extends RefCounted
## Enzyklopädie: alles, was man aufheben kann, und was man in diesem Spielstand schon gefunden hat. Liegt im
## Spielstand (coop.gd progress_snapshot), auch für Gäste. Sammlerwaffen sind hier „freigeschaltet“, sobald man sie einmal aufgehoben hat (collectors.gd).

const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const FILE := "user://county_encyclopedia.cfg"
enum State { LOCKED, BUYABLE, MISSING, FOUND }
const TABS := ["Sammlerstücke","Waffen","Aufsätze","Munition","Kleidung","Beute","Fahrzeugteile","Anbauteile"]

static var _profile := ""
static var _found := {}
static var _loaded := false
## Früher für Tests nötig; geschrieben wird nur noch mit dem Spielstand.
static var dry := false


static func use(profile: String) -> void:
	if profile.is_empty():
		profile = "gast"
	if _loaded and profile==_profile:
		return
	_loaded = true
	_profile = profile
	_found = {}


## Fortschritt für den Spielstand: Fundstücke, besiegte Gegner, gesehene Zivilisten.
static func export_state() -> Dictionary:
	var Beasts: GDScript = load("res://bestiary.gd")
	return {"found":_found.duplicate(),"beaten":Beasts._beaten.duplicate(),"seen":Beasts._seen.duplicate()}


static func import_state(profile: String, state: Dictionary) -> void:
	var Beasts: GDScript = load("res://bestiary.gd")
	_loaded = true
	_profile = profile if profile!="" else "gast"
	_found = _names(state.get("found",{}))
	Beasts._beaten = _names(state.get("beaten",{}))
	Beasts._seen = _names(state.get("seen",{}))


static func _names(raw: Variant) -> Dictionary:
	var clean := {}
	if raw is Dictionary:
		for key in raw:
			if key is String and clean.size()<4000:
				clean[key] = maxi(1,int(raw[key])) if raw[key] is int or raw[key] is float else true
	return clean


## Bis 0.7 hing die Enzyklopädie am Profil. Ältere Spielstände erben sie einmal.
static func legacy(profile: String) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(FILE)!=OK:
		return {}
	var who := profile if profile!="" else "gast"
	return {"found":file.get_value(who,"found",{}),"beaten":file.get_value(who,"beaten",{})}


static func found(id: StringName) -> bool:
	return _found.has(String(id))


## Meldet true, wenn der Gegenstand neu ist.
static func find(id: StringName) -> bool:
	if id==&"" or found(id) or String(id).begins_with("vault_note_"):
		return false
	_found[String(id)] = true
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
		"Munition": result.assign(Catalog.AMMO.keys().filter(func(id): return id not in Catalog.UNSOLD))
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
