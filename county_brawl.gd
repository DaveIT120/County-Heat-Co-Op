extends Node
## Faustkampf: Mit bloßen Händen R drücken, dann hält der Blick den Gegner fest.
## Linke/rechte Maustaste halten = diese Hand, mit der Maus schwingen: nach innen Haken, runter und dann hoch Aufwärtshaken,
## hoch und dann runter von oben auf den Kopf. Mausrad drücken tritt. Q/E lehnen und ALT ausweichen. F hält die Arme hoch,
## die Maus führt sie dorthin, wo der Schlag herkommt; in der Mitte parieren sie einen Tritt.
## Der Gegner deckt immer eine Richtung (guard) und folgt mit etwas Verspätung dem, was der Spieler andeutet (hint): Finten.
##
## Der Host lenkt den Gegner und zählt dessen Kraft. Ob ein Schlag den Spieler trifft, entscheidet sein eigener Rechner.

const Arms := preload("res://melee_arms.gd")
const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")
enum {KICK, HOOK, UPPER, OVER}
## Anteil der Schlagdauer bis zum Treffer
const STRIKE := 0.33
const Motion := preload("res://fight_motion.gd")
const REACH := 4.2
const LEAVE := 7.5
const RANGE := 1.95
const POWER := [14.0,11.0,11.0,15.0]
const HURT := [12,9,9,12]
## Wer nur drischt, ist nach vier, fünf Schlägen außer Atem. Hinter der Deckung kommt er wieder zu Luft.
const COST := [0.30,0.22,0.24,0.32]
## So kommt die Art des Schlags in der Haltung (x) bei den Figuren an.
const CODE := [0.2,0.8,0.6,0.4]
## Wo er die Arme hat, je Deckung (x aus Sicht des Spielers, y nach unten).
const COVER := {"left":Vector2(-0.95,0.0),"right":Vector2(0.95,0.0),"top":Vector2(0,-0.95),"low":Vector2(0,0.95),"mid":Vector2(0,0.30)}
## So weit muss man die Hand nach unten oder oben ziehen, um auszuholen.
const LOAD := 0.34
## Wucht nach Zugweite: ohne auszuholen kaum mehr als ein Klaps, ganz durchgezogen 145 %.
const WEAK := 0.45
const FULL := 1.45
const FLICK := 42.0
const FLICK_TIME := 0.10
const SWING := 0.36
const DODGE := 0.38
const PARRY := 0.20
## So viel Balance kostet ein Treffer je Art. Bei 1 wirft der nächste Treffer um.
const SHOVE := [0.66,0.34,0.36,0.50]
const DOWN_TIME := 3.6
const RISE_TIME := 0.8
const Ragdoll := preload("res://county_ragdoll.gd")

signal won(peer: int)
signal lost(peer: int)

var world: Node3D
## peer: {foe (Knoten), rival, hp, most, name, beat, …}
var fights := {}
var _sync := 0.0

# Nur für den eigenen Spieler
var stamina := 1.0
## Glut (0–1): wächst mit Treffern und guten Paraden. Voll = Glutschlag mit der Kamerataste. Stil: kuro_data.gd STYLES.
var heat := 0.0
var style := "raufer"
var _styles_of := {}
const Kuro := preload("res://kuro_data.gd")
var grab := -1
var drag := Vector2.ZERO
var guard := false
## Wohin die Arme beim Blocken gehalten werden: x links/rechts, y oben (-) / unten (+).
var aim := Vector2.ZERO
var dodge := 0.0
var _dodge_wait := 0.0
var _trail: Array = []
var _swing := {}
var _wait := 0.0
var _guard_since := 0.0
var _shake := 0.0
## Ausgeholt nach "low" (Aufwärtshaken) oder "top" (von oben).
var _load := ""
## Wie weit ausgeholt ist, 0 bis 1, je Richtung: nach außen (Haken), runter, hoch.
var _pull := {"side":0.0,"low":0.0,"top":0.0}
var _told := ""
var _said := ""
var _said_until := 0.0
var _panel: Control
## Balance: peer -> 0 bis 1 (die der Gegner steht in fights[…].tilt)
var tilts := {}
## Umgeworfene Gegner: Figur -> Puppe
var _dolls := {}


func setup(owner: Node3D) -> void:
	world = owner
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_paint)
	_panel.hide()
	layer.add_child(_panel)


func reset_session() -> void:
	for peer in fights.keys():
		_clear(peer)
	_idle()


## Stoß in der Kamera (Seite, Höhe, Neigung) und kurzes Stocken bei einem Treffer.
var _punch := Vector3.ZERO
var _hold := 0.0


func _jolt_view(type: int, hand: int, strong: float) -> void:
	var side := -1.0 if hand==1 else 1.0
	match type:
		HOOK: _punch += Vector3(side*0.075,-0.010,-side*0.075)*strong
		UPPER: _punch += Vector3(side*0.025,0.075,-side*0.045)*strong
		OVER: _punch += Vector3(0.0,-0.095,side*0.020)*strong
		KICK: _punch += Vector3(0.0,0.045,0.025)*strong


func _idle() -> void:
	_punch = Vector3.ZERO
	_hold = 0.0
	var own := me() if world and world.players else null
	if own:
		own.camera.h_offset = 0.0
		own.camera.v_offset = 0.0
		own.punch_roll = 0.0001
	grab = -1
	drag = Vector2.ZERO
	_trail.clear()
	_swing = {}
	aim = Vector2.ZERO
	dodge = 0.0
	_load = ""
	if guard:
		_set_guard(false)


# ---------------------------------------------------------------- Beginn und Ende

func me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


## Ist der eigene Spieler im Kampfmodus? Schlägt ihn nur jemand, bleibt er frei (Eintrag mit "loose").
func mine() -> bool:
	return locked(multiplayer.get_unique_id())


func locked(peer: int) -> bool:
	return fights.has(peer) and not fights[peer].get("loose",false)


func fight_of(player: Node) -> Dictionary:
	return fights.get(player.get_multiplayer_authority(),{})


## Steht diese Figur gerade mit jemandem im Faustkampf?
func engaged(actor: Node3D) -> bool:
	for entry in fights.values():
		if is_instance_valid(entry.get("foe")) and entry.foe==actor:
			return true
	return false


func _foe(entry: Dictionary) -> Node3D:
	if entry.has("rival"):
		return world.players.get_node_or_null(str(entry.rival))
	return entry.foe if is_instance_valid(entry.get("foe")) else null


## Wer stellt sich? Fast alle, Polizisten mit dem Schlagstock. Bosse, Kassierer und Tresorwachen wehren sich auf ihre Art.
func fair(actor: Citizen) -> bool:
	if actor.has_meta("ghost"):
		return not actor.armed and not actor.is_injured() and actor.lost_arms==0
	return not actor.has_meta("boss") and not actor.has_meta("cashier") and not actor.has_meta("security_guard") and not actor.has_method("patrol") \
		and actor.health>0 and actor.ko==0 and not actor.is_injured() and not actor.maimed() and not is_instance_valid(actor.seated_car) and actor.execution_pose.x<0.0


func seek(player: CharacterBody3D) -> Node3D:
	var from := player.global_position
	var look := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	var best: Node3D = null
	var score := 0.55
	var crowd: Array = get_tree().get_nodes_in_group("county_actor")+world.players.get_children()
	for body in crowd:
		if body==player or body.health<=0 or not body.visible and body is Citizen:
			continue
		if body is Citizen and (body.ko!=0 or is_instance_valid(body.seated_car) or body.resting):
			continue
		if body is CharacterBody3D and not body is Citizen and body.get("car_pose")!=null and body.car_pose>0.03:
			continue
		var way: Vector3 = body.global_position-from
		if absf(way.y)>2.2:
			continue
		way.y = 0.0
		var gap := way.length()
		if gap>REACH or gap<0.05:
			continue
		var facing := look.dot(way/gap)
		if facing>0.35 and facing-gap*0.08>score-0.55:
			score = facing-gap*0.08+0.55
			best = body
	return best


func begin(player: CharacterBody3D) -> bool:
	var target := seek(player)
	if not target:
		player.gear.notice("Kein Gegner vor dir.")
		return false
	if multiplayer.is_server():
		_begin(multiplayer.get_unique_id(),world.get_path_to(target))
	else:
		_ask_begin.rpc_id(1,world.get_path_to(target))
	return true


@rpc("any_peer","call_remote","reliable")
func _ask_begin(path: NodePath) -> void:
	if multiplayer.is_server():
		_begin(multiplayer.get_remote_sender_id(),path)


## most: Kraft des Gegners, gentle: Der Spieler kann hier nicht sterben (Intro).
## loose: Der Gegner geht auf den Spieler los, der bleibt aber frei. In den Kampfmodus kommt er nur, wenn er selbst
## zuschlägt oder R drückt.
func _begin(peer: int, path: NodePath, most := 0.0, skill := -1.0, gentle := false, loose := false) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var target := world.get_node_or_null(path) as CharacterBody3D
	if not player or player.health<=0 or not target or target.health<=0 or target.global_position.distance_to(player.global_position)>REACH+2.0:
		return
	var before: Dictionary = fights.get(peer,{})
	if not before.is_empty() and (loose or before.get("foe")!=target):
		if loose:
			return
		_end(peer,"")
	var info := {"gentle":gentle,"loose":loose}
	if loose:
		world.crime.struck_first(peer,target)
	if before.get("foe")==target and before.has("hp"):
		info.hp = before.hp
		info.most = before.most
	if target is Citizen:
		for other in fights.values():
			if other.get("foe")==target:
				info.most = other.most
				info.hp = other.hp
		if not info.has("hp"):
			info.most = most if most>0.0 else float(target.get_meta("brawn")) if target.has_meta("brawn") else 200.0 if target.has_meta("boxer") else 124.0 if target.has_meta("gang") or target.has_meta("psycho") else 150.0 if target.response_uniform in ["swat","military","fbi"] else 118.0 if target.uniform else 100.0
			info.hp = info.most
		info.name = str(target.profile.get("owner","Gegner"))
		info.held = fair(target)
		info.skill = skill if skill>=0.0 else float(target.get_meta("skill")) if target.has_meta("skill") else 0.85 if target.has_meta("boxer") else 0.55 if target.has_meta("gang") else 0.66 if target.response_uniform in ["swat","military","fbi"] else 0.48 if target.uniform else 0.25+0.02*float(posmod(target.get_instance_id(),10))
	else:
		info.name = str(target.appearance.get("name","Mitspieler"))
		info.held = false
		info.rival = target.get_multiplayer_authority()
	_open(peer,path,info)
	if not multiplayer.get_peers().is_empty():
		_open.rpc(peer,path,info)


@rpc("authority","call_remote","reliable")
func _open(peer: int, path: NodePath, info: Dictionary) -> void:
	var target := world.get_node_or_null(path) as Node3D
	if not target:
		return
	var entry := info.duplicate()
	entry.foe = target
	entry.beat = {"kind":"rest","type":KICK,"side":1,"since":_now(),"secs":1.1}
	entry.guard = "mid"
	entry.hint = ""
	entry.turn = 1.0
	entry.at = target.global_position
	fights[peer] = entry
	if peer==multiplayer.get_unique_id() and info.get("loose",false):
		me().gear.notice("Du wirst angegriffen: Schlag zurück oder drück [%s] für den Kampfmodus." % Bindings.display_name(&"reload"))
	elif peer==multiplayer.get_unique_id():
		_idle()
		stamina = maxf(stamina,0.6)
		Sounds.play_effect(world,&"cloth",-8.0,0.8)
		_panel.show()


