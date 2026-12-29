extends Node
## Die Polizei selbst rufen (Handy, Kontakte): Eine Streife kommt und nimmt einen Dieb, Mörder oder anderen Täter mit,
## egal ob er tot, bewusstlos oder festgenommen ist. Dafür gibt es mehr Geld, als wenn ihn jemand anders meldet. Am
## meisten zahlt das Revier, wenn man ihn selbst hinbringt.

const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
const VALUE := {&"thief":80,&"psycho":400,&"crooked":250,&"gang":50,&"crook":60}
const NAMES := {&"thief":"Dieb",&"psycho":"Mörder",&"crooked":"Korrupter Polizist",&"gang":"Bandenmitglied",&"crook":"Täter"}
## Mehrfaches des Grundbetrags: selbst gerufen, selbst zum Revier gebracht.
const CALLED := 1.5
const BROUGHT := 2.0
const REACH := 40.0
const DOOR := 9.0
const PATIENCE := 150.0
const PAUSE := 45.0

var world: Node3D
## Nur Host: {body, peer, until, freed, sent}
var _pickups: Array[Dictionary] = []
var _ready_at := {}
var _tick := 0.0
var _look := 0.0
## Eigener Bildschirm: letzte Auskunft des Hosts.
var _near := ""
var _worth := 0
var _carried := &""


func setup(owner: Node3D) -> void:
	world = owner


func reset_session() -> void:
	_pickups.clear()
	_ready_at.clear()
	_near = ""
	_carried = &""


## Für die Zeile im Handy.
func state() -> Dictionary:
	var peer := multiplayer.get_unique_id()
	if world.crime.wanted(peer)>0:
		return {"text":"Solange du gesucht wirst, keine gute Idee","blocked":true}
	if _near!="":
		return {"text":"%s in der Nähe abholen lassen · +$%d" % [_near,_worth],"blocked":false}
	return {"text":"Eine Streife rufen. Täter in der Nähe nimmt sie mit.","blocked":false}


# ---------------------------------------------------------------- Anrufen

func request_call() -> void:
	if multiplayer.is_server():
		_call(multiplayer.get_unique_id())
	else:
		_ask_call.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_call() -> void:
	if multiplayer.is_server():
		_call(multiplayer.get_remote_sender_id())


