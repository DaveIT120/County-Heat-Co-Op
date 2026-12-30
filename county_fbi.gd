extends Node3D
## Der Schatten: ein FBI-Mann ganz in Schwarz mit Nachtsichtgerät. Er steht auf keiner Karte, kommt fast immer durch
## die Lüftung und kann schon bei einem Stern auftauchen, dann aber selten. Kommt er heran, springt er einen mit
## beiden Füßen um, prügelt auf den Liegenden ein und zwingt ihn danach in den Faustkampf. Kommt er nicht heran,
## schießt er mit Schalldämpfer.

const Plan := preload("res://vent_plan.gd")
const Sounds := preload("res://field_audio.gd")
const KIND := &"fbi_ghost"
## Chance je Prüfung (alle CHECK Sekunden) nach Sternen.
const CHANCE := [0.0,0.022,0.045,0.09,0.16,0.26]
const CHECK := 15.0
const HEALTH := 150
const RUN := 5.7
const CREEP := 1.75
const KICK_TIME := 0.46
const KICK_FROM := 4.3
const LINES := ["Zielperson gefunden.","Kein Funk. Kein Zeuge.","Steh auf. Wir sind nicht fertig.","Du hast mich nicht kommen hören."]

var world: Node3D
var _wait := CHECK
## Sprünge, die gerade zu sehen sind: {actor, t, from, to}
var _leaps: Array[Dictionary] = []


func setup(owner: Node3D) -> void:
	world = owner
	name = "Fbi"
	process_priority = 5
	world.extras.brains[KIND] = _think
	world.extras.deaths[KIND] = _dead


func reset_session() -> void:
	_wait = CHECK
	_leaps.clear()


# ---------------------------------------------------------------- Auftauchen (Host)

func _physics_process(delta: float) -> void:
	_show_leaps(delta)
	if not world.in_game or not multiplayer.is_server():
		return
	_wait -= delta
	if _wait>0.0:
		return
	_wait = CHECK
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var stars := clampi(world.crime.wanted(peer),0,5)
		if player.health<=0 or stars==0 or world.crime.nonlethal(peer) or world.crime.hidden_in_bar(peer) or world.undercity.contains(player.global_position) or world.canals.contains(player.global_position) or world.secret.contains(player.global_position):
			continue
		if world.extras.of(KIND).size()>=(2 if stars==5 else 1) or world.heist and world.heist.controls(player):
			continue
		if randf()<float(CHANCE[stars]) and world.villains.rare_due(KIND):
			if not send(player).is_empty():
				world.villains.rare_came(KIND)
			_wait = 60.0


## Einen auf diesen Spieler ansetzen. Im Haus kommt er aus der Lüftung, draußen aus einer dunklen Ecke.
func send(player: CharacterBody3D) -> Dictionary:
	var here: Vector3 = world.vents.whereabouts(player)
	var site: Node3D = world.city.nearest_building(here,9.0)
	if site and Plan.has(site):
		var inside: bool = site.inside_footprint(here,0.2)
		var level: int = site.floor_for(here-Vector3.UP*0.6) if inside else 0
		var best := {}
		var gap := -1.0
		for grill in Plan.level(site,level).grills:
			if not inside and not grill.spot.outside:
				continue
			var there: Vector3 = (site.global_transform*Plan.pose(site,level,grill.spot)).origin
			if there.distance_to(here)>gap:
				gap = there.distance_to(here)
				best = grill
		if not best.is_empty():
			var record := spawn(world.vents.point(site,level,best.node),player)
			world.vents.admit(record,site,level,best.node)
			return record
	if world.vents.inside(player.global_position):
		return {}
	var flat := Vector2(here.x,here.z)
	for attempt in 14:
		var spot: Dictionary = world.characters.sidewalk(flat+Vector2.from_angle(randf()*TAU)*randf_range(28.0,46.0),1.0 if randf()<0.5 else -1.0)
		if spot.is_empty() or world.characters._blocked(spot.at) or spot.at.distance_to(here)<22.0 or spot.at.distance_to(here)>65.0:
			continue
		# Nicht vor den Augen erscheinen.
		var way: Vector3 = (spot.at-player.global_position).normalized()
		if attempt<10 and player.view_direction().dot(way)>0.45:
			continue
		return spawn(spot.at,player)
	return {}