## Host: Der erste Schlag außerhalb des Kampfmodus. Er kostet den Gegner fast nichts und eröffnet den Kampf.
func open_with(peer: int, actor: Citizen, heavy: bool, item: StringName) -> void:
	_begin(peer,world.get_path_to(actor))
	if not fights.has(peer) or fights[peer].get("foe")!=actor:
		return
	var entry: Dictionary = fights[peer]
	entry.hp = maxf(1.0,float(entry.hp)-(6.0 if heavy else 3.5)*minf(1.6,Arms.boost(item,1,HOOK)))
	_mark(peer,"hit",OVER if heavy else HOOK,1,entry.hp)
	_set_beat(peer,"stagger",0,0,0.45 if heavy else 0.25)
	world.population.actor_hurt(actor,peer)


## Host: Ein Spieler schlägt einen anderen. Nur wer zuschlägt, ist im Kampfmodus.
func square_off(one: CharacterBody3D, two: CharacterBody3D) -> void:
	var peer: int = one.get_multiplayer_authority()
	if not locked(peer) and one.car_pose<0.03 and two.health>0:
		_begin(peer,world.get_path_to(two))


## Was der Spieler gerade in der Hand hat.
static func _held(player: Node3D) -> StringName:
	return player.gear.held_item if is_instance_valid(player.gear) else player.model._carried_id


func leave(player: CharacterBody3D) -> void:
	var peer := player.get_multiplayer_authority()
	if not fights.has(peer) or fights[peer].get("gentle",false):
		return
	if multiplayer.is_server():
		_end(peer,"")
	else:
		_ask_leave.rpc_id(1)
		_clear(peer)


@rpc("any_peer","call_remote","reliable")
func _ask_leave() -> void:
	if multiplayer.is_server():
		_end(multiplayer.get_remote_sender_id(),"")


func _end(peer: int, why: String) -> void:
	var entry: Dictionary = fights.get(peer,{})
	if entry.is_empty():
		return
	var foe: Variant = entry.get("foe")
	_clear(peer)
	if not multiplayer.get_peers().is_empty():
		_clear.rpc(peer)
	if why=="won":
		won.emit(peer)
	elif why=="lost":
		lost.emit(peer)
	elif entry.held and is_instance_valid(foe) and foe is Citizen and foe.health>0 and foe.ko==0 and foe.reports_to_police() and entry.hp<entry.most:
		world.knockout.scare(foe,peer)


@rpc("authority","call_remote","reliable")
func _clear(peer: int) -> void:
	var entry: Dictionary = fights.get(peer,{})
	fights.erase(peer)
	if not entry.is_empty() and is_instance_valid(entry.get("foe")) and entry.foe is Citizen:
		if not fights.values().any(func(other): return other.get("foe")==entry.foe):
			if _dolls.has(entry.foe) and float(entry.get("hp",1.0))>0.0:
				_lift(entry.foe)
			entry.foe.low = 0.0
			if is_instance_valid(entry.foe.body) and Arms.of_actor(entry.foe)!=&"":
				entry.foe.body.set_carried_item(&"")
		entry.foe.brawl = Vector3.ZERO
		entry.foe.nameplate.show()
		entry.foe.brawl_low = 0.0
	if peer==multiplayer.get_unique_id():
		_idle()
		if _panel:
			_panel.hide()


func _now() -> float:
	return world.clock.seconds()


# ---------------------------------------------------------------- Eingabe

## Liegt der eigene Spieler gerade am Boden?
func floored() -> bool:
	return world.tumble.active(multiplayer.get_unique_id())


func input(event: InputEvent, gear: Node) -> bool:
	if mine() and floored():
		# Raus geht es immer, auch wenn man gerade einsteckt oder liegt.
		if event.is_action_pressed("reload"):
			leave(gear.player)
		return true
	if not mine():
		if event.is_action_pressed("reload") and gear._can_use_fists() and (gear.held_item==&"" or Arms.has(gear.held_item)):
			begin(gear.player)
			return true
		return false
	if event.is_action_pressed("reload"):
		leave(gear.player)
		return true
	if event is InputEventMouseMotion:
		motion(event.relative)
		return true
	for hand in 2:
		var action: StringName = [&"fire",&"aim_weapon"][hand]
		if event.is_action(action):
			if event.is_action_pressed(action) and _swing.is_empty():
				grab = hand
				drag = Vector2.ZERO
				_trail.clear()
				_load = ""
				_pull = {"side":0.0,"low":0.0,"top":0.0}
			elif event.is_action_released(action) and grab==hand:
				grab = -1
			return true
	if event.is_action("interact"):
		if event.is_action_pressed("interact") or event.is_action_released("interact"):
			_set_guard(event.is_pressed())
		return true
	if event.is_action("kick"):
		if event.is_action_pressed("kick"):
			kick()
		return true
	if event.is_action_pressed("lean_far"):
		slip()
		return true
	if event.is_action("toggle_camera"):
		if event.is_action_pressed("toggle_camera"):
			ember()
		return true
	for i in 3:
		if event.is_action([&"select_primary",&"select_secondary",&"select_throwable"][i]):
			if event.is_pressed() and not event.is_echo():
				_take_style(Kuro.STYLES.keys()[i])
			return true
	return event.is_action("inspect_weapon") or event.is_action("zoom_in") or event.is_action("zoom_out")


func motion(relative: Vector2) -> void:
	if guard:
		aim = (aim+relative*0.011).limit_length(1.0)
		return
	if grab<0 or not _swing.is_empty():
		return
	var now := Time.get_ticks_msec()*0.001
	var swept := Vector2.ZERO
	for step in _trail:
		swept += step[1]
	if swept.y*relative.y<0.0 and absf(swept.y)>8.0 or swept.x*relative.x<0.0 and absf(swept.x)>8.0:
		# Umgekehrt: Der Ruck zählt erst ab hier.
		_trail.clear()
	drag = (drag+relative*0.006).limit_length(1.0)
	# Wer langsam zurückgeht, verliert die Spannung wieder; der schnelle Ruck nimmt sie mit.
	var now_at := {"side":drag.x*(-1.0 if grab==0 else 1.0),"low":drag.y,"top":-drag.y}
	for key: String in _pull:
		_pull[key] = maxf(clampf(now_at[key],0.0,1.0),move_toward(_pull[key],maxf(0.0,now_at[key]),relative.length()*0.0016))
	_trail.append([now,relative])
	while not _trail.is_empty() and now-float(_trail[0][0])>FLICK_TIME:
		_trail.pop_front()
	var flick := Vector2.ZERO
	for step in _trail:
		flick += step[1]
	var type := -1
	if flick.length()>=FLICK and _wait<=0.0:
		if -flick.y>absf(flick.x)*0.85:
			type = UPPER if _load=="low" else -1
		elif flick.y>absf(flick.x)*0.85:
			type = OVER if _load=="top" else -1
		elif flick.x*(1.0 if grab==0 else -1.0)>0.0:
			type = HOOK
	if type<0:
		# Nur ziehen schlägt nicht, es holt aus: runter für den Aufwärtshaken, hoch für den Schlag von oben.
		if drag.y>LOAD:
			_load = "low"
		elif drag.y<-LOAD:
			_load = "top"
		return
	throw(type,grab,force(_pull[["","side","low","top"][type]]))


## Zugweite 0 bis 1 als Faktor für Schaden und Balance.
static func force(pulled: float) -> float:
	return lerpf(WEAK,FULL,clampf(pulled,0.0,1.0))


## Was die Anzeige gerade zeigt: Zugweite der Richtung, in die es geht.
func pulled() -> float:
	if not _swing.is_empty():
		return clampf(inverse_lerp(WEAK,FULL,float(_swing.power)),0.0,1.0) if _swing.type!=KICK else -1.0
	if grab<0:
		return -1.0
	if absf(drag.x)>absf(drag.y)*1.1:
		return _pull.side
	return _pull.top if drag.y<0.0 else _pull.low


func throw(type: int, hand: int, power: float) -> void:
	if _wait>0.0 or not _swing.is_empty() or guard and type!=KICK:
		return
	if guard:
		_set_guard(false)
	if stamina<0.12:
		power *= 0.5
	var item := _held(me()) if type!=KICK else &""
	var way: Dictionary = Kuro.STYLES[style]
	stamina = maxf(0.0,stamina-COST[type]*(0.7+power*0.3)*Arms.value(item,hand,"cost")*float(way.cost))
	_swing = {"type":type,"hand":hand,"t":0.0,"secs":SWING*[1.35,1.0,1.1,1.25][type]*Arms.value(item,hand,"pace")*float(way.get("pace",1.0)),"power":power,"sent":false,"from":pose().y-2.0 if pose().y>=2.0 else 0.0}
	grab = -1
	_trail.clear()
	_load = ""
	Sounds.play_effect(world,Arms.swing_sound(item,hand) if type!=KICK else &"swish",-7.0,randf_range(0.92,1.08) if type!=KICK else 0.7)


## Tritt nach vorn. Kostet viel Kraft, bringt den anderen aber fast aus dem Stand. Pariert er ihn, wankt man selbst.
func kick() -> void:
	if not floored() and grab<0:
		throw(KICK,1,1.0)


func _set_guard(on: bool) -> void:
	if guard==on:
		return
	guard = on
	aim = Vector2.ZERO
	_guard_since = _now()
	if on:
		grab = -1
	world.field_site.melee.guard(on)


## ALT: kurz wegtauchen, in die Richtung, in die man läuft, sonst nach hinten.
func slip() -> void:
	if _dodge_wait>0.0 or stamina<0.10:
		return
	dodge = DODGE
	_dodge_wait = 0.85
	stamina -= 0.10
	var player := me()
	var way := Input.get_vector("move_left","move_right","move_forward","move_back")
	var side := Input.get_axis("lean_left","lean_right")
	if side!=0.0:
		way = Vector2(side,0)
	if way.length()<0.2:
		way = Vector2(0,1)
	player.dash = Basis(Vector3.UP,player.facing_heading())*Vector3(way.x,0,way.y).normalized()*6.2
	Sounds.play_effect(world,&"cloth",-6.0,1.2)


# ---------------------------------------------------------------- Eigener Spieler

## Haltung der eigenen Hände: x = Hand (Größe = Art des Schlags), y = Reichweite, z = Deckung.
func pose() -> Vector3:
	if not _swing.is_empty():
		var share: float = _swing.t/_swing.secs
		var side := -1.0 if _swing.hand==0 else 1.0
		if _swing.type==KICK:
			var out := smoothstep(0.0,0.34,share)*(1.0-smoothstep(0.42,0.98,share))
			return Vector3(side*CODE[KICK],maxf(0.004,out*(0.85+_swing.power*0.25)),0.7)
		# Bis STRIKE läuft der Schlag vom Ausholen bis zum Treffer, danach zieht er durch.
		var from: float = _swing.get("from",0.0)
		var p := lerpf(from,Motion.HIT,pow(share/STRIKE,1.25)) if share<STRIKE else lerpf(Motion.HIT,1.0,(share-STRIKE)/(1.0-STRIKE))
		return Vector3(side*CODE[_swing.type],2.0+p,0.0)
	if guard:
		# z über 1,5: Deckung mit Höhe, siehe fight_motion.gd.
		return Vector3(aim.x,0.0,3.0+aim.y)
	if grab>=0 and intent()!="":
		# Die gehaltene Hand holt sichtbar aus, so weit wie gezogen ist.
		var type := HOOK if absf(drag.x)>absf(drag.y)*1.1 else OVER if _load=="top" else UPPER
		return Vector3((-1.0 if grab==0 else 1.0)*CODE[type],2.0+Motion.WIND*smoothstep(0.0,0.75,pulled()),0.0)
	return Vector3(0.0,0.0,0.8)


