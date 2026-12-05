extends CharacterBody3D

const SPEED := 6.0
const JUMP_SPEED := 5.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)
const SYNC_INTERVAL := 0.05
const PlayerHUD := preload("res://hud.gd")

var jacket_color := Color("#ce833c")
var health := 100
var flying := false
var hud: PlayerHUD
var input_enabled := true
var _sync_time := 0.0
var _remote_position: Vector3
var _remote_yaw := 0.0
var _remote_pitch := 0.0
var _remote_motion := Vector2.ZERO
var _remote_grounded := true

@onready var camera: Camera3D = $Camera3D
@onready var model: Node3D = $CrewModel
@onready var spawn_transform := global_transform
@onready var spawn_pitch := camera.rotation.x
@onready var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _ready() -> void:
	_remote_position = global_position
	_remote_yaw = rotation.y
	model.build(jacket_color)
	if is_multiplayer_authority():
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


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not input_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_3:
			hud.active_slot = event.physical_keycode - KEY_1
			hud.queue_redraw()
		elif event.physical_keycode == KEY_F4 and OS.is_debug_build():
			apply_damage(10, global_position + global_basis.x * 5.0)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var blend := 1.0 - exp(-18.0 * delta)
		global_position = global_position.lerp(_remote_position, blend)
		rotation.y = lerp_angle(rotation.y, _remote_yaw, blend)
		model.animate(delta, _remote_motion, _remote_grounded, _remote_pitch)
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
	var direction := transform.basis * Vector3(axes.x, 0, axes.y)
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if flying:
		var lift := 0.0
		if input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			lift = Input.get_action_strength("jump") - float(Input.is_physical_key_pressed(KEY_CTRL))
		velocity = (direction + Vector3.UP * lift).limit_length() * 45.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if global_position.y < -8.0:
		global_transform = spawn_transform
		health = 100
		hud.health = health
		hud.queue_redraw()
		camera.rotation.x = spawn_pitch
		velocity = Vector3.ZERO
		axes = Vector2.ZERO

	if multiplayer.get_peers().is_empty():
		return
	_sync_time += delta
	if _sync_time >= SYNC_INTERVAL:
		_sync_time -= SYNC_INTERVAL
		_receive_motion.rpc(global_position, rotation.y, camera.rotation.x, axes * SPEED, is_on_floor())


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_motion(placement: Vector3, yaw: float, pitch: float, motion: Vector2, grounded: bool) -> void:
	_remote_position = placement
	_remote_yaw = yaw
	_remote_pitch = pitch
	_remote_motion = motion
	_remote_grounded = grounded
	if global_position.distance_squared_to(placement) > 16.0:
		global_position = placement
		rotation.y = yaw
