extends Node3D
## Verkehrskontrolle: Wer vor den Augen einer Streife bei Rot fährt, wird mit Blaulicht verfolgt. Hält er an,
## parkt die Streife dahinter, der Beamte kommt ans Fenster und verlangt ein Bußgeld. Wer nicht hält oder
## nicht zahlt, bekommt einen blauen Stern: Die Polizei jagt ihn, benutzt aber nur Taser. Wird er getroffen,
## wacht er auf der Wache auf, sein Wagen steht davor.
##
## Der Host entscheidet; alle bekommen den Stand der Kontrolle (_receive) und bewegen die Streife selbst, so
## wie bei den übrigen Einsätzen (county_population.gd). Ohne laufende Kontrolle kostet das nur den
## Vergleich, ob der eigene Wagen gerade über eine Haltelinie fährt.

enum { PURSUE, WALK, TALK, LEAVE, BLUE, ARREST, STUN }
const FINE := 120
const ARREST_FINE := 240
const STOP_LINE := 16.4
const WITNESS_RANGE := 60.0
## So lange darf man sich zum Anhalten Zeit lassen, wenn die Streife dicht dahinter ist.
const PATIENCE := 25.0
const ANSWER_TIME := 20.0
const GIVE_UP := 140.0
const LOST_AFTER := 35.0
const TASER_RANGE := 7.5
const STUN_TIME := 2.8
## Aus dem Taser befreien: so lange hat man, die Sprungtaste zu hämmern. Verloren hat nur, wer es nicht schafft.
## Es wird mit jedem Treffer schwerer (fight_rate), etwas zufällig, bis es keiner mehr schafft.
const STRUGGLE := 5.0
const FREE_TIME := 3.5
const Sounds := preload("res://field_audio.gd")

var world: Node3D
## peer -> {phase, units, since, until, at, reason}
var stops := {}
var _before := {}
var _green := {}
var _last_car := {}
var _still := {}
var _layer: CanvasLayer
var _banner: Label
var _panel: Panel
var _lights: Array[ColorRect] = []
var _shade: ColorRect
var _verdict: Label
var _arcs: Array[Dictionary] = []
var _effect: Tween
var _releasing := false
## peer -> {count, at}
var _tased := {}
var _immune := {}
var _fight := 0.0
var _need := 0
var _slip := 0.0
var _fight_until := 0.0
var _fight_box: Control
static var _crackle: AudioStreamWAV


func setup(owner: Node3D) -> void:
	world = owner
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.hide()
	_layer.add_child(_shade)
	_verdict = _text(30)
	_verdict.set_anchors_preset(Control.PRESET_FULL_RECT)
	_verdict.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_layer.add_child(_verdict)
	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -240
	_panel.offset_right = 240
	_panel.offset_top = 102
	_panel.offset_bottom = 154
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07,0.10,0.13,0.92)
	_panel.add_theme_stylebox_override("panel",back)
	_panel.hide()
	_layer.add_child(_panel)
	for side in 2:
		var light := ColorRect.new()
		light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		light.size = Vector2(8,52)
		light.position = Vector2(0 if side==0 else 472,0)
		_panel.add_child(light)
		_lights.append(light)
	_banner = _text(16)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_banner)


func _text(size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("#eef3f6"))
	return label


func reset_session() -> void:
	stops.clear()
	_before.clear()
	_last_car.clear()
	_still.clear()
	_shade.hide()
	_verdict.text = ""
	_panel.hide()
	_tased.clear()
	_immune.clear()
	_stop_fight()


func phase(peer: int) -> int:
	return stops[peer].phase if stops.has(peer) else -1


## Blaue Sterne: 1, solange die Polizei jemanden nur festnehmen will.
func blue(peer: int) -> int:
	return int(phase(peer) in [BLUE,ARREST,STUN])


# ---------------------------------------------------------------- Host: rote Ampeln

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_draw_arcs()
	_show()
	if not multiplayer.is_server():
		return
	var now: float = world.clock.seconds()
	for east in [false,true]:
		if world.clock.cars_may_cross(east):
			_green[east] = now
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var car: Node3D = world.field_site.occupied_car(peer)
		if car and car.driver_id==peer:
			if car.emergency=="" if car.get("emergency")!=null else true:
				_last_car[peer] = car
			_watch_signal(peer,car,now)
		else:
			_before.erase(peer)
	for peer in stops.keys():
		_judge(peer,stops[peer],now,delta)