func _physics_process(delta: float) -> void:
	for actor in _dolls.keys():
		if not is_instance_valid(actor) or actor.health<=0:
			_lift(actor)
	for peer in tilts.keys():
		if not fights.has(peer):
			tilts[peer] = maxf(0.0,tilts[peer]-delta*0.2)
	if fights.is_empty() and not mine():
		_shake = 0.0
		stamina = minf(1.0,stamina+delta*0.25)
		return
	if mine():
		_drive(delta)
	elif fights.has(multiplayer.get_unique_id()):
		_endure(delta)
	if multiplayer.is_server():
		for peer in fights.keys():
			_referee(peer)
		_sync -= delta
		if _sync<=0.0 and not multiplayer.get_peers().is_empty():
			_sync = 0.1
			for peer in fights:
				var foe: Node3D = _foe(fights[peer])
				if foe is Citizen and fights[peer].held:
					_where.rpc(peer,foe.global_position)


@rpc("authority","call_remote","unreliable")
func _where(peer: int, at: Vector3) -> void:
	if fights.has(peer) and at.is_finite():
		fights[peer].at = at


## Jemand schlägt auf den eigenen Spieler ein, ohne dass der im Kampfmodus ist.
func _endure(delta: float) -> void:
	var player := me()
	var entry: Dictionary = fights[multiplayer.get_unique_id()]
	var foe: Node3D = _foe(entry)
	stamina = minf(1.0,stamina+delta*0.12)
	_shake = 0.0
	if player and foe:
		_arrive(player,foe,entry)


## Schlag des Gegners kommt an.
func _arrive(player: CharacterBody3D, foe: Node3D, entry: Dictionary) -> void:
	var beat: Dictionary = entry.beat
	if beat.kind=="wind" and not beat.get("done",false) and _now()-float(beat.since)>=float(beat.secs):
		beat.done = true
		_incoming(player,foe,entry,int(beat.type),int(beat.side))


func _drive(delta: float) -> void:
	var player := me()
	if floored():
		_swing = {}
		grab = -1
		drag = Vector2.ZERO
		if guard:
			_set_guard(false)
	var entry: Dictionary = fights[multiplayer.get_unique_id()]
	var foe: Node3D = _foe(entry)
	if not player or not foe or not player.gear._can_use_fists() and not floored():
		if player:
			entry.gentle = false
			leave(player)
		return
	_wait = maxf(0.0,_wait-delta)
	_dodge_wait = maxf(0.0,_dodge_wait-delta)
	dodge = maxf(0.0,dodge-delta)
	_shake = maxf(0.0,_shake-delta*3.0)
	if guard and not Input.is_action_pressed("interact") and not has_meta("test"):
		_set_guard(false)
	stamina = minf(1.0,stamina+delta*(0.17 if guard else 0.12 if _swing.is_empty() and grab<0 else 0.0))
	# Blick auf den Gegner
	var chest: Vector3 = foe.global_position+Vector3.UP*(0.18 if foe_down(entry) and foe is Citizen else 1.28-0.35*float(foe.brawl_low) if foe is Citizen else -0.1 if foe_down(entry) else 0.42)
	var eye: Vector3 = player.camera.global_position
	var way := chest-eye
	var share := 1.0-exp(-11.0*delta)
	player._view_yaw = lerp_angle(player._view_yaw,atan2(-way.x,-way.z),share)
	player.camera.rotation.x = lerpf(player.camera.rotation.x,clampf(atan2(way.y,Vector2(way.x,way.z).length()),-1.15,0.7)+sin(_shake*31.0)*0.03*_shake,share)
	player._sync_cameras()
	_punch = _punch.lerp(Vector3.ZERO,1.0-exp(-13.0*delta))
	player.camera.h_offset = _punch.x
	player.camera.v_offset = _punch.y
	player.punch_roll = _punch.z
	_hold = maxf(0.0,_hold-delta)
	if not _swing.is_empty():
		# Trifft es, bleibt der Schlag einen Wimpernschlag stecken.
		_swing.t += delta*(0.06 if _hold>0.0 else 1.0)
		if not _swing.sent and _swing.t>=_swing.secs*0.33:
			_swing.sent = true
			if entry.held or entry.has("rival"):
				if multiplayer.is_server():
					_land(multiplayer.get_unique_id(),_swing.type,_swing.hand,_swing.power)
				else:
					_ask_land.rpc_id(1,_swing.type,_swing.hand,_swing.power)
			else:
				# Bewaffnete und Polizei: ein normaler Schlag wie außerhalb des Kampfmodus.
				world.field_site.melee.strike(eye.direction_to(chest),_swing.power>1.0)
		if _swing.is_empty():
			# Mit diesem Schlag war der Kampf vorbei.
			return
		if _swing.t>=_swing.secs:
			_swing = {}
			_wait = 0.10+(0.16 if stamina<0.15 else 0.0)
			drag = Vector2.ZERO
	elif grab>=0:
		pass
	else:
		drag = drag.lerp(Vector2.ZERO,1.0-exp(-9.0*delta))
	_hint_at(intent())
	_arrive(player,foe,entry)
	_panel.queue_redraw()


## Der Gegner sieht, wohin die Hand geht. Beim Gast erfährt es der Host.
func _hint_at(key: String) -> void:
	if key==_told:
		return
	_told = key
	if multiplayer.is_server():
		if fights.has(multiplayer.get_unique_id()):
			fights[multiplayer.get_unique_id()].hint = key
	else:
		_ask_hint.rpc_id(1,key)


