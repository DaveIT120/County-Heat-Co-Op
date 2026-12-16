extends SceneTree
## Mit Grafik starten. Die PNGs landen unter user://.

const Layout := preload("res://heist_central/central_layout.gd")


func _initialize() -> void:
	run.call_deferred()


func _save(name: String) -> void:
	for dialog in root.find_children("*","ConfirmationDialog",true,false):
		dialog.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "user://uhrwerk_%s.png" % name
	var result := image.save_png(file)
	print("SHOT ", ProjectSettings.globalize_path(file), " ",error_string(result))


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Render")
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
	var camera := Camera3D.new()
	camera.fov = 70
	root.add_child(camera)
	camera.make_current()
	world.home._editor.hide()
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var center := Layout.point(Layout.BUILDING.get_center(),7.0)
	var views := {
		"concept":[building.to_global(Vector3(-4,22,36)),building.to_global(Vector3(18,2,12)),42.0],
		"hall_floor":[building.to_global(Vector3(17,1.6,26)),building.to_global(Vector3(17,2.5,5)),60.0],
		"gallery":[building.to_global(Vector3(3,5.3,20)),building.to_global(Vector3(25,3,8)),60.0],
		"director":[building.to_global(Vector3(6,9,9)),building.to_global(Vector3(22,1,18)),55.0],
		"tower":[building.to_global(Vector3(29.0,24,1.05)),building.to_global(Vector3(32,24.3,5.2)),70.0],
		"vault":[building.to_global(Vector3(20,-2.6,10)),building.to_global(Vector3(30,-2.8,10)),55.0],
		"outside":[center+Vector3(-60,35,70),center,45.0],
	}
	for view in views:
		building.cutaway(view=="concept")
		camera.position = views[view][0]
		camera.look_at(views[view][1])
		camera.fov = views[view][2]
		await _save(view)
	var ui := world.get_node("Interface")
	for child in ui.get_children():
		if child is CanvasItem and child!=world.world_map:
			child.hide()
	ui.show()
	world.world_map.show()
	world.world_map.show_county_view = true
	world.world_map._center = Layout.SITE.get_center()
	world.world_map._span = 820.0
	await _save("karte")
	quit()
