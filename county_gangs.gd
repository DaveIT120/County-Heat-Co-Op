extends Node3D
## Kleine Reviere, über die man eher stolpert: ein paar Häuserblocks gehören zufälligen Banden mit eigenem Namen,
## eigener Farbe und eigenem Boss, dazu ein Polizeirevier, ein Privatbesitz und das Umfeld des Uhrwerks. Niemand
## wird von sich aus aggressiv: Erst wer sie angreift (oder ihr Haus ausraubt), bekommt es mit dieser Bande zu tun,
## die anderen halten sich heraus. Ab und zu besucht eine Bande die nächste, um dort Ärger zu machen. Oben im Bild zählt dann ein Totenkopf (gang_sign.gd), am Ende tritt der Boss an. Danach
## übernimmt irgendwann jemand anderes. Der Host verwaltet alles, die Karte zeigt es (gang_panel.gd).

const Voices := preload("res://voice_bank.gd")
const Sounds := preload("res://field_audio.gd")
const Crew := preload("res://crew_model.gd")
const CELL := 24.0
## Nur ein paar Häuser rund um die Mitte gehören dazu.
const BLOCK := 50.0
const BLOCK_CLOCK := 92.0
## Gelände des Zentralamts, die Wachen stehen draußen davor.
const CLOCK_SITE := Rect2(-640,-665,250,140)
## Ein angefangener Kampf ist nach dieser Zeit ohne neuen Toten vergessen.
const FORGET := 240.0
const VERSION := 2
const AREAS := 14
## Die ersten neun liegen in County Heat, die übrigen in Kurogane: dort heißen die Banden und Bosse anders.
const COUNTY := 9
const KURO_NAMES := ["Kurogane-Mitte","Schreinviertel","Bahnhofsviertel","Pagodenviertel","Westgassen"]
const KURO_SPOTS := [Vector2(-330,1190),Vector2(-760,1080),Vector2(-20,950),Vector2(-520,1500),Vector2(-960,1240)]
const KURO_GANGS := ["Kurokawa-gumi","Tetsuo-kai","Akagi-gumi","Shirogane-kai","Oni-rengo","Hachikawa-gumi","Raijin-kai","Kageyama-gumi","Neon-rengo","Drei-Schwerter-kai"]
const KURO_FIRST := ["Kenji","Goro","Ryuichi","Daigo","Masaru","Takeshi","Shinji","Hideo"]
const KURO_LADIES := ["Reiko","Ayame","Sayuri","Misaki"]
const KURO_LAST := ["Kurokawa","Akagi","Shirogane","Hachikawa","Kageyama","Onizuka","Tetsuyama","Aramaki"]
const WARNINGS := 0
## Verstärkung: so lange dauert der Anruf, so groß ist ein Trupp.
const CALL_TIME := 3.2
const WAVE := 4
const NEAR := 3
const TAKEOVER := Vector2(420.0,900.0)
const FIRST := ["Rostige","Schwarze","Blutige","Goldene","Stille","Wilde","Kalte","Brennende","Letzte","Verlorene","Eiserne","Giftige","Müde","Namenlose","Hungrige"]
const SECOND := ["Wölfe","Kobras","Krähen","Könige","Brüder","Hunde","Skorpione","Ratten","Klingen","Teufel","Haie","Engel","Bastarde","Schakale","Hyänen"]
const SINGLE := ["Asphalt-Kartell","Beton-Bruderschaft","Die 13. Straße","Neonschlangen","Kettensägen-Klub","Blei & Söhne","Nachtschicht","Syndikat Null","Kiosk-Mafia","Die Zahnlosen","Vollmond-Clan","Diesel-Dynastie","Drei-Finger-Bund","Hinterhof-Legion","Die Unbezahlten"]
const COLORS := ["#d1342f","#2f8fd1","#3faa4e","#e08a1e","#8f4bd1","#d14b9a","#28b5a5","#c9b22a","#7a5a3a"]
const Looks := preload("res://gang_looks.gd")
const Bosses := preload("res://bosses.gd")
## So selten führt einer der fest gestalteten Bosse ein Viertel.
const RARE := 0.10
const RARE_GOLD := "#ffcf4a"
## Zufällige Eigenart eines Bosses: Name, was sie bewirkt (siehe _enter).
const TRAITS := {"":"","armor":"gepanzert","quick":"rastlos","guards":"mit Leibwache","rich":"steinreich","tough":"zäh"}
## Krieg an den Grenzen: so viele bleiben einer Bande mindestens, so weit wächst sie höchstens über ihre Größe hinaus.
const LEAST := 4
const GROWTH := 1.35
const FRONT := 85.0

var world: Node3D
## Vom Host: Viertel mit Besitzer. {name, center, kind, title, color, boss {…}, total, alive, phase, until}
var areas: Array = []
## Rasterzelle: Viertel (auf jedem Rechner gleich berechnet)
var cells := {}
var _centers: Array[Vector2] = []
var _names: Array[String] = []
## Viertel mit der Polizeiwache, -1 ohne.
var _station := -1
var _tick := 0.0
## Viertel: {peer: {level, next}}
var _heat := {}
var _show := -1.0
var _show_actor: Node3D
var _cam := Camera3D.new()
var _layer := CanvasLayer.new()
var _title := Label.new()
var _under := Label.new()
var powers: Node3D
## Grenzen: [Viertel, Viertel, Orte …] aus dem Raster.
var _fronts: Array = []
var _war_tick := 60.0
var _join_tick := 60.0
var _skirmish := 300.0
var _sign: Control
## Seltene Bosse, die zuletzt da waren.
var _recent: Array = []
## Viertel: {peer, caller, done, next, at}. Wer den Spieler verrät, ruft an; danach kommt ein Trupp.
var _alarm := {}
## Tote Bandenleute, die noch keiner entdeckt hat: {area, at, killer, until}
var _dead: Array = []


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
	powers = preload("res://boss_powers.gd").new()
	add_child(powers)
	powers.setup(world)
	world.extras.brains[&"gang_double"] = powers.think_double
	world.extras.deaths[&"gang_double"] = powers.double_dead
	preload("res://merchant_rig.gd").warm()
	var sign_layer := CanvasLayer.new()
	sign_layer.layer = 4
	add_child(sign_layer)
	_sign = preload("res://gang_sign.gd").new()
	_sign.world = world
	sign_layer.add_child(_sign)


func reset_session() -> void:
	areas = []
	_heat.clear()
	_recent.clear()
	_alarm.clear()
	_dead.clear()
	_homes.clear()
	_war_tick = 60.0
	_join_tick = 60.0
	_skirmish = 300.0
	powers.reset_session()
	_end_show()


# ---------------------------------------------------------------- Viertel

