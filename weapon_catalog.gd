extends RefCounted

const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const RARITY_NAMES := ["Gewöhnlich", "Ungewöhnlich", "Selten", "Episch", "Legendär", "Sammlerstück"]
const RARITY_COLORS := [Color("#acb3bc"), Color("#78d997"), Color("#6aacfc"), Color("#c58cff"), Color("#ffc93d"), Color("#ff4b47")]
const COLLECTOR := 6
## Seltenheit nach Stärke: Feuerkraft, Reichweite, Magazin und ob sie Körperteile abreißt.
const WEAPON_RARITY := {
	&"pistol":1, &"compact_pistol":1, &"double_shotgun":1,
	&"heavy_pistol":2, &"double_revolver":2, &"single_revolver":2, &"machine_pistol":2, &"pump_shotgun":2, &"lever_rifle":2,
	&"police_smg":3, &"quiet_smg":3, &"bullpup_smg":3, &"auto_shotgun":3, &"light_carbine":3, &"bolt_rifle":3,
	&"full_rifle":4, &"bullpup_rifle":4, &"battle_rifle":4, &"marksman_rifle":4,
	&"light_mg":5, &"heavy_mg":5, &"rocket_launcher":5, &"flamethrower":4,
	&"glock_auto":3, &"deagle":4,
	&"flare_pistol":3, &"pdw":3, &"vector_smg":4, &"sawed_shotgun":2, &"drum_shotgun":5, &"silent_rifle":4, &"anti_rifle":5, &"burst_carbine":4, &"minigun":5, &"crossbow":3,
	&"gold_revolvers":COLLECTOR, &"arc_thrower":COLLECTOR,
}
## Sammlerwaffen: Fundort und Geschichte. Jeder Spieler findet sie einmal für sich (collectors.gd).
const COLLECTORS := {
	&"gold_revolvers": {"where":"Direktor Kranich, Zentralamt für Statistik","text":"Die beiden vergoldeten Revolver von Direktor Aurel Kranich. Eine in jeder Hand, abwechselnd abgefeuert."},
	&"last_word": {"where":"Tief in der Anlage","text":"Das letzte Wort. Ein Revolver, der nie zweimal schießen musste: Ein Treffer zerreißt den Körper, und Wände halten ihn nicht auf."},
	&"lament": {"where":"Tief in der Anlage","text":"Klagelied. Eine MP mit achtzig Schuss, die beim Feuern leise singt. Kaum Streuung, schießt durch Türen."},
	&"arc_thrower": {"where":"Tief unter der Anlage, beim Sprengkopf","text":"Blitzwerfer. Drei Ladungen, nicht nachladbar. Abzug halten: Der Blitz springt von einem zum nächsten und brennt alles herunter, auch das, wofür sonst zehn Magazine draufgehen."},
}
## Andere Sammlerstücke, die man sich verdient. Auch sie zählen erst, wenn man sie selbst bekommen hat.
const KEEPSAKES := {
	&"vespers_hat": {"where":"Belohnung für den Auftrag „Das Uhrwerk“","text":"Vespers alter Zylinder. Er hat ihn dir nach dem ersten Uhrwerk-Auftrag überlassen."},
}
## Sammlerstücke, die keine Schusswaffe und keine Kleidung sind.
const GADGETS := {
	&"spy_watch": {"where":"Ein Mann, den es offiziell nicht gibt","text":"Armbanduhr mit eingebautem Laser. Rechtsklick zielt und zoomt, Linksklick brennt: durch Schlösser, Glas und alles, was zu nah kommt. Lautlos."},
}
## Waffen, die man paarweise trägt.
const PAIRS := [&"gold_revolvers"]