@rpc("any_peer","call_remote","reliable")
func _ask_hint(key: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and fights.has(peer) and (key=="" or key=="mid" or SECTORS.has(key)):
		fights[peer].hint = key


## Seite aus Sicht des Spielers: -1 von links, 1 von rechts, 0 gerade.
func verdict(type: int, side: int, lean: float) -> String:
	if floored():
		return "hit"
	if dodge>0.0:
		return "dodged"
	match type:
		KICK:
			if absf(lean)>0.55:
				return "dodged"
			return "blocked" if guard and absf(aim.x)<0.5 and absf(aim.y)<0.5 else "hit"
		HOOK:
			if lean*side<-0.55:
				return "dodged"
			return "blocked" if guard and aim.x*side>0.30 and absf(aim.y)<0.8 else "hit"
		OVER:
			if absf(lean)>0.55:
				return "dodged"
			return "blocked" if guard and aim.y<-0.35 else "hit"
	if lean*side<-0.55:
		return "dodged"
	return "blocked" if guard and aim.y>0.35 and aim.x*side>-0.35 else "hit"


func _incoming(player: CharacterBody3D, foe: Node3D, entry: Dictionary, type: int, side: int) -> void:
	if (foe.global_position-player.global_position).slide(Vector3.UP).length()>RANGE:
		return
	var result := verdict(type,side,player.tilt)
	if result=="hit" and not mine() and not floored() and player.gear.fists._guard:
		# Außerhalb des Kampfmodus: der einfache Block mit der rechten Maustaste.
		result = "blocked"
	# Einen Tritt pariert man mit den Armen in der Mitte, das bringt ihn selbst ins Wanken.
	var parried := result=="blocked" and type==KICK
	var perfect := result=="blocked" and (parried or _now()-_guard_since<PARRY)
	match result:
		"hit":
			_shake = 1.0
			stamina = maxf(0.0,stamina-0.06)
			_swing = {}
			_wait = 0.18
			grab = -1
			var arm: StringName = Arms.of_actor(foe) if foe is Citizen and type!=KICK else &""
			if type==KICK:
				player.dash = (player.global_position-foe.global_position).slide(Vector3.UP).normalized()*4.6
			var loss := roundi(HURT[type]*(1.0+(Arms.boost(arm,1,type)-1.0)*0.55)*float(Kuro.STYLES[style].hurt))
			stoke(-0.07)
			Sounds.play_effect(world,Arms.hit_sound(arm,1),-3.0,randf_range(0.92,1.06))
			_jolt_view(type,0 if side>0 else 1,1.5)
			if entry.get("gentle",false) and world.intro.phase!="fight" and player.health-loss<14:
				# Boxring: Wer nicht mehr kann, verliert, stirbt aber nicht.
				player.hud.show_hit(loss,foe.global_position,0)
				_fell()
			elif entry.get("gentle",false) and player.health-loss<1:
				# Intro: Einen Lebenspunkt behält man immer, der Kampf ist nicht zu verlieren.
				player.hud.show_hit(loss,foe.global_position,0)
				if player.health>1:
					player.apply_damage(player.health-1,foe.global_position,&"",&"head")
			else:
				player.apply_damage(loss,foe.global_position,&"",&"torso" if type==KICK else &"head")
			_bleed_me(type,side)
			if _sway(type,Arms.value(arm,1,"shove") if arm!=&"" else 1.0,player.global_position-foe.global_position):
				return
			_say(["Tritt kassiert – Block in der Mitte pariert ihn","Haken kassiert – Block zur richtigen Seite führen","Aufwärtshaken kassiert – Block nach unten führen","Von oben – Block nach oben führen oder ausweichen"][type])
		"blocked":
			if Arms.trait_of(_held(player),1,"gong"):
				# Die Pfanne fängt alles ab, ihm brummt der Arm.
				Sounds.play_effect(world,&"pan_gong",-8.0,randf_range(0.95,1.12))
				_ring_out.rpc_id(1)
			else:
				stamina = maxf(0.0,stamina-0.05)
				var mine_held := _held(player)
				if Arms.metal(mine_held) and type!=KICK and foe is Citizen and Arms.metal(Arms.of_actor(foe)):
					_clash(player.global_position.lerp(foe.global_position,0.42)+Vector3.UP*(0.45-0.3*aim.y),1.0)
				else:
					Sounds.play_effect(world,&"blade_hit" if Arms.blade(mine_held) else &"club_hit" if Arms.has(mine_held) else &"fist_hit",-11.0,1.25)
			player.gear.rig.jar = 1.0
			_jolt_view(type,0 if side>0 else 1,0.55)
			player.hud.confirm_hit(&"parry" if perfect else &"blocked")
			stoke(0.15 if perfect else 0.04)
			_say("Tritt pariert – er wankt!" if parried else "Perfekt geblockt!" if perfect else "Geblockt")
		"dodged":
			Sounds.play_effect(world,&"swish",-10.0,0.85)
			_say("Ausgewichen")
			stoke(0.07)
	if result!="hit":
		if multiplayer.is_server():
			_answered(multiplayer.get_unique_id(),result=="dodged" or perfect,parried,result=="blocked",perfect)
		else:
			_ask_answered.rpc_id(1,result=="dodged" or perfect,parried,result=="blocked",perfect)


## Der Schläger hat danach Blut an den Knöcheln.
@rpc("any_peer","call_local","unreliable")
func _red_fist(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player:
		player.model.batter(0.0,0.0,player.model.bloody_fists+0.10)


func _say(text: String) -> void:
	_said = text
	_said_until = _now()+1.3


func _fell() -> void:
	if multiplayer.is_server():
		_end(multiplayer.get_unique_id(),"lost")
	else:
		_ask_fell.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_fell() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and fights.has(peer) and fights[peer].get("gentle",false):
		_end(peer,"lost")


@rpc("any_peer","call_remote","reliable")
func _ask_answered(open: bool, parried := false, held := false, perfect := false) -> void:
	if multiplayer.is_server():
		_answered(multiplayer.get_remote_sender_id(),open,parried,held,perfect)


## Danebengeschlagen oder perfekt geblockt: Der Gegner steht kurz offen.
func _answered(peer: int, open: bool, parried := false, held := false, perfect := false) -> void:
	if held and _bite(peer,perfect):
		return
	if open and fights.has(peer) and not fights[peer].has("rival") and fights[peer].beat.kind!="down":
		if parried:
			fights[peer].tilt = minf(1.0,float(fights[peer].get("tilt",0.0))+0.34)
			_mark(peer,"parried",KICK,1,fights[peer].hp)
		_set_beat(peer,"stagger",0,0,0.75)


## Host: Mit einer Klinge geblockt, der Angreifer schlägt sich daran auf. true, wenn es ihn erledigt.
func _bite(peer: int, perfect: bool) -> bool:
	var entry: Dictionary = fights.get(peer,{})
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if entry.is_empty() or entry.has("rival") or not player or not Arms.blade(_held(player)):
		return false
	var actor: Variant = entry.get("foe")
	var now := _now()
	# Ein Schlag, ein Schnitt, egal was der andere Rechner meldet.
	if not is_instance_valid(actor) or not actor is Citizen or now<float(entry.get("bite",0.0)):
		return false
	entry.bite = now+0.35
	var armed: bool = Arms.has(Arms.of_actor(actor)) and entry.beat.type!=KICK
	entry.hp = maxf(0.0,float(entry.hp)-minf((15.0 if perfect else 9.0)*(0.5 if armed else 1.0),float(entry.most)/7.0))
	_mark(peer,"cut",HOOK,1,entry.hp)
	_cut(world.get_path_to(actor),0.05)
	if not multiplayer.get_peers().is_empty():
		_cut.rpc(world.get_path_to(actor),0.05)
	world.population.actor_hurt(actor,peer)
	if entry.hp>0.0:
		return false
	_end(peer,"won")
	actor.last_attacker = peer
	if actor.has_meta("boxer"):
		world.knockout.knock(actor,peer)
	else:
		_stab(actor,peer,player.global_position)
	return true


## Metall auf Metall.
func _clash(at: Vector3, loud: float) -> void:
	Motion.sparks(world,at)
	Sounds.play_at(world,&"clash",at,26.0,-4.0 if loud>0.6 else -9.0,randf_range(0.94,1.08))


# ---------------------------------------------------------------- Host: Treffer am Gegner

@rpc("any_peer","call_remote","reliable")
func _ask_land(type: int, hand: int, power: float) -> void:
	if multiplayer.is_server() and type in [KICK,HOOK,UPPER,OVER] and hand in [0,1] and is_finite(power):
		_land(multiplayer.get_remote_sender_id(),type,hand,clampf(power,0.2,FULL))


func _land(peer: int, type: int, hand: int, power: float) -> void:
	var entry: Dictionary = fights.get(peer,{})
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if entry.is_empty() or not player:
		return
	var foe: Node3D = _foe(entry)
	var item := _held(player) if type!=KICK else &""
	if not foe or (foe.global_position-player.global_position).slide(Vector3.UP).length()>RANGE+(0.40 if type==KICK else 0.15)+Arms.value(item,hand,"reach",0.0):
		return
	var boost := Arms.harm(item,hand,type)
	var burn: bool = Arms.in_hand(item,hand).get("burn",false)
	if burn:
		_zap(peer,world.get_path_to(foe))
		if not multiplayer.get_peers().is_empty():
			_zap.rpc(peer,world.get_path_to(foe))
	if entry.has("rival"):
		# Linke Hand kommt beim Gegenüber von rechts.
		var side := 0 if type==KICK else (1 if hand==0 else -1)
		if int(entry.rival)==multiplayer.get_unique_id():
			_struck(peer,type,side,power*boost)
		else:
			_struck.rpc_id(int(entry.rival),peer,type,side,power*boost)
		world.field_site.melee._last_fist_hit[int(entry.rival)] = {"attacker":peer,"expires":Time.get_ticks_msec()+700}
		return
	var actor := foe as Citizen
	var beat: Dictionary = entry.beat
	var lying: bool = beat.kind=="down"
	var stopped: bool = beat.kind not in ["stagger","down","slip"] and entry.guard==sector(type,-1 if hand==0 else 1).get_slice("_",0)
	var slipped: bool = beat.kind=="slip" and _now()-float(beat.since)<SLIP and (type in [KICK,OVER] or int(beat.side)*(-1 if hand==0 else 1)<0)
	if slipped:
		_mark(peer,"missed",type,hand,entry.hp)
		# Wer ins Leere schlägt, bekommt oft gleich etwas zurück.
		entry.counter = randf()<0.30+float(entry.skill)*0.4
		return
	var missed: bool = beat.kind=="rest" and not stopped and randf()<float(entry.skill)*0.16 and type!=KICK
	entry.habit = sector(type,-1 if hand==0 else 1).get_slice("_",0)
	if missed:
		_mark(peer,"missed",type,hand,entry.hp)
		return
	var loss: float = POWER[type]*power*boost
	if stopped:
		loss *= 0.60 if burn or Arms.trait_of(item,hand,"shock") else 0.50 if Arms.trait_of(item,hand,"crush") else 0.15
	elif beat.kind in ["wind","stagger","down","slip"]:
		loss *= 1.35
	# Auch der beste Treffer nimmt höchstens ein Sechstel: Niemand geht nach zwei, drei Schlägen zu Boden.
	loss = minf(loss,float(entry.most)/6.0)*world.stims.fists(peer)
	loss *= float(Kuro.STYLES[_styles_of.get(peer,"raufer")].harm)
	if entry.get("ember",false):
		entry.ember = false
		loss += float(entry.most)*0.34
	entry.hp = maxf(0.0,float(entry.hp)-loss)
	actor.reaction = 0.0 if lying else 0.30
	var tilt: float = entry.get("tilt",0.0)
	var topples: bool = tilt>=1.0 and not stopped and not lying
	if not lying:
		entry.tilt = minf(1.0,tilt+SHOVE[type]*power*Arms.value(item,hand,"shove")*((0.55 if Arms.trait_of(item,hand,"crush") else 0.2) if stopped else 1.0))
	if Arms.trait_of(item,hand,"shock") and type!=KICK:
		_spark(world.get_path_to(actor))
		if not multiplayer.get_peers().is_empty():
			_spark.rpc(world.get_path_to(actor))
	if Arms.trait_of(item,hand,"bleed") and not stopped:
		entry.bleed = _now()+BLEED_TIME
	_mark(peer,"blocked" if stopped else "hit",type,hand,entry.hp)
	if stopped and type==KICK:
		if peer==multiplayer.get_unique_id():
			_parried()
		else:
			_parried.rpc_id(peer)
	if not stopped:
		preload("res://county_cries.gd").give(actor,"schlag")
		world.population.actor_hurt(actor,peer)
		if entry.hp<=0.0:
			actor.health = mini(actor.health,10) if actor.has_meta("boxer") else actor.health
			var from: Vector3 = player.global_position
			_end(peer,"won")
			actor.last_attacker = peer
			actor.reaction = 0.63
			actor.knock = (actor.global_position-from).slide(Vector3.UP).normalized()*2.2
			if Arms.blade(item,hand) and not actor.has_meta("boxer"):
				_stab(actor,peer,from)
			else:
				world.knockout.knock(actor,peer)
			return
		if Arms.blade(item,hand):
			_cut(world.get_path_to(actor),0.05)
			if not multiplayer.get_peers().is_empty():
				_cut.rpc(world.get_path_to(actor),0.05)
		if topples:
			var push: Vector3 = (actor.global_position-player.global_position).slide(Vector3.UP).normalized()
			if type==HOOK:
				push = (push+push.cross(Vector3.UP)*(0.6 if hand==0 else -0.6)).normalized()
			_topple(actor,push*5.4+Vector3.UP*2.0)
		elif not lying and (beat.kind!="wind" or power*POWER[type]>9.5):
			_set_beat(peer,"stagger",0,0,0.60 if type==KICK else 0.55+0.15*power if Arms.trait_of(item,hand,"shock") else 0.22+0.10*power)


const BLEED_TIME := 4.0


@rpc("authority","call_remote","unreliable")
func _spark(path: NodePath) -> void:
	var foe := world.get_node_or_null(path) as Node3D
	if not foe:
		return
	for i in 3:
		var at := foe.global_position+Vector3(randf_range(-0.2,0.2),1.0+i*0.18,randf_range(-0.2,0.2))
		world.extras._zap(at,at+Vector3(randf_range(-0.3,0.3),randf_range(-0.3,0.3),randf_range(-0.3,0.3)))
	Sounds.play_at(world,&"prod_zap",foe.global_position+Vector3.UP,18.0,-7.0,randf_range(0.95,1.1))


## Schlag auf die Pfanne: Der Gegner verliert Balance.
@rpc("any_peer","call_local","reliable")
func _ring_out() -> void:
	var peer := multiplayer.get_remote_sender_id()
	var entry: Dictionary = fights.get(peer if peer>0 else multiplayer.get_unique_id(),{})
	if multiplayer.is_server() and not entry.is_empty() and not entry.has("rival"):
		entry.tilt = minf(1.0,float(entry.get("tilt",0.0))+0.24)


## Der eigene Tritt wurde abgefangen: Man steht auf einem Bein da und wankt.
@rpc("any_peer","call_remote","reliable")
func _parried() -> void:
	var player := me()
	if not player or not mine():
		return
	_swing = {}
	_wait = 0.55
	stamina = maxf(0.0,stamina-0.10)
	Sounds.play_effect(world,&"object_impact",-6.0,1.5)
	var foe: Node3D = _foe(fights[multiplayer.get_unique_id()])
	if not _sway(KICK,0.55,player.global_position-foe.global_position if foe else Vector3.BACK):
		_say("Dein Tritt wurde pariert!")


## Der Laser der Uhr blitzt beim Treffer mit der Linken auf.
@rpc("authority","call_remote","unreliable")
func _zap(peer: int, path: NodePath) -> void:
	var foe := world.get_node_or_null(path) as Node3D
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if foe and player:
		var at := foe.global_position+Vector3.UP*(1.2 if foe is Citizen else 0.35)
		world.laser.flash(peer,at,0.22)


## Mit der Klinge endet es nicht mit einer Ohnmacht.
func _stab(actor: Citizen, peer: int, from: Vector3) -> void:
	actor.wound_power = 1
	actor.wound_point = actor.global_position+Vector3.UP*1.12
	actor.by_hand = true
	actor.suffer(maxi(actor.health,200),from,peer,1.6)
	actor.by_hand = false
	world.field_site.hit_feedback(peer,&"melee")
	if actor.health==0:
		world.crime.force_mask(peer)
		world.crime.killed(peer,actor.uniform,actor.global_position)


## Schnitt: mehr Blut als bei einer Faust.
@rpc("authority","call_remote","unreliable")
func _cut(path: NodePath, amount: float) -> void:
	var actor := world.get_node_or_null(path) as Citizen
	if actor:
		actor.stain(amount)
		world.gore.hit(actor.global_position+Vector3.UP*1.15,-actor.global_basis.z,1)


func _mark(peer: int, kind: String, type: int, hand: int, hp: float) -> void:
	_marked(peer,kind,type,hand,hp,float(fights[peer].get("tilt",0.0)))
	if not multiplayer.get_peers().is_empty():
		_marked.rpc(peer,kind,type,hand,hp,float(fights[peer].get("tilt",0.0)))


@rpc("authority","call_remote","reliable")
func _marked(peer: int, kind: String, type: int, hand: int, hp: float, tilt: float) -> void:
	var entry: Dictionary = fights.get(peer,{})
	if entry.is_empty():
		return
	var took := roundi(float(entry.get("hp",hp))-hp)
	entry.hp = hp
	entry.tilt = tilt
	var doll: Variant = _dolls.get(entry.get("foe"))
	if is_instance_valid(doll) and doll.torso():
		# Schläge auf den Liegenden rütteln ihn durch.
		var source := world.players.get_node_or_null(str(peer)) as Node3D
		var shove: Vector3 = (doll.torso().global_position-source.global_position).slide(Vector3.UP).normalized()*1.1 if source else Vector3.ZERO
		doll.torso().linear_velocity += shove+Vector3.UP*0.7
	var foe: Node3D = _foe(entry)
	var striker := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var used: StringName = _held(striker) if striker and type!=KICK else &""
	entry.jolt = {"type":type,"hand":hand,"since":_now(),"soft":kind!="hit","push":clampf(Arms.value(used,hand,"shove"),0.8,2.4)}
	if kind=="cut":
		if foe:
			Sounds.play_at(world,&"blade_hit",foe.global_position+Vector3.UP*1.2,16.0,-6.0,randf_range(1.05,1.2))
			Motion.slash(world,foe.global_position+Vector3.UP*1.2,Motion.UPPER,1.0)
		if peer==multiplayer.get_unique_id():
			_say("Er schlägt in deine Klinge!")
		return
	if foe:
		if type!=KICK and kind!="missed" and striker and Arms.trait_of(_held(striker),hand,"gong"):
			Sounds.play_at(world,&"pan_gong",foe.global_position+Vector3.UP*1.4,22.0,-5.0 if kind=="hit" else -13.0,randf_range(0.92,1.15))
		if kind=="missed":
			Sounds.play_at(world,&"swish",foe.global_position,9.0,-8.0,0.9)
		else:
			var spot: Vector3 = foe.global_position+Vector3.UP*(1.35 if foe is Citizen else 0.45)
			if kind=="blocked" and Arms.metal(used) and not Arms.in_hand(used,hand).is_empty() and foe is Citizen and Arms.metal(Arms.of_actor(foe)):
				_clash(spot-(foe.global_position-striker.global_position).normalized()*0.35,0.8)
			else:
				Sounds.play_at(world,Arms.hit_sound(used,hand),spot,18.0,-12.0 if kind=="blocked" else -1.0,1.25 if kind=="blocked" else randf_range(0.93,1.07))
			if kind=="hit" and Arms.blade(used,hand):
				Motion.slash(world,spot-Vector3.UP*0.12,CODE[type],-1.0 if hand==0 else 1.0)
	if kind=="hit" and foe is Citizen:
		_bleed_foe(peer,foe,type,hand,1.0-hp/maxf(1.0,float(entry.get("most",60.0))))
	if peer==multiplayer.get_unique_id():
		if kind=="hit":
			var strong := clampf(0.55+Arms.value(used,hand,"shove")*0.35,0.7,1.35)
			_hold = 0.055+0.035*strong
			_jolt_view(type,hand,strong)
			striker.gear.rig.jar = 0.55
			stoke(0.085)
		elif kind=="blocked":
			_hold = 0.05
			striker.gear.rig.jar = 1.0
		if kind=="hit":
			world.field_site.hit_feedback(peer,&"melee")
		if kind=="parried":
			return
		_say("Er liegt – drauf!" if foe_down(entry) else "Er taumelt – der nächste Treffer haut ihn um!" if kind=="hit" and tilt>=1.0 else {"hit":["Tritt!","Haken!","Aufwärtshaken!","Von oben!"][type],"blocked":"Er blockt","missed":"Er weicht aus"}[kind]+("  −%d" % took if took>0 else ""))


# ---------------------------------------------------------------- Blut

## Nur Bild, auf jedem Rechner. worn: wie viel Kraft der Gegner schon verloren hat.
func _bleed_foe(peer: int, foe: Citizen, type: int, hand: int, worn: float) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player:
		return
	var way: Vector3 = (foe.global_position-player.global_position).slide(Vector3.UP).normalized()
	if is_instance_valid(foe.body) and foe.body.has_method("batter"):
		if type!=KICK:
			foe.body.batter(clampf(0.10+worn*0.95,0.0,1.0),clampf(worn*1.1,0.0,1.0),0.35*worn)
			player.model.batter(0.0,0.0,clampf(player.model.bloody_fists+0.09,0.0,1.0))
		_spatter(foe.body._head,way,type,hand,worn)
	if type!=KICK and worn>0.35:
		foe.stain(0.03)


# ---------------------------------------------------------------- Balance

## Eigene Balance nach einem Treffer. Voll geladen wirft der nächste um: true.
func _sway(type: int, power: float, way: Vector3) -> bool:
	var peer := multiplayer.get_unique_id()
	if floored() or me().health<=0:
		return false
	var tilt: float = tilts.get(peer,0.0)
	var fell := tilt>=1.0
	tilts[peer] = 0.0 if fell else minf(1.0,tilt+SHOVE[type]*power*0.75)
	if not multiplayer.get_peers().is_empty():
		_set_tilt.rpc(peer,tilts[peer])
	if fell:
		_say("Umgehauen!")
		world.tumble.knock(way.slide(Vector3.UP).normalized()*5.2+Vector3.UP*1.9,0,&"",DOWN_TIME-1.0)
	elif tilts[peer]>=1.0:
		_say("Du taumelst – der nächste Treffer haut dich um!")
		return true
	return fell


@rpc("any_peer","call_remote","reliable")
func _set_tilt(peer: int, tilt: float) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from==peer and is_finite(tilt):
		tilts[peer] = clampf(tilt,0.0,1.0)


func foe_down(entry: Dictionary) -> bool:
	return world.tumble.active(int(entry.rival)) if entry.has("rival") else entry.beat.kind=="down"


## Balance des Gegners, 0 bis 1.
func foe_tilt(entry: Dictionary) -> float:
	return float(tilts.get(int(entry.rival),0.0)) if entry.has("rival") else float(entry.get("tilt",0.0))


## Host: Der Gegner fliegt um. Alle, die gegen ihn kämpfen, sehen ihn am Boden.
func _topple(actor: Citizen, push: Vector3) -> void:
	for peer in fights:
		if fights[peer].get("foe")==actor:
			fights[peer].tilt = 0.0
			_set_beat(peer,"down",0,0,DOWN_TIME)
	_fall(world.get_path_to(actor),push)
	if not multiplayer.get_peers().is_empty():
		_fall.rpc(world.get_path_to(actor),push)


@rpc("authority","call_remote","reliable")
func _fall(path: NodePath, push: Vector3) -> void:
	var actor := world.get_node_or_null(path) as Citizen
	if actor and push.is_finite():
		drop(actor,push)


## Auf diesem Rechner: Aus der Figur wird eine Ragdoll, bis _lift() sie wieder aufhebt.
func drop(actor: Citizen, push: Vector3) -> void:
	if _dolls.has(actor) or not is_instance_valid(actor.body):
		return
	actor.brawl = Vector3.ZERO
	var doll := Ragdoll.new()
	doll.set_meta("alive",true)
	world.add_child(doll)
	doll.top_level = true
	doll.build(actor.global_position,actor.rotation.y,Color("#537686"),push,Vector3.INF,actor.body)
	for body in doll._parts:
		body.linear_velocity = push*randf_range(0.85,1.1)
		body.continuous_cd = true
		body.linear_damp = 0.12
		body.angular_damp = 0.7
	doll.torso().angular_velocity = Vector3.UP.cross(push.slide(Vector3.UP)).normalized()*4.5
	actor.body.hide()
	_dolls[actor] = doll
	if mine() and fights[multiplayer.get_unique_id()].get("foe")==actor:
		_say("Umgeworfen – jetzt drauf!")
	Sounds.play_at(world,&"land",actor.global_position,18.0,-2.0,0.9)


## Puppe weg, Figur wieder da.
func _lift(actor: Variant) -> void:
	var doll: Variant = _dolls.get(actor)
	_dolls.erase(actor)
	if is_instance_valid(actor):
		if is_instance_valid(doll) and doll.torso() and multiplayer.is_server():
			_put_down(actor,doll.torso().global_position)
		if is_instance_valid(actor.body):
			actor.body.show()
	if is_instance_valid(doll):
		doll.queue_free()


## Richtung, in die der Kopf der Puppe zeigt: So dreht sich auch die liegende Figur.
static func heading(doll: Node3D) -> float:
	var up: Vector3 = doll.torso().global_basis.y.slide(Vector3.UP)
	return atan2(-up.x,-up.z) if up.length()>0.05 else 0.0


## Die Leiche übernimmt die Lage der Puppe, statt aus dem Stand umzufallen.
func hand_over(actor: Node3D, corpse: Node3D) -> void:
	var doll: Variant = _dolls.get(actor)
	if not is_instance_valid(doll):
		return
	var frames := {}
	for part in doll._parts:
		frames[part.get_meta("slot","")] = part.global_transform
	for part in corpse._parts:
		if frames.has(part.get_meta("slot","-")):
			part.global_transform = frames[part.get_meta("slot")]
			part.linear_velocity *= 0.25
			part.angular_velocity *= 0.2
	_lift(actor)


## Auf den Boden unter der Stelle, aber nie durch eine Wand.
func _put_down(actor: Citizen, at: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var here := actor.global_position
	var goal := at
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(here+Vector3.UP*0.4,Vector3(at.x,here.y+0.4,at.z),1))
	if not wall.is_empty():
		goal = wall.position+(here-at).slide(Vector3.UP).normalized()*0.35
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(goal.x,here.y+0.6,goal.z),Vector3(goal.x,here.y-2.5,goal.z),1))
	if not ground.is_empty():
		actor.global_position = ground.position+Vector3.UP*0.02


