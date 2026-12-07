extends PanelContainer

signal completed(item: StringName)
signal cancelled

const Catalog := preload("res://weapon_catalog.gd")
const Parts := preload("res://vehicle_parts.gd")
const PartPreview := preload("res://vehicle_part_preview.gd")
const Car := preload("res://field_car.gd")
const Sounds := preload("res://field_audio.gd")
const CROSS_ORDER := [0, 3, 1, 2]
const LOW := 0.53
const HIGH := 0.78

var item: StringName
var gear: Node
var tasks: Array
var stage := 0
var cursor := 0.0
var _system_index := 0
var _cross := 0
var _pressed := false
var _motion := 0.0
var _part: Label
var _step: Label
var _help: Label
var _message: Label
var _meter: ProgressBar
var _action: Button
var _bolts: GridContainer
var _preview: PartPreview


func _ready() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#171f25f5")
	panel.border_color = Color("#ab9062")
	panel.border_width_left = 3
	panel.set_corner_radius_all(7)
	add_theme_stylebox_override("panel", panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	margin.add_child(body)
	_label(body, "Fahrzeugwartung", 22)
	_part = _label(body, "", 14)
	_preview = PartPreview.new()
	body.add_child(_preview)
	_step = _label(body, "", 17)
	_help = _label(body, "", 13)
	_meter = ProgressBar.new()
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 18
	body.add_child(_meter)
	var target := ColorRect.new()
	target.color = Color("#70ce8b59")
	target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.add_child(target)
	target.anchor_left = LOW
	target.anchor_right = HIGH
	target.anchor_bottom = 1.0
	_action = Button.new()
	_action.button_down.connect(_begin)
	_action.button_up.connect(_end)
	body.add_child(_action)
	_bolts = GridContainer.new()
	_bolts.columns = 2
	body.add_child(_bolts)
	for index in range(4):
		var bolt := Button.new()
		bolt.text = str(index + 1)
		bolt.custom_minimum_size = Vector2(63, 37)
		bolt.pressed.connect(_turn_bolt.bind(index))
		_bolts.add_child(bolt)
	_message = _label(body, "", 13)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.pressed.connect(func(): cancelled.emit())
	body.add_child(cancel)
	hide()
	set_process(false)


func begin(next_gear: Node, part: StringName) -> void:
	gear = next_gear
	item = part
	var spec := Parts.item(item)
	tasks = spec.job
	_system_index = Parts.motion_style(item)
	_part.text = "%s  ·  %s" % [spec.name, Catalog.RARITY_NAMES[int(spec.rarity) - 1]]
	if gear.service_wheel >= 0:
		_part.text += "  ·  %s" % Car.WHEEL_NAMES[gear.service_wheel]
	_part.add_theme_color_override("font_color", Catalog.rarity_color(spec.rarity))
	_preview.show_part(item)
	stage = 0
	_motion = 0.0
	_show_task()
	set_process(true)


func close() -> void:
	set_process(false)
	if is_instance_valid(gear):
		gear.end_service_pose()
	gear = null
	item = &""


func keyboard_action(pressed: bool) -> void:
	if not is_instance_valid(gear) or stage>=tasks.size():
		return
	if pressed:
		if tasks[stage][1]==&"cross":
			_turn_bolt(CROSS_ORDER[_cross])
		else:
			_begin()
	else:
		_end()


func _process(delta: float) -> void:
	if not is_instance_valid(gear) or stage >= tasks.size():
		return
	var mode: StringName = tasks[stage][1]
	if mode == &"timing":
		cursor = fposmod(cursor + delta * 0.96, 1.0)
	elif mode == &"hold" and _pressed:
		cursor = minf(1.0, cursor + delta * 0.77)
	_meter.value = cursor
	_motion = fposmod(_motion + delta * (0.45 if mode == &"hold" and not _pressed else 1.25), 1.0)
	gear.service_pose = Vector2((stage + _motion) / tasks.size(), _system_index)


func _show_task() -> void:
	cursor = 0.0
	_pressed = false
	_cross = 0
	_message.text = ""
	var mode: StringName = tasks[stage][1]
	_step.text = "%d/%d  %s" % [stage + 1, tasks.size(), tasks[stage][0]]
	_meter.visible = mode in [&"timing", &"hold"]
	_bolts.visible = mode == &"cross"
	_action.visible = mode != &"cross"
	for bolt in _bolts.get_children():
		bolt.disabled = false
	match mode:
		&"tap":
			_action.text = "Ausführen"
			_help.text = "Leertaste oder Klick zum Ausführen."
		&"timing":
			_action.text = "Arretieren"
			_help.text = "Leertaste oder Klick im grünen Bereich."
		&"hold":
			_action.text = "Halten"
			_help.text = "Leertaste oder Knopf halten und im grünen Bereich loslassen."
		&"cross":
			_help.text = "Kreuzmuster  1 → 4 → 2 → 3 · Leertaste für nächste Schraube"


func _begin() -> void:
	Sounds.play_effect(self,&"repair",-12.0)
	var mode: StringName = tasks[stage][1]
	if mode == &"tap":
		_advance()
	elif mode == &"timing":
		_check_meter()
	elif mode == &"hold":
		_pressed = true
		cursor = 0.0


func _end() -> void:
	if _pressed and stage < tasks.size() and tasks[stage][1] == &"hold":
		_pressed = false
		_check_meter()


func _check_meter() -> void:
	if cursor >= LOW and cursor <= HIGH:
		_advance()
	else:
		_message.text = "Versuch den Schritt erneut."
		cursor = 0.0


func _turn_bolt(index: int) -> void:
	Sounds.play_effect(self,&"repair",-12.0)
	if index != CROSS_ORDER[_cross]:
		_cross = 0
		for bolt in _bolts.get_children():
			bolt.disabled = false
		_message.text = "Beginne das Kreuzmuster erneut."
		return
	_bolts.get_child(index).disabled = true
	_cross += 1
	if _cross == CROSS_ORDER.size():
		_advance()


func _advance() -> void:
	stage += 1
	if stage >= tasks.size():
		set_process(false)
		completed.emit(item)
	else:
		_show_task()


func _label(parent: Container, title: String, size: int) -> Label:
	var label := Label.new()
	label.text = title
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label
