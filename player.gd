extends CharacterBody3D

const SPEED := 6.0
const JUMP_SPEED := 5.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)
const HEAD_YAW_LIMIT := deg_to_rad(80.0)
const BODY_TURN_SPEED := deg_to_rad(390.0)
const CAMERA_OFFSETS := [
	Vector3(0, 0.66, 3.75),
	Vector3(0.85, 0.22, 3.3),
	Vector3(-0.85, 0.22, 3.3),
]
const SYNC_INTERVAL := 0.05
const PlayerHUD := preload("res://hud.gd")
const Bindings := preload("res://keybindings.gd")

var jacket_color := Color("#ce833c")
var health := 100
var flying := false
var hud: PlayerHUD
var input_enabled := true
var third_person := false
var _camera_view := 0
var _camera_offset: Vector3 = CAMERA_OFFSETS[0]
var _view_yaw := 0.0
var _sync_time := 0.0
var _remote_position: Vector3
var _remote_yaw := 0.0
var _remote_head_yaw := 0.0
var _remote_pitch := 0.0
var _remote_motion := Vector2.ZERO
var _remote_grounded := true

@onready var camera: Camera3D = $Camera3D
@onready var camera_arm: SpringArm3D = $CameraArm
@onready var third_person_camera: Camera3D = $CameraArm/ThirdPersonCamera
@onready var model: Node3D = $CrewModel
@onready var spawn_transform := global_transform
@onready var spawn_pitch := camera.rotation.x
@onready var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _ready() -> void:
	_remote_position = global_position
	_remote_yaw = rotation.y
	_view_yaw = rotation.y
	model.build(jacket_color)
	if is_multiplayer_authority():
		camera_arm.add_excluded_object(get_rid())
		_sync_cameras()
		camera.make_current()
		model.hide()
		var layer := CanvasLayer.new()
		layer.layer = 0
		add_child(layer)
		hud = PlayerHUD.new()
		hud.player = self
		layer.add_child(hud)
	else:
		$Collision.disabled = true
		camera_arm.process_mode = Node.PROCESS_MODE_DISABLED


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed("toggle_camera"):
		_set_third_person(not third_person)
		return
	if third_person and event.is_action_pressed("cycle_camera_view"):
		_cycle_camera_view()
		return
	for slot in Bindings.SLOT_ACTIONS.size():
		if event.is_action_pressed(Bindings.SLOT_ACTIONS[slot]):
			hud.active_slot = slot
			hud.queue_redraw()
			return
	if OS.is_debug_build() and event.is_action_pressed("preview_damage"):
		apply_damage(10, global_position + global_basis.x * 5.0)
	elif event is InputEventMouseMotion:
		_look(event.relative)


func _look(relative: Vector2) -> void:
	_view_yaw = wrapf(_view_yaw - relative.x * MOUSE_SENSITIVITY, -PI, PI)
	camera.rotation.x = clampf(camera.rotation.x - relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)
	_sync_cameras()


func _set_third_person(enabled: bool) -> void:
	third_person = enabled
	if enabled:
		third_person_camera.make_current()
	else:
		camera.make_current()
	model.visible = third_person and camera_arm.get_hit_length() > 0.85


func _cycle_camera_view() -> void:
	_camera_view = (_camera_view + 1) % CAMERA_OFFSETS.size()


func _sync_cameras() -> void:
	camera.rotation.y = angle_difference(rotation.y, _view_yaw)
	var pitch := clampf(camera.rotation.x, deg_to_rad(-65.0), deg_to_rad(50.0))
	var look_basis := Basis.from_euler(Vector3(pitch, camera.rotation.y, 0))
	var arm_offset_basis := Basis.looking_at(-_camera_offset)
	# Cast from the player toward the offset camera so shoulder views also collide.
	camera_arm.basis = look_basis * arm_offset_basis
	camera_arm.spring_length = _camera_offset.length()
	third_person_camera.basis = arm_offset_basis.inverse()


func _head_yaw() -> float:
	return clampf(angle_difference(rotation.y, _view_yaw), -HEAD_YAW_LIMIT, HEAD_YAW_LIMIT)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var blend := 1.0 - exp(-18.0 * delta)
		global_position = global_position.lerp(_remote_position, blend)
		var previous_yaw := rotation.y
		rotation.y = lerp_angle(rotation.y, _remote_yaw, blend)
		var turn_rate := angle_difference(previous_yaw, rotation.y) / delta
		model.animate(delta, _remote_motion, _remote_grounded, _remote_pitch, _remote_head_yaw, turn_rate)
		return

	var axes := Vector2.ZERO
	var jump := false
	if input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		axes = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		jump = Input.is_action_just_pressed("jump")
	_move_local(delta, axes, jump)


