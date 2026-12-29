extends "res://field_car.gd"
## Zweiräder: Motorrad (schnell, legt sich in die Kurve, Platz für einen Mitfahrer) und Fahrrad (leise, ohne Tank).
## Lenken, Boden und Netzwerk kommen aus field_car.gd. Der Fahrer sitzt mit seiner ganzen Figur darauf, bei einem
## harten Aufprall fliegt er als Ragdoll herunter.

## true = Fahrrad
var pedal := false
const THROW := 7.0
var _frame: Node3D
var _fork: Node3D
var _crank: Node3D
var _roll := 0.0
var _turn := 0.0
var _phase := 0.0
var _riders := {}


func _ready() -> void:
	add_to_group("two_wheeler")
	super._ready()
	# Kein Kofferraum, kein Handschuhfach.
	for child in get_children():
		if child is Area3D and child.get_meta("interaction",&"") in [&"car_trunk",&"car_glovebox"]:
			child.queue_free()
	_damage_fx.position = Vector3(0,0.6,0)
	process_priority = 20


func _build() -> void:
	body_color = Color([ "#b3392f","#2c5f8a","#2f2f33","#d08a2a","#3f7a4d","#7b4aa0"][absi(hash(str(name)))%6])
	_paint = Props.material(body_color.to_html(),0.36,0.44)
	_faded_paint = _paint
	# Lackierbar, darum darf der Lack nicht mit den anderen Farben verschmelzen.
	_paint.set_meta("live",true)
	_frame = Props.pivot(self,Vector3.ZERO)
	_fork = Props.pivot(_frame,Vector3(0,0,-0.62 if not pedal else -0.46))
	_hood = Props.pivot(_frame,Vector3.ZERO)
	_steering = Props.pivot(_fork,Vector3.ZERO)
	_driver_hands = Props.pivot(_steering,Vector3.ZERO)
	_driver_door = Props.pivot(self,Vector3.ZERO)
	Props.solid_box(self,Vector3(0.46 if not pedal else 0.36,0.62,1.95 if not pedal else 1.55),Vector3(0,0.62,0))
	Props.solid_box(self,Vector3(0.40,0.12,1.50 if not pedal else 1.20),Vector3(0,0.09,0))
	Props.area(self,Vector3(0.75,1.0,1.9),Vector3(0,0.62,0),&"enter_car")
	Props.area(_fork,Vector3(0.36,0.20,0.22),Vector3(0,1.12,0.10),&"exit_car")
	if pedal:
		_bicycle()
	else:
		_motorbike()
	_weld()
	_display = _dashboard_label(Vector3(0,1.16,-0.40),18)
	_instruments = _dashboard_label(Vector3(0,1.13,-0.44),18)
	_condition_display = _dashboard_label(Vector3(0,1.5,0),20)
	_condition_display.hide()
	_radio = _source(Vector3(0,1.0,0),-60.0,2.0)
	_engine = _source(Vector3(0,0.5,0),-17.0,26.0)
	_engine.stream = Sounds.track(&"engine")
	_latch = _source(Vector3(0,0.8,0),-20.0,6.0)
	_latch.stream = Sounds.track(&"cloth")
	_blast_audio = _source(Vector3(0,0.7,0),-5.0,38.0)
	_blast_audio.stream = Sounds.track(&"car_blast")


## Rund 45 Einzelteile werden je bewegliche Gruppe zu ein, zwei Meshes.
func _weld() -> void:
	const Merge := preload("res://static_merge.gd")
	var apart: Array = [_fork,_hood]
	for i in _wheels.size():
		wheel_entities[i].rubber.set_meta("keep_live",true)
		apart.append(_wheels[i])
		Merge.plain(_wheels[i],[],1000.0)
	if _crank:
		apart.append(_crank)
	Merge.plain(_frame,apart,1000.0)
	Merge.plain(_fork,[_steering],1000.0)


