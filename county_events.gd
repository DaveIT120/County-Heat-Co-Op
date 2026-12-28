extends Node3D
## Ereignisse der offenen Welt: Überfall, Handtaschendieb, Schlägerei, Verletzter, Geldsack, seltsamer Händler, Wettlauf,
## entlaufene Katze. Wenig Geld und XP, dafür Welt-XP und selten etwas, das es nur hier gibt. Der Host lässt sie ab und zu
## in der Nähe eines Spielers entstehen; Leute und Sprüche stehen in assets/street_talk.json (Szenen „ev_…“).

const Dressing := preload("res://alley_dressing.gd")
const Alleys := preload("res://county_alleys.gd")
const BLUE := Color("#7fd4ff")
## Titel, Geld, XP, Welt-XP
const KINDS := {
	"ueberfall":["Überfall in der Gasse",90,14,16],
	"handtasche":["Handtaschendieb",70,12,15],
	"schlaegerei":["Schlägerei",40,10,12],
	"verletzt":["Verletzter braucht Hilfe",50,12,15],
	"geldsack":["Geldsack vom Laster gefallen",0,8,8],
	"haendler":["Seltsamer Händler",0,5,6],
	"wettlauf":["Wettlauf um $50",0,12,12],
	"katze":["Katze entlaufen",60,12,15],
}
## Gibt es nur bei Ereignissen
const UNIQUE := [&"event_jacket",&"event_cap",&"event_sneakers"]
const LUCK := 0.09
const BET := 50
const LASTS := 170.0

var world: Node3D
## Nummer: {type, phase, x, z, ids, …}. Der Host schickt jede Änderung an alle.
var active := {}
var _next := 0
var _wait := 70.0
var _tick := 0.0
var _last := ""
var _cats := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "Events"


func reset_session() -> void:
	active.clear()
	_wait = 70.0
	_show_cats()


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,active)


func _share() -> void:
	_receive(active)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(active)


@rpc("authority","call_remote","reliable")
func _receive(list: Dictionary) -> void:
	for id in list:
		if not active.has(id) and not multiplayer.is_server():
			_hint(list[id])
	if not multiplayer.is_server():
		active = list.duplicate(true)
	_show_cats()


func _hint(event: Dictionary) -> void:
	var player := _me()
	if player and Vector2(event.x-player.global_position.x,event.z-player.global_position.z).length()<110.0:
		player.gear.notice("Ereignis in der Nähe: %s (★ auf der Karte)" % KINDS[event.type][0])


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


# ---------------------------------------------------------------- Entstehen (Host)

func _physics_process(delta: float) -> void:
	if not world.in_game or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	for id in active.keys():
		_advance(id)
	_wait -= 0.2
	if _wait>0.0 or active.size()>=2:
		return
	_wait = 6.0
	var crowd: Array = world.players.get_children().filter(func(player): return player.health>0 and absf(player.global_position.y)<9.0 and player.car_pose<0.03 \
		and world.crime.wanted(player.get_multiplayer_authority())==0 and not (world.heist and world.heist.controls(player)))
	if crowd.is_empty():
		return
	var kinds: Array = KINDS.keys().filter(func(kind): return kind!=_last)
	if start(kinds.pick_random(),crowd.pick_random().global_position)>0:
		_wait = randf_range(110.0,230.0)


