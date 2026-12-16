extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func _measure(seconds: float) -> Dictionary:
	var timestamps: Array[float] = []
	var last := Time.get_ticks_usec()
	var deadline := last+roundi(seconds*1000000.0)
	while Time.get_ticks_usec()<deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		timestamps.append(float(now-last)*0.001)
		last = now
	timestamps.sort()
	if timestamps.is_empty():
		return {"fps":0.0,"p95_ms":0.0,"samples":0}
	var total := 0.0
	for frame in timestamps:
		total += frame
	return {"fps":1000.0*timestamps.size()/total,"p95_ms":timestamps[floori((timestamps.size()-1)*0.95)],"samples":timestamps.size()}


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Benchmark")
	world.in_game = true
	world._show_panel(null)
	var heist: Node3D = world.heist
	var player := world.players.get_node("1") as CharacterBody3D
	heist._debug_route("a",1)
	heist.quest.difficulty = 3
	heist.quest.repeat_run = true
	heist._publish()
	player.teleport_on_foot(heist.building.to_global(Vector3(17,0.93,24.3)))
	player.set_physics_process(false)
	var camera := Camera3D.new()
	camera.fov = 60.0
	root.add_child(camera)
	camera.position = heist.building.to_global(Vector3(17.0,1.6,26.0))
	camera.look_at(heist.building.to_global(Vector3(17,2.5,5)))
	camera.make_current()
	await _measure(5.0)
	print("UHRWERK normal ",_measure_desc(await _measure(8.0)), " actors=",heist.security.units.size())
	heist.set_alarm(3)
	heist.security._next_reinforcements = world.clock.seconds()+2.0
	await _measure(6.0)
	print("UHRWERK alarm ",_measure_desc(await _measure(12.0)), " actors=",heist.security.units.size())
	quit(failures)


func _measure_desc(data: Dictionary) -> String:
	return "%.1f FPS, p95 %.1f ms, %d Frames" % [data.fps,data.p95_ms,data.samples]
