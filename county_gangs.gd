extends Node3D
## Wem welcher Teil der Stadt gehört: zufällige Banden mit eigenem Namen, eigener Farbe und eigenem Boss, dazu
## Reviere der Polizei, reiche Leute mit Wachdienst und das Uhrwerk. Mitglieder warnen mehrmals, bevor sie
## schießen, und rufen Verstärkung, solange noch Leute da sind. Kommt keiner mehr, tritt der Boss mit kurzem Auftritt an. Ist das Viertel geräumt, gibt es Geld und XP,
## und nach einer Weile übernimmt jemand anderes. Der Host verwaltet alles, die Karte zeigt es (gang_panel.gd).

const Sounds := preload("res://field_audio.gd")
const Crew := preload("res://crew_model.gd")
const CELL := 48.0
const AREAS := 9
const WARNINGS := 3
## Verstärkung: so lange dauert der Anruf, so groß ist ein Trupp.
const CALL_TIME := 3.2
const WAVE := 4
const NEAR := 5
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
const FRONT := 105.0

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
var powers: Node3D
## Grenzen: [Viertel, Viertel, Orte …] aus dem Raster.
var _fronts: Array = []
var _war_tick := 20.0
var _join_tick := 30.0
var _skirmish := 35.0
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


func reset_session() -> void:
	areas = []
	_heat.clear()
	_here = -1
	_recent.clear()
	_alarm.clear()
	_dead.clear()
	_war_tick = 20.0
	_join_tick = 30.0
	_skirmish = 35.0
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
	var pairs := {}
	for cell: Vector2i in cells:
		for step in [Vector2i(1,0),Vector2i(0,1)]:
			var other: int = cells.get(cell+step,-1)
			if other>=0 and other!=cells[cell]:
				var key := Vector2i(mini(other,cells[cell]),maxi(other,cells[cell]))
				if not pairs.has(key):
					pairs[key] = []
				pairs[key].append((Vector2(cell)+Vector2(0.5,0.5)+Vector2(step)*0.5)*CELL)
	for key: Vector2i in pairs:
		_fronts.append([key.x,key.y,pairs[key]])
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
			total = 0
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
		boss.trait = TRAITS.keys()[rng.randi_range(1,TRAITS.size()-1)] if rng.randf()<0.45 else ""
		boss.title = ("Seltener Boss · " if boss.has("id") else "Boss · " if kind=="gang" else "Revierleiter · " if kind=="police" else "Eigentümer · ")+str(boss.get("title",title))
		boss.police = kind=="police"
	boss.seed = rng.randi()
	return {"name":_names[area],"center":_centers[area],"kind":kind,"title":title,"color":color,"boss":boss,"total":total,"alive":total,"phase":"held","until":0.0}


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
		for key in ["foe","foe_until","hunted","boss_at"]:
			area.erase(key)
	return state


func restore(state: Array) -> void:
	_survey()
	if state.size()!=AREAS or state.any(func(area): return area.kind!="uhrwerk" and not area.boss.has("appearance")):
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
	_wage_war(now)
	for i in areas.size():
		var area: Dictionary = areas[i]
		if area.phase=="free" and now>float(area.until):
			_take_over(i)
	for record in world.extras.live():
		if record.kind in [&"gang",&"gang_double"] and record.actor.health>0 and not world.extras.nearest_player(record.actor.global_position,125.0):
			world.extras.remove(record.id)
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player):
			continue
		var index := area_at(player.global_position)
		if index>=0 and areas[index].kind!="uhrwerk" and areas[index].phase!="free":
			_populate(index,player)


# --- Krieg an den Grenzen, Nachwuchs ---

func _rivals(a: int, b: int) -> bool:
	var one: Dictionary = areas[a]
	var two: Dictionary = areas[b]
	# Polizei und Wachdienst lassen sich gegenseitig in Ruhe.
	return a!=b and (one.kind=="gang" or two.kind=="gang") and one.kind!="uhrwerk" and two.kind!="uhrwerk" and one.phase=="held" and two.phase=="held" and int(one.alive)>0 and int(two.alive)>0


func _wage_war(now: float) -> void:
	_war_tick -= 0.6
	_join_tick -= 0.6
	_skirmish -= 0.6
	var changed := false
	if _war_tick<=0.0:
		# Fern der Spieler nur als Zahlen: Zwei Nachbarn geraten aneinander, der Schwächere verliert eher mehr.
		_war_tick = randf_range(28.0,50.0)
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
		_join_tick = randf_range(16.0,30.0)
		var growing := areas.filter(func(area): return area.kind!="uhrwerk" and area.phase=="held" and int(area.alive)<roundi(int(area.get("base",area.total))*GROWTH) and now>float(area.get("hunted",-INF)))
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
			_skirmish = randf_range(80.0,150.0)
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
			for at: Vector2 in front[2]:
				var gap := at.distance_to(here)
				if gap<30.0 or gap>FRONT:
					continue
				if skirmish(front[0],front[1],at,now):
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
	if made[a]>0 and made[b]>0:
		for player in world.players.get_children():
			if player.global_position.distance_to(middle.at)<130.0:
				_tell_all("%s und %s schießen sich an der Grenze!" % [areas[a].title,areas[b].title])
				break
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
	if area.phase=="held" and area.alive>0 and not _alarm.has(index) and around.size()<mini(NEAR,area.alive):
		var here := Vector2(player.global_position.x,player.global_position.z)
		var wish := here+Vector2.from_angle(randf()*TAU)*randf_range(30.0,58.0)
		var spot: Dictionary = world.characters.sidewalk(wish,1.0 if randf()<0.5 else -1.0)
		if not spot.is_empty() and area_at(spot.at)==index and spot.at.distance_to(player.global_position)>24.0 and spot.at.distance_to(player.global_position)<90.0 \
			and absf(spot.at.y-player.global_position.y)<6.0 and not world.characters._blocked(spot.at):
			enlist(index,spot.at)
	_run_alarm(index,player)


