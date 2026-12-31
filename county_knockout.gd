extends Node
## Faustschläge töten nicht mehr: Der erste Treffer schlägt jeden k. o. (außer Bosse). Wer am Boden liegt, kann
## festgenommen, liegen gelassen oder umgebracht werden (noch ein Schlag oder Hinrichten). Findet ihn jemand, ruft er
## die Polizei: Unbeteiligte macht sie los, Diebe, Mörder und Bandenleute nimmt sie mit.

const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
const OUT := Vector2(38.0,55.0)
## Festgenommene wartet so lange auf die Polizei, danach löst sich das von selbst.
const PATIENCE := 240.0
const REACH := 2.1
const SIGHT := 20.0
const CRIMINALS := [&"thief",&"psycho",&"gang",&"crooked"]

var world: Node3D
## Nur Host: {actor, at, until, by, called, freed, caller, ring}
var fallen: Array = []
var _tick := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	Citizen.sprawl = sprawl


func reset_session() -> void:
	fallen.clear()


## Vom Host aufgerufen, wenn eine Faust jemanden getroffen hat.
func knock(actor: Citizen, peer: int) -> void:
	if not multiplayer.is_server() or actor.ko!=0 or actor.health<=0:
		return
	actor.ko = 1
	preload("res://county_cries.gd").give(actor,"schlag")
	actor.call_progress = -1.0
	actor.defense_peer = 0
	actor.panic_until = -1.0
	world.population.publish_actor(actor)
	fallen.append({"actor":actor,"until":world.clock.seconds()+randf_range(OUT.x,OUT.y),"by":peer,"called":0.0,"freed":0.0,"next":world.clock.seconds()+2.0})
	if actor.has_meta("gang"):
		world.gangs.knocked(actor,peer)


## Bewusstlose sind schlaffe Puppen. Erst beim Festnehmen (oder Hinrichten) liegt wieder die Figur da.
func sprawl(actor: Citizen, delta: float) -> bool:
	var brawl: Node = world.brawl
	if actor.ko!=1 or actor.health<=0 or actor.execution_pose.x>=0.0:
		if brawl._dolls.has(actor):
			_settle(actor)
		return false
	if not brawl._dolls.has(actor):
		if not is_instance_valid(actor.body) or not actor.body.visible or not actor.visible or actor.has_meta("sprawled"):
			return false
		actor.set_meta("sprawled",true)
		brawl.drop(actor,actor.knock.limit_length(3.5)*1.25+Vector3.UP*0.9)
	var doll: Variant = brawl._dolls.get(actor)
	if not is_instance_valid(doll) or not doll.torso():
		return false
	actor.set_meta("sprawled",true)
	actor.knock = Vector3.ZERO
	actor.reaction = 0.0
	actor.body.hide()
	actor.rotation.y = brawl.heading(doll)
	if multiplayer.is_server():
		if doll.is_physics_processing():
			brawl._put_down(actor,doll.torso().global_position)
	else:
		doll.torso().linear_velocity += (actor.global_position-doll.torso().global_position).slide(Vector3.UP)*minf(1.0,delta*4.0)
	if actor.nameplate.text!="Bewusstlos":
		actor.nameplate.text = "Bewusstlos"
	return true


func _settle(actor: Citizen) -> void:
	var doll: Variant = world.brawl._dolls.get(actor)
	if is_instance_valid(doll) and doll.torso():
		actor.rotation.y = world.brawl.heading(doll)
	world.brawl._lift(actor)
	if is_instance_valid(actor.body):
		actor.body.rotation.x = -PI/2.0
		actor.body.position.y = 0.17


# ---------------------------------------------------------------- Festgenommene wegtragen

## Festgenommener direkt vor dem Spieler.
func captive(player: CharacterBody3D) -> Citizen:
	var best: Citizen = null
	var gap := REACH
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body is Citizen and body.ko==2 and body.health>0 and body.visible and body.execution_pose.x<0.0:
			var there: float = body.global_position.distance_to(player.global_position-Vector3.UP*0.8)
			if there<gap:
				gap = there
				best = body
	return best


func request_carry(player: CharacterBody3D) -> void:
	var victim := captive(player)
	if not victim:
		return
	if multiplayer.is_server():
		_bundle(multiplayer.get_unique_id(),world.population.get_path_to(victim))
	else:
		_ask_carry.rpc_id(1,world.population.get_path_to(victim))


@rpc("any_peer","call_remote","reliable")
func _ask_carry(path: NodePath) -> void:
	if multiplayer.is_server():
		_bundle(multiplayer.get_remote_sender_id(),path)