## Ereignis in der Nähe beginnen lassen (auch /ereignis). Liefert die Nummer oder 0.
func start(type: String, near: Vector3) -> int:
	if world.alleys._grid.is_empty():
		world.alleys._index()
	var spot := _place(near,34.0,72.0,3.0)
	if spot.is_empty():
		return 0
	var at := Vector3(float(spot[0]),0,float(spot[1]))
	var goal := []
	if type in ["wettlauf","katze"]:
		goal = _place(at,24.0 if type=="katze" else 55.0,48.0 if type=="katze" else 95.0,2.0)
		if goal.is_empty():
			return 0
	for id in world.alleys.scenes.keys():
		if world.alleys.scenes[id].at.distance_to(at)<14.0:
			world.alleys.remove(id)
	_last = type
	_next += 1
	var scene: int = world.alleys.stage("ev_"+type,spot,true)
	var event := {"id":_next,"type":type,"phase":"start","x":at.x+sin(float(spot[2]))*1.2,"z":at.z+cos(float(spot[2]))*1.2,"scene":scene,"ids":world.alleys.scenes[scene].ids.duplicate(),
		"born":world.clock.seconds(),"since":world.clock.seconds(),"peer":0,"foe":0}
	for id in event.ids:
		world.extras.all[id].data.event = _next
	if not goal.is_empty():
		event.gx = float(goal[0])+sin(float(goal[2]))*1.1
		event.gz = float(goal[1])+cos(float(goal[2]))*1.1
	if type=="haendler":
		var rare: bool = randf()<0.35
		event.item = UNIQUE.pick_random() if rare else [&"heavy_vest",&"first_aid",&"lockpick",&"gold_watch",&"smoke_grenade",&"grenade"].pick_random()
		event.price = 480 if rare else {&"heavy_vest":420,&"first_aid":60,&"lockpick":35,&"gold_watch":150}.get(event.item,110)
	elif type=="geldsack":
		for i in 5:
			var way := Vector2.from_angle(TAU*i/5.0+randf())*randf_range(0.5,1.7)
			world.field_site.spawn_collectible(&"cash_bundle",1,{},Vector3(event.x+way.x,0.5,event.z+way.y))
	active[_next] = event
	_hint(event)
	_share()
	return _next


func _place(near: Vector3, closest: float, farthest: float, room: float) -> Array:
	var cell := Vector2i(floori(near.x/32.0),floori(near.z/32.0))
	var list := []
	var reach := ceili(farthest/32.0)
	for x in range(-reach,reach+1):
		for y in range(-reach,reach+1):
			for spot in world.alleys._grid.get(cell+Vector2i(x,y),[]):
				var gap := Vector2(float(spot[0])-near.x,float(spot[1])-near.z).length()
				if gap>=closest and gap<=farthest and float(spot[3])>=room:
					list.append(spot)
	return list.pick_random() if not list.is_empty() else []


# ---------------------------------------------------------------- Ablauf (Host)

func _one(event: Dictionary, index: int) -> Dictionary:
	for id in event.ids:
		var record: Dictionary = world.extras.all.get(id,{})
		if not record.is_empty() and int(record.data.index)==index and is_instance_valid(record.actor):
			return record
	return {}


static func _down(record: Dictionary) -> bool:
	return record.is_empty() or record.actor.health<=0 or record.actor.ko!=0


func _say(record: Dictionary, key: String) -> void:
	if not _down(record) and record.data.role.get("says",{}).has(key) and not record.data.role.says[key].is_empty():
		world.extras.say(record,record.data.role.says[key].pick_random(),4.5)


func _phase(event: Dictionary, next: String) -> void:
	event.phase = next
	event.since = world.clock.seconds()
	_share()


