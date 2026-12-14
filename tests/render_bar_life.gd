extends SceneTree
## Rendert Momente aus dem Tagesablauf der Bar-Figuren nach user://life_*.png (nicht headless starten).

func _initialize():
	run.call_deferred()

func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("RENDER")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var bar: Node3D = world.bar
	var cast: Node3D = bar.cast
	var main: Node3D = bar.rooms.rooms["A Bar-Hauptraum"]
	player.teleport_on_foot(main.to_global(Vector3(0,0.9,3.9)))
	await physics_frame
	player.set_physics_process(false)
	player.visible = false
	player.gear.rig.visible = false
	var camera := Camera3D.new()
	camera.environment = bar._environment
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	for layer in root.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	# Momente suchen, in denen Figuren gehen oder etwas tun.
	var wanted := {"walking":null,"drink":null,"phone":null,"look":null,"read":null,"chat":null}
	for id in cast.members:
		var figure: Node3D = cast.members[id]
		for i in 900:
			var t := float(i)*0.5
			var plan: Dictionary = figure.plan(t)
			var key: String = "walking" if plan.walking else str(plan.act)
			if wanted.has(key) and wanted[key]==null and (key=="walking" or not plan.home):
				wanted[key] = [figure, t]
	for key in wanted:
		if wanted[key]==null:
			continue
		var figure: Node3D = wanted[key][0]
		world.clock._elapsed = float(wanted[key][1])-0.4
		for frame in 30:
			await process_frame
		for popup in root.find_children("*","Window",true,false):
			popup.hide()
		var at: Vector3 = figure.global_position
		var hub: Vector3 = figure.get_parent().to_global(figure._hub+Vector3(0.3,0,0.9))
		var toward := (hub-at).slide(Vector3.UP).normalized()
		if toward.length()<0.5:
			toward = -figure.global_basis.z
		camera.global_position = at+toward*1.9+Vector3.UP*1.45
		camera.look_at(at+Vector3.UP*1.0)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("user://life_%s.png" % key)
		print("SHOT ", key, " ", figure.id, " ", figure.state.get("at",""))
	quit()
