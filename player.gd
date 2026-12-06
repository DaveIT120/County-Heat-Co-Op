extends CharacterBody3D

const SPEED := 6.0
const RUN_SPEED := 9.5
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
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Gear := preload("res://player_gear.gd")
const Car := preload("res://field_car.gd")

var jacket_color := Color("#ce833c")
var health := 100
var flying := false
var hud: PlayerHUD
var input_enabled := true
var third_person := false
var field_site: Node3D
var gear: Gear
var running := false
var car_pose := 0.0
var _seat_engaged := false
var _seat_elapsed := 0.0
var _seat_origin: Vector3
var _seat_was_third := false
var _car_yaw := 0.0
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
var _remote_kit := 0
var _remote_weapon: StringName
var _remote_seat := 0.0
var _remote_outfit := -1
var _remote_action_progress := 0.0
var _action_progress := 0.0
var _remote_throw_charge := -1.0
var _remote_fists := Vector3.ZERO
var _remote_service := Vector2(-1, 0)
var _remote_service_item: StringName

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
		layer.layer = 3
		add_child(layer)
		hud = PlayerHUD.new()
		hud.player = self
		layer.add_child(hud)
		gear = Gear.new()
		gear.player = self
		gear.site = field_site
		add_child(gear)
	else:
		$Collision.disabled = true
		camera_arm.process_mode = Node.PROCESS_MODE_DISABLED


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if gear.locked():
		return
	if gear.handle_input(event):
		return
	if car_pose > 0.03 and not event is InputEventMouseMotion:
		return
	if gear.busy() and not event is InputEventMouseMotion:
		return
	if event.is_action_pressed("toggle_camera"):
		_set_third_person(not third_person)
		return
	if third_person and event.is_action_pressed("cycle_camera_view"):
		_cycle_camera_view()
		return
	for slot in Bindings.SLOT_ACTIONS.size():
		if event.is_action_pressed(Bindings.SLOT_ACTIONS[slot]):
			gear.select_slot(slot)
			return
	if OS.is_debug_build() and event.is_action_pressed("preview_damage"):
		apply_damage(10, global_position + global_basis.x * 5.0, gear.test_caliber)
	elif event is InputEventMouseMotion:
		_look(event.relative)


func _look(relative: Vector2) -> void:
	var sensitivity := MOUSE_SENSITIVITY * gear.aim_look_scale()
	_view_yaw = wrapf(_view_yaw - relative.x * sensitivity, -PI, PI)
	if car_pose > 0.03 and field_site:
		var heading: float = field_site.car.horizontal_heading()
		_view_yaw = heading + clampf(angle_difference(heading, _view_yaw), -2.05, 2.05)
	camera.rotation.x = clampf(camera.rotation.x - relative.y * sensitivity, -MAX_PITCH, MAX_PITCH)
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


func facing_heading() -> float:
	return _view_yaw if is_multiplayer_authority() else _remote_yaw + _remote_head_yaw


func face_service(target: Vector3) -> void:
	var difference := target - global_position
	if Vector2(difference.x, difference.z).length() > 0.02:
		_view_yaw = atan2(-difference.x, -difference.z)
		rotation.y = _view_yaw
	camera.rotation.x = clampf((target - camera.global_position).normalized().y, -0.75, 0.1)
	_sync_cameras()