## Aus dem Festgenommenen wird ein Bündel, das sich wie eine Leiche tragen und verstecken lässt. Er lebt noch:
## kein Blut, kein Tatort, kein Mord.
func _bundle(peer: int, path: NodePath) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var actor := world.population.get_node_or_null(path) as Citizen
	if not player or player.health<=0 or not actor or actor.ko!=2 or actor.health<=0 or actor.global_position.distance_to(player.global_position)>REACH+1.6 or world.bodies.carrying(peer):
		return
	var id: String = world.bodies.new_id(actor)
	_tie(path,id,peer)
	if not multiplayer.get_peers().is_empty():
		_tie.rpc(path,id,peer)
	for i in range(fallen.size()-1,-1,-1):
		if fallen[i].actor==actor:
			fallen.remove_at(i)
	world.population.newcomers.died(actor.global_position)
	world.security.watcher_down(actor)
	# Er ist aus dem Haus verschwunden, aber nicht tot: Zustand still umstellen.
	world.population._actor_states[path] = {"health":0,"reaction":0.0,"knock":Vector3.ZERO,"injured":-1.0}
	actor.health = 0
	world.bodies.grab(peer,id)


@rpc("authority","call_remote","reliable")
func _tie(path: NodePath, id: String, killer: int) -> void:
	var actor := world.population.get_node_or_null(path) as Citizen
	if not actor or not is_instance_valid(actor.body):
		return
	var bundle := preload("res://county_ragdoll.gd").new()
	world.population.add_child(bundle)
	bundle.add_to_group("county_corpses")
	bundle.build(actor.global_position,actor.rotation.y,Color("#537686"),Vector3.ZERO,Vector3.INF,actor.body)
	bundle.set_meta("alive",true)
	world.bodies.quiet[id] = true
	world.bodies.adopt(id,bundle,killer)
	# Beim Ablegen liegt wieder die Figur selbst da (lay_down), dafür Aussehen und Rolle merken.
	var identity: Dictionary = actor.profile.duplicate(true)
	identity["appearance"] = actor.appearance_choices()
	world.bodies._bodies[id]["person"] = {"profile":identity,"uniform":actor.uniform,"weapon":actor.duty_weapon,"health":maxi(1,actor.health),"culprit":culprit_kind(actor),"struck":int(actor.get_meta("struck_first",0))}
	actor.hide()
	actor.collision_layer = 0
	actor.nameplate.hide()
	if not multiplayer.is_server():
		actor.health = 0


## Der Festgenommene wurde abgelegt oder ist nach einem Wurf liegen geblieben (nur Host): Aus dem Bündel wird wieder die
## Figur. Sie liegt normal am Boden, man kann sie hinrichten, wieder aufheben oder der Polizei überlassen.
func lay_down(id: String, at: Vector3, yaw: float) -> bool:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	if not multiplayer.is_server() or not data.has("person") or data.carrier!=0 or data.get("store","")!="" or is_instance_valid(data.get("car")):
		return false
	var hit := (world as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.5,at-Vector3.UP*1.3,1))
	if hit.is_empty() or hit.normal.y<0.6:
		return false
	var population: Node3D = world.population
	population._cheat_npc_serial += 1
	var serial: int = population._cheat_npc_serial
	if not multiplayer.get_peers().is_empty():
		_lay.rpc(id,serial,hit.position,yaw)
	var by: int = data.killer
	_lay(id,serial,hit.position,yaw)
	world.bodies.culprits.erase(id)
	var actor: Citizen = population._cheat_npcs[serial]
	population.publish_actor(actor)
	fallen.append({"actor":actor,"until":world.clock.seconds()+PATIENCE,"by":by,"called":0.0,"freed":0.0,"next":world.clock.seconds()+2.0})
	return true


@rpc("authority","call_remote","reliable")
func _lay(id: String, serial: int, at: Vector3, yaw: float) -> void:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	var person: Dictionary = data.get("person",{})
	if person.is_empty() or world.population._cheat_npcs.has(serial):
		return
	world.bodies._remove(id)
	world.bodies.quiet.erase(id)
	var actor := Citizen.new()
	actor.name = "Captive_%d" % serial
	world.population.add_child(actor)
	actor.build(person.profile,person.uniform)
	actor.duty_weapon = person.weapon
	actor.global_position = at
	actor.rotation.y = yaw
	actor.health = person.health
	actor.ko = 2
	actor.always_detailed = true
	for key in ["stationary","driver"]:
		actor.set_meta(key,true)
	actor.set_meta("cheat_npc","civilian")
	if person.culprit!=&"":
		actor.set_meta("culprit",person.culprit)
	if person.struck>0:
		world.crime.struck_first(person.struck,actor)
	world.population._cheat_npcs[serial] = actor
	actor._detail_tick = 0.0
	actor._select_detail(0.0)
	if is_instance_valid(actor.body):
		# Fast schon unten: Das letzte Stück legt ihn pose_out() sanft hin.
		actor.body.rotation.x = -1.15
		actor.body.position = Vector3(0,0.34,0)
	actor.pose_out(0.0)
	actor.reset_physics_interpolation()


