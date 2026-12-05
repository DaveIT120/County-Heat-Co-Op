extends CanvasLayer

signal action_finished(action: StringName)
signal animation_cue(action: StringName)

const Props := preload("res://prop_mesh.gd")
const Pistol := preload("res://pistol_spec.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Models := preload("res://weapon_models.gd")
const Items := preload("res://item_models.gd")
const Clothes := preload("res://wearable_models.gd")
const BLUR := preload("res://customize_blur.gdshader")
const READY := Vector3(0.205, -0.23, -0.68)
const CENTER := Vector3(0.035, -0.105, -0.72)

var action: StringName
var _surface: SubViewportContainer
var _blur: ColorRect
var _rig: Node3D
var _weapon: Node3D
var _geometry: Node3D
var _carried: Node3D
var _carried_id: StringName
var _sleeve: StandardMaterial3D
var _left: Node3D
var _right: Node3D
var _parts: Dictionary
var _flash: MeshInstance3D
var _letterbox: Array[ColorRect] = []
var _timeline: Tween
var _phase := 0.0
var _motion := 0.0
var _pistol_held := false
var _customizing := false
var _recoil := 0.0
var _weapon_id: StringName
var _style: StringName = &"pistol"
var _mag_rest: Vector3
var _feed_rest: Vector3
var _magazine_part: StringName
var _slide_rest: Vector3
var _front_rest: Vector3
var _reload_time := 1.10


func _ready() -> void:
	layer = 2
	_blur = ColorRect.new()
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur_material := ShaderMaterial.new()
	blur_material.shader = BLUR
	_blur.material = blur_material
	_blur.hide()
	add_child(_blur)
	_surface = SubViewportContainer.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.stretch = true
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_surface)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	_surface.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 69.0
	camera.near = 0.035
	viewport.add_child(camera)
	camera.make_current()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d1dce7")
	environment.environment.ambient_light_energy = 0.7
	viewport.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.light_energy = 1.1
	viewport.add_child(key)
	_rig = Props.pivot(viewport, Vector3.ZERO)
	_sleeve = Props.material("#ce833c")
	_left = _hand(-1.0)
	_right = _hand(1.0)
	_weapon = Props.pivot(_rig, READY)
	var orange := Props.material("#ffc552")
	orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash = Props.box(_weapon, Vector3(0.075, 0.065, 0.11), Vector3(0, 0.042, -0.30), orange)
	_flash.hide()
	set_weapon(&"pistol")
	for bounds in [Vector2(0, 0.076), Vector2(0.924, 1)]:
		var bar := ColorRect.new()
		bar.color = Color("#070b0e")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = bounds.x
		bar.anchor_bottom = bounds.y
		add_child(bar)
		bar.hide()
		_letterbox.append(bar)
	set_equipped(false)


func _hand(side: float) -> Node3D:
	var hand := Props.pivot(_rig, Vector3(side * 0.19, -0.30, -0.59))
	var skin := Props.material("#c98e69")
	var arm := Props.ellipsoid(hand, Vector3(0.045, 0.043, 0.143), Vector3(0, -0.073, 0.108), skin)
	arm.rotation.x = -0.35
	var cuff := Props.ellipsoid(hand, Vector3(0.060, 0.056, 0.074), Vector3(0, -0.114, 0.205), _sleeve)
	cuff.rotation.x = -0.35
	Props.ellipsoid(hand, Vector3(0.049, 0.041, 0.057), Vector3.ZERO, skin)
	for index in range(4):
		Props.ellipsoid(hand, Vector3(0.010, 0.014, 0.027), Vector3(-0.03 + index * 0.019, 0.011, -0.046), skin)
	return hand


func set_equipped(equipped: bool) -> void:
	_pistol_held = equipped
	_weapon.visible = equipped


func set_shirt(outfit: Dictionary, plain_color: Color) -> void:
	_sleeve.albedo_color = Color(Clothes.HAWAII) if outfit.get(&"shirt") == &"hawaiian_shirt" else plain_color


