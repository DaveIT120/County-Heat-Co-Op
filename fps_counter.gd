extends Label
## FPS-Anzeige oben rechts. F3 schaltet eine ausführliche Leistungsanzeige um: Grafikkarte, wie lange
## CPU und GPU pro Bild zum Zeichnen brauchen, Skript- und Physikzeit, Draw Calls und Objekte. Damit
## sieht man sofort, ob die CPU (ein Kern am Limit) oder die Grafikkarte bremst.

var _refresh := 0.0
var _displayed := -1
var detailed := false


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


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F3:
		detailed = not detailed
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), detailed)
		offset_left = -430.0 if detailed else -103.0
		offset_bottom = 404.0 if detailed else 240.0
		horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if detailed else HORIZONTAL_ALIGNMENT_CENTER
		_displayed = -1
		_refresh = 0.0


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.5
	if detailed:
		_show_details()
		return
	var fps := int(Engine.get_frames_per_second())
	if fps != _displayed:
		_displayed = fps
		text = "%d FPS" % fps


func _show_details() -> void:
	var viewport := get_viewport().get_viewport_rid()
	var info := func(kind: int) -> int: return RenderingServer.get_rendering_info(kind)
	var lines := [
		"%d FPS   (F3 schliesst)" % Engine.get_frames_per_second(),
		"Grafik: %s" % RenderingServer.get_video_adapter_name(),
		"Zeichnen CPU: %.1f ms   GPU: %.1f ms" % [RenderingServer.viewport_get_measured_render_time_cpu(viewport), RenderingServer.viewport_get_measured_render_time_gpu(viewport)],
		"Hauptschleife: %.1f ms   Physik: %.1f ms" % [Performance.get_monitor(Performance.TIME_PROCESS)*1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0],
		"Draw Calls: %d   Objekte: %d" % [info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), info.call(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)],
		"Dreiecke: %dk   Knoten: %d" % [info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))],
		"Physik-Schritte/Bild max: %d" % Engine.max_physics_steps_per_frame,
	]
	text = "\n".join(lines)