func _watch_signal(peer: int, car: Node3D, now: float) -> void:
	var at := Vector2(car.global_position.x,car.global_position.z)
	var last: Vector2 = _before.get(peer,at)
	_before[peer] = at
	var step := at-last
	if step.length_squared()<0.0004 or step.length()>6.0 or stops.has(peer) or world.crime.wanted(peer)>0 or world.crime.masked(peer) or world.crime.heist_locks.has(peer):
		return
	for junction: Dictionary in world.population.roads.signal_junctions:
		var centre: Vector2 = junction.centre
		if absf(centre.x-at.x)>24.0 or absf(centre.y-at.y)>24.0:
			continue
		var east: bool = absf(step.normalized().dot(junction.east))>absf(step.normalized().dot(junction.south))
		var axis: Vector2 = junction.east if east else junction.south
		if step.dot(axis)<0.0:
			axis = -axis
		# Über die Haltelinie auf die Kreuzung zu?
		var ahead := (centre-at).dot(axis)
		if ahead>=STOP_LINE or (centre-last).dot(axis)<STOP_LINE or absf((centre-at).cross(axis))>11.0:
			continue
		# Gelb dauert zwei Sekunden und zählt nicht.
		if now-float(_green.get(east,now))<2.3:
			return
		var unit := _witness(car,at)
		if not unit.is_empty():
			_open(peer,unit,"Rote Ampel überfahren")
		return


## Eine Streife in der Nähe, die freie Sicht auf den Wagen hat.
func _witness(car: Node3D, at: Vector2) -> Dictionary:
	var space := get_world_3d().direct_space_state
	for unit in world.population._dispatches:
		if unit.role not in ["patrol_police","police"] or int(unit.peer)>0 or unit.arrival>=0.0 or not is_instance_valid(unit.car) or unit.car.wrecked or unit.car.player_owned or controls(unit):
			continue
		if not unit.crew.any(func(officer): return is_instance_valid(officer) and officer.health>0):
			continue
		var from: Vector3 = unit.car.global_position+Vector3.UP*1.4
		if Vector2(from.x,from.z).distance_to(at)>WITNESS_RANGE:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from,car.global_position+Vector3.UP,1,[unit.car.get_rid(),car.get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or not hit.collider is StaticBody3D:
			return unit
	return {}


func _open(peer: int, unit: Dictionary, reason: String) -> void:
	var now: float = world.clock.seconds()
	_still.erase(peer)
	_set_stop(peer,{"phase":PURSUE,"units":PackedInt32Array([unit.serial]),"since":now,"until":now+PATIENCE,"at":Vector3.INF,"reason":reason,"contact":now})


func _set_stop(peer: int, state: Dictionary) -> void:
	_receive(peer,state)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,state)


@rpc("authority","call_remote","reliable")
func _receive(peer: int, state: Dictionary) -> void:
	var before: Dictionary = stops.get(peer,{})
	if state.is_empty():
		stops.erase(peer)
	else:
		stops[peer] = state
	for unit in world.population._dispatches:
		if not before.is_empty() and unit.serial in before.units and not controls(unit):
			_resume(unit,peer)
	if peer==multiplayer.get_unique_id() and state.get("phase",-1)==ARREST and before.get("phase",-1)!=ARREST:
		_stop_fight()
		_stunned()
	if peer==multiplayer.get_unique_id() and state.get("phase",-1)==STUN and before.get("phase",-1)!=STUN:
		_start_fight(state)
	if peer==multiplayer.get_unique_id() and before.get("phase",-1) in [ARREST,STUN] and state.get("phase",-1) not in [ARREST,STUN] and not _releasing:
		_stop_fight()
		_recover()


## Festnahme abgebrochen (gestorben, normale Fahndung): Der Spieler kann sich wieder bewegen.
func _recover() -> void:
	if _effect:
		_effect.kill()
	_shade.hide()
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player._wants_crouch = false
		player.input_enabled = world._active_panel==null


func sync_peer(peer: int) -> void:
	for id in stops:
		_receive.rpc_id(peer,id,stops[id])


## Verstärkung ist unterwegs und gehört jetzt dazu.
func join(peer: int, serial: int) -> void:
	if phase(peer)!=BLUE:
		return
	var state: Dictionary = stops[peer].duplicate()
	var units: PackedInt32Array = state.units
	units.append(serial)
	state.units = units
	_set_stop(peer,state)


func _change(peer: int, next: int, seconds := 0.0) -> void:
	var state: Dictionary = stops[peer].duplicate()
	state.phase = next
	state.since = world.clock.seconds()
	state.until = state.since+seconds
	state.contact = state.since
	_still.erase(peer)
	_set_stop(peer,state)