func teleport_on_foot(destination: Vector3) -> void:
	global_position = destination
	velocity = Vector3.ZERO
	running = false
	rotation.y = 0.0
	_view_yaw = rotation.y
	camera.rotation.x = spawn_pitch
	_sync_cameras()
	_sync_time = SYNC_INTERVAL


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var blend := 1.0 - exp(-18.0 * delta)
		global_position = global_position.lerp(_remote_position, blend)
		var previous_yaw := rotation.y
		rotation.y = lerp_angle(rotation.y, _remote_yaw, blend)
		var turn_rate := angle_difference(previous_yaw, rotation.y) / delta
		car_pose = lerpf(car_pose, _remote_seat, blend)
		_action_progress = lerpf(_action_progress, _remote_action_progress, blend)
		model.animate(delta, _remote_motion, _remote_grounded, _remote_pitch, _remote_head_yaw, turn_rate, _remote_kit, car_pose, _remote_weapon, _action_progress, _remote_throw_charge,
			_remote_fists, _remote_service, _remote_service_item)
		return

	var car: Car = field_site.car if field_site else null
	if car and (car.driver_id == multiplayer.get_unique_id() or car_pose > 0.0 or _seat_engaged):
		_ride(delta, car)
		return
	var axes := Vector2.ZERO
	var jump := false
	if input_enabled and not gear.locked() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		axes = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		jump = Input.is_action_just_pressed("jump")
	_move_local(delta, axes, jump)


func apply_damage(amount: int, source_position: Vector3, caliber: StringName = &"") -> void:
	if not is_multiplayer_authority() or amount <= 0 or health == 0:
		return
	var protected := roundi(float(amount) * Outfits.protection(gear.outfit[&"vest"], caliber))
	var loss := mini(health, amount - protected)
	health -= loss
	hud.health = health
	hud.show_hit(loss, source_position, protected)


func set_weapon_slot(slot: int, item_name: String, loaded: int, spare: int, caliber := "") -> void:
	if hud == null or slot < 0 or slot > 1:
		return
	hud.item_names[slot] = item_name if not item_name.is_empty() else "Leer"
	hud.magazine[slot] = maxi(0, loaded)
	hud.reserve[slot] = maxi(0, spare)
	hud.calibers[slot] = caliber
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
	running = not flying and not axes.is_zero_approx() and Input.is_action_pressed("fly_boost")
	var movement_speed := (RUN_SPEED if running else SPEED) * Outfits.movement_multiplier(gear.outfit[&"vest"])
	velocity.x = direction.x * movement_speed
	velocity.z = direction.z * movement_speed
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
	_render_and_sync(delta, planar_motion, is_on_floor(), turn_rate)


func _render_and_sync(delta: float, planar_motion: Vector2, grounded: bool, turn_rate: float) -> void:
	gear.update_gear(delta, planar_motion.length(), grounded)
	var kit := int(gear.equipped and gear.held_item == &"" and car_pose < 0.03)
	match gear.rig.action:
		&"pickup": kit |= 2
		&"reload": kit |= 4
		&"inspect": kit |= 8
	if gear.wants_aim():
		kit |= Catalog.AIM_KIT
	kit |= Catalog.encode_parts(gear.attachments) << 4
	var progress := gear.rig.action_progress()
	model.animate(delta, planar_motion, grounded, camera.rotation.x, _head_yaw(), turn_rate, kit, car_pose, gear.weapon_id, progress, gear.throw_charge,
		gear.fists.pose, gear.service_pose, gear.service_item)
	if multiplayer.get_peers().is_empty():
		return
	_sync_time += delta
	if _sync_time >= SYNC_INTERVAL:
		_sync_time -= SYNC_INTERVAL
		_receive_motion.rpc(global_position, rotation.y, camera.rotation.x, _head_yaw(), planar_motion, grounded, kit,
			car_pose, gear.weapon_id, Outfits.encode(gear.outfit), gear.held_item, progress, gear.throw_charge,
			gear.fists.pose, gear.service_pose, gear.service_item)


