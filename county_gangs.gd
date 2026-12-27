extends Node3D
## Wem welcher Teil der Stadt gehört: zufällige Banden mit eigenem Namen, eigener Farbe und eigenem Boss, dazu
## Reviere der Polizei, reiche Leute mit Wachdienst und das Uhrwerk. Mitglieder warnen mehrmals, bevor sie
## schießen. Sind genug gefallen, tritt der Boss mit kurzem Auftritt an. Ist das Viertel geräumt, gibt es Geld und XP,
## und nach einer Weile übernimmt jemand anderes. Der Host verwaltet alles, die Karte zeigt es (gang_panel.gd).

const Sounds := preload("res://field_audio.gd")
const Crew := preload("res://crew_model.gd")
const CELL := 48.0
const AREAS := 9
const WARNINGS := 3
## Bei so vielen verbliebenen Leuten kommt der Boss.
const BOSS_AT := 0.35
const NEAR := 5
const TAKEOVER := Vector2(420.0,900.0)
const FIRST := ["Rostige","Schwarze","Blutige","Goldene","Stille","Wilde","Kalte","Brennende","Letzte","Verlorene","Eiserne","Giftige","Müde","Namenlose","Hungrige"]
const SECOND := ["Wölfe","Kobras","Krähen","Könige","Brüder","Hunde","Skorpione","Ratten","Klingen","Teufel","Haie","Engel","Bastarde","Schakale","Hyänen"]
const SINGLE := ["Asphalt-Kartell","Beton-Bruderschaft","Die 13. Straße","Neonschlangen","Kettensägen-Klub","Blei & Söhne","Nachtschicht","Syndikat Null","Kiosk-Mafia","Die Zahnlosen","Vollmond-Clan","Diesel-Dynastie","Drei-Finger-Bund","Hinterhof-Legion","Die Unbezahlten"]
const NICKS := ["Der Zahnarzt","Eisen-Uwe","Messer-Moni","Der Buchhalter","Big Klaus","Die Witwe","Kettenhund","Der Bischof","Glatzen-Gerd","Tante Napalm","Der Leise","Schrott-Sascha","Lady Beton","Der Professor","Onkel Schrot","Die Hebamme","Narben-Nico","Der Tankwart","Blut-Bertha","Zwei-Meter-Toni"]
const COLORS := ["#d1342f","#2f8fd1","#3faa4e","#e08a1e","#8f4bd1","#d14b9a","#28b5a5","#c9b22a","#7a5a3a"]
## Bandenboss: wie er auftritt, was er sagt.
const TEMPERS := {
	"laut":["Hitzkopf",["WER WAGT ES?! In MEINEM Viertel!","Ihr habt meine Jungs umgelegt. Jetzt lege ich euch um. ALPHABETISCH!"]],
	"kalt":["Eiskalt",["Du hast Dreck auf meine Schuhe gemacht.","Ich zähle bis drei. Zwei hab ich schon."]],
	"irre":["Völlig irre",["Hihihi … Besuch! Und ich hab nicht aufgeräumt!","Meine linke Hand sagt, ich soll dich mögen. Ich bin Rechtshänder."]],
	"alt":["Alte Schule",["Früher hat man angeklopft, bevor man Leute erschießt.","Junge, ich hab schon Kriege geführt, da war dein Revolver noch eine Bratpfanne."]],
	"showman":["Selbstdarsteller",["Meine Damen und Herren: DAS FINALE!","Licht! Musik! Ach, egal. Stirb einfach."]],
}
const COPS := [["SWAT-Hauptmann","swat",["Hier endet die Fahrt. Zugriff!","Ich habe drei Türen heute. Du bist die vierte."]],["Polizeileutnant","",["Waffe fallen lassen! Ich sage das nur … ach, vergiss es.","Zwanzig Dienstjahre. Und dann kommst du."]],["Kriegsveteran","military",["Ich habe Schlimmeres überlebt als dich.","Stellung halten. Das mach ich seit vierzig Jahren."]]]
const RICH := [["Baulöwe",["Sicherheit! Entfernen Sie diese Person. Dauerhaft.","Dieses Viertel gehört mir. Die Luft auch."]],["Erbin",["Weißt du, was ein Teppich kostet, auf dem Blut war?","Papa hat gesagt, ich darf auch mal selbst schießen."]],["Reederei-Magnat",["Alles hat einen Preis. Deiner ist gerade gefallen.","Ich kaufe die Polizei. Und danach dich."]]]