func _call(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0:
		return
	if world.crime.wanted(peer)>0 or world.population.hunted_near(player.global_position,120.0)>0:
		_answer(peer,"Polizei: „Wir haben hier gerade eine Fahndung.“")
		return
	var found := culprit(player.global_position)
	var now: float = world.clock.seconds()
	if found.is_empty():
		if now<float(_ready_at.get(peer,-1.0)):
			_answer(peer,"Polizei: „Es ist schon jemand unterwegs.“")
			return
		_ready_at[peer] = now+PAUSE
		_send(player.global_position-Vector3.UP*0.8)
		_answer(peer,"Polizei: „Wir schicken eine Streife vorbei.“")
		return
	var at: Vector3
	if found.has("actor"):
		var entry: Dictionary = found.entry
		if entry.has("tip"):
			_answer(peer,"Polizei: „Es ist schon jemand unterwegs.“")
			return
		entry.tip = peer
		entry.called = now
		entry.until = maxf(float(entry.until),now+PATIENCE)
		at = found.actor.global_position
	else:
		if _pickups.any(func(job): return job.body==found.body):
			_answer(peer,"Polizei: „Es ist schon jemand unterwegs.“")
			return
		at = world.bodies.place(found.body)
		_pickups.append({"body":found.body,"kind":found.kind,"peer":peer,"until":now+PATIENCE,"freed":0.0,"next":now+45.0})
		world.bodies.quiet[found.body] = true
		_forget_scene(found.body)
	_send(at)
	_answer(peer,"Polizei: „%s? Lassen Sie ihn liegen, wir holen ihn ab.“" % NAMES.get(found.kind,"Täter"))


func _send(at: Vector3) -> void:
	var station: Node3D = world.population._nearest(world.population._destinations.police,at)
	if station:
		world.population._dispatch_unit(station,at,world.clock.seconds()+2.0,"police",0)


## Für den gemeldeten Täter sucht niemand mehr seinen Mörder.
func _forget_scene(body: String) -> void:
	for place in world.gore._scenes.duplicate():
		if place.body==body:
			world.gore._drop_scene(place.id,false)


## Nächster Täter: bewusstlos, festgenommen oder tot. Getragene und versteckte zählen nicht.
func culprit(at: Vector3) -> Dictionary:
	var best := {}
	var nearest := REACH
	for entry: Dictionary in world.knockout.fallen:
		if not is_instance_valid(entry.actor) or entry.actor.health<=0 or entry.actor.ko==0:
			continue
		var kind: StringName = world.knockout.culprit_kind(entry.actor)
		var gap: float = entry.actor.global_position.distance_to(at)
		if kind!=&"" and gap<nearest:
			nearest = gap
			best = {"actor":entry.actor,"entry":entry,"kind":kind}
	for body: String in world.bodies.culprits:
		var data: Dictionary = world.bodies._bodies.get(body,{})
		if data.is_empty() or data.carrier!=0 or data.get("store","")!="" or not is_instance_valid(data.corpse):
			continue
		var gap: float = world.bodies.place(body).distance_to(at)
		if gap<nearest:
			nearest = gap
			best = {"body":body,"kind":world.bodies.culprits[body]}
	return best


func worth(kind: StringName, factor: float) -> int:
	return roundi(int(VALUE.get(kind,60))*factor)


func reward(peer: int, kind: StringName, factor: float) -> void:
	if peer>0 and world.players.has_node(str(peer)):
		world.market.reward(peer,worth(kind,factor),20,"%s %s" % [NAMES.get(kind,"Täter"),"abgeliefert" if factor==BROUGHT else "abgeholt"])


func _answer(peer: int, text: String) -> void:
	if peer==multiplayer.get_unique_id():
		_hear(text)
	else:
		_hear.rpc_id(peer,text)


@rpc("authority","call_remote","reliable")
func _hear(text: String) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gear.notice(text)
		Sounds.play_at(world,&"latch",player.global_position,8.0,-8.0,1.6)


# ---------------------------------------------------------------- Selbst hinbringen

func _station_near(at: Vector3) -> bool:
	for station: Node3D in world.population._destinations.police:
		if world.population._entrance(station).distance_to(at-Vector3.UP*0.8)<DOOR or station.has_method("contains") and station.contains(at):
			return true
	return false


## Text für die Aktion, wenn man einen Täter trägt und am Revier steht.
func station_offer(player: Node3D) -> String:
	if _carried==&"" or world.crime.wanted(multiplayer.get_unique_id())>0 or not _station_near(player.global_position):
		return ""
	return "%s dem Revier übergeben · +$%d" % [NAMES.get(_carried,"Täter"),worth(_carried,BROUGHT)]


func request_hand_over() -> void:
	if multiplayer.is_server():
		_hand_over(multiplayer.get_unique_id())
	else:
		_ask_hand_over.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_hand_over() -> void:
	if multiplayer.is_server():
		_hand_over(multiplayer.get_remote_sender_id())


func _hand_over(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var id: String = world.bodies.carried_by(peer)
	if not player or player.health<=0 or not world.bodies.culprits.has(id) or world.crime.wanted(peer)>0 or not _station_near(player.global_position):
		return
	var kind: StringName = world.bodies.culprits[id]
	_forget_scene(id)
	_drop_pickup(id)
	world.bodies._erase(id)
	reward(peer,kind,BROUGHT)


func _drop_pickup(id: String) -> void:
	for i in range(_pickups.size()-1,-1,-1):
		if _pickups[i].body==id:
			_pickups.remove_at(i)


# ---------------------------------------------------------------- Laufend

func _physics_process(delta: float) -> void:
	if not world or not world.in_game or not multiplayer.is_server():
		return
	_look -= delta
	if _look<=0.0:
		_look = 1.0
		for player in world.players.get_children():
			_tell(player)
	_tick -= delta
	if _tick>0.0 or _pickups.is_empty():
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	for i in range(_pickups.size()-1,-1,-1):
		var job := _pickups[i]
		var data: Dictionary = world.bodies._bodies.get(job.body,{})
		if data.is_empty() or not is_instance_valid(data.corpse) or now>float(job.until):
			_pickups.remove_at(i)
			continue
		if data.carrier!=0 or data.get("store","")!="":
			job.freed = 0.0
			continue
		var at: Vector3 = world.bodies.place(job.body)
		if not _officer(at):
			job.freed = 0.0
			if now>float(job.next):
				# Die Streife ist nicht durchgekommen: noch eine.
				job.next = now+45.0
				_send(at)
		elif float(job.freed)<=0.0:
			job.freed = now+3.0
		elif now>float(job.freed):
			_pickups.remove_at(i)
			world.bodies._erase(job.body)
			reward(int(job.peer),job.kind,CALLED)


func _officer(at: Vector3) -> bool:
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body is Citizen and body.uniform and body.health>0 and body.ko==0 and body.visible and not is_instance_valid(body.seated_car) \
			and body.global_position.distance_squared_to(at)<8.0*8.0 and absf(body.global_position.y-at.y)<2.5 and body.defense_peer==0:
			return true
	return false


## Handy und Aktionen des Spielers wissen nur, was der Host sagt; gemeldet wird nur bei Änderung.
func _tell(player: Node3D) -> void:
	var peer: int = player.get_multiplayer_authority()
	var found := culprit(player.global_position)
	var near := str(NAMES.get(found.kind,"Täter")) if not found.is_empty() else ""
	var pay := worth(found.kind,CALLED) if not found.is_empty() else 0
	var held: StringName = world.bodies.culprits.get(world.bodies.carried_by(peer),&"")
	var told := [near,pay,held]
	if player.get_meta("tipoff",[])==told:
		return
	player.set_meta("tipoff",told)
	if peer==multiplayer.get_unique_id():
		_learn(near,pay,held)
	else:
		_learn.rpc_id(peer,near,pay,held)


@rpc("authority","call_remote","reliable")
func _learn(near: String, pay: int, held: StringName) -> void:
	_near = near
	_worth = pay
	_carried = held
