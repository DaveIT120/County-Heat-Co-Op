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
var _timed := false
var vehicle_lock := false
var _stage := 0
var _stages := 1
var _pose_kind := -3.0
var _preview: Control
var _tap_button: Button
var _overall: ProgressBar
var pose := Vector2(-1,0)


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
	_preview = preload("res://activity_preview.gd").new()
	layout.add_child(_preview)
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
	_tap_button = tap
	tap.text = "Einrasten"
	tap.pressed.connect(press)
	# Leertaste kommt schon über die Sprungtaste an. Hätte der Knopf den Fokus, löste dieselbe
	# Leertaste ein zweites Mal aus – der zweite Tipp landet dann im nächsten Schritt daneben.
	tap.focus_mode = Control.FOCUS_NONE
	layout.add_child(tap)
	_overall = ProgressBar.new()
	_overall.max_value = 1.0
	_overall.custom_minimum_size.y = 14
	layout.add_child(_overall)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.pressed.connect(func(): security.cancel_lock())
	layout.add_child(cancel)
	hide()


func begin(stage: int, total: int, started: float, center: float, width: float, failed: bool) -> void:
	_timed = false
	_stage = stage
	_stages = total
	_pose_kind = -3.0
	_preview.action = "lock"
	_title.text = "Schloss öffnen"
	_tap_button.show()
	_target.show()
	_overall.show()
	_started = started
	_finish_at = started+12.0
	_center = center
	_width = width
	_target.anchor_left = center-width
	_target.anchor_right = center+width
	_status.text = "%s%d / %d · Leertaste im grünen Bereich" % ["Daneben. " if failed else "",stage+1,total]
	_meter.value = 0.0
	pose = Vector2(float(stage)/maxi(1,total),_pose_kind)


func begin_timed(kind: String, started: float, length: float) -> void:
	_timed = true
	_pose_kind = -5.0 if kind=="wire" else -4.0
	_preview.action = kind
	_title.text = {"wire":"Kabel trennen","vent":"Lüftungsgitter öffnen","safe":"Tresor öffnen","cabinet":"Fach öffnen","drawer":"Schublade öffnen"}.get(kind,"Schrank öffnen")
	_status.text = "Aktion läuft"
	_started = started
	_finish_at = started+length
	_tap_button.hide()
	_target.hide()
	_overall.hide()
	_meter.value = 0.0
	pose = Vector2(0,_pose_kind)


var _last_press := -1000


func press() -> void:
	if not visible or not security or _timed:
		return
	# Ein Tastendruck kann über mehrere Wege eintreffen (Sprungtaste, Knopf, Popup-Fenster): nur einmal zählen.
	var now := Time.get_ticks_msec()
	if now-_last_press<250:
		return
	_last_press = now
	security.tap_lock()


func _process(_delta: float) -> void:
	if not visible or not security:
		return
	var now: float = security.world.clock.seconds()
	if _timed:
		var progress := clampf((now-_started)/maxf(0.01,_finish_at-_started),0.0,1.0)
		_meter.value = progress
		pose = Vector2(progress,_pose_kind)
		_preview.progress = progress
		_preview.queue_redraw()
		return
	_meter.value = security.lock_phase(now,_started)
	_overall.value = clampf((float(_stage)+_meter.value)/maxi(1,_stages),0,1)
	pose = Vector2(_overall.value,_pose_kind)
	_preview.progress = _meter.value
	_preview.queue_redraw()
	if not vehicle_lock and now>_finish_at:
		security.cancel_lock()
