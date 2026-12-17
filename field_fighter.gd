extends "res://field_car.gd"

const TAKEOFF_SPEED := 34.0
const MAX_AIR_SPEED := 119.0
var taxiing := false
var _pitch := 0.0


func _ready() -> void:
	add_to_group("player_aircraft")
	add_to_group("player_fighter")
	super._ready()
	floor_snap_length = 0.0


func _build() -> void:
	body_color = Color("#576468")
	_paint = Props.material("#576468",0.52,0.44)
	_faded_paint = _paint
	var dark := Props.material("#262e35")
	var glass := Props.material("#8cb3be70",0.25,0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Props.solid_box(self,Vector3(1.70,0.82,10.6),Vector3(0,0.86,0.1))
	Props.solid_box(self,Vector3(7.5,0.18,2.1),Vector3(0,0.87,1.05))
	Props.ellipsoid(self,Vector3(0.84,0.52,5.25),Vector3(0,0.89,0.21),_paint)
	Props.ellipsoid(self,Vector3(0.45,0.33,2.55),Vector3(0,0.91,-3.43),_paint)
	Props.ellipsoid(self,Vector3(0.69,0.51,1.55),Vector3(0,1.27,-1.62),glass)
	for side in [-1,1]:
		var wing := PrismMesh.new()
		wing.size = Vector3(3.88,0.15,4.7)
		var blade := Props.piece(self,wing,Vector3(side*2.15,0.89,1.04),_paint)
		blade.rotation.y = side*0.49
		var fin := Props.box(self,Vector3(0.12,1.62,1.62),Vector3(side*0.58,1.70,3.98),_paint)
		fin.rotation.z = -side*0.19
		var nozzle := Props.cylinder(self,0.36,0.72,Vector3(side*0.40,0.86,5.10),dark)
		nozzle.rotation.x = PI/2.0
	for at in [Vector3(0,0.28,-3.0),Vector3(-0.74,0.27,1.42),Vector3(0.74,0.27,1.42)]:
		var wheel := Props.cylinder(self,0.27,0.19,at,dark)
		wheel.rotation.z = PI/2.0
	Props.solid_box(self,Vector3(1.2,0.14,3.74),Vector3(0,0.07,0.0))
	_driver_door = Props.pivot(self,Vector3(-0.74,1.18,-1.12))
	Props.area(self,Vector3(0.62,1.45,2.12),Vector3(-0.92,0.85,-1.45),&"enter_car")
	Props.area(self,Vector3(0.33,0.47,0.65),Vector3(-0.34,1.48,-1.40),&"exit_car")
	_hood = Props.pivot(self,Vector3.ZERO)
	_steering = Props.pivot(self,Vector3(0,1.12,-2.35))
	_driver_hands = Props.pivot(self,Vector3.ZERO)
	_condition_display = _dashboard_label(Vector3(0,1.19,-2.55),22)
	_condition_display.hide()
	_display = _dashboard_label(Vector3(0.27,1.23,-2.37),27)
	_instruments = _dashboard_label(Vector3(0,1.24,-2.45),28)
	_radio = _source(Vector3(0,1.1,-2.3),-21,8)
	_engine = _source(Vector3(0,0.9,3.1),-13,55)
	_engine.stream = Sounds.track(&"engine")
	_latch = _source(Vector3(0,1.1,-1.0),-12,9)
	_latch.stream = Sounds.track(&"latch")
	_blast_audio = _source(Vector3(0,0.96,1.0),-5,42)
	_blast_audio.stream = Sounds.track(&"car_blast")


func driver_position() -> Vector3:
	return to_global(Vector3(0,1.17,-1.48))


func door_position() -> Vector3:
	return to_global(Vector3(-1.22,0.89,-1.42))


func exit_position() -> Vector3:
	return to_global(Vector3(-2.20,0.88,-1.43))


func airborne() -> bool:
	return not test_move(global_transform,Vector3.DOWN*2.5)


func take_driver_seat(peer: int) -> void:
	taxiing = false
	engine_on = _can_run()
	_refresh_dashboard()
	super.take_driver_seat(peer)


func _use_control(peer: int, action: StringName, pick := false) -> void:
	if action==&"enter_car" and taxiing and absf(speed)<5.0 and absf(speed)>0.8:
		var player := _peer_player(peer)
		if player and player.global_position.distance_to(door_position())<=3.2:
			speed = 0.0
	if action in [&"enter_car",&"exit_car"] and airborne():
		return
	super._use_control(peer,action,pick)


func _set_controls(control: Vector3) -> void:
	if control.is_finite():
		_controls = control.clamp(Vector3(-1,0,-1),Vector3.ONE)
		_control_age = 0.0


func _drive(delta: float) -> void:
	if taxiing and driver_id==0:
		return
	_control_age += delta
	var powered := driver_id!=0 and engine_on and not wrecked and _can_run()
	var input := _controls if powered and _control_age<0.35 and _door_time<=0.0 else Vector3.ZERO
	var ground := is_on_floor() or test_move(global_transform,Vector3.DOWN*0.24)
	var acceleration := 19.0 if input.y>0.0 else 10.0 if ground else 4.0
	speed = move_toward(speed,maxf(0.0,input.y)*MAX_AIR_SPEED,acceleration*delta)
	var pitch_input := input.z if not ground or speed>=TAKEOFF_SPEED else 0.0
	_pitch = move_toward(_pitch,pitch_input*0.47,1.25*delta)
	var bank := input.x*0.68 if not ground else 0.0
	_heading = wrapf(_heading-input.x*(0.78 if not ground else 0.69)*delta,-PI,PI)
	rotation = Vector3(_pitch,_heading,lerpf(rotation.z,-bank,minf(delta*4.6,1.0)))
	var forward := -global_basis.z
	var lift := smoothstep(TAKEOFF_SPEED-6.0,TAKEOFF_SPEED+12.0,speed)
	var sink := lerpf(11.0,0.9,lift)
	velocity = forward*speed-Vector3.UP*sink
	if ground and pitch_input<=0.0:
		velocity.y = -0.75
	if global_position.y>390.0:
		velocity.y = minf(velocity.y,0.0)
	move_and_slide()
	if is_on_wall():
		_damage(speed,1.0)
		speed *= 0.28
	if powered:
		fuel = maxf(0.0,fuel-delta*(0.13+0.35*input.y))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if lod_skipped:
		return
	_instruments.text = "%d km/h · %d m" % [roundi(speed*3.6),roundi(global_position.y)]
	_display.text = "K / I  ·  J / L  ·  W"
