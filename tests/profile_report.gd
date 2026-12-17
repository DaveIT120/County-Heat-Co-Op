extends SceneTree
## Leistungsbericht auf echter Hardware: startet das Spiel, stellt sich an eine belebte Stelle und misst
## jeweils einige Sekunden lang mit und ohne bestimmte Teile (Oberfläche, 3D-Schilder, Passanten,
## Ego-Waffenansicht, Stadtmöbel …). So sieht man, welcher Teil wie viele Millisekunden pro Bild kostet.
## Ergebnis: user://profile_report.txt (Windows: %APPDATA%/Godot/app_userdata/County Heat Co-Op/).
## godot --path . --script res://tests/profile_report.gd

var _lines: PackedStringArray = []


func _initialize() -> void:
	run.call_deferred()


func _log(text: String) -> void:
	print(text)
	_lines.append(text)


func _measure(label: String, seconds := 4.0) -> float:
	for f in 20:
		await process_frame
	var viewport := root.get_viewport_rid()
	var frames := 0
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0
	var start := Time.get_ticks_usec()
	var worst := 0.0
	var last := start
	while Time.get_ticks_usec()-start < int(seconds*1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now-last)/1000.0)
		last = now
		frames += 1
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var frame_ms := (Time.get_ticks_usec()-start)/1000.0/frames
	_log("%-34s %6.1f FPS  Bild %6.1f ms  (schlimmstes %6.1f)  Zeichnen CPU %5.1f  GPU %5.1f  Draws %5d" % [label, 1000.0/frame_ms, frame_ms, worst, cpu/frames, gpu/frames, draws/frames])
	return frame_ms


func _visual_parts(script_file: String) -> Array:
	var found := []
	for node in root.find_children("*", "VisualInstance3D", true, false):
		if not node.visible:
			continue
		var owner_node: Node = node
		while owner_node and owner_node.get_script() == null:
			owner_node = owner_node.get_parent()
		if owner_node and owner_node.get_script().resource_path.get_file() == script_file:
			found.append(node)
	return found


func _without(label: String, nodes: Array, property := "visible") -> void:
	var before := {}
	for node in nodes:
		if is_instance_valid(node):
			before[node] = node.get(property)
			node.set(property, false)
	await _measure("ohne " + label)
	for node in before:
		if is_instance_valid(node):
			node.set(property, before[node])


func run() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_log("County Heat Co-Op Leistungsbericht  %s" % Time.get_datetime_string_from_system())
	_log("Grafik: %s   CPU: %s (%d Threads)   Fenster: %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), OS.get_processor_count(), str(root.get_visible_rect().size)])
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Profil")
	world.in_game = true
	world._show_panel(null)
	for f in 240:
		await process_frame
	_log("Knoten: %d   Objekte: %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	var base := await _measure("alles an (Stadt)")
	# Simulation ohne Zeichnen: wie teuer sind Logik + Physik allein?
	RenderingServer.render_loop_enabled = false
	await _measure("ohne Zeichnen (nur Logik+Physik)")
	RenderingServer.render_loop_enabled = true
	await _measure("alles an (Kontrolle)")
	await _without("Oberflaeche (2D)", root.find_children("*", "CanvasLayer", true, false))
	await _without("3D-Schilder (Label3D)", root.find_children("*", "Label3D", true, false))
	await _without("Lichter", root.find_children("*", "OmniLight3D", true, false)+root.find_children("*", "SpotLight3D", true, false))
	var suns := root.find_children("*", "DirectionalLight3D", true, false)
	await _without("Sonnenschatten", suns, "shadow_enabled")
	await _without("Nebenansichten (SubViewport)", root.find_children("*", "SubViewportContainer", true, false))
	for file in ["city_street_furniture.gd", "county_landscape.gd", "underground_bar_rooms.gd", "county_transit.gd", "city_fixture.gd", "county_city.gd", "county_building.gd", "crew_model.gd", "citizen_car.gd", "county_transit_vehicle.gd", "county_station.gd", "central_shell.gd"]:
		await _without(file, _visual_parts(file))
	var population: Node = world.get("population")
	if population:
		population.process_mode = Node.PROCESS_MODE_DISABLED
		await _measure("ohne Passanten-Logik")
		population.process_mode = Node.PROCESS_MODE_INHERIT
	Engine.max_physics_steps_per_frame = 1
	await _measure("max. 1 Physikschritt pro Bild")
	Engine.max_physics_steps_per_frame = 8
	_log("Fertig. Basis: %.1f ms pro Bild." % base)
	var file := FileAccess.open("user://profile_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_lines) + "\n")
	file.close()
	_log("Bericht: " + ProjectSettings.globalize_path("user://profile_report.txt"))
	quit()