## Der Stand der Kontrolle: anhalten, weglaufen, zahlen, entkommen.
func _judge(peer: int, stop: Dictionary, now: float, delta: float) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var units := _units(stop)
	if not player or player.health<=0 or units.is_empty() and stop.phase not in [ARREST,STUN]:
		_set_stop(peer,{})
		return
	if stop.phase not in [ARREST,STUN] and (world.crime.wanted(peer)>0 or world.crime.masked(peer)):
		# Maske auf oder eine andere Straftat: Ab jetzt gilt die normale Fahndung (blau, solange niemand tot ist).
		if world.crime.wanted(peer)<=0:
			world.crime._confirm(peer,player.global_position,0,false)
		_set_stop(peer,{})
		return
	var car: Node3D = world.field_site.occupied_car(peer)
	var here: Vector3 = car.global_position if car else player.global_position
	var nearest := INF
	for unit in units:
		nearest = minf(nearest,unit.car.global_position.distance_to(here))
	var slow: bool = not car or absf(car.speed)<0.7
	match int(stop.phase):
		PURSUE:
			if slow and nearest<16.0:
				_still[peer] = float(_still.get(peer,0.0))+delta
				if _still[peer]>1.2:
					var state: Dictionary = stop.duplicate()
					state.at = here
					stops[peer] = state
					_change(peer,WALK,40.0)
				return
			_still.erase(peer)
			if nearest>GIVE_UP:
				_refuse(peer,"Du bist vor einer Kontrolle geflohen.")
			elif nearest>45.0 or slow:
				stop.until += delta
			elif now>float(stop.until):
				_refuse(peer,"Du hast nicht angehalten.")
		WALK,TALK:
			if here.distance_to(stop.at)>(5.0 if car else 9.0):
				_refuse(peer,"Du bist weitergefahren." if car else "Du bist weggelaufen.")
			elif stop.phase==TALK and now>float(stop.until):
				_refuse(peer,"Du hast nicht bezahlt.")
			elif stop.phase==WALK:
				var officer := _officer(units[0])
				if officer and officer.global_position.distance_to(_window(player,car))<1.3 or now>float(stop.until):
					_change(peer,TALK,ANSWER_TIME)
		LEAVE:
			if now>float(stop.until) or units.all(func(unit): return unit.arrival<0.0):
				_set_stop(peer,{})
		BLUE:
			if units.any(func(unit): return _sees(unit,player,car)):
				stop.contact = now
			elif now-float(stop.contact)>LOST_AFTER:
				_tell(peer,"Der Polizei entkommen.")
				_set_stop(peer,{})
				return
			for unit in units:
				_aim(peer,unit,player,car,now,delta)
				if phase(peer)!=BLUE:
					return
		ARREST:
			if now>float(stop.until):
				_book(peer,player,car)
		STUN:
			if now>float(stop.until)+0.5:
				_arrest(peer,player,now)


func _refuse(peer: int, why: String) -> void:
	_tell(peer,why)
	_change(peer,BLUE)
	var population: Node3D = world.population
	var player: Node3D = world.players.get_node(str(peer))
	population._pending_units.append({"station":null,"at":player.global_position,"departure":world.clock.seconds()+5.0,"role":"police","peer":0,"subject":NodePath(),"crew":2,"stop":peer})


func _tell(peer: int, message: String) -> void:
	if peer==multiplayer.get_unique_id():
		_notice(message)
	elif not multiplayer.get_peers().is_empty():
		_notice.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _notice(message: String) -> void:
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.gear:
		player.gear.notice(message)
		player.gear._message_time = 3.5


func _units(stop: Dictionary) -> Array:
	return world.population._dispatches.filter(func(unit): return unit.serial in stop.units and is_instance_valid(unit.car) and not unit.car.wrecked and not unit.car.player_owned and _officer(unit)!=null)


static func _officer(unit: Dictionary) -> Node3D:
	for officer in unit.crew:
		if is_instance_valid(officer) and officer.health>0:
			return officer
	return null


func _sees(unit: Dictionary, player: Node3D, car: Node3D) -> bool:
	var target := player.global_position+Vector3.UP*0.4
	for officer in unit.crew:
		if not is_instance_valid(officer) or officer.health<=0:
			continue
		var from: Vector3 = officer.global_position+Vector3.UP*1.4
		if from.distance_to(target)>75.0:
			continue
		var ignore: Array[RID] = [unit.car.get_rid(),player.get_rid()]
		if car:
			ignore.append(car.get_rid())
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,target,1,ignore))
		if hit.is_empty() or not hit.collider is StaticBody3D:
			return true
	return false


# ---------------------------------------------------------------- Antwort am Fenster

## Auswahl per Mausrad: zahlen oder weigern. Bestätigt wird mit der Benutzen-Taste.
var _refusing := false