# These are gameplay profiles. Times, spread and damage are tuning values.
enum { TITLE, STYLE, AMMO_ID, CAPACITY, INTERVAL, SPREAD, AUTO }
const WEAPONS := {
	&"pistol": ["County Pistol", &"pistol", &"rounds", 12, 0.19, 0.017, false],
	&"compact_pistol": ["Compact 9", &"pistol", &"rounds", 15, 0.17, 0.019, false],
	&"heavy_pistol": ["Heavy Service .45", &"pistol", &"ammo_45acp", 8, 0.24, 0.015, false],
	&"double_revolver": ["Double-Action Revolver", &"revolver", &"ammo_357", 6, 0.35, 0.009, false],
	&"single_revolver": ["Frontier Revolver", &"revolver", &"ammo_45colt", 6, 0.49, 0.012, false],
	&"police_smg": ["Police SMG", &"smg", &"rounds", 30, 0.09, 0.024, true],
	&"machine_pistol": ["Compact Machine Pistol", &"smg", &"ammo_45acp", 30, 0.065, 0.043, true],
	&"quiet_smg": ["Suppressed Police SMG", &"smg", &"rounds", 30, 0.10, 0.027, true],
	&"bullpup_smg": ["Bullpup SMG", &"bullpup", &"ammo_57", 50, 0.083, 0.028, true],
	&"pump_shotgun": ["Pump Shotgun", &"pump", &"ammo_12g", 6, 0.68, 0.056, false],
	&"auto_shotgun": ["Semi-Auto Shotgun", &"tube", &"ammo_12g", 7, 0.31, 0.063, false],
	&"double_shotgun": ["Double-Barrel Shotgun", &"break", &"ammo_12g", 2, 0.24, 0.074, false],
	&"light_carbine": ["Light Carbine", &"carbine", &"ammo_556", 30, 0.096, 0.020, true],
	&"full_rifle": ["Full-Length Assault Rifle", &"rifle", &"ammo_76239", 30, 0.11, 0.024, true],
	&"bullpup_rifle": ["Bullpup Rifle", &"bullpup", &"ammo_556", 30, 0.10, 0.018, true],
	&"battle_rifle": ["Battle Rifle", &"rifle", &"ammo_76251", 20, 0.20, 0.012, false],
	&"lever_rifle": ["Lever-Action Rifle", &"lever", &"ammo_3030", 6, 0.48, 0.010, false],
	&"bolt_rifle": ["Bolt-Action Hunting Rifle", &"bolt", &"ammo_308", 5, 0.92, 0.005, false],
	&"marksman_rifle": ["Semi-Auto Marksman Rifle", &"rifle", &"ammo_76251", 20, 0.29, 0.008, false],
	&"light_mg": ["Light Machine Gun", &"belt", &"ammo_556", 60, 0.10, 0.032, true],
	&"heavy_mg": ["Heavy Machine Gun", &"mounted", &"ammo_50", 40, 0.13, 0.021, true],
	&"rocket_launcher": ["Raketenwerfer „Abrissbirne“", &"launcher", &"ammo_rocket", 1, 0.9, 0.004, false],
	&"flamethrower": ["Flammenwerfer „Grillmeister“", &"flamethrower", &"gas_cartridge", 60, 0.085, 0.0, true],
	&"gold_revolvers": ["Kranichs Goldrevolver", &"revolver", &"ammo_357", 12, 0.20, 0.011, false],
	&"glock_auto": ["Glock 18 Vollautomatik", &"pistol", &"rounds", 33, 0.055, 0.040, true],
	&"deagle": ["Deagle", &"pistol", &"ammo_357", 7, 0.33, 0.010, false],
	&"flare_pistol": ["Seenot (Signalpistole)", &"pistol", &"ammo_flare", 1, 0.60, 0.012, false],
	&"pdw": ["Hornisse (PDW)", &"smg", &"ammo_57", 40, 0.072, 0.025, true],
	&"vector_smg": ["Nähmaschine (MP)", &"smg", &"ammo_45acp", 25, 0.050, 0.031, true],
	&"sawed_shotgun": ["Abgesägte", &"break", &"ammo_12g", 2, 0.20, 0.115, false],
	&"drum_shotgun": ["Rummelplatz (Trommelflinte)", &"tube", &"ammo_12g", 12, 0.24, 0.070, true],
	&"silent_rifle": ["Flüstern (Scharfschützengewehr)", &"rifle", &"ammo_308", 10, 0.42, 0.006, false],
	&"anti_rifle": ["Donnerkeil (Panzerbüchse)", &"bolt", &"ammo_50", 4, 1.35, 0.003, false],
	&"burst_carbine": ["Dreiklang (Salvengewehr)", &"carbine", &"ammo_556", 30, 0.070, 0.014, false],
	&"minigun": ["Rasenmäher (Minigun)", &"belt", &"ammo_76251", 120, 0.050, 0.046, true],
	&"crossbow": ["Amor (Armbrust)", &"bolt", &"ammo_arrow", 1, 0.90, 0.005, false],
	&"last_word": ["Das letzte Wort", &"revolver", &"ammo_357", 6, 0.42, 0.003, false],
	&"lament": ["Klagelied", &"smg", &"ammo_57", 80, 0.058, 0.008, true],
	&"arc_thrower": ["Donnerwetter", &"flamethrower", &"arc_cell", 3, 0.080, 0.0, true],
}
## Durchschlag (field_site.gd _out_of_wall): Eine Wand kostet 1, ein Boden oder eine Decke 2. Alles darüber hinaus lässt
## Körpertreffern mehr Wucht. Kopftreffer bleiben auch dahinter tödlich. Wer hier nicht steht, hat 1.
const PIERCING := {&"deagle":2.0,&"heavy_mg":2.0,&"bolt_rifle":3.0,&"marksman_rifle":3.0,&"battle_rifle":1.5,&"full_rifle":1.5,&"light_mg":1.5,&"double_revolver":1.5,&"gold_revolvers":1.5,
	&"heavy_pistol":1.3,&"light_carbine":1.3,&"bullpup_rifle":1.3,&"bullpup_smg":1.3,&"lever_rifle":1.3,&"single_revolver":1.3,&"rocket_launcher":0.0,&"flamethrower":0.0,&"flare_pistol":0.0,&"arc_thrower":0.0,
	&"silent_rifle":3.0,&"anti_rifle":3.0,&"pdw":1.5,&"burst_carbine":1.5,&"minigun":1.5,&"drum_shotgun":1.3,&"crossbow":1.3,&"last_word":4.0,&"lament":2.0}
