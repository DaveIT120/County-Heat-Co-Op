extends Node3D

const Props := preload("res://prop_mesh.gd")
const Models := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")

var _hips: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _phase := 0.0
var _breath := 0.0
var _walk_weight := 0.0
var _air_weight := 0.0
var _turn_weight := 0.0
var _step_direction := Vector2.UP
var _run_weight := 0.0
var _hold_weight := 0.0
var _held_pistol: Node3D
var _held_parts: Dictionary
var _geometry: Node3D
var _weapon_id: StringName
var _kit := 0


func build(jacket_color: Color) -> void:
	var jacket := _material(jacket_color)
	var pants := _material(Color("#252b32"))
	var leather := _material(Color("#181d23"))
	var vest := _material(jacket_color.darkened(0.42))
	var trim := _material(jacket_color.lightened(0.53))

	_hips = _pivot(self, Vector3(0, -0.02, 0))
	_box(_hips, Vector3(0.34, 0.19, 0.24), Vector3(0, -0.012, 0), pants)
	_box(_hips, Vector3(0.44, 0.39, 0.27), Vector3(0, 0.23, 0), jacket)
	_box(_hips, Vector3(0.28, 0.26, 0.07), Vector3(0, 0.21, -0.15), vest)
	_box(_hips, Vector3(0.12, 0.035, 0.015), Vector3(0, 0.28, -0.192), trim)
	_box(_hips, Vector3(0.29, 0.31, 0.13), Vector3(0, 0.20, 0.18), vest)
	_box(_hips, Vector3(0.23, 0.025, 0.018), Vector3(0, 0.29, 0.25), trim)

	_head = _pivot(_hips, Vector3(0, 0.45, 0))
	_box(_head, Vector3(0.245, 0.28, 0.23), Vector3(0, 0.145, 0), leather)
	_box(_head, Vector3(0.21, 0.075, 0.04), Vector3(0, 0.17, -0.124), vest)
	_box(_head, Vector3(0.17, 0.025, 0.014), Vector3(0, 0.181, -0.151), trim)

	for side in [-1.0, 1.0]:
		var arm := _pivot(_hips, Vector3(side * 0.275, 0.35, 0))
		arm.rotation.z = side * 0.08
		_box(arm, Vector3(0.13, 0.41, 0.145), Vector3(0, -0.19, 0), jacket)
		_box(arm, Vector3(0.115, 0.10, 0.13), Vector3(0, -0.43, 0), leather)
		_arms.append(arm)

		var thigh := _pivot(_hips, Vector3(side * 0.09, -0.09, 0))
		_box(thigh, Vector3(0.15, 0.35, 0.19), Vector3(0, -0.17, 0), pants)
		var shin := _pivot(thigh, Vector3(0, -0.34, 0))
		_box(shin, Vector3(0.125, 0.31, 0.16), Vector3(0, -0.145, 0), pants)
		_box(shin, Vector3(0.15, 0.13, 0.25), Vector3(0, -0.36, -0.05), leather)
		_thighs.append(thigh)
		_shins.append(shin)

	_held_pistol = Props.pivot(_arms[1], Vector3(0, -0.46, 0.02))
	_held_pistol.rotation.x = -1.14
	_held_pistol.hide()


func animate(delta: float, planar_motion: Vector2, grounded: bool, pitch: float, head_yaw: float, turn_rate: float, kit := 0, seat := 0.0, weapon: StringName = &"") -> void:
	var speed := planar_motion.length()
	# Blend the stride in body space while the movement direction leads the body.
	var direction := planar_motion / speed if speed > 0.05 else Vector2.UP
	_step_direction = _step_direction.lerp(direction, 1.0 - exp(-16.0 * delta))
	_walk_weight = move_toward(_walk_weight, clampf(speed / 5.0, 0.0, 1.0), delta * 6.0)
	_run_weight = move_toward(_run_weight, smoothstep(6.1, 9.5, speed), delta * 6.8)
	_air_weight = move_toward(_air_weight, 0.0 if grounded else 1.0, delta * 8.0)
	_turn_weight = move_toward(_turn_weight, clampf(absf(turn_rate) / 5.0, 0.0, 1.0), delta * 9.0)
	_hold_weight = move_toward(_hold_weight, float((kit & 1) != 0), delta * 8.0)
	_held_pistol.visible = _hold_weight > 0.08 and seat < 0.4 and Catalog.WEAPONS.has(weapon)
	if _held_pistol.visible and (_weapon_id != weapon or _kit != kit):
		_show_weapon(weapon, kit)
	var cycle_speed := maxf(speed * lerpf(1.65, 1.87, _run_weight), _turn_weight * 10.0)
	_phase = fposmod(_phase + delta * cycle_speed, TAU)
	var stride := sin(_phase) * maxf(_walk_weight, _turn_weight * 0.27) * (1.0 - _air_weight)
	_breath = fposmod(_breath + delta * 2.4, TAU)
	var breathing := sin(_breath) * 0.007 * (1.0 - _walk_weight) * (1.0 - _air_weight)
	_hips.position.y = -0.02 + absf(stride) * 0.045 + breathing
	_hips.rotation.z = -_step_direction.x * _walk_weight * 0.13
	_hips.rotation.x = _run_weight * -0.14 * (1.0 - seat)
	_head.rotation.x = clampf(pitch, -0.65, 0.65)
	_head.rotation.y = move_toward(_head.rotation.y, head_yaw, delta * 13.0)

	for index in range(_arms.size()):
		var side := 1.0 if index == 0 else -1.0
		var step := stride * side
		var forward_step := -step * _step_direction.y
		var side_step := step * _step_direction.x
		var swing := -forward_step * lerpf(0.58, 0.86, _run_weight) - _air_weight * 0.35
		var aim := 1.14 + pitch * 0.30
		if (kit & 14) != 0:
			aim += 0.24 if (kit & 4) == 0 else -0.28
		_arms[index].rotation.x = lerpf(lerpf(swing, aim, _hold_weight), 0.95, seat)
		_arms[index].rotation.z = -side * 0.08 - side_step * 0.14 * (1.0 - seat)
		_thighs[index].rotation.x = lerpf(forward_step * lerpf(0.54, 0.80, _run_weight) + _air_weight * 0.30, 1.48, seat)
		_thighs[index].rotation.z = side_step * 0.24 * (1.0 - seat)
		_shins[index].rotation.x = lerpf(-maxf(0.0, -step) * lerpf(0.62, 1.03, _run_weight) - _air_weight * 0.60, -1.57, seat)


func _show_weapon(weapon: StringName, kit: int) -> void:
	if _weapon_id != weapon:
		if is_instance_valid(_geometry):
			_held_pistol.remove_child(_geometry)
			_geometry.queue_free()
		_geometry = Props.pivot(_held_pistol, Vector3.ZERO)
		_held_parts = Models.build(_geometry, weapon)
		_weapon_id = weapon
	_kit = kit
	var sight := &"scope" if (kit & 128) else &"dot" if (kit & 16) else &""
	var barrel := &"suppressor" if (kit & 256) else &"choke" if (kit & 512) else &"brake" if (kit & 64) else &""
	Models.show_parts(_held_parts, {&"sight": sight, &"barrel": barrel, &"magazine": &"extended" if (kit & 32) else &""})


func _pivot(parent: Node3D, placement: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = placement
	return joint


func _box(parent: Node3D, size: Vector3, placement: Vector3, surface: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = surface
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	parent.add_child(piece)
	piece.position = placement


func _material(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.85
	return surface