func _advance(id: int) -> void:
	var event: Dictionary = active[id]
	var now: float = world.clock.seconds()
	var at := Vector3(event.x,0,event.z)
	if event.phase=="over":
		if now-float(event.since)>9.0:
			_close(id)
		return
	var witness: CharacterBody3D = world.extras.nearest_player(at,130.0)
	if not witness or now-float(event.born)>LASTS and event.phase=="start":
		_close(id)
		return
	var first := _one(event,0)
	var second := _one(event,1)
	var hero: int = int(event.peer) if int(event.peer)>0 else witness.get_multiplayer_authority()
	match event.type:
		"ueberfall":
			if _down(second):
				_finish(id,0,false)
			elif _down(first):
				_finish(id,int(first.actor.last_attacker) if not first.is_empty() and int(first.actor.last_attacker)>0 else hero,true)
			elif event.phase=="run" and now-float(event.since)>7.0:
				_finish(id,hero,true)
			elif event.phase=="start":
				var close: CharacterBody3D = world.extras.nearest_player(first.actor.global_position,7.0)
				if close and close.car_pose<0.03:
					event.foe = close.get_multiplayer_authority()
					event.peer = event.foe
					_say(first,"waffe" if world.characters.armed(close) else "weg")
					_phase(event,"run" if world.characters.armed(close) else "fight")
			elif event.phase=="fight":
				var foe := world.players.get_node_or_null(str(event.foe)) as CharacterBody3D
				if not foe or foe.health<=0 or foe.global_position.distance_to(first.actor.global_position)>26.0:
					_phase(event,"run")
				elif world.characters.armed(foe):
					_say(first,"waffe")
					_phase(event,"run")
		"handtasche":
			if _down(first) or first.actor.health<100:
				_say(first,"erwischt")
				if not first.is_empty() and first.actor.health>0:
					first.data.erase("event")
					first.data.phase = "gone"
				_finish(id,int(first.actor.last_attacker) if not first.is_empty() and int(first.actor.last_attacker)>0 else hero,true)
			elif event.phase=="start":
				if world.extras.nearest_player(first.actor.global_position,24.0):
					world.extras.mark(first.id,Color("#ff8a2e"))
					_phase(event,"run")
			elif now-float(event.since)>45.0 or not world.extras.nearest_player(first.actor.global_position,95.0):
				_say(second,"schade")
				world.extras.remove(first.id)
				_finish(id,0,false)
		"schlaegerei":
			if _down(first) or _down(second):
				_finish(id,hero,not (first.is_empty() or second.is_empty()) and first.actor.health>0 and second.actor.health>0)
		"wettlauf":
			if _down(first):
				_finish(id,0,false)
			elif event.phase=="race":
				var goal := Vector2(event.gx,event.gz)
				var runner := world.players.get_node_or_null(str(event.peer)) as CharacterBody3D
				if not runner or runner.car_pose>0.03 or now-float(event.since)>70.0:
					_say(first,"sieg")
					_finish(id,0,false)
				elif Vector2(runner.global_position.x,runner.global_position.z).distance_to(goal)<3.2:
					_say(first,"pleite")
					world.market.reward(int(event.peer),BET*2,0,"Wette gewonnen")
					_finish(id,int(event.peer),true)
				elif Vector2(first.actor.global_position.x,first.actor.global_position.z).distance_to(goal)<2.0:
					_say(first,"sieg")
					_finish(id,0,false)
		"katze":
			if _down(first):
				_finish(id,0,false)
			elif event.phase=="carry":
				var carrier := world.players.get_node_or_null(str(event.peer)) as CharacterBody3D
				if carrier and carrier.global_position.distance_to(first.actor.global_position)<3.6:
					_finish(id,int(event.peer),true)
			elif not event.get("asked",false) and world.extras.nearest_player(first.actor.global_position,6.0):
				event.asked = true
				_say(first,"bitte")
		"geldsack":
			if event.phase=="start" and world.extras.nearest_player(at,5.0):
				_finish(id,world.extras.nearest_player(at,5.0).get_multiplayer_authority(),true)
		"verletzt","haendler":
			if _down(first):
				_finish(id,0,false)


func _finish(id: int, peer: int, good: bool) -> void:
	var event: Dictionary = active[id]
	if good and peer>0:
		var kind: Array = KINDS[event.type]
		if int(kind[1])>0 or int(kind[2])>0:
			world.market.reward(peer,int(kind[1])+(randi_range(0,4)*10 if int(kind[1])>0 else 0),int(kind[2]),kind[0])
		world.world_xp.gain(int(kind[3]),kind[0])
		for index in 2:
			_say(_one(event,index),"danke")
			_say(_one(event,index),"schluss")
		if event.type not in ["geldsack","haendler"] and randf()<LUCK:
			var hero := world.players.get_node_or_null(str(peer)) as Node3D
			if hero:
				world.field_site.spawn_collectible(UNIQUE.pick_random(),1,{},hero.global_position-hero.global_basis.z*0.9)
				world.quests._tell(peer,"Dazu gibt es etwas, das kein Laden hat!")
	event.good = good
	_phase(event,"over")


func _close(id: int) -> void:
	var event: Dictionary = active.get(id,{})
	active.erase(id)
	var scene: Dictionary = world.alleys.scenes.get(event.get("scene",0),{})
	if not scene.is_empty():
		# Die Leute bleiben noch, bis niemand mehr in der Nähe ist.
		scene.held = false
		for one in scene.ids:
			var record: Dictionary = world.extras.all.get(one,{})
			if not record.is_empty():
				record.data.erase("event")
				if record.data.phase=="calm" and event.type not in ["verletzt"]:
					record.data.phase = "gone"
	_share()


# ---------------------------------------------------------------- Was die Beteiligten tun (county_alleys.gd fragt)