const PIERCE_MUZZLE := 0.5
const SPECIAL := {&"flare_pistol":"Setzt in Brand, wen und was sie trifft. ",&"vector_smg":"Schießt schneller als jede andere MP. ",&"sawed_shotgun":"Verheerend aus nächster Nähe, weiter weg harmlos. ",&"drum_shotgun":"Vollautomatische Flinte. ",
	&"silent_rifle":"Kein NPC hört den Schuss. Durchschlägt drei Wände. ",&"anti_rifle":"Zerreißt Körper, Motoren und drei Wände. Schwer zu tragen. ",&"burst_carbine":"Drei Schuss je Abzug. ",&"minigun":"Muss erst anlaufen, dann hört sie kaum noch auf. Macht langsam. ",&"crossbow":"Lautlos. Bolzen lassen sich oft wieder einsammeln. ",&"pdw":"Klein, schnell, gut gegen Westen und dünne Wände. "}
const FLOOR_COST := 2.0
## Handkanonen: ein Treffer zerreißt den Körper wie Schrot aus der Nähe.
const CANNONS := [&"deagle",&"anti_rifle",&"last_word"]
## So viele Schuss je Abzug.
const BURSTS := {&"burst_carbine":3}
## Läuft erst an, bevor sie schießt (Sekunden).
const SPIN_UP := {&"minigun":0.55}
## Von Haus aus lautlos, ohne Schalldämpfer.
const HUSHED := [&"crossbow"]
## Wer sie trägt, läuft langsamer.
const WEIGHT := {&"minigun":0.72,&"anti_rifle":0.84,&"heavy_mg":0.86}

const AMMO := {
	&"rounds": ["9 mm", 24],
	&"ammo_45acp": [".45 ACP", 24],
	&"ammo_357": [".357 Magnum", 18],
	&"ammo_45colt": [".45 Colt", 18],
	&"ammo_57": ["5.7×28 mm", 50],
	&"ammo_12g": ["12 gauge", 14],
	&"ammo_556": ["5.56×45 mm", 60],
	&"ammo_76239": ["7.62×39 mm", 45],
	&"ammo_76251": ["7.62×51 mm", 40],
	&"ammo_3030": [".30-30 Winchester", 18],
	&"ammo_308": [".308 Winchester", 18],
	&"ammo_50": [".50 BMG", 40],
	&"ammo_rocket": ["Raketen", 2],
	&"ammo_flare": ["Leuchtkugeln", 6],
	&"ammo_arrow": ["Bolzen", 12],
	&"gas_cartridge": ["Gaskartusche", 60],
	&"arc_cell": ["Blitzladungen", 3],
}
## Steht in keinem Laden und in keinem Katalog
const UNSOLD := [&"arc_thrower",&"arc_cell"]

