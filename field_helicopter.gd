extends "res://field_car.gd"

const Bindings := preload("res://keybindings.gd")
const FLIGHT_CEILING := 240.0
const CLIMB_SPEED := 10.0
const DESCENT_SPEED := 8.0
const MAX_PITCH := deg_to_rad(15.0)
const MAX_BANK := deg_to_rad(24.0)
var _rotor: Node3D
var _tail_rotor: Node3D
var _rotor_speed := 0.0


func _ready() -> void:
	add_to_group("player_helicopter")
	super._ready()
	floor_snap_length = 0.0


func _build() -> void:
	body_color = Color("#d8813d")
	_paint = Props.material(body_color.to_html(),0.36,0.44)
	_faded_paint = _paint
	Props.solid_box(self,Vector3(2.24,2.25,4.35),Vector3(0,1.12,-0.23))
	Props.solid_box(self,Vector3(0.52,0.75,3.8),Vector3(0,1.41,3.35))
	var shell := build_shell(self,_paint)
	var trim: Material = shell.trim
	_rotor = shell.rotor
	_tail_rotor = shell.tail
	_driver_door = shell.door
	Props.area(_driver_door,Vector3(0.30,0.85,1.54),Vector3(-0.15,0.08,0.85),&"enter_car")
	Props.area(_driver_door,Vector3(0.38,0.36,0.38),Vector3(0.18,0.20,1.26),&"exit_car")
	_hood = Props.pivot(self,Vector3(0,2.17,1.36))
	Props.box(_hood,Vector3(0.75,0.12,0.64),Vector3(0,0,0.26),trim)
	_condition_display = _dashboard_label(Vector3(0,2.10,1.72),22)
	_condition_display.hide()
	_steering = Props.pivot(self,Vector3(-0.49,0.99,-0.80))
	Props.box(_steering,Vector3(0.062,0.34,0.066),Vector3(0,0,0),trim)
	Props.box(_steering,Vector3(0.19,0.061,0.068),Vector3(0,0.16,0),trim)
	_driver_hands = Props.pivot(_steering,Vector3.ZERO)
	Props.box(self,Vector3(1.68,0.25,0.34),Vector3(0,1.13,-1.23),trim)
	_display = _dashboard_label(Vector3(0.29,1.16,-1.05),25)
	_instruments = _dashboard_label(Vector3(-0.49,1.16,-1.05),25)
	_radio = _source(Vector3(0,1.05,-1.16),-19.0,5.0)
	_engine = _source(Vector3(0,2.08,0.58),-18.0,24.0)
	_engine.stream = Sounds.track(&"engine")
	_latch = _source(Vector3(-1.06,1.06,-0.27),-12.0,9.0)
	_latch.stream = Sounds.track(&"latch")
	_blast_audio = _source(Vector3(0,1.75,0.9),-5.0,38.0)
	_blast_audio.stream = Sounds.track(&"car_blast")


## Sichtbarer Aufbau ohne Kollision und Bedienung. Der Polizeihubschrauber nutzt denselben.
static func build_shell(root: Node3D, paint: Material) -> Dictionary:
	var trim := Props.material("#273339")
	var window := Props.material("#9dcdd448",0.15,0.17)
	window.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	window.cull_mode = BaseMaterial3D.CULL_DISABLED
	Props.box(root,Vector3(2.22,0.19,3.70),Vector3(0,0.53,-0.28),paint)
	Props.box(root,Vector3(2.17,0.18,3.42),Vector3(0,2.22,-0.05),paint)
	Props.box(root,Vector3(2.20,1.60,0.15),Vector3(0,1.40,1.48),paint)
	var nose := Props.box(root,Vector3(2.16,0.30,1.03),Vector3(0,0.75,-1.92),paint)
	nose.rotation.x = -0.13
	var windshield_base := Vector3(0,0.88,-2.36)
	var windshield_top := Vector3(0,2.15,-1.76)
	var rise := windshield_top-windshield_base
	var windshield := Props.pivot(root,windshield_base.lerp(windshield_top,0.5))
	windshield.rotation.x = atan2(rise.z,rise.y)
	Props.box(windshield,Vector3(2.04,rise.length(),0.035),Vector3.ZERO,window)
	for x in [-1.04,0.0,1.04]:
		Props.box(windshield,Vector3(0.065,rise.length()+0.055,0.085),Vector3.RIGHT*x,trim)
	for side in [-1,1]:
		for z in [-1.64,1.46]:
			Props.box(root,Vector3(0.095,1.62,0.10),Vector3(side*1.03,1.40,z),paint)
		Props.box(root,Vector3(0.07,0.60,1.10),Vector3(side*1.05,0.89,0.78),paint)
		Props.box(root,Vector3(0.035,0.99,1.10),Vector3(side*1.05,1.62,0.78),window)
		for z in [-0.82,0.79]:
			Props.box(root,Vector3(0.12,0.57,0.13),Vector3(side*0.91,0.32,z),trim).rotation.z = side*0.43
		Props.box(root,Vector3(0.16,0.10,3.30),Vector3(side*1.11,0.06,0),trim)
		Props.box(root,Vector3(0.49,0.17,0.49),Vector3(side*0.49,0.92,-0.40),trim)
		Props.box(root,Vector3(0.47,0.57,0.12),Vector3(side*0.49,1.20,-0.14),trim)
	var boom := Props.box(root,Vector3(0.48,0.51,3.8),Vector3(0,1.48,3.33),paint)
	boom.rotation.x = -0.11
	Props.box(root,Vector3(0.18,1.14,0.62),Vector3(0,1.95,5.08),paint)
	Props.box(root,Vector3(1.50,0.12,0.49),Vector3(0,1.66,4.12),trim)
	var rotor := Props.pivot(root,Vector3(0,2.51,0))
	Props.cylinder(rotor,0.14,0.40,Vector3.ZERO,trim)
	for quarter in 2:
		Props.box(rotor,Vector3(8.15,0.04,0.22),Vector3.UP*0.15,trim).rotation.y = quarter*PI/2
	var tail := Props.pivot(root,Vector3(0.25,2.02,5.11))
	for quarter in 2:
		Props.box(tail,Vector3(0.05,1.12,0.08),Vector3.ZERO,trim).rotation.x = quarter*PI/2

	var door := Props.pivot(root,Vector3(-1.07,0.90,-1.51))
	Props.box(door,Vector3(0.075,0.61,1.72),Vector3(0,0,0.85),paint)
	Props.box(door,Vector3(0.035,0.94,1.64),Vector3(0,0.77,0.85),window)
	Props.box(door,Vector3(0.12,0.087,0.25),Vector3(0,0.15,1.31),trim)
	Props.box(root,Vector3(0.075,0.61,1.72),Vector3(1.07,0.90,-0.66),paint)
	Props.box(root,Vector3(0.035,0.94,1.64),Vector3(1.07,1.67,-0.66),window)
	return {"rotor":rotor,"tail":tail,"door":door,"trim":trim}


