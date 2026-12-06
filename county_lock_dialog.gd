extends PanelContainer

var security: Node
var _title: Label
var _status: Label
var _meter: ProgressBar
var _target: ColorRect
var _started := 0.0
var _finish_at := 0.0
var _center := 0.0
var _width := 0.0


func _ready() -> void:
	offset_left = 22
	offset_top = 150
	offset_right = 369
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#19262c")
	frame.border_color = Color("#96ac77")
	frame.border_width_left = 3
	frame.set_corner_radius_all(7)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_content_margin(side,14.0)
	add_theme_stylebox_override("panel",frame)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",10)
	add_child(layout)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size",22)
	_title.text = "Schloss öffnen"
	layout.add_child(_title)
	_status = Label.new()
	layout.add_child(_status)
	_meter = ProgressBar.new()
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.show_percentage = false
	_meter.custom_minimum_size = Vector2(260,17)
	layout.add_child(_meter)
	_target = ColorRect.new()
	_target.color = Color("#84cc83a0")
	_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.add_child(_target)
	_target.anchor_bottom = 1.0
	var tap := Button.new()
	tap.text = "Einrasten"
	tap.pressed.connect(press)
	layout.add_child(tap)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.pressed.connect(func(): security.cancel_lock())
	layout.add_child(cancel)
	hide()


func begin(stage: int, total: int, started: float, center: float, width: float, failed: bool) -> void:
	_started = started
	_finish_at = started+12.0
	_center = center
	_width = width
	_target.anchor_left = center-width
	_target.anchor_right = center+width
	_status.text = "%s%d / %d · Leertaste im grünen Bereich" % ["Daneben. " if failed else "",stage+1,total]
	_meter.value = 0.0


func press() -> void:
	if visible and security:
		security.tap_lock()


func _process(_delta: float) -> void:
	if not visible or not security:
		return
	var now: float = security.world.clock.seconds()
	_meter.value = security.lock_phase(now,_started)
	if now>_finish_at:
		security.cancel_lock()