## Er liegt oder rappelt sich auf.
func _lie(actor: Citizen, entry: Dictionary, past: float, delta: float) -> void:
	actor.brawl = Vector3.ZERO
	actor.brawl_low = 0.0
	actor.nameplate.hide()
	var doll: Variant = _dolls.get(actor)
	if is_instance_valid(doll):
		if past<DOWN_TIME-RISE_TIME:
			if multiplayer.is_server():
				_put_down(actor,doll.torso().global_position)
			else:
				actor.global_position = actor.global_position.lerp(entry.at,1.0-exp(-10.0*delta))
				doll.torso().linear_velocity += (entry.at-doll.torso().global_position).slide(Vector3.UP)*minf(1.0,delta*8.0)
			return
		_lift(actor)
	actor.low = 1.0-smoothstep(DOWN_TIME-RISE_TIME,DOWN_TIME,past)
	actor.pose(delta,Vector3.ZERO,"Kämpft",false)


## Vom getroffenen Kopf weg in Schlagrichtung; erst Tropfen, später richtig viel.
func _spatter(head: Node3D, way: Vector3, type: int, hand: int, worn: float) -> void:
	var side := way.cross(Vector3.UP).normalized()*(1.0 if hand==0 else -1.0)
	var fly: Vector3 = way+Vector3.UP*0.25
	if type==HOOK:
		fly = way*0.45+side+Vector3.UP*0.2
	elif type==OVER:
		fly = way*0.7+Vector3.DOWN*0.4
	elif type==UPPER:
		fly = way*0.35+Vector3.UP*1.1
	elif type==KICK:
		if worn<0.4:
			return
		fly = -way+Vector3.UP*0.1
	var at: Vector3 = head.to_global(Vector3(0,0.11,-0.15))
	world.gore._spray(at,fly,5+roundi(worn*12.0)+(5 if type==OVER else 0),1.5+worn)
	if worn>0.15:
		var spot: Vector3 = at+fly.slide(Vector3.UP).normalized()*randf_range(0.25,0.9)
		world.gore.pool(Vector3(spot.x,head.global_position.y-1.3,spot.z),0.08+0.07*worn,1.5)


