extends SceneTree
## Standbilder aus c4e (Sprengung Haupttor, Sturm über den Hof) nach /tmp/gate_<n>.png
const Cinema := preload("res://heist_central/heist_cinematic.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Gate Render")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	world.clock.set_process(false)
	world.clock.set_period("day")
	for i in 20:
		await process_frame
	heist.debug(PackedStringArray(["start","e"]),player)
	heist.quest.scene = ""
	heist._begin_infiltration()
	for i in 10:
		await process_frame
	heist.quest.opened.append("charge")
	heist._scene("c4e")
	var cinema: CanvasLayer = heist.cinema
	var t0: float = heist.quest.scene_start
	var n := 0
	var blasted := false
	for at in [1.2,3.2,3.6,4.3,5.0,6.2,7.0,8.4,9.8]:
		world.clock._elapsed = t0+at
		if at>=3.4 and not blasted:
			blasted = true
			heist._gate_blast()
		for f in 4:
			for d in root.find_children("*", "ConfirmationDialog", true, false):
				d.hide()
			cinema._process(0.016)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/gate_%d.png" % n)
		print("frame ",n," t=",at)
		n += 1
	cinema.stop()
	quit(0)
