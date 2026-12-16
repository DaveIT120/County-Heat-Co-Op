extends SceneTree

const Cinema := preload("res://heist_central/heist_cinematic.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Cinematic QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	player.set_physics_process(false)
	var heist: Node3D = world.heist
	heist.set_process(false)
	world.clock.set_process(false)
	var before_save: Dictionary = heist._save_data()
	heist._debug_route("a",1)
	heist._build_boss(Vector3(33.8,22,2.55))
	await physics_frame
	for id in Cinema.DURATIONS:
		heist.debug(PackedStringArray(["cine",id]),player)
		var cinema: CanvasLayer = heist.cinema
		var active: bool = cinema.id==id and not player.input_enabled and not player.hud.visible
		var midpoint: float = world.clock.seconds()+float(Cinema.DURATIONS[id])*0.50
		world.clock._elapsed = midpoint
		cinema._process(0.0)
		var symmetric: bool = absf(cinema.top.size.y-cinema.bottom.size.y)<0.001 and cinema.top.size.y>0.0
		var camera_valid: bool = cinema.camera.global_position.is_finite() and get_root().get_camera_3d()==cinema.camera
		if id=="c5":
			world.clock._elapsed = heist.quest.scene_start+25.2
			cinema._process(0.0)
			check(not cinema._actors.is_empty() and cinema._actors[0].global_position.is_finite(),"tower kick and fall are staged")
		cinema.stop()
		check(active and symmetric and camera_valid and player.hud.visible and player.input_enabled,"cinematic "+id)
	heist._set_save(before_save)
	quit(failures)