## Vier Radstellen für field_car.gd, zu sehen ist je eine vorn und hinten.
func _add_wheels(front: float, back: float, wide: float, rubber: Material, rim: Material) -> void:
	for side in [-1,1]:
		for z in [front,back]:
			var wheel := Props.pivot(_frame,Vector3(side*0.03,WHEEL_HEIGHT,z))
			var tire: MeshInstance3D
			if side<0:
				var middle := Props.pivot(wheel,Vector3(0.03,0,0))
				if pedal:
					# Reifen aus kurzen Stücken und Speichen, damit man hindurchsieht.
					for i in 14:
						var piece := Props.box(middle,Vector3(wide,0.045,0.155),Vector3.ZERO,rubber)
						piece.position = Vector3(0,cos(TAU*i/14.0),sin(TAU*i/14.0))*0.32
						piece.rotation.x = TAU*i/14.0
						tire = piece
					for i in 5:
						Props.box(middle,Vector3(0.010,0.62,0.010),Vector3.ZERO,rim).rotation.x = PI*i/5.0
					Props.box(middle,Vector3(0.08,0.06,0.06),Vector3.ZERO,rim)
				else:
					tire = Props.cylinder(middle,0.34,wide,Vector3.ZERO,rubber)
					tire.rotation.z = PI*0.5
					var hub := Props.cylinder(middle,0.21,wide+0.012,Vector3.ZERO,rim)
					hub.rotation.z = PI*0.5
					for i in 3:
						Props.box(middle,Vector3(wide+0.020,0.40,0.045),Vector3.ZERO,rubber).rotation.x = PI*i/3.0
			else:
				tire = Props.box(wheel,Vector3.ONE*0.01,Vector3.ZERO,rubber)
				tire.hide()
			_wheels.append(wheel)
			var target := Wheel.new()
			target.index = wheel_entities.size()
			target.name = "Wheel%d" % target.index
			target.collision_layer = Wheel.SHOT_LAYER
			target.collision_mask = 0
			target.rubber = tire
			add_child(target)
			target.position = wheel.position
			var shape := CollisionShape3D.new()
			var contact := CylinderShape3D.new()
			contact.radius = 0.34
			contact.height = 0.12
			shape.shape = contact
			target.add_child(shape)
			shape.rotation.z = PI*0.5
			wheel_entities.append(target)


func _lamps(front: Vector3, back: Vector3, size: float) -> void:
	var lamp := Props.material("#b6c4ac")
	lamp.emission_enabled = true
	lamp.emission = Color("#fff1c4")
	_head_skins.append(lamp)
	Props.box(_fork,Vector3(size,size,0.05),front-_fork.position,lamp)
	var tail := Props.material("#743633")
	tail.emission_enabled = true
	tail.emission = Color("#f14828")
	_tail_skins.append(tail)
	Props.box(_frame,Vector3(size,size*0.45,0.04),back,tail)


func _motorbike() -> void:
	var rubber := Props.material("#202226")
	var trim := Props.material("#232d30",0.23)
	var steel := Props.material("#92978d",0.66,0.36)
	var leather := Props.material("#2a2522")
	_add_wheels(-0.76,0.74,0.15,rubber,steel)
	# Tank, Sitzbank, Heck
	Props.box(_frame,Vector3(0.30,0.24,0.52),Vector3(0,0.86,-0.22),_paint)
	Props.box(_frame,Vector3(0.24,0.10,0.40),Vector3(0,1.00,-0.22),_paint)
	Props.box(_frame,Vector3(0.29,0.11,0.80),Vector3(0,0.82,0.42),leather)
	Props.box(_frame,Vector3(0.22,0.13,0.34),Vector3(0,0.83,0.90),_paint).rotation.x = 0.22
	Props.box(_frame,Vector3(0.20,0.035,0.46),Vector3(0,0.72,0.86),trim).rotation.x = 0.30
	# Motor und Rahmen
	Props.box(_frame,Vector3(0.32,0.30,0.42),Vector3(0,0.47,-0.02),trim)
	for i in 4:
		Props.box(_frame,Vector3(0.36,0.018,0.24),Vector3(0,0.62+i*0.034,-0.08),steel)
	Props.box(_frame,Vector3(0.05,0.62,0.06),Vector3(0,0.68,-0.46),steel).rotation.x = -0.55
	for side in [-1.0,1.0]:
		Props.box(_frame,Vector3(0.045,0.055,0.66),Vector3(side*0.12,0.42,0.44),steel)
		Props.box(_frame,Vector3(0.05,0.36,0.05),Vector3(side*0.13,0.60,0.62),steel).rotation.x = -0.25
		Props.box(_frame,Vector3(0.14,0.03,0.07),Vector3(side*0.26,0.33,0.05),steel)
	Props.box(_frame,Vector3(0.085,0.085,0.92),Vector3(0.19,0.33,0.48),steel).rotation.x = 0.10
	Props.box(_frame,Vector3(0.10,0.10,0.16),Vector3(0.19,0.285,0.90),trim).rotation.x = 0.10
	# Gabel, Lenker, Lampe
	for side in [-1.0,1.0]:
		Props.box(_fork,Vector3(0.042,0.78,0.042),Vector3(side*0.105,0.70,0.02),steel).rotation.x = -0.36
		Props.box(_fork,Vector3(0.26,0.032,0.032),Vector3(side*0.22,1.10,0.17),trim).rotation = Vector3(0,side*0.25,0)
		Props.box(_fork,Vector3(0.12,0.045,0.045),Vector3(side*0.35,1.10,0.20),rubber).rotation = Vector3(0,side*0.25,0)
		Props.box(_fork,Vector3(0.02,0.15,0.02),Vector3(side*0.24,1.18,0.15),trim)
		Props.box(_fork,Vector3(0.11,0.07,0.02),Vector3(side*0.26,1.27,0.15),steel)
	Props.box(_fork,Vector3(0.19,0.05,0.36),Vector3(0,0.72,-0.14),_paint)
	Props.box(_fork,Vector3(0.22,0.18,0.13),Vector3(0,0.98,-0.05),trim)
	Props.box(_fork,Vector3(0.16,0.05,0.10),Vector3(0,1.13,0.12),trim)
	_lamps(Vector3(0,0.98,-0.76),Vector3(0,0.86,1.08),0.15)
	_passenger_door = Props.pivot(self,Vector3.ZERO)
	Props.area(_passenger_door,Vector3(0.40,0.6,0.7),Vector3(0.30,0.9,0.66),&"enter_passenger")
	Props.area(_passenger_door,Vector3(0.34,0.2,0.3),Vector3(0,1.2,0.30),&"exit_passenger")