## Zum Werfen: gleicher Platz (3), mehrmals drücken wechselt.
## Wurfstücke aus der Anlage, nirgends zu kaufen
const ANOMAL := [&"flummi",&"schlund",&"frostglocke"]
const THROWN := {
	&"grenade": ["Granate",160,"Explodiert knapp drei Sekunden nach dem Wurf."],
	&"smoke_grenade": ["Rauchgranate",90,"Dichter Rauch. Niemand sieht hindurch, auch die Polizei nicht."],
	&"molotov": ["Molotow",55,"Zerspringt beim Aufprall und setzt alles in Brand. Brennt weiter, bis die Feuerwehr kommt."],
	&"flashbang": ["Blendgranate",110,"Blendet alle, die sie sehen, für ein paar Sekunden. Auch dich."],
	&"flummi": ["Irrer Flummi",9000,"Anomalie. Prallt von allem ab und wird mit jedem Mal schneller und gefährlicher. Am Ende explodiert er. Raum verlassen!"],
	&"schlund": ["Schlund im Glas",14000,"Anomalie. Saugt alles in der Nähe an und beißt dann zu."],
	&"frostglocke": ["Frostglocke",4500,"Anomalie. Ein Schlag, und alle in der Nähe erstarren für zehn Sekunden."],
}

const PARTS := {
	&"dot": "Rotpunktvisier",
	&"compact_scope": "2× Kompaktvisier",
	&"scope": "8× Scharfschützenvisier",
	&"holo": "Holografisches Visier",
	&"scope_4x": "4× Zielfernrohr",
	&"scope_16x": "16× Scharfschützenvisier",
	&"extended": "Erweitertes Magazin",
	&"drum": "Trommelmagazin",
	&"quick_mag": "Schnellwechselmagazin",
	&"brake": "Kompensator",
	&"suppressor": "Schalldämpfer",
	&"choke": "Würgebohrung",
	&"piercer": "Verstärkte Mündung",
	&"weapon_light": "Waffenlampe",
}

const SLOT_NAMES := {&"sight": "Visier", &"magazine": "Magazin", &"barrel": "Lauf", &"pierce": "Durchschlag", &"light": "Lampe"}
const SLOT_ORDER := [&"sight", &"magazine", &"barrel", &"light", &"pierce"]
const SLOT_PARTS := {
	&"sight": [&"dot", &"compact_scope", &"scope", &"holo", &"scope_4x", &"scope_16x"],
	&"magazine": [&"extended", &"drum", &"quick_mag"],
	&"barrel": [&"brake", &"suppressor", &"choke"],
	&"pierce": [&"piercer"],
	&"light": [&"weapon_light"],
}
# The slot indices use three bits each. Zero means the stock configuration.
const PART_INDEX_BITS := 3
const PART_INDEX_MASK := (1 << PART_INDEX_BITS) - 1
const AIM_KIT := 1 << (4 + PART_INDEX_BITS * 5)
const DEPLOY_KIT := AIM_KIT << 1
## Taschenlampe (an der Waffe oder in der Hand) ist eingeschaltet.
const LIGHT_KIT := DEPLOY_KIT << 1
## Handylicht ist an.
const PHONE_KIT := LIGHT_KIT << 1
const BASE_FOV := 75.0
const OPTICAL_ZOOM := {
	&"compact_scope": [1, 2],
	&"scope_4x": [2, 3, 4],
	&"scope": [2, 4, 6, 8],
	&"scope_16x": [4, 6, 8, 12, 16],
}
const SNIPER_OPTICS := [&"scope", &"scope_16x"]
const BOX_PROFILES := [&"pistol", &"smg", &"bullpup", &"carbine", &"rifle", &"belt", &"mounted"]


