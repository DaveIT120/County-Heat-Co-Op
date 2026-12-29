extends "res://field_car.gd"
## Fahrbarer Panzer. Innen gibt es keine Fenster, nur vier Bildschirme (tank_cabin.gd). Der Fahrer lenkt; das Geschütz gehört dem,
## der oben in der Luke sitzt, sonst dem Fahrer selbst. Wer durchs Rohr zielt (tank_sight.gd), taucht ab und macht den Deckel zu.
## Autos im Weg schiebt er und zerdrückt sie (county_tanks.plough).

const Bindings := preload("res://keybindings.gd")
const Tanks := preload("res://county_tanks.gd")
const PACE := 11.0
const BACK := 5.0
const RELOAD := 3.4
const TURN := 1.15
const PITCH := Vector2(-0.10,0.32)
const HATCH := Vector3(0.48,0.62,0.25)
const SEATS := {0:Vector3(0,0.42,-0.42),1:Vector3(0.56,0.42,0.62),3:Vector3(-0.56,0.42,0.62)}
## Von 100 Punkten kostet ein direkter Raketentreffer 13, eine Explosion daneben 5.
const ARMOR_DIRECT := 0.10
const ARMOR_NEAR := 0.045

## Spieler oben in der Luke (0: keiner, dann schießt der Fahrer)
var hatch_id := 0
var sighted := false
var look := 0.0
var elevation := 0.0
var goal := Vector2.ZERO
var load_left := 0.0
var _turret: Node3D
var _barrel: Node3D
var _lid: Node3D
var _kick := 0.0
var _corners := [Vector3(-1.4,0,-2.7),Vector3(1.4,0,-2.7),Vector3(-1.4,0,2.7),Vector3(1.4,0,2.7),Vector3(0,0,0)]
var _tell := 0.0
var _cabin: Node3D
var _sight: CanvasLayer
var _own := false
var _scope_was_third := false
var _scoping := false
var _fov := 75.0


func _ready() -> void:
	add_to_group("player_tank")
	add_to_group("army_vehicle")
	super._ready()
	floor_snap_length = 0.6


func _build() -> void:
	body_color = Color("#58634a")
	_paint = Props.material("#58634a",0.05,0.85)
	_faded_paint = _paint
	Props.solid_box(self,Vector3(3.35,1.44,6.5),Vector3(0,0.73,0))
	Props.solid_box(self,Vector3(2.0,0.72,2.6),Vector3(0,1.82,0.2))
	var parts := Tanks._build(self)
	_turret = parts[0]
	_barrel = parts[1]
	_lid = Props.pivot(_turret,Vector3(HATCH.x,0.86,HATCH.z+0.34))
	Props.cylinder(_lid,0.35,0.05,Vector3(0,0,-0.34),Props.material("#4a5340",0.1,0.8))
	Props.box(_lid,Vector3(0.20,0.05,0.05),Vector3(0,0.045,-0.34),Props.material("#22241f"))
	_driver_door = Props.pivot(self,Vector3.ZERO)
	_passenger_door = Props.pivot(self,Vector3.ZERO)
	_hood = Props.pivot(self,Vector3.ZERO)
	_steering = Props.pivot(self,Vector3.ZERO)
	_driver_hands = Props.pivot(self,Vector3.ZERO)
	_condition_display = _dashboard_label(Vector3.ZERO,20)
	_display = _dashboard_label(Vector3.ZERO,20)
	_instruments = _dashboard_label(Vector3.ZERO,20)
	for label in [_condition_display,_display,_instruments]:
		label.hide()
	_radio = _source(Vector3(0,1.2,-0.8),-19.0,5.0)
	_engine = _source(Vector3(0,1.2,2.2),-10.0,60.0)
	_engine.stream = Sounds.track(&"engine")
	_latch = _source(Vector3(0,1.6,0),-8.0,14.0)
	_latch.stream = Sounds.track(&"latch")
	_blast_audio = _source(Vector3(0,1.5,0.5),0.0,80.0)
	_blast_audio.stream = Sounds.track(&"car_blast")


func model_title() -> String:
	return "Panzer"


# ---------------------------------------------------------------- Plätze

func crew_seat_position(index: int) -> Vector3:
	var peer := passenger_id if index==1 else rear_id if index==3 else 0
	if peer!=0 and peer==hatch_id and not sighted:
		return _turret.to_global(HATCH)
	return to_global(SEATS.get(index,SEATS[0]))


func driver_position() -> Vector3:
	return to_global(SEATS[0])