func spawn(at: Vector3, player: CharacterBody3D) -> Dictionary:
	var record: Dictionary = world.extras.spawn(KIND,at,randf()*TAU,{"title":"FBI","name":"Unbekannt","police":true,"uniform":"ghost","sidearm":&"pistol","seed":randi(),"health":HEALTH,"voice":"bodyguard",
		"meta":{"ghost":true,"silenced":true,"no_outline":true}},{"peer":player.get_multiplayer_authority(),"kick":0.0,"shot":0.0,"seen":0.0,"beat":0.0})
	return record


# ---------------------------------------------------------------- Verhalten (Host)

func _think(record: Dictionary, delta: float) -> void:
	var actor: CharacterBody3D = record.actor
	var data: Dictionary = record.data
	var peer: int = data.peer
	var now: float = world.clock.seconds()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and (player.health<=0 or world.crime.wanted(peer)<=0):
		player = null
	if not player:
		# Auftrag erledigt oder Ziel verloren: Er verschwindet, sobald keiner hinsieht.
		if not data.has("gone"):
			data.gone = now+12.0
		if now>float(data.gone) or not world.extras.nearest_player(actor.global_position,30.0):
			world.extras.remove(record.id)
			return
	else:
		data.erase("gone")
	if world.vents.emerging(record,delta) or world.vents.hunt(record,delta,player,CREEP,0.85,17):
		return
	if not player:
		world.extras.run_from(record,delta,actor.global_position+actor.global_basis.z*-3.0,3.0,"")
		return
	if data.has("leap"):
		_fly(record,delta,player)
		return
	var gap: float = actor.global_position.distance_to(player.global_position-Vector3.UP*0.85)
	actor.armed = false
	if world.tumble.active(peer):
		_stomp(record,delta,player,gap,now)
		return
	if data.get("floored",false):
		# Er steht langsam auf: gleich mit den Fäusten weiter. In den Kampfmodus geht der Spieler nur selbst.
		data.floored = false
		if gap<4.5 and actor.lost_arms==0 and not world.brawl.fights.has(peer) and player.car_pose<0.03:
			world.brawl._begin(peer,world.get_path_to(actor),135.0,0.74,false,true)
			world.extras.say(record,LINES[2])
			data.kick = now+14.0
			return
	var target: Vector3 = world.vents.whereabouts(player)
	if _follow_inside(record,delta,player,target):
		return
	var seen: bool = world.extras.sees(actor,player,30.0,true)
	data.seen = float(data.seen)+delta if seen else 0.0
	if seen and now-float(data.get("told",-99.0))>4.0:
		data.told = now
		world.crime.evidence(peer,player.global_position,actor,true)
	var on_foot: bool = player.car_pose<0.03 and not is_instance_valid(player.vehicle) and player.transit_seat.x<0
	if seen and on_foot and actor.lost_arms==0 and gap<KICK_FROM and gap>1.0 and now>float(data.kick) and absf(player.global_position.y-0.85-actor.global_position.y)<0.9:
		_jump(record,player)
		return
	# Kein Herankommen: im Auto, zu weit weg, auf einem Dach oder schon einarmig.
	var stuck: bool = actor.nav_blocked>0.7 or absf(target.y-0.85-actor.global_position.y)>1.6 and gap<9.0
	if seen and float(data.seen)>0.7 and (not on_foot or stuck or actor.lost_arms!=0 or gap>15.0 or gap>5.0 and now<float(data.kick) and float(data.seen)>1.2) and actor.lost_arms!=6:
		actor.armed = true
		actor.response_look = player.global_position
		if now>float(data.shot):
			data.shot = now+randf_range(0.75,1.25)
			world.field_site.queue_police_shot(actor,player.global_position+Vector3.UP*0.2,player,world.field_site.occupied_car(peer),19)
		world.extras.stand(record,delta,"")
		return
	actor.response_look = player.global_position if seen else Vector3.INF
	if gap<1.5 and seen:
		# Zu nah für den Sprung: ein schneller Schlag, dann Abstand.
		if now>float(data.beat):
			data.beat = now+0.95
			_strike(record,player,8)
		world.extras.stand(record,delta,"")
		return
	var goal: Vector3 = target-Vector3.UP*0.85 if seen or world.crime.escape_left(peer)<0.0 else world.crime.last_position(peer)
	if not goal.is_finite():
		goal = target-Vector3.UP*0.85
	world.extras.go(record,delta,goal,RUN if gap>5.0 or now>float(data.kick) else 2.6,"")


