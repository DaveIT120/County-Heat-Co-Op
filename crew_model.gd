extends Node3D

const Props := preload("res://prop_mesh.gd")
const Models := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Clothes := preload("res://wearable_models.gd")
const Items := preload("res://item_models.gd")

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
var _plain_color: Color
var _shirt_material: StandardMaterial3D
var _flowers: Node3D
var _glasses: Node3D
var _vest_root: Node3D
var _vest_mesh: Node3D
var _outfit: Dictionary = {}
var _carry_anchor: Node3D
var _carry_model: Node3D
var _carried_id: StringName


func build(jacket_color: Color, police := false) -> void:
	_plain_color = jacket_color
	_shirt_material = _material(jacket_color)
	var pants := Props.material("#223347" if police else "#355880")
	var seam := Props.material("#36465a" if police else "#6984a0")
	var leather := Props.material("#272727")
	var sole := Props.material("#252622" if police else "#d2c8a9")
	var skin := Props.material("#c98e69")

	_hips = _pivot(self, Vector3(0, -0.02, 0))
	Props.taper(_hips, 0.167, 0.171, 0.159, 0.67, Vector3(0, -0.037, 0), pants)
	Props.taper(_hips, 0.203, 0.177, 0.362, 0.64, Vector3(0, 0.201, 0), _shirt_material)
	Props.ellipsoid(_hips, Vector3(0.194, 0.048, 0.123), Vector3(0, 0.360, 0), _shirt_material)
	Props.ellipsoid(_hips, Vector3(0.056, 0.075, 0.059), Vector3(0, 0.412, 0), skin)
	_flowers = Props.pivot(_hips, Vector3.ZERO)
	Clothes.floral_print(_flowers, 0.116)
	_flowers.hide()
	_vest_root = Props.pivot(_hips, Vector3.ZERO)

	_head = _pivot(_hips, Vector3(0, 0.45, 0))
	_build_face(skin)
	_glasses = Props.pivot(_head, Vector3(0, 0.190, -0.111))
	Clothes.glasses(_glasses)
	_glasses.hide()
	if police:
		_build_uniform()

	for side in [-1.0, 1.0]:
		var arm := _pivot(_hips, Vector3(side * 0.208, 0.335, 0))
		arm.rotation.z = side * 0.08
		Props.ellipsoid(arm, Vector3(0.069, 0.073, 0.065), Vector3(0, -0.026, 0), _shirt_material)
		Props.taper(arm, 0.063, 0.063, 0.138, 1.0, Vector3(0, -0.087, 0), _shirt_material)
		Props.taper(arm, 0.051, 0.040, 0.247, 0.96, Vector3(0, -0.257, 0), skin)
		Props.ellipsoid(arm, Vector3(0.051, 0.062, 0.041), Vector3(0, -0.410, -0.008), skin)
		Props.ellipsoid(arm, Vector3(0.019, 0.037, 0.020), Vector3(-side * 0.041, -0.392, -0.023), skin)
		_arms.append(arm)

		var thigh := _pivot(_hips, Vector3(side * 0.09, -0.09, 0))
		Props.taper(thigh, 0.083, 0.066, 0.347, 1.09, Vector3(0, -0.163, 0), pants)
		Props.box(thigh, Vector3(0.007, 0.166, 0.011), Vector3(side * 0.075, -0.137, -0.024), seam)
		var shin := _pivot(thigh, Vector3(0, -0.34, 0))
		Props.ellipsoid(shin, Vector3(0.066, 0.053, 0.071), Vector3(0, -0.008, 0), pants)
		Props.taper(shin, 0.066, 0.058, 0.337, 1.08, Vector3(0, -0.154, 0), pants)
		Props.ellipsoid(shin, Vector3(0.080, 0.063, 0.133), Vector3(0, -0.356, -0.048), leather)
		Props.ellipsoid(shin, Vector3(0.077, 0.020, 0.132), Vector3(0, -0.383, -0.050), sole)
		_thighs.append(thigh)
		_shins.append(shin)

	_held_pistol = Props.pivot(_arms[1], Vector3(0, -0.46, 0.02))
	_held_pistol.rotation.x = -1.14
	_held_pistol.hide()
	_carry_anchor = Props.pivot(_arms[1], Vector3(0, -0.45, -0.035))
	_carry_anchor.rotation.x = -0.64


func _build_face(skin: Material) -> void:
	var hair := Props.material("#392a24")
	var cream := Props.material("#f3deca")
	var iris := Props.material("#493529", 0.05)
	var lips := Props.material("#844e43")
	var warm_skin := Props.material("#b87656")
	_skull(skin)
	for side in [-1, 1]:
		Props.ellipsoid(_head, Vector3(0.022, 0.041, 0.023), Vector3(side * 0.106, 0.149, 0.010), warm_skin)
		Props.ellipsoid(_head, Vector3(0.026, 0.013, 0.008), Vector3(side * 0.047, 0.186, -0.088), cream)
		Props.ellipsoid(_head, Vector3(0.008, 0.009, 0.004), Vector3(side * 0.045, 0.186, -0.096), iris)
		var brow := Props.box(_head, Vector3(0.042, 0.009, 0.007), Vector3(side * 0.046, 0.210, -0.092), hair)
		brow.rotation.z = side * -0.09
	Props.ellipsoid(_head, Vector3(0.019, 0.033, 0.024), Vector3(0, 0.155, -0.100), skin)
	Props.ellipsoid(_head, Vector3(0.033, 0.006, 0.009), Vector3(0, 0.098, -0.104), lips)
	Props.ellipsoid(_head, Vector3(0.115, 0.060, 0.108), Vector3(0, 0.246, 0.014), hair)
	Props.ellipsoid(_head, Vector3(0.104, 0.055, 0.058), Vector3(0.008, 0.205, 0.065), hair)


