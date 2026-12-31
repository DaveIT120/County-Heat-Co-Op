extends Node3D
## Was unten außer der Reihe passiert (county_canals.gd). Der Host sucht alle ein bis zwei Minuten etwas aus und hält fest,
## was gerade läuft; alle sehen es auf der Karte und bekommen eine Meldung.
##   horde   drei Wellen Ratten und Platzer    dark    die Lampen fallen aus, Fledermenschen und Laternenfische kommen
##   chest   Truhe mit Wächtern                captive Gefangener, von Ratten bewacht
##   war     zwei Seiten bekriegen sich        trader  Pilz-Paule verkauft, was man unten braucht
##   wave    Rauschwelle: Farben kippen, Trugbilder überall

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Plan := preload("res://canal_plan.gd")
const People := preload("res://canal_people.gd")
const KINDS := {
	"horde":{"text":"Rattenflut","tint":"#ff5a3a","call":"Rattenflut! Drei Wellen, bleib mit dem Rücken zur Wand."},
	"dark":{"text":"Stromausfall","tint":"#7fa0ff","call":"Der Strom ist weg. Lampe an!"},
	"chest":{"text":"Bewachte Truhe","tint":"#ffd23e","call":"Irgendwo in der Nähe steht eine bewachte Truhe (gelbe Raute auf der Karte)."},
	"captive":{"text":"Gefangener","tint":"#8ee0ad","call":"Jemand ruft um Hilfe (grüne Raute auf der Karte)."},
	"war":{"text":"Revierkampf","tint":"#ff9a4a","call":"Schüsse und Geschrei: Zwei Gruppen kämpfen um den Gang."},
	"trader":{"text":"Pilz-Paule","tint":"#d08aff","call":"Pilz-Paule hat seinen Laden aufgeschlagen (lila Raute auf der Karte)."},
	"wave":{"text":"","tint":"#d08aff","call":"Der Rausch schlägt zu. Nicht alles, was du siehst, ist echt."},
}
const WARES := [[&"first_aid",60],[&"bandage",15],[&"ammo_45acp",25],[&"ammo_556",45],[&"ammo_12g",30],[&"rounds",20],[&"stim_sober",40],[&"stim_health",150],[&"grenade",120],[&"stim_second",430],[&"smoke_grenade",50],[&"combat_knife",150]]

var world: Node3D
var canals: Node3D
## Was gerade läuft: {id, kind, level, at, until, …}, leer = nichts
var state := {}
var _serial := 0
var _next := 0.0
var _crew: Array = []
var _wave := 0
var _tick := 0.0
var _box: Node3D
var _last := ""


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	canals = home
	name = "Ereignisse"
	world.extras.brains[People.PAULE] = _stand
	world.extras.brains[People.OPFER] = _wait_for_help


func reset_session() -> void:
	state = {}
	_crew = []
	_next = 0.0
	_last = ""
	_show()


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,state,false)


func dark() -> bool:
	return state.get("kind","")=="dark"


func marks(level: int) -> Array:
	if state.is_empty() or int(state.level)!=level or KINDS[state.kind].text=="":
		return []
	return [{"at":state.at,"text":KINDS[state.kind].text,"tint":Color(KINDS[state.kind].tint)}]


# ---------------------------------------------------------------- Host

func _set_state(next: Dictionary, fresh: bool) -> void:
	_receive(next,fresh)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(next,fresh)


@rpc("authority","call_remote","reliable")
func _receive(next: Dictionary, fresh: bool) -> void:
	state = next
	_show()
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if fresh and me and canals.level_at(me.global_position)==int(state.get("level",-1)):
		me.gear.notice(KINDS[state.kind].call)
		match str(state.kind):
			"horde": Sounds.play_effect(me,&"heist_alarm",-10.0,0.7)
			"dark": Sounds.play_effect(me,&"heist_breaker",-2.0,0.7)
			"wave": canals.trip.surge(16.0,1.0)
			_: Sounds.play_effect(me,&"heist_plug",-8.0,0.8)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not world.in_game:
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	var below := []
	for player: CharacterBody3D in world.players.get_children():
		var level: int = canals.level_at(player.global_position)
		if level>0 and player.health>0:
			below.append([player,level])
	if not state.is_empty():
		_run(now,below)
		return
	if below.is_empty():
		_next = 0.0
		return
	if _next==0.0:
		_next = now+randf_range(35.0,60.0)
	if now>=_next:
		var who: Array = below.pick_random()
		start("",who[0],who[1])