## Tasten, solange der Beamte am Fenster steht. true: verbraucht.
func answer(event: InputEvent) -> bool:
	if phase(multiplayer.get_unique_id())!=TALK:
		return false
	if event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out"):
		_refusing = not _refusing
		return true
	if not event.is_action_pressed("interact"):
		return false
	var pays := not _refusing
	if multiplayer.is_server():
		_settle(multiplayer.get_unique_id(),pays)
	else:
		_answer.rpc_id(1,pays)
	return true


@rpc("any_peer","call_remote","reliable")
func _answer(pays: bool) -> void:
	if multiplayer.is_server():
		_settle(multiplayer.get_remote_sender_id(),pays)


func _settle(peer: int, pays: bool) -> void:
	if phase(peer)!=TALK:
		return
	if not pays:
		_refuse(peer,"Du weigerst dich zu zahlen.")
		return
	var paid := _charge(peer,FINE)
	_tell(peer,"Bußgeld bezahlt: $%d. Gute Fahrt!" % paid if paid>=FINE else "Bezahlt: $%d. Beim Rest bleibt es bei einer Verwarnung." % paid)
	_change(peer,LEAVE,25.0)


func _charge(peer: int, amount: int) -> int:
	var wallet: Dictionary = world.market.account(peer).duplicate()
	var paid := mini(amount,int(wallet.money))
	wallet.money = int(wallet.money)-paid
	world.market._publish(peer,wallet)
	return paid


# ---------------------------------------------------------------- Streife bewegen (alle Rechner)

func controls(unit: Dictionary) -> bool:
	for peer in stops:
		if unit.serial in stops[peer].units:
			return true
	return false


## Fensterplatz des Beamten: neben der Fahrertür, oder vor dem Spieler, wenn er ausgestiegen ist.
func _window(player: Node3D, car: Node3D) -> Vector3:
	if car:
		return world.population._ground(_flat(car.to_global(Vector3(-1.62 if car.get("civilian_style")=="bigvan" else -1.45,0,-0.15))))
	var from: Vector3 = player.global_position
	return world.population._ground(_flat(from+Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())*1.5))


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


