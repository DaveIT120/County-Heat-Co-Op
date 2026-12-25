extends VBoxContainer

const Catalog := preload("res://weapon_catalog.gd")
const Parts := preload("res://vehicle_parts.gd")
const Layout := [
	[&"body", "Karosserie"], [&"engine", "Motor"], [&"ignition", "Zündung"], [&"line", "Kraftstoffleitung"],
]

var car: Node3D
var _model: Node3D
var _rows: Array[Label] = []
var _stats: Label
var _clock := 0.0


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(280, 164)
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.gui_disable_input = true
	frame.add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#19262c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d6e0e4")
	environment.environment.ambient_light_energy = 0.67
	view.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.35
	view.add_child(camera)
	camera.position = Vector3(3.3, 3.1, -4.35)
	camera.look_at(Vector3(0, 0.72, 0))
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -30, 0)
	view.add_child(light)
	_model = Node3D.new()
	view.add_child(_model)
	_copy_meshes(car, Transform3D.IDENTITY)
	_stats = _label()
	for index in range(8):
		_rows.append(_label())
	_refresh()


func _copy_meshes(node: Node3D, pose: Transform3D) -> void:
	if node is MeshInstance3D and node.mesh != null and not node.has_meta("vehicle_distance_model"):
		var mesh := MeshInstance3D.new()
		mesh.mesh = node.mesh
		mesh.material_override = node.material_override
		_model.add_child(mesh)
		mesh.transform = pose
	for child in node.get_children():
		if child is Node3D and child.visible and child != car._damage_fx:
			_copy_meshes(child, pose * child.transform)


func _label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 12)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _process(delta: float) -> void:
	if not is_instance_valid(car):
		# Der Wagen wurde aus der Welt entfernt, während das Menü offen war.
		_stats.text = "Fahrzeug ist nicht mehr da."
		for row in _rows:
			row.text = ""
		_model.hide()
		set_process(false)
		return
	_model.rotation.y += delta * 0.21
	_clock += delta
	if _clock >= 0.2:
		_clock = 0.0
		_refresh()


func _refresh() -> void:
	_stats.text = "Tank %d%%  ·  Drift +%d%%  ·  Haltbarkeit +%d%%\n%s" % [
		roundi(car.fuel), roundi(car._drift_bonus * 100), roundi(car._durability * 100),
		"Ausgebrannt" if car.wrecked else "Brennt" if car.burning else "Motor läuft" if car.engine_on else "Motor aus",
	]
	for index in Layout.size():
		var row: Array = Layout[index]
		_part(_rows[index], row[1], car.installed_parts[row[0]], car._service_value(row[0]))
	for wheel in car.wheel_entities:
		_part(_rows[wheel.index + Layout.size()], car.WHEEL_NAMES[wheel.index], wheel.part, wheel.health)


func _part(row: Label, title: String, id: StringName, health: float) -> void:
	var part := Parts.item(id)
	var tier: int = part.rarity
	var value := "Platt" if health <= 0.0 else "%d%%" % ceili(health)
	row.text = "%s  ·  %s\n%s  ·  %s" % [title, value, part.name, Catalog.RARITY_NAMES[tier - 1]]
	row.add_theme_color_override("font_color", Catalog.rarity_color(tier))
