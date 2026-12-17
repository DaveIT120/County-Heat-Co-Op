extends SceneTree
## SEK-Transporter: Einfahrt durch die Tore, Absetzen am Brunnen und am Rolltor. user://vans_<n>.png

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Vans")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	heist.cinema.stop()
	heist.quest.assault = true
	heist.quest.opened.append("service")
	heist._update_objects()
	player.set_physics_process(false)
	player.hide()
	world.clock.minutes = 760.0
	world.clock._render_sky()
	world.clock.set_process(false)
	var sec: Node3D = heist.security
	var now: float = world.clock.seconds()
	for r in 3:
		sec._van_arrive("van_%d" % r,r,now-float(r)*0.0)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var L = heist.L
	var shots := [[3.0,Vector3(-560,30,-500),Vector3(-560,0,-545)],[7.0,Vector3(-515,22,-530),Vector3(-515,0,-566)],
		[12.0,Vector3(-515,9,-535),Vector3(-515,0,-552)],[12.0,Vector3(-475,12,-575),Vector3(-489,0,-592)],[14.0,Vector3(-522,3,-543),Vector3(-527,1,-550)]]
	for shot in shots:
		world.clock._elapsed = now+float(shot[0])-world.clock.seconds()+world.clock._elapsed
		sec._tick_vans(world.clock.seconds())
		for f in 4:
			for d in root.find_children("*","Window",true,false): d.hide()
			for l in root.find_children("*","CanvasLayer",true,false): l.hide()
			sec._tick_vans(world.clock.seconds())
			await process_frame
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://vans_%04.1f_%d.png" % [shot[0],shots.find(shot)])
		var count := 0
		for d in sec.units.values():
			if d.role in sec.ASSAULT_ROLES: count += 1
		print("SHOT ",shot[0]," units ",count)
	quit()
