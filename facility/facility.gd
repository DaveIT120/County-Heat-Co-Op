extends Node3D
## Die Anlage: Extraction-Shooter mit Horror. Wer Gate A in den Bergen oder die Stahltür in den Kanälen findet, wird
## betäubt und wacht als D-Klasse in einer Zelle auf. Alles, was er dabeihatte, kommt als Paket vor seine Haustür.
## Danach zählt nur, was man lebend herausträgt. Der Host würfelt jeden Durchgang neu (run): Grundriss (plan.gd),
## Lage, Insassen, Wachen, Einheiten, Fraktionen, Beute, Ausgänge. Nichts davon ist garantiert.
##   crew.gd Verhalten · beast.gd Körper der Kreaturen (models/) · teams.gd Einheiten und Gruppen (CC BY-SA 3.0) · build.gd, door.gd Räume
##   horror.gd Bild, Ton und Angst · gate.gd Eingänge draußen

const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
const Beast := preload("res://facility/beast.gd")
const Build := preload("res://facility/build.gd")
const Chart := preload("res://canal_chart.gd")
const Sounds := preload("res://field_audio.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Relics := preload("res://facility/relics.gd")
const LEVELS := 3
const BODY := 0.95
const LAMPS := 7
const SEE := 40.0
const KEEP := 62.0
const LOOT := [
	[&"bandage",&"bandage",&"cash_bundle",&"stim_pain",&"stim_sober",&"flashlight",&"crowbar",&"pan",&"knife",&"rounds"],
	[&"first_aid",&"bandage",&"rounds",&"pistol",&"stim_speed",&"stim_regen",&"light_vest",&"compact_pistol",&"ammo_12g",&"hatchet",&"server_drives",&"flashbang"],
	[&"stim_health",&"stim_tough",&"stim_sense",&"machine_pistol",&"ammo_45acp",&"pump_shotgun",&"ammo_12g",&"first_aid",&"grenade",&"briefcase",&"gold_watch",&"smoke_grenade"],
	[&"light_carbine",&"ammo_556",&"heavy_vest",&"stim_second",&"grenade",&"pdw",&"ammo_57",&"gold_ingot",&"drum_shotgun",&"ammo_12g",&"molotov",&"stim_full"],
]
const RELIC_ODDS := [0.01,0.03,0.09,0.24]
## Wie man herauskommt -> [Dollar, Erfahrung, Meldung]. Jeder andere Weg zählt wie das Tor.
const PRIZES := {"sprengung":[5000,1200,"Anlage gesprengt"],"gate":[3000,900,"Aus der Anlage entkommen"],"abgefuehrt":[1000,200,"Als Gefangener herausgekommen"]}
## So viele Sekunden nach dem Ausbruch geht eine Zelle spätestens von selbst auf
const CELL_TIMER := [100.0,280.0]
## Lagen: [Wahrscheinlichkeit, Text beim Aufwachen]. Höchstens eine je Durchgang, zusammen 25 von 100.
const TWISTS := {
	"dunkel":[0.02,"Der Strom ist ausgefallen. Es bleibt dunkel."],
	"kurz":[0.02,"Der Sprengkopf wird früh scharf. Du hast kaum Zeit."],
	"sofort":[0.07,"Alle Zellen stehen offen. Auch die falschen."],
	"belagerung":[0.02,"Schüsse. Jemand greift die Anlage an."],
	"gas":[0.02,"Es riecht süßlich. Die leichte Zone wird bald vergast."],
	"stumm":[0.01,"Keine Durchsagen. Hier antwortet niemand mehr."],
	"verlassen":[0.01,"Die Wachen sind weg. Etwas hat sie geholt."],
	"schwarm":[0.005,"Hinter jeder Tür singt es."],
	"hart":[0.03,"Heute schießen sie ohne Warnung."],
	"aufstand":[0.025,"Schreie, Glas, Gelächter. Die D-Klasse macht Aufstand."],
	"nebel":[0.02,"Man sieht die Hand vor Augen nicht."],
}

var world: Node3D
var crew: Node3D
var horror: CanvasLayer
var again := preload("res://facility/again.gd").new()
var wonders: Node3D
var perils: Node3D
var rope: Node3D
var gate: Node3D
var chart := Chart.new()
var happenings: Node3D
var people: Node3D
var plans := {}
## Stand des Durchgangs, vom Host verteilt: {on, id, seed, start, breach, twists, nuke, armed, by, dark, power, hard, hunt, four, objects, cells, first}
var run := {}
## Ebene -> {Türnummer: ""/"kaputt"}
var opened := {1:{},2:{},3:{},4:{}}
var lights := {}
## Eigene Ebene, 0 = draußen
var here := 0
var _paint := ShaderMaterial.new()
var _chunks := {}
var _queue: Array = []
var _lamps: Array[OmniLight3D] = []
var _environment := Environment.new()
var _far := Vector2(4000,4000)
var _tick := 0.0
var _busy := false
var _work := {}
var _events: Array = []
var _later: Array = []
var _cast: Array = []
var _cast_frame := -1
var _within: Array = []
var _within_frame := -1
var _empty := 0.0
var _hushed := {}
var _was_inside := false
var _escaped := false
var _my_light := false
## Profil -> Sachen, wenn es kein Zuhause für das Paket gibt
var held := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "Facility"
	_paint.shader = preload("res://facility/wall.gdshader")
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.fog_enabled = true
	for i in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 13.0
		lamp.omni_attenuation = 1.0
		lamp.shadow_enabled = false
		lamp.hide()
		add_child(lamp)
		_lamps.append(lamp)
	crew = preload("res://facility/crew.gd").new()
	add_child(crew)
	crew.setup(world,self)
	people = crew
	happenings = self
	chart.canals = self
	chart.quiet = true
	horror = preload("res://facility/horror.gd").new()
	add_child(horror)
	horror.setup(world,self)
	world.get_node("Interface").add_child(again)
	again.setup(world,self)
	wonders = preload("res://facility/wonders.gd").new()
	add_child(wonders)
	wonders.setup(world,self)
	perils = preload("res://facility/perils.gd").new()
	add_child(perils)
	perils.setup(world,self)
	rope = preload("res://facility/rope.gd").new()
	add_child(rope)
	rope.setup(world,self)
	gate = preload("res://facility/gate.gd").new()
	add_child(gate)
	gate.setup(world,self)


func reset_session() -> void:
	run = {}
	opened = {1:{},2:{},3:{},4:{}}
	lights = {}
	held = {}
	_events.clear()
	_later.clear()
	_work = {}
	_was_inside = false
	_busy = false
	_drop_plans()
	rope.reset_session()
	perils.reset()
	horror.reset_session()
	_hush_world(false)


func _drop_plans() -> void:
	plans.clear()
	chart.reset()
	_queue.clear()
	for key in _chunks:
		_chunks[key].queue_free()
	_chunks.clear()


func plan(level: int) -> Plan:
	if not plans.has(level):
		var made := Plan.new()
		var value := int(run.get("seed",1))
		match level:
			1: made.roll(value)
			2: made.roll_silo(value)
			3: made.roll_yard(value)
			_: made.roll_stairs(value)
		for door in made.doors:
			if door.kind in ["halt","zelle"] and not opened[level].has(door.id):
				made.scenes[door.cell] = "zu"
		plans[level] = made
	return plans[level]


func level_at(at: Vector3) -> int:
	if at.x<Plan.FAR-50.0 or run.is_empty():
		return 0
	for level: int in [1,2,3,4]:
		var base_z = -600.0+level*600.0
		if at.z>base_z-8.0 and at.z<base_z+400.0:
			return level
	return 0


func contains(at: Vector3) -> bool:
	return at.x>Plan.FAR-50.0


## Für die Karte (canal_chart.gd)
func marks(_level: int) -> Array:
	return []


func dark() -> bool:
	return false


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func now() -> float:
	return world.clock.seconds()


func inside() -> Array:
	if _within_frame!=Engine.get_physics_frames():
		_within_frame = Engine.get_physics_frames()
		_within = world.players.get_children().filter(func(player): return contains(player.global_position))
	return _within


func cast() -> Array:
	if Engine.get_physics_frames()-_cast_frame>5 or _cast_frame<0:
		_cast_frame = Engine.get_physics_frames()
		_cast = crew.locals()
	# Die Liste ist bis zu sechs Schritte alt; wer inzwischen weg ist, zählt nicht mehr.
	return _cast.filter(func(record): return is_instance_valid(record.actor))


## Nimmt jemanden aus dem Spiel. Wer im selben Schritt noch die alte Liste liest, soll ihn nicht mehr finden.
func dismiss(id: int) -> void:
	world.extras.remove(id)
	_cast_frame = -1


func near(at: Vector3, reach: float) -> Array:
	return cast().filter(func(record): return is_instance_valid(record.actor) and record.actor.global_position.distance_squared_to(at)<reach*reach)


func someone_near(at: Vector3, reach: float) -> bool:
	for player in inside():
		if player.global_position.distance_squared_to(at)<(reach+0.4)*(reach+0.4):
			return true
	for record in cast():
		if is_instance_valid(record.actor) and record.actor.health>0 and record.actor.global_position.distance_squared_to(at)<reach*reach and str(record.look.meta.get("anlage",""))!="objekt/106":
			return true
	return false


func is_open(level: int, id: int) -> bool:
	return opened[level].has(id)


## Alle blinzeln, auf jedem Rechner zur selben Zeit gerechnet. Nur dann bewegt sich die Näherin vor aller Augen.
func eyes_shut(player: CharacterBody3D) -> bool:
	return "173" in run.get("objects",[]) and fmod(now()+float(player.get_multiplayer_authority()%11)*0.7,6.5)<0.30


func lit(player: Node3D) -> bool:
	return lights.get(player.get_multiplayer_authority(),false)


func my_light() -> bool:
	return _my_light


func tell(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv("rpc",[method]+args)


# ---------------------------------------------------------------- Durchgang würfeln (Host)

func start_run(seed_value := -1) -> void:
	if not multiplayer.is_server():
		return
	crew.clear()
	_clean_floor()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value>=0 else randi()
	var twists := []
	var dice := rng.randf()
	for id: String in TWISTS:
		dice -= float(TWISTS[id][0])
		if dice<0.0:
			twists.append(id)
			break
	var time := now()
	# Beim Aufwachen vergehen knapp 6 Sekunden, kurz danach gehen die Zellen auf.
	var wait := rng.randf_range(6.5,9.0)
	var next := {"on":true,"id":randi(),"seed":rng.randi_range(1,2000000000),"start":time,"breach":time+wait,"twists":twists,"power":[],"objects":[],"dark":0.0,
		"hard":1.35 if "hart" in twists else rng.randf_range(0.9,1.15),"hunt":rng.randf_range(0.25,0.75),"nuke":INF,"armed":false,"by":"","fox":rng.randf()<0.25,"chaos":rng.randf()<0.25}
	next.four = Teams.four(int(next.seed))
	opened = {1:{},2:{},3:{},4:{}}
	_receive_run(next,opened,true)
	if not multiplayer.get_peers().is_empty():
		_receive_run.rpc(next,opened,true)
	_events.clear()
	_later.clear()
	wonders.roll(run,rng)
	_people_in(rng,twists)
	_schedule(rng,twists,wait)
	_lay_loot(rng)


func _people_in(rng: RandomNumberGenerator, twists: Array) -> void:
	var site := plan(1)
	# Immer vier, alle gleich wahrscheinlich (teams.gd four). Eine bricht mit den Häftlingen aus, selten zwei; die anderen
	# sitzen fest, bis jemand sie herausholt.
	var objects: Array = run.four.filter(func(id): return id not in Teams.PLACED)
	if "schwarm" in twists and Beast.has_model("610"):
		objects.fill("610")
	run.objects = objects
	run.cells = {}
	for i in mini(objects.size(),site.chambers.size()):
		var made: Dictionary = crew.object(objects[i],1,site.place(site.chambers[i].cell))
		if not made.is_empty():
			made.data.home = int(site.chambers[i].door)
		run.cells[int(site.chambers[i].door)] = objects[i]
	var order: Array = run.cells.keys()
	for i in range(order.size()-1,0,-1):
		var k := rng.randi_range(0,i)
		var swap = order[i]
		order[i] = order[k]
		order[k] = swap
	# Wer festgewachsen ist, kann die anderen nicht befreien und kommt deshalb zuletzt dran.
	order = order.filter(func(door): return run.cells[door] not in Teams.STILL)+order.filter(func(door): return run.cells[door] in Teams.STILL)
	var free := order.size() if "sofort" in twists else 2 if rng.randf()<0.15 else 1
	run.first = order.slice(0,free).map(func(door): return run.cells[door])
	for i in mini(free,order.size()):
		_events.append({"at":float(run.breach)+(rng.randf_range(0.0,3.0) if i>0 and "sofort" in twists else 0.05*i),"do":"halt","door":order[i],"id":run.cells[order[i]]})
	# Holt sie keiner heraus, gehen die übrigen Zellen irgendwann von selbst auf.
	for i in range(free,order.size()):
		_events.append({"at":float(run.breach)+rng.randf_range(CELL_TIMER[0],CELL_TIMER[1]),"do":"halt","door":order[i],"id":run.cells[order[i]]})
	if not "verlassen" in twists:
		for level: int in [1,2,3]:
			for post: Vector2i in plan(level).spots.guards:
				if rng.randf()<0.9:
					for n in (2 if rng.randf()<0.45 else 1):
						crew.guard(level,plan(level).place(post))
		# Streifen in den Gängen
		for i in rng.randi_range(4,8):
			var cell := site.somewhere(site.spots.spawn[0],10,60)
			if cell.x>=0:
				crew.guard(1,site.place(cell))
	# Forscher in den Büros und Laboren
	var desks: Array = range(site.rooms.size()).filter(func(i): return site.kinds[i].kind in ["buero","labor","klinik","op","server","archiv","garten","kantine"])
	for i in (rng.randi_range(1,3) if "verlassen" in twists else rng.randi_range(4,8)):
		if not desks.is_empty():
			var seat := site.somewhere(site._near_floor(site.rooms[desks[rng.randi_range(0,desks.size()-1)]].get_center()),0,2)
			if seat.x>=0:
				crew.scientist(1,site.place(seat))
	# Häftlinge: jeder mit eigenem Kopf. Beim Aufstand sind es viele, und fast alle sind auf Ärger aus.
	var revolt := "aufstand" in twists
	# 12 bis 20, jeder in seiner eigenen Zelle, über die Trakte verteilt. Eine Zelle im ersten Trakt bleibt für den Spieler frei.
	var mine: Array = site.spots.blocks[0].duplicate()
	run.cell = mine.pop_at(rng.randi_range(0,mine.size()-1))
	var rest: Array = site.spots.blocks.slice(1).reduce(func(all,block): return all+block,[])
	for i in range(rest.size()-1,0,-1):
		var k := rng.randi_range(0,i)
		var swap = rest[i]
		rest[i] = rest[k]
		rest[k] = swap
	# Der halbe Nachbartrakt reicht, sonst säßen alle beim Spieler.
	var near: Array = mine.slice(0,5)
	var bunks := near+rest
	for i in (rng.randi_range(17,Plan.MOST_PRISONERS) if revolt else rng.randi_range(12,18)):
		var bunk := i%bunks.size()
		var mate := bunk<near.size()
		var nature: String = "" if not revolt or rng.randf()<0.45 else "wild" if rng.randf()<0.5 else ["gierig","wahn"][rng.randi_range(0,1)]
		if mate:
			nature = ["held","gierig","held","angst"][i%4]
		var record: Dictionary = crew.prisoner(1,site.place(bunks[bunk]),nature)
		if not record.is_empty():
			record.data.jailed = true
			record.data.mate = mate
	# Die Äuglein gehören zur Statue und zählen nicht als eigene Kreatur.
	if "173" in objects and rng.randf()<0.5 and Beast.has_model("131"):
		var nook := site.somewhere(site.spots.spawn[0],5,18)
		for i in 2:
			if nook.x>=0:
				crew.pod(1,site.place(nook)+Vector3(0.4*i,0,0.3))
	if site.spots.has("council"):
		crew.council(1,site.place(site.spots.council),Teams.COUNCIL[rng.randi_range(0,Teams.COUNCIL.size()-1)])
	_share()


func _schedule(rng: RandomNumberGenerator, twists: Array, wait: float) -> void:
	var from := float(run.start)+wait
	_events.append({"at":from,"do":"breach"})
	_events.append({"at":from+1.2,"do":"mates"})
	# Welche Einheit kommt, entscheidet sich erst, wenn eine Kreatur frei ist (response.gd). Dazu manchmal eine ohne Anlass.
	run.cases = []
	if rng.randf()<0.35:
		_events.append({"at":from+rng.randf_range(150.0,420.0),"do":"unit"})
	var at := from+(rng.randf_range(2.0,20.0) if "belagerung" in twists else rng.randf_range(60.0,240.0))
	for chance in ([1.0,0.9,0.7,0.4] if "belagerung" in twists else [1.0 if run.chaos else 0.85,0.5,0.2]):
		if rng.randf()>chance:
			break
		_events.append({"at":at,"do":"group"})
		at += rng.randf_range(80.0,240.0)
	for i in rng.randi_range(0,3):
		_events.append({"at":from+rng.randf_range(30.0,700.0),"do":"dark","long":rng.randf_range(12.0,40.0)})
	for i in rng.randi_range(1,5):
		_events.append({"at":from+rng.randf_range(20.0,800.0),"do":["knock","laugh","choir","doors"][rng.randi_range(0,3)]})
	if "gas" in twists:
		var soon := from+rng.randf_range(150.0,330.0)
		_events.append({"at":soon-60.0,"do":"gas_soon"})
		_events.append({"at":soon,"do":"gas"})
	# Irgendwann sprengt sich die Anlage selbst, außer jemand schaltet den Sprengkopf wieder ab.
	_events.append({"at":from+(rng.randf_range(240.0,340.0) if "kurz" in twists else rng.randf_range(690.0,1100.0)),"do":"nuke_soon"})
	_events.sort_custom(func(a,b): return a.at<b.at)


## Beute fürs Silo und den Hof: Ebene -> [[Ding, Ort, Zustand]]. Dort steht erst ein Boden, wenn jemand hinunterfährt,
## vorher fiele alles ins Leere.
var _unlaid := {}
var _arrived := {}


func _lay_rest(delta: float) -> void:
	for level: int in _unlaid.keys():
		if not inside().any(func(player): return level_at(player.global_position)==level):
			continue
		_arrived[level] = float(_arrived.get(level,0.0))+delta
		if float(_arrived[level])<0.5 or not _queue.is_empty():
			continue
		for thing: Array in _unlaid[level]:
			if thing[0]==&"arc_thrower":
				var id: StringName = world.field_site.spawn_collectible(thing[0],1,thing[2],thing[1])
				# Quer auf den Ständer, nicht mit der Mündung zum Betrachter
				world.field_site._pickups[id].rotation.y = PI*0.5
			else:
				drop(thing[0],thing[1],thing[2])
		_unlaid.erase(level)


func _lay_loot(rng: RandomNumberGenerator) -> void:
	_unlaid = {2:[],3:[]}
	_arrived.clear()
	for level: int in [1,2,3]:
		for drop_at in plan(level).drops:
			if rng.randf()>0.72:
				continue
			var tier: int = drop_at[1]
			var spot := plan(level).place(drop_at[0])+Vector3(rng.randf_range(-0.7,0.7),0.4,rng.randf_range(-0.7,0.7))
			var item: StringName = relic() if rng.randf()<RELIC_ODDS[tier] else LOOT[tier][rng.randi_range(0,LOOT[tier].size()-1)]
			var state := {"loaded":Catalog.weapon(item).capacity,"parts":Catalog.factory_parts(item)} if Catalog.WEAPONS.has(item) else {}
			if level==1:
				drop(item,spot,state)
			else:
				_unlaid[level].append([item,spot,state])
	# Unten beim Sprengkopf steht immer der Blitzwerfer.
	_unlaid[2].append([&"arc_thrower",plan(2).place(plan(2).spots.storm)+Vector3.UP*1.05,{"loaded":3,"parts":Catalog.factory_parts(&"arc_thrower")}])
	for card in plan(1).cards:
		drop(StringName("card_%d" % card[1]),plan(1).place(card[0])+Vector3(0.3,0.4,0.3))


## Eine Anomalie nach Seltenheit. best: nur aus den oberen Stufen
func relic(best := false) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var list: Array = Relics.ALL.filter(func(row): return not best or int(row.tier)>=2)
	return list[Teams.draw(rng,list)].id


func drop(item: StringName, at: Vector3, state := {}) -> void:
	if not multiplayer.is_server():
		return
	var amount := 1
	if Catalog.AMMO.has(item):
		amount = maxi(1,world.market.stock_quantity(item)/2)
	world.field_site.spawn_collectible(item,amount,state,at+Vector3(randf_range(-0.3,0.3),0.4,randf_range(-0.3,0.3)))


## Liegengebliebenes vom letzten Mal
func _clean_floor() -> void:
	var field: Node3D = world.field_site
	for action in field._pickups.keys():
		var body: Node3D = field._pickups[action]
		if is_instance_valid(body) and contains(body.global_position):
			field._consume_pickup(action,body.quantity)


@rpc("authority","call_remote","reliable")
func _receive_run(next: Dictionary, doors: Dictionary, fresh: bool) -> void:
	if fresh or int(next.get("id",0))!=int(run.get("id",-1)):
		_drop_plans()
		wonders.reset()
		perils.reset()
		crew.response.reset()
	run = next
	opened = doors.duplicate(true)
	horror.changed()
	_fetch_bodies()


## Körper im Hintergrund laden, damit es beim ersten Auftauchen nicht ruckelt
func _fetch_bodies() -> void:
	for id: String in run.get("objects",[])+(["822k"] if "822" in run.get("objects",[]) else [])+(["3199e"] if "3199" in run.get("objects",[]) else []):
		if Beast.has_model(id):
			ResourceLoader.load_threaded_request(Beast.FOLDER % id)


func _share() -> void:
	if not multiplayer.get_peers().is_empty():
		_receive_run.rpc(run,opened,false)
	_fetch_bodies()
	horror.changed()


func sync_peer(peer: int) -> void:
	if run.get("on",false):
		_receive_run.rpc_id(peer,run,opened,true)
		perils.sync_peer(peer)


func later(seconds: float, what: Callable) -> void:
	_later.append([now()+seconds,int(run.get("id",0)),what])


func _host(delta: float) -> void:
	if not run.get("on",false):
		return
	var time := now()
	for entry in _later.duplicate():
		if time>=float(entry[0]):
			_later.erase(entry)
			if int(entry[1])==int(run.id):
				entry[2].call()
	while not _events.is_empty() and time>=float(_events[0].at):
		_happen(_events.pop_front())
	_lay_rest(delta)
	crew.warhead.tick()
	if run.get("armed",false) and time>=float(run.nuke)-crew.warhead.LEAVE:
		crew.warhead.vanish()
	if time>=float(run.nuke):
		for player in inside():
			rope.tie(player.get_multiplayer_authority(),0)
		tell(&"_boom",[])
		for record in crew.locals():
			record.actor.suffer(99999,record.actor.global_position,0)
		run.nuke = INF
		run.armed = false
		_empty = 5.0
	if inside().is_empty():
		_empty += delta
		if _empty>9.0:
			end_run()
	else:
		_empty = 0.0


func end_run() -> void:
	crew.clear()
	_clean_floor()
	_events.clear()
	_later.clear()
	_empty = 0.0
	run.on = false
	_share()


func _happen(event: Dictionary) -> void:
	var site := plan(1)
	match event.do:
		"breach":
			for door in site.doors:
				if door.kind=="zelle":
					open_door(1,door.id,"")
			announce("breach",{})
		"mates": crew.aims.befriend()
		"halt":
			if is_open(1,int(event.door)):
				return
			open_door(1,int(event.door),"kaputt")
			noise(&"facility_bang",site.place(site.doors[int(event.door)].cell),60.0,4.0)
		"unit":
			if not event.has("pick"):
				if crew.response.waits():
					# Nicht, solange die Kreaturen noch dabei sind, einander herauszuholen
					later(20.0,func(): _happen({"do":"unit"}))
				else:
					crew.response.stray()
				return
			var row: Dictionary = Teams.UNITS[event.pick]
			var job: String = event.get("for","")
			if job!="" and not crew.response.open_case(job):
				# Hat sich erledigt, bevor jemand kommen musste
				return
			var made: Array = crew.squad(&"anlage_einheit","stiftung",1,_entry(["gate","train","manhole"]),row)
			crew.response.came(row.name,job)
			if job!="":
				crew.response.assign(made,job)
				if not job in run.get_or_add("cases",[]):
					run.cases.append(job)
			announce("unit",{"pick":event.pick,"for":job})
		"group":
			if not event.has("pick"):
				event = crew.response.next_group()
			var row: Dictionary = Teams.GROUPS[event.pick]
			var made: Array = crew.squad(&"anlage_gruppe","gruppe/%d" % int(event.pick),1,_entry(["manhole","train","gate"]),row)
			if event.get("for","")!="" and crew.response.open_case(event["for"]):
				crew.response.assign(made,event["for"])
			else:
				crew.warhead.arrived(made)
			announce("group",{"pick":event.pick,"for":event.get("for","")})
		"dark":
			blackout(float(event.long))
			if randf()<0.6: announce("dark",{})
		"gas_soon": announce("gas_soon",{})
		"gas":
			announce("gas",{})
			run.gas = now()
			_share()
		"nuke_soon": set_armed(true,"auto")
		"knock","laugh","choir":
			for player in inside():
				noise(StringName("facility_"+str(event.do)),player.global_position+Vector3(randf_range(-14,14),1.0,randf_range(-14,14)),45.0,0.0)
		"doors":
			var shut: Array = site.doors.filter(func(door): return door.kind=="karte" and not opened[1].has(door.id))
			if not shut.is_empty():
				open_door(1,int(shut.pick_random().id),"kaputt")


## Wo Verstärkung hereinkommt: möglichst weit weg von allen Spielern.
## Einheiten und Eindringlinge kommen durch einen Eingang herein: Aufzug von Gate A, Versorgungsbahn oder Gully.
## doors: in der Reihenfolge, in der sie ihnen liegen. Steht ein Spieler direkt daneben, nehmen sie lieber einen anderen.
func _entry(doors: Array) -> Vector3:
	var site := plan(1)
	var ways: Array = doors.filter(func(key): return site.spots.has(key))
	if randf()<0.35:
		ways.shuffle()
	var quiet: Array = ways.filter(func(key): return not someone_near(site.place(site.spots[key]),11.0))
	if not ways.is_empty():
		var door: Vector3 = site.place(site.spots[(ways if quiet.is_empty() else quiet)[0]])
		noise(&"facility_door",door,60.0,6.0)
		return door
	var best := Vector3.INF
	var far := -1.0
	var free := site.walk_from(site.spots.spawn[0]) if site.spots.spawn else {}
	for i in site.rooms.size():
		if site.kinds[i].kind in ["zellen","rat"]:
			continue
		var cell := site._near_floor(site.rooms[i].get_center())
		if not free.has(cell):
			continue
		var at := site.place(cell)
		var gap := 60.0+randf()*30.0
		for player in inside():
			gap = minf(gap,at.distance_to(player.global_position)+randf()*24.0)
		if gap>far:
			far = gap
			best = at
	return best if best.is_finite() else site.place(site.spots.spawn[0])


func blackout(seconds: float) -> void:
	run.dark = maxf(float(run.get("dark",0.0)),now()+seconds)
	_share()
	noise(&"facility_flicker",Vector3.INF,0.0,0.0)


# ---------------------------------------------------------------- Türen

func open_door(level: int, id: int, how: String) -> void:
	if not multiplayer.is_server() or opened[level].has(id):
		return
	tell(&"_door",[level,id,how])
	if level==1 and run.get("cells",{}).has(id):
		crew.response.freed(run.cells[id])


@rpc("authority","call_remote","reliable")
func _door(level: int, id: int, how: String) -> void:
	opened[level][id] = how
	if plans.has(level):
		var there: Plan = plans[level]
		var cell: Vector2i = there.doors[id].cell
		if there.scenes.get(cell,"")=="zu":
			there.scenes.erase(cell)
			there._grids.clear()
			there._order.clear()


@rpc("any_peer","call_remote","reliable")
func _press(level: int, id: int) -> void:
	if not multiplayer.is_server() or not opened.has(level) or id<0 or id>=plan(level).doors.size() or str(opened[level].get(id,""))=="kaputt" or plan(level).doors[id].kind not in ["knopf","karte"]:
		return
	if level==1 and wonders.is_barred(id):
		noise(&"facility_flicker",plan(1).place(plan(1).doors[id].cell),16.0,0.0)
		return
	if opened[level].has(id):
		tell(&"_shut",[level,id])
	elif int(plan(level).doors[id].card)==0:
		open_door(level,id,"")


@rpc("authority","call_remote","reliable")
func _shut(level: int, id: int) -> void:
	opened[level].erase(id)


## Hinter Leuten fällt die Tür wieder zu.
func shut_later(level: int, id: int) -> void:
	later(randf_range(3.0,5.5),func():
		if str(opened[level].get(id,"kaputt"))!="kaputt" and not someone_near(plan(level).place(plan(level).doors[id].cell),1.8):
			tell(&"_shut",[level,id]))


@rpc("any_peer","call_remote","reliable")
func _ask_door(level: int, id: int, card: int) -> void:
	if multiplayer.is_server() and opened.has(level) and id>=0 and id<plan(level).doors.size() and card>=int(plan(level).doors[id].card):
		open_door(level,id,"")


func my_card() -> int:
	var me := _me()
	for level in [5,4,3,2]:
		if me and me.gear.inventory.count(StringName("card_%d" % level))>0:
			return level
	return 0


# ---------------------------------------------------------------- Angebote am Ort (F)

func offers(player: CharacterBody3D) -> Array:
	if _busy or not _work.is_empty():
		return []
	if here==0:
		return gate.offers(player)
	var there := plan(here)
	var at := player.global_position
	var close := func(spot: Vector2i, reach := 2.6) -> bool: return at.distance_to(there.place(spot)+Vector3.UP*0.9)<reach
	for door in there.doors:
		if int(door.card)>0 and not is_open(here,door.id) and close.call(door.cell,2.5):
			var enough: bool = my_card()>=int(door.card)
			return [{"id":"door/%d" % door.id,"text":"Tür öffnen" if enough else "Verschlossen · Ausweis Stufe %d nötig" % door.card,"sign":"lift" if enough else "note"}]
	var spots := there.spots
	var knob := _knob_near(there,at)
	if knob>=0:
		return [{"id":"knob/%d" % knob,"text":"Tür schließen" if is_open(here,knob) else "Tür öffnen","sign":"lift"}]
	for record in crew.locals():
		if str(record.actor.get_meta("anlage",""))=="objekt/035" and record.actor.health>0 and record.actor.global_position.distance_to(at-Vector3.UP*0.9)<1.7 and float(crew._open.get(record.id,[0.0,0.0])[1])<0.5:
			return [{"id":"mask/%d" % record.id,"text":"%s aufheben" % Catalog.item(crew.mask_item(record.actor.global_position)).name,"sign":"hand"}]
	if here==4:
		return [{"id":"back","text":"Zurück nach oben","sign":"lift"}] if close.call(spots.lift,2.2) else []
	if here==1:
		if spots.has("ai") and run.get("ai","")=="an" and close.call(spots.ai,2.6):
			return [{"id":"ai","text":"079 den Stecker ziehen (14 s, laut)","sign":"note"}]
		if spots.has("stairs") and close.call(spots.stairs,2.4):
			return [{"id":"stairs","text":"Die Treppe hinunter. Es zieht kalt herauf.","sign":"down"}]
		if spots.has("clock") and close.call(spots.clock,3.7):
			var beside: float = at.x-there.place(spots.clock).x
			if absf(beside)<1.0:
				return [{"id":"dial","text":"Regler steht auf %s · weiterdrehen" % wonders.DIAL[int(run.get("dial",2))],"sign":"note"}]
			var piece: StringName = wonders.offering(player)
			if beside<0.0 and piece!=&"":
				return [{"id":"feed","text":"%s ins Uhrwerk legen (%s)" % [Catalog.item(piece).name,wonders.DIAL[int(run.get("dial",2))]],"sign":"box"}]
		for i in spots.power.size():
			if close.call(spots.power[i],2.4) and i not in run.get("power",[]):
				return [{"id":"power/%d" % i,"text":"Hebel umlegen: Strom für die Versorgungsbahn","sign":"note"}]
		if spots.has("manhole") and close.call(spots.manhole):
			return [{"id":"manhole","text":"Gully aufstemmen und fliehen (laut, 22 s)","sign":"down"}]
		if spots.has("train") and close.call(spots.train,4.0):
			var missing: int = spots.power.size()-run.get("power",[]).size()
			return [{"id":"train","text":"Mit der Versorgungsbahn fliehen (15 s)" if missing<=0 else "Versorgungsbahn: noch %d Hebel ohne Strom" % missing,"sign":"lift"}]
		if spots.has("gate") and close.call(spots.gate):
			return [{"id":"up","text":"Aufzug zu Gate A" if my_card()>=3 else "Aufzug zu Gate A · Ausweis Stufe 3 nötig","sign":"lift"}]
		if spots.has("silo") and close.call(spots.silo):
			return [{"id":"silo","text":"Aufzug hinunter zum Silo","sign":"down"}]
	else:
		if close.call(spots.lift):
			return [{"id":"back","text":"Aufzug zurück in die schwere Zone","sign":"lift"}]
		if here==2 and close.call(spots.warhead,3.0):
			return [{"id":"arm","text":"Sprengkopf entschärfen" if run.get("armed",false) else "Sprengkopf scharf machen (noch 90 s bis zum Knall)","sign":"note"}]
		if here==3 and close.call(spots.exit,3.2):
			return [{"id":"exit","text":"Durch das Tor in die Freiheit (8 s)","sign":"lift"}]
	return []


## Tür, vor der man steht. Kaputte lassen sich nicht mehr bedienen.
func _knob_near(there: Plan, at: Vector3) -> int:
	var middle := there.cell_of(at)
	for x in range(-1,2):
		for y in range(-1,2):
			var number: int = there.door_at.get(middle+Vector2i(x,y),-1)
			if number<0:
				continue
			var door: Dictionary = there.doors[number]
			if (door.kind=="knopf" or int(door.card)>0 and door.kind=="karte" and is_open(here,number)) and str(opened[here].get(number,""))!="kaputt" and at.distance_to(there.place(door.cell)+Vector3.UP*0.9)<2.2:
				return number
	return -1


func act(player: CharacterBody3D, id: String) -> void:
	if _busy or rope.holds(multiplayer.get_unique_id()) or not offers(player).any(func(row): return row.id==id):
		return
	if here==0:
		gate.act(player,id)
		return
	if id.begins_with("door/"):
		var number := int(id.trim_prefix("door/"))
		if my_card()<int(plan(here).doors[number].card):
			Sounds.play_effect(player,&"heist_keypad_error",-8.0)
			return
		Sounds.play_effect(player,&"heist_keypad_ok",-8.0)
		if multiplayer.is_server():
			_ask_door(here,number,my_card())
		else:
			_ask_door.rpc_id(1,here,number,my_card())
		return
	if id.begins_with("knob/"):
		Sounds.play_effect(player,&"heist_keypad_beep",-12.0)
		_to_host(&"_press",[here,int(id.trim_prefix("knob/"))])
		return
	if id.begins_with("mask/"):
		_to_host(&"_ask_mask",[int(id.trim_prefix("mask/"))])
		return
	if id.begins_with("power/"):
		_to_host(&"_ask_power",[int(id.trim_prefix("power/"))])
		return
	match id:
		"ai": _begin_work(player,"ai",14.0,"079 wird abgeschaltet")
		"stairs": _ride(player,4)
		"feed": wonders.feed(player)
		"dial":
			Sounds.play_effect(player,&"heist_keypad_beep",-8.0,0.6)
			_to_host(&"_ask_dial",[])
		"manhole": _begin_work(player,"manhole",22.0,"Gully wird aufgestemmt")
		"train":
			if run.get("power",[]).size()>=plan(1).spots.power.size():
				_begin_work(player,"train",15.0,"Bahn fährt an")
		"exit": _begin_work(player,"gate",8.0,"Tor öffnet sich")
		"up":
			if my_card()>=3:
				_ride(player,3)
			else:
				Sounds.play_effect(player,&"heist_keypad_error",-8.0)
		"silo": _ride(player,2)
		"back": _ride(player,1)
		"arm":
			_to_host(&"_ask_arm",[])


func _to_host(method: StringName, args: Array) -> void:
	if multiplayer.is_server():
		callv(method,args)
	else:
		callv("rpc_id",[1,method]+args)


func _sender() -> int:
	var peer := multiplayer.get_remote_sender_id()
	return peer if peer>0 else multiplayer.get_unique_id()


@rpc("any_peer","call_remote","reliable")
func _ask_power(index: int) -> void:
	if not multiplayer.is_server() or not run.get("on",false) or index in run.power or index<0 or index>=plan(1).spots.power.size():
		return
	run.power.append(index)
	_share()
	noise(&"heist_breaker",plan(1).place(plan(1).spots.power[index]),50.0,4.0)
	if run.power.size()>=plan(1).spots.power.size():
		announce("power",{})


@rpc("any_peer","call_remote","reliable")
func _ask_arm() -> void:
	if not multiplayer.is_server() or not run.get("on",false):
		return
	set_armed(not run.armed,"spieler")


## Sprengkopf an oder aus. by: "spieler", "rat", "auto" oder der Name der Gruppe
func set_armed(on: bool, by: String) -> void:
	if on==bool(run.armed):
		return
	run.armed = on
	run.by = by
	run.nuke = now()+90.0 if on else INF
	announce("nuke_soon" if on and by=="auto" else "nuke" if on else "nuke_off",{"by":by})
	if not on and not _events.any(func(event): return event.do=="nuke_soon"):
		_events.append({"at":now()+randf_range(240.0,360.0),"do":"nuke_soon"})
		_events.sort_custom(func(a,b): return a.at<b.at)
	_share()


## Der Rat ist weg: ein Riss aus Licht, dann nichts mehr.
@rpc("authority","call_remote","reliable")
func _blink(spots: PackedVector3Array) -> void:
	if here!=level_at(spots[0]):
		return
	for at in spots:
		Sounds.play_at(self,&"facility_zap",at+Vector3.UP,40.0,2.0,0.6)
		var slit := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5,2.4,0.5)
		slit.mesh = box
		slit.material_override = Build.light("#dfe8ff",6.0)
		add_child(slit)
		slit.global_position = at+Vector3.UP*1.2
		var flow := slit.create_tween()
		flow.tween_property(slit,"scale",Vector3(0.02,1.5,0.02),0.45).set_ease(Tween.EASE_IN)
		flow.tween_callback(slit.queue_free)


func _begin_work(player: CharacterBody3D, id: String, seconds: float, label: String) -> void:
	_work = {"id":id,"at":player.global_position,"left":seconds,"full":seconds,"label":label,"bang":0.0}


func _do_work(delta: float) -> void:
	var player := _me()
	if not player or player.health<=0 or here==0 or player.global_position.distance_to(_work.at)>2.4 or player.tumbling():
		_work = {}
		horror.progress(-1.0,"")
		if player and player.health>0:
			player.gear.notice("Abgebrochen.")
		return
	_work.left -= delta
	_work.bang -= delta
	if _work.bang<=0.0 and _work.id!="gate":
		_work.bang = 2.6
		_to_host(&"_loud",[player.global_position,"heist_hatch_slam" if _work.id=="manhole" else "heist_plug"])
	horror.progress(1.0-_work.left/_work.full,_work.label)
	if _work.left<=0.0:
		var id: String = _work.id
		_work = {}
		horror.progress(-1.0,"")
		if id=="ai":
			_to_host(&"_ask_unplug",[])
		else:
			_escape(player,id)


## Lärm lockt alles an, was in der Nähe ist.
@rpc("any_peer","call_remote","reliable")
func _loud(at: Vector3, sound: String) -> void:
	if not multiplayer.is_server() or not at.is_finite() or not sound.begins_with("heist_"):
		return
	noise(StringName(sound),at,70.0,5.0)
	for record in cast():
		if record.actor.health>0 and level_at(record.actor.global_position)==level_at(at) and record.actor.global_position.distance_to(at)<60.0 and record.data.get("side","")!="d" and int(record.data.get("mood",0))==0:
			record.data.goal = at
			record.data.goal_until = now()+12.0
			record.data.pause = 0.0


## Vier Wachen mit Gewehr rund um den, der vor Gate A steht. Sie verschwinden mit ihm.
@rpc("any_peer","call_remote","reliable")
func _ask_guards(at: Vector3) -> void:
	if not multiplayer.is_server() or not at.is_finite() or at.distance_to(gate.door)>30.0:
		return
	var player: Node3D = world.players.get_node_or_null(str(_sender()))
	var made := []
	for i in 4:
		var turn := -0.9+i*0.6
		var out: Vector3 = (gate.get_meta("front") as Vector3).rotated(Vector3.UP,turn)*6.0
		var spot := Vector3(at.x+out.x,at.y-BODY,at.z+out.z)
		var record: Dictionary = crew.guard(1,spot)
		if not record.is_empty():
			record.data.hold = player
			made.append(int(record.id))
			if i==0:
				world.extras.say(record,"Auf den Boden! Sofort!",3.0)
	get_tree().create_timer(14.0).timeout.connect(func():
		for id in made:
			world.extras.remove(id))


# ---------------------------------------------------------------- Aufzug, Hinein, Hinaus

func _ride(player: CharacterBody3D, level: int) -> void:
	var there := plan(level)
	var spot: Vector2i = there.spots.lift if level!=1 else plan(1).spots[{2:"silo",3:"gate",4:"stairs"}[here]]
	_busy = true
	player.input_enabled = false
	horror.lift()
	var tween := create_tween()
	tween.tween_interval(3.4)
	var from := player.global_position
	tween.tween_callback(func():
		_place(player,level,there.place(spot)+Vector3.UP*BODY,PI*0.5)
		_to_host(&"_ride_along",[from,level,there.place(spot)]))
	tween.tween_interval(0.6)
	tween.tween_callback(func():
		_busy = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null)


func _place(player: CharacterBody3D, level: int, at: Vector3, yaw: float) -> void:
	if not is_instance_valid(player):
		return
	if level==4:
		wonders.tower()
	_need(level,at,26.0)
	while not _queue.is_empty():
		_build_next()
	player.teleport_on_foot(at)
	player._view_yaw = yaw
	player.rotation.y = yaw
	player.camera.rotation.x = 0.0
	player._sync_cameras()


## Alles abnehmen und als Paket losschicken. Ausgerüstetes, Kleidung und Westen gehören dazu.
func strip(player: CharacterBody3D) -> Dictionary:
	var gear: Node = player.gear
	gear.set_equipped(false)
	gear.pack_mount()
	var goods := []
	if gear.held_item!=&"" and gear.held_slot()<0:
		goods.append([gear.held_item,1,gear.carried_state()])
	gear._set_carried_item(&"")
	for entry in gear.inventory.slots:
		goods.append([entry.item,entry.quantity,gear.transfer_state(entry)])
	for index in range(gear.inventory.slots.size()-1,-1,-1):
		gear.remove_for_transfer(index)
	gear._picks.fill(&"")
	var worn := {}
	for slot in gear.outfit:
		var item: StringName = gear.outfit[slot]
		if item!=&"" and not Outfits.item(item).has("rags"):
			worn[slot] = item
		gear.outfit[slot] = &""
	var pack := {"goods":goods,"worn":worn,"dyes":gear.dyes.duplicate(true),"armor":player.armor}
	gear.dyes = {}
	gear.outfit[&"shirt"] = &"d_shirt"
	gear.outfit[&"pants"] = &"d_pants"
	gear.outfit[&"shoes"] = &"white_sneakers"
	gear._outfit_changed()
	return pack


## /scpgenstart: ohne Umweg als Häftling in die Zelle, mit neuem Ausbruch.
func quick_start(player: CharacterBody3D) -> String:
	if player.health<=0 or _busy or again.visible:
		return "Gerade nicht möglich."
	if is_instance_valid(player.vehicle) and player.vehicle.has_occupant(player.get_multiplayer_authority()):
		return "Steig erst aus dem Fahrzeug aus."
	if contains(player.global_position):
		retry(player)
	else:
		player.input_enabled = false
		horror.number = randi_range(1000,9999)
		horror._black.color = Color.BLACK
		enter(player)
	return "D-%d, aufwachen." % horror.number


func enter(player: CharacterBody3D) -> void:
	var pack := strip(player)
	_escaped = false
	_to_host(&"_ask_in",[pack])


@rpc("any_peer","call_remote","reliable")
func _ask_in(pack: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	_send_home(peer,pack)
	_bring_in(peer)


## Nach dem Tod gleich noch einmal: allein ein neuer Ausbruch, sonst als neuer Häftling zurück zu den anderen.
func retry(player: CharacterBody3D) -> void:
	horror.number = randi_range(1000,9999)
	horror._black.color = Color.BLACK
	world.wounds.lift()
	# Bis der Host die Zelle nennt, liegt der Bildschirm schwarz und niemand steuert.
	player.input_enabled = false
	_to_host(&"_ask_again",[strip(player)])


@rpc("any_peer","call_remote","reliable")
func _ask_again(pack: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	world.remains._records.erase(peer)
	world.remains._tell(peer,0,Vector3.INF)
	_send_home(peer,pack)
	rope.tie(peer,0)
	if not inside().any(func(other): return other.get_multiplayer_authority()!=peer and other.health>0):
		end_run()
	_bring_in(peer)


func _bring_in(peer: int) -> void:
	if not run.get("on",false):
		start_run()
	_empty = -30.0
	# Die freie Zelle im ersten Trakt; sitzt dort schon ein Mitspieler, die daneben.
	var site := plan(1)
	var spot: Vector2i = run.get("cell",site.spots.spawn[0])
	for cell: Vector2i in [spot]+site.spots.blocks[0]:
		if not inside().any(func(other): return other.get_multiplayer_authority()!=peer and other.health>0 and other.global_position.distance_to(site.place(cell))<2.4):
			spot = cell
			break
	if peer==multiplayer.get_unique_id():
		_admit(run,opened,spot)
	else:
		_admit.rpc_id(peer,run,opened,spot)


@rpc("authority","call_remote","reliable")
func _admit(next: Dictionary, doors: Dictionary, spot: Vector2i) -> void:
	if not multiplayer.is_server():
		_receive_run(next,doors,false)
	var player := _me()
	if not player:
		return
	var there := plan(1)
	var yaw := 0.0
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if there.door_at.has(spot+way):
			yaw = atan2(-float(way.x),-float(way.y))
	_place(player,1,there.place(spot)+Vector3.UP*BODY,yaw)
	player._respawn_after = 0.0
	player.health = 100
	player._reset_body_health()
	player.hud.health = 100
	player.hud.queue_redraw()
	_was_inside = true
	horror.wake_up()


## Haus des Spielers: zuerst ein gekauftes, sonst die erste Bude.
func address(peer: int) -> String:
	var found := ""
	for key: String in world.property_owners:
		var site: Node3D = world.city.get_node_or_null(NodePath(key))
		if world.furniture.can_order(peer,key) and site and is_instance_valid(site.get("front_door")):
			if not world.property_owners[key].get("starter",false):
				return key
			found = key
	return found


## Erinnerung, wo das Paket liegt, sobald man wieder draußen ist.
func remind() -> void:
	var me := _me()
	var key := address(multiplayer.get_unique_id())
	if me and key!="" and world.property_owners[key].get("parcels",[]).any(func(parcel): return parcel.has("pack")):
		me.gear.notice("Deine alten Sachen liegen als gelbes Paket vor deiner Tür: %s" % str(world.property_owners[key].get("title","Zuhause")))


## Das Paket liegt nach kurzer Zeit vor der eigenen Haustür (county_furniture.gd).
func _send_home(peer: int, pack: Dictionary) -> void:
	if pack.get("goods",[]).is_empty() and pack.get("worn",{}).is_empty():
		return
	var key := address(peer)
	if key=="":
		var player: Node3D = world.players.get_node_or_null(str(peer))
		held[str(player.appearance.get("id",peer)) if player else str(peer)] = pack
		return
	var owner: Dictionary = world.property_owners[key]
	var parcels: Array = owner.get("parcels",[])
	parcels.append({"item":"Deine Sachen","at":now()+45.0,"id":randi(),"pack":pack})
	owner.parcels = parcels
	world.furniture._sync()


## Paket geöffnet: alles zurück, was nicht passt, liegt daneben.
func hand_back(peer: int, pack: Dictionary) -> void:
	if peer==multiplayer.get_unique_id():
		_unpack(pack)
	else:
		_unpack.rpc_id(peer,pack)


@rpc("authority","call_remote","reliable")
func _unpack(pack: Dictionary) -> void:
	var player := _me()
	if not player:
		return
	var gear: Node = player.gear
	for slot in pack.get("worn",{}):
		var old: StringName = gear.outfit.get(slot,&"")
		gear.outfit[slot] = pack.worn[slot]
		if old!=&"" and not Outfits.item(old).has("rags") and gear.receive_stack(old,1,{})==0:
			world.field_site.drop_item(player,old,1)
	gear.dyes.merge(pack.get("dyes",{}),true)
	gear._outfit_changed()
	if int(pack.get("armor",0))>0:
		player.armor = int(pack.armor)
		player.hud.armor = player.armor
	for row in pack.get("goods",[]):
		var kept: int = gear.receive_stack(row[0],int(row[1]),row[2])
		if kept<int(row[1]):
			world.field_site.drop_item(player,row[0],int(row[1])-kept,row[2])
	gear.notice("Deine Sachen sind vollständig zurück.")


## Wer dem Spieler gefolgt ist und am Ausgang bei ihm steht, kommt mit hinaus.
@rpc("any_peer","call_remote","reliable")
func _with_me() -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var saved := 0
	for record in crew.aims.followers(peer):
		if player and record.actor.global_position.distance_to(player.global_position)<15.0:
			saved += 1
			dismiss(record.id)
	if saved>0:
		later(5.0,func(): world.market.reward(peer,500*saved,150*saved,"%d Häftling%s mit rausgebracht" % [saved,"" if saved==1 else "e"]))


@rpc("any_peer","call_remote","reliable")
func _ride_along(from: Vector3, level: int, at: Vector3) -> void:
	if multiplayer.is_server() and from.is_finite() and at.is_finite() and level in [1,2,3]:
		crew.aims.ride_along(_sender(),from,level,at)


func _escape(player: CharacterBody3D, how: String) -> void:
	if how not in ["abgefuehrt","sprengung"]:
		_to_host(&"_with_me",[])
	_escaped = true
	_busy = true
	player.input_enabled = false
	horror.freedom(how)
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_callback(func():
		if not is_instance_valid(player):
			return
		var at: Vector3 = gate.outside()
		if how not in ["gate","abgefuehrt","sprengung"]:
			var shafts: Array = world.canals.plan(1).shafts
			at = shafts[randi()%shafts.size()][2]
			at.y = world.population._pavement(Vector2(at.x,at.z)).y+BODY
		player.teleport_on_foot(at)
		_to_host(&"_out",[how]))
	tween.tween_interval(0.8)
	tween.tween_callback(func():
		_busy = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null)


@rpc("any_peer","call_remote","reliable")
func _out(_how: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	var prize: Array = PRIZES.get(_how,PRIZES.gate)
	world.market.reward(peer,prize[0],prize[1],prize[2])
	if _how!="abgefuehrt":
		world.world_xp.gain(40,"Jemand ist lebend aus der Anlage gekommen")
	_return_held(peer)


func _return_held(peer: int) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var id := str(player.appearance.get("id",peer)) if player else str(peer)
	if held.has(id):
		var pack: Dictionary = held[id]
		held.erase(id)
		hand_back(peer,pack)


@rpc("any_peer","call_remote","reliable")
func _gone() -> void:
	if multiplayer.is_server():
		var peer := _sender()
		world.remains._records.erase(peer)
		world.remains._tell(peer,0,Vector3.INF)
		_return_held(peer)


# ---------------------------------------------------------------- Wirkung auf einzelne Spieler

func effect(peer: int, kind: String, seconds: float) -> void:
	if peer==multiplayer.get_unique_id():
		_effect(kind,seconds)
	elif peer in multiplayer.get_peers():
		_effect.rpc_id(peer,kind,seconds)


@rpc("authority","call_remote","reliable")
func _effect(kind: String, seconds: float) -> void:
	horror.effect(kind,seconds)


## Wer die getarnte Maske (035) aufhebt, setzt sie auf und ist tot.
@rpc("any_peer","call_remote","reliable")
func _ask_mask(id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	var player := world.players.get_node_or_null(str(peer if peer>0 else multiplayer.get_unique_id())) as CharacterBody3D
	var found: Array = crew.locals().filter(func(record): return record.id==id and record.data.get("id","")=="objekt/035" and record.actor.health>0)
	if not player or player.health<=0 or found.is_empty() or found[0].actor.global_position.distance_to(player.global_position)>4.0:
		return
	found[0].data.fury = now_clock()+3.0
	crew._flag(found[0],true)
	effect(player.get_multiplayer_authority(),"kopf",2.0)
	noise(&"facility_laugh",player.global_position,40.0,6.0)
	later(0.9,func():
		if is_instance_valid(player) and player.health>0 and not found[0].actor.is_queued_for_deletion():
			crew._strike(found[0],player,9999,0.0))


func now_clock() -> float:
	return world.clock.seconds()


@rpc("authority","call_remote","reliable")
func _spark(index: int, wait: float) -> void:
	wonders.spark(index,wait)


@rpc("authority","call_remote","reliable")
func _bar(id: int, until: float) -> void:
	wonders.locked[id] = until


@rpc("any_peer","call_remote","reliable")
func _ask_unplug() -> void:
	wonders.silence_machine()


@rpc("any_peer","call_remote","reliable")
func _ask_dial() -> void:
	if multiplayer.is_server() and run.get("on",false):
		run.dial = (int(run.get("dial",0))+1)%5
		_share()


@rpc("any_peer","call_remote","reliable")
func _ask_grind(item: StringName) -> void:
	if multiplayer.is_server() and run.get("on",false) and not Catalog.item(item).is_empty():
		wonders.grind(item)


func site_node() -> Node3D:
	return world.field_site


## Ein Häftling hat es wirklich nach draußen geschafft.
func gone(who: String) -> void:
	for player in inside():
		effect(player.get_multiplayer_authority(),"text:%s ist entkommen. Ohne dich." % who,4.0)


## Jemand ist in Begleitung hinausgekommen (aims.gd). Wer in der Nähe ist, bekommt es mit.
func brought_out(record: Dictionary, side: String, by: String) -> void:
	var who := str(record.data.row.name)
	for player in inside():
		if player.global_position.distance_to(record.actor.global_position)<30.0:
			effect(player.get_multiplayer_authority(),"text:%s" % (("%s ist in Sicherheit." if record.data.side=="forscher" else "%s wurde abgeführt.") if side=="stiftung" else "%s wurde hinausgebracht ("+by+").") % who,3.0)


## Die Chaos Insurgency nimmt einen Spieler mit hinaus.
func set_free(peer: int) -> void:
	if peer==multiplayer.get_unique_id():
		_set_free()
	elif peer in multiplayer.get_peers():
		_set_free.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _set_free() -> void:
	var player := _me()
	if player and player.health>0 and here>0 and not _busy:
		_escape(player,"insurgency")


## Festgenommen: Die Waffen fallen zu Boden, alles andere behält man. Man selbst hängt am Seil (rope.gd).
func arrest(peer: int, guard: int, lead: int) -> void:
	rope.tie(peer,lead)
	if peer==multiplayer.get_unique_id():
		_arrested(guard)
	elif peer in multiplayer.get_peers():
		_arrested.rpc_id(peer,guard)


@rpc("authority","call_remote","reliable")
func _arrested(guard: int) -> void:
	var player := _me()
	if not player or player.health<=0:
		return
	_work = {}
	var gear: Node = player.gear
	gear.set_equipped(false)
	var goods := []
	for index in range(gear.inventory.slots.size()-1,-1,-1):
		var entry: Dictionary = gear.inventory.slots[index]
		if Catalog.WEAPONS.has(entry.item) or Catalog.THROWN.has(entry.item) or entry.item in Catalog.Valuables.MELEE:
			goods.append([entry.item,entry.quantity,gear.transfer_state(entry)])
			gear.remove_for_transfer(index)
	if gear.held_item!=&"" and gear.held_item in Catalog.Valuables.MELEE and gear.inventory.count(gear.held_item)==0:
		gear._set_carried_item(&"")
	if not goods.is_empty():
		_to_host(&"_seized",[player.global_position,goods])
		gear.notice("Deine Waffen liegen am Boden. Den Rest trägst du noch.")


@rpc("authority","call_remote","reliable")
func _rope(key: int, guard: int, count: int) -> void:
	rope.receive(key,guard,count)


@rpc("any_peer","call_remote","reliable")
func _ask_loose() -> void:
	if multiplayer.is_server():
		rope.loosen(_sender())


## Stoß mit der Waffe, für alle zu sehen
@rpc("authority","call_remote","reliable")
func _butt(id: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	if not record.is_empty() and is_instance_valid(record.actor):
		if is_instance_valid(record.actor.body):
			record.actor.body.shove = 1.0
		Sounds.play_at(self,&"heavy_swing",record.actor.global_position+Vector3.UP,14.0,-5.0,1.1)


## Am Seil bis zum Ausgang: Man ist draußen und behält, was man noch bei sich trug.
func led_out(peer: int) -> void:
	rope.tie(peer,0)
	if peer==multiplayer.get_unique_id():
		_led_out()
	elif peer in multiplayer.get_peers():
		_led_out.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _led_out() -> void:
	var player := _me()
	if player and player.health>0 and here>0 and not _busy:
		_escape(player,"abgefuehrt")


@rpc("any_peer","call_remote","reliable")
func _seized(at: Vector3, goods: Array) -> void:
	if not multiplayer.is_server() or goods.size()>40 or not contains(at):
		return
	for entry in goods:
		if not entry is Array or entry.size()!=3 or not entry[0] is StringName or Catalog.item(entry[0]).is_empty() or not entry[1] is int or not entry[2] is Dictionary:
			continue
		world.field_site.spawn_collectible(entry[0],clampi(entry[1],1,200),entry[2],at+Vector3(randf_range(-0.5,0.5),0.2,randf_range(-0.5,0.5)))


func drag_under(peer: int, at: Vector3, damage: int, kind := "ertrinken") -> void:
	if peer==multiplayer.get_unique_id():
		_dragged(at,damage,kind)
	elif peer in multiplayer.get_peers():
		_dragged.rpc_id(peer,at,damage,kind)


@rpc("authority","call_remote","reliable")
func _dragged(at: Vector3, damage: int, kind: String) -> void:
	var player := _me()
	if not player or player.health<=0 or _busy:
		return
	horror.effect(kind,2.4)
	_busy = true
	player.input_enabled = false
	var tween := create_tween()
	tween.tween_interval(1.1)
	tween.tween_callback(func():
		if is_instance_valid(player) and player.health>0:
			_place(player,level_at(at),at+Vector3.UP*BODY,randf()*TAU))
	tween.tween_interval(0.7)
	tween.tween_callback(func():
		_busy = false
		if is_instance_valid(player):
			player.input_enabled = world._active_panel==null
			if damage>0:
				world.tumble.knock(Vector3(0.1,0.5,0),damage))


@rpc("authority","call_remote","unreliable")
func _noise(id: StringName, at: Vector3, reach: float, volume: float) -> void:
	if here==0:
		return
	if at.is_finite():
		Sounds.play_at(self,id,at+Vector3.UP,reach,volume,randf_range(0.93,1.06))
	else:
		Sounds.play_effect(self,id,-6.0+volume)


func noise(id: StringName, at: Vector3, reach: float, volume: float) -> void:
	tell(&"_noise",[id,at,reach,volume])


func announce(key: String, data: Dictionary) -> void:
	if "stumm" in run.get("twists",[]) and key not in ["nuke","nuke_soon","rat_tot"]:
		return
	tell(&"_announce",[key,data])


@rpc("authority","call_remote","reliable")
func _announce(key: String, data: Dictionary) -> void:
	if here>0:
		horror.announce(key,data)


@rpc("authority","call_remote","reliable")
func _reveal(id: int, open: bool) -> void:
	crew.reveal(id,open)


@rpc("authority","call_remote","unreliable")
func _puddle(at: Vector3) -> void:
	if here>0:
		horror.puddle(at)


@rpc("authority","call_remote","reliable")
func _boom() -> void:
	if here==0:
		return
	horror.boom()
	var me := _me()
	if me and me.health>0 and not _busy:
		# Ist die Anlage weg, hat die D-Klasse gewonnen.
		_escape(me,"sprengung")


@rpc("any_peer","call_remote","reliable")
func _light(on: bool) -> void:
	lights[_sender()] = on


# ---------------------------------------------------------------- Bild: Kamera, Licht, Bauen

func view(player: Node3D) -> bool:
	var level := level_at(player.global_position)
	if level!=here:
		if here==0:
			_far = Vector2(player.camera.far,player.third_person_camera.far)
		here = level
		if level>0:
			world.bestiary.enter_site()
			player.camera.far = 90.0
			player.third_person_camera.far = 90.0
			_hush_world(true)
		else:
			player.camera.far = _far.x
			player.third_person_camera.far = _far.y
			player.camera.environment = null
			player.third_person_camera.environment = null
			for light in _lamps:
				light.hide()
			_hush_world(false)
	if level>0:
		var there := plan(level)
		var zone := there.zone_at(there.cell_of(player.global_position))
		var dim: bool = "dunkel" in run.get("twists",[]) or now()<float(run.get("dark",0.0))
		var alarm := now()>=float(run.get("breach",INF))
		var sky: Color = {Plan.Zone.LIGHT:Color("#0c0f11"),Plan.Zone.CHECK:Color("#120404"),Plan.Zone.HEAVY:Color("#0b0805"),Plan.Zone.SILO:Color("#100403"),Plan.Zone.YARD:Color("#0b1520"),Plan.Zone.HOLE:Color("#050505")}[zone]
		var ambient: Color = {Plan.Zone.LIGHT:Color("#a9b8c4"),Plan.Zone.CHECK:Color("#b0584c"),Plan.Zone.HEAVY:Color("#a08c70"),Plan.Zone.SILO:Color("#a0584a"),Plan.Zone.YARD:Color("#6f8fb8"),Plan.Zone.HOLE:Color("#6a6a6a")}[zone]
		var power: float = {Plan.Zone.LIGHT:0.34,Plan.Zone.CHECK:0.30,Plan.Zone.HEAVY:0.30,Plan.Zone.SILO:0.30,Plan.Zone.YARD:0.95,Plan.Zone.HOLE:0.24}[zone]*(0.62 if alarm and zone==Plan.Zone.LIGHT else 1.0)*(0.16 if dim and zone!=Plan.Zone.YARD else 1.0)
		if level==4:
			# Im Treppenhaus wird es mit jeder Stufe dunkler
			sky = Color("#020202")
			ambient = Color("#7a8088")
			power = lerpf(0.20,0.02,clampf((there.base.y-player.global_position.y)/28.0,0.0,1.0))
		var speed := get_process_delta_time()*2.2
		_environment.background_color = _environment.background_color.lerp(sky,minf(1.0,speed))
		_environment.fog_light_color = _environment.background_color.lightened(0.02)
		_environment.fog_density = lerpf(_environment.fog_density,0.085 if "nebel" in run.get("twists",[]) else 0.024 if zone!=Plan.Zone.YARD else 0.012,minf(1.0,speed))
		_environment.ambient_light_color = _environment.ambient_light_color.lerp(ambient,minf(1.0,speed))
		_environment.ambient_light_energy = move_toward(_environment.ambient_light_energy,power,speed)
		_paint.set_shader_parameter("alarm",0.0 if not alarm or zone!=Plan.Zone.LIGHT else 0.25+0.25*sin(Time.get_ticks_msec()*0.004))
		player.camera.environment = _environment
		player.third_person_camera.environment = _environment
	return level>0


## Gezeichnet wird von der Stadt unten ohnehin nichts (Sichtweite 90 m). Ist niemand mehr oben, ruht auch ihr Eigenleben.
func _hush_world(on: bool) -> void:
	if not on:
		for node in _hushed:
			if is_instance_valid(node):
				node.set_physics_process(_hushed[node][0])
				node.set_process(_hushed[node][1])
		_hushed.clear()


func _rest_city() -> void:
	var alone: bool = here>0 and inside().size()==world.players.get_child_count()
	if alone==not _hushed.is_empty():
		return
	if alone:
		for key in ["alleys","events","kuro","races","street_cops","taxi","military_base","villains","fbi","gangs"]:
			var node := world.get(key) as Node
			if node:
				_hushed[node] = [node.is_physics_processing(),node.is_processing()]
				node.set_physics_process(false)
				node.set_process(false)
	else:
		_hush_world(false)


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	if multiplayer.is_server():
		_host(delta)
	if not _queue.is_empty():
		_build_next()
	if not _work.is_empty():
		_do_work(delta)
	var me := _me()
	if me:
		_watch_me(me,delta)
		again.tick(me,delta)
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	_rest_city()
	if run.is_empty():
		return
	var spots := []
	for player: CharacterBody3D in inside():
		if not multiplayer.is_server() and player!=me:
			continue
		var level := level_at(player.global_position)
		if level>0:
			spots.append([level,player.global_position])
			_need(level,player.global_position,SEE)
			# Der Host rechnet die ganze Ebene mit: Ohne Wände würden Leute am anderen Ende durch Beton schießen.
			if multiplayer.is_server() and _queue.is_empty():
				_need(level,player.global_position,900.0)
	if me and here>0:
		chart.explore(here,me.global_position)
		_shine(me.global_position)
	for key: Vector3i in _chunks.keys():
		var middle := _middle(key)
		if multiplayer.is_server() and run.get("on",false) and _arrived.has(key.x):
			# Silo und Hof bleiben stehen, sonst fiele dort alles ins Leere, sobald keiner mehr unten ist.
			continue
		if not spots.any(func(spot): return spot[0]==key.x and (multiplayer.is_server() or middle.distance_to(Vector3(spot[1].x,middle.y,spot[1].z))<KEEP)):
			_chunks[key].queue_free()
			_chunks.erase(key)
			break


func _watch_me(me: CharacterBody3D, delta: float) -> void:
	var on: bool = me.gear!=null and (me.gear.phone_switch or me.gear.lamp_switch and me.gear.has_lamp())
	if on!=_my_light:
		_my_light = on
		lights[multiplayer.get_unique_id()] = on
		if not multiplayer.is_server():
			_light.rpc_id(1,on)
	var in_now := contains(me.global_position)
	if in_now:
		_was_inside = true
		var level := level_at(me.global_position)
		# In den Abgrund gefallen
		if level>0 and me.health>0 and me.global_position.y<plan(level).base.y-(9.0 if level<4 else 130.0) and not me.godmode:
			horror.effect("schreck",0.4)
			me.apply_damage(9999,me.global_position)
		# Gas in der leichten Zone
		if run.has("gas") and level==1 and me.health>0 and me.global_position.x<plan(1).base.x+45.0*Plan.WIDE:
			_gas_left -= delta
			if _gas_left<=0.0:
				_gas_left = 1.2
				horror.effect("gas",1.6)
				me.apply_damage(6,me.global_position)
	elif _was_inside:
		_was_inside = false
		if not _escaped:
			_to_host(&"_gone",[])
			if again.went_home():
				horror.home()
			else:
				horror.lost()
		_escaped = false
		get_tree().create_timer(6.0).timeout.connect(remind)


var _gas_left := 0.0


func _middle(key: Vector3i) -> Vector3:
	return plan(key.x).base+Vector3((key.y+0.5)*Build.CHUNK*Plan.WIDE,0,(key.z+0.5)*Build.CHUNK*Plan.WIDE)


func _need(level: int, at: Vector3, reach: float) -> void:
	var there := plan(level)
	var wide := Build.CHUNK*Plan.WIDE
	var most := (there.size-Vector2i.ONE)/Build.CHUNK
	var low := Vector2i(floori((at.x-reach-there.base.x)/wide),floori((at.z-reach-there.base.z)/wide)).clamp(Vector2i.ZERO,most)
	var high := Vector2i(floori((at.x+reach-there.base.x)/wide),floori((at.z+reach-there.base.z)/wide)).clamp(Vector2i.ZERO,most)
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key := Vector3i(level,x,z)
			if not _chunks.has(key) and key not in _queue:
				_queue.append(key)
	if _queue.size()>1:
		_queue.sort_custom(func(a,b): return _middle(a).distance_squared_to(at)<_middle(b).distance_squared_to(at))


func _build_next() -> void:
	var key: Vector3i = _queue.pop_front()
	if _chunks.has(key):
		return
	var piece := Build.new().make(plan(key.x),_paint,Vector2i(key.y,key.z),self)
	_chunks[key] = piece
	add_child(piece)


## Sieben echte Lampen wandern mit. Nahe an Kreaturen flackern sie und werden schwach.
func _shine(at: Vector3) -> void:
	var list := []
	for key: Vector3i in _chunks:
		if key.x!=here:
			continue
		for lamp: Array in _chunks[key].get_meta("lamps",[]):
			var gap: float = lamp[0].distance_squared_to(at)
			if gap<26.0*26.0:
				list.append([gap,lamp])
	list.sort_custom(func(a,b): return a[0]<b[0])
	var dim: bool = ("dunkel" in run.get("twists",[]) or now()<float(run.get("dark",0.0))) and here!=3
	var bad := cast().filter(func(record): return is_instance_valid(record.actor) and record.actor.health>0 and str(record.look.meta.get("anlage","")).begins_with("objekt/"))
	for i in LAMPS:
		_lamps[i].visible = i<list.size() and not dim
		if not _lamps[i].visible:
			continue
		var lamp: Array = list[i][1]
		var power := 3.1*(1.0-smoothstep(15.0,26.0,sqrt(float(list[i][0]))))
		if int(lamp[2])%7==0 and absf(sin(Time.get_ticks_msec()*0.013+int(lamp[2])))<0.35:
			power *= 0.12
		for record in bad:
			var gap: float = record.actor.global_position.distance_to(lamp[0])
			if gap<11.0:
				power *= clampf(gap/11.0,0.06,1.0)*(0.35 if randf()<0.4 else 1.0)
		_lamps[i].global_position = lamp[0]
		_lamps[i].light_color = lamp[1]
		_lamps[i].light_energy = power