func set_carried_item(item: StringName) -> void:
	if item == _carried_id:
		return
	if is_instance_valid(_carried):
		_rig.remove_child(_carried)
		_carried.queue_free()
		_carried = null
	_carried_id = item
	if item != &"":
		_carried = Props.pivot(_rig, Vector3(0.11, -0.23, -0.69))
		_carried.rotation_degrees = Vector3(8, -15, 2)
		Items.build(_carried, item, true)


func set_weapon(id: StringName) -> void:
	if id == _weapon_id:
		return
	_weapon_id = id
	var spec := Catalog.weapon(id)
	_style = spec.style
	_reload_time = spec.reload
	if is_instance_valid(_geometry):
		_weapon.remove_child(_geometry)
		_geometry.queue_free()
	_geometry = Props.pivot(_weapon, Vector3.ZERO)
	_parts = Models.build(_geometry, id)
	_flash.position = _parts.muzzle
	_mag_rest = _parts.magazine.position
	_feed_rest = _parts.feed_mount.position
	_magazine_part = &""
	_slide_rest = _parts.slide.position
	if _parts.has("front"):
		_front_rest = _parts.front.position
	_reset_weapon_pose()


func set_parts(parts: Dictionary) -> void:
	Models.show_parts(_parts, parts)
	_magazine_part = parts.get(&"magazine", &"")
	_reload_time = Catalog.reload_duration(_weapon_id, _magazine_part)
	var muzzle: Vector3 = _parts.muzzle
	if parts.get(&"barrel") == &"suppressor":
		muzzle.z -= 0.17
	_flash.position = _geometry.transform * muzzle


func set_customizing(active: bool) -> void:
	_customizing = active
	_blur.visible = active
	if active:
		_weapon.position = CENTER + Vector3(0.20, 0.02, 0)
		_weapon.rotation_degrees = Vector3(7, -45, 13)
	else:
		_reset_weapon_pose()


func update_view(delta: float, visible_view: bool, planar_speed: float, grounded: bool) -> void:
	_surface.visible = visible_view
	var target := clampf(planar_speed / 9.5, 0.0, 1.0) if grounded and not _customizing else 0.0
	_motion = lerpf(_motion, target, 1.0 - exp(-10.0 * delta))
	_phase = fposmod(_phase + delta * (5.0 + planar_speed * 0.95), TAU)
	_rig.position.y = cos(_phase * 2.0) * _motion * 0.018
	_rig.rotation.z = sin(_phase) * _motion * 0.028
	if not _pistol_held:
		if _carried_id != &"":
			_carried.position = Vector3(0.105, -0.23, -0.69 + sin(_phase) * _motion * 0.029)
			_right.position = _carried.position + Vector3(0.083, -0.059, 0.042)
			_left.position = _carried.position + Vector3(-0.13, -0.065, 0.055)
			_right.rotation = Vector3(0.12, -0.18, 0.17)
			_left.rotation = Vector3(0.12, 0.20, -0.18)
			return
		_left.position = Vector3(-0.19, -0.30 + sin(_phase) * _motion * 0.030, -0.59 + sin(_phase) * _motion * 0.058)
		_right.position = Vector3(0.19, -0.30 - sin(_phase) * _motion * 0.030, -0.59 - sin(_phase) * _motion * 0.058)
		_left.rotation.x = -sin(_phase) * _motion * 0.30
		_right.rotation.x = sin(_phase) * _motion * 0.30
		return
	_recoil = move_toward(_recoil, 0.0, delta * 7.5)
	_flash.visible = _recoil > 0.79
	if _style == &"revolver":
		_parts.magazine.rotation.z += _recoil * delta * 6.0
	else:
		_parts.slide.position.z = _slide_rest.z + _recoil * 0.043
	if _style == &"pump":
		_parts.front.position.z = _front_rest.z + sin((1.0 - _recoil) * PI) * 0.085
	if action == &"" and not _customizing:
		_weapon.position = READY + Vector3(0, _motion * -0.055, _recoil * 0.065)
		_weapon.rotation.x = _recoil * 0.21 - _motion * 0.20
	_right.rotation = _weapon.rotation
	_left.rotation = _weapon.rotation
	_right.position = _weapon.position + _weapon.basis * Vector3(0.01, -0.067, 0.024)
	var hand_rest := Vector3(-0.055, -0.049, -0.067 if _style in [&"pistol", &"revolver"] else -0.36)
	var reload_offset: Vector3 = _parts.magazine.position - _mag_rest
	if action == &"reload" and _magazine_part != &"":
		hand_rest = _feed_rest + Vector3(-0.07, -0.10, 0.04)
		reload_offset = _parts.feed_mount.position - _feed_rest
	_left.position = _weapon.position + _weapon.basis * (hand_rest + reload_offset)