func tick_unit(unit: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var peer := 0
	for id in stops:
		if unit.serial in stops[id].units:
			peer = id
	var stop: Dictionary = stops[peer]
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player:
		return
	var population: Node3D = world.population
	var now: float = world.clock.seconds()
	var car: Node3D = unit.car
	var target_car: Node3D = world.field_site.occupied_car(peer)
	car.remove_meta("post")
	if unit.arrival<0.0:
		if stop.phase in [WALK,TALK]:
			population._disembark(unit)
			return
		if stop.phase==LEAVE:
			return
		_chase(unit,player,target_car,stop,now,delta,pedestrians)
		return
	car.siren_on = false
	for lamp in car.roof_lights.size():
		car.roof_lights[lamp].visible = (fposmod(now,0.66)<0.33)==(lamp==0)
	for index in unit.crew.size():
		var officer: Node3D = unit.crew[index]
		if not is_instance_valid(officer):
			continue
		if officer.health<=0 or world.security.pose_subdued(officer,delta):
			continue
		_taser(officer,stop.phase in [BLUE,ARREST,STUN])
		match int(stop.phase):
			LEAVE:
				_return_to_car(unit,officer,index,now,delta)
			BLUE:
				_hunt(unit,officer,index,player,target_car,now,delta)
			_:
				var down: bool = stop.phase in [ARREST,STUN]
				officer.armed = down
				var goal: Vector3 = _window(player,target_car) if index==0 else population._response_door(car,index)
				var gap := _flat(officer.global_position).distance_to(_flat(goal))
				officer.response_look = player.global_position+Vector3.UP*0.3 if gap<1.2 or down else Vector3.INF
				var motion: Vector3 = population._follow_building_route(officer,goal,2.5,delta,now) if gap>0.35 and not down else Vector3.ZERO
				officer.pose(delta,motion,"Verkehrskontrolle",false)


func _chase(unit: Dictionary, player: Node3D, target_car: Node3D, stop: Dictionary, now: float, delta: float, pedestrians: PackedVector2Array) -> void:
	var population: Node3D = world.population
	var car: Node3D = unit.car
	car.siren_on = true
	unit.chasing = true
	var target: Vector3 = target_car.global_position if target_car else player.global_position
	var goal: Vector3 = target+target_car.global_basis.z*8.0 if target_car else target
	var gap := car.global_position.distance_to(target)
	var still: bool = not target_car or absf(target_car.speed)<0.7
	for officer in unit.crew:
		if is_instance_valid(officer) and officer.health>0:
			officer.pose_driver(delta)
	# Blauer Stern: in Reichweite sofort aussteigen, auch wenn der Wagen vor dem Spieler oder einem anderen
	# Streifenwagen festhängt.
	unit.halted = float(unit.get("halted",0.0))+delta if absf(car.speed)<0.5 else 0.0
	var close: bool = gap<17.0 or gap<44.0 and unit.halted>1.0 if stop.phase==BLUE else gap<(13.0 if target_car else 11.0)
	if still and close:
		car.speed = 0.0
		if stop.phase==BLUE:
			population._disembark(unit)
		return
	if population._recover_response(unit,goal,now,delta):
		return
	if now>=float(unit.next_route) and (goal.distance_to(unit.approach)>4.0 or unit.step>=unit.driving.size() or not unit.get("tailing",false)):
		unit.tailing = true
		population._route_response_car(unit,goal,now)
	var pace: float = population.response_speed("police",true)
	if target_car and gap<26.0:
		pace = clampf(absf(target_car.speed)+(gap-9.0)*0.45,3.0,pace)
	population._drive(unit,delta,pace,pedestrians)


## Blauer Stern: zu Fuß hinterher, der Taser ist gezogen.
func _hunt(unit: Dictionary, officer: Node3D, index: int, player: Node3D, target_car: Node3D, now: float, delta: float) -> void:
	var population: Node3D = world.population
	var target: Vector3 = target_car.to_global(Vector3(-1.7,0,0)) if target_car else player.global_position-Vector3.UP*0.8
	var gap := officer.global_position.distance_to(target)
	if target_car and absf(target_car.speed)>3.0 and gap>12.0 or gap>45.0 or unit.returning:
		unit.returning = true
		officer.armed = false
		officer.response_look = Vector3.INF
		if index==0:
			population._board_pursuit(unit,now,delta,player.global_position)
		return
	officer.armed = gap<13.0
	officer.response_look = player.global_position+Vector3.UP*0.3 if gap<16.0 else Vector3.INF
	var close: bool = gap<4.2
	var motion: Vector3 = population._follow_building_route(officer,target+Vector3(index*0.8,0,0),5.0,delta,now) if not close else Vector3.ZERO
	officer.pose(delta,motion,"Festnahme",false)


func _return_to_car(unit: Dictionary, officer: Node3D, index: int, now: float, delta: float) -> void:
	var population: Node3D = world.population
	officer.armed = false
	officer.response_look = Vector3.INF
	if is_instance_valid(officer.seated_car):
		officer.pose_driver(delta)
	else:
		var door: Vector3 = population._response_door(unit.car,index)
		if officer.global_position.distance_to(door)<1.5:
			officer.occupy_vehicle(true,unit.car,index)
		else:
			officer.pose(delta,population._follow_building_route(officer,door,2.8,delta,now),"Zum Streifenwagen",false)
	if unit.crew.all(func(other): return not is_instance_valid(other) or other.health<=0 or is_instance_valid(other.seated_car)):
		unit.arrival = -1.0
		unit.car.traffic_driver = _officer(unit)


## Nach der Kontrolle fährt die Streife weiter, sonst übernimmt die normale Fahndung.
func _resume(unit: Dictionary, peer: int) -> void:
	for officer in unit.crew:
		if is_instance_valid(officer):
			_taser(officer,false)
			officer.armed = false
	unit.chasing = false
	unit.returning = false
	unit.tailing = false
	unit.erase("aim")
	unit.erase("recovery")
	unit.next_route = 0.0
	unit.blocked = 0.0
	if world.crime.wanted(peer)>0:
		unit.peer = peer
		unit.role = "police"
		return
	unit.peer = 0
	if unit.arrival<0.0:
		unit.role = "patrol_police"
		unit.driving = []
		unit.step = 0
	else:
		unit.role = "police"
		unit.target = unit.car.global_position
		unit.arrival = world.clock.seconds()-40.0


func _taser(officer: Node3D, drawn: bool) -> void:
	if is_instance_valid(officer.body) and officer.body.has_method("show_taser"):
		officer.body.show_taser(drawn)


# ---------------------------------------------------------------- Taser und Festnahme

func _aim(peer: int, unit: Dictionary, player: CharacterBody3D, car: Node3D, now: float, delta: float) -> void:
	if unit.arrival<0.0 or car and absf(car.speed)>2.0:
		unit.aim = 0.0
		return
	for officer in unit.crew:
		if not is_instance_valid(officer) or officer.health<=0 or is_instance_valid(officer.seated_car) or not officer.armed:
			continue
		if not car and not world.population._can_see(officer,player.global_position+Vector3.UP*0.3):
			continue
		if tase(peer,unit,officer,player,car,TASER_RANGE,now,delta):
			return


## Zielen und schießen (nur Host); auch für Einbrecher (county_population.gd). true: in Reichweite.
func tase(peer: int, unit: Dictionary, officer: Node3D, player: CharacterBody3D, car: Node3D, reach: float, now: float, delta: float) -> bool:
	if phase(peer) in [ARREST,STUN] or now<float(_immune.get(peer,0.0)) or world.execution.active(peer) or car and absf(car.speed)>2.0:
		return false
	if officer.global_position.distance_to(player.global_position)>reach:
		return false
	unit.aim = float(unit.get("aim",0.0))+delta
	if unit.aim<0.8 or now<float(unit.get("recharge",0.0)):
		return true
	unit.aim = 0.0
	unit.recharge = now+3.0
	var hit := randf()<(0.55 if player.velocity.slide(Vector3.UP).length()>4.5 else 0.92)
	var path: NodePath = world.population.get_path_to(officer)
	_zap(path,peer,hit)
	if not multiplayer.get_peers().is_empty():
		_zap.rpc(path,peer,hit)
	if hit:
		var record: Dictionary = _tased.get(peer,{})
		if record.is_empty() or now-float(record.at)>240.0:
			record = {"count":0}
		record.count += 1
		record.at = now
		_tased[peer] = record
		_set_stop(peer,{"phase":STUN,"units":stops[peer].units if stops.has(peer) else PackedInt32Array(),"since":now,"until":now+STRUGGLE,
			"at":player.global_position,"reason":"","contact":now,"rate":fight_rate(record.count)*randf_range(0.88,1.14),"before":stops.get(peer,{}).duplicate()})
	return true


func _arrest(peer: int, player: Node3D, now: float) -> void:
	_set_stop(peer,{"phase":ARREST,"units":stops[peer].units if stops.has(peer) else PackedInt32Array(),"since":now,"until":now+STUN_TIME,"at":player.global_position,"reason":"","contact":now})


# ---------------------------------------------------------------- Losreißen

## So oft je Sekunde muss man drücken: 3, 4, 6, 8, 12, 16 … Ein Mensch schafft ungefähr sieben bis zehn.
static func fight_rate(count: int) -> float:
	return 3.0*pow(1.4,count-1)


func _start_fight(state: Dictionary) -> void:
	var rate: float = state.get("rate",3.0)
	_need = ceili(rate*STRUGGLE*0.6)
	_slip = rate*0.4
	_fight = 0.0
	_fight_until = float(state.until)
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.input_enabled = false
		player._wants_crouch = true
	if _effect:
		_effect.kill()
	_shade.color = Color(0.70,0.90,1.0,0.0)
	_shade.show()
	_effect = create_tween().set_loops(60)
	_effect.tween_property(_shade,"color:a",0.30,0.05)
	_effect.tween_property(_shade,"color:a",0.04,0.09)
	if not _fight_box:
		_fight_box = Control.new()
		_fight_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fight_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fight_box.draw.connect(_draw_fight)
		_layer.add_child(_fight_box)
	_fight_box.show()


func _stop_fight() -> void:
	_need = 0
	if _fight_box:
		_fight_box.hide()


func _draw_fight() -> void:
	const Bindings := preload("res://keybindings.gd")
	var font := ThemeDB.fallback_font
	var middle := Vector2(_fight_box.size.x*0.5,_fight_box.size.y*0.60)
	var press := Time.get_ticks_msec()%240<120
	var box := Rect2(middle-Vector2(190,62),Vector2(380,124))
	_fight_box.draw_rect(box,Color(0.08,0.12,0.15,0.72))
	_fight_box.draw_rect(box,Color("#8fd8ff"),false,1.5)
	var title := "Reiß dich los!"
	_fight_box.draw_string(font,box.position+Vector2(0,28),title,HORIZONTAL_ALIGNMENT_CENTER,380,19,Color("#dff4ff"))
	var key := Bindings.display_name(&"jump")
	var wide := font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+34.0
	var cap := Rect2(middle+Vector2(-wide*0.5,-22+(3.0 if press else 0.0)),Vector2(wide,30))
	_fight_box.draw_rect(cap,Color("#eef7fb") if not press else Color("#8fd8ff"))
	_fight_box.draw_string(font,cap.position+Vector2(0,21),key,HORIZONTAL_ALIGNMENT_CENTER,wide,17,Color("#14202a"))
	var bar := Rect2(box.position+Vector2(20,82),Vector2(340,12))
	_fight_box.draw_rect(bar,Color(0,0,0,0.6))
	_fight_box.draw_rect(Rect2(bar.position,Vector2(340.0*clampf(_fight/maxf(1.0,_need),0.0,1.0),12)),Color("#8fd8ff"))
	var left := clampf((_fight_until-world.clock.seconds())/STRUGGLE,0.0,1.0)
	_fight_box.draw_rect(Rect2(box.position+Vector2(20,102),Vector2(340.0*left,4)),Color("#ff7a5c") if left<0.35 else Color("#c9d6dc"))


func _process(delta: float) -> void:
	if _need<=0:
		return
	_fight = maxf(0.0,_fight-delta*_slip)
	_fight_box.queue_redraw()


func _input(event: InputEvent) -> void:
	if _need<=0 or not event.is_action_pressed("jump") or event.is_echo():
		return
	press_free()
	get_viewport().set_input_as_handled()


func press_free() -> void:
	_fight += 1.0
	if _fight<float(_need):
		return
	_stop_fight()
	if multiplayer.is_server():
		_free(multiplayer.get_unique_id())
	else:
		_ask_free.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_free() -> void:
	if multiplayer.is_server():
		_free(multiplayer.get_remote_sender_id())


func _free(peer: int) -> void:
	if phase(peer)!=STUN:
		return
	var now: float = world.clock.seconds()
	# Host-Prüfung: schneller als zehnmal in der Sekunde drückt niemand.
	if now-float(stops[peer].since)<0.8:
		return
	_immune[peer] = now+FREE_TIME
	var before: Dictionary = stops[peer].before.duplicate()
	if not before.is_empty():
		before.contact = now
	_set_stop(peer,before)


@rpc("authority","call_remote","reliable")
func _zap(path: NodePath, peer: int, hit: bool) -> void:
	var officer := world.population.get_node_or_null(path) as Node3D
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if not officer or not player:
		return
	var line := MeshInstance3D.new()
	line.mesh = ImmediateMesh.new()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#9fe4ff")
	glow.emission_enabled = true
	glow.emission = Color("#7fd2ff")
	line.material_override = glow
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.top_level = true
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	_arcs.append({"line":line,"officer":officer,"player":player,"hit":hit,"until":Time.get_ticks_msec()+(1500 if hit else 350)})
	var audio := AudioStreamPlayer3D.new()
	audio.stream = _buzz()
	audio.max_distance = 45.0
	audio.unit_size = 6.0
	add_child(audio)
	audio.global_position = player.global_position
	audio.finished.connect(audio.queue_free)
	audio.play()


func _draw_arcs() -> void:
	for i in range(_arcs.size()-1,-1,-1):
		var arc: Dictionary = _arcs[i]
		if Time.get_ticks_msec()>int(arc.until) or not is_instance_valid(arc.officer) or not is_instance_valid(arc.player):
			arc.line.queue_free()
			_arcs.remove_at(i)
			continue
		var from: Vector3 = arc.officer.to_global(Vector3(0.18,1.28,-0.55))
		var to: Vector3 = arc.player.global_position+Vector3.UP*0.25
		if arc.player.is_multiplayer_authority() and not arc.player.third_person:
			# Aus den eigenen Augen: auf die Brust, sonst läge der Blitz vor der Kamera.
			to += (from-to).slide(Vector3.UP).normalized()*0.55-Vector3.UP*0.35
		if not arc.hit:
			to += Vector3(0.7,-0.6,0.5)
		var mesh: ImmediateMesh = arc.line.mesh
		mesh.clear_surfaces()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var side := (to-from).cross(Vector3.UP).normalized()*0.015
		for k in 13:
			var share := k/12.0
			var at := from.lerp(to,share)+Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*0.05*sin(PI*share)
			mesh.surface_add_vertex(at-side)
			mesh.surface_add_vertex(at+side+Vector3.UP*0.015)
		mesh.surface_end()


static func _buzz() -> AudioStreamWAV:
	if not _crackle:
		const RATE := 22050
		var pcm := PackedByteArray()
		pcm.resize(roundi(RATE*1.3)*2)
		var random := RandomNumberGenerator.new()
		random.seed = 7
		for frame in pcm.size()/2:
			var time := float(frame)/RATE
			var pulse := fposmod(time*46.0,1.0)
			var value := random.randf_range(-1,1)*exp(-pulse*9.0)*(1.0-smoothstep(1.05,1.3,time))
			pcm.encode_s16(frame*2,roundi(clampf(value,-1,1)*15000.0))
		_crackle = AudioStreamWAV.new()
		_crackle.format = AudioStreamWAV.FORMAT_16_BITS
		_crackle.mix_rate = RATE
		_crackle.data = pcm
	return _crackle


## Der eigene Bildschirm: zucken, dann schwarz.
func _stunned() -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.input_enabled = false
		player._wants_crouch = true
	_shade.color = Color(0.75,0.92,1.0,0.0)
	_shade.show()
	_effect = create_tween()
	for i in 7:
		_effect.tween_property(_shade,"color:a",0.45 if i%2==0 else 0.05,0.09)
	_effect.tween_property(_shade,"color",Color(0,0,0,1),1.5)


## Auf die Wache: Strafe abziehen, Wagen davor abstellen (nur Host).
func _book(peer: int, player: CharacterBody3D, car: Node3D) -> void:
	var population: Node3D = world.population
	var station: Node3D = population._nearest(population._destinations.police,player.global_position)
	if not station:
		_set_stop(peer,{})
		return
	var paid := _charge(peer,ARREST_FINE)
	world.crime.arrested(peer)
	_tased.erase(peer)
	if world.bodies.carrying(peer):
		world.bodies._let_go(peer,false)
	station.ensure_ground_room()
	var at: Vector3 = population._inside(station)
	if peer==multiplayer.get_unique_id():
		_release(at,paid)
	elif not multiplayer.get_peers().is_empty():
		_release.rpc_id(peer,at,paid)
	_set_stop(peer,{})
	var own: Node3D = car if car else _last_car.get(peer) if is_instance_valid(_last_car.get(peer)) else null
	if own:
		_bring_car(own,station)


func _bring_car(car: Node3D, station: Node3D) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(car) or car.is_queued_for_deletion() or car.wrecked or car.get("despawned") or car.driver_id!=0 or car.has_passengers():
		return
	var pose: Transform3D = world.population._emergency_spawn_pose(station)
	if not pose.origin.is_finite():
		return
	_place_car(world.get_path_to(car),pose)
	if not multiplayer.get_peers().is_empty():
		_place_car.rpc(world.get_path_to(car),pose)


@rpc("authority","call_remote","reliable")
func _place_car(path: NodePath, pose: Transform3D) -> void:
	var car := world.get_node_or_null(path) as CharacterBody3D
	if not car:
		return
	car.global_transform = pose
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	car.set("_remote_transform",pose)
	car.set("_heading",pose.basis.get_euler().y)
	car.reset_physics_interpolation()


@rpc("authority","call_remote","reliable")
func _release(at: Vector3, paid: int) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	_releasing = true
	if is_instance_valid(player.vehicle):
		player.vehicle.request_control(&"incapacitated")
	# Erst ganz aussteigen, sonst holt der Wagen den Spieler zurück.
	for i in 150:
		await get_tree().physics_frame
		if i>5 and not player._seat_engaged and player.car_pose<=0.0:
			break
	_releasing = false
	if not is_instance_valid(player) or not world.in_game:
		return
	player.teleport_on_foot(at+Vector3.UP*1.0)
	player._wants_crouch = false
	player.input_enabled = world._active_panel==null
	if _effect:
		_effect.kill()
	_shade.hide()
	world.wounds.curtain("Arrested",Color("#8fd8ff"),"Strafe: $%d\nDein Wagen steht in der Nähe der Wache." % paid,0.0,0.0,2.6)


# ---------------------------------------------------------------- Anzeige

func _show() -> void:
	var peer := multiplayer.get_unique_id()
	var now_phase := phase(peer)
	_panel.visible = now_phase in [PURSUE,WALK,TALK,BLUE]
	if not _panel.visible:
		return
	const Bindings := preload("res://keybindings.gd")
	var stop: Dictionary = stops[peer]
	var left := ceili(maxf(0.0,float(stop.until)-world.clock.seconds()))
	match now_phase:
		PURSUE:
			_banner.text = "POLIZEI  ·  Anhalten!  %s" % ("(%d s)" % left if multiplayer.is_server() else "")
		WALK:
			_refusing = false
			_banner.text = "Im Wagen bleiben. Der Beamte kommt zu dir."
		TALK:
			_banner.text = "%s  ·  Bußgeld $%d\n%s     %s     [Mausrad] wählen  [%s] bestätigen  (%d s)" % [stop.reason,FINE,"Zahlen" if _refusing else "▶ Zahlen","▶ Weigern" if _refusing else "Weigern",Bindings.display_name(&"interact"),left]
		BLUE:
			_banner.text = "Die Polizei will dich festnehmen. Sie benutzt Taser."
	var beat: bool = Time.get_ticks_msec()%600<300
	_lights[0].color = Color("#3f7bff") if beat else Color("#16233d")
	_lights[1].color = Color("#16233d") if beat else Color("#3f7bff")