## kind leer = Zufall, nie zweimal dasselbe. true, wenn etwas begonnen hat.
func start(kind: String, player: CharacterBody3D, level: int) -> bool:
	var now: float = world.clock.seconds()
	_next = now+randf_range(70.0,130.0)
	if kind=="":
		var pool := KINDS.keys().filter(func(key): return key!=_last)
		kind = pool.pick_random()
	var far: bool = kind in ["chest","captive","trader","war"]
	var at := player.global_position-Vector3.UP*0.9
	if far:
		at = canals.people._hidden_cell(player,level,8,20)
		if not at.is_finite():
			_next = now+8.0
			return false
	_last = kind
	_serial += 1
	_crew = []
	_wave = 0
	var next := {"id":_serial,"kind":kind,"level":level,"at":at,"peer":player.get_multiplayer_authority(),"until":now+{"horde":80.0,"dark":45.0,"chest":240.0,"captive":240.0,"war":60.0,"trader":200.0,"wave":18.0}[kind]}
	var folk: Node3D = canals.people
	match kind:
		"chest":
			var guard: StringName = [&"kanal_tonne",&"kanal_ritter",&"kanal_schuetze",&"kanal_frosch",&"kanal_jaeger",&"kanal_kroete"].filter(func(k): return int(People.KINDS[k].from)<=level).pick_random()
			_crew = folk.troop(guard,level,at,2)+folk.troop(&"kanal_schuetze" if People.KINDS[guard].side=="monster" else &"kanal_penner",level,at,2)
		"captive":
			_crew = folk.troop(&"kanal_ratte",level,at,2)+folk.troop(&"kanal_schuetze",level,at,2)
			next.man = int(world.extras.spawn(People.OPFER,at,randf()*TAU,{"title":"Gefangener","name":"Verlaufener Kanalarbeiter","voice":"mann_1","seed":randi(),"health":100,"meta":{"canal":true,"stash_guard":true}},{"level":level}).get("id",0))
		"trader":
			next.man = int(world.extras.spawn(People.PAULE,at,randf()*TAU,{"title":"Händler","name":"Pilz-Paule","voice":"drunk","seed":41,"health":400,"meta":{"canal":true,"stash_guard":true}},{"level":level}).get("id",0))
			next.wares = _stock(level)
		"war":
			folk.troop(&"kanal_ratte",level,at,3)
			folk.troop(&"kanal_schuetze",level,at,2)
			folk.troop(&"kanal_narbe" if level>=3 else &"kanal_penner",level,at,3)
			for record in folk.troop(&"kanal_tonne",level,at,1):
				record.data.calm = false
		"wave":
			for i in 5:
				var spot: Vector3 = folk._hidden_cell(player,level,4,10)
				if spot.is_finite():
					folk.place(&"kanal_echo",level,spot)
		"dark":
			for i in 2:
				var spot: Vector3 = folk._hidden_cell(player,level,6,14)
				if spot.is_finite():
					folk.troop([&"kanal_fleder",&"kanal_angler",&"kanal_ratte"].pick_random(),level,spot)
	_set_state(next,true)
	return true


func _stock(level: int) -> Array:
	var pool := WARES.duplicate()
	pool.shuffle()
	return [[&"first_aid",60]]+pool.filter(func(row): return row[0]!=&"first_aid").slice(0,4 if level<4 else 5)


