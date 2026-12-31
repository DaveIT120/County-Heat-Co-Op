extends Node3D
## Verletzte und Hinrichtungen. Der Host entscheidet, wer wen hinrichtet und wann das Opfer stirbt; Ablauf,
## Haltung und Blut rechnet jeder Rechner aus der gemeinsamen Uhr. Solange niemand verletzt ist, passiert
## hier nichts.

const Citizen := preload("res://city_resident.gd")
const Quests := preload("res://county_quests.gd")
const Arms := preload("res://melee_arms.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Gore := preload("res://county_gore.gd")
const Sounds := preload("res://field_audio.gd")

## SLIT, CRACK und CLUB sind die lautlosen Morde von hinten mit Messer, Schlagring und Taschenlampe.
## SLIT sticht von vorn in den Hals, SLASH zieht die Klinge quer darüber; der Host wechselt ab.
## FINISH und STOMP treffen jemanden, der am Boden liegt: ein Schuss von oben oder Tritte.
## 6 ist in den Haltungen das Tragen einer Leiche, STOW das Hineinwerfen in einen Behälter (county_body_storage.gd).
enum { PISTOL, LONG, KNIFE, FISTS, BUTT, CHOKE, CARRY, SLIT, CRACK, CLUB, STOW, SLASH, FINISH, STOMP, SMASH, CLEAVE, BURN, SEAR, IMPALE, PIN, CRUSH, CHOP, GONG, PRONG, SHOCK, JOLT }
## Lautlos von hinten. SEAR brennt sich mit der Laseruhr in den Nacken, IMPALE stößt eine lange Klinge durch den Rücken.
const SILENT := [CHOKE,SLIT,CRACK,CLUB,SLASH,SEAR,IMPALE,JOLT]
## Opfer liegt am Boden. PIN ist der Schlag oder Stich mit der Nahkampfwaffe.
const GROUND := [FINISH,STOMP,PIN]
## Haltung aus swing(): SMASH stumpfe Waffen, CLEAVE lange Klingen, dazu Art der Schläge (county_brawl.gd CODE).
const SWINGS := {KNIFE:[1.0,1.0,1.0],FISTS:[1.0,1.0,1.0,1.0],SMASH:[0.6,0.8,0.4],CLEAVE:[0.8,0.4],PIN:[0.4,0.4],CRUSH:[0.4],CHOP:[0.4,0.8,0.4,0.8,0.4],GONG:[0.8,0.8,0.6],PRONG:[0.2,0.2],SHOCK:[1.0]}
## Wann der Viehtreiber Strom gibt
const SPARKS := {SHOCK:[0.62,2.05],JOLT:[0.86,1.55]}
## Wann der Laser brennt
const BEAMS := {BURN:[0.65,2.15],SEAR:[0.60,1.80]}
## Dauer, Todeszeitpunkt, Schläge davor, Abstand zum Opfer
const STYLES := [
	[2.10,1.30,[],0.98],
	[2.70,1.85,[0.58],1.12],
	[2.30,1.45,[0.45,0.85],0.80],
	[2.60,1.75,[0.42,0.80,1.18],0.82],
	[2.30,1.50,[0.50,1.00],0.90],
	[2.95,2.60,[],0.58],
	[1.0,1.0,[],0.5],
	[1.85,1.35,[],0.54],
	[2.00,1.35,[0.60],0.60],
	[1.70,1.00,[],0.70],
	[1.0,1.0,[],0.5],
	[2.05,1.30,[],0.54],
	[1.95,1.20,[],0.62],
	[2.75,2.05,[0.62,1.25],0.58],
	[2.60,1.80,[0.55,1.12],0.92],
	[2.40,1.50,[0.66],1.02],
	[2.75,2.10,[],0.80],
	[2.30,1.75,[],0.56],
	[2.10,1.10,[],0.70],
	[2.35,1.55,[0.68],0.60],
	[2.70,1.65,[],1.06],
	[2.75,2.00,[0.50,0.84,1.18,1.52],0.86],
	[2.50,1.70,[0.56,1.02],0.92],
	[2.70,1.85,[0.80],1.30],
	[2.70,2.05,[],1.02],
	[2.10,1.55,[],0.80],
]
const REACH := 2.3
const HEAL := 50
const STEALTH_HEAL := 25
## Unverwundbar ab dem Tastendruck bis so lange nach dem Ende.
const GRACE := 1.5
const STEALTH_REACH := 1.45
const OVERHEALTH := 150

var world: Node3D
var _injured: Array[Citizen] = []
var _active := {}
var _protected := {}
var _cam := Camera3D.new()
var _shot := {}
var _bars: CanvasLayer
var _behind: Citizen
var _behind_tick := 0
var _slashed := false


func setup(owner: Node3D) -> void:
	world = owner
	add_child(_cam)
	_cam.top_level = true
	_bars = CanvasLayer.new()
	_bars.layer = 2
	_bars.hide()
	add_child(_bars)
	for bottom in [false,true]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.89 if bottom else 0.0
		bar.anchor_bottom = 1.0 if bottom else 0.11
		_bars.add_child(bar)


func reset_session() -> void:
	for peer in _active.keys():
		_stop(peer)
	_active.clear()
	_protected.clear()
	_injured.clear()


func watch(actor: Citizen) -> void:
	if actor not in _injured:
		_injured.append(actor)
		world.gore.pool(actor.global_position-actor.global_basis.z*0.2,0.30,16.0)


static func seconds(style: int, share: float) -> float:
	return share*float(STYLES[style][0])


## Der Spieler steckt gerade in einer Hinrichtung.
func active(peer: int) -> bool:
	return _active.has(peer)


## Körper, um den herum die Hände in der Ich-Ansicht greifen.
func held_body(player: CharacterBody3D) -> Node3D:
	var job: Dictionary = _active.get(player.get_multiplayer_authority(),{})
	if job.is_empty() or not is_instance_valid(job.victim) or job.victim.health<=0 or int(job.style) in [PISTOL,LONG,BUTT]+GROUND:
		return null
	return job.victim.body if is_instance_valid(job.victim.body) else null


func protects(peer: int) -> bool:
	return _active.has(peer) or _protected.has(peer) and Time.get_ticks_msec()<int(_protected[peer])


## Für gear.activity_pose(): Ablauf 0 bis 1 und -20 minus Art.
func pose(peer: int) -> Vector2:
	if not _active.has(peer):
		return Vector2(-1,0)
	var job: Dictionary = _active[peer]
	return Vector2(clampf(_elapsed(job)/float(STYLES[job.style][0]),0.0,1.0),-20.0-float(job.style))


func aims(peer: int) -> bool:
	return _active.has(peer) and int(_active[peer].style) in [PISTOL,LONG,FINISH]


func _elapsed(job: Dictionary) -> float:
	return maxf(0.0,world.clock.seconds()-float(job.start))


# ---------------------------------------------------------------- Bewegungen (Ich-Ansicht und Figur)

## Faustbewegung wie melee_input.gd: Hand, Reichweite, Deckung.
static func swing(style: int, time: float) -> Vector3:
	if style==SHOCK:
		# Ansetzen und draufhalten.
		var hold := smoothstep(0.30,0.55,time)*(1.0-smoothstep(2.08,2.35,time))
		return Vector3(1.0,hold*(1.0+0.05*sin(time*61.0)) if time>0.30 else -0.6*smoothstep(0.0,0.28,time),0.0)
	var beats: Array = STYLES[style][2]+[STYLES[style][1]]
	for i in beats.size():
		var since: float = time-float(beats[i])
		var last: bool = i==beats.size()-1
		var windup := 0.34 if last else 0.22
		if since< -windup:
			return Vector3(1,0,0.35)
		if since<0.17:
			var hand := 1.0 if style!=FISTS or i%2==0 or last else -1.0
			hand *= float(SWINGS[style][i]) if SWINGS.has(style) else 1.0
			var power := 1.38 if last else 1.1
			var draw := smoothstep(-windup,-0.09,since)
			return Vector3(hand,lerpf(0.0,-0.85 if last else -0.5,draw) if since< -0.09 else lerpf(-0.6,power,smoothstep(-0.09,0.0,since))*(1.0-smoothstep(0.05,0.17,since)),0.0)
	return Vector3.ZERO


## Stoß mit dem Kolben: 0 ruhig, negativ ausholen, 1 Treffer.
static func butt(style: int, time: float) -> float:
	var beats: Array = STYLES[style][2].duplicate()
	if style==BUTT:
		beats.append(STYLES[style][1])
	for beat in beats:
		var since: float = time-float(beat)
		if since< -0.32:
			return 0.0
		if since<0.20:
			return -smoothstep(-0.32,-0.10,since)*0.7 if since< -0.10 else lerpf(-0.7,1.0,smoothstep(-0.10,0.0,since))*(1.0-smoothstep(0.04,0.20,since))
	return 0.0


## Waffe anlegen: 0 Hüfte, 1 auf das Opfer gerichtet, danach wieder herunter.
static func level(style: int, time: float) -> float:
	if style==BUTT:
		return 0.0
	var begin := 0.12 if style in [PISTOL,FINISH] else 0.95
	return smoothstep(begin,begin+0.45,time)*(1.0-smoothstep(float(STYLES[style][0])-0.42,float(STYLES[style][0]),time))


## Tritt: negativ Bein anheben, 1 Fuß unten auf dem Opfer.
static func stomp(time: float) -> float:
	for beat: float in STYLES[STOMP][2]+[STYLES[STOMP][1]]:
		var since := time-beat
		if since< -0.42:
			return 0.0
		if since<0.26:
			return -smoothstep(-0.42,-0.14,since) if since< -0.10 else lerpf(-1.0,1.0,smoothstep(-0.10,0.0,since))*(1.0-smoothstep(0.10,0.26,since))
	return 0.0


## Lautlos von hinten. x: linke Hand am Opfer, y: Waffe angesetzt oder ausgeholt, z: Schnitt oder Schlag.
static func sneak(style: int, time: float) -> Vector3:
	var end: float = STYLES[style][0]
	if style==SLIT:
		# Ausholen, dann kurz und hart zustechen.
		return Vector3(smoothstep(0.0,0.24,time),smoothstep(0.25,0.75,time),smoothstep(1.20,1.33,time))
	if style==SLASH:
		# Klinge anlegen, dann in einem langen Zug über den Hals.
		return Vector3(smoothstep(0.0,0.24,time),smoothstep(0.25,0.85,time),smoothstep(0.96,1.30,time))
	var kill: float = STYLES[style][1]
	var hold := smoothstep(0.0,0.24,time)*(1.0-smoothstep(end-0.34,end,time))
	return Vector3(hold,smoothstep(0.08,kill-0.22,time),smoothstep(kill-0.13,kill,time)*(1.0-smoothstep(kill+0.12,end,time)*0.6))


# ---------------------------------------------------------------- Ziel und Start

func target(player: CharacterBody3D) -> Citizen:
	if world.bodies.carrying(player.get_multiplayer_authority()) or player.car_pose>0.03 or not player.is_on_floor():
		return null
	var best: Citizen
	var nearest := REACH
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	for actor in _injured:
		if not is_instance_valid(actor) or not actor.is_injured() or spared(actor) or not actor.visible or actor.execution_pose.x>=0.0:
			continue
		var offset := actor.global_position-(player.global_position-Vector3.UP*0.8)
		if absf(offset.y)>0.6:
			continue
		offset.y = 0.0
		var distance := offset.length()
		if distance<nearest and (distance<0.7 or offset.normalized().dot(facing)>0.45):
			nearest = distance
			best = actor
	if best:
		return best
	best = _floor_target(player,facing)
	return best if best else _cowed_target(player,facing)


## Bosse, Auftraggeber und Zielpersonen richtet man nicht hin.
static func spared(actor: Node3D) -> bool:
	return actor.has_meta("boss") or Quests.protected(actor)


## Liegt am Boden und lebt: bewusstlos, festgenommen oder ein Polizist in Bauchlage.
static func floored(actor: Node3D) -> bool:
	return actor!=null and actor.health>0 and actor.visible and not spared(actor) and (actor.ko!=0 or actor.low>0.5) and actor.execution_pose.x<0.0


var _floor_tick := 0
var _floor_actor: Citizen


func _floor_target(player: CharacterBody3D, facing: Vector3) -> Citizen:
	var now := Time.get_ticks_msec()
	if now>=_floor_tick:
		_floor_tick = now+110
		_floor_actor = null
		var nearest := REACH
		for body in get_tree().get_nodes_in_group("county_actor"):
			var offset: Vector3 = body.global_position-(player.global_position-Vector3.UP*0.8)
			if offset.length_squared()>REACH*REACH or absf(offset.y)>0.7 or not floored(body as Citizen):
				continue
			offset.y = 0.0
			if offset.length()<nearest and (offset.length()<0.8 or offset.normalized().dot(facing)>0.35):
				nearest = offset.length()
				_floor_actor = body
	return _floor_actor if is_instance_valid(_floor_actor) and floored(_floor_actor) else null


## Jemand an der Kasse: den kann man jederzeit hinrichten, auch bevor er eingeschüchtert ist.
static func _at_register(actor: Node3D) -> bool:
	return actor!=null and actor.has_meta("cashier") and not spared(actor) and actor.health>0 and actor.visible


## Eingeschüchtert: Hände hoch, an der Kasse oder in der Ecke. Den kann man immer hinrichten, von jeder Seite.
func cowed(actor: Citizen) -> bool:
	if not actor or spared(actor) or actor.health<=0 or not actor.visible or actor.is_injured() or actor.get("combat_phase")!=null or is_instance_valid(actor.seated_car):
		return false
	return actor.maimed() or world.security.is_subdued(actor) or actor.panic_cower>world.clock.seconds() or int(world.security._register_display.get(String(actor.name),-1))>=0


var _cowed_tick := 0
var _cowed_actor: Citizen


func _cowed_target(player: CharacterBody3D, facing: Vector3) -> Citizen:
	var now := Time.get_ticks_msec()
	if now>=_cowed_tick:
		_cowed_tick = now+90
		_cowed_actor = null
		var nearest := REACH
		for body in get_tree().get_nodes_in_group("county_actor"):
			var offset: Vector3 = body.global_position-(player.global_position-Vector3.UP*0.8)
			if offset.length_squared()>REACH*REACH or absf(offset.y)>0.7 or not cowed(body as Citizen) and not _at_register(body):
				continue
			offset.y = 0.0
			if offset.length()<nearest and (offset.length()<0.7 or offset.normalized().dot(facing)>0.45):
				nearest = offset.length()
				_cowed_actor = body
	return _cowed_actor if is_instance_valid(_cowed_actor) and (cowed(_cowed_actor) or _at_register(_cowed_actor)) else null


## Geduckt und unbemerkt dicht hinter jemandem: Figur, die man würgen kann.
func stealth_target(player: CharacterBody3D) -> Citizen:
	if not player._crouched or world.bodies.carrying(player.get_multiplayer_authority()) or player.car_pose>0.03 or world.crime.wanted(player.get_multiplayer_authority())>0:
		_behind = null
		return null
	var now := Time.get_ticks_msec()
	if now>=_behind_tick:
		_behind_tick = now+90
		_behind = null
		var nearest := STEALTH_REACH
		for body in get_tree().get_nodes_in_group("county_actor"):
			var distance: float = body.global_position.distance_to(player.global_position-Vector3.UP*0.8)
			if distance<nearest and _can_choke(player,body as Citizen,0.0):
				nearest = distance
				_behind = body
	return _behind if is_instance_valid(_behind) and _can_choke(player,_behind,0.0) else null


func _can_choke(player: CharacterBody3D, actor: Citizen, slack: float) -> bool:
	if not actor or spared(actor) or actor.health<=0 or not actor.visible or actor.is_injured() or actor.get("combat_phase")!=null \
		or is_instance_valid(actor.seated_car) or actor.resting or actor.has_meta("casino_owner") or actor.seated_at.is_finite():
		return false
	# Bemerkt: ruft an, flieht, wehrt sich, zielt oder sucht schon.
	if not cowed(actor) and (actor.call_progress>=0.0 or actor.panic_until>=0.0 or actor.armed or actor.response_look.is_finite() or actor.defense_peer!=0 or actor.impact_left>0.0):
		return false
	var offset := player.global_position-Vector3.UP*0.8-actor.global_position
	if absf(offset.y)>0.7:
		return false
	offset.y = 0.0
	if offset.length()>STEALTH_REACH+slack or offset.length()<0.05:
		return false
	return offset.normalized().dot(actor.global_basis.z)>0.45-slack*0.4


## Was für eine Hinrichtung in der Hand liegt. Leere Hände nehmen die Waffe aus Platz 4 (Einstellung „Hinrichten“).
func tool(player: CharacterBody3D) -> StringName:
	if not player.is_multiplayer_authority():
		return player.model._carried_id
	var held: StringName = player.gear.held_item
	if held==&"" and not player.gear.equipped and preload("res://county_play_settings.gd").tool_finishes and not player.gear.in_weapon_free_zone():
		return player.gear.belt_item(3)
	return held


## Waffen mit eigener Hinrichtung: von vorn, lautlos von hinten.
const OWN := {&"sledge":[CRUSH,CLUB],&"cleaver":[CHOP,SLIT],&"pan":[GONG,CLUB],&"pitchfork":[PRONG,IMPALE],&"prod":[SHOCK,JOLT]}


func _style(player: CharacterBody3D, loaded: bool, held: StringName) -> int:
	if player.has_drawn_firearm():
		if not loaded:
			return BUTT
		var weapon: StringName = player.gear.weapon_id if player.is_multiplayer_authority() else player._remote_weapon
		return PISTOL if Catalog.weapon(weapon).style in [&"pistol",&"revolver",&"smg"] else LONG
	if held==&"spy_watch":
		return BURN
	if OWN.has(held):
		return OWN[held][0]
	if held in [&"machete",&"katana",&"katanas",&"hatchet"]:
		return CLEAVE
	return KNIFE if Arms.blade(held) else FISTS if held==&"brass_knuckles" or not Arms.has(held) else SMASH


## Art des lautlosen Mords, je nachdem, was man in der Hand hat.
func stealth_style(player: CharacterBody3D, held := &"?") -> int:
	if player.has_drawn_firearm():
		return CHOKE
	if held==&"?":
		held = tool(player)
	if held==&"spy_watch":
		return SEAR
	if OWN.has(held):
		return OWN[held][1]
	if held in [&"machete",&"katana",&"katanas"]:
		return IMPALE
	return SLIT if held in [&"knife",&"combat_knife"] else CRACK if held==&"brass_knuckles" else CLUB if Arms.has(held) else CHOKE


## how: &"execute", &"choke", &"strangle" (mit bloßen Händen trotz Waffe) oder leer für das, was gerade geht.
func request(player: CharacterBody3D, how := &"") -> void:
	var victim := target(player) if how not in [&"choke",&"strangle"] else null
	var silent := false
	if not victim and how!=&"execute":
		victim = stealth_target(player)
		silent = victim!=null
	if not victim:
		return
	var gear: Node = player.gear
	var loaded: bool = gear.equipped and gear._has_round_to_fire()
	var quiet: bool = gear.attachments.get(&"barrel",&"")==&"suppressor"
	var path: NodePath = world.population.get_path_to(victim)
	_protected[player.get_multiplayer_authority()] = Time.get_ticks_msec()+700
	var held := &"" if how==&"strangle" else tool(player)
	if held!=&"" and held!=gear.held_item and not gear.equipped:
		gear.hold_item(held)
		held = gear.held_item
	if multiplayer.is_server():
		_begin(multiplayer.get_unique_id(),path,loaded,quiet,silent,how==&"strangle",held)
	else:
		_ask.rpc_id(1,path,loaded,quiet,silent,how==&"strangle",held)


@rpc("any_peer","call_remote","reliable")
func _ask(path: NodePath, loaded: bool, quiet: bool, silent: bool, hands: bool, held: StringName) -> void:
	if multiplayer.is_server():
		_begin(multiplayer.get_remote_sender_id(),path,loaded,quiet,silent,hands,held if Arms.has(held) else &"")


func _begin(peer: int, path: NodePath, loaded: bool, quiet: bool, silent: bool, hands := false, held := &"?") -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var victim := world.population.get_node_or_null(path) as Citizen
	if not player or not victim or _active.has(peer) or victim.health<=0 or spared(victim) or victim.execution_pose.x>=0.0 or player.car_pose>0.03 \
		or player.global_position.distance_to(victim.global_position)>REACH+1.6:
		return
	var weapon: StringName = player.gear.weapon_id if player.is_multiplayer_authority() else player._remote_weapon
	if held==&"?":
		held = tool(player)
	var style := CHOKE
	if not silent and floored(victim):
		style = FINISH if player.has_drawn_firearm() and loaded and world.crime.can_fire(peer,player.global_position) \
			else PIN if not player.has_drawn_firearm() and Arms.has(held) and held not in [&"brass_knuckles",&"spy_watch"] else STOMP
	elif not silent and (victim.is_injured() or cowed(victim) or _at_register(victim)):
		style = _style(player,loaded,held)
	elif world.crime.wanted(peer)>0 or not _can_choke(player,victim,1.0):
		return
	else:
		style = CHOKE if hands else stealth_style(player,held)
		if style==SLIT:
			_slashed = not _slashed
			style = SLASH if _slashed else SLIT
	if style<KNIFE and not world.crime.can_fire(peer,player.global_position):
		style = BUTT
	var start: float = world.clock.seconds()
	_start(peer,path,style,start,weapon,quiet)
	if not multiplayer.get_peers().is_empty():
		_start.rpc(peer,path,style,start,weapon,quiet)


@rpc("authority","call_remote","reliable")
func _start(peer: int, path: NodePath, style: int, start: float, weapon: StringName, quiet: bool) -> void:
	var victim := world.population.get_node_or_null(path) as Citizen
	if not victim:
		return
	victim.execution_pose = Vector2(0,style)
	if style in GROUND:
		# Wer noch zielt, wird erst auf den Rücken getreten.
		victim.low = 0.0
		victim.low_goal = 0.0
		if victim.ko==0:
			victim.ko = 1
	victim.navigation.clear()
	_active[peer] = {"victim":victim,"style":style,"start":start,"weapon":weapon,"quiet":quiet,"blows":0,"done":false}
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and player.is_multiplayer_authority():
		player.velocity = Vector3.ZERO
		if player.third_person:
			_frame_scene(player,victim)


# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if not _injured.is_empty():
		_check_injured()
	for peer in _active.keys():
		_advance(peer,delta)


func _check_injured() -> void:
	var now: float = world.clock.seconds()
	for i in range(_injured.size()-1,-1,-1):
		var actor: Citizen = _injured[i] if is_instance_valid(_injured[i]) else null
		if not actor or not actor.is_injured():
			_injured.remove_at(i)
		elif multiplayer.is_server() and now>actor.injured_until and actor.execution_pose.x<0.0:
			# Verblutet, ohne dass jemand geholfen hat.
			actor.wound_power = 0
			actor.fatal_point = Vector3.INF
			actor.suffer(9999,actor.global_position,actor.last_attacker,0.0)
			if actor.last_attacker>0:
				world.crime.force_mask(actor.last_attacker)
				world.crime.killed(actor.last_attacker,actor.uniform,actor.global_position)


func _advance(peer: int, delta: float) -> void:
	var job: Dictionary = _active[peer]
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var victim: Citizen = job.victim if is_instance_valid(job.victim) else null
	var time := _elapsed(job)
	var plan: Array = STYLES[job.style]
	if not player or time>=float(plan[0]) or not victim and not job.done:
		_stop(peer)
		return
	var head := victim.head_position() if victim and victim.visible else Vector3.INF
	if head.is_finite():
		job.head = head
		victim.execution_pose = Vector2(time,job.style)
		var toward := (player.global_position-victim.global_position).slide(Vector3.UP)
		if toward.length_squared()>0.01 and job.style not in GROUND:
			if job.style in SILENT:
				toward = -toward # Der Täter steht hinter ihm.
			# Fürs Messer dreht er ihn halb zur Seite, sonst wäre der Hals nicht zu erreichen.
			var twist := -1.20 if job.style in [SLIT,SLASH] else -0.62 if job.style==CHOKE else 0.0
			victim.rotation.y = lerp_angle(victim.rotation.y,atan2(-toward.x,-toward.z)+twist,1.0-exp(-14.0*delta))
	while int(job.blows)<plan[2].size() and time>=float(plan[2][job.blows]):
		job.blows += 1
		if head.is_finite() and job.style in GROUND:
			world.gore.hit(head,Vector3(randf_range(-0.6,0.6),0.5,randf_range(-0.6,0.6)),2)
			Sounds.play_at(self,&"gore_hit",head,20.0,-2.0,0.72)
		elif head.is_finite() and job.style==CRACK:
			Sounds.play_at(self,&"gore_hit",head+Vector3.DOWN*0.5,14.0,-7.0,0.8)
		elif head.is_finite() and job.style==GONG:
			world.gore.hit(head,Vector3(1.0 if int(job.blows)%2 else -1.0,0.2,0),1)
			Sounds.play_at(self,&"pan_gong",head,30.0,-3.0,randf_range(0.94,1.10))
		elif head.is_finite():
			world.gore.hit(head,(player.global_basis.x*(1.0 if int(job.blows)%2 else -1.0)-player.global_basis.z*0.6+Vector3.DOWN*0.25),2)
			Sounds.play_at(self,&"gore_hit",head,20.0,-3.0,randf_range(0.85,1.05))
	if BEAMS.has(int(job.style)) and job.has("head") and time>=float(BEAMS[int(job.style)][0]) and time<float(BEAMS[int(job.style)][1]):
		var at: Vector3 = job.head
		var eyes: Vector3 = player.tracer_eye_origin()
		world.laser.show_beam(peer,at+at.direction_to(eyes)*0.10+Vector3(0.03*sin(time*7.0),-0.10 if job.style==SEAR else 0.02,0),true,0.06)
	if SPARKS.has(int(job.style)) and head.is_finite() and time>=float(SPARKS[int(job.style)][0]) and time<float(SPARKS[int(job.style)][1]):
		var spark := int(time/0.085)
		if spark!=int(job.get("spark",-1)):
			job.spark = spark
			var tip := head+Vector3(0,-0.42 if job.style==SHOCK else -0.12,0)
			world.extras._zap(tip.lerp(player.tracer_eye_origin()+Vector3.DOWN*0.25,0.35),tip+Vector3(randf_range(-0.18,0.18),randf_range(-0.25,0.25),randf_range(-0.10,0.10)))
			if spark%4==0:
				Sounds.play_at(self,&"prod_zap",head,22.0,-6.0,randf_range(0.92,1.08))
	if time>=float(plan[1]) and not job.done:
		job.done = true
		if job.style==GONG or job.style==CLUB and tool(player)==&"pan":
			Sounds.play_at(self,&"pan_gong",job.get("head",player.global_position),34.0,0.0,0.82)
		if player.is_multiplayer_authority():
			player.gear.execution_shot(job.style)
		if multiplayer.is_server() and victim:
			_kill(peer,player,victim,job)
	if player.is_multiplayer_authority() and _cam.current:
		_drift(time/float(plan[0]),time,job)


func _kill(peer: int, player: CharacterBody3D, victim: Citizen, job: Dictionary) -> void:
	var head := victim.head_position()
	var from: Vector3 = player.tracer_eye_origin()+Vector3.DOWN*0.12
	var way := from.direction_to(head)
	var shot: bool = job.style in [PISTOL,LONG,FINISH]
	var kind: StringName = Catalog.weapon(job.weapon).style if shot and Catalog.WEAPONS.has(job.weapon) else &""
	if kind in [&"launcher",&"flamethrower"]:
		_heavy_kill(peer,player,victim,job,kind)
		return
	if shot:
		var field: Node3D = world.field_site
		var ends := PackedVector3Array([head+way*0.1])
		var none := PackedVector3Array([Vector3.ZERO])
		var aim := PackedInt32Array([-1])
		field._shot_effect(from,ends,none,aim,job.quiet,true,from,way,peer,false,job.weapon)
		if not multiplayer.get_peers().is_empty():
			field._shot_effect.rpc(from,ends,none,aim,job.quiet,true,from,way,peer,false,job.weapon)
		if not job.quiet:
			world.population.gunshot(from,peer)
			world.security.hear(from,21.0,peer)
	if job.style==CHOKE:
		var heist_guard: bool = victim.get_parent()!=world.population
		_finish(peer,victim,victim.global_position,Vector3.INF,Vector3.ZERO,Gore.DRY|Gore.BRIEF,STEALTH_HEAL)
		# Er fällt nicht um: Der Täter hält ihn gleich unter den Armen fest.
		world.bodies.grab(peer,"heist_"+String(victim.name) if heist_guard else world.bodies.latest())
		return
	if job.style in SILENT:
		var guard: bool = victim.get_parent()!=world.population
		var slit: bool = job.style in [SLIT,SLASH]
		_finish(peer,victim,from,head,Vector3.ZERO if slit else way*0.9,Gore.BRIEF|((Gore.THROAT|2<<8) if slit else (Gore.DRY|1<<8) if job.style in [SEAR,JOLT] else (2<<8) if job.style==IMPALE else 1<<8),STEALTH_HEAL)
		if slit:
			world.bodies.grab(peer,"heist_"+String(victim.name) if guard else world.bodies.latest())
		return
	var parts := (Gore.THROAT|2<<8) if job.style==KNIFE else (Gore.DRY|1<<8) if job.style==BURN else (Gore.CHARRED|Gore.DRY) if job.style==SHOCK else (3<<8) if job.style in [PRONG,GONG] else (Gore.HEAD|(4 if job.style in [LONG,CLEAVE,CRUSH] else 3)<<8)
	if job.style in GROUND:
		way = Vector3.DOWN*0.4
	_finish(peer,victim,from,head,way*(2.6 if shot else 4.6 if job.style==PRONG else 1.7),parts,HEAL)


## Raketenwerfer: Die Rakete reißt den Mann mit und explodiert dahinter. Flammenwerfer: ein langer Schub, er verkohlt.
func _heavy_kill(peer: int, player: CharacterBody3D, victim: Citizen, job: Dictionary, kind: StringName) -> void:
	var head := victim.head_position()
	var from: Vector3 = player.tracer_eye_origin()+Vector3.DOWN*0.12
	var way := (head-from).slide(Vector3.UP).normalized()
	if way.length_squared()<0.5:
		way = Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	world.population.gunshot(from,peer)
	world.security.hear(from,40.0,peer)
	if kind==&"flamethrower":
		_finish(peer,victim,from,head,way*1.2,Gore.CHARRED|Gore.DRY,HEAL)
		for i in 9:
			world.ordnance._all(world.ordnance._show_flame,[from+way*0.5,(head-from).normalized()])
			await get_tree().create_timer(0.08).timeout
			if not is_inside_tree():
				return
		return
	var level: bool = int(job.style)!=FINISH
	var start := head+way*0.9 if level else head+Vector3.UP*0.6
	_finish(peer,victim,from,head,way*15.0+Vector3.UP*3.0 if level else Vector3.UP*2.0,Gore.fatal_parts(4,Vector3(0,1.1,0)),HEAL)
	world.ordnance.launch(peer,&"rocket",start,way+Vector3.UP*0.03 if level else Vector3.DOWN)


func _finish(peer: int, victim: Citizen, from: Vector3, head: Vector3, push: Vector3, parts: int, heal: int) -> void:
	victim.fatal_point = head
	victim.fatal_impulse = push
	victim.wound = parts
	victim.execution_pose = Vector2(-1,0)
	victim.suffer(9999,from,peer,0.0 if (parts&~Gore.BRIEF)==Gore.DRY else 1.0)
	world.crime.force_mask(peer)
	world.crime.killed(peer,victim.uniform,victim.global_position)
	world.field_site.hit_feedback(peer,&"melee" if (parts&Gore.DRY)!=0 else &"headshot")
	if peer==multiplayer.get_unique_id():
		_reward(heal)
	else:
		_reward.rpc_id(peer,heal)


@rpc("authority","call_remote","reliable")
func _reward(heal: int) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gain_overhealth(heal,OVERHEALTH)


func _stop(peer: int) -> void:
	var job: Dictionary = _active.get(peer,{})
	_active.erase(peer)
	if job.is_empty():
		return
	_protected[peer] = Time.get_ticks_msec()+roundi(GRACE*1000.0)
	if is_instance_valid(job.victim):
		job.victim.execution_pose = Vector2(-1,0)
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and player.is_multiplayer_authority():
		_bars.hide()
		if _cam.current:
			player.hud.show()
			world.set_scope_only(false)
			player._set_third_person(player.third_person)


## Der eigene Spieler: an das Opfer herantreten und es ansehen. Ersetzt die normale Bewegung.
func drive(player: CharacterBody3D, delta: float) -> void:
	var job: Dictionary = _active[player.get_multiplayer_authority()]
	var time := _elapsed(job)
	var look: Vector3 = job.get("head",player.global_position-player.global_basis.z)
	if is_instance_valid(job.victim):
		var feet: Vector3 = job.victim.global_position
		var away := (player.global_position-feet).slide(Vector3.UP)
		away = away.normalized() if away.length_squared()>0.01 else player.global_basis.z
		var goal := feet+away*float(STYLES[job.style][3])
		var step := (goal-player.global_position).slide(Vector3.UP).limit_length(3.4*delta)
		if step.length_squared()>0.000001:
			var close: bool = job.style in SILENT or job.style in GROUND
			if job.style in GROUND:
				step *= 0.7
			if close:
				player.add_collision_exception_with(job.victim)
			player.move_and_collide(step)
			if close:
				player.remove_collision_exception_with(job.victim)
		player._view_yaw = lerp_angle(player._view_yaw,atan2(away.x,away.z),1.0-exp(-13.0*delta))
		player.rotation.y = player._view_yaw
	var eye: Vector3 = player.camera.global_position
	var flat := Vector2(look.x-eye.x,look.z-eye.z).length()
	var pitch := clampf(atan2(look.y-eye.y,maxf(0.25,flat)),-1.25,0.4)
	for beat in STYLES[job.style][2]+[STYLES[job.style][1]]:
		var since: float = time-float(beat)
		if since>0.0 and since<0.3:
			pitch += sin(since*46.0)*0.035*(1.0-since/0.3)
	player.camera.rotation.x = lerp_angle(player.camera.rotation.x,pitch,1.0-exp(-16.0*delta))
	# Aufrichten; wer geduckt war, duckt sich danach von selbst wieder.
	player._posture = player._posture.move_toward(Vector2.ZERO,delta*5.0)
	player.velocity = Vector3.ZERO
	player._sync_cameras()
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if player.third_person:
		player.model.show()


# ---------------------------------------------------------------- Kamera (Außenansicht)

## Sucht eine Stelle, von der aus beide ganz zu sehen sind und an der die Kamera nicht in der Wand steckt.
func _frame_scene(player: CharacterBody3D, victim: Citizen) -> void:
	var feet := victim.global_position
	var away := (player.global_position-feet).slide(Vector3.UP).normalized()
	if away.is_zero_approx():
		away = player.global_basis.z
	var killer := feet+away*float(STYLES[int(victim.execution_pose.y)][3])+Vector3.UP*1.55
	var middle := feet+away*0.42+Vector3.UP*0.92
	var space := get_world_3d().direct_space_state
	var best := {}
	var top := -1.0
	for distance: float in [3.2,2.6,2.0,1.6]:
		for angle: float in [68.0,-68.0,95.0,-95.0,42.0,-42.0,125.0,-125.0]:
			for height: float in [-0.15,0.45]:
				var way := away.rotated(Vector3.UP,deg_to_rad(angle))
				var spot: Vector3 = middle+way*distance+Vector3.UP*height
				var ray := PhysicsRayQueryParameters3D.create(middle,spot+way*0.28,1)
				var blocked := space.intersect_ray(ray)
				if not blocked.is_empty():
					continue
				var seen := 0
				for point: Vector3 in [killer,feet+Vector3.UP*1.0,feet+Vector3.UP*0.3]:
					ray.from = spot
					ray.to = point
					seen += int(space.intersect_ray(ray).is_empty())
				var score := float(seen)*10.0+distance-absf(absf(angle)-68.0)*0.012-maxf(0.0,height)
				if score>top:
					top = score
					best = {"middle":middle,"way":way,"distance":distance,"height":height,"side":signf(angle)}
	if best.is_empty():
		return
	_shot = best
	var usual: Camera3D = player.third_person_camera
	_cam.cull_mask = usual.cull_mask
	_cam.far = usual.far
	_cam.near = 0.05
	_cam.environment = usual.environment
	_cam.fov = 56.0
	_drift(0.0,0.0,{"style":int(victim.execution_pose.y)})
	_cam.make_current()
	_bars.show()
	player.hud.hide()
	world.set_scope_only(true)


func _drift(share: float, time: float, job: Dictionary) -> void:
	var way: Vector3 = _shot.way.rotated(Vector3.UP,-_shot.side*share*0.14)
	var spot: Vector3 = _shot.middle+way*(float(_shot.distance)*(1.0-share*0.14))+Vector3.UP*float(_shot.height)
	var kill: float = STYLES[job.style][1]
	var since := time-kill
	var shake := Vector3.ZERO
	if since>0.0 and since<0.35:
		shake = Vector3(sin(since*71.0),cos(since*63.0),0)*0.022*(1.0-since/0.35)
	_cam.look_at_from_position(spot,_shot.middle+Vector3.DOWN*0.12*share)
	_cam.position += _cam.basis*shake
	_cam.fov = 56.0-6.0*smoothstep(0.0,1.0,share)