## Neun Viertel aus den Gebäuden der Stadt, auf jedem Rechner gleich.
func _survey() -> void:
	if not _centers.is_empty():
		return
	var spots: Array[Vector2] = []
	for site in world.city.buildings:
		var at := Vector2(site.global_position.x,site.global_position.z)
		if at.length()<1100.0 and site.get_meta("style","")=="" and world.city.get_parent().roads.town_at(at)!=1:
			spots.append(at.snappedf(0.01))
	spots.sort_custom(func(a,b): return a.x<b.x or a.x==b.x and a.y<b.y)
	if spots.is_empty():
		return
	_centers = [spots[spots.size()/2]]
	while _centers.size()<COUNTY:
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
		sums.resize(COUNTY)
		counts.resize(COUNTY)
		for spot in spots:
			var area := _nearest(spot)
			sums[area] += spot
			counts[area] += 1
		for i in COUNTY:
			if counts[i]>0:
				_centers[i] = sums[i]/counts[i]
	var clock_home := _clock_home()
	var stations: Array = world.city.buildings.filter(func(site): return site.get_meta("kind","")=="police" and site.get_meta("style","")=="").map(func(site): return Vector2(site.global_position.x,site.global_position.z))
	var clockwork := _nearest(clock_home)
	_centers[clockwork] = clock_home
	var taken_station := false
	for i in COUNTY:
		if i==clockwork:
			continue
		# Mitte auf ein Haus legen, damit der Block wirklich aus Häusern besteht. Eines bekommt die Wache.
		var best := _centers[i]
		var gap := INF
		for spot in spots:
			if spot.distance_squared_to(_centers[i])<gap and spot.distance_to(clock_home)>BLOCK_CLOCK+BLOCK*1.6:
				gap = spot.distance_squared_to(_centers[i])
				best = spot
		_centers[i] = best
	for station: Vector2 in stations:
		var near := _nearest(station)
		if near!=clockwork and not taken_station:
			taken_station = true
			_centers[near] = station
			_station = near
	for near: Vector2 in KURO_SPOTS:
		var best := near
		var gap := INF
		for site in world.city.buildings:
			var at := Vector2(site.global_position.x,site.global_position.z).snappedf(0.01)
			if site.get_meta("style","")=="japan" and site.get_meta("kind","")!="police" and at.distance_squared_to(near)<gap and at not in _centers:
				gap = at.distance_squared_to(near)
				best = at
		_centers.append(best)
		spots.append(best)
	for spot in spots+[clock_home]:
		var middle := Vector2i((spot/CELL).floor())
		for x in range(-2,3):
			for y in range(-2,3):
				var cell := middle+Vector2i(x,y)
				var at := (Vector2(cell)+Vector2(0.5,0.5))*CELL
				var area := _nearest(at)
				if not cells.has(cell) and at.distance_to(_centers[area])<(BLOCK_CLOCK if area==clockwork else BLOCK):
					cells[cell] = area
	var grounds := CLOCK_SITE.grow(34.0)
	for x in range(floori(grounds.position.x/CELL),ceili(grounds.end.x/CELL)):
		for y in range(floori(grounds.position.y/CELL),ceili(grounds.end.y/CELL)):
			cells[Vector2i(x,y)] = clockwork
	# Nachbarn, die sich auf dem Weg zueinander begegnen können.
	for i in AREAS:
		var other := -1
		for k in AREAS:
			if k!=i and (other<0 or _centers[k].distance_squared_to(_centers[i])<_centers[other].distance_squared_to(_centers[i])):
				other = k
		_fronts.append([i,other,[_centers[i]+(_centers[other]-_centers[i]).normalized()*BLOCK]])
	var middle_of_town := Vector2.ZERO
	for center in _centers.slice(0,COUNTY):
		middle_of_town += center/COUNTY
	var used := {}
	for center in _centers.slice(0,COUNTY):
		var away: Vector2 = center-middle_of_town
		var word := ""
		if away.length()<130.0:
			word = "Altstadt"
		else:
			word = ["Ostend","Südosten","Südkai","Südwestring","Westhang","Nordwesten","Nordhafen","Nordost-Siedlung"][posmod(roundi(away.angle()/(PI/4.0)),8)]
		while used.has(word):
			word = {"Altstadt":"Neustadt","Ostend":"Osthafen","Südkai":"Südstadt","Westhang":"Westring","Nordhafen":"Nordviertel"}.get(word,"Außen-"+word)
		used[word] = true
		_names.append(word)
	_names.append_array(KURO_NAMES)


func _clock_home() -> Vector2:
	var layout: Script = world.get_node("Landscape").heist_layout
	return layout.BUILDING.get_center() if layout else Vector2(-515,-604)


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
	var total := rng.randi_range(8,14)
	match kind:
		"gang":
			var taken := areas.map(func(entry): return entry.get("title",""))
			var paints := areas.filter(func(entry): return entry.kind=="gang").map(func(entry): return entry.color)
			while title=="" or title in taken:
				title = KURO_GANGS[rng.randi_range(0,KURO_GANGS.size()-1)] if area>=COUNTY else SINGLE[rng.randi_range(0,SINGLE.size()-1)] if area>=COUNTY or rng.randf()<0.4 else "%s %s" % [FIRST[rng.randi_range(0,FIRST.size()-1)],SECOND[rng.randi_range(0,SECOND.size()-1)]]
			var tries := 0
			while tries<30 and (tries==0 or color.to_html(false) in paints.map(func(c): return Color(c).to_html(false))):
				color = Color(COLORS[rng.randi_range(0,COLORS.size()-1)])
				tries += 1
		"police":
			title = "Polizeirevier"
			color = Color("#4b83e0")
			total = rng.randi_range(8,12)
		"rich":
			title = "Privatbesitz"
			color = Color("#e3c34a")
			total = rng.randi_range(7,11)
		"uhrwerk":
			title = "Das Uhrwerk"
			color = Color("#c98a3a")
			boss = {"name":"Direktor Aurel Kranich","title":"Hüter der gezählten Stunden","temper":"kalt","lines":[],"uniform":"kranich","gun":&"gold_revolvers","outfit":{}}
			total = 12
	if kind!="uhrwerk":
		var rare := _free_rare(kind,area)
		if not rare.is_empty() and rng.randf()<RARE:
			boss = _rare_boss(rare[rng.randi_range(0,rare.size()-1)])
			title = Bosses.PEOPLE[boss.id].crew
			_recent.append(boss.id)
			if _recent.size()>6:
				_recent.pop_front()
		else:
			boss = Looks.boss(kind,color,rng,areas.map(func(entry): return entry.boss.get("head","")))
		if area>=COUNTY and not boss.has("id"):
			boss.name = "%s „%s“ %s" % [(KURO_LADIES if boss.head in Looks.WOMEN else KURO_FIRST)[rng.randi_range(0,3)],boss.nick,KURO_LAST[rng.randi_range(0,KURO_LAST.size()-1)]]
		boss.trait = TRAITS.keys()[rng.randi_range(1,TRAITS.size()-1)] if rng.randf()<0.45 else ""
		boss.title = ("Seltener Boss · " if boss.has("id") else "Boss · " if kind=="gang" else "Revierleiter · " if kind=="police" else "Eigentümer · ")+str(boss.get("title",title))
		boss.police = kind=="police"
	boss.seed = rng.randi()
	return {"name":_names[area],"center":_centers[area],"kind":kind,"title":title,"color":color,"boss":boss,"total":total,"alive":total,"phase":"held","until":0.0,"fallen":0,"v":VERSION,"style":_style(boss,rng)}


## Woran man die Leute erkennt: Jacke wie der Boss, dazu eine gemeinsame Maske als Bandenzeichen.
func _style(boss: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var sets: Array = boss.get("appearance",{}).get("sets",[])
	if sets.size()<2:
		return {}
	return {"body":sets[1],"sign":Looks.SIGNS[rng.randi_range(0,Looks.SIGNS.size()-1)]}


## Seltene Bosse, die gerade kein Viertel führen und nicht eben erst da waren.
func _free_rare(kind: String, area: int) -> Array:
	var busy := []
	for i in areas.size():
		if i!=area:
			busy.append(str(areas[i].boss.get("id","")))
	return Bosses.PEOPLE.keys().filter(func(id): return Bosses.PEOPLE[id].kind==kind and not str(id) in busy and not id in _recent)


static func _rare_boss(id: StringName) -> Dictionary:
	var who: Dictionary = Bosses.PEOPLE[id]
	return {"id":id,"name":who.name,"title":who.title,"temper":who.temper,"lines":who.lines,"cry":who.cry,"gun":who.gun,"power":who.power,"health":who.health,"appearance":{"merchant":id,"cut":2}}


## Seltenen Boss mit seinen Leuten hierher setzen (Cheat /boss).
func cheat_boss(id: StringName, player: CharacterBody3D) -> String:
	var index := area_at(player.global_position)
	if index<0 or areas.is_empty() or areas[index].kind=="uhrwerk":
		return "Hier ist kein Viertel, das ein Boss führen kann."
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for record in world.extras.of(&"gang")+world.extras.of(&"gang_boss"):
		if record.data.area==index:
			world.extras.remove(record.id)
	var known := Bosses.PEOPLE.has(id)
	areas[index] = _found(Bosses.PEOPLE[id].kind if known else "gang",index,rng)
	if known:
		areas[index].boss.merge(_rare_boss(id),true)
		areas[index].boss.title = "Seltener Boss · "+str(Bosses.PEOPLE[id].title)
		areas[index].title = Bosses.PEOPLE[id].crew
	_heat.erase(index)
	var way: Vector3 = player.view_direction().slide(Vector3.UP).normalized()
	enter_boss(index,world.population._ground(Vector2(player.global_position.x,player.global_position.z)+Vector2(way.x,way.z)*9.0),player)
	return "%s führt jetzt %s." % [areas[index].boss.name,areas[index].name]


## Neue Aufteilung (Host, bei jedem neuen Spielstand).
func found_all(seed_value := 0) -> void:
	_survey()
	if _centers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value!=0 else randi()
	areas = []
	var villas := []
	villas.resize(AREAS)
	villas.fill(0)
	for home in world.city.residences:
		if home.get_meta("kind","")=="villa":
			villas[_nearest(Vector2(home.global_position.x,home.global_position.z))] += 1
	var clockwork := _nearest(_clock_home())
	var kinds := {}
	kinds[clockwork] = "uhrwerk"
	if _station>=0:
		kinds[_station] = "police"
	var posh := -1
	for i in COUNTY:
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
		for key in ["foe","foe_until","hunted","boss_at"]:
			area.erase(key)
		if area.phase=="held" and int(area.fallen)>0:
			area.alive = int(area.alive)+int(area.fallen)
			area.fallen = 0
	return state


func restore(state: Array) -> void:
	_survey()
	if state.size()!=AREAS and state.size()!=COUNTY or state.any(func(area): return int(area.get("v",0))!=VERSION):
		found_all()
		return
	areas = state.duplicate(true)
	# Spielstände von vor Kurogane: die neuen Viertel kommen dazu.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	while areas.size()<AREAS:
		areas.append(_found("gang",areas.size(),rng))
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
	if not multiplayer.is_server():
		return
	var now: float = world.clock.seconds()
	_wage_war(now)
	for i in areas.size():
		var area: Dictionary = areas[i]
		if area.phase=="free" and now>float(area.until):
			_take_over(i)
	for record in world.extras.live():
		if record.kind in [&"gang",&"gang_double",&"officer"] and record.actor.health>0 and not world.extras.nearest_player(record.actor.global_position,95.0):
			world.extras.remove(record.id)
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player):
			continue
		var index := area_at(player.global_position)
		if index>=0 and areas[index].phase!="free" and not (areas[index].kind=="uhrwerk" and _clock_done()):
			_populate(index,player)
			_house_members(index,player,now)
	for i in areas.size():
		_follow_fight(i,now)