static func weapon(id: StringName) -> Dictionary:
	var row: Array = WEAPONS.get(id, WEAPONS[&"pistol"])
	var style: StringName = row[STYLE]
	var shotgun := style in [&"pump", &"tube", &"break"]
	var sidearm := style in [&"pistol", &"revolver"]
	var reload := 1.70
	if style == &"pistol":
		reload = 1.60 if id == &"deagle" else 1.45 if id == &"flare_pistol" else 1.25
	elif style == &"smg":
		reload = 1.55
	elif style in [&"revolver", &"lever", &"bolt", &"break"]:
		reload = 1.90
	elif style in [&"belt", &"mounted"]:
		reload = 3.10
	elif style in [&"launcher", &"flamethrower"]:
		reload = 2.45
	if id in PAIRS:
		reload = 2.30
	elif id == &"minigun":
		reload = 4.20
	elif id == &"anti_rifle":
		reload = 2.60
	return {
		"name": row[TITLE], "style": style, "ammo": row[AMMO_ID], "capacity": row[CAPACITY],
		"interval": row[INTERVAL], "spread": row[SPREAD], "automatic": row[AUTO], "slot": 1 if sidearm else 0,
		"pellets": 6 if shotgun else 1, "range": 44.0 if shotgun else (115.0 if not sidearm else 75.0),
		"reload": reload, "pierce": float(PIERCING.get(id,1.0)), "mounted": style == &"mounted",
	}


const Valuables := preload("res://city_valuables.gd")
const CarMods := preload("res://car_mods.gd")


static func item_ids() -> PackedStringArray:
	var ids := PackedStringArray(["basketball"])
	for catalog in [WEAPONS, THROWN, AMMO, PARTS, Outfits.ITEMS, Valuables.ITEMS, CarMods.ITEMS]:
		ids.append_array(PackedStringArray(catalog.keys()))
	ids.append_array(PackedStringArray(VehicleParts.item_ids()))
	ids.sort()
	return ids