## Ich habe etwas ins Gesicht bekommen: Alle sehen es.
func _bleed_me(type: int, side: int) -> void:
	var player := me()
	if not player:
		return
	var more := 0.03 if type==KICK else 0.20 if type==OVER else 0.13
	_paint_bleed(player.get_multiplayer_authority(),type,side,clampf(player.model.gash+more,0.0,1.0))
	if not multiplayer.get_peers().is_empty():
		_show_bleed.rpc(player.get_multiplayer_authority(),type,side,player.model.gash)


@rpc("any_peer","call_remote","unreliable")
func _show_bleed(peer: int, type: int, side: int, gash: float) -> void:
	if multiplayer.get_remote_sender_id()==peer:
		_paint_bleed(peer,type,side,gash)


func _paint_bleed(peer: int, type: int, side: int, gash: float) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or not is_finite(gash):
		return
	player.model.batter(gash,gash*0.9)
	if type==KICK and gash<0.4:
		return
	if gash>0.3:
		player.model.stain(0.02)
	if peer==multiplayer.get_unique_id() and not player.third_person:
		# Vor der eigenen Kamera nur ein paar Tropfen, unterhalb der Augen.
		world.gore._spray(player.global_position+Vector3.UP*0.32-player.global_basis.z*0.42,-player.global_basis.z+Vector3.UP*0.1,4+roundi(gash*5.0),1.3)
	else:
		_spatter(player.model._head,player.model.global_basis.z,type if type!=KICK else HOOK,0 if side>0 else 1,gash)
	# Die Nase tropft weiter
	if gash>0.25:
		world.wounds._drips[peer] = {"until":Time.get_ticks_msec()+int(3000+9000*gash),"next":0,"at":Vector3.INF}


## Mitspieler schlägt mich.
@rpc("authority","call_remote","reliable")
func _struck(from: int, type: int, side: int, power: float) -> void:
	var player := me()
	var other := world.players.get_node_or_null(str(from)) as CharacterBody3D
	if not player or not other or player.health<=0:
		return
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading()).dot((other.global_position-player.global_position).slide(Vector3.UP).normalized())
	var result := verdict(type,side,player.tilt) if facing>0.2 else "hit"
	if result=="hit":
		_shake = 1.0
		player.apply_damage(roundi(HURT[type]*minf(power,2.6)*1.2),other.global_position,&"",&"torso" if type==KICK else &"head")
		_bleed_me(type,side)
		_sway(type,power,player.global_position-other.global_position)
		if type!=KICK:
			_red_fist.rpc(from)
		Sounds.play_effect(world,&"object_impact",-7.0,1.2)
		if not mine():
			player.gear.notice("%s geht auf dich los: R startet den Kampfmodus!" % str(other.appearance.get("name","Mitspieler")))
	elif result=="blocked":
		Sounds.play_effect(world,&"clash" if Arms.metal(_held(player)) else &"fist_hit",-9.0,1.15)
		player.gear.rig.jar = 1.0
		player.hud.confirm_hit(&"blocked")
		if Arms.blade(_held(player)):
			_nicked.rpc_id(from)
		if type==KICK:
			_say("Tritt pariert – er wankt!")
			_parried.rpc_id(from)


## Ich habe einem Mitspieler in die Klinge geschlagen.
@rpc("any_peer","call_remote","reliable")
func _nicked() -> void:
	var player := me()
	var other := world.players.get_node_or_null(str(multiplayer.get_remote_sender_id())) as CharacterBody3D
	if player and other and player.health>0 and _now()>_nick_at and other.global_position.distance_to(player.global_position)<RANGE+1.0 and Arms.blade(_held(other)):
		_nick_at = _now()+0.3
		player.apply_damage(6,other.global_position,&"",&"torso")
		_say("In die Klinge geschlagen!")


var _nick_at := 0.0


# ---------------------------------------------------------------- Host: der Gegner denkt

func holds(actor: Citizen) -> bool:
	if fights.is_empty() or actor.health<=0 or actor.ko!=0:
		return false
	for entry in fights.values():
		if entry.held and entry.foe==actor:
			return true
	return false


func _referee(peer: int) -> void:
	var entry: Dictionary = fights[peer]
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var foe: Node3D = _foe(entry)
	if not player or player.health<=0:
		_end(peer,"lost")
	elif not foe or foe.health<=0 or foe is Citizen and (foe.ko!=0 or is_instance_valid(foe.seated_car)):
		_end(peer,"won" if foe and foe.health>0 else "")
	elif float(entry.get("bleed",0.0))>_now() and _bled(peer,entry,foe):
		return
	elif entry.get("loose",false) and (foe.global_position.distance_to(player.global_position)>3.6 or player.has_drawn_firearm() or player.car_pose>0.03):
		_end(peer,"")
	elif foe.global_position.distance_to(player.global_position)>LEAVE+(20.0 if entry.get("gentle",false) else 0.0) or player.car_pose>0.03:
		_end(peer,"")


## Wunden vom Hackebeil: nimmt zweimal je Sekunde Kraft, bis zum letzten Rest, aber nicht darunter.
func _bled(peer: int, entry: Dictionary, foe: Node3D) -> bool:
	if _now()<float(entry.get("drip",0.0)) or not foe is Citizen:
		return false
	entry.drip = _now()+0.5
	entry.hp = maxf(1.0,float(entry.hp)-1.3)
	_dripped(peer,world.get_path_to(foe),entry.hp)
	if not multiplayer.get_peers().is_empty():
		_dripped.rpc(peer,world.get_path_to(foe),entry.hp)
	return false


@rpc("authority","call_remote","unreliable")
func _dripped(peer: int, path: NodePath, hp: float) -> void:
	if fights.has(peer):
		fights[peer].hp = hp
	var foe := world.get_node_or_null(path) as Citizen
	if foe:
		foe.stain(0.04)
		world.gore.hit(foe.global_position+Vector3.UP*1.2,Vector3.DOWN,1)


func _set_beat(peer: int, kind: String, type: int, side: int, secs: float, cover := "") -> void:
	_beat(peer,kind,type,side,secs,cover)
	if not multiplayer.get_peers().is_empty():
		_beat.rpc(peer,kind,type,side,secs,cover)


@rpc("authority","call_remote","reliable")
func _beat(peer: int, kind: String, type: int, side: int, secs: float, cover: String) -> void:
	if fights.has(peer):
		fights[peer].beat = {"kind":kind,"type":type,"side":side,"secs":secs,"since":_now()}
		fights[peer].guard = cover


## Statt des normalen Verhaltens, von jeder Stelle, die pose_subdued() fragt (county_security.gd).
func tend(actor: Citizen, delta: float) -> void:
	var peer := 0
	var entry := {}
	for key in fights:
		if fights[key].held and fights[key].foe==actor:
			peer = key
			entry = fights[key]
			break
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if entry.is_empty() or not player:
		return
	var foot: Vector3 = player.global_position-Vector3.UP*0.92
	var way := (foot-actor.global_position).slide(Vector3.UP)
	var gap := way.length()
	var ahead := way/maxf(gap,0.01)
	var beat: Dictionary = entry.beat
	var past: float = _now()-float(beat.since)
	if beat.kind=="down" and past<DOWN_TIME:
		_lie(actor,entry,past,delta)
		return
	if _dolls.has(actor):
		_lift(actor)
	if actor.low>0.0:
		actor.low = 0.0
	var before := actor.global_position
	if multiplayer.is_server():
		_decide(peer,entry,gap,past)
		beat = entry.beat
		past = _now()-float(beat.since)
		var pace := 0.0
		if beat.kind!="stagger":
			pace = clampf((gap-1.22)*3.4,-1.5,2.9)
			if beat.kind=="wind":
				pace = clampf((gap-1.05)*5.0,-0.5,3.2)
		var step := ahead*pace
		if beat.kind=="stagger" and int(entry.get("jolt",{}).get("type",HOOK))==KICK and past<0.28:
			step = -ahead*3.2
		elif beat.kind=="stagger" and past<0.17 and gap<1.60 and not entry.get("jolt",{}).get("soft",true):
			# Jeder Treffer treibt ihn ein Stück zurück.
			step = -ahead*(1.1+float(entry.jolt.get("push",1.0))*0.9)
		if beat.kind=="slip" and past<0.30:
			step = -ahead.cross(Vector3.UP)*float(beat.side)*2.1
		if beat.kind=="rest" and gap<2.2:
			step += ahead.cross(Vector3.UP)*float(entry.turn)*0.75
		if step.length()>0.05:
			actor.walk_to(actor.global_position+step,step.length(),delta)
			# Niemand steigt beim Boxen auf Geländer oder Köpfe.
			var ray := PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*0.6,actor.global_position+Vector3.DOWN*3.0,1)
			ray.exclude = [actor.get_rid(),player.get_rid()]
			var floor_hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
			if not floor_hit.is_empty():
				if floor_hit.position.y>before.y+0.45:
					actor.global_position = before
				else:
					actor.global_position.y = move_toward(actor.global_position.y,floor_hit.position.y+0.02,delta*4.0)
	else:
		actor.global_position = before.lerp(entry.at,1.0-exp(-10.0*delta))
	var moved := actor.global_position-before
	moved.y = 0.0
	# Haltung
	var fists := Vector3(0,0,0.82)
	var low := 0.0
	if beat.kind=="rest" and COVER.has(entry.guard):
		# Die Arme gleiten in die neue Richtung, man sieht, wohin er deckt. Er steht einem gegenüber, also gespiegelt.
		var arms: Vector2 = entry.get("arms",Vector2.ZERO)
		arms = arms.move_toward(COVER[entry.guard],delta*7.0)
		entry.arms = arms
		fists = Vector3(-arms.x,0.0,3.0+arms.y)
		if not Arms.has(Arms.of_actor(actor)) or Arms.of_actor(actor)==&"brass_knuckles":
			# Bloße Hände bleiben am Gesicht. Erst wenn ein Schlag kommt, macht er die Arme zu.
			var hit: Dictionary = entry.get("jolt",{})
			var shut: bool = not hit.is_empty() and hit.soft and _now()-float(hit.since)<0.45 or _coming(peer,entry)
			fists = Vector3(-arms.x*0.7,0.0,3.0+arms.y*0.7) if shut else Vector3(-arms.x,0.0,0.8-arms.y*0.24)
		low = 0.35*maxf(0.0,arms.y-0.4)
	match beat.kind:
		"wind":
			var share := past/float(beat.secs)
			if share>=0.76 and int(beat.type)!=KICK and not beat.has("heard"):
				beat.heard = true
				Sounds.play_at(world,Arms.swing_sound(Arms.of_actor(actor),1),actor.global_position+Vector3.UP*1.2,12.0,-7.0,randf_range(0.92,1.08))
			var hand := -float(beat.side) if int(beat.side)!=0 else 1.0 if Arms.of_actor(actor) not in [&"",&"brass_knuckles"] else float(entry.turn)
			var reach := -smoothstep(0.0,0.72,share)*0.9 if share<0.78 else lerpf(-0.9,1.05,smoothstep(0.78,1.0,share)) if share<1.0 else 1.05*(1.0-smoothstep(1.12,1.75,share))
			fists = Vector3(hand*CODE[int(beat.type)],reach if absf(reach)>0.004 else 0.004,0.0)
			if int(beat.type)!=KICK:
				var p := Motion.WIND*smoothstep(0.0,0.62,share) if share<0.76 else lerpf(Motion.WIND,Motion.HIT,(share-0.76)/0.24) if share<1.0 else lerpf(Motion.HIT,1.0,clampf((share-1.0)/0.80,0.0,1.0))
				fists = Vector3(fists.x,2.0+p,0.3 if Arms.has(Arms.of_actor(actor)) else 0.0)
			low = 0.45*sin(PI*clampf(share*0.8,0.0,1.0)) if int(beat.type)==UPPER else 0.0
			if int(beat.type)==KICK:
				fists.z = 0.7
		"slip":
			# Zur Seite weg, wie der Spieler mit Q und E.
			fists = Vector3(0,0,0.8)
			low = 0.30*sin(PI*clampf(past/float(beat.secs),0.0,1.0))
		"stagger":
			# Getroffen reißt die Deckung auf, danach nimmt er die Hände wieder hoch.
			fists = Vector3(9.0,0.0,0.8) if past<0.16 else Vector3(0,0,0.8)
	actor.brawl = fists
	actor.brawl_low = move_toward(actor.brawl_low,low,delta*5.0)
	actor.peek_goal = float(entry.get("lean",0.0)) if beat.kind=="rest" else -1.4*float(beat.side) if beat.kind=="slip" and past<0.34 else 0.0
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-ahead.x,-ahead.z),1.0-exp(-12.0*delta))
	actor.response_look = player.global_position+Vector3.UP*0.5
	actor.armed = false
	actor.panic_until = -1.0
	actor.call_progress = -1.0
	actor.keep_facing = true
	actor.nameplate.hide()
	if is_instance_valid(actor.body):
		actor.body.set_carried_item(Arms.of_actor(actor))
	actor.pose(delta,moved,"Kämpft",false)
	actor.keep_facing = false
	var jolt: Dictionary = entry.get("jolt",{})
	if not jolt.is_empty() and is_instance_valid(actor.body) and actor.body.visible:
		var since: float = _now()-float(jolt.since)
		var weight := (0.35 if jolt.soft else 1.15)*smoothstep(0.0,0.05,since)*(1.0-smoothstep(0.10,0.42,since))
		if weight>0.0:
			var side := 1.0 if int(jolt.hand)==0 else -1.0
			match int(jolt.type):
				KICK:
					actor.body._torso.rotation.x -= 0.62*weight
					actor.body._head.rotation.x -= 0.3*weight
				HOOK:
					actor.body._head.rotation.y += side*0.9*weight
					actor.body._head.rotation.z += side*0.35*weight
					actor.body._torso.rotation.y += side*0.35*weight
				UPPER:
					actor.body._head.rotation.x += 0.85*weight
					actor.body._torso.rotation.x += 0.26*weight
				OVER:
					actor.body._head.rotation.x -= 0.6*weight
					actor.body._hips.position.y -= 0.12*weight