func driver_position() -> Vector3:
	return to_global(Vector3(-0.49,0.95,-0.47))


func door_position() -> Vector3:
	return to_global(Vector3(-1.32,0.92,-0.56))


func exit_position() -> Vector3:
	return to_global(Vector3(-1.82,0.95,-0.54))


func grounded_for_exit() -> bool:
	return absf(speed)<1.0 and absf(velocity.y)<1.0 and test_move(global_transform,Vector3.DOWN*0.12)


func _use_control(peer: int, action: StringName, pick := false) -> void:
	if action in [&"enter_car",&"exit_car"] and not grounded_for_exit():
		return
	super._use_control(peer,action,pick)


func take_driver_seat(peer: int) -> void:
	engine_on = _can_run()
	_refresh_dashboard()
	super.take_driver_seat(peer)


func _set_driver(peer: int) -> void:
	if peer==0:
		engine_on = false
		_refresh_dashboard()
	super._set_driver(peer)


func _set_controls(control: Vector3) -> void:
	if control.is_finite():
		_controls = control.clamp(-Vector3.ONE,Vector3.ONE)
		_control_age = 0.0


func _drive(delta: float) -> void:
	_control_age += delta
	var powered := driver_id!=0 and not wrecked and engine_on and _can_run()
	var control := _controls if powered and _door_time<=0.0 and _control_age<0.35 else Vector3.ZERO
	var grounded := is_on_floor()
	var forward_input := control.y if not grounded or control.z>0 else 0.0
	var turn_rate := lerpf(1.6,0.60,smoothstep(3.0,29.0,absf(speed)))
	_heading = wrapf(_heading-control.x*turn_rate*delta,-PI,PI)
	speed = move_toward(speed,forward_input*31.0,15.0*delta)
	_update_attitude(control,forward_input,grounded,delta)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,_heading)
	var vertical := -DESCENT_SPEED
	if powered:
		fuel = maxf(0.0,fuel-(0.09+0.20*control.length())*delta)
		vertical = control.z*(CLIMB_SPEED if control.z>=0 else DESCENT_SPEED)
		if control.z==0 and grounded:
			vertical = -0.25
		if vertical>0:
			vertical = minf(vertical,maxf(0,FLIGHT_CEILING-global_position.y)*2.0)
	velocity = forward*speed+Vector3.UP*move_toward(velocity.y,vertical,20.0*delta)
	move_and_slide()
	if is_on_wall():
		speed = 0.0


func _update_attitude(control: Vector3, forward_input: float, grounded: bool, delta: float) -> void:
	var pitch := 0.0
	var bank := 0.0
	var maneuvering := absf(forward_input)>0.01 or absf(control.x)>0.01
	if maneuvering and not grounded and (control.z>0.0 or not test_move(global_transform,Vector3.DOWN*0.85)):
		pitch = -forward_input*MAX_PITCH
		# A pedal turn in a hover needs far less bank than a turn at speed.
		var turn_load := lerpf(0.10,1.0,smoothstep(1.0,22.0,absf(speed)))
		bank = -control.x*MAX_BANK*turn_load
	var blend := 1.0-exp(-(8.0 if grounded or control.z<0.0 else 4.5)*delta)
	rotation = Vector3(lerpf(rotation.x,pitch,blend),_heading,lerpf(rotation.z,bank,blend))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if lod_skipped:
		return
	_rotor_speed = move_toward(_rotor_speed,33.0 if engine_on and not wrecked else 0.0,20.0*delta)
	_rotor.rotate_y(_rotor_speed*delta)
	_tail_rotor.rotate_x(_rotor_speed*1.8*delta)
	_engine.pitch_scale = 0.72+_rotor_speed*0.027
	_instruments.text = "%02d km/h · %dm\nTANK %d%%" % [roundi(absf(speed)*3.6),roundi(global_position.y),ceilf(fuel)]


func _refresh_dashboard() -> void:
	super._refresh_dashboard()
	_display.text = "%s ↑  %s ↓" % [Bindings.display_name(&"jump"),Bindings.display_name(&"fly_down")]
