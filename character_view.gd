extends Control
## Live-Vorschau der eigenen Figur: dasselbe Aussehen (Charaktereditor) und dieselbe Kleidung wie im
## Spiel, langsam drehend, mit der Maus drehbar. Ersetzt die alte Ansicht mit Lebensbalken je Körperteil.

const Crew := preload("res://crew_model.gd")

var gear: Node
var _crew: Node3D
var _turn := PI
var _spin := 0.35
var _dragging := false
var _outfit_seen := {}
var _dyes_seen := {}
## Anprobe im Laden: diese Stücke kommen über die eigene Kleidung.
var trying := false
var _trial := {}
var _trial_dyes := {}


func wear_trial(pieces: Dictionary, colors: Dictionary) -> void:
	_trial = pieces
	_trial_dyes = colors


func _look() -> Dictionary:
	var result: Dictionary = gear.outfit.duplicate()
	result.merge(_trial,true)
	return result


func _colors() -> Dictionary:
	var result: Dictionary = gear.dyes.duplicate()
	result.merge(_trial_dyes,true)
	return result


func _ready() -> void:
	custom_minimum_size = Vector2(250, 330)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_STOP
	var frame := SubViewportContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.stretch = true
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	frame.add_child(view)
	_crew = Crew.new()
	view.add_child(_crew)
	var appearance: Dictionary = gear.player.get("appearance") if gear.player.get("appearance") else {}
	_crew.build(gear.player.jacket_color, false, "", appearance)
	_outfit_seen = _look()
	_dyes_seen = _colors()
	_crew.set_outfit(_outfit_seen,_dyes_seen)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 155, 0)
	view.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(15, -153, 0)
	fill.light_energy = 0.62
	view.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 20, 0)
	rim.light_energy = 0.4
	view.add_child(rim)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.35
	view.add_child(camera)
	camera.position = Vector3(0, 0.1, -3.6)
	camera.look_at(Vector3(0, 0.1, 0))
	camera.make_current()
	var hint := Label.new()
	hint.text = "Ziehen zum Drehen"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#8fa3a5"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	hint.offset_top = -18
	add_child(hint)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_turn += event.relative.x * 0.012
		_spin = 0.0
		accept_event()


func _process(delta: float) -> void:
	if not is_instance_valid(_crew) or not gear:
		return
	var look := _look()
	var colors := _colors()
	if look != _outfit_seen or colors != _dyes_seen:
		_outfit_seen = look
		_dyes_seen = colors
		_crew.set_outfit(look,colors)
	if not _dragging:
		_spin = move_toward(_spin, 0.35, delta * 0.2)
		_turn += _spin * delta
	_crew.rotation.y = _turn
	_crew.animate(delta, Vector2.ZERO, true, 0.0, 0.0, 0.0)