func _skull(skin: Material) -> void:
	# Height, half width, depth and forward offset of the chin, cheeks and skull.
	var rings := [
		Vector4(0.031, 0.012, 0.015, -0.023), Vector4(0.046, 0.051, 0.065, -0.026),
		Vector4(0.082, 0.079, 0.083, -0.019), Vector4(0.126, 0.102, 0.103, 0.000),
		Vector4(0.181, 0.105, 0.103, 0.003), Vector4(0.227, 0.100, 0.096, 0.008),
		Vector4(0.267, 0.072, 0.073, 0.011), Vector4(0.286, 0.012, 0.015, 0.013),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 16
	for row in range(rings.size() - 1):
		for side in SIDES:
			for point in [Vector2i(row, side), Vector2i(row, side + 1), Vector2i(row + 1, side),
					Vector2i(row + 1, side), Vector2i(row, side + 1), Vector2i(row + 1, side + 1)]:
				var ring: Vector4 = rings[point.x]
				var angle := TAU * float(point.y % SIDES) / SIDES
				surface.add_vertex(Vector3(cos(angle) * ring.y, ring.x, sin(angle) * ring.z + ring.w))
	surface.index()
	surface.generate_normals()
	Props.piece(_head, surface.commit(), Vector3.ZERO, skin)


func _build_uniform() -> void:
	var navy := Props.material("#202c3a")
	var badge := Props.material("#e6bc72", 0.55)
	Props.box(_hips, Vector3(0.345, 0.041, 0.24), Vector3(0, 0.005, 0), navy)
	var chest_badge := Props.box(_hips, Vector3(0.045, 0.056, 0.010), Vector3(-0.102, 0.312, -0.117), badge)
	chest_badge.rotation.z = PI * 0.25
	Props.ellipsoid(_head, Vector3(0.118, 0.048, 0.113), Vector3(0, 0.284, 0.009), navy)
	Props.ellipsoid(_head, Vector3(0.103, 0.014, 0.077), Vector3(0, 0.253, -0.088), navy)


func set_outfit(outfit: Dictionary) -> void:
	if outfit == _outfit:
		return
	var hawaiian: bool = outfit.get(&"shirt") == &"hawaiian_shirt"
	_flowers.visible = hawaiian
	_shirt_material.albedo_color = Color(Clothes.HAWAII) if hawaiian else _plain_color
	_glasses.visible = outfit.get(&"eyewear") == &"sunglasses"
	var vest: StringName = outfit.get(&"vest", &"")
	if vest != _outfit.get(&"vest", &""):
		if is_instance_valid(_vest_mesh):
			_vest_root.remove_child(_vest_mesh)
			_vest_mesh.queue_free()
			_vest_mesh = null
		if Outfits.item(vest).get("slot") == &"vest":
			_vest_mesh = Props.pivot(_vest_root, Vector3.ZERO)
			Clothes.vest(_vest_mesh, vest)
	_outfit = outfit.duplicate()


func set_carried_item(item: StringName) -> void:
	if item == _carried_id:
		return
	if is_instance_valid(_carry_model):
		_carry_anchor.remove_child(_carry_model)
		_carry_model.queue_free()
		_carry_model = null
	_carried_id = item
	if item != &"" and not Catalog.item(item).is_empty():
		_carry_model = Props.pivot(_carry_anchor, Vector3.ZERO)
		_carry_model.scale = Vector3.ONE * 0.72
		Items.build(_carry_model, item, true)


func holster_sidearm(id: StringName) -> void:
	var holster := Props.pivot(_hips, Vector3(0.183, -0.082, -0.015))
	holster.rotation.x = -PI * 0.47
	Props.box(holster, Vector3(0.087, 0.116, 0.142), Vector3(0.012, 0, -0.11), Props.material("#14191f"))
	Models.build(holster, id)


func animate(delta: float, planar_motion: Vector2, grounded: bool, pitch: float, head_yaw: float, turn_rate: float, kit := 0, seat := 0.0, weapon: StringName = &"") -> void:
	var speed := planar_motion.length()
	# Blend the stride in body space while the movement direction leads the body.
	var direction := planar_motion / speed if speed > 0.05 else Vector2.UP
	_step_direction = _step_direction.lerp(direction, 1.0 - exp(-16.0 * delta))
	_walk_weight = move_toward(_walk_weight, clampf(speed / 5.0, 0.0, 1.0), delta * 6.0)
	_run_weight = move_toward(_run_weight, smoothstep(6.1, 9.5, speed), delta * 6.8)
	_air_weight = move_toward(_air_weight, 0.0 if grounded else 1.0, delta * 8.0)
	_turn_weight = move_toward(_turn_weight, clampf(absf(turn_rate) / 5.0, 0.0, 1.0), delta * 9.0)
	_hold_weight = move_toward(_hold_weight, float((kit & 1) != 0 or _carried_id != &""), delta * 8.0)
	_held_pistol.visible = _hold_weight > 0.08 and seat < 0.4 and Catalog.WEAPONS.has(weapon)
	if _held_pistol.visible and (_weapon_id != weapon or _kit != kit):
		_show_weapon(weapon, kit)
	_carry_anchor.visible = _carried_id != &"" and seat < 0.4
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
		var aim := (0.72 if _carried_id != &"" else 1.14) + pitch * 0.30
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
	Models.show_parts(_held_parts, Catalog.decode_parts(kit >> 4))


func _pivot(parent: Node3D, placement: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = placement
	return joint


func _material(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.85
	return surface