func _ride(delta: float, car: Car) -> void:
	var driving := car.driver_id == multiplayer.get_unique_id()
	var previous_yaw := rotation.y
	var car_heading := car.horizontal_heading()
	if driving != _seat_engaged:
		_seat_engaged = driving
		_seat_elapsed = 0.0
		_seat_origin = global_position
		if driving:
			_seat_was_third = third_person
			_set_third_person(false)
			_car_yaw = car_heading
			$Collision.disabled = true
	_seat_elapsed = minf(_seat_elapsed + delta / Car.DOOR_TIME, 1.0)
	var blend := smoothstep(0.0, 1.0, _seat_elapsed)
	var endpoint := car.driver_position() if driving else car.exit_position()
	if _seat_elapsed < 1.0:
		var waypoint := car.door_position()
		var entering_door := _seat_origin.lerp(waypoint, blend)
		var leaving_door := waypoint.lerp(endpoint, blend)
		global_position = entering_door.lerp(leaving_door, blend)
	else:
		global_position = endpoint
	car_pose = blend if driving else 1.0 - blend
	rotation.y = lerp_angle(rotation.y, car_heading, 1.0 - exp(-10.0 * delta))
	_view_yaw += angle_difference(_car_yaw, car_heading)
	_car_yaw = car_heading
	if driving and _seat_elapsed < 1.0:
		_view_yaw = lerp_angle(_view_yaw, car_heading, 1.0 - exp(-7.0 * delta))
		camera.rotation.x = lerpf(camera.rotation.x, spawn_pitch, 1.0 - exp(-6.0 * delta))
	if driving:
		var control := Vector3.ZERO
		if input_enabled and _seat_elapsed >= 1.0:
			var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			control = Vector3(axes.x, -axes.y, Input.get_action_strength("vehicle_brake"))
		car.submit_controls(control)
	elif _seat_elapsed >= 1.0:
		$Collision.disabled = false
		_set_third_person(_seat_was_third)
	running = false
	velocity = Vector3.ZERO
	_sync_cameras()
	_render_and_sync(delta, Vector2.ZERO, true, angle_difference(previous_yaw, rotation.y) / delta)


func _turn_and_move(delta: float, axes: Vector2) -> Vector3:
	var turn_step := BODY_TURN_SPEED * delta
	var desired := Basis(Vector3.UP, _view_yaw) * Vector3(axes.x, 0.0, axes.y)
	if gear.wants_aim():
		rotation.y = rotate_toward(rotation.y, _view_yaw, turn_step * 2.0)
		return desired
	if axes.is_zero_approx():
		var excess_yaw := angle_difference(rotation.y, _view_yaw) - _head_yaw()
		rotation.y += clampf(excess_yaw, -turn_step, turn_step)
		return Vector3.ZERO

	var heading := atan2(-desired.x, -desired.z)
	var turn_error := absf(angle_difference(rotation.y, heading))
	var eased_step := turn_error * (1.0 - exp(-18.0 * delta))
	rotation.y = rotate_toward(rotation.y, heading, minf(turn_step, eased_step))
	return desired


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_motion(placement: Vector3, yaw: float, pitch: float, head_yaw: float, motion: Vector2,
		grounded: bool, kit: int, seat: float, weapon: StringName, outfit: int, carried: StringName, progress: float, charge: float,
		fists: Vector3, service: Vector2, part: StringName) -> void:
	_remote_position = placement
	_remote_yaw = yaw
	_remote_pitch = pitch
	_remote_head_yaw = clampf(head_yaw, -HEAD_YAW_LIMIT, HEAD_YAW_LIMIT)
	_remote_motion = motion
	_remote_grounded = grounded
	_remote_action_progress = clampf(progress, 0.0, 1.0)
	if (_remote_kit & 14) != (kit & 14):
		_action_progress = _remote_action_progress
	_remote_kit = kit
	_remote_throw_charge = clampf(charge, -1.0, 1.0)
	_remote_fists = fists.clamp(Vector3(-1, -1, 0), Vector3(1, 1.4, 1)) if fists.is_finite() else Vector3.ZERO
	_remote_service = service.clamp(Vector2(-1, 0), Vector2(1, 6)) if service.is_finite() else Vector2(-1, 0)
	_remote_service_item = part
	_remote_weapon = weapon
	_remote_seat = clampf(seat, 0.0, 1.0)
	if _remote_outfit != outfit:
		_remote_outfit = outfit
		model.set_outfit(Outfits.decode(outfit))
	model.set_carried_item(carried)
	if global_position.distance_squared_to(placement) > 16.0:
		global_position = placement
		rotation.y = yaw