func apply_damage(amount: int, source_position: Vector3) -> void:
	if not is_multiplayer_authority() or amount <= 0 or health == 0:
		return
	var loss := mini(health, amount)
	health -= loss
	hud.health = health
	hud.show_hit(loss, source_position)


func set_weapon_slot(slot: int, item_name: String, loaded: int, spare: int) -> void:
	if hud == null or slot < 0 or slot > 1:
		return
	hud.item_names[slot] = item_name if not item_name.is_empty() else "Leer"
	hud.magazine[slot] = maxi(0, loaded)
	hud.reserve[slot] = maxi(0, spare)
	hud.queue_redraw()


func set_throwables(item_name: String, count: int) -> void:
	if hud == null:
		return
	hud.item_names[2] = item_name if count > 0 else "Leer"
	hud.throwables = maxi(0, count)
	hud.queue_redraw()


func _move_local(delta: float, axes: Vector2, jump: bool) -> void:
	if jump and is_on_floor():
		velocity.y = JUMP_SPEED
	var previous_yaw := rotation.y
	var direction := _turn_and_move(delta, axes)
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if flying:
		var lift := 0.0
		if input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			lift = Input.get_action_strength("jump") - Input.get_action_strength("fly_down")
		velocity = (direction + Vector3.UP * lift).limit_length() * 45.0
		if axes.y < 0 and Input.is_action_pressed("fly_boost"):
			velocity *= 4.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	var traveled_velocity := get_real_velocity()

	if global_position.y < -8.0:
		global_transform = spawn_transform
		health = 100
		hud.health = health
		hud.queue_redraw()
		camera.rotation.x = spawn_pitch
		_view_yaw = rotation.y
		velocity = Vector3.ZERO
		traveled_velocity = Vector3.ZERO
		previous_yaw = rotation.y

	if third_person:
		_camera_offset = _camera_offset.lerp(CAMERA_OFFSETS[_camera_view], 1.0 - exp(-12.0 * delta))
	_sync_cameras()
	var body_velocity := transform.basis.inverse() * traveled_velocity
	var planar_motion := Vector2(body_velocity.x, body_velocity.z)
	var turn_rate := angle_difference(previous_yaw, rotation.y) / delta
	if third_person:
		model.visible = camera_arm.get_hit_length() > 0.85
	model.animate(delta, planar_motion, is_on_floor(), camera.rotation.x, _head_yaw(), turn_rate)

	if multiplayer.get_peers().is_empty():
		return
	_sync_time += delta
	if _sync_time >= SYNC_INTERVAL:
		_sync_time -= SYNC_INTERVAL
		_receive_motion.rpc(global_position, rotation.y, camera.rotation.x, _head_yaw(), planar_motion, is_on_floor())


func _turn_and_move(delta: float, axes: Vector2) -> Vector3:
	var turn_step := BODY_TURN_SPEED * delta
	if axes.is_zero_approx():
		var excess_yaw := angle_difference(rotation.y, _view_yaw) - _head_yaw()
		rotation.y += clampf(excess_yaw, -turn_step, turn_step)
		return Vector3.ZERO

	var desired := Basis(Vector3.UP, _view_yaw) * Vector3(axes.x, 0.0, axes.y)
	var heading := atan2(-desired.x, -desired.z)
	var turn_error := absf(angle_difference(rotation.y, heading))
	var eased_step := turn_error * (1.0 - exp(-18.0 * delta))
	rotation.y = rotate_toward(rotation.y, heading, minf(turn_step, eased_step))
	return desired


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_motion(placement: Vector3, yaw: float, pitch: float, head_yaw: float, motion: Vector2, grounded: bool) -> void:
	_remote_position = placement
	_remote_yaw = yaw
	_remote_pitch = pitch
	_remote_head_yaw = clampf(head_yaw, -HEAD_YAW_LIMIT, HEAD_YAW_LIMIT)
	_remote_motion = motion
	_remote_grounded = grounded
	if global_position.distance_squared_to(placement) > 16.0:
		global_position = placement
		rotation.y = yaw