## Bewusstloser direkt vor dem Spieler, den man festnehmen kann.
func target(player: CharacterBody3D) -> Citizen:
	var best: Citizen = null
	var gap := REACH
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body is Citizen and body.ko==1 and body.health>0 and body.visible:
			var there: float = body.global_position.distance_to(player.global_position-Vector3.UP*0.8)
			if there<gap:
				gap = there
				best = body
	return best


func request(player: CharacterBody3D) -> void:
	var victim := target(player)
	if not victim:
		return
	if multiplayer.is_server():
		_arrest(multiplayer.get_unique_id(),world.population.get_path_to(victim))
	else:
		_ask.rpc_id(1,world.population.get_path_to(victim))


@rpc("any_peer","call_remote","reliable")
func _ask(path: NodePath) -> void:
	if multiplayer.is_server():
		_arrest(multiplayer.get_remote_sender_id(),path)


func _arrest(peer: int, path: NodePath) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var actor := world.population.get_node_or_null(path) as Citizen
	if not player or player.health<=0 or not actor or actor.ko!=1 or actor.health<=0 or actor.global_position.distance_to(player.global_position)>REACH+1.4:
		return
	actor.ko = 2
	world.population.publish_actor(actor)
	for entry in fallen:
		if entry.actor==actor:
			entry.until = world.clock.seconds()+PATIENCE
			entry.by = peer
	if actor.has_meta("gang"):
		# Verhaftet zählt wie ausgeschaltet.
		world.gangs.arrested(actor,peer)
	_click(actor.global_position)
	if not multiplayer.get_peers().is_empty():
		_click.rpc(actor.global_position)


@rpc("authority","call_remote","unreliable")
func _click(at: Vector3) -> void:
	Sounds.play_at(world,&"latch",at+Vector3.UP*0.4,14.0,0.0,1.25)


func _physics_process(delta: float) -> void:
	if world and world.brawl:
		for actor in world.brawl._dolls.keys():
			if is_instance_valid(actor) and actor.ko==0 and actor.health>0 and not world.brawl.holds(actor) and actor.has_meta("sprawled"):
				# Aufgewacht: rappelt sich vom Boden hoch.
				_settle(actor)
				actor.body.rotation.x = 0.0
				actor.body.position.y = 0.84
				actor.low = 1.0
				actor.remove_meta("sprawled")
	if fallen.is_empty() or not world.in_game or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	for i in range(fallen.size()-1,-1,-1):
		var entry: Dictionary = fallen[i]
		var actor: Variant = entry.actor
		if not is_instance_valid(actor) or actor.health<=0 or actor.ko==0:
			fallen.remove_at(i)
			continue
		if _handled(entry,actor,now):
			fallen.remove_at(i)


## Art des Täters oder &"".
func culprit_kind(actor: Node) -> StringName:
	if actor.has_meta("culprit"):
		return actor.get_meta("culprit")
	var record: Dictionary = world.extras.record_of(actor)
	if record.is_empty():
		return &""
	return record.kind if record.kind in CRIMINALS else &"crook" if record.data.get("role",{}).get("criminal",false) else &""


func _criminal(actor: Citizen) -> bool:
	if actor.has_meta("culprit"):
		return true
	var record: Dictionary = world.extras.record_of(actor)
	return not record.is_empty() and (record.kind in CRIMINALS or record.data.get("role",{}).get("criminal",false))


