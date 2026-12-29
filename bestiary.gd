extends RefCounted
## Gegner für die Enzyklopädie: wer es ist, wo man ihn trifft, was er bei sich haben kann und wie oft dieses Profil ihn besiegt hat.
## Nur Leute, die man bekämpfen soll. Zivilisten, Händler und Kontakte gehören nicht hinein.
##
## Neuer Gegner: Eintrag in PEOPLE, Erkennung in kind_of(). Die Beute muss zu city_resident.gd (take_death_items) passen.

const Catalog := preload("res://weapon_catalog.gd")
const Book := preload("res://encyclopedia.gd")
const Bosses := preload("res://bosses.gd")
const Looks := preload("res://gang_looks.gd")
const Outfits := preload("res://outfit_catalog.gd")
const PREFIX := "gegner_"
const GROUPS := ["Polizei und Armee","Wachleute","Banden","Bosse","Einzelgänger"]

## group, name, life, where, text, look, guns (sicher eine davon), loot: [Gegenstand, Prozent]
const PEOPLE := {
	&"officer":{"group":0,"name":"Streifenpolizist","life":100,"rarity":1,"where":"Überall in der Stadt, ab einem Stern gezielt","text":"Kommt zu zweit im Wagen, geht in Deckung und ruft Verstärkung.",
		"look":{"police":true},"guns":[&"pistol",&"police_smg",&"pump_shotgun"],"loot":[[&"baton",60]]},
	&"crooked":{"group":0,"name":"Korrupter Polizist","life":140,"rarity":3,"where":"Selten und allein auf Streife","text":"Kassiert auf eigene Rechnung. Wer nicht zahlt, bekommt Ärger.",
		"look":{"police":true,"seed":5},"guns":[&"heavy_pistol"],"loot":[[&"cash_bundle",100],[&"baton",60]]},
	&"swat":{"group":0,"name":"SWAT","life":100,"rarity":2,"where":"Ab drei Sternen und bei großen Überfällen","text":"Schwere Weste, Helm und lange Waffen. Stürmt Räume zusammen mit anderen.",
		"look":{"police":true,"uniform":"swat"},"guns":[&"light_carbine",&"police_smg",&"pump_shotgun",&"pdw"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"swat_shield":{"group":0,"name":"SWAT mit Schild","life":100,"rarity":3,"where":"Vorn im SWAT-Trupp","text":"Der Schild hält Kugeln von vorn ab. Von der Seite oder in die Beine geht es.",
		"look":{"police":true,"uniform":"swat_shield"},"guns":[&"pistol"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"swat_medic":{"group":0,"name":"SWAT-Sanitäter","life":100,"rarity":3,"where":"Hinten im SWAT-Trupp","text":"Holt Verletzte zurück in den Kampf. Lohnt sich als erstes Ziel.",
		"look":{"police":true,"uniform":"swat_medic"},"guns":[&"pistol"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"fbi":{"group":0,"name":"FBI-Agent","life":100,"rarity":3,"where":"Blockaden bei hohen Sternen","text":"Sperrt Straßen mit schwarzen Wagen und wartet dahinter.",
		"look":{"police":true,"uniform":"fbi"},"guns":[&"pistol",&"police_smg",&"pump_shotgun"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"ghost":{"group":0,"name":"FBI-Schatten","life":150,"rarity":4,"where":"Selten, sobald man gesucht wird. Kommt durch die Lüftung","text":"Steht auf keiner Karte. Springt einen an, boxt und schießt mit Schalldämpfer. Den Arm verliert er erst beim zweiten Treffer.",
		"look":{"police":true,"uniform":"ghost"},"guns":[&"pistol"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"military":{"group":0,"name":"Soldat","life":100,"rarity":3,"where":"Luftwaffenstützpunkt und bei sechs Sternen","text":"Bewacht den Stützpunkt mit Karabiner. Unbefugte werden ohne Warnung beschossen.",
		"look":{"police":true,"uniform":"military"},"guns":[&"light_carbine"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"security":{"group":1,"name":"Sicherheitsdienst","life":100,"rarity":1,"where":"Banken, Casino und feine Häuser","text":"Dreht feste Runden. Wer den Weg kennt, kommt ungesehen vorbei.",
		"look":{"uniform":"security"},"guns":[&"pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"stash_guard":{"group":1,"name":"Wachposten","life":100,"rarity":2,"where":"Verstecke der Unterwelt","text":"Bewacht Ware, die niemand meldet. Ruft darum auch nie die Polizei.",
		"look":{"seed":3},"guns":[&"pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"armored_guard":{"group":1,"name":"Gepanzerter Wachposten","life":100,"rarity":3,"where":"Große Verstecke","text":"Weste, Helm und Karabiner. Steht immer beim besten Schrank.",
		"look":{"uniform":"swat"},"guns":[&"light_carbine"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33],[&"watch",12]]},
	&"bodyguard":{"group":1,"name":"Leibwächter","life":150,"rarity":2,"where":"Neben reichen Leuten auf der Straße","text":"Schießt, sobald jemand seinem Chef mit Waffe zu nahe kommt.",
		"look":{"outfit":{&"shirt":&"navy_suit",&"eyewear":&"sunglasses",&"shoes":&"dress_shoes"},"seed":9},"guns":[&"heavy_pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"office_guard":{"group":1,"name":"Amtswache","life":100,"rarity":2,"where":"Im und um das Uhrwerk","text":"Trägt Taschenlampe und Schlüsselbund. Zählt jede Stunde mit.",
		"look":{"police":true,"uniform":"office_guard","color":"#2c3342"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol"],"loot":[[&"primary_ammo",100]]},
	&"office_supervisor":{"group":1,"name":"Oberwachtmeister","life":100,"rarity":3,"where":"Im und um das Uhrwerk","text":"Führt die Amtswache an und löst den Alarm aus.",
		"look":{"police":true,"uniform":"office_supervisor","color":"#2c3342"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol"],"loot":[[&"primary_ammo",100]]},
	&"member":{"group":2,"name":"Bandenmitglied","life":100,"rarity":1,"where":"In den Bandengebieten auf der Karte","text":"Lässt einen in Ruhe, bis man anfängt. Dann ruft er die anderen.",
		"look":{"sets":["h_tuch","b_daune"],"tint":"#8f2f2a"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol",&"pump_shotgun"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"mafia":{"group":2,"name":"Mafioso","life":100,"rarity":3,"where":"Schwarze Wagen nach einem Raub bei den Falschen","text":"Fährt außen am Wagen mit und feuert mit dem Karabiner.",
		"look":{"police":true,"uniform":"mafia"},"guns":[&"light_carbine"],"loot":[[&"cash_bundle",100],[&"leather_gloves",33],[&"watch",30]]},
	&"boss":{"group":3,"name":"Bandenboss","life":390,"rarity":3,"where":"Kommt, wenn seine Leute im Viertel gefallen sind","text":"Jeder sieht anders aus und hat eine eigene Gemeinheit: Granaten, Rauch, Molotows oder Verstärkung.",
		"look":{"sets":["h_stahl","b_kutte","x_kette"],"tint":"#5a1f1f"},"guns":[&"heavy_pistol",&"glock_auto",&"pump_shotgun",&"machine_pistol",&"full_rifle",&"lever_rifle",&"sawed_shotgun",&"vector_smg",&"drum_shotgun"],"loot":[[&"cash_bundle",100],[&"gold_ingot",25],[&"gold_watch",20],[&"watch",12]]},
	&"kranich":{"group":3,"name":"Direktor Aurel Kranich","life":900,"rarity":5,"where":"Dach des Uhrwerks","text":"Hüter der gezählten Stunden. Zählt mit, wie lange man noch hat.",
		"look":{"police":true,"uniform":"kranich"},"guns":[],"loot":[[&"gold_revolvers",100]]},
	&"psycho":{"group":4,"name":"Maskierter Mörder","life":130,"rarity":4,"where":"Sehr selten zwischen den Passanten","text":"Schleicht jemandem hinterher, bis keiner hinsieht. Wer ihn stoppt, wird belohnt.",
		"look":{"sets":["h_haube","b_mantel","x_axt"],"tint":"#5a1f1f"},"guns":[],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"blitzer":{"group":0,"name":"Blitzer","life":140,"rarity":3,"where":"Ab drei Sternen zwischen den Streifen","text":"Trägt einen Akku auf dem Rücken. Lädt hörbar auf und schickt dann einen Blitz. Geh vorher in Deckung.",
		"look":{"sets":["h_visier","b_swat"],"tint":"#2f7f9a","kit":true},"guns":[],"loot":[[&"prod",35],[&"tactical_gloves",40],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"rammbock":{"group":0,"name":"Rammbock","life":320,"rarity":4,"where":"Ab drei Sternen, selten allein","text":"Stürmt geradeaus und wirft jeden um. Weich aus: Läuft er gegen eine Wand, ist er benommen und ungeschützt.",
		"look":{"sets":["h_swat","b_swat"],"tint":"#6a5a2a","kit":true},"guns":[],"loot":[[&"heavy_vest",60],[&"sledge",30],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"nadel":{"group":0,"name":"Nadel","life":100,"rarity":4,"where":"Ab drei Sternen, weit weg vom Geschehen","text":"Zielt knapp zwei Sekunden mit rotem Laser. Der Laser hängt hinterher, Bewegung und Deckung retten dich.",
		"look":{"sets":["h_haube","b_streife"],"tint":"#4a5a3a","kit":true},"guns":[&"bolt_rifle"],"loot":[[&"scope",30],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"nebelkraehe":{"group":0,"name":"Nebelkrähe","life":130,"rarity":3,"where":"Ab drei Sternen","text":"Wirft Rauch und kommt mit der Flinte hindurch. Ihr Gasfilter macht ihr nichts aus dem Nebel.",
		"look":{"sets":["h_gas","b_swat"],"tint":"#59636b","kit":true},"guns":[&"pump_shotgun"],"loot":[[&"smoke_grenade",80],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"zuendler":{"group":2,"name":"Zündler","life":150,"rarity":4,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Flammenwerfer auf kurze Strecke, selbst feuerfest. Nach seinem Tod geht der Tank hoch, also Abstand.",
		"look":{"sets":["h_brand","b_leder"],"tint":"#c2561c","kit":true},"guns":[],"loot":[[&"gas_cartridge",90],[&"molotov",50],[&"flamethrower",6],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"knallfrosch":{"group":2,"name":"Knallfrosch","life":110,"rarity":3,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Wirft Granaten aus der Entfernung. Aus der Nähe fällt ihm nichts mehr ein.",
		"look":{"sets":["h_irokese","b_weste","x_patronen"],"tint":"#a3212b","kit":true},"guns":[],"loot":[[&"grenade",85],[&"flashbang",35],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"einpeitscher":{"group":2,"name":"Einpeitscher","life":130,"rarity":3,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Brüllt durchs Megafon, heilt damit alle ringsum und treibt sie an. Zuerst ausschalten.",
		"look":{"sets":["h_grinsen","b_samt"],"tint":"#6d3a8a","kit":true},"guns":[],"loot":[[&"first_aid",60],[&"gold_ingot",20],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"fallensteller":{"group":4,"name":"Fallensteller","life":140,"rarity":4,"where":"Selten, wenn man mit Maske unterwegs ist","text":"Schießt ein Netz dorthin, wo du gerade stehst. Hängst du drin, reiß dich mit der Benutzen-Taste los.",
		"look":{"sets":["h_klappe","b_pelz","x_schal"],"tint":"#5b6b3a","kit":true},"guns":[],"loot":[[&"baton",50],[&"crossbow",12],[&"ammo_arrow",60],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"kettenhund":{"group":4,"name":"Kettenhund","life":230,"rarity":4,"where":"Selten, wenn man mit Maske unterwegs ist, eher nachts","text":"Man hört ihn, bevor man ihn sieht. Harte Treffer bringen ihn aus dem Tritt.",
		"look":{"sets":["h_eisen","b_kutte","x_kette"],"tint":"#7a2a1c","kit":true},"guns":[],"loot":[[&"chainsaw",100],[&"cleaver",25],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"schattenklinge":{"group":4,"name":"Schattenklinge","life":120,"rarity":5,"where":"Selten, wenn man mit Maske unterwegs ist, eher nachts","text":"Löst sich in Rauch auf und steht hinter dir. Sofort umdrehen oder losrennen.",
		"look":{"sets":["h_witwe","b_mantel"],"tint":"#2a2438","kit":true},"guns":[],"loot":[[&"katana",20],[&"smoke_grenade",50],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"agent_null":{"group":4,"name":"Agent Null","life":0,"rarity":5,"where":"Hinter einer Metalltür mit Zahlencode","text":"Offiziell gibt es ihn nicht. Den Raum auch nicht.",
		"look":{"color":"#23272c","face":{"skin":1,"hair":0,"cut":0,"face":0,"eyes":1},"outfit":{&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"eyewear":&"sunglasses"},"dyes":{&"navy_suit":"#23272c",&"suit_pants":"#23272c"}},"guns":[],"loot":[[&"spy_watch",100]]},
}

static var _all := {}


## Alle Gegner in Anzeigereihenfolge: Kennung -> Eintrag. Die seltenen Bosse kommen aus bosses.gd.
static func people() -> Dictionary:
	if not _all.is_empty():
		return _all
	for group in GROUPS.size():
		for id: StringName in PEOPLE:
			if int(PEOPLE[id].group)==group:
				_all[id] = PEOPLE[id]
		if group==3:
			for who: StringName in Bosses.PEOPLE:
				var boss: Dictionary = Bosses.PEOPLE[who]
				_all[StringName("boss_"+str(who))] = {"group":3,"name":boss.name,"life":boss.health,"rarity":5,"where":"%s · eines der Viertel, wechselnd" % boss.crew,
					"text":"%s. „%s“" % [boss.title,boss.lines[0]],"look":{"merchant":who},"guns":[boss.gun],
					"loot":[[StringName("trophy_"+str(who)),100],[&"cash_bundle",100],[&"gold_ingot",100],[&"gold_watch",20],[&"watch",12]]}
	return _all


static func entry(id: StringName) -> Dictionary:
	return people().get(bare(id),{})


static func bare(id: StringName) -> StringName:
	return StringName(String(id).trim_prefix(PREFIX))


static func picture_id(id: StringName) -> StringName:
	return StringName(PREFIX+String(id))


static func is_enemy(id: StringName) -> bool:
	return String(id).begins_with(PREFIX)


## Mögliche Beute: [Gegenstand, Prozent, wahr = irgendeiner aus dieser Art]. Munition gehört zu jeder Waffe.
static func loot(id: StringName) -> Array:
	var who := entry(id)
	var result := []
	var guns: Array = who.get("guns",[])
	var rounds := {}
	for gun: StringName in guns:
		result.append([gun,roundi(100.0/guns.size())])
		var kind: StringName = Catalog.weapon(gun).ammo
		rounds[kind] = int(rounds.get(kind,0))+roundi(100.0/guns.size())
	for kind in rounds:
		result.append([kind,mini(100,rounds[kind])])
	result.append_array(who.get("loot",[]))
	return result


## „watch“ steht für irgendeine Armbanduhr zum Anziehen.
static func watches() -> Array:
	return Outfits.list(&"watch").filter(func(id): return id!=&"" and not Outfits.ITEMS[id].has("friend"))


## Hatte dieses Profil den Gegenstand schon einmal?
static func had(item: StringName) -> bool:
	if item==&"watch":
		return watches().any(func(id): return Book.found(id))
	return Book.found(item) or Book.found(Outfits.ITEMS.get(item,{}).get("old",&""))


# ---------------------------------------------------------------- Besiegt (je Profil auf dem eigenen Rechner)

static var _beaten := {}
static var _for := "?"


static func _load(book: GDScript) -> void:
	if _for==book._profile:
		return
	_for = book._profile
	_beaten = {}
	var file := ConfigFile.new()
	if file.load(book.FILE)==OK:
		_beaten = file.get_value(_for,"beaten",{})


static func count(id: StringName) -> int:
	_load(Book)
	return int(_beaten.get(String(bare(id)),0))


## Zählt einen Sieg. true = zum ersten Mal.
static func beat(id: StringName) -> bool:
	_load(Book)
	if not people().has(id):
		return false
	var before := count(id)
	_beaten[String(id)] = before+1
	if not Book.dry:
		var file := ConfigFile.new()
		file.load(Book.FILE)
		file.set_value(_for,"beaten",_beaten)
		file.save(Book.FILE)
	return before==0


static func progress() -> Vector2i:
	return Vector2i(people().keys().filter(func(id): return count(id)>0).size(),people().size())


# ---------------------------------------------------------------- Erkennen (Host)

## Zu welchem Eintrag gehört diese Figur? &"" = kein Gegner.
static func kind_of(actor: Node3D, world: Node3D) -> StringName:
	var dress: String = actor.response_uniform
	if dress=="kranich":
		return &"kranich"
	if actor.has_meta("boss"):
		var index := int(actor.get_meta("gang",-1))
		if index>=0 and index<world.gangs.areas.size():
			var boss: Dictionary = world.gangs.areas[index].get("boss",{})
			if boss.has("id"):
				return StringName("boss_"+str(boss.id))
		return &"boss"
	if actor.has_meta("ghost"):
		return &"ghost"
	if actor.has_meta("psycho"):
		return &"psycho"
	if actor.has_meta("extra"):
		var kind: StringName = world.extras.all.get(actor.get_meta("extra"),{}).get("kind",&"")
		if kind in [&"crooked",&"bodyguard"] or actor.has_meta("villain"):
			return kind
		if kind==&"gang_double":
			return &""
	if dress in ["swat_shield","swat_medic","fbi","military","mafia","office_guard","office_supervisor","security"]:
		return StringName(dress)
	if actor.has_meta("gang"):
		return &"officer" if actor.uniform else &"member"
	if actor.has_meta("stash_guard"):
		return &"armored_guard" if actor.has_meta("armor") else &"stash_guard"
	if dress=="swat":
		return &"swat"
	if actor.uniform and dress in ["","police"]:
		return &"officer"
	if str(actor.profile.get("description",""))=="Casino-Sicherheitsdienst":
		return &"security"
	return &""


# ---------------------------------------------------------------- Modell

static func model(root: Node3D, id: StringName) -> Node3D:
	var who := entry(id)
	var look: Dictionary = who.look
	var body := preload("res://crew_model.gd").new()
	root.add_child(body)
	var seed_value := int(look.get("seed",hash(String(bare(id)))%97))
	var face: Dictionary = preload("res://county_profiles.gd").appearance(seed_value)
	face["detail_seed"] = absi(seed_value*31+7)
	if look.has("sets"):
		face = Looks.mix(look.sets,seed_value,Color(look.tint))
	elif look.has("face"):
		face = look.face.duplicate()
	elif look.has("merchant"):
		face = {"merchant":look.merchant,"cut":2}
	var dress: String = look.get("uniform","")
	var coat := Color(look.get("color",{"security":"#364954","military":"#566349","swat_shield":"#0e0f11","swat_medic":"#9c1c1c","swat":"#303740","mafia":"#28282d","fbi":"#141d2b","ghost":"#0d0e10"}.get(dress,"#354e75" if look.get("police",false) else "#3a3f45")))
	body.build(coat,look.get("police",false),dress,face)
	if look.get("kit",false):
		var Villains := load("res://county_villains.gd")
		Villains.dress(body,bare(id))
		if Villains.KINDS[bare(id)].tool!=&"":
			body.set_carried_item(Villains.KINDS[bare(id)].tool)
	if look.has("outfit"):
		body.set_outfit(look.outfit,look.get("dyes",{}))
	var guns: Array = who.get("guns",[])
	for i in 8:
		body.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,int(not guns.is_empty()),0.0,guns[0] if not guns.is_empty() else &"",0.0)
	for part: GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or part is Label3D:
			part.hide()
	return body