func _bicycle() -> void:
	var rubber := Props.material("#202226")
	var steel := Props.material("#a4a9a4",0.6,0.36)
	var leather := Props.material("#3a2a20")
	_add_wheels(-0.56,0.54,0.045,rubber,steel)
	var tube := func(a: Vector3, b: Vector3, thick: float, skin: Material, parent: Node3D) -> void:
		var part := Props.box(parent,Vector3(thick,thick,a.distance_to(b)),(a+b)*0.5,skin)
		part.basis = Basis.looking_at((b-a).normalized(),Vector3.UP if absf((b-a).normalized().y)<0.95 else Vector3.BACK)
	var head := Vector3(0,0.86,-0.36)
	var crank := Vector3(0,0.32,0.02)
	var saddle := Vector3(0,0.82,0.20)
	var hub := Vector3(0,0.35,0.54)
	for line in [[head,crank,0.045],[head+Vector3(0,-0.06,0.01),saddle+Vector3(0,-0.04,-0.01),0.036],[crank,saddle+Vector3(0,0.06,0.02),0.040]]:
		tube.call(line[0],line[1],line[2],_paint,_frame)
	for side in [-1.0,1.0]:
		tube.call(crank+Vector3(side*0.04,0,0),hub+Vector3(side*0.05,0,0),0.022,_paint,_frame)
		tube.call(saddle+Vector3(side*0.03,-0.06,0),hub+Vector3(side*0.05,0,0),0.020,_paint,_frame)
		tube.call(Vector3(side*0.045,0.35,-0.10),Vector3(side*0.045,0.80,0.07),0.026,steel,_fork)
		Props.box(_fork,Vector3(0.20,0.026,0.026),Vector3(side*0.11,1.02,0.08),steel)
		Props.box(_fork,Vector3(0.026,0.026,0.13),Vector3(side*0.23,1.02,0.14),rubber)
	tube.call(Vector3(0,0.80,0.08),Vector3(0,1.02,0.08),0.032,steel,_fork)
	Props.box(_frame,Vector3(0.17,0.055,0.27),Vector3(0,0.94,0.24),leather)
	Props.box(_frame,Vector3(0.03,0.09,0.03),Vector3(0,0.89,0.23),steel)
	Props.box(_frame,Vector3(0.012,0.020,0.52),Vector3(0.055,0.40,0.28),rubber)
	_crank = Props.pivot(_frame,crank)
	Props.box(_crank,Vector3(0.012,0.16,0.16),Vector3(0.055,0,0),steel)
	for side in [-1.0,1.0]:
		Props.box(_crank,Vector3(0.018,0.17,0.024),Vector3(side*0.075,side*-0.085,0),steel)
		Props.box(_crank,Vector3(0.09,0.020,0.07),Vector3(side*0.13,side*-0.17,0),rubber).name = "Pedal%d" % int(side>0.0)
	_lamps(Vector3(0,0.92,-0.52),Vector3(0,0.72,0.40),0.065)