func _run(now: float, below: Array) -> void:
	var kind: String = state.kind
	var near := below.filter(func(row): return row[1]==int(state.level))
	if near.is_empty() or now>float(state.until):
		_finish(false)
		return
	match kind:
		"horde":
			var alive := _crew.filter(func(record): return is_instance_valid(record.actor) and record.actor.health>0).size()
			if _wave<3 and (alive<=1 or now>float(state.get("push",0.0))):
				_wave += 1
				state.push = now+22.0
				var target: CharacterBody3D = near.pick_random()[0]
				state.at = target.global_position-Vector3.UP*0.9
				var i := 0
				for attempt in 9:
					var spot: Vector3 = canals.people._hidden_cell(target,state.level,5,13+attempt)
					if spot.is_finite() and i<3:
						i += 1
						var sort: StringName = &"kanal_ratte" if i<3 else (&"kanal_platzer" if _wave%2==0 or int(state.level)<2 else &"kanal_schuetze")
						for record in canals.people.troop(sort,state.level,spot,2+int(state.level)/4):
							record.data.foe = target
							record.data.lost = now
							record.data.look = now+2.0
							_crew.append(record)
				_tell(near,"Welle %d von 3" % _wave)
			elif _wave>=3 and alive==0:
				_reward(near,"Rattenflut überstanden",140+60*int(state.level),2)
				_finish(true)
		"war":
			pass


func _finish(done: bool) -> void:
	var man := int(state.get("man",0))
	if man>0 and not done:
		world.extras.remove(man)
	_crew = []
	_next = world.clock.seconds()+randf_range(70.0,130.0)
	_set_state({},false)


func _tell(rows: Array, text: String) -> void:
	for row in rows:
		world.quests._tell(row[0].get_multiplayer_authority(),text)


func _reward(rows: Array, why: String, money: int, loot: int) -> void:
	for row in rows:
		world.market.reward(row[0].get_multiplayer_authority(),money,money/3,why)
	world.world_xp.gain(6+int(state.level)*2,why)
	_spill(state.at,int(state.level),loot)


func _spill(at: Vector3, level: int, count: int) -> void:
	for i in count:
		world.field_site.spawn_collectible(People.LOOT[level-1].pick_random(),1,{},at+Vector3(randf_range(-0.7,0.7),0.7,randf_range(-0.7,0.7)))


## Jemand von unten ist gefallen (canal_people.gd _dead).
func fallen(_record: Dictionary, _killer: int) -> void:
	pass


func _guards() -> int:
	return _crew.filter(func(record): return is_instance_valid(record.actor) and record.actor.health>0).size()


# ---------------------------------------------------------------- Leute ohne Kampf

func _stand(record: Dictionary, delta: float) -> void:
	var near: CharacterBody3D = world.extras.nearest_player(record.actor.global_position,7.0)
	if near:
		record.actor.response_look = near.global_position+Vector3.UP*0.5
		if world.clock.seconds()>float(record.data.get("talk",0.0)):
			record.data.talk = world.clock.seconds()+14.0
			world.extras.say(record,["Du siehst sie auch, oder? Dann wirkt's.","Schluck das, dann reden die Ratten mit dir.","Oben ist die Welt grau. Hier unten hat sie Farbe.","Pilze? Selbst gezogen. Frag nicht, woraus."].pick_random(),3.6)
	world.extras.stand(record,delta,"Pilz-Paule")


func _wait_for_help(record: Dictionary, delta: float) -> void:
	if record.data.get("free",false):
		if world.clock.seconds()>float(record.data.gone):
			world.extras.remove(record.id)
			return
		canals.people.walk(record,delta,record.data.way,3.6,"Läuft zum Ausgang")
		return
	if world.clock.seconds()>float(record.data.get("talk",0.0)):
		record.data.talk = world.clock.seconds()+9.0
		world.extras.say(record,["Hilfe! Hier drüben!","Bist du echt? Bitte sei echt!","Die wollen mich kochen!"].pick_random(),2.8)
	world.extras.stand(record,delta,"Gefangener",true,true)


