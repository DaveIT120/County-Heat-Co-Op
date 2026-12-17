extends SceneTree
## Problemstellen am Zentralamt: user://spot_<name>.png. Ansichten in Gebäudekoordinaten.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Spots")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","e"]),player)
	heist.quest.scene = ""
	heist.cinema.stop()
	var b: Node3D = heist.building
	var L = heist.L
	player.set_physics_process(false)
	player.global_position = b.to_global(Vector3(18,0.2,30))
	player.hide()
	world.clock.minutes = 760.0
	world.clock._render_sky()
	world.clock.set_process(false)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	player.global_position = b.to_global(Vector3(6,0.3,10))
	b.set_detailed(true)
	for v in [["cellar_a",Vector3(3.6,1.6,9.2),Vector3(2.5,1.3,6.56)],["cellar_b",Vector3(6.5,1.9,10.0),Vector3(2.0,1.0,5.0)],
			["cellar_c",Vector3(2.5,1.3,6.2),Vector3(2.5,L.CELLAR+0.5,1.5)],["cellar_d",Vector3(2.5,L.CELLAR+1.6,0.4),Vector3(2.5,0.0,6.0)],
			["cellar_e",Vector3(4.6,L.CELLAR+1.7,2.0),Vector3(2.0,L.CELLAR+0.5,0.5)]]:
		camera.global_position = b.to_global(v[1])
		camera.look_at(b.to_global(v[2]))
		camera.fov = 65
		await _save(v[0])
	quit()
	player.global_position = b.to_global(Vector3(30,L.CELLAR+0.3,20))
	for v in [["ramp_a",Vector3(27.5,L.CELLAR+1.7,17.0),Vector3(30,L.CELLAR+0.8,24)],["ramp_b",Vector3(28.0,L.CELLAR+1.8,24.0),Vector3(36,0.5,24)],
			["ramp_c",Vector3(35.0,1.8,24.0),Vector3(28,L.CELLAR+0.6,24)],["ramp_d",Vector3(40.0,1.8,26.0),Vector3(35.9,0.8,24)],["ramp_e",Vector3(32,1.5,20.6),Vector3(31,L.CELLAR,24)]]:
		camera.global_position = b.to_global(v[1])
		camera.look_at(b.to_global(v[2]))
		camera.fov = 65
		await _save(v[0])
	quit()
	# Van mit offener Schiebetür
	var van: Node3D = heist.van
	van.opened = true
	for f in 60:
		await process_frame
	for v in [["van_side",Vector3(3.2,1.6,0.4),Vector3(0,1.0,0.3)],["van_side_far",Vector3(4.5,2.0,2.0),Vector3(0,0.9,0.0)],["van_rear",Vector3(0.6,1.8,5.0),Vector3(0,1.0,0)]]:
		camera.global_position = van.to_global(v[1])
		camera.look_at(van.to_global(v[2]))
		await _save(v[0])
	quit()


func _save(name: String) -> void:
	for f in 3:
		for dialog in root.find_children("*","Window",true,false):
			dialog.hide()
		for layer in root.find_children("*","CanvasLayer",true,false):
			layer.hide()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://spot_%s.png" % name)
	print("SHOT ",name)