# ---------------------------------------------------------------- Plätze

func driver_position() -> Vector3:
	return to_global(Vector3(0,1.02 if not pedal else 1.12,0.20 if not pedal else 0.24))


func crew_seat_position(index: int) -> Vector3:
	return driver_position() if index==0 else to_global(Vector3(0,1.08,0.62))


func driver_view_position(eye_offset: Vector3, _over_shoulder := 0.0) -> Vector3:
	var ahead := Vector3(0,0.0,-0.14) if pedal else Vector3(0,-0.06,-0.13)
	return to_global(Basis(Vector3.BACK,_roll)*(to_local(driver_position())+eye_offset+ahead))


func door_position() -> Vector3:
	return to_global(Vector3(-0.62,0.95,0.20))


func exit_position() -> Vector3:
	return to_global(Vector3(-0.95,0.95,0.20))


func passenger_door_position() -> Vector3:
	return to_global(Vector3(0.62,0.95,0.55))


func passenger_exit_position(_seat := 1) -> Vector3:
	return to_global(Vector3(0.95,0.95,0.55))


func passenger_available() -> bool:
	return not pedal and not wrecked and passenger_id==0 and driver_id!=0


func cabin_box() -> AABB:
	return AABB(Vector3(-0.35,0.75,-0.45),Vector3(0.70,1.25,1.30))


## Nichts schützt den Fahrer.
func cabin_allows_shot(_from: Vector3, _to: Vector3) -> bool:
	return true


func top_speed() -> float:
	return 9.6 if pedal else MAX_SPEED*1.45


# ---------------------------------------------------------------- Fahren

func _can_run() -> bool:
	return not wrecked if pedal else super._can_run()


func take_driver_seat(peer: int) -> void:
	engine_on = _can_run()
	super.take_driver_seat(peer)
	_refresh_dashboard()


func _set_driver(peer: int) -> void:
	if peer==0:
		engine_on = false
		_refresh_dashboard()
	super._set_driver(peer)


func _drive(delta: float) -> void:
	super._drive(delta)
	if pedal:
		fuel = 100.0


func model_title() -> String:
	return "Fahrrad" if pedal else "Motorrad"


func _update_damage_state(delta: float) -> void:
	if not pedal:
		super._update_damage_state(delta)
	elif condition.x<=0.0 and not wrecked:
		# Ein Fahrrad brennt und explodiert nicht, es bricht zusammen.
		if driver_id!=0:
			_throw_riders(-global_basis.z*2.0+Vector3.UP*2.2)
		wrecked = true
		speed = 0.0
		_publish_state()
		_publish_condition()


## Kleiner als ein Auto: Ein Treffer am Rahmen richtet mehr an, ein geplatzter Reifen wirft in voller Fahrt um.
func receive_bullet_damage(body_hits: int, wheels: Array[int], weapon: StringName) -> void:
	if not multiplayer.is_server() or wrecked:
		return
	super.receive_bullet_damage(body_hits*2,wheels,weapon)
	for index in wheels:
		if index<wheel_entities.size() and wheel_entities[index].health<=0.0:
			# Vorn und hinten gibt es je zwei Radstellen für ein sichtbares Rad.
			wheel_entities[(index+2)%4].set_health(0.0)
			if absf(speed)>7.0 and driver_id!=0:
				_throw_riders(-global_basis.z*minf(absf(speed)*0.45,8.0)+Vector3.UP*3.0)
	if pedal and condition.x<=0.0:
		_update_damage_state(0.0)


func _damage(impact: float, front: float) -> void:
	if not pedal:
		super._damage(impact,front)
	if impact>THROW and driver_id!=0 and multiplayer.is_server():
		_throw_riders(-global_basis.z*minf(impact*0.55,9.0)+Vector3.UP*3.4)


## Host: Alle vom Sattel.
func _throw_riders(push: Vector3) -> void:
	for peer in [driver_id,passenger_id]:
		if peer==0:
			continue
		if peer==multiplayer.get_unique_id():
			_thrown(push)
		else:
			_thrown.rpc_id(peer,push)
	passenger_id = 0
	_set_driver(0)
	_door_time = 0.0