## Ist das Ziel im Haus oder in der Lüftung, nimmt er fast immer selbst die Lüftung.
func _follow_inside(record: Dictionary, delta: float, player: CharacterBody3D, target: Vector3) -> bool:
	var data: Dictionary = record.data
	var actor: CharacterBody3D = record.actor
	if data.has("entry"):
		var entry: Dictionary = data.entry
		if not is_instance_valid(entry.site) or world.clock.seconds()>float(entry.until) and not data.has("climb"):
			data.erase("entry")
			data.vents_off = world.clock.seconds()+20.0
			return false
		if world.vents.climb_in(record,delta,entry,RUN):
			return true
		data.erase("entry")
		return true
	if world.clock.seconds()<float(data.get("vents_off",0.0)):
		return false
	var crawling: bool = world.vents.inside(player.global_position)
	var site: Node3D = world.city.nearest_building(target,0.3)
	if not site or not Plan.has(site) or not crawling and (not site.inside_footprint(target,-0.2) or world.extras.sees(actor,player,14.0,true)):
		return false
	if not crawling and (site.inside_footprint(actor.global_position,0.0) and site.floor_for(actor.global_position)==site.floor_for(target-Vector3.UP*0.6) or randf()>0.9):
		data.vents_off = world.clock.seconds()+8.0
		return false
	var entry: Dictionary = world.vents.entrance_near(site,actor.global_position)
	if entry.is_empty():
		data.vents_off = world.clock.seconds()+20.0
		return false
	entry.until = world.clock.seconds()+14.0
	data.entry = entry
	return true


func _strike(record: Dictionary, player: CharacterBody3D, damage: int) -> void:
	record.actor.strike = 0.30
	world.extras.flash(record,8)
	world.field_site.melee._feedback(player.get_multiplayer_authority(),damage,record.actor.global_position+Vector3.UP,&"fists_damage")
	Sounds.play_at(world,&"object_impact",player.global_position,18.0,-3.0,randf_range(0.85,1.0))


## Der Gegner liegt: hin und nachtreten.
func _stomp(record: Dictionary, delta: float, player: CharacterBody3D, gap: float, now: float) -> void:
	record.data.floored = true
	record.actor.response_look = player.global_position
	var flat: float = (player.global_position-record.actor.global_position).slide(Vector3.UP).length()
	if flat>1.3:
		world.extras.go(record,delta,player.global_position-Vector3.UP*0.2,6.6,"")
	if flat>1.75 or gap>2.6:
		return
	if now>float(record.data.beat):
		record.data.beat = now+0.85
		_strike(record,player,6)
	if flat<=1.3:
		world.extras.stand(record,delta,"")


# ---------------------------------------------------------------- Sprungtritt