var world: Node3D
## Vom Host: Viertel mit Besitzer. {name, center, kind, title, color, boss {…}, total, alive, phase, until}
var areas: Array = []
## Rasterzelle: Viertel (auf jedem Rechner gleich berechnet)
var cells := {}
var _centers: Array[Vector2] = []
var _names: Array[String] = []
var _tick := 0.0
## Viertel: {peer: {level, next}}
var _heat := {}
var _here := -1
var _show := -1.0
var _show_actor: Node3D
var _cam := Camera3D.new()
var _layer := CanvasLayer.new()
var _title := Label.new()
var _under := Label.new()


func setup(owner: Node3D) -> void:
	world = owner
	name = "Gangs"
	_cam.fov = 44.0
	add_child(_cam)
	_layer.layer = 6
	add_child(_layer)
	for label in [_title,_under]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.add_theme_color_override("font_outline_color",Color("#0b0b0d"))
		label.add_theme_constant_override("outline_size",10)
		_layer.add_child(label)
	_title.add_theme_font_size_override("font_size",58)
	_under.add_theme_font_size_override("font_size",22)
	_layer.hide()
	world.extras.brains[&"gang"] = _think_member
	world.extras.brains[&"gang_boss"] = _think_boss
	world.extras.deaths[&"gang"] = _member_dead
	world.extras.deaths[&"gang_boss"] = _boss_dead


func reset_session() -> void:
	areas = []
	_heat.clear()
	_here = -1
	_end_show()


# ---------------------------------------------------------------- Viertel

## Neun Viertel aus den Gebäuden der Stadt, auf jedem Rechner gleich.
func _survey() -> void:
	if not _centers.is_empty():
		return
	var spots: Array[Vector2] = []
	for site in world.city.buildings:
		var at := Vector2(site.global_position.x,site.global_position.z)
		if at.length()<1100.0:
			spots.append(at.snappedf(0.01))
	spots.sort_custom(func(a,b): return a.x<b.x or a.x==b.x and a.y<b.y)
	if spots.is_empty():
		return
	_centers = [spots[spots.size()/2]]
	while _centers.size()<AREAS:
		var best := spots[0]
		var far := -1.0
		for i in range(0,spots.size(),2):
			var gap := INF
			for center in _centers:
				gap = minf(gap,center.distance_squared_to(spots[i]))
			if gap>far:
				far = gap
				best = spots[i]
		_centers.append(best)
	for turn in 8:
		var sums: Array[Vector2] = []
		var counts: Array[int] = []
		sums.resize(AREAS)
		counts.resize(AREAS)
		for spot in spots:
			var area := _nearest(spot)
			sums[area] += spot
			counts[area] += 1
		for i in AREAS:
			if counts[i]>0:
				_centers[i] = sums[i]/counts[i]
	for spot in spots:
		var middle := Vector2i((spot/CELL).floor())
		for x in range(-1,2):
			for y in range(-1,2):
				var cell := middle+Vector2i(x,y)
				if not cells.has(cell):
					cells[cell] = _nearest((Vector2(cell)+Vector2(0.5,0.5))*CELL)
	var middle_of_town := Vector2.ZERO
	for center in _centers:
		middle_of_town += center/AREAS
	var used := {}
	for center in _centers:
		var away := center-middle_of_town
		var word := ""
		if away.length()<130.0:
			word = "Altstadt"
		else:
			word = ["Ostend","Südosten","Südkai","Südwestring","Westhang","Nordwesten","Nordhafen","Nordost-Siedlung"][posmod(roundi(away.angle()/(PI/4.0)),8)]
		while used.has(word):
			word = {"Altstadt":"Neustadt","Ostend":"Osthafen","Südkai":"Südstadt","Westhang":"Westring","Nordhafen":"Nordviertel"}.get(word,"Außen-"+word)
		used[word] = true
		_names.append(word)


