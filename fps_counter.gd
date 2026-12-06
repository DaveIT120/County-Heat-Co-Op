extends Label

var _refresh := 0.0
var _displayed := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	offset_left = -103.0
	offset_right = -20.0
	offset_top = 216.0
	offset_bottom = 240.0
	z_index = 10
	mouse_filter = MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size",13)
	add_theme_color_override("font_color",Color("#edf3ee"))
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#12191eef")
	frame.set_corner_radius_all(3)
	add_theme_stylebox_override("normal",frame)


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.5
	var fps := int(Engine.get_frames_per_second())
	if fps != _displayed:
		_displayed = fps
		text = "%d FPS" % fps