# --- Krieg an den Grenzen, Nachwuchs ---

func _rivals(a: int, b: int) -> bool:
	var one: Dictionary = areas[a]
	var two: Dictionary = areas[b]
	# Ums Polizeirevier machen Banden einen Bogen.
	if one.kind=="police" or two.kind=="police":
		return false
	# Polizei und Wachdienst lassen sich gegenseitig in Ruhe.
	return a!=b and (one.kind=="gang" or two.kind=="gang") and one.kind!="uhrwerk" and two.kind!="uhrwerk" and one.phase=="held" and two.phase=="held" and int(one.alive)>0 and int(two.alive)>0


func _wage_war(now: float) -> void:
	_war_tick -= 0.6
	_join_tick -= 0.6
	_skirmish -= 0.6
	var changed := false
	if _war_tick<=0.0:
		# Fern der Spieler nur als Zahlen: Zwei Nachbarn geraten aneinander, der Schwächere verliert eher mehr.
		_war_tick = randf_range(70.0,130.0)
		var open := _fronts.filter(func(front): return _rivals(front[0],front[1]))
		if not open.is_empty():
			var front: Array = open.pick_random()
			var one: Dictionary = areas[front[0]]
			var two: Dictionary = areas[front[1]]
			for pair in [[one,two],[two,one]]:
				var odds: float = float(pair[1].alive)/float(pair[0].alive+pair[1].alive)
				var lost := int(randf()<odds+0.15)+int(randf()<odds*0.5)
				if int(pair[0].alive)-lost>=LEAST:
					pair[0].alive = int(pair[0].alive)-lost
					changed = changed or lost>0
				pair[0].foe = pair[1].title
				pair[0].foe_until = now+150.0
	if _join_tick<=0.0:
		_join_tick = randf_range(40.0,80.0)
		var growing := areas.filter(func(area): return area.kind!="uhrwerk" and area.phase=="held" and not area.has("hunted") and int(area.alive)<roundi(int(area.get("base",area.total))*GROWTH) and now>float(area.get("hunted",-INF)))
		if not growing.is_empty():
			var area: Dictionary = growing.pick_random()
			if not area.has("base"):
				area.base = area.total
			area.alive = int(area.alive)+randi_range(1,2)
			area.total = maxi(area.total,area.alive)
			changed = true
	if _skirmish<=0.0:
		_skirmish = 9.0
		if _start_skirmish(now):
			_skirmish = randf_range(420.0,800.0)
	if changed:
		_publish()


## Steht ein Spieler nahe einer Grenze, treffen dort zwei Trupps wirklich aufeinander.
func _start_skirmish(now: float) -> bool:
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player):
			continue
		var here := Vector2(player.global_position.x,player.global_position.z)
		for front in _fronts:
			if not _rivals(front[0],front[1]):
				continue
			for pair in [[front[0],front[1]],[front[1],front[0]]]:
				var gap := _centers[pair[1]].distance_to(here)
				if gap>18.0 and gap<FRONT and _visit(pair[0],pair[1],player,now):
					return true
	return false


func skirmish(a: int, b: int, at: Vector2, now: float) -> bool:
	var middle: Dictionary = world.characters.sidewalk(at,1.0)
	if middle.is_empty() or middle.at.distance_to(Vector3(at.x,middle.at.y,at.y))>40.0:
		return false
	var made := {a:0,b:0}
	var way := (_centers[b]-_centers[a]).normalized()
	for index: int in [a,b]:
		for i in 9:
			if made[index]>=mini(3,int(areas[index].alive)) or world.extras.of(&"gang").size()>=14:
				break
			var side := -1.0 if index==a else 1.0
			var spot: Dictionary = world.characters.sidewalk(Vector2(middle.at.x,middle.at.z)+way*side*randf_range(5.0,10.0)+Vector2(randf_range(-5,5),randf_range(-5,5)),1.0 if i%2==0 else -1.0)
			if spot.is_empty() or absf(spot.at.y-middle.at.y)>3.0 or world.characters._blocked(spot.at) or spot.at.distance_to(middle.at)>24.0:
				continue
			var record := enlist(index,spot.at)
			record.data.goal = middle.at
			record.data.raid = now+45.0
			made[index] += 1
	for index: int in [a,b]:
		areas[index].foe = areas[b if index==a else a].title
		areas[index].foe_until = now+150.0
	return made[a]>0 and made[b]>0


## Gegner aus einer verfeindeten Bande in Sicht.
func _enemy(record: Dictionary) -> Dictionary:
	var actor: Node3D = record.actor
	var best := {}
	var gap := 27.0
	for other in world.extras.of(&"gang"):
		if other.data.area==record.data.area or other.actor.health<=0 or not _rivals(record.data.area,other.data.area):
			continue
		var there: float = other.actor.global_position.distance_to(actor.global_position)
		if there<gap:
			gap = there
			best = other
	return best


func _fight(record: Dictionary, foe: Dictionary, delta: float) -> bool:
	var actor: Node3D = record.actor
	var target: Node3D = foe.actor
	var now: float = world.clock.seconds()
	var from := actor.global_position+Vector3.UP*1.35
	var chest := target.global_position+Vector3.UP*1.1
	var clear: bool = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,chest,1)).is_empty()
	actor.response_look = chest
	if not clear or from.distance_to(chest)>22.0:
		actor.armed = false
		world.extras.go(record,delta,target.global_position,3.6,"Bandenkrieg")
		return true
	actor.armed = true
	world.extras.stand(record,delta,"Bandenkrieg")
	if _molotov(record,target.global_position,now):
		return true
	if now>=float(record.data.get("shot",0.0)):
		record.data.shot = now+randf_range(0.9,1.7)
		var gun: StringName = actor.duty_weapon if actor.uniform else actor.civilian_sidearm
		if gun==&"" or now<float(record.data.get("aim",0.0)):
			return true
		var end := chest+Vector3(randf_range(-1,1),randf_range(-0.6,0.8),randf_range(-1,1))*0.9
		var strikes := randf()<0.34
		if strikes:
			end = chest+Vector3(randf_range(-0.12,0.12),randf_range(-0.25,0.3),0)
			target.wound_power = world.field_site.wound_power(gun,from.distance_to(end))
			target.wound_point = end
		var normals := PackedVector3Array([Vector3.ZERO])
		var hits := PackedInt32Array([world.field_site.FLESH if strikes else -1])
		var way := from.direction_to(end)
		var stop := end if strikes else end+way*6.0
		world.field_site._shot_effect(from,PackedVector3Array([stop]),normals,hits,false,true,Vector3.INF,Vector3.FORWARD,0,false,gun)
		if not multiplayer.get_peers().is_empty():
			world.field_site._shot_effect.rpc(from,PackedVector3Array([stop]),normals,hits,false,true,Vector3.INF,Vector3.FORWARD,0,false,gun)
		if strikes:
			target.receive_shot(randi_range(22,38),from,0,1.0,end)
	return true


## Etwa jeder Vierte hat Molotows dabei. Zwischen zwei Würfen einer Gruppe vergeht Zeit, sonst brennt gleich alles.
func _molotov(record: Dictionary, at: Vector3, now: float) -> bool:
	if not record.data.has("bottles"):
		record.data.bottles = randi_range(1,2) if randf()<0.28 else 0
		record.data.bottle_at = now+randf_range(2.0,7.0)
	if int(record.data.bottles)<=0 or now<float(record.data.bottle_at) or now<_last_bottle+6.0:
		return false
	var actor: Node3D = record.actor
	var gap: float = actor.global_position.distance_to(at)
	var hand := actor.global_position+Vector3.UP*1.75
	if gap<7.0 or gap>24.0 or absf(at.y-actor.global_position.y)>4.0 \
		or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hand,at+Vector3.UP*1.2,1)).is_empty() \
		or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hand,hand+Vector3.UP*2.5,1)).is_empty():
		return false
	# Nicht auf die eigenen Leute.
	for other in world.extras.of(&"gang"):
		if other.data.area==record.data.area and other.actor.health>0 and other.actor.global_position.distance_to(at)<3.4:
			return false
	_last_bottle = now
	record.data.bottles -= 1
	record.data.bottle_at = now+randf_range(9.0,16.0)
	actor.strike = 0.30
	world.extras.flash(record,0)
	var off := Vector3(randf_range(-1,1),0,randf_range(-1,1))*1.2
	world.ordnance.throw_item(0,&"molotov",hand,preload("res://boss_powers.gd")._lob(hand,at+off,1.0))
	return true


