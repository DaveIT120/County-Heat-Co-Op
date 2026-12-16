extends SceneTree
## Nahaufnahmen der Blender-Modelle im Zentralamt (Uhrwerk, Tresortür, Maulwurf, Goldenes Werk).
## Mit Grafik starten. Die PNGs landen unter user://.

const Layout := preload("res://heist_central/central_layout.gd")


func _initialize() -> void:
	run.call_deferred()


func _save(name: String) -> void:
	for dialog in root.find_children("*","Window",true,false):
		dialog.hide()
	for panel in root.find_children("*","PanelContainer",true,false):
		panel.hide()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "user://models_%s.png" % name
	var result := image.save_png(file)
	print("SHOT ", ProjectSettings.globalize_path(file), " ",error_string(result))


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Modelle Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["inside"]),player)
	player.set_physics_process(false)
	player.hide()
	player.gear.rig.hide()
	world.clock.minutes = 750.0
	world.clock._render_sky()
	world.clock.set_process(false)
	var building: Node3D = heist.building
	heist.drill.update_parts(PackedStringArray(["frame","motor","cooling"]),true)
	heist.work.show()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	world.home._editor.hide()
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	for label in world.find_children("*","Label3D",true,false):
		if label.get_parent() is CharacterBody3D or label.billboard!=BaseMaterial3D.BILLBOARD_DISABLED:
			label.hide()
	var cellar := Layout.CELLAR
	var views := {
		"clockwork":[Vector3(29.0,24.2,1.2),Vector3(31.6,24.4,5.0),66.0],
		"pendulum":[Vector3(34.2,22.6,8.0),Vector3(31.0,22.4,5.2),62.0],
		"vault_door":[Vector3(24.2,cellar+1.7,11.8),Vector3(29.7,cellar+1.8,10.0),50.0],
		"drill":[Vector3(26.3,cellar+1.9,12.4),Vector3(28.6,cellar+0.9,10.0),48.0],
		"golden_work":[Vector3(32.0,cellar+1.75,11.3),Vector3(33.0,cellar+1.35,10.0),40.0],
	}
	for view in views:
		camera.position = building.to_global(views[view][0])
		camera.look_at(building.to_global(views[view][1]))
		camera.fov = views[view][2]
		await _save(view)
	quit()
