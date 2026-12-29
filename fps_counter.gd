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


## Aus dem Editor gestartet schreibt das Spiel alle zehn Sekunden eine Zeile nach leistung.log im Projektordner (nicht im Git):
## So lässt sich nach dem Spielen nachsehen, wo es langsam war und ob Prozessor oder Grafikkarte bremst.
## Das exportierte Spiel schreibt sie neben die Programmdatei.
const LOG := "res://leistung.log"
var _log: FileAccess
var _span := 0.0
var _frames := 0
var _worst := 0.0
var _slow := 0
var _cpu := 0.0
var _gpu := 0.0
var _logic := 0.0
var _physics := 0.0


func _record(delta: float) -> void:
	if DisplayServer.get_name()=="headless" or get_tree().current_scene==null or not get_tree().current_scene.get("in_game"):
		return
	var view := get_viewport().get_viewport_rid()
	if _log==null:
		_log = FileAccess.open(LOG if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("leistung.log"),FileAccess.WRITE)
		if _log==null:
			return
		RenderingServer.viewport_set_measure_render_time(view,true)
		_log.store_line("%s · %s · Fenster %s · Skalierung %.2f · MSAA %d · VSync %d · Grenze %d" % [Time.get_datetime_string_from_system(),RenderingServer.get_video_adapter_name(),get_window().size,get_window().scaling_3d_scale,get_window().msaa_3d,DisplayServer.window_get_vsync_mode(),Engine.max_fps])
	_span += delta
	_frames += 1
	_worst = maxf(_worst,delta)
	_slow += int(delta>0.0185)
	_cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu()
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
	_logic += Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
	_physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0
	if _span<10.0:
		return
	var world := get_tree().current_scene
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	var info := func(kind: int) -> int: return RenderingServer.get_rendering_info(kind)
	_log.store_line("%5.1f FPS  schlimmstes %5.1f ms  langsame Bilder %3d%%  Zeichnen CPU %5.1f GPU %5.1f  Hauptschleife %5.1f  Physikschritt %5.1f  Aufrufe %4d  Dreiecke %4dk  Figuren %3d  Sterne %d  Ort %s  %02d Uhr" % [
		_frames/_span,_worst*1000.0,roundi(100.0*_slow/_frames),_cpu/_frames,_gpu/_frames,_logic/_frames,_physics/_frames,info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000.0,get_tree().get_nodes_in_group("county_actor").size(),world.crime.wanted(multiplayer.get_unique_id()),player.global_position.round() if player else Vector3.ZERO,int(world.clock.minutes/60.0)%24])
	_log.flush()
	_span = 0.0
	_frames = 0
	_worst = 0.0
	_slow = 0
	_cpu = 0.0
	_gpu = 0.0
	_logic = 0.0
	_physics = 0.0


func _process(delta: float) -> void:
	_record(delta)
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