func _nearest(at: Vector2) -> int:
	var best := 0
	for i in _centers.size():
		if _centers[i].distance_squared_to(at)<_centers[best].distance_squared_to(at):
			best = i
	return best


## Nummer des Viertels an diesem Ort, -1 außerhalb.
func area_at(at: Vector3) -> int:
	return cells.get(Vector2i((Vector2(at.x,at.z)/CELL).floor()),-1)


func _found(kind: String, area: int, rng: RandomNumberGenerator) -> Dictionary:
	var color := Color.WHITE
	var title := ""
	var boss := {}
	var total := rng.randi_range(9,16)
	match kind:
		"gang":
			var taken := areas.map(func(entry): return entry.get("title",""))
			var paints := areas.filter(func(entry): return entry.kind=="gang").map(func(entry): return entry.color)
			while title=="" or title in taken:
				title = SINGLE[rng.randi_range(0,SINGLE.size()-1)] if rng.randf()<0.4 else "%s %s" % [FIRST[rng.randi_range(0,FIRST.size()-1)],SECOND[rng.randi_range(0,SECOND.size()-1)]]
			var tries := 0
			while tries<30 and (tries==0 or color.to_html(false) in paints.map(func(c): return Color(c).to_html(false))):
				color = Color(COLORS[rng.randi_range(0,COLORS.size()-1)])
				tries += 1
			var temper: String = TEMPERS.keys()[rng.randi_range(0,TEMPERS.size()-1)]
			var nick: String = NICKS[rng.randi_range(0,NICKS.size()-1)]
			while areas.any(func(entry): return entry.boss.name==nick):
				nick = NICKS[rng.randi_range(0,NICKS.size()-1)]
			boss = {"name":nick,"title":"Boss · "+TEMPERS[temper][0],"temper":temper,"lines":TEMPERS[temper][1],
				"gun":[&"heavy_pistol",&"pump_shotgun",&"machine_pistol",&"full_rifle",&"lever_rifle"][rng.randi_range(0,4)],
				"outfit":{&"shirt":[&"white_suit",&"leather_jacket",&"red_suit",&"brown_leather_jacket"][rng.randi_range(0,3)],&"headwear":[&"",&"fedora",&"cowboy_hat",&"crown"][rng.randi_range(0,3)],&"eyewear":[&"",&"sunglasses",&"aviators"][rng.randi_range(0,2)],&"pants":&"suit_pants",&"shoes":&"dress_shoes"}}
		"police":
			title = "Polizeirevier"
			color = Color("#4b83e0")
			var chief: Array = COPS[rng.randi_range(0,COPS.size()-1)]
			boss = {"name":preload("res://property_profile.gd").make(rng.randi(),"house").owner,"title":chief[0],"temper":"kalt","lines":chief[2],"uniform":chief[1],"police":true,"gun":[&"light_carbine",&"pump_shotgun",&"heavy_pistol"][rng.randi_range(0,2)],"outfit":{}}
			total = rng.randi_range(8,12)
		"rich":
			title = "Privatbesitz"
			color = Color("#e3c34a")
			var owner_kind: Array = RICH[rng.randi_range(0,RICH.size()-1)]
			boss = {"name":preload("res://property_profile.gd").make(rng.randi(),"house").owner,"title":owner_kind[0],"temper":"showman","lines":owner_kind[1],"gun":&"gold_revolvers" if rng.randf()<0.15 else &"double_revolver",
				"outfit":{&"shirt":[&"gold_suit",&"white_suit",&"navy_suit"][rng.randi_range(0,2)],&"eyewear":&"sunglasses",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"watch":&"watch_rolax_gold"}}
			total = rng.randi_range(7,11)
		"uhrwerk":
			title = "Das Uhrwerk"
			color = Color("#c98a3a")
			boss = {"name":"Direktor Aurel Kranich","title":"Hüter der gezählten Stunden","temper":"kalt","lines":[],"uniform":"kranich","gun":&"gold_revolvers","outfit":{}}
			total = 0
	boss.seed = rng.randi()
	return {"name":_names[area],"center":_centers[area],"kind":kind,"title":title,"color":color,"boss":boss,"total":total,"alive":total,"phase":"held","until":0.0}