func _jump(record: Dictionary, player: CharacterBody3D) -> void:
	var actor: CharacterBody3D = record.actor
	var from := actor.global_position
	var there: Vector3 = player.global_position+player.velocity*0.22-Vector3.UP*0.92
	there.y = from.y
	var way := (there-from).slide(Vector3.UP).normalized()
	record.data.leap = {"from":from,"to":there-way*0.55,"t":0.0,"way":way}
	record.data.kick = world.clock.seconds()+9.0
	_leap(world.population.get_path_to(actor),from,there-way*0.55)
	if not multiplayer.get_peers().is_empty():
		_leap.rpc(world.population.get_path_to(actor),from,there-way*0.55)


@rpc("authority","call_remote","reliable")
func _leap(path: NodePath, from: Vector3, to: Vector3) -> void:
	var actor := world.population.get_node_or_null(path) as CharacterBody3D
	if actor:
		_leaps.append({"actor":actor,"t":0.0,"from":from,"to":to})
		Sounds.play_effect(actor,&"cloth",-4.0,1.2)


func _fly(record: Dictionary, delta: float, player: CharacterBody3D) -> void:
	var leap: Dictionary = record.data.leap
	var actor: CharacterBody3D = record.actor
	leap.t += delta/KICK_TIME
	var share := clampf(leap.t,0.0,1.0)
	var next: Vector3 = (leap.from as Vector3).lerp(leap.to,share)
	actor.rotation.y = atan2(-leap.way.x,-leap.way.z)
	var hit := actor.move_and_collide(next-actor.global_position)
	if hit and share<0.9:
		leap.t = 1.0
	actor.keep_facing = true
	actor.pose(delta,Vector3.ZERO,"",false)
	actor.keep_facing = false
	if leap.t<1.0:
		return
	record.data.erase("leap")
	var peer := player.get_multiplayer_authority()
	var gap: float = (player.global_position-actor.global_position).slide(Vector3.UP).length()
	if gap>1.75 or absf(player.global_position.y-0.9-actor.global_position.y)>1.1 or player.car_pose>0.03:
		return
	if world.brawl.fights.has(peer):
		world.brawl._end(peer,"")
	Sounds.play_at(world,&"object_impact",player.global_position,26.0,1.0,0.8)
	var push: Vector3 = leap.way*11.5+Vector3.UP*3.2
	record.data.floored = true
	if peer==multiplayer.get_unique_id():
		_kicked(push)
	else:
		_kicked.rpc_id(peer,push)
	if randf()<0.5:
		world.extras.say(record,LINES[[0,1,3].pick_random()])


## Beim Getroffenen: Er fliegt als Ragdoll. Kracht er gegen Wand oder Möbel, tut das extra weh (county_tumble.gd).
@rpc("authority","call_remote","reliable")
func _kicked(push: Vector3) -> void:
	if world.tumble.knock(push,12):
		# Er bleibt etwas liegen, damit der Schatten nachtreten kann.
		world.tumble._live[multiplayer.get_unique_id()].least = 2.5


## Haltung im Flug, auf allen Rechnern: nach hinten gelehnt, beide Beine voraus.
func _show_leaps(delta: float) -> void:
	for i in range(_leaps.size()-1,-1,-1):
		var leap: Dictionary = _leaps[i]
		leap.t += delta/KICK_TIME
		var actor: CharacterBody3D = leap.actor if is_instance_valid(leap.actor) else null
		var body: Node3D = actor.body if actor and is_instance_valid(actor.body) else null
		var done: bool = leap.t>=1.35 or not actor or actor.health<=0
		if body:
			var lean: float = 0.0 if done else sin(PI*clampf(leap.t/1.35,0.0,1.0))
			body.rotation.x = lean*1.18
			body.position.y = 0.84+lean*0.42
			for side in 2:
				if lean>0.05:
					body._thighs[side].rotation = Vector3(0.62*lean,0,0)
					body._shins[side].rotation = Vector3(-0.10*lean,0,0)
		if done:
			_leaps.remove_at(i)


func _dead(_record: Dictionary, killer: int) -> void:
	_wait = maxf(_wait,90.0)
	if killer>0:
		world.market.reward(killer,400,60,"Schatten des FBI ausgeschaltet")