func drive(record: Dictionary, delta: float) -> bool:
	var event: Dictionary = active.get(int(record.data.get("event",0)),{})
	if event.is_empty():
		return false
	var actor: Node3D = record.actor
	var index := int(record.data.index)
	var now: float = world.clock.seconds()
	var other := _one(event,1-index)
	if not _down(other):
		actor.response_look = other.actor.global_position+Vector3.UP*1.3
	match event.type:
		"ueberfall":
			if index==1:
				actor.response_look = Vector3.INF if event.phase=="over" else actor.response_look
				if event.phase=="over" and event.get("good",false):
					var hero := world.players.get_node_or_null(str(event.peer)) as Node3D
					if hero and actor.global_position.distance_to(hero.global_position)>2.6:
						world.extras.go(record,delta,hero.global_position-Vector3.UP*0.85,2.4,"Bedankt sich")
						return true
				world.extras.stand(record,delta,"Hat Angst" if event.phase!="over" else "Atmet auf",false,event.phase=="start")
				return true
			if event.phase=="fight":
				var foe := world.players.get_node_or_null(str(event.foe)) as CharacterBody3D
				if not foe:
					return false
				var foot: Vector3 = foe.global_position-Vector3.UP*0.85
				actor.response_look = foe.global_position
				if actor.global_position.distance_to(foot)<1.45:
					record.data.next = record.data.get("next",0.0)
					world.characters._hit(record,foe,7,1.2)
					world.extras.stand(record,delta,"Kämpft")
				else:
					world.extras.go(record,delta,foot,4.2,"Kämpft")
				return true
			if event.phase in ["run","over"]:
				actor.response_look = Vector3.INF
				world.extras.run_from(record,delta,Vector3(event.x,0,event.z),5.6,"Flieht")
				return true
			world.extras.stand(record,delta,"Bedroht")
			return true
		"handtasche":
			if index==0 and event.phase=="run":
				actor.response_look = Vector3.INF
				var hunter: CharacterBody3D = world.extras.nearest_player(actor.global_position,40.0)
				world.extras.run_from(record,delta,hunter.global_position if hunter else Vector3(event.x,0,event.z),5.3,"Flieht mit der Handtasche")
				return true
			world.extras.stand(record,delta,"Ruft um Hilfe" if event.phase!="over" else "Wartet")
			return true
		"schlaegerei":
			if event.phase=="over" or _down(other):
				actor.response_look = Vector3.INF
				world.extras.stand(record,delta,"Beruhigt sich")
				return true
			if now>float(record.data.get("next",0.0)):
				record.data.next = now+randf_range(0.7,1.5)
				actor.strike = 0.30
				world.extras.flash(record,8)
				other.actor.reaction = 0.35
			world.extras.stand(record,delta,"Prügelt sich")
			return true
		"verletzt":
			actor.response_look = Vector3.INF
			if event.phase=="over" and event.get("good",false):
				world.extras.stand(record,delta,"Kann wieder stehen")
				return true
			record.label = "Verletzt am Boden"
			record.seated = false
			record.lying = true
			actor.pose(delta,Vector3.ZERO,record.label,true)
			return true
		"wettlauf":
			actor.response_look = Vector3.INF
			if event.phase=="race":
				world.extras.go(record,delta,world.population._ground(Vector2(event.gx,event.gz)),7.4 if now-float(event.since)>1.2 else 0.5,"Rennt")
				return true
	return false


# ---------------------------------------------------------------- Mitmachen (jeder Rechner fragt, der Host entscheidet)

## Was der Spieler hier tun kann: {id, text, sign} oder leer
func offer(player: CharacterBody3D) -> Dictionary:
	var here := player.global_position
	for event in active.values():
		if event.phase=="over":
			continue
		var at := Vector3(event.x,here.y,event.z)
		match event.type:
			"schlaegerei":
				if here.distance_to(at)<3.4:
					return {"id":event.id,"text":"Streit schlichten","sign":"hand"}
			"verletzt":
				if here.distance_to(at)<3.0:
					return {"id":event.id,"text":"Verband anlegen" if player.gear.inventory.count(&"bandage")>0 else "Krankenwagen rufen","sign":"hand"}
			"haendler":
				if here.distance_to(at)<3.0:
					return {"id":event.id,"text":"%s kaufen · $%d" % [_name_of(event.item),event.price],"sign":"note"}
			"wettlauf":
				if event.phase=="start" and here.distance_to(at)<3.2:
					return {"id":event.id,"text":"Wettlauf um $%d" % BET,"sign":"alert"}
			"katze":
				if event.phase=="start" and Vector2(event.gx-here.x,event.gz-here.z).length()<2.4:
					return {"id":event.id,"text":"Horst hochheben","sign":"hand"}
	return {}