func _decide(peer: int, entry: Dictionary, gap: float, past: float) -> void:
	var beat: Dictionary = entry.beat
	var skill: float = entry.skill
	_watch_hands(peer,entry)
	if past<float(beat.secs)+(0.42 if beat.kind=="wind" else 0.0):
		return
	if beat.kind=="slip" and entry.get("counter",false) and gap<1.8:
		entry.counter = false
		_set_beat(peer,"wind",HOOK if randf()<0.7 else UPPER,-int(beat.side),lerpf(0.62,0.40,skill))
		return
	if beat.kind=="wind" or beat.kind in ["stagger","down","slip"] or gap>1.7:
		# Pause, immer mit Deckung. Offen ist er nur, wenn er selbst ausholt oder taumelt.
		var cover := _pick_cover(entry)
		entry.turn = -1.0 if randf()<0.5 else 1.0
		_set_beat(peer,"rest",0,0,randf_range(0.55,1.35)*(1.25-skill*0.6),cover)
		return
	var type := HOOK
	var dice := randf()
	if entry.has("lesson"):
		# Intro: jede Art einmal der Reihe nach, damit man alles lernt.
		type = [HOOK,HOOK,UPPER,OVER,KICK][int(entry.lesson)%5]
		entry.lesson = int(entry.lesson)+1
	elif dice<0.40:
		type = HOOK
	elif dice<0.64:
		type = UPPER
	elif dice<0.82:
		type = OVER
	else:
		type = KICK
	var side := 0 if type in [KICK,OVER] else (-1 if randf()<0.5 else 1)
	if entry.has("lesson") and type==HOOK:
		side = -1 if int(entry.lesson)%5==1 else 1
	_set_beat(peer,"wind",type,side,lerpf(0.92,0.52,skill)*(1.25 if type==OVER else 1.12 if type==KICK else 1.0))


## Welche Richtung er als Nächstes deckt: gern die, aus der zuletzt etwas kam.
func _pick_cover(entry: Dictionary) -> String:
	entry.cover_next = _now()+randf_range(0.7,1.5)
	var habit: String = entry.get("habit","")
	return habit if habit!="" and randf()<0.25+float(entry.skill)*0.25 else COVER.keys().pick_random()


## Er folgt der Hand des Spielers, aber nicht sofort: Wer etwas andeutet und dann anders schlägt, kommt durch.
func _watch_hands(peer: int, entry: Dictionary) -> void:
	if entry.beat.kind!="rest":
		entry.seen = ""
		return
	var now := _now()
	var hint: String = str(entry.get("hint","")).get_slice("_",0)
	if hint!="" and hint!=entry.guard:
		if entry.get("seen","")!=hint:
			entry.seen = hint
			entry.react_at = now+lerpf(0.50,0.22,float(entry.skill))*randf_range(0.85,1.25)
		elif now>=float(entry.react_at):
			entry.cover_next = now+randf_range(0.5,1.0)
			if now>float(entry.get("slip_next",0.0)) and randf()<0.22+float(entry.skill)*0.42:
				_slip_away(peer,str(entry.hint))
			else:
				_shift(peer,hint)
	elif hint=="":
		entry.seen = ""
		if now>=float(entry.get("cover_next",0.0)):
			_shift(peer,_pick_cover(entry))


const SLIP := 0.46


## Er taucht zur Seite weg, vom Schlag fort. side aus Sicht des Spielers: 1 nach rechts.
func _slip_away(peer: int, hint: String) -> void:
	var entry: Dictionary = fights[peer]
	entry.slip_next = _now()+lerpf(3.2,1.5,float(entry.skill))
	entry.counter = false
	var side := 1 if hint.ends_with("left") else -1 if hint.ends_with("right") else 1 if randf()<0.5 else -1
	_set_beat(peer,"slip",0,side,SLIP)
	Sounds.play_at(world,&"swish",entry.foe.global_position,9.0,-14.0,0.8)


## Holt der Spieler gerade sichtbar aus oder schlägt zu?
func _coming(peer: int, entry: Dictionary) -> bool:
	var aimed: String = str(entry.get("hint","")) if multiplayer.is_server() else intent() if peer==multiplayer.get_unique_id() else ""
	return aimed!="" and aimed.get_slice("_",0)==entry.guard


func _shift(peer: int, cover: String) -> void:
	_covered(peer,cover)
	if not multiplayer.get_peers().is_empty():
		_covered.rpc(peer,cover)


@rpc("authority","call_remote","reliable")
func _covered(peer: int, cover: String) -> void:
	if fights.has(peer):
		fights[peer].guard = cover


# ---------------------------------------------------------------- Anzeige