func driver_view_position(eye_offset: Vector3, _over_shoulder := 0.0) -> Vector3:
	return driver_position()+global_basis*eye_offset


func door_position() -> Vector3:
	return to_global(Vector3(-1.95,0.75,-0.2))


func exit_position() -> Vector3:
	return to_global(Vector3(-2.45,0.95,-0.2))


func passenger_door_position() -> Vector3:
	return to_global(Vector3(1.95,0.75,-0.2))


func passenger_exit_position(seat := 1) -> Vector3:
	return to_global(Vector3(2.45,0.95,1.1 if seat==3 else -0.2))


func cabin_allows_shot(_from: Vector3, _to: Vector3) -> bool:
	# Nur wer oben aus der Luke schaut, ist zu treffen. Die Figur selbst ragt dort heraus.
	return hatch_id!=0 and not sighted and _to.distance_to(_turret.to_global(HATCH+Vector3.UP*0.9))<0.95


## Sitzt dieser Spieler geschützt unter Panzerung?
func shelters(peer: int) -> bool:
	return not wrecked and has_occupant(peer) and (peer!=hatch_id or sighted)


func gunner() -> int:
	return hatch_id if hatch_id!=0 else driver_id


func _set_passenger(peer: int, leaving := 0) -> void:
	super._set_passenger(peer,leaving)
	if peer!=0 and hatch_id==0:
		_share_hatch(peer,false)
	elif leaving!=0 and leaving==hatch_id:
		_share_hatch(0,false)


func _set_driver(peer: int) -> void:
	super._set_driver(peer)
	engine_on = peer!=0 and _can_run()
	if peer==0 and hatch_id==0:
		_share_hatch(0,false)
	_refresh_dashboard()
	_publish_state()


func _share_hatch(peer: int, aiming: bool) -> void:
	_receive_hatch(peer,aiming)
	if not multiplayer.get_peers().is_empty():
		_receive_hatch.rpc(peer,aiming)


@rpc("authority","call_remote","reliable")
func _receive_hatch(peer: int, aiming: bool) -> void:
	hatch_id = peer
	sighted = aiming


## swap: Platz tauschen (Luke oder innen), sonst Zielfernrohr an oder aus.
func ask(swap: bool, aiming := false) -> void:
	if multiplayer.is_server():
		_answer(multiplayer.get_unique_id(),swap,aiming)
	else:
		_request.rpc_id(1,swap,aiming)


@rpc("any_peer","call_remote","reliable")
func _request(swap: bool, aiming: bool) -> void:
	if multiplayer.is_server():
		_answer(multiplayer.get_remote_sender_id(),swap,aiming)


func _answer(peer: int, swap: bool, aiming: bool) -> void:
	if swap:
		if passenger_seat(peer)>0 and hatch_id in [0,peer]:
			_share_hatch(0 if hatch_id==peer else peer,false)
	elif peer==gunner() and has_occupant(peer):
		_share_hatch(hatch_id,aiming)


func reset_session() -> void:
	hatch_id = 0
	sighted = false
	look = 0.0
	elevation = 0.0
	goal = Vector2.ZERO
	super.reset_session()


func sync_peer(peer: int) -> void:
	super.sync_peer(peer)
	if multiplayer.is_server():
		_receive_hatch.rpc_id(peer,hatch_id,sighted)


# ---------------------------------------------------------------- Eingaben des eigenen Spielers

func _me() -> int:
	return multiplayer.get_unique_id()


func _unhandled_input(event: InputEvent) -> void:
	if not has_occupant(_me()):
		return
	var player := _peer_player(_me())
	if not player or player.car_pose<0.98 or not player._movement_enabled():
		return
	if event.is_action_pressed("reload") and passenger_seat(_me())>0:
		ask(true)
	elif gunner()!=_me():
		return
	elif event.is_action_pressed("aim_weapon"):
		ask(false,not sighted)
	elif event.is_action_pressed("fire"):
		if not sighted and not player.third_person and hatch_id==0:
			player.gear.notice("Von innen siehst du nichts. Rechtsklick: durchs Rohr zielen.")
		elif multiplayer.is_server():
			shoot()
		else:
			_ask_shot.rpc_id(1)
	else:
		return
	get_viewport().set_input_as_handled()


@rpc("any_peer","call_remote","reliable")
func _ask_shot() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id()==gunner():
		shoot()


func muzzle() -> Vector3:
	return _barrel.global_transform*Vector3(0,0,-3.75)