## Beim Fahrer: sofort vom Sitz und als Ragdoll davon.
@rpc("authority","call_remote","reliable")
func _thrown(push: Vector3) -> void:
	var player := _peer_player(multiplayer.get_unique_id())
	if not player:
		return
	var at: Vector3 = player.global_position
	player._seat_engaged = false
	player._seat_elapsed = 1.0
	player.car_pose = 0.0
	player.vehicle = null
	player.collider.disabled = false
	player.global_position = at+Vector3.UP*0.25
	player.camera.rotation = Vector3.ZERO
	player._set_third_person(player._seat_was_third)
	world_site().get_parent().tumble.knock(push,4)


func _refresh_dashboard() -> void:
	super._refresh_dashboard()
	_display.text = ""
	if pedal:
		_engine.stop()
	else:
		_engine.volume_db = -14.0
		_engine.max_distance = 30.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if lod_skipped:
		return
	_engine.pitch_scale = 0.85+absf(speed)*0.052
	_turn = lerpf(_turn,clampf(_controls.x if driver_id!=0 else 0.0,-1.0,1.0),1.0-exp(-7.0*delta))
	# Im Stand lehnt es auf dem Ständer, in der Kurve legt es sich hinein.
	var wanted := 0.13 if driver_id==0 else -_turn*lerpf(0.0,0.52 if not pedal else 0.30,smoothstep(2.0,16.0 if not pedal else 8.0,absf(speed)))
	_roll = lerpf(_roll,wanted,1.0-exp(-6.0*delta))
	_frame.rotation.z = _roll
	_steering.rotation = Vector3.ZERO
	_fork.rotation.y = -_turn*lerpf(0.50,0.10,smoothstep(1.0,12.0,absf(speed)))
	for wheel in _wheels:
		wheel.rotation.y = 0.0
		if wheel.position.z<0.0:
			wheel.position.x = 0.03*signf(wheel.position.x)
	if _crank:
		_phase = wrapf(_phase-speed*delta*1.35,-PI,PI)
		_crank.rotation.x = _phase
	_instruments.text = "" if pedal else "%d km/h   TANK %d%%" % [roundi(absf(speed)*3.6),ceilf(fuel)]


# ---------------------------------------------------------------- Der Fahrer obendrauf

func _process(_delta: float) -> void:
	if driver_id==0 and passenger_id==0 and _riders.is_empty():
		return
	var present := {}
	for peer in [driver_id,passenger_id]:
		var player := _peer_player(peer) if peer!=0 else null
		if player and player.car_pose>0.35:
			present[player] = true
			_pose_rider(player,peer==passenger_id and peer!=driver_id)
	for player in _riders.keys():
		if not present.has(player) and is_instance_valid(player):
			player.model.rotation = Vector3.ZERO
			player.model.position = Vector3.ZERO
	_riders = present


func _pose_rider(player: Node3D, behind: bool) -> void:
	var model: Node3D = player.model
	var share := smoothstep(0.35,1.0,player.car_pose)
	# Mit dem Rad kippen, Drehpunkt am Boden.
	var foot := player.to_local(global_position)
	var turn := Basis(Vector3.BACK,_roll*share)
	model.basis = turn
	model.position = foot-turn*foot
	var bow := (0.46 if pedal else 0.20 if behind else 0.34)*share
	model._hips.rotation = Vector3(-bow,0,0)
	model._torso.rotation = Vector3(-0.10*share,0,0)
	model._head.rotation.x += bow*0.8
	for side in 2:
		var out := -1.0 if side==0 else 1.0
		var lift := 1.02
		var bend := -1.32
		if pedal:
			var swing := _phase+(0.0 if side==0 else PI)
			lift = 0.86-0.40*cos(swing)
			bend = -1.02+0.42*cos(swing)-0.22*sin(swing)
		model._thighs[side].rotation = Vector3((lift+bow)*share,0,out*(0.10 if pedal else 0.30)*share)
		model._shins[side].rotation = Vector3(bend*share,0,0)
		var grip := _fork.to_global(Vector3(out*(0.23 if pedal else 0.35),1.05 if pedal else 1.12,0.15 if pedal else 0.21))
		if behind:
			var mate := _peer_player(driver_id)
			grip = mate.global_transform*Vector3(out*0.20,0.05,0.02) if mate else grip
		if player.gear==null or not player.gear.equipped or side==0 or behind:
			model._reach_hand(side,model._torso.to_local(grip),share)