func kick() -> void:
	_recoil = 1.0


func play_action(next: StringName) -> void:
	if _timeline:
		_timeline.kill()
	action = next
	_reset_weapon_pose()
	_timeline = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	match action:
		&"pickup":
			for bar in _letterbox:
				bar.show()
			_weapon.position = READY + Vector3(0.10, -0.42, 0.10)
			_weapon.rotation_degrees = Vector3(-39, 20, -23)
			_pose(CENTER, Vector3(12, -35, 18), 0.49)
			_timeline.tween_callback(animation_cue.emit.bind(action))
			_pose(CENTER + Vector3(0, 0.02, -0.025), Vector3(6, 28, -14), 0.49)
			_pose(READY, Vector3.ZERO, Pistol.PICKUP_TIME - 0.98)
		&"reload":
			_pose(READY + Vector3(-0.07, 0.055, 0.012), Vector3(13, -17, -23), 0.22)
			_reload_motion()
			_pose(READY, Vector3.ZERO, 0.28)
		&"inspect":
			_pose(CENTER, Vector3(9, -51, 15), 0.40)
			_pose(CENTER, Vector3(17, 40, -26), 0.52)
			_pose(READY, Vector3.ZERO, Pistol.INSPECT_TIME - 0.92)
	_timeline.finished.connect(_finish_action.bind(next))


func _reload_motion() -> void:
	var duration := _reload_time - 0.50
	if _magazine_part != &"":
		var removed := _feed_rest + Vector3(-0.055 if _magazine_part == &"drum" else -0.025, -0.17, 0.02)
		_timeline.tween_property(_parts.feed_mount, "position", removed, duration * 0.44)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_property(_parts.feed_mount, "position", _feed_rest, duration * 0.56)
	elif _style == &"revolver":
		_timeline.tween_property(_parts.magazine, "position:x", _mag_rest.x - 0.062, duration * 0.30)
		_timeline.tween_property(_parts.magazine, "rotation:z", PI * 0.55, duration * 0.30)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_property(_parts.magazine, "position:x", _mag_rest.x, duration * 0.40)
	elif _style == &"break":
		_timeline.tween_property(_parts.front, "rotation:x", -0.78, duration * 0.44)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_property(_parts.front, "rotation:x", 0.0, duration * 0.56)
	elif _style in [&"pump", &"tube", &"lever", &"bolt"]:
		_timeline.tween_property(_parts.magazine, "position:y", _mag_rest.y - 0.12, duration * 0.40)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_property(_parts.magazine, "position:y", _mag_rest.y, duration * 0.60)
	else:
		_timeline.tween_property(_parts.magazine, "position:y", _mag_rest.y - 0.17, duration * 0.45)
		_timeline.tween_callback(animation_cue.emit.bind(action))
		_timeline.tween_property(_parts.magazine, "position:y", _mag_rest.y, duration * 0.55)


func _pose(at: Vector3, angles: Vector3, duration: float) -> void:
	_timeline.tween_property(_weapon, "position", at, duration)
	_timeline.parallel().tween_property(_weapon, "rotation_degrees", angles, duration)


func _reset_weapon_pose() -> void:
	_weapon.position = READY
	_weapon.rotation = Vector3.ZERO
	_parts.magazine.position = _mag_rest
	_parts.magazine.rotation = Vector3.ZERO
	_parts.feed_mount.position = _feed_rest
	_parts.slide.position = _slide_rest
	if _parts.has("front"):
		_parts.front.position = _front_rest
		_parts.front.rotation = Vector3.ZERO
	_left.rotation = Vector3.ZERO
	_right.rotation = Vector3.ZERO


func _finish_action(finished: StringName) -> void:
	action = &""
	for bar in _letterbox:
		bar.hide()
	_reset_weapon_pose()
	action_finished.emit(finished)