static func item(id: StringName) -> Dictionary:
	if id==&"loot_bag":
		return {"name":"Beutetasche","stack":1,"size":Vector2i(2,2),"rarity":1,"description":"Tragbare Tasche mit eigenem Stauraum."}
	if id==&"stowed_body":
		return {"name":"Körper","stack":1,"size":Vector2i(3,2),"rarity":1,"description":"Liegt im Kofferraum."}
	if id==&"basketball":
		return {"name":"Basketball","stack":1,"size":Vector2i(2,2),"rarity":1,"description":"Kann mit beiden Händen getragen und geworfen werden."}
	if String(id).begins_with("vault_note_") and String(id).length()==15 and String(id).right(4).is_valid_int():
		return {"name":"Tresornotiz","stack":1,"rarity":1,"description":"Handschriftlicher Tresorcode: %s" % String(id).right(4)}
	if Valuables.ITEMS.has(id):
		var v: Array = Valuables.ITEMS[id]
		if GADGETS.has(id):
			return {"name":v[0],"stack":1,"size":v[2],"rarity":COLLECTOR,"value":0,"description":GADGETS[id].text}
		return {"name":v[0],"stack":v[1],"size":v[2],"rarity":v[3],"value":v[5],"description":"%s  ·  Richtwert: %d" % [v[4],v[5]]}
	if CarMods.is_mod(id):
		return CarMods.item(id)
	if WEAPONS.has(id):
		var spec := weapon(id)
		if COLLECTORS.has(id):
			return {"name": spec.name, "stack": 1, "size": Vector2i(2, 1), "rarity": COLLECTOR, "description": COLLECTORS[id].text}
		return {"name": spec.name, "stack": 1, "size": Vector2i(3 if spec.style in [&"belt", &"mounted", &"launcher", &"flamethrower"] else 2, 1),
			"rarity": int(WEAPON_RARITY.get(id,1)), "description": ("Handkanone: Ein Treffer zerreißt den Körper. " if id==&"deagle" else str(SPECIAL.get(id,""))) + "Verwendet %s. Standardkapazität %d. Hat Plätze für Visier, Magazin, Laufaufsatz, verstärkte Mündung und Lampe." % [AMMO[spec.ammo][0], spec.capacity]}
	if id == &"primary_ammo":
		return {"name": "Primärmunition", "stack": 1, "size": Vector2i(1, 1), "rarity": 1,
			"description": "Zwei Magazine. Passen sich beim Aufheben der Waffe im Primär-Slot an."}
	if AMMO.has(id):
		if id in [&"ammo_rocket",&"gas_cartridge"]:
			return {"name": AMMO[id][0], "stack": AMMO[id][1], "rarity": 3, "description": "Für den Raketenwerfer. Zwei Stück." if id==&"ammo_rocket" else "Kleine Kartusche für den Flammenwerfer. Reicht für %d Schübe." % AMMO[id][1]}
		if id in [&"ammo_flare",&"ammo_arrow"]:
			return {"name": AMMO[id][0], "stack": AMMO[id][1], "rarity": 2, "description": "Für die Signalpistole. Setzt in Brand, was sie trifft." if id==&"ammo_flare" else "Für die Armbrust. Bleibt oft stecken und lässt sich wieder aufheben."}
		return {"name": AMMO[id][0] + " Munition", "stack": AMMO[id][1], "rarity": 1,
			"description": "Reserve für Waffen im Kaliber %s. Bis zu %d pro Stapel." % [AMMO[id][0], AMMO[id][1]]}
	if PARTS.has(id):
		return {"name": PARTS[id], "stack": 1, "rarity": 1, "description": part_description(id)}
	if id in ANOMAL:
		return {"name": THROWN[id][0], "stack": 1, "rarity": 5, "description": THROWN[id][2]}
	if THROWN.has(id):
		return {"name": THROWN[id][0], "stack": 3, "rarity": 2, "description": THROWN[id][2]}
	if Outfits.ITEMS.has(id):
		var outfit := Outfits.item(id)
		var description := "Kann über „Kleidung & Ausrüstung“ angezogen werden."
		if outfit.slot == &"vest":
			description += " Die Schutzwerte stehen im Kleidungsmenü."
		if outfit.has("air"):
			description = "%d Minuten Luft unter Wasser. Wird auf dem Rücken getragen, statt einer Weste. Füllt sich an der Luft von selbst wieder." % (int(outfit.air)/60)
		elif outfit.has("dive"):
			description = "Damit sieht man unter Wasser klar statt nur trübe Schatten."
		if KEEPSAKES.has(id):
			return {"name": outfit.name, "stack": 1, "rarity": COLLECTOR, "description": KEEPSAKES[id].text+"\n"+description}
		var known := {"name": outfit.name, "stack": 1, "rarity": int(outfit.get("rarity",1)), "description": description}
		if outfit.has("rags"):
			known.value = 0
			known.description = "Alt, kaputt und niemand will es kaufen. Aber es hält ein bisschen warm."
		if outfit.has("value"):
			known.value = int(outfit.value)
			known.description = "Armbanduhr, zum Anziehen oder Verkaufen.  ·  Richtwert: %d" % known.value
		return known
	return VehicleParts.item(id)


static func is_collector(id: StringName) -> bool:
	return COLLECTORS.has(id) or KEEPSAKES.has(id) or GADGETS.has(id)


static func rarity_color(level: int) -> Color:
	return RARITY_COLORS[clampi(level - 1, 0, RARITY_COLORS.size() - 1)]


static func part_description(id: StringName) -> String:
	if OPTICAL_ZOOM.has(id):
		var values := PackedStringArray()
		for value in zoom_steps(id):
			values.append("%d×" % value)
		return "Optik mit umschaltbarer Vergrößerung. Zoomstufen " + " / ".join(values) + "."
	match id:
		&"dot": return "Offenes Visier mit beleuchtetem Punkt und etwas geringerer Streuung."
		&"holo": return "Offenes Visier mit beleuchtetem Ring und Mittelpunkt."
		&"extended": return "Größeres Magazin für zusätzliche Patronen desselben Kalibers."
		&"drum": return "Trommelmagazin mit der höchsten Kapazität und längerer Nachladezeit."
		&"quick_mag": return "Magazin mit Standardkapazität und kürzerer Nachladezeit."
		&"brake": return "Laufaufsatz, der den Rückstoß im Spiel verringert."
		&"suppressor": return "Laufaufsatz, der Schüsse leiser macht und ihre hörbare Reichweite verkürzt."
		&"weapon_light": return "Taschenlampe für die Waffe. Ein- und ausschalten mit der Lampentaste."
		&"choke": return "Laufaufsatz für eine geringere Streuung."
		&"piercer": return "Verstärkte Mündung mit eigenem Platz, passt also zusammen mit Schalldämpfer, Kompensator oder Choke. Erhöht den Durchschlag um 0,5. Eine Wand braucht 1, Böden und Decken 2."
	return "Universeller Waffenaufsatz."


