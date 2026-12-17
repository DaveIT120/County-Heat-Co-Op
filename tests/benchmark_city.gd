extends SceneTree
## Stadt-Benchmark: FPS, Draw Calls, Objekte und Skriptzeit an einer belebten Stelle.
## godot --path . --script res://tests/benchmark_city.gd
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Benchmark")
	world.in_game = true
	world._show_panel(null)
	for f in 120: await process_frame
	# Ohne die wechselnden Passanten, damit die Messungen vergleichbar sind.
	if OS.get_environment("KEEP_POP") != "1":
		world.population.process_mode = Node.PROCESS_MODE_DISABLED
	for f in 30: await process_frame
	var frames := 0
	var draws := 0.0
	var objects := 0.0
	var process := 0.0
	var physics := 0.0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec()-start < 8000000:
		await process_frame
		frames += 1
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		process += Performance.get_monitor(Performance.TIME_PROCESS)
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var seconds := (Time.get_ticks_usec()-start)/1000000.0
	var crews := root.find_children("*","Node3D",true,false).filter(func(n): return n.get_script()==preload("res://crew_model.gd")).size()
	print("BENCH fps=%.1f draws=%.0f objects=%.0f process_ms=%.2f physics_ms=%.2f crews=%d" % [frames/seconds, draws/frames, objects/frames, process/frames*1000.0, physics/frames*1000.0, crews])
	quit()