static func _name_of(item: StringName) -> String:
	var wear: Dictionary = preload("res://outfit_catalog.gd").item(item)
	return str(wear.name) if not wear.is_empty() else str(preload("res://weapon_catalog.gd").item(item).get("name",item))


func act(player: CharacterBody3D) -> void:
	var what := offer(player)
	if what.is_empty():
		return
	var bandaged := false
	if active[what.id].type=="verletzt" and player.gear.inventory.count(&"bandage")>0:
		player.gear.inventory.remove(&"bandage",1)
		bandaged = true
	if multiplayer.is_server():
		_act(multiplayer.get_unique_id(),what.id,bandaged)
	else:
		_ask.rpc_id(1,what.id,bandaged)


@rpc("any_peer","call_remote","reliable")
func _ask(id: int, bandaged: bool) -> void:
	if multiplayer.is_server():
		_act(multiplayer.get_remote_sender_id(),id,bandaged)


func _act(peer: int, id: int, bandaged: bool) -> void:
	var event: Dictionary = active.get(id,{})
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if event.is_empty() or event.phase=="over" or not player:
		return
	var here := Vector2(player.global_position.x,player.global_position.z)
	var spot := Vector2(event.gx,event.gz) if event.type=="katze" else Vector2(event.x,event.z)
	if here.distance_to(spot)>5.5:
		return
	event.peer = peer
	match event.type:
		"schlaegerei":
			event.tries = int(event.get("tries",0))+1
			if randf()<0.3+0.25*int(event.tries):
				_finish(id,peer,true)
			else:
				var angry := _one(event,0)
				_say(angry,"klappe")
				if not _down(angry):
					angry.data.next = 0.0
					world.characters._hit(angry,player,6,0.6)
		"verletzt":
			_say(_one(event,0),"danke" if bandaged else "anruf")
			_finish(id,peer,bandaged)
			if not bandaged:
				world.market.reward(peer,0,5,"Krankenwagen gerufen")
				world.world_xp.gain(5,"Krankenwagen gerufen")
		"haendler":
			if not world.market.pay(peer,int(event.price)):
				world.quests._tell(peer,"Dafür fehlt dir das Geld.")
				return
			world.field_site.spawn_collectible(event.item,1,{},player.global_position-player.global_basis.z*0.7)
			_say(_one(event,0),"kauf")
			_finish(id,peer,true)
		"wettlauf":
			if event.phase!="start":
				return
			if not world.market.pay(peer,BET):
				world.quests._tell(peer,"Du hast keine $%d zum Setzen." % BET)
				return
			_say(_one(event,0),"los")
			_lead(peer,Vector2(event.gx,event.gz))
			_phase(event,"race")
		"katze":
			if event.phase!="start":
				return
			_lead(peer,Vector2(event.x,event.z))
			world.quests._tell(peer,"Horst ist auf deinem Arm. Bring ihn zurück!")
			_phase(event,"carry")


func _lead(peer: int, goal: Vector2) -> void:
	if peer==multiplayer.get_unique_id():
		_guide(goal)
	elif peer in multiplayer.get_peers():
		_guide.rpc_id(peer,goal)


@rpc("authority","call_remote","reliable")
func _guide(goal: Vector2) -> void:
	world.waypoints.place(goal,true)


# ---------------------------------------------------------------- Katze

func _show_cats() -> void:
	for id in _cats.keys():
		if not active.has(id) or active[id].phase!="start":
			if is_instance_valid(_cats[id]):
				_cats[id].queue_free()
			_cats.erase(id)
	for event in active.values():
		if event.type!="katze" or event.phase!="start" or _cats.has(event.id):
			continue
		var cat := Node3D.new()
		add_child(cat)
		cat.global_position = world.population._ground(Vector2(event.gx,event.gz))
		for part in Dressing.parts(Dressing.CAT,event.id):
			if part[1].x>0.17 and part[1].z>0.17 and part[0].y<0.1:
				continue
			var box: MeshInstance3D = preload("res://prop_mesh.gd").box(cat,part[1],part[0]-Vector3(0,0,0.55),StandardMaterial3D.new())
			box.rotation = part[3]
			(box.material_override if box.material_override else box.mesh.surface_get_material(0)).albedo_color = part[2].linear_to_srgb()
		_cats[event.id] = cat