## true, wenn die Sache erledigt ist.
func _handled(entry: Dictionary, actor: Citizen, now: float) -> bool:
	if actor.execution_pose.x>=0.0:
		return false
	var officer := _officer_near(actor)
	if officer:
		if float(entry.freed)<=0.0:
			entry.freed = now+3.0
		elif now>float(entry.freed):
			_resolve(entry,actor)
			return true
	else:
		entry.freed = 0.0
	if now>float(entry.until):
		if actor.ko==2 and _criminal(actor):
			if world.extras.nearest_player(actor.global_position,45.0):
				return false
			_take_away(actor)
			return true
		_wake(entry,actor,true)
		return true
	if float(entry.called)<=0.0 and now>float(entry.next):
		entry.next = now+1.5
		var witness := _witness(actor)
		if witness:
			entry.called = now
			entry.caller = witness
			entry.ring = now+3.0
	elif is_instance_valid(entry.get("caller")):
		var caller: Citizen = entry.caller
		if caller.health<=0 or caller.ko!=0 or world.security.is_subdued(caller) or caller.panic_until>=0.0 or caller.no_phone() or world.brawl.engaged(caller):
			# Anruf verhindert: Vielleicht findet ihn noch jemand.
			caller.call_progress = -1.0
			entry.called = 0.0
			entry.next = now+6.0
			entry.erase("caller")
		elif now<float(entry.ring):
			caller.response_look = actor.global_position
			caller.call_progress = clampf(1.0-(float(entry.ring)-now)/3.0,0.0,1.0)
		else:
			caller.call_progress = -1.0
			caller.response_look = Vector3.INF
			entry.erase("caller")
			entry.until = maxf(float(entry.until),now+(PATIENCE if actor.ko==2 else 30.0))
			world.population._report_incident(actor.global_position,0,false)
	elif float(entry.called)>0.0 and now-float(entry.called)>90.0:
		entry.called = 0.0
	return false


func _officer_near(actor: Citizen) -> Citizen:
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body is Citizen and body!=actor and body.uniform and body.health>0 and body.ko==0 and body.visible and not is_instance_valid(body.seated_car) \
			and body.global_position.distance_squared_to(actor.global_position)<7.0*7.0 and absf(body.global_position.y-actor.global_position.y)<2.0 and body.defense_peer==0:
			return body
	return null


func _witness(actor: Citizen) -> Citizen:
	var chest := actor.global_position+Vector3.UP*0.5
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body is Citizen and body!=actor and not body.uniform and body.health>0 and body.ko==0 and body.visible and not is_instance_valid(body.seated_car) and not body.resting \
			and body.reports_to_police() and body.call_progress<0.0 and body.panic_until<0.0 and not body.has_meta("cashier") and not world.security.is_subdued(body) \
			and body.global_position.distance_squared_to(chest)<SIGHT*SIGHT and not world.extras.record_of(body).get("kind",&"") in CRIMINALS and world.population._can_see(body,chest):
			return body
	return null


## Die Polizei ist da.
func _resolve(entry: Dictionary, actor: Citizen) -> void:
	if _criminal(actor):
		var kind: StringName = culprit_kind(actor)
		if kind==&"thief" and not actor.has_meta("culprit"):
			world.characters._give_back(world.extras.record_of(actor))
		if entry.has("tip"):
			world.tipoff.reward(int(entry.tip),kind,world.tipoff.CALLED)
		elif kind!=&"gang" and int(entry.by)>0 and world.players.has_node(str(entry.by)):
			world.market.reward(int(entry.by),int(world.tipoff.VALUE.get(kind,60)),20,{&"thief":"Dieb festgenommen",&"psycho":"Mörder gefasst",&"crooked":"Korrupten Polizisten überführt"}.get(kind,"Festnahme"))
		_take_away(actor)
		return
	_wake(entry,actor,false)


func _take_away(actor: Citizen) -> void:
	if actor.has_meta("extra"):
		world.extras.remove(int(actor.get_meta("extra")))
		return
	var npcs: Dictionary = world.population._cheat_npcs
	var serial: Variant = npcs.find_key(actor)
	if serial!=null:
		world.population._remove_cheat_npc(serial)
		if not multiplayer.get_peers().is_empty():
			world.population._remove_cheat_npc.rpc(serial)


func _wake(entry: Dictionary, actor: Citizen, scared: bool) -> void:
	actor.ko = 0
	actor.health = maxi(actor.health,70)
	world.population.publish_actor(actor)
	if actor.has_meta("gang"):
		world.gangs._provoke(int(actor.get_meta("gang")),int(entry.by))
	elif scared and not actor.uniform and actor.reports_to_police():
		scare(actor,int(entry.by))


## Rennt vor dem Spieler weg.
func scare(actor: Citizen, peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var now: float = world.clock.seconds()
	actor.panic_until = now+12.0
	actor.panic_since = now
	actor.panic_peer = peer
	actor.panic_at = player.global_position if player else actor.global_position
	actor.panic_saw = false
	actor.panic_goal = Vector3.INF
	actor.panic_check = INF
	actor.navigation.clear()