func _paint() -> void:
	var entry: Dictionary = fights.get(multiplayer.get_unique_id(),{})
	if entry.is_empty():
		return
	var area := _panel.size
	var scale_by := clampf(minf(area.x/960.0,area.y/540.0),0.6,1.6)
	_panel.draw_set_transform(Vector2(area.x*0.5,0),0,Vector2.ONE*scale_by)
	var height := area.y/scale_by
	var font := ThemeDB.fallback_font
	var centred := func(text: String, y: float, size: int, tint: Color) -> void:
		var wide := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		_panel.draw_string_outline(font,Vector2(-wide*0.5,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color("#10151a"))
		_panel.draw_string(font,Vector2(-wide*0.5,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
	centred.call(str(entry.name),84.0,15,Color("#ffe6c0"))
	_panel.draw_rect(Rect2(-131,90,262,12),Color("#10151acc"))
	if entry.has("hp"):
		_panel.draw_rect(Rect2(-129,92,258.0*clampf(float(entry.hp)/float(entry.most),0.0,1.0),8),Color("#d8483c"))
	_balance(font,Vector2(-131,105),262.0,foe_tilt(entry),foe_down(entry))
	var y := height*0.5+118.0
	_panel.draw_rect(Rect2(-81,y,162,8),Color("#10151acc"))
	_panel.draw_rect(Rect2(-79,y+2,158.0*stamina,4),Color("#f0c24a") if stamina>0.15 else Color("#ff6a3a"))
	_balance(font,Vector2(-81,y+11),162.0,float(tilts.get(multiplayer.get_unique_id(),0.0)),floored())
	_paint_heat(font,Vector2(-81,y+25),162.0)
	if not floored():
		_ring(entry,Vector2(0,height*0.5),centred,height)
	if _now()<_said_until:
		centred.call(_said,height*0.5+171.0,15,Color("#fff1d6"))
	centred.call("Maustaste halten und ausholen, je weiter, desto härter:  nach außen, dann zurück = Haken   ·   runter, dann hoch = Aufwärtshaken   ·   hoch, dann runter = von oben   ·   [%s] Tritt" % Bindings.display_name(&"kick"),height*0.5+187.0,11,Color("#d8dcd8"))
	centred.call("[%s] Block, mit der Maus dorthin, wo der Schlag herkommt, Mitte pariert Tritte   ·   [Q]/[E]/[ALT] ausweichen%s" % [Bindings.display_name(&"interact"),"" if entry.get("gentle",false) else "   ·   [%s] beenden" % Bindings.display_name(&"reload")],height*0.5+201.0,11,Color("#d8dcd8"))


# ---------------------------------------------------------------- Glut und Kampfstil

func stoke(amount: float) -> void:
	var full := heat>=1.0
	heat = clampf(heat+amount,0.0,1.0)
	if heat>=1.0 and not full and mine():
		Sounds.play_effect(world,&"whirl",-8.0,1.3)
		_say("Glut voll: [%s] Glutschlag!" % Bindings.display_name(&"toggle_camera"))


func _take_style(next: String) -> void:
	if next not in world.kuro.state.styles:
		_say("Den Stil %s lehrt ein Meister in Kurogane." % Kuro.STYLES[next].name)
		return
	if next==style:
		return
	style = next
	Sounds.play_effect(world,&"cloth",-6.0,1.3)
	_say("Stil: %s" % Kuro.STYLES[next].name)
	if multiplayer.is_server():
		_styles_of[multiplayer.get_unique_id()] = next
	else:
		_ask_style.rpc_id(1,next)


@rpc("any_peer","call_remote","reliable")
func _ask_style(next: String) -> void:
	if multiplayer.is_server() and next in world.kuro.state.styles and Kuro.STYLES.has(next):
		_styles_of[multiplayer.get_remote_sender_id()] = next


## Glutschlag: ein Treffer, den keine Deckung aufhält und der den Gegner umwirft.
func ember() -> void:
	if heat<1.0 or not mine() or floored() or _wait>0.0:
		return
	heat = 0.0
	stamina = 1.0
	_swing = {"type":UPPER,"hand":1,"t":0.0,"secs":SWING*1.5,"power":FULL,"sent":true}
	if multiplayer.is_server():
		_ember(multiplayer.get_unique_id())
	else:
		_ask_ember.rpc_id(1)


var _ember_ready := {}


@rpc("any_peer","call_remote","reliable")
func _ask_ember() -> void:
	if multiplayer.is_server():
		_ember(multiplayer.get_remote_sender_id())


func _ember(peer: int) -> void:
	var entry: Dictionary = fights.get(peer,{})
	# Zwischen zwei Glutschlägen liegen immer ein paar Sekunden, egal was der andere Rechner meldet.
	if entry.is_empty() or entry.has("rival") or _now()<float(_ember_ready.get(peer,0.0)):
		return
	_ember_ready[peer] = _now()+6.0
	entry.ember = true
	entry.guard = "mid"
	entry.tilt = 1.0
	if entry.beat.kind!="down":
		entry.beat = {"kind":"stagger","type":0,"side":0,"since":_now(),"secs":0.5}
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var move: Array = Kuro.FINISH.pick_random()
	if player:
		world.kuro._shout([move[1],move[0],Color("#ffb03a")],player.global_position)
	_land(peer,UPPER,1,FULL)
	if fights.has(peer):
		fights[peer].ember = false


func _paint_heat(font: Font, at: Vector2, wide: float) -> void:
	var way: Dictionary = Kuro.STYLES[style]
	var tint := Color(way.tint)
	_panel.draw_rect(Rect2(at.x,at.y,wide,11),Color("#10151acc"))
	var fire := Color("#ff6a2a").lerp(Color("#fff0b0"),0.5+0.5*sin(_now()*14.0)) if heat>=1.0 else Color("#ff6a2a")
	_panel.draw_rect(Rect2(at.x+2,at.y+2,(wide-4.0)*heat,7),fire)
	var text := "[%s] Glutschlag!" % Bindings.display_name(&"toggle_camera") if heat>=1.0 else "Glut"
	_panel.draw_string_outline(font,at+Vector2(wide+7.0,10.0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,5,Color("#10151a"))
	_panel.draw_string(font,at+Vector2(wide+7.0,10.0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,fire if heat>=1.0 else Color("#f0f3f0"))
	if world.kuro.state.styles.size()>1:
		var label := "Stil: %s" % way.name
		var size := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		_panel.draw_string_outline(font,at+Vector2(-size-8.0,10.0),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,5,Color("#10151a"))
		_panel.draw_string(font,at+Vector2(-size-8.0,10.0),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,tint)


## Balance-Balken: lädt sich mit jedem Treffer, voll blinkt er.
func _balance(font: Font, at: Vector2, wide: float, share: float, down: bool) -> void:
	_panel.draw_rect(Rect2(at.x,at.y,wide,11),Color("#10151acc"))
	var tint := Color("#8fd0ff").lerp(Color("#ff8a2a"),share)
	if share>=1.0:
		tint = Color("#ff3a24").lerp(Color.WHITE,0.5+0.5*sin(_now()*16.0))
	_panel.draw_rect(Rect2(at.x+2,at.y+2,(wide-4.0)*(1.0 if down else share),7),Color("#8a939a") if down else tint)
	var text := "Am Boden" if down else "Balance"
	_panel.draw_string_outline(font,at+Vector2(wide+7.0,10.0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,5,Color("#10151a"))
	_panel.draw_string(font,at+Vector2(wide+7.0,10.0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#f0f3f0"))


## Richtungsring um den Gegner: oben, links, rechts, unten links, unten rechts und die Mitte für die Gerade.
## Rot = sein Schlag, Blau = eigene Deckung, Gold = eigener Schlag, helle Klammern = was er gerade deckt.
const RING := 74.0
const SECTORS := {"top":[-PI*0.5,0.52],"left":[PI,0.46],"right":[0.0,0.46],"low_left":[PI*0.5+0.52,0.42],"low_right":[PI*0.5-0.52,0.42]}


static func sector(type: int, side: int) -> String:
	match type:
		HOOK: return "left" if side<0 else "right"
		UPPER: return "low_left" if side<0 else "low_right"
		OVER: return "top"
	return "mid"


## Wohin der eigene Schlag gerade ginge, solange die Hand gehalten wird.
func intent() -> String:
	if not _swing.is_empty():
		return sector(_swing.type,-1 if _swing.hand==0 else 1)
	if grab<0 or drag.length()<0.12:
		return ""
	var side := -1 if grab==0 else 1
	if absf(drag.x)>absf(drag.y)*1.1:
		return sector(HOOK,side)
	return "top" if _load=="top" else sector(UPPER,side) if _load=="low" else ""


## Wo die eigenen Arme stehen.
func cover() -> Array:
	if not guard:
		return []
	if aim.y>0.35:
		return ["low_left"] if aim.x<-0.35 else ["low_right"] if aim.x>0.35 else ["low_left","low_right"]
	if aim.y<-0.35:
		return ["top"]+(["left"] if aim.x<-0.30 else ["right"] if aim.x>0.30 else [])
	return ["left"] if aim.x<-0.30 else ["right"] if aim.x>0.30 else ["mid"]


func _sector(middle: Vector2, key: String, reach: float, wide: float, tint: Color, share := 1.0) -> void:
	if key=="mid":
		_panel.draw_arc(middle,reach-RING+17.0,0,TAU,32,tint,wide,true)
		return
	var place: Array = SECTORS[key]
	_panel.draw_arc(middle,reach,place[0]-place[1]*share,place[0]+place[1]*share,20,tint,wide,true)


func _ring(entry: Dictionary, middle: Vector2, centred: Callable, height: float) -> void:
	for key in SECTORS:
		_sector(middle,key,RING,13.0,Color("#0d1216c8"))
		_sector(middle,key,RING,7.0,Color("#dfe5e080"))
	_panel.draw_arc(middle,17.0,0,TAU,32,Color("#dfe5e080"),3.0,true)
	# Was er deckt: dort bringt ein Schlag fast nichts.
	var shut: Array = {"low":["low_left","low_right"]}.get(entry.get("guard",""),[entry.guard] if entry.get("guard","")!="" else []) if entry.beat.kind=="rest" and entry.held else []
	for key in shut:
		_sector(middle,key,RING+(12.0 if key!="mid" else 4.0),9.0,Color("#10151ad8"),0.98)
		_sector(middle,key,RING+(12.0 if key!="mid" else 4.0),5.0,Color("#f4f7f5"),0.92)
	# Eigener Schlag
	var going := intent()
	if going!="":
		var hot := not _swing.is_empty()
		_sector(middle,going,RING-(11.0 if hot else 7.0),9.0 if hot else 6.0,Color("#ffe9b0") if hot else Color("#ffb52e"))
		if going!="mid":
			var way := Vector2.from_angle(SECTORS[going][0])
			var tip := middle+way*(RING-(44.0 if hot else 30.0))
			_panel.draw_colored_polygon(PackedVector2Array([tip-way*10.0,tip+way.orthogonal()*8.0,tip-way.orthogonal()*8.0]),Color("#ffb52e"))
		elif hot:
			_panel.draw_circle(middle,8.0,Color("#ffe9b0"))
	_draw_pull(middle,going)
	# Eigene Deckung
	for key in cover():
		_sector(middle,key,RING,10.0,Color("#5fb8ff"))
	if guard:
		_panel.draw_circle(middle+aim*(RING-14.0),4.0,Color("#bfe4ff"))
	# Sein Schlag: Das Feld füllt sich, der Pfeil läuft nach innen. Weiß blinkend heißt: jetzt.
	var beat: Dictionary = entry.beat
	if beat.kind!="wind" or beat.get("done",false):
		return
	var left := float(beat.secs)-(_now()-float(beat.since))
	var share := clampf(1.0-left/float(beat.secs),0.0,1.0)
	var tint := Color("#ffd24a").lerp(Color("#ff2f22"),smoothstep(0.0,0.7,share))
	if left<0.16:
		tint = tint.lerp(Color.WHITE,0.55)
	var from := sector(int(beat.type),int(beat.side))
	_sector(middle,from,RING+4.0,13.0,Color(tint,0.35))
	_sector(middle,from,RING+4.0,13.0,tint,share)
	if from=="mid":
		_panel.draw_arc(middle,lerpf(RING,19.0,share),0,TAU,40,tint,4.0,true)
	else:
		var way := Vector2.from_angle(SECTORS[from][0])
		var tip := middle+way*lerpf(RING+34.0,RING-22.0,share)
		_panel.draw_colored_polygon(PackedVector2Array([tip-way*17.0,tip+way.orthogonal()*14.0,tip+way*5.0,tip-way.orthogonal()*14.0]),tint)
	if entry.get("gentle",false) or skill_low(entry):
		var side := "links" if int(beat.side)<0 else "rechts"
		var key := Bindings.display_name(&"interact")
		centred.call(["[%s] Block in der Mitte pariert den Tritt" % key,"[%s] Block, Maus nach %s" % [key,side],"[%s] Block, Maus nach unten %s" % [key,side],"[%s] Block, Maus nach oben" % key][int(beat.type)],height*0.5-134.0,17,tint)


## Zugweite: Spannband von der Mitte nach außen, Füllung im Feld und die Wucht in Prozent.
func _draw_pull(middle: Vector2, going: String) -> void:
	var share := pulled()
	if share<0.0:
		return
	var hot := not _swing.is_empty()
	var tint := Color("#dfe5e0").lerp(Color("#ffc23a"),smoothstep(0.0,0.5,share)).lerp(Color("#ff3d1f"),smoothstep(0.5,1.0,share))
	if share>=0.98:
		tint = tint.lerp(Color.WHITE,0.35+0.35*sin(_now()*22.0))
	var hand: int = _swing.hand if hot else grab
	var way := Vector2.from_angle(SECTORS[going][0]) if SECTORS.has(going) else drag.normalized() if drag.length()>0.05 else Vector2(-1.0 if hand==0 else 1.0,0)
	if SECTORS.has(going):
		_sector(middle,going,RING,12.0,tint,maxf(0.04,share))
	if not hot:
		var tip := middle+way*lerpf(17.0,RING-8.0,share)
		_panel.draw_line(middle+way*17.0,middle+way*(RING-8.0),Color("#0d1216a0"),7.0,true)
		_panel.draw_line(middle+way*17.0,tip,tint,4.0,true)
		for i in [1,2,3]:
			var at := middle+way*lerpf(17.0,RING-8.0,i*0.25)
			_panel.draw_line(at-way.orthogonal()*4.0,at+way.orthogonal()*4.0,Color("#dfe5e0b0"),1.5,true)
		_panel.draw_circle(tip,6.0,Color("#10151a"))
		_panel.draw_circle(tip,4.5,tint)
	var font := ThemeDB.fallback_font
	var text := "Wucht %d %%" % roundi(force(share)*100.0)
	var wide := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var spot := middle+Vector2(-RING-34.0-wide if hand==0 else RING+34.0,6.0)
	_panel.draw_string_outline(font,spot,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,6,Color("#10151a"))
	_panel.draw_string(font,spot,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
	var bar := Rect2(spot+Vector2(0,8.0),Vector2(wide,6.0))
	_panel.draw_rect(bar.grow(1.5),Color("#10151ad0"))
	_panel.draw_rect(Rect2(bar.position,Vector2(wide*share,6.0)),tint)


static func skill_low(entry: Dictionary) -> bool:
	return float(entry.get("skill",1.0))<0.45
