extends SubViewportContainer

const Items := preload("res://item_models.gd")
const Parts := preload("res://vehicle_parts.gd")
const Props := preload("res://prop_mesh.gd")

var _stage: Node3D
var _part: Node3D
var _mount: Node3D
var _path := Vector3.UP
var _clock := 0.0
var _phase_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(0, 144)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.gui_disable_input = true
	add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#19262c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#cbdae1")
	environment.environment.ambient_light_energy = 0.70
	view.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.79
	view.add_child(camera)
	camera.position = Vector3(0.65, 0.51, 1.18)
	camera.look_at(Vector3(0, 0.11, 0))
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -27, 0)
	view.add_child(light)
	_stage = Props.pivot(view, Vector3.ZERO)
	var base := Props.material("#41545a", 0.27)
	Props.box(_stage, Vector3(1.34, 0.024, 0.43), Vector3(0, -0.07, 0), base)
	var trim := Props.material("#809c99", 0.35)
	for side in [-1, 1]:
		Props.box(_stage, Vector3(0.22, 0.021, 0.023), Vector3(side * 0.14, -0.052, 0), trim)
	_phase_label = Label.new()
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_label.position = Vector2(10, 5)
	_phase_label.add_theme_font_size_override("font_size", 12)
	add_child(_phase_label)
	set_process(false)


func show_part(item: StringName) -> void:
	if is_instance_valid(_part):
		_stage.remove_child(_part)
		_part.queue_free()
	if is_instance_valid(_mount):
		_stage.remove_child(_mount)
		_mount.queue_free()
	_mount = Props.pivot(_stage, Vector3.ZERO)
	_part = Props.pivot(_stage, Vector3.ZERO)
	var base := Parts.base_id(item)
	var model := Props.pivot(_part, Vector3.ZERO)
	Items.build(model, item, true)
	var metal := Props.material("#60787c", 0.41)
	if base == &"tires":
		model.rotation.z = PI * 0.5
		model.position = Vector3(0.055, 0.135, 0)
		var spindle := Props.cylinder(_mount, 0.052, 0.23, Vector3(0, 0.135, 0), metal)
		spindle.rotation.z = PI * 0.5
		Props.box(_mount, Vector3(0.075, 0.21, 0.09), Vector3(0, 0.04, -0.084), metal)
	else:
		for side in [-1, 1]:
			Props.box(_mount, Vector3(0.29, 0.047, 0.03), Vector3(0, -0.019, side * 0.145), metal)
	_path = Vector3(0.57, 0.04, 0) if base in [&"tires", &"fuel_line"] else Vector3(0.45, 0.21, 0)
	_part.scale = Vector3.ONE * (1.55 if base in [&"spark_plug", &"fasteners", &"drive_belt"] else 1.0)
	_clock = 0.0
	_apply_preview()
	set_process(true)


func _process(delta: float) -> void:
	if is_visible_in_tree() and is_instance_valid(_part):
		_clock = fposmod(_clock + delta, 3.8)
		_apply_preview()


func _apply_preview() -> void:
	var removing := _clock < 1.85
	var travel := smoothstep(0.28, 1.48, _clock) if removing else 1.0 - smoothstep(2.04, 3.40, _clock)
	_part.position = _path * travel * (-1.0 if removing else 1.0)
	_part.rotation = Vector3(travel * 0.34, travel * (0.70 if removing else -0.55), 0.0)
	_phase_label.text = "Ausbau" if removing else "Einbau"
