extends SceneTree
## Bilder aus der Boss-Vorstellung (c5): je Einstellung ein Bild nach user://intro_<n>.png.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Intro Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","c"]),player)
	heist.quest.scene = ""
	player.global_position = heist.building.to_global(Vector3(33,23,3))
	heist._tick_mission(0.0)
	print("SCENE ", heist.quest.scene, " cinema ", heist.cinema.id)
	for dialog in root.find_children("*","Window",true,false):
		dialog.hide()
	for panel in root.find_children("*","PanelContainer",true,false):
		if not heist.cinema.is_ancestor_of(panel):
			panel.hide()
	var marks: Array = heist.cinema.SHOTS.c5
	var start: float = heist.quest.scene_start
	var times := []
	for i in marks.size():
		var a: float = marks[i][0]
		var b: float = marks[i+1][0] if i+1<marks.size() else heist.cinema.DURATIONS.c5
		for k in 3:
			times.append([i,lerpf(a+0.15,b-0.15,k/2.0)])
	var n := 0
	for item in times:
		world.clock._elapsed = start+float(item[1])
		for f in 3:
			for dialog in root.find_children("*","Window",true,false):
				dialog.hide()
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "user://intro_%02d_%d.png" % [item[0],n%3]
		root.get_texture().get_image().save_png(file)
		print("SHOT ",item[0]," t=",item[1]," cam=",heist.cinema.camera.global_position)
		n += 1
	heist.cinema.stop()
	print("BODY_YAW ", heist.boss.body.rotation, " boss_yaw ", heist.boss.rotation.y)
	quit()