# --- Entdeckt: Anruf, Trupps, am Ende der Boss ---

## Ein Mitglied hat gemerkt, was los ist, und greift zum Handy.
func _raise_alarm(index: int, record: Dictionary, peer: int) -> void:
	_provoke(index,peer)
	if areas[index].phase!="held" or _alarm.has(index) and int(_alarm[index].caller)>0:
		return
	var now: float = world.clock.seconds()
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
		var spot: Dictionary = world.characters.sidewalk(here+way*randf_range(26.0,42.0)+Vector2(randf_range(-6,6),randf_range(-6,6)),1.0 if attempt%2==0 else -1.0)
		if spot.is_empty() or spot.at.distance_to(foe.global_position)<20.0 or spot.at.distance_to(foe.global_position)>75.0 or absf(spot.at.y-foe.global_position.y)>8.0 or world.characters._blocked(spot.at):
			continue
		var record := enlist(index,spot.at,true)
		record.data.goal = foe.global_position-Vector3.UP*0.85
		record.data.raid = world.clock.seconds()+45.0
		world.extras.attack(record.actor,peer,40.0)
		sent += 1
	if sent>0:
		_tell_all("%s: Verstärkung ist da! (noch %d)" % [area.title,int(area.alive)])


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
			if gap<70.0 and (record.actor.health<=0 or kind!=&"gang" or hostile(record.data.area,peer) or gap<25.0):
				return true
	var index := area_at(at)
	return index>=0 and index<areas.size() and float(areas[index].get("hunted",-INF))-85.0>world.clock.seconds()


func fallen_here(at: Vector3) -> bool:
	for kind in [&"gang",&"gang_boss",&"gang_double"]:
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
			if world.extras.sees(actor,player,30.0,true):
				_raise_alarm(index,record,peer)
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
	world.characters._wander(record,delta,1.15,area.title)


func _member_dead(record: Dictionary, killer: int) -> void:
	var index: int = record.data.area
	if index>=areas.size() or areas[index].phase=="free":
		return
	var area: Dictionary = areas[index]
	area.alive = maxi(0,int(area.alive)-1)
	if killer>0:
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
	area.erase("boss_at")
	_alarm.erase(index)
	var strength: float = float(boss.health)*(1.35 if boss.trait=="tough" else 1.0)
	var look := {"name":boss.name,"title":boss.title,"seed":int(boss.seed),"sidearm":boss.gun,"health":roundi(strength),"reach":60.0,"appearance":boss.appearance,
		"tint":"#"+Color(area.color).to_html(false),"meta":{"gang":index,"boss":true,"stash_guard":true}}
	if boss.trait=="armor":
		look.meta.armor = true
	if boss.power=="charge":
		look.meta.front_shield = true
	var yaw := atan2(at.x-player.global_position.x,at.z-player.global_position.z)
	var record: Dictionary = world.extras.spawn(&"gang_boss",at,yaw,look,{"area":index,"since":world.clock.seconds(),"line":boss.lines.pick_random() if not boss.lines.is_empty() else "",
		"power":boss.power,"cry":boss.get("cry",[]),"haste":0.65 if boss.trait=="quick" else 1.0})
	for i in 4 if boss.trait=="guards" else 2:
		if int(area.alive)>i:
			enlist(index,world.population._ground(Vector2(at.x,at.z)+Vector2(cos(yaw),-sin(yaw))*(1.6 if i%2==0 else -1.6)*(1.0+floorf(i/2.0))),true)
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
	_title.add_theme_color_override("font_color",Color(RARE_GOLD) if area.boss.has("id") else Color(area.color))
	_under.text = "%s%s\n%s · %s" % [area.boss.title,", "+str(TRAITS[area.boss.trait]) if area.boss.get("trait","")!="" else "",area.title,area.name]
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
	world.minimap.hide()
	for other in world.extras.live():
		if is_instance_valid(other.actor) and other.actor.global_position.distance_to(actor.global_position)<16.0:
			other.actor.nameplate.hide()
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
	if powers.think(record,delta,player):
		record.label = "Boss"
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
	_tell_all("%s gibt es nicht mehr. %s ist frei!" % [area.title,area.name])
