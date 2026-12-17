extends SceneTree
## Todesszene c8 und das Umfallen danach: Bilder nach user://death_<n>.png.

func _initialize() -> void:
	run.call_deferred()


func _shot(name: String) -> void:
	for dialog in root.find_children("*","Window",true,false):
		dialog.hide()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://death_%s.png" % name)


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Death Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","c"]),player)
	heist.quest.scene = ""
	heist._start_boss(false)
	heist.cinema.stop()
	heist.quest.scene = ""
	heist._begin_roof_fight()
	var boss: Node3D = heist.boss
	for phase in 3:
		boss.suffer(850 if phase<2 else 1000,player.global_position,1)
		if phase<2:
			heist.cinema.stop()
			heist.quest.scene = ""
	print("SCENE ", heist.quest.scene, " ", heist.cinema.id)
	var start: float = heist.quest.scene_start
	for t in [1.0,4.5,7.5,9.5,12.0,13.8]:
		world.clock._elapsed = start+t
		for f in 3:
			await process_frame
		await _shot("c8_%04.1f" % t)
	heist.cinema.stop()
	heist.quest.scene = ""
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.global_position = boss.to_global(Vector3(2.8,1.3,-1.2))
	camera.look_at(boss.global_position+Vector3.UP*0.6)
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var shots := [0.0,0.3,0.55,0.75,1.2]
	var elapsed := 0.0
	for target in shots:
		while elapsed<target:
			boss._process(1.0/30.0)
			boss.pose(1.0/30.0,Vector3.ZERO,"",true)
			elapsed += 1.0/30.0
		await process_frame
		await _shot("fall_%.2f" % target)
	print("FINAL ", boss.body.rotation, " ", boss.body.position)
	quit()