## Nur Host.
func shoot() -> void:
	if load_left>0.0 or wrecked or gunner()==0:
		return
	var world: Node3D = world_site().get_parent()
	world.ordnance.launch(gunner(),&"tank",muzzle(),-_barrel.global_basis.z)
	world.population.gunshot(muzzle(),gunner())
	_shot()
	if not multiplayer.get_peers().is_empty():
		_shot.rpc()


@rpc("authority","call_remote","reliable")
func _shot() -> void:
	load_left = RELOAD
	_kick = 1.0
	world_site().get_parent().tanks.muzzle_fire(muzzle(),-_barrel.global_basis.z)


@rpc("any_peer","call_remote","unreliable_ordered")
func _receive_goal(value: Vector2) -> void:
	if value.is_finite() and multiplayer.is_server() and multiplayer.get_remote_sender_id()==gunner():
		goal = value
		for peer in multiplayer.get_peers():
			if peer!=multiplayer.get_remote_sender_id():
				_show_goal.rpc_id(peer,value)


@rpc("authority","call_remote","unreliable_ordered")
func _show_goal(value: Vector2) -> void:
	goal = value


func look_scale() -> float:
	return 0.30 if _scoping else 1.0


## Kamera im Rohr: links neben der Kanone, damit man das Rohr rechts im Bild sieht.
func sight_transform() -> Transform3D:
	return _barrel.global_transform*Transform3D(Basis.IDENTITY,Vector3(-0.33,0.12,-1.05))


func scoping_for(player: Node3D) -> bool:
	return _scoping and player.is_multiplayer_authority()


# ---------------------------------------------------------------- Fahren

func _set_controls(control: Vector3) -> void:
	if control.is_finite():
		_controls = control.clamp(Vector3(-1,-1,0),Vector3.ONE)
		_control_age = 0.0


func _sample_ground() -> void:
	_contact_count = 0
	var sum := Vector3.ZERO
	var hits := []
	var space := get_world_3d().direct_space_state
	for corner: Vector3 in _corners:
		var at := to_global(corner)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.0,at-Vector3.UP*0.7,1,[get_rid()]))
		hits.append(hit.get("position") if not hit.is_empty() and hit.normal.y>0.5 and not (hit.collider is Node and hit.collider.is_in_group("county_vehicle")) else null)
		if hits.back()!=null:
			_contact_count += 1
	if hits[0]!=null and hits[1]!=null and hits[2]!=null and hits[3]!=null:
		sum = ((hits[0]+hits[1]-hits[2]-hits[3]) as Vector3).cross((hits[0]+hits[2]-hits[1]-hits[3]) as Vector3)
		if sum.y<0.0:
			sum = -sum
	_ground_normal = sum.normalized() if sum.length_squared()>0.01 else Vector3.UP


func _drive(delta: float) -> void:
	_control_age += delta
	var control := _controls if driver_id!=0 and _door_time<=0.0 and _control_age<0.35 and engine_on and not wrecked else Vector3.ZERO
	_sample_ground()
	var braking := control.z>0.5
	speed = move_toward(speed,0.0 if braking else control.y*(PACE if control.y>0.0 else BACK),(9.0 if braking or control.y*speed<=0.0 else 4.2)*delta)
	brake_lights = braking
	# Ketten: dreht auch auf der Stelle.
	_heading = wrapf(_heading-control.x*lerpf(0.95,0.62,absf(speed)/PACE)*(-1.0 if speed<-0.4 else 1.0)*delta,-PI,PI)
	var facing := Vector3.FORWARD.rotated(Vector3.UP,_heading)
	var up := global_basis.y.lerp(_ground_normal,1.0-exp(-6.0*delta)).normalized()
	global_basis = Basis.looking_at(facing.slide(up).normalized(),up)
	var forward := facing.slide(_ground_normal).normalized()
	var world: Node3D = world_site().get_parent()
	if absf(speed)>0.3:
		speed *= world.tanks.plough(self,forward*signf(speed),absf(speed),delta,driver_id)
	var fall := velocity.y
	velocity = forward*speed
	if _contact_count>=2 or is_on_floor():
		_step_over_low_obstacle(velocity*delta)
	else:
		velocity.y = fall
	velocity.y -= GRAVITY*delta
	var incoming := velocity
	move_and_slide()
	for index in get_slide_collision_count():
		var hit := get_slide_collision(index)
		if hit.get_normal().y>0.5:
			continue
		var against := -incoming.dot(hit.get_normal())
		if hit.get_collider() is Resident:
			hit.get_collider().hit_by_vehicle(self,forward*signf(speed),maxf(against,12.0))
		elif against>1.0 and not world_site().knock_vehicle_obstacle(hit,forward*signf(speed)):
			speed = move_toward(speed,0.0,20.0*delta)
	if engine_on:
		fuel = maxf(0.0,fuel-(0.03+absf(control.y)*0.12)*delta)
	if global_position.y<-15.0:
		global_transform = _initial_transform
		_heading = horizontal_heading()
		velocity = Vector3.ZERO
		speed = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_view()
	if lod_skipped:
		return
	load_left = maxf(0.0,load_left-delta)
	_kick = maxf(0.0,_kick-delta*2.0)
	_aim(delta)
	_turret.rotation.y = look
	_barrel.rotation.x = elevation
	_barrel.position.z = -1.15+_kick*0.5
	var open := hatch_id!=0 and not sighted
	_lid.rotation.x = move_toward(_lid.rotation.x,1.9 if open else 0.0,delta*6.0)
	_engine.pitch_scale = 0.42+absf(speed)*0.028