# ---------------------------------------------------------------- Angebote am Ort

func offers(player: CharacterBody3D) -> Array:
	if state.is_empty() or player.global_position.distance_to(Vector3(state.at)+Vector3.UP*0.9)>2.6:
		return []
	match str(state.kind):
		"chest": return [{"id":"ev/open","text":"Truhe öffnen","sign":"box"}]
		"captive": return [{"id":"ev/free","text":"Fesseln lösen","sign":"hand"}]
		"trader":
			var rows := []
			for i in state.wares.size():
				rows.append({"id":"ev/buy/%d" % i,"text":"%s · $%d" % [str(preload("res://weapon_catalog.gd").item(state.wares[i][0]).get("name","?")),int(state.wares[i][1])],"sign":"note"})
			return rows
	return []


func act(_player: CharacterBody3D, id: String) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_unique_id(),id)
	else:
		_ask.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _ask(id: String) -> void:
	if multiplayer.is_server():
		_serve(multiplayer.get_remote_sender_id(),id)


func _serve(peer: int, id: String) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or not offers(player).any(func(row): return row.id==id):
		return
	var near: Array = world.players.get_children().filter(func(other): return canals.level_at(other.global_position)==int(state.level)).map(func(other): return [other,state.level])
	if id=="ev/open" or id=="ev/free":
		if _guards()>1:
			world.quests._tell(peer,"Erst die Wächter! Noch %d." % _guards())
			return
	if id=="ev/open":
		_reward(near,"Truhe geknackt",100+50*int(state.level),4)
		_finish(true)
	elif id=="ev/free":
		var record: Dictionary = world.extras.all.get(int(state.get("man",0)),{})
		if not record.is_empty():
			record.data.free = true
			record.data.gone = world.clock.seconds()+9.0
			var there: Plan = canals.plan(int(state.level))
			record.data.way = there.place((there.up if not there.up.is_empty() else there.wall_near(there.cell_of(state.at)))[0])
			world.extras.say(record,"Danke! Und iss hier unten nichts. NICHTS!",3.4)
		_reward(near,"Gefangenen befreit",160+60*int(state.level),2)
		_finish(true)
	elif id.begins_with("ev/buy/"):
		var row: Array = state.wares[clampi(int(id.get_slice("/",2)),0,state.wares.size()-1)]
		if not world.market.pay(peer,int(row[1])):
			world.quests._tell(peer,"Dafür fehlt dir das Geld.")
			return
		var item: StringName = row[0]
		var count: int = 30 if str(item).begins_with("ammo_") or item==&"rounds" else 1
		world.field_site.spawn_collectible(item,count,{},player.global_position+Vector3.UP*0.3)


# ---------------------------------------------------------------- Bild

func _show() -> void:
	if is_instance_valid(_box):
		_box.queue_free()
		_box = null
	if state.get("kind","")!="chest":
		return
	_box = Node3D.new()
	add_child(_box)
	_box.global_position = state.at
	var wood := Props.material("#6a4526")
	var brass := Props.material("#d0a63a",0.7,0.3)
	Props.box(_box,Vector3(0.95,0.45,0.60),Vector3(0,0.225,0),wood)
	Props.box(_box,Vector3(0.95,0.22,0.52),Vector3(0,0.54,0),wood)
	Props.box(_box,Vector3(0.95,0.10,0.36),Vector3(0,0.69,0),wood)
	for x in [-0.36,0.36]:
		Props.box(_box,Vector3(0.09,0.76,0.63),Vector3(x,0.37,0),brass)
	Props.box(_box,Vector3(0.18,0.18,0.05),Vector3(0,0.44,0.31),brass)
	var shine := Props.material("#ffe27a")
	shine.emission_enabled = true
	shine.emission = Color("#ffcf4a")
	Props.box(_box,Vector3(0.05,0.07,0.02),Vector3(0,0.43,0.34),shine)