## Hier passt kein Aufsatz bzw. kein anderes Magazin.
const SEALED := {&"crossbow":[&"barrel",&"magazine",&"pierce"],&"flare_pistol":[&"barrel",&"magazine",&"pierce"]}


static func choices(id: StringName, slot: StringName) -> Array:
	if slot == &"pierce" and WEAPONS.has(id) and weapon(id).pierce <= 0.0:
		return []
	return SLOT_PARTS.get(slot, []) if WEAPONS.has(id) and slot not in SEALED.get(id, []) else []


static func factory_parts(id: StringName) -> Dictionary:
	return {
		&"sight": &"scope" if id in [&"bolt_rifle", &"marksman_rifle", &"silent_rifle", &"anti_rifle"] else &"",
		&"magazine": &"",
		&"barrel": &"suppressor" if id in [&"quiet_smg", &"silent_rifle"] else &"",
		&"light": &"",
		&"pierce": &"",
	}


## Ältere Spielstände: Die verstärkte Mündung saß noch auf dem Laufplatz, Lampe und Durchschlag fehlten ganz.
## Ohne alle fünf Plätze bricht jeder Schuss ab.
static func tidy_parts(parts: Dictionary) -> Dictionary:
	for slot: StringName in SLOT_ORDER:
		if not parts.has(slot):
			parts[slot] = &""
	if StringName(str(parts.get(&"barrel", &""))) == &"piercer":
		parts[&"barrel"] = &""
		parts[&"pierce"] = &"piercer"
	return parts


## Durchschlag mit verstärkter Mündung.
static func pierce(id: StringName, muzzle: StringName) -> float:
	var own: float = weapon(id).pierce
	return own+PIERCE_MUZZLE if own>0.0 and muzzle==&"piercer" else own


static func capacity(id: StringName, magazine: StringName) -> int:
	var standard: int = weapon(id).capacity
	if magazine == &"drum":
		return standard + maxi(8, standard)
	if magazine == &"extended":
		return standard + maxi(4, roundi(standard * 0.5))
	return standard


static func reload_duration(id: StringName, magazine: StringName) -> float:
	var standard: float = weapon(id).reload
	if magazine == &"drum":
		return standard * 1.32
	if magazine == &"quick_mag":
		return standard * 0.72
	return standard


static func zoom_steps(sight: StringName) -> Array:
	return OPTICAL_ZOOM.get(sight, [1])


static func aim_fov(magnification: int) -> float:
	var half_fov := deg_to_rad(BASE_FOV * 0.5)
	return rad_to_deg(2.0 * atan(tan(half_fov) / float(maxi(1, magnification))))


static func sight_accuracy(sight: StringName) -> float:
	match sight:
		&"dot", &"holo": return 0.82
		&"compact_scope", &"scope_4x": return 0.73
		&"scope", &"scope_16x": return 0.64
	return 1.0


static func encode_parts(parts: Dictionary) -> int:
	var packed := 0
	for index in SLOT_ORDER.size():
		var slot: StringName = SLOT_ORDER[index]
		var part_index: int = SLOT_PARTS[slot].find(parts.get(slot, &"")) + 1
		packed |= part_index << (index * PART_INDEX_BITS)
	return packed


static func decode_parts(packed: int) -> Dictionary:
	var parts := {}
	for index in SLOT_ORDER.size():
		var slot: StringName = SLOT_ORDER[index]
		var part_index := ((packed >> (index * PART_INDEX_BITS)) & PART_INDEX_MASK) - 1
		parts[slot] = SLOT_PARTS[slot][part_index] if part_index >= 0 and part_index < SLOT_PARTS[slot].size() else &""
	return parts