var _last_bottle := -100.0


func _take_over(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var kind: String = ["gang","gang","gang","police","rich"][rng.randi_range(0,4)]
	areas[index] = _found(kind,index,rng)
	_publish()


func _tell_all(text: String) -> void:
	_news(text)
	if not multiplayer.get_peers().is_empty():
		_news.rpc(text)


@rpc("authority","call_remote","reliable")
func _news(text: String) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gear.notice(text)


## Der Kampf läuft weiter, auch wenn er aus dem kleinen Block herausgetragen wird.
func _follow_fight(index: int, now: float) -> void:
	var area: Dictionary = areas[index]
	if area.phase!="held" or not area.has("hunted"):
		return
	if now>float(area.hunted)+FORGET-100.0:
		# Lange nichts passiert: Es wird wieder aufgefüllt und vergessen.
		area.alive = int(area.alive)+int(area.fallen)
		area.fallen = 0
		for key in ["hunted","boss_at"]:
			area.erase(key)
		_alarm.erase(index)
		_heat.erase(index)
		_publish()
		return
	var best: CharacterBody3D = null
	var gap := 170.0
	for player in world.players.get_children():
		var there := Vector2(player.global_position.x,player.global_position.z).distance_to(_centers[index])
		if player.health>0 and there<gap and not world.bar.contains(player.global_position):
			gap = there
			best = player
	if best:
		_run_alarm(index,best)


## So viele müssen fallen, bis der Boss kommt.
static func quota(area: Dictionary) -> int:
	return int(area.fallen)+int(area.alive)


func members(index: int) -> Array:
	return world.extras.of(&"gang").filter(func(record): return record.data.area==index and record.actor.health>0 and record.actor.ko==0)


## Posten außen am Gelände des Zentralamts, möglichst nah am Spieler.
func _clock_post(here: Vector2) -> Dictionary:
	if world.heist and world.heist.phase_is_active():
		return {}
	var best := {}
	var gap := INF
	for i in 5:
		var at := Vector2(randf_range(CLOCK_SITE.position.x+4.0,CLOCK_SITE.end.x-4.0),CLOCK_SITE.end.y+randf_range(5.0,16.0)) if randf()<0.7 else Vector2(CLOCK_SITE.position.x-randf_range(5.0,14.0),randf_range(CLOCK_SITE.position.y+20.0,CLOCK_SITE.end.y))
		if at.distance_to(here)<gap and at.distance_to(here)>24.0:
			gap = at.distance_to(here)
			best = {"at":world.population._ground(at)}
	return best


func _populate(index: int, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var around: Array = members(index).filter(func(record): return not record.data.has("home")) if area.kind!="police" else world.extras.of(&"officer").filter(func(record): return record.data.area==index and record.actor.health>0)
	if area.phase=="held" and area.alive>0 and not _alarm.has(index) and around.size()<mini(NEAR if area.kind in ["gang","uhrwerk"] else NEAR+(3 if world.street_cops.uneasy(index) else 2),area.alive):
		var here := Vector2(player.global_position.x,player.global_position.z)
		var wish := here+Vector2.from_angle(randf()*TAU)*randf_range(26.0,50.0)
		var spot: Dictionary = world.characters.sidewalk(wish,1.0 if randf()<0.5 else -1.0) if area.kind!="uhrwerk" else _clock_post(here)
		if not spot.is_empty() and area_at(spot.at)==index and spot.at.distance_to(player.global_position)>24.0 and spot.at.distance_to(player.global_position)<75.0 \
			and absf(spot.at.y-player.global_position.y)<6.0 and not world.characters._blocked(spot.at):
			if area.kind=="police":
				world.street_cops.officer(index,spot.at)
			else:
				enlist(index,spot.at)


# --- Entdeckt: Anruf, Trupps, am Ende der Boss ---

## Ein Mitglied hat gemerkt, was los ist, und greift zum Handy.
func _raise_alarm(index: int, record: Dictionary, peer: int) -> void:
	_provoke(index,peer)
	if areas[index].phase!="held" or _alarm.has(index) and int(_alarm[index].caller)>0:
		return
	var now: float = world.clock.seconds()
	areas[index].hunted = now+100.0
	if _alarm.has(index) and now<float(_alarm[index].next):
		return
	_alarm[index] = {"peer":peer,"caller":record.id,"done":now+CALL_TIME,"next":now+CALL_TIME+9.0,"until":now+120.0}
	world.extras.say(record,["Verstärkung! SOFORT!","Wir werden angegriffen! Schickt alle!","Die legen uns um! Kommt her!"].pick_random(),CALL_TIME)


func _run_alarm(index: int, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var now: float = world.clock.seconds()
	if area.phase!="held":
		return
	if int(area.alive)<=0:
		# Keiner mehr übrig: Der Boss kommt selbst.
		if not area.has("boss_at"):
			area.boss_at = now+6.0
		elif now>float(area.boss_at):
			_call_boss(index,player)
		return
	if not _alarm.has(index):
		return
	var alarm: Dictionary = _alarm[index]
	if int(alarm.caller)>0:
		var caller: Dictionary = world.extras.all.get(alarm.caller,{})
		if caller.is_empty() or caller.actor.health<=0:
			# Vor dem Ende des Anrufs erwischt: Es kommt niemand, bis der Nächste anruft.
			alarm.caller = 0
			alarm.next = now+2.0
		elif now>=float(alarm.done):
			alarm.caller = 0
			alarm.next = now+9.0
			_send_backup(index,int(alarm.peer),player)
		return
	if now>float(alarm.next) and members(index).is_empty():
		# Der Trupp ist gefallen, bevor jemand anrufen konnte: Der Rest kommt von selbst.
		alarm.next = now+9.0
		_send_backup(index,int(alarm.peer),player)
	elif now>float(alarm.until):
		_alarm.erase(index)


## Noch Leute in Reserve: ein Trupp rückt an. Sonst kommt der Boss.
func _send_backup(index: int, peer: int, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var foe := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not foe or foe.health<=0:
		foe = player
	var reserve := int(area.alive)-members(index).size()
	if reserve<=0:
		_call_boss(index,foe)
		return
	var sent := 0
	var here := Vector2(foe.global_position.x,foe.global_position.z)
	var way := Vector2.from_angle(randf()*TAU)
	for attempt in 26:
		if sent>=mini(WAVE,reserve):
			break
		if attempt%8==7:
			way = Vector2.from_angle(randf()*TAU)
		var wish := here+way*randf_range(26.0,42.0)+Vector2(randf_range(-6,6),randf_range(-6,6))
		var spot: Dictionary = world.characters.sidewalk(wish,1.0 if attempt%2==0 else -1.0) if area.kind!="uhrwerk" or attempt%3==2 else {"at":world.population._ground(wish)}
		if spot.is_empty() or spot.at.distance_to(foe.global_position)<20.0 or spot.at.distance_to(foe.global_position)>75.0 or absf(spot.at.y-foe.global_position.y)>8.0 or world.characters._blocked(spot.at):
			continue
		var record := enlist(index,spot.at,true)
		record.data.goal = foe.global_position-Vector3.UP*0.85
		record.data.raid = world.clock.seconds()+45.0
		world.extras.attack(record.actor,peer,40.0)
		sent += 1


## Findet jemand die Leiche eines Kumpels, weiß er Bescheid.
func _notice_dead(record: Dictionary, index: int) -> void:
	var now: float = world.clock.seconds()
	var eye: Vector3 = record.actor.global_position+Vector3.UP*1.4
	for body in _dead.duplicate():
		if now>float(body.until):
			_dead.erase(body)
		elif body.area==index and eye.distance_to(body.at)<18.0 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,body.at+Vector3.UP*0.4,1)).is_empty():
			_dead = _dead.filter(func(other): return other.area!=index)
			_raise_alarm(index,record,int(body.killer))
			return


## Schießerei mit einer Bande: Zivilisten, Polizei und Sanitäter halten sich heraus.
func war_zone(at: Vector3, peer: int) -> bool:
	for kind in [&"gang",&"gang_boss",&"gang_double"]:
		for record in world.extras.of(kind):
			var gap: float = record.actor.global_position.distance_to(at)
			if gap<70.0 and (record.actor.health<=0 or kind!=&"gang" or hostile(record.data.area,peer)):
				return true
	var index := area_at(at)
	return index>=0 and index<areas.size() and areas[index].kind!="police" and float(areas[index].get("hunted",-INF))-85.0>world.clock.seconds()


func fallen_here(at: Vector3) -> bool:
	for kind in [&"gang",&"gang_boss",&"gang_double",&"crooked",&"psycho"]:
		for record in world.extras.of(kind):
			if record.actor.health<=0 and record.actor.global_position.distance_to(at)<2.5:
				return true
	return false


## Ein Mitglied hinstellen. Kleidung in den Farben der Bande.
func enlist(index: int, at: Vector3, guard := false) -> Dictionary:
	var area: Dictionary = areas[index]
	var tint: String = "#"+Color(area.color).to_html(false)
	var seed_value := randi()
	var look := {"seed":seed_value,"health":100,"meta":{"stash_guard":true,"gang":index}}
	if area.boss.has("id"):
		# Leute eines seltenen Bosses tragen seine Kleidung.
		look.merge({"title":area.title,"sidearm":[&"pistol",&"heavy_pistol",&"machine_pistol",&"pump_shotgun"][seed_value%4],"appearance":Looks.crew(area.boss.id,seed_value,area.color)},true)
		if area.kind=="police":
			look.merge({"police":true,"meta":{"gang":index}},true)
		return _place_member(index,at,look,guard)
	match area.kind:
		"gang":
			var style: Dictionary = area.get("style",{})
			var head: String = style.get("sign","h_tuch") if seed_value%5<3 else Looks.FACES[(seed_value/5)%Looks.FACES.size()]
			var sets := [head,style.get("body","b_daune")]
			if (seed_value/11)%3==0:
				sets.append("x_schal")
			look.merge({"title":area.title,"sidearm":[&"pistol",&"pistol",&"machine_pistol",&"heavy_pistol",&"pump_shotgun"][seed_value%5],"appearance":Looks.mix(sets,seed_value,area.color)},true)
		"uhrwerk":
			look.merge({"title":"Uhrwerk-Wache","uniform":["office_guard","office_guard","office_supervisor"][seed_value%3],"sidearm":[&"pistol",&"heavy_pistol",&"machine_pistol"][seed_value%3]},true)
		"police":
			look.merge({"title":"Fußstreife","police":true,"sidearm":&"pistol","meta":{"gang":index}},true)
			look.meta = {"gang":index}
		"rich":
			look.merge({"title":"Wachdienst","uniform":"security","sidearm":&"pistol"},true)
	return _place_member(index,at,look,guard)


func _place_member(index: int, at: Vector3, look: Dictionary, guard: bool) -> Dictionary:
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


## Hostile Bandenleute und Polizei beschießen sich zuerst gegenseitig, bevor sie sich um den Spieler kümmern.
func rival_of_police(officer: Node3D) -> Node3D:
	if areas.is_empty() or not officer.get("uniform") or officer.has_meta("gang"):
		return null
	var now := Time.get_ticks_msec()
	var known: Array = officer.get_meta("gang_rival",[0,null])
	if now<int(known[0]):
		return known[1] if is_instance_valid(known[1]) and known[1].health>0 and known[1].ko==0 else null
	var best: Node3D = null
	var gap := 30.0
	for kind in [&"gang",&"gang_boss",&"psycho"]:
		for record in world.extras.of(kind):
			var actor: Node3D = record.actor
			if actor.health<=0 or actor.ko!=0 or (str(record.data.get("phase","")) not in ["hunt","flee","duel"] if kind==&"psycho" else actor.defense_peer==0 and actor.last_attacker==0):
				continue
			var there: float = actor.global_position.distance_to(officer.global_position)
			if there<gap and world.population._can_see(officer,actor.global_position+Vector3.UP*1.1):
				gap = there
				best = actor
	officer.set_meta("gang_rival",[now+350+randi()%150,best])
	return best


func _cop_near(record: Dictionary) -> Dictionary:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	if now>float(data.get("cop_next",0.0)):
		data.cop_next = now+0.5
		data.cop = null
		var gap := 27.0
		for body in get_tree().get_nodes_in_group("county_actor"):
			if body.get("uniform") and body.health>0 and body.ko==0 and body.visible and not body.has_meta("gang") and not is_instance_valid(body.seated_car):
				var there: float = body.global_position.distance_to(record.actor.global_position)
				if there<gap and world.population._can_see(record.actor,body.global_position+Vector3.UP*1.1):
					gap = there
					data.cop = body
	var cop: Variant = data.get("cop")
	return {"actor":cop} if is_instance_valid(cop) and cop.health>0 and cop.ko==0 else {}


## Leute im Haus: gehen durch die Zimmer. Wer hier mit Maske einbricht, hat den Streit angefangen.
func _at_home(record: Dictionary, delta: float, player: CharacterBody3D) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var site: Node3D = data.home
	if player and site.inside_footprint(player.global_position,0.2) and world.crime.masked(player.get_multiplayer_authority()) and world.extras.sees(actor,player,14.0):
		world.extras.say(record,["Hier wird EINGEBROCHEN!","Falsches Haus, Freundchen!","Der klaut bei UNS?!"].pick_random())
		_provoke(record.data.area,player.get_multiplayer_authority())
		return
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,"Zu Hause")
	elif world.extras.go(record,delta,data.goal,1.2,"Zu Hause") or actor.nav_blocked>2.0:
		actor.nav_blocked = 0.0
		data.pause = now+randf_range(4.0,12.0)
		data.goal = world.security._staff_spot(site,int(data.floor),randi()%97,0)


## Wohnungen im Bandenblock sind bewohnt: Beim Einbrechen trifft man auf mehrere von ihnen.
var _homes := {}
const HOME_KINDS := ["house","villa","terrace","apartment"]


func _house_members(index: int, player: CharacterBody3D, now: float) -> void:
	var area: Dictionary = areas[index]
	if area.kind not in ["gang","rich"] or area.phase!="held":
		return
	var site: Node3D = world.city.nearest_building(player.global_position,12.0)
	if not site or not str(site.get_meta("kind","")) in HOME_KINDS or not site.uses_generated_rooms() or world.property_owners.has(str(site.name)) or now<float(_homes.get(site.name,-1.0)) \
		or site.get_meta("underground_bar",false):
		return
	_homes[site.name] = now+300.0
	if randf()>0.80:
		return
	var free := int(area.alive)-members(index).size()
	for i in mini(randi_range(2,4),free):
		var level := randi()%mini(3,maxi(1,site.storeys+1))
		var at: Vector3 = world.security._staff_spot(site,level,randi()%97,0)
		if at.distance_to(player.global_position)<4.0 or world.extras.of(&"gang").any(func(other): return other.actor.global_position.distance_to(at)<1.2):
			continue
		var record := enlist(index,at)
		record.data.home = site
		record.data.floor = level


## Schießerei im Block: Ein Trupp der Nachbarn taucht absichtlich im fremden Viertel auf.
func _visit(a: int, b: int, player: CharacterBody3D, now: float) -> bool:
	var made := 0
	var home := _centers[b]
	var way := (_centers[a]-home).normalized()
	var goal: Dictionary = world.characters.sidewalk(home+way*14.0,1.0)
	if goal.is_empty():
		return false
	for i in 14:
		if made>=mini(3,int(areas[a].alive)) or world.extras.of(&"gang").size()>=16:
			break
		var spot: Dictionary = world.characters.sidewalk(home+way*randf_range(38.0,56.0)+Vector2(randf_range(-12,12),randf_range(-12,12)),1.0 if i%2==0 else -1.0)
		if spot.is_empty() or spot.at.distance_to(player.global_position)<20.0 or spot.at.distance_to(player.global_position)>110.0 or world.characters._blocked(spot.at):
			continue
		var record := enlist(a,spot.at)
		record.data.goal = goal.at
		record.data.raid = now+70.0
		made += 1
	for i in 10:
		if members(b).size()>=mini(4,int(areas[b].alive)):
			break
		var spot: Dictionary = world.characters.sidewalk(home+Vector2(randf_range(-22,22),randf_range(-22,22)),1.0 if i%2==0 else -1.0)
		if not spot.is_empty() and spot.at.distance_to(player.global_position)>14.0 and not world.characters._blocked(spot.at):
			enlist(b,spot.at)
	if made>0:
		# Die Hausherren bekommen es mit und kommen dazu.
		for record in members(b):
			if not record.data.has("home"):
				record.data.goal = goal.at
				record.data.raid = now+70.0
		for index: int in [a,b]:
			areas[index].foe = areas[b if index==a else a].title
			areas[index].foe_until = now+150.0
	return made>0


## Jemand liegt k. o. am Boden: zählt als Angriff, und wer es sieht, schlägt Alarm.
func knocked(actor: Node3D, peer: int) -> void:
	var index := int(actor.get_meta("gang"))
	if index<areas.size() and peer>0 and areas[index].kind!="police":
		areas[index].hunted = world.clock.seconds()+100.0
		_dead.append({"area":index,"at":actor.global_position,"killer":peer,"until":world.clock.seconds()+60.0})


func arrested(actor: Node3D, peer: int) -> void:
	var record: Dictionary = world.extras.record_of(actor)
	if not record.is_empty() and record.kind==&"gang" and not record.data.get("counted",false):
		_member_dead(record,peer)
		record.data.counted = true


## Toter Polizist im Polizeirevier (Host): Genug davon, und der Revierleiter kommt selbst.
func police_down(at: Vector3) -> void:
	var index := area_at(at)
	if index<0 or index>=areas.size() or areas[index].kind!="police" or areas[index].phase!="held" or int(areas[index].alive)<=0:
		return
	areas[index].alive = int(areas[index].alive)-1
	areas[index].fallen = int(areas[index].fallen)+1
	areas[index].hunted = world.clock.seconds()+100.0
	_publish()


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
			if actor.last_attacker>0:
				_raise_alarm(index,record,actor.last_attacker)
			record.look.health = actor.health
		if int(_alarm.get(index,{}).get("caller",0))==record.id:
			actor.response_look = player.global_position
			actor.armed = false
			world.extras.stand(record,delta,"Telefoniert")
			return
		_notice_dead(record,index)
		if int(mood.level)>WARNINGS:
			if now>float(mood.calm) and actor.defense_peer==0:
				mood.level = 0
			elif world.extras.sees(actor,player,30.0,true):
				_raise_alarm(index,record,peer)
				mood.calm = now+40.0
				world.extras.attack(actor,peer,14.0)
	if area.has("hunted") or actor.defense_peer!=0:
		# Polizei und Bande beschießen sich zuerst gegenseitig.
		var cop := _cop_near(record)
		if not cop.is_empty() and _fight(record,cop,delta):
			return
	if actor.defense_peer!=0 and player and _molotov(record,player.global_position-Vector3.UP*0.8,now):
		record.label = "Wirft"
		world.extras.stand(record,delta,"Wirft")
		return
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Greift an"
		return
	if not player or actor.defense_peer==0:
		var foe := _enemy(record)
		if not foe.is_empty() and _fight(record,foe,delta):
			return
	actor.armed = false
	actor.response_look = Vector3.INF
	if now<float(record.data.get("raid",0.0)):
		if world.extras.go(record,delta,record.data.goal,3.0,"Zieht los"):
			record.data.raid = 0.0
		return
	if is_instance_valid(record.data.get("home")):
		_at_home(record,delta,player)
		return
	if area.kind=="rich" and world.street_cops.check_house(record,delta,index):
		return
	world.characters._wander(record,delta,1.15,area.title)


func _member_dead(record: Dictionary, killer: int) -> void:
	var index: int = record.data.area
	if index>=areas.size() or areas[index].phase=="free" or record.data.get("counted",false):
		return
	var area: Dictionary = areas[index]
	area.alive = maxi(0,int(area.alive)-1)
	if killer>0:
		if area.phase=="held":
			area.fallen = int(area.fallen)+1
		area.hunted = world.clock.seconds()+100.0
		# Nur wer es mitbekommt, schlägt Alarm. Leise und allein erwischt bleibt es erst einmal unbemerkt.
		var spot: Vector3 = record.actor.global_position
		_dead.append({"area":index,"at":spot,"killer":killer,"until":world.clock.seconds()+90.0})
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
	if world.city.nearest_building(player.global_position,0.0):
		# Solange der Spieler drinnen ist, wartet der Boss draußen.
		return
	var here := Vector2(player.global_position.x,player.global_position.z)
	for attempt in 16:
		var wish := here+Vector2.from_angle(randf()*TAU)*randf_range(13.0,24.0)
		var spot: Dictionary = world.characters.sidewalk(wish,1.0 if attempt%2==0 else -1.0) if attempt<10 and areas[index].kind!="uhrwerk" else {"at":world.population._ground(wish)}
		if spot.is_empty() or spot.at.distance_to(player.global_position)<10.0 or spot.at.distance_to(player.global_position)>38.0 or absf(spot.at.y-player.global_position.y)>4.0 or world.characters._blocked(spot.at):
			continue
		enter_boss(index,spot.at,player)
		return


func enter_boss(index: int, at: Vector3, player: CharacterBody3D) -> void:
	var area: Dictionary = areas[index]
	var boss: Dictionary = area.boss
	area.phase = "boss"
	area.erase("boss_at")
	_alarm.erase(index)
	# Ein Boss hält richtig was aus, mit jedem Mitspieler in der Nähe mehr.
	var crew: int = world.players.get_children().filter(func(other): return other.health>0 and other.global_position.distance_to(at)<90.0).size()
	var strength: float = float(boss.get("health",340))*TOUGH*(1.35 if boss.get("trait","")=="tough" else 1.0)*(1.0+0.55*maxi(0,crew-1))
	var look := {"name":boss.name,"title":boss.title,"seed":int(boss.seed),"sidearm":boss.gun,"health":roundi(strength),"reach":60.0,
		"tint":"#"+Color(area.color).to_html(false),"meta":{"gang":index,"boss":true,"stash_guard":true}}
	if boss.has("appearance"):
		look.appearance = boss.appearance
	else:
		look.uniform = boss.uniform
	if boss.get("trait","")=="armor":
		look.meta.armor = true
	if boss.get("power","")=="charge":
		look.meta.front_shield = true
	var yaw := atan2(at.x-player.global_position.x,at.z-player.global_position.z)
	var record: Dictionary = world.extras.spawn(&"gang_boss",at,yaw,look,{"area":index,"since":world.clock.seconds(),"line":boss.lines.pick_random() if not boss.lines.is_empty() else "",
		"power":boss.get("power",""),"cry":boss.get("cry",[]),"haste":0.65 if boss.get("trait","")=="quick" else 1.0,"rage":0})
	for i in 3 if boss.get("trait","")=="guards" else 0:
		area.alive = int(area.alive)+1
		enlist(index,world.population._ground(Vector2(at.x,at.z)+Vector2(cos(yaw),-sin(yaw))*(1.6 if i%2==0 else -1.6)*(1.0+floorf(i/2.0))),true)
	_publish()
	_show_all(record,"",str(record.data.line),SHOW_TIME)


## Szene für alle, die nah genug sind; rundherum bleibt so lange alles stehen. Wer weit weg ist, merkt nichts davon.
func _show_all(record: Dictionary, mode: String, line: String, seconds: float) -> void:
	var at: Vector3 = record.actor.global_position
	var index: int = record.data.area
	_hold(at,seconds)
	if not multiplayer.get_peers().is_empty():
		_hold.rpc(at,seconds)
	for other in world.players.get_children():
		if other.health>0 and other.global_position.distance_to(at)<STAGE:
			var peer: int = other.get_multiplayer_authority()
			_provoke(index,peer)
			world.execution._protected[peer] = Time.get_ticks_msec()+roundi(seconds*1000.0)+1200
			if peer==multiplayer.get_unique_id():
				_present(record.id,index,line,mode)
			else:
				_present.rpc_id(peer,record.id,index,line,mode)


@rpc("authority","call_remote","reliable")
func _hold(at: Vector3, seconds: float) -> void:
	preload("res://sim_lod.gd").hold(at,STAGE,seconds)


## Kurzer Auftritt: Kamera fährt auf den Boss zu, Name groß im Bild.
@rpc("authority","call_remote","reliable")
func _present(id: int, index: int, line: String, mode := "") -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if record.is_empty() or not player or index>=areas.size() or world._active_panel!=null or player.tumbling():
		return
	world.execution._protected[multiplayer.get_unique_id()] = Time.get_ticks_msec()+6200
	_show_actor = record.actor
	_show_actor.always_detailed = true
	_show = 0.0
	_mode = mode
	if player.phone_raised and world.phone:
		world.phone.hide()
	var area: Dictionary = areas[index]
	_title.text = str(area.boss.name).to_upper()
	_title.add_theme_color_override("font_color",Color(RARE_GOLD) if area.boss.has("id") else Color(area.color))
	_under.text = "%s%s\n%s · %s" % [area.boss.title,", "+str(TRAITS[area.boss.trait]) if area.boss.get("trait","")!="" else "",area.title,area.name]
	_under.set_meta("line",line)
	if mode=="tod":
		_title.text = str(area.boss.name).to_upper()
		_under.text = "Gefallen  ·  "+area.title
	elif mode=="münze":
		_title.text = "DIE ZEIT GEHÖRT MIR"
		_under.text = "Direktor Aurel Kranich"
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
const COIN_TIME := 6.0
## So nah muss man sein, um eine Szene mitzuerleben. Im selben Umkreis steht alles still.
const STAGE := 60.0
const TOUGH := 3.1
var _mode := ""
var _coin: MeshInstance3D


## Er taumelt, geht in die Knie, sagt ein letztes Wort und kippt um.
func _film_death(actor: Node3D, front: Vector3, side: Vector3, foot: Vector3) -> void:
	var body: Node3D = actor.body
	var orbit := lerpf(-0.7,0.9,smoothstep(0.0,SHOW_TIME,_show))
	var low := smoothstep(1.0,2.0,_show)
	_place_cam(foot+front.rotated(Vector3.UP,orbit)*lerpf(3.3,2.9,smoothstep(0.0,3.4,_show))+Vector3.UP*lerpf(1.45,1.05,low),foot+Vector3.UP*lerpf(1.20,0.62,low)+front*0.3*smoothstep(3.2,4.0,_show))
	if _show>1.9 and _under.get_meta("line","")!="":
		# Wer stirbt, bleibt stumm: Das letzte Wort steht nur da.
		world.extras._say(actor.get_meta("extra"),str(_under.get_meta("line")),1.8,true)
		_under.set_meta("line","")
	if is_instance_valid(body):
		fall(body,_show)


static func fall(body: Node3D, time: float) -> void:
	var knees := smoothstep(0.9,1.7,time)
	var drop := smoothstep(3.3,3.9,time)
	if not body.has_meta("fall_y"):
		body.set_meta("fall_y",body.position.y)
	body.position.y = float(body.get_meta("fall_y"))-0.40*knees-0.34*drop
	body.rotation.x = -1.38*drop
	body._reach_hand(1,Vector3(0.05,0.24,-0.20),1.0-drop)
	body._reach_hand(0,Vector3(-0.20,-0.02,-0.12),1.0-drop)
	body._head.rotation.x = -0.30*knees+sin(time*3.0)*0.05*(1.0-drop)
	body._torso.rotation.x = -0.18*smoothstep(0.0,0.4,time)
	body._torso.rotation.z = sin(time*5.0)*0.07*(1.0-knees)
	for i in 2:
		body._thighs[i].rotation.x = lerpf(body._thighs[i].rotation.x,0.0,knees)
		body._shins[i].rotation.x = lerpf(body._shins[i].rotation.x,-1.45,knees*(1.0-drop))


## Kranich schnippt eine Münze: Sie trifft, die Zeit zieht sich, und er ist weg.
func _film_coin(actor: Node3D, front: Vector3, side: Vector3, foot: Vector3) -> void:
	var body: Node3D = actor.body
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player:
		return
	var hand := foot+Vector3.UP*1.32+front*0.42+side*0.20
	if not is_instance_valid(_coin):
		_coin = MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(0.075,0.075,0.014)
		_coin.mesh = shape
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color("#ffd76a")
		gold.emission_enabled = true
		gold.emission = Color("#63e3ff")
		gold.emission_energy_multiplier = 0.7
		_coin.material_override = gold
		add_child(_coin)
	var chest: Vector3 = player.global_position+Vector3.UP*0.25
	_coin.rotation = Vector3(_show*23.0,_show*7.0,0)
	if _show<2.6:
		var flip := clampf((_show-1.7)/0.9,0.0,1.0)
		_coin.global_position = hand+Vector3.UP*sin(flip*PI)*0.75
		_place_cam(foot+front*lerpf(2.2,1.5,_show/2.6)-side*0.5+Vector3.UP*1.45,foot+Vector3.UP*1.42)
		if _show>0.5 and _under.get_meta("line","")!="":
			world.extras._say(actor.get_meta("extra"),str(_under.get_meta("line")),2.4)
			_under.set_meta("line","")
	elif _show<3.7:
		var fly := (_show-2.6)/1.1
		_coin.global_position = hand.lerp(chest,fly)+Vector3.UP*sin(fly*PI)*0.4
		var way := hand.direction_to(chest)
		_place_cam(_coin.global_position-way*0.75+Vector3.UP*0.16,chest)
	else:
		if _coin.visible:
			_coin.hide()
			if world.heist:
				world.heist.roof_coin_burst(chest,true,3.4)
				world.heist._time_effect(0.38,6.5)
			Sounds.play_effect(player,&"heist_time_stop",-3.0)
		_place_cam(foot+front*2.6+side*1.1+Vector3.UP*1.2,foot+Vector3.UP*1.2)
	if is_instance_valid(body):
		body._reach_hand(1,Vector3(0.17,0.46+0.10*sin(clampf((_show-1.7)/0.4,0.0,1.0)*PI),-0.38),smoothstep(0.7,1.3,_show))
		body._reach_hand(0,Vector3(-0.21,0.02,0.05),1.0)
		body._head.rotation.x = 0.10
	if _show>4.5 and not actor.has_meta("vanished"):
		actor.set_meta("vanished",true)
		powers._sign("puff",foot,foot)
		Sounds.play_at(self,&"heist_time_field",foot,40.0,0.0,1.3)
		if is_instance_valid(body):
			body.hide()


func _film(delta: float) -> void:
	_show += delta
	if _show>=(SHOW_TIME if _mode!="münze" else COIN_TIME) or not is_instance_valid(_show_actor) or _show_actor.health<=0 and _mode!="tod":
		_end_show()
		return
	var actor := _show_actor
	var front := -actor.global_basis.z
	var side := actor.global_basis.x
	var foot := actor.global_position
	world.minimap.hide()
	for other in world.extras.live():
		if is_instance_valid(other.actor) and other.actor.global_position.distance_to(actor.global_position)<16.0:
			other.actor.nameplate.hide()
	if _mode=="tod":
		_film_death(actor,front,side,foot)
	elif _mode=="münze":
		_film_coin(actor,front,side,foot)
	elif _show<2.1:
		# Tief von unten, langsam heran.
		var t := _show/2.1
		_place_cam(foot+front*lerpf(4.6,3.1,t)+side*lerpf(-1.5,-0.7,t)+Vector3.UP*0.45,foot+Vector3.UP*1.15)
	else:
		var t := smoothstep(2.1,SHOW_TIME,_show)
		_place_cam(foot+front*lerpf(1.55,1.15,t)+side*lerpf(0.75,0.45,t)+Vector3.UP*1.62,foot+Vector3.UP*1.50+side*0.28)
		if _under.has_meta("line") and _under.get_meta("line")!="":
			Voices.staged = true
			world.extras._say(actor.get_meta("extra"),str(_under.get_meta("line")),2.6)
			Voices.staged = false
			_under.set_meta("line","")
	var size := get_viewport().get_visible_rect().size
	_title.position = Vector2(size.x*0.07,size.y*0.60)
	_under.position = Vector2(size.x*0.07+4,size.y*0.60+72)
	var shown := smoothstep(2.2,2.6,_show)*(1.0-smoothstep(SHOW_TIME-0.4,SHOW_TIME,_show))
	_title.modulate.a = shown
	_under.modulate.a = shown
	if is_instance_valid(actor.body) and _mode=="":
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
		"zange":
			# Klappt langsam die Hand auf und zu, Kopf schief.
			body._head.rotation.z = 0.20
			body._head.rotation.x = -0.14
			body._reach_hand(1,Vector3(0.12,0.46+sin(time*3.0)*0.05,-0.38),smoothstep(0.3,1.1,time))
			body._forearms[1].rotation.y = sin(time*9.0)*0.5
		"tadel":
			# Erhobener Zeigefinger.
			body._reach_hand(1,Vector3(0.16+sin(time*7.0)*0.04,0.60,-0.30),smoothstep(0.3,1.0,time))
			body._reach_hand(0,Vector3(-0.21,0.05,-0.06),1.0)
			body._head.rotation.z = sin(time*7.0)*0.06
		"tanz":
			var beat := time*7.4
			body._hips.rotation.y = sin(beat*0.5)*0.35
			body._torso.rotation.z = sin(beat*0.5)*0.14
			body._reach_hand(0,Vector3(-0.30,0.18+absf(sin(beat*0.5))*0.10,-0.10),1.0)
			body._reach_hand(1,Vector3(0.24+sin(beat*0.5)*0.12,0.78+sin(beat*0.5)*0.12,-0.12),1.0)
			body._head.rotation.x = absf(sin(beat))*0.12
		"faeden":
			for i in 2:
				body._reach_hand(i,Vector3((-0.24 if i==0 else 0.24),0.62+sin(time*3.1+i*2.2)*0.14,-0.32),smoothstep(0.2,1.0,time))
			body._head.rotation.z = sin(time*2.3)*0.24
			body._torso.rotation.y = sin(time*1.6)*0.20
		"klinge":
			# Zieht von der Hüfte und hält die Hand gestreckt vor sich.
			var pull := smoothstep(1.2,1.6,time)
			body._reach_hand(1,Vector3(-0.16,0.06,-0.16).lerp(Vector3(0.22,0.44,-0.46),pull),1.0)
			body._reach_hand(0,Vector3(-0.20,0.06,-0.10),1.0)
			body._head.rotation.x = lerpf(-0.30,0.0,pull)
		"muskeln":
			var flex := smoothstep(0.3,1.0,time)
			for i in 2:
				body._reach_hand(i,Vector3((-0.30 if i==0 else 0.30),0.66+sin(time*6.0)*0.03,-0.02),flex)
			body._torso.rotation.y = sin(time*2.0)*0.28
			body._head.rotation.x = 0.14*flex
		"salut":
			body._reach_hand(1,Vector3(0.11,0.70,-0.10),smoothstep(0.3,0.7,time))
			body._reach_hand(0,Vector3(-0.21,-0.10,0.0),1.0)
		"diva":
			body._reach_hand(0,Vector3(-0.21,0.05,-0.04),1.0)
			body._reach_hand(1,Vector3(0.12,0.60,-0.24),smoothstep(0.5,1.3,time))
			body._torso.rotation.z = sin(time*1.4)*0.08
			body._head.rotation.x = 0.18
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
	_mode = ""
	if is_instance_valid(_coin):
		_coin.queue_free()
		_coin = null
	_layer.hide()
	world.execution._bars.hide()
	world.set_scope_only(false)
	for other in world.extras.live():
		if is_instance_valid(other.actor) and other.actor.health>0:
			other.actor.nameplate.show()
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.hud.show()
		player.input_enabled = world._active_panel==null
		player._set_third_person(player.third_person)
	_show_actor = null
	world.minimap.visible = not world._local_in_bar()


func _think_boss(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,90.0)
	if now-float(record.data.since)<SHOW_TIME+0.3:
		if player:
			actor.response_look = player.global_position
		world.extras.stand(record,delta,"Tritt auf")
		return
	if actor.has_meta("dying"):
		if not record.data.has("last"):
			record.data.last = now
			_finale(record)
		elif now-float(record.data.last)>(COIN_TIME if record.data.get("escape",false) else SHOW_TIME)-0.25:
			_finish(record)
		elif now-float(record.data.last)>0.1:
			actor.armed = false
			actor.response_look = Vector3.INF
		return
	if player and not world.crime.hidden_in_bar(player.get_multiplayer_authority()):
		world.extras.attack(actor,player.get_multiplayer_authority(),12.0)
	if not player:
		# Niemand mehr da: Er zieht sich zurück und kommt beim nächsten Mal wieder.
		areas[record.data.area].phase = "held"
		areas[record.data.area].hunted = now+100.0
		world.extras.remove(record.id)
		_publish()
		return
	_rage(record,player)
	if powers.think(record,delta,player):
		record.label = "Boss"
		return
	if _dodge(record,delta,player,now):
		return
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Boss"
		return
	world.extras.go(record,delta,player.global_position-Vector3.UP*0.85,3.4,"Boss")


## Bei zwei Dritteln und einem Drittel dreht er auf: Fähigkeit sofort wieder da und zwei Getreue an seiner Seite.
func _rage(record: Dictionary, player: CharacterBody3D) -> void:
	var share: float = record.actor.health/float(record.look.health)
	var step := 2 if share<0.34 else 1 if share<0.67 else 0
	var index: int = record.data.area
	if step<=int(record.data.rage) or areas[index].kind=="uhrwerk":
		return
	record.data.rage = step
	record.data.power_at = 0.0
	world.extras.say(record,["Jetzt reicht es mir!","War das alles?","Ich fang gerade erst an!"].pick_random(),2.4)
	var here: Vector3 = record.actor.global_position
	for i in 2:
		var spot: Dictionary = world.characters.sidewalk(Vector2(here.x,here.z)+Vector2.from_angle(randf()*TAU)*randf_range(8.0,16.0),1.0 if i==0 else -1.0)
		if spot.is_empty() or spot.at.distance_to(here)>30.0 or world.characters._blocked(spot.at):
			continue
		areas[index].alive = int(areas[index].alive)+1
		var helper := enlist(index,spot.at,true)
		helper.data.goal = player.global_position-Vector3.UP*0.85
		helper.data.raid = world.clock.seconds()+30.0


## Bleibt nicht stehen, sondern wechselt zwischen den Schüssen die Stellung.
func _dodge(record: Dictionary, delta: float, player: CharacterBody3D, now: float) -> bool:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	if now>float(data.get("step_at",now+1.5)) and not data.has("step_to"):
		var way: Vector3 = actor.global_position.direction_to(player.global_position).slide(Vector3.UP).normalized()
		var goal: Vector3 = actor.global_position+way.cross(Vector3.UP)*(1.0 if randf()<0.5 else -1.0)*randf_range(3.5,6.0)+way*randf_range(-1.0,2.5)
		var spot: Vector3 = world.population._ground(Vector2(goal.x,goal.z))
		if absf(spot.y-actor.global_position.y)<1.0 and not world.characters._blocked(spot):
			data.step_to = spot
			data.step_end = now+1.1
	if not data.has("step_at"):
		data.step_at = now+1.5
	if data.has("step_to"):
		actor.response_look = player.global_position
		if world.extras.go(record,delta,data.step_to,6.2,"Boss") or now>float(data.step_end):
			data.erase("step_to")
			data.step_at = now+randf_range(1.6,3.2)
		return true
	return false


const LAST_WORDS := ["Das … war mein … Viertel …","Nicht … so …","Du … wirst … dich noch umsehen …","Sag meiner Mutter … gar nichts.","Endlich … Feierabend …"]
const CLOCK_WORDS := ["Genug. Meine Zeit ist kostbar. Deine auch: Sie vergeht jetzt sehr, sehr langsam."]


func _finale(record: Dictionary) -> void:
	var index: int = record.data.area
	record.data.escape = areas[index].kind=="uhrwerk"
	for old in world.extras.of(&"gang_double"):
		world.extras.remove(old.id)
	record.actor.armed = false
	_show_all(record,"münze" if record.data.escape else "tod",(CLOCK_WORDS if record.data.escape else LAST_WORDS).pick_random(),COIN_TIME if record.data.escape else SHOW_TIME)


func _finish(record: Dictionary) -> void:
	var actor: Node3D = record.actor
	if not record.data.escape:
		actor.remove_meta("dying")
		actor.set_meta("finished",true)
		actor.suffer(99999,actor.global_position-actor.global_basis.z,int(actor.last_attacker),0.4)
		return
	var index: int = record.data.area
	world.extras.remove(record.id)
	areas[index].done = true
	areas[index].phase = "free"
	areas[index].until = INF
	for rest in members(index):
		world.extras.remove(rest.id)
	areas[index].alive = 0
	areas[index].erase("hunted")
	for peer in world.quests._crew():
		world.market.reward(peer,2500,150,"Kranich vertrieben")
	_publish()
	_tell_all("Kranich ist geflohen. Vesper hat jetzt einen besonderen Auftrag für dich.")


## Letzte Bedingung für den Uhrwerk-Auftrag: Kranichs Leute rund ums Zentralamt sind weg und er selbst ist geflohen.
func _clock_done() -> bool:
	return areas.any(func(area): return area.kind=="uhrwerk" and area.get("done",false))


func clock_open() -> bool:
	return _clock_done() or areas.is_empty() or world.heist and int(world.heist._save_data().get("completed_count",0))>0


func _boss_dead(record: Dictionary, killer: int) -> void:
	var index: int = record.data.area
	var area: Dictionary = areas[index]
	area.phase = "leaderless"
	var at: Vector3 = record.actor.global_position+Vector3.UP*0.6
	world.field_site.spawn_collectible(&"cash_bundle",1,{},at+Vector3(0.4,0,0))
	if area.kind=="rich":
		world.field_site.spawn_collectible(&"gold_ingot",1,{},at+Vector3(-0.4,0,0.1))
	var rich := 2.0 if area.boss.get("trait","")=="rich" else 1.0
	if area.boss.has("id"):
		# Seltener Boss: sein Kopfschmuck und ein Batzen Geld.
		rich *= 2.0
		world.field_site.spawn_collectible(StringName("trophy_"+str(area.boss.id)),1,{},at+Vector3(0,0.1,-0.5))
		world.field_site.spawn_collectible(&"gold_ingot",1,{},at+Vector3(-0.5,0,-0.2))
		_tell_all("%s hat etwas Besonderes fallen lassen!" % area.boss.name)
	for old in world.extras.of(&"gang_double"):
		world.extras.remove(old.id)
	if killer>0:
		world.world_xp.gain(15,"Boss ausgeschaltet")
		for peer in world.quests._crew():
			world.market.reward(peer,roundi((900+int(area.total)*40)*rich),70,"%s ausgeschaltet" % area.boss.name)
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
	_alarm.erase(index)
	for peer in world.quests._crew():
		world.market.reward(peer,1500+int(area.total)*90,120,"%s geräumt" % area.name)
	_publish()
	_tell_all("%s gibt es nicht mehr." % area.title)