## Neue Aufteilung (Host, bei jedem neuen Spielstand).
func found_all(seed_value := 0) -> void:
	_survey()
	if _centers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value!=0 else randi()
	areas = []
	var clock_home := Vector2(-515,-604)
	var layout: Script = world.get_node("Landscape").heist_layout
	if layout:
		clock_home = layout.BUILDING.get_center()
	var stations: Array = world.city.buildings.filter(func(site): return site.get_meta("kind","")=="police").map(func(site): return _nearest(Vector2(site.global_position.x,site.global_position.z)))
	var villas := []
	villas.resize(AREAS)
	villas.fill(0)
	for home in world.city.residences:
		if home.get_meta("kind","")=="villa":
			villas[_nearest(Vector2(home.global_position.x,home.global_position.z))] += 1
	var clockwork := _nearest(clock_home)
	var kinds := {}
	kinds[clockwork] = "uhrwerk"
	for station: int in stations:
		if not kinds.has(station):
			kinds[station] = "police"
			break
	var posh := -1
	for i in AREAS:
		if not kinds.has(i) and (posh<0 or villas[i]>villas[posh]):
			posh = i
	kinds[posh] = "rich"
	for i in AREAS:
		areas.append(_found(kinds.get(i,"gang"),i,rng))
	_publish()


func _publish() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(areas)


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,areas)


@rpc("authority","call_remote","reliable")
func _receive(next: Array) -> void:
	_survey()
	areas = next.duplicate(true)


func export_state() -> Array:
	var state := areas.duplicate(true)
	for area in state:
		area.until = maxf(0.0,float(area.until)-world.clock.seconds())
		if area.phase=="boss":
			area.phase = "held"
	return state


func restore(state: Array) -> void:
	_survey()
	if state.size()!=AREAS:
		found_all()
		return
	areas = state.duplicate(true)
	for area in areas:
		area.until = float(area.until)+world.clock.seconds()
	_publish()


# ---------------------------------------------------------------- Ablauf (Host)

func _physics_process(delta: float) -> void:
	if _show>=0.0:
		_film(delta)
	if not world.in_game:
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.6
	if areas.is_empty():
		_survey()
		if multiplayer.is_server():
			found_all()
		return
	_announce_area()
	if not multiplayer.is_server():
		return
	var now: float = world.clock.seconds()
	for i in areas.size():
		var area: Dictionary = areas[i]
		if area.phase=="free" and now>float(area.until):
			_take_over(i)
	for record in world.extras.all.values():
		if record.kind==&"gang" and record.actor.health>0 and not world.extras.nearest_player(record.actor.global_position,125.0):
			world.extras.remove(record.id)
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player):
			continue
		var index := area_at(player.global_position)
		if index>=0 and areas[index].kind!="uhrwerk" and areas[index].phase!="free":
			_populate(index,player)


## Beim Betreten kurz anzeigen, wem das Viertel gehört.
func _announce_area() -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0:
		return
	var index := area_at(player.global_position)
	if index==_here:
		return
	_here = index
	if index>=0 and index<areas.size() and areas[index].phase!="free":
		var area: Dictionary = areas[index]
		player.gear.notice("%s · %s%s" % [area.name,area.title," · %d Leute" % area.alive if area.alive>0 else ""])