## Der Turm dreht langsam dorthin, wo der Schütze hinschaut.
func _aim(delta: float) -> void:
	if gunner()==_me() and gunner()!=0 and not wrecked:
		var player := _peer_player(_me())
		# Im Innenraum bewegt der Blick nur den Kopf, nicht den Turm.
		if player and player._seat_engaged and (_scoping or player.third_person or hatch_id!=0):
			goal = Vector2(wrapf(player._car_look_yaw,-PI,PI),clampf(player._seat_pitch,PITCH.x,PITCH.y))
			if _scoping:
				# Nicht weit vorauslaufen, sonst rutscht das Ziel aus dem Glas.
				goal.x = wrapf(look+clampf(angle_difference(look,goal.x),-0.35,0.35),-PI,PI)
				player._car_look_yaw = goal.x
				player._seat_pitch = goal.y
			_tell -= delta
			if _tell<=0.0 and not multiplayer.get_peers().is_empty():
				_tell = 0.05
				if multiplayer.is_server():
					_show_goal.rpc(goal)
				else:
					_receive_goal.rpc_id(1,goal)
	if gunner()!=0:
		look = rotate_toward(look,goal.x,TURN*delta)
		elevation = move_toward(elevation,goal.y,0.6*delta)


# ---------------------------------------------------------------- Ansicht des eigenen Spielers

func _update_view() -> void:
	var inside := has_occupant(_me()) and not wrecked
	var player := _peer_player(_me()) if inside or _own else null
	if not player:
		return
	var seated: bool = inside and player._seat_engaged and player.car_pose>0.98
	var aiming := seated and sighted and gunner()==_me()
	if aiming!=_scoping:
		_scoping = aiming
		if aiming:
			_scope_was_third = player.third_person
			_fov = player.camera.fov
			player._car_look_yaw = look
			player._seat_pitch = elevation
			if player.third_person:
				player._set_third_person(false)
		else:
			player.camera.fov = _fov
			if _scope_was_third and inside:
				player._set_third_person(true)
	if aiming:
		player.camera.fov = 22.0
		if player.third_person:
			player._set_third_person(false)
	var room: bool = seated and not aiming and not player.third_person and (hatch_id!=_me() or sighted)
	if room and not _cabin:
		_cabin = preload("res://tank_cabin.gd").new()
		add_child(_cabin)
		_cabin.setup(self)
	if _cabin:
		_cabin.show_for(player,room)
	if seated and not _sight:
		_sight = preload("res://tank_sight.gd").new()
		add_child(_sight)
		_sight.setup(self)
	if _sight:
		_sight.visible = seated
	_own = inside


func _exit_tree() -> void:
	var player := _peer_player(_me()) if is_inside_tree() and multiplayer.has_multiplayer_peer() else null
	if player and _cabin:
		_cabin.show_for(player,false)
	if player and _scoping:
		player.camera.fov = _fov


# ---------------------------------------------------------------- Schaden

func _damage(_impact: float, _front: float) -> void:
	pass


func receive_bullet_damage(_body_hits: int, _wheels: Array[int], _weapon: StringName) -> void:
	pass


## Explosion (Host). Panzerung schluckt fast alles, viele Treffer machen ihn trotzdem kaputt.
func take_blast(amount: float, peer: int, direct: bool) -> void:
	if wrecked:
		return
	condition.x = maxf(0.0,condition.x-amount*(ARMOR_DIRECT if direct else ARMOR_NEAR))
	set_meta("blame",peer)
	_update_damage_state(0.0)
	_publish_condition()


func _refresh_damage_effect() -> void:
	super._refresh_damage_effect()
	if wrecked and not has_meta("charred"):
		set_meta("charred",true)
		load("res://county_ordnance.gd").blacken(self)