func _take_over(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var kind: String = ["gang","gang","gang","police","rich"][rng.randi_range(0,4)]
	areas[index] = _found(kind,index,rng)
	_publish()
	_tell_all("%s gehört jetzt: %s" % [areas[index].name,areas[index].title])


func _tell_all(text: String) -> void:
	_news(text)
	if not multiplayer.get_peers().is_empty():
		_news.rpc(text)


@rpc("authority","call_remote","reliable")
func _news(text: String) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gear.notice(text)


func members(index: int) -> Array:
	return world.extras.of(&"gang").filter(func(record): return record.data.area==index and record.actor.health>0)


func _populate(index: int, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var around := members(index)
	if area.phase=="held" and area.alive>0 and around.size()<mini(NEAR,area.alive):
		var here := Vector2(player.global_position.x,player.global_position.z)
		var wish := here+Vector2.from_angle(randf()*TAU)*randf_range(30.0,58.0)
		var spot: Dictionary = world.characters.sidewalk(wish,1.0 if randf()<0.5 else -1.0)
		if not spot.is_empty() and area_at(spot.at)==index and spot.at.distance_to(player.global_position)>24.0 and spot.at.distance_to(player.global_position)<90.0 \
			and absf(spot.at.y-player.global_position.y)<6.0 and not world.characters._blocked(spot.at):
			enlist(index,spot.at)
	if area.phase=="held" and area.alive<=ceili(area.total*BOSS_AT) and area.alive<area.total:
		_call_boss(index,player)


## Ein Mitglied hinstellen. Kleidung in den Farben der Bande.
func enlist(index: int, at: Vector3, guard := false) -> Dictionary:
	var area: Dictionary = areas[index]
	var tint: String = "#"+Color(area.color).to_html(false)
	var seed_value := randi()
	var look := {"seed":seed_value,"health":100,"meta":{"stash_guard":true,"gang":index}}
	match area.kind:
		"gang":
			var shirt: StringName = [&"grey_hoodie",&"black_hoodie",&"track_jacket",&"white_tee"][seed_value%4]
			var hat: StringName = [&"black_cap",&"beanie",&"",&"bucket_hat"][(seed_value/7)%4]
			look.merge({"title":area.title,"sidearm":[&"pistol",&"pistol",&"machine_pistol",&"heavy_pistol",&"pump_shotgun"][seed_value%5],
				"outfit":{&"shirt":shirt,&"headwear":hat,&"mask":&"red_bandana" if seed_value%3==0 else &"",&"pants":[&"cargo_pants",&"dark_jeans",&"track_pants"][seed_value%3]},
				"dyes":{shirt:tint,hat:tint,&"red_bandana":tint}},true)
		"police":
			look.merge({"title":"Fußstreife","police":true,"sidearm":&"pistol","meta":{"gang":index}},true)
			look.meta = {"gang":index}
		"rich":
			look.merge({"title":"Wachdienst","uniform":"security","sidearm":&"pistol"},true)
	return world.extras.spawn(&"gang",at,randf()*TAU,look,{"area":index,"goal":at,"pause":0.0,"guard":guard,"phase":"calm","side":1.0,"next":0.0})


# --- Verhalten: schlendern, warnen, schießen ---

func _temper(index: int, peer: int) -> Dictionary:
	if not _heat.has(index):
		_heat[index] = {}
	if not _heat[index].has(peer):
		_heat[index][peer] = {"level":0,"next":0.0,"calm":0.0}
	return _heat[index][peer]


func hostile(index: int, peer: int) -> bool:
	return int(_temper(index,peer).level)>WARNINGS


func _provoke(index: int, peer: int) -> void:
	_temper(index,peer).level = WARNINGS+1
	_temper(index,peer).calm = world.clock.seconds()+75.0


const WARN := [["Hey. Falsche Straße.","Hast du dich verlaufen?","Das hier ist privat. Geh weiter."],["Ich sag's nur noch einmal: Verzieh dich.","Bist du taub? Raus aus unserem Viertel!"],["LETZTE WARNUNG!","Noch ein Schritt und du liegst da!"]]
const WARN_COPS := [["Bürger, bitte gehen Sie weiter.","Ausweis dabei?"],["Zurücktreten! Das ist eine Anweisung!"],["LETZTE WARNUNG! Hände sichtbar!"]]


func _think_member(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var index: int = record.data.area
	if index>=areas.size():
		world.extras.stand(record,delta,"")
		return
	var area: Dictionary = areas[index]
	var now: float = world.clock.seconds()
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,30.0)
	if player and player.car_pose<0.6 and not world.crime.hidden_in_bar(player.get_multiplayer_authority()):
		var peer := player.get_multiplayer_authority()
		var mood := _temper(index,peer)
		if actor.health<int(record.look.get("health",100)):
			_provoke(index,peer)
			record.look.health = actor.health
		if int(mood.level)>WARNINGS:
			if now>float(mood.calm) and actor.defense_peer==0:
				mood.level = 0
			elif world.extras.sees(actor,player,30.0,true):
				mood.calm = now+40.0
				world.extras.attack(actor,peer,14.0)
		else:
			var gap := actor.global_position.distance_to(player.global_position)
			var reach := 11.0 if area.kind!="police" else 5.0
			var drawn: bool = world.characters.armed(player) and world.extras.sees(actor,player,18.0)
			if (gap<reach or drawn) and world.extras.sees(actor,player,18.0,gap<5.0):
				actor.response_look = player.global_position
				if now>float(mood.next):
					mood.next = now+(3.2 if drawn else 5.0)
					mood.level = int(mood.level)+1
					mood.calm = now+30.0
					if int(mood.level)<=WARNINGS:
						world.extras.say(record,(WARN_COPS if area.kind=="police" else WARN)[int(mood.level)-1].pick_random())
					else:
						world.extras.say(record,["Das reicht!","Macht ihn fertig!","Du wolltest es so!"].pick_random())
						_provoke(index,peer)
				world.extras.stand(record,delta,"Warnt dich")
				return
			if int(mood.level)>0 and now>float(mood.calm):
				mood.level = 0
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Greift an"
		return
	actor.response_look = Vector3.INF
	world.characters._wander(record,delta,1.15,area.title)


func _member_dead(record: Dictionary, killer: int) -> void:
	var index: int = record.data.area
	if index>=areas.size() or areas[index].phase=="free":
		return
	var area: Dictionary = areas[index]
	area.alive = maxi(0,int(area.alive)-1)
	if killer>0:
		_provoke(index,killer)
		world.market.reward(killer,30+randi_range(0,4)*5,6,area.title)
	_publish()
	_check_clear(index)


# ---------------------------------------------------------------- Boss

func boss_of(index: int) -> Dictionary:
	for record in world.extras.of(&"gang_boss"):
		if record.data.area==index:
			return record
	return {}


func _call_boss(index: int, player: CharacterBody3D) -> void:
	var here := Vector2(player.global_position.x,player.global_position.z)
	for attempt in 14:
		var spot: Dictionary = world.characters.sidewalk(here+Vector2.from_angle(randf()*TAU)*randf_range(13.0,26.0),1.0 if attempt%2==0 else -1.0)
		if spot.is_empty() or spot.at.distance_to(player.global_position)<10.0 or spot.at.distance_to(player.global_position)>38.0 or absf(spot.at.y-player.global_position.y)>4.0 or world.characters._blocked(spot.at):
			continue
		if world.city.nearest_building(player.global_position,0.0) and attempt<13:
			# Solange der Spieler drinnen ist, wartet der Boss draußen.
			return
		enter_boss(index,spot.at,player)
		return


func enter_boss(index: int, at: Vector3, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var boss: Dictionary = area.boss
	area.phase = "boss"
	var look := {"name":boss.name,"title":boss.title,"seed":int(boss.seed),"sidearm":boss.gun,"health":420 if area.kind!="rich" else 300,"reach":60.0,"outfit":boss.outfit,"meta":{"gang":index}}
	if boss.get("police",false):
		look.police = str(boss.uniform)==""
		if str(boss.uniform)!="":
			look.uniform = boss.uniform
	else:
		look.meta.stash_guard = true
	var yaw := atan2(at.x-player.global_position.x,at.z-player.global_position.z)
	var record: Dictionary = world.extras.spawn(&"gang_boss",at,yaw,look,{"area":index,"since":world.clock.seconds(),"line":boss.lines.pick_random() if not boss.lines.is_empty() else ""})
	for i in 2:
		if int(area.alive)>i:
			enlist(index,world.population._ground(Vector2(at.x,at.z)+Vector2(cos(yaw),-sin(yaw))*(1.6 if i==0 else -1.6)),true)
	_publish()
	for other in world.players.get_children():
		if other.health>0 and other.global_position.distance_to(at)<70.0:
			var peer: int = other.get_multiplayer_authority()
			_provoke(index,peer)
			world.execution._protected[peer] = Time.get_ticks_msec()+6200
			if peer==multiplayer.get_unique_id():
				_present(record.id,index,record.data.line)
			else:
				_present.rpc_id(peer,record.id,index,record.data.line)


## Kurzer Auftritt: Kamera fährt auf den Boss zu, Name groß im Bild.
@rpc("authority","call_remote","reliable")
func _present(id: int, index: int, line: String) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if record.is_empty() or not player or index>=areas.size() or player.phone_raised or world._active_panel!=null or player.tumbling():
		return
	world.execution._protected[multiplayer.get_unique_id()] = Time.get_ticks_msec()+6200
	_show_actor = record.actor
	_show_actor.always_detailed = true
	_show = 0.0
	var area: Dictionary = areas[index]
	_title.text = str(area.boss.name).to_upper()
	_title.add_theme_color_override("font_color",Color(area.color))
	_under.text = "%s\n%s · %s" % [area.boss.title,area.title,area.name]
	_under.set_meta("line",line)
	_layer.show()
	_title.modulate.a = 0.0
	_under.modulate.a = 0.0
	var usual: Camera3D = player.third_person_camera
	_cam.cull_mask = usual.cull_mask
	_cam.far = usual.far
	_cam.environment = usual.environment
	_cam.make_current()
	player.hud.hide()
	world.set_scope_only(true)
	player.gear._prompt.hide()
	player.input_enabled = false
	world.execution._bars.show()
	Sounds.play_effect(player,&"heist_sting_boss",-4.0)


const SHOW_TIME := 5.0


func _film(delta: float) -> void:
	_show += delta
	if _show>=SHOW_TIME or not is_instance_valid(_show_actor) or _show_actor.health<=0:
		_end_show()
		return
	var actor := _show_actor
	var front := -actor.global_basis.z
	var side := actor.global_basis.x
	var foot := actor.global_position
	actor.nameplate.hide()
	if _show<2.1:
		# Tief von unten, langsam heran.
		var t := _show/2.1
		_place_cam(foot+front*lerpf(4.6,3.1,t)+side*lerpf(-1.5,-0.7,t)+Vector3.UP*0.45,foot+Vector3.UP*1.15)
	else:
		var t := smoothstep(2.1,SHOW_TIME,_show)
		_place_cam(foot+front*lerpf(1.55,1.15,t)+side*lerpf(0.75,0.45,t)+Vector3.UP*1.62,foot+Vector3.UP*1.50+side*0.28)
		if _under.has_meta("line") and _under.get_meta("line")!="":
			world.extras._say(actor.get_meta("extra"),str(_under.get_meta("line")),2.6)
			_under.set_meta("line","")
	var size := get_viewport().get_visible_rect().size
	_title.position = Vector2(size.x*0.07,size.y*0.60)
	_under.position = Vector2(size.x*0.07+4,size.y*0.60+72)
	var shown := smoothstep(2.2,2.6,_show)*(1.0-smoothstep(SHOW_TIME-0.4,SHOW_TIME,_show))
	_title.modulate.a = shown
	_under.modulate.a = shown
	if is_instance_valid(actor.body):
		_perform(actor.body,_show)
	if not _cam.current:
		_cam.make_current()


func _place_cam(at: Vector3, target: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(target,at,1))
	_cam.look_at_from_position(hit.position.move_toward(target,0.15) if not hit.is_empty() else at,target)


## Je nach Gemüt: Fäuste knacken, Arme ausbreiten, lachen oder einfach nur starren.
func _perform(body: Node3D, time: float) -> void:
	var record: Dictionary = world.extras.record_of(_show_actor)
	var index: int = _show_actor.get_meta("gang",-1)
	var temper: String = areas[index].boss.get("temper","kalt") if index>=0 and index<areas.size() else "kalt"
	perform(body,temper,time)
	if record.is_empty():
		return


static func perform(body: Node3D, temper: String, time: float) -> void:
	match temper:
		"laut":
			var pound := absf(sin(time*4.2))
			body._reach_hand(0,Vector3(-0.05,0.34,-0.34),1.0)
			body._reach_hand(1,Vector3(0.07+pound*0.10,0.36+pound*0.05,-0.36),1.0)
			body._head.rotation.x = -0.10+sin(time*8.4)*0.05
		"showman":
			var open := smoothstep(0.4,1.5,time)
			for i in 2:
				body._reach_hand(i,Vector3((-1.0 if i==0 else 1.0)*(0.20+open*0.42),0.42+open*0.22,-0.18),open)
			body._head.rotation.x = 0.16*open
		"irre":
			body._head.rotation.z = sin(time*1.7)*0.34
			body._torso.rotation.z = sin(time*9.0)*0.03
			body._reach_hand(1,Vector3(0.13,0.72+sin(time*11.0)*0.02,-0.20),smoothstep(0.6,1.4,time))
		"alt":
			body._reach_hand(1,Vector3(0.17,0.04,-0.24),1.0)
			body._reach_hand(0,Vector3(-0.10,0.08,-0.22),1.0)
			body._head.rotation.x = -0.12
		_:
			for i in 2:
				body._reach_hand(i,Vector3((-0.10 if i==0 else 0.12),0.30 if i==0 else 0.26,-0.25),1.0)
			body._head.rotation.y = lerpf(0.7,0.0,smoothstep(0.7,1.9,time))


func _end_show() -> void:
	if _show<0.0:
		return
	_show = -1.0
	_layer.hide()
	world.execution._bars.hide()
	world.set_scope_only(false)
	if is_instance_valid(_show_actor):
		_show_actor.nameplate.show()
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.hud.show()
		player.input_enabled = world._active_panel==null
		player._set_third_person(player.third_person)
	_show_actor = null


func _think_boss(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,90.0)
	if now-float(record.data.since)<SHOW_TIME+0.3:
		if player:
			actor.response_look = player.global_position
		world.extras.stand(record,delta,"Tritt auf")
		return
	if player and not world.crime.hidden_in_bar(player.get_multiplayer_authority()):
		world.extras.attack(actor,player.get_multiplayer_authority(),12.0)
	if not player:
		# Niemand mehr da: Er zieht sich zurück und kommt beim nächsten Mal wieder.
		areas[record.data.area].phase = "held"
		world.extras.remove(record.id)
		_publish()
		return
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Boss"
		return
	world.extras.go(record,delta,player.global_position-Vector3.UP*0.85,3.4,"Boss")


func _boss_dead(record: Dictionary, killer: int) -> void:
	var index: int = record.data.area
	var area: Dictionary = areas[index]
	area.phase = "leaderless"
	var at: Vector3 = record.actor.global_position+Vector3.UP*0.6
	world.field_site.spawn_collectible(&"cash_bundle",1,{},at+Vector3(0.4,0,0))
	if area.kind=="rich":
		world.field_site.spawn_collectible(&"gold_ingot",1,{},at+Vector3(-0.4,0,0.1))
	if killer>0:
		for peer in world.quests._crew():
			world.market.reward(peer,900+int(area.total)*40,70,"%s ausgeschaltet" % area.boss.name)
	_publish()
	_check_clear(index)


func _check_clear(index: int) -> void:
	var area: Dictionary = areas[index]
	if area.phase!="leaderless" or int(area.alive)>0 and not members(index).is_empty():
		return
	if int(area.alive)>0:
		# Ohne Boss läuft der Rest davon.
		area.alive = 0
	area.phase = "free"
	area.until = world.clock.seconds()+randf_range(TAKEOVER.x,TAKEOVER.y)
	_heat.erase(index)
	for peer in world.quests._crew():
		world.market.reward(peer,1500+int(area.total)*90,120,"%s geräumt" % area.name)
	_publish()
	_tell_all("%s gibt es nicht mehr. %s ist frei!" % [area.title,area.name])
