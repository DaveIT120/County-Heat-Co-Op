extends SceneTree
## Rendert alle Waffenmodelle seitlich und schräg nach user://weapon_<id>_<ansicht>.png (nicht headless starten).
const Models := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")

func _initialize():
	run.call_deferred()

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#9aa3a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#ffffff")
	env.environment.ambient_light_energy = 0.55
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.2
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 32.0
	stage.add_child(camera)
	camera.make_current()
	var ids: Array = Catalog.WEAPONS.keys()
	var only := OS.get_environment("WEAPON")
	for id in ids:
		if not only.is_empty() and str(id)!=only:
			continue
		var holder := Node3D.new()
		stage.add_child(holder)
		var model: Dictionary = Models.build(holder, id)
		var bounds := AABB()
		var first := true
		for mesh in holder.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree():
				continue
			var box: AABB = mesh.global_transform*mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		var center := bounds.get_center()
		var size := maxf(bounds.size.z, maxf(bounds.size.y, bounds.size.x))
		for view in [["side", Vector3(1,0.05,0)], ["angle", Vector3(0.75,0.35,-0.55)]]:
			camera.global_position = center+(view[1] as Vector3).normalized()*size*2.1
			camera.look_at(center)
			for frame in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("user://weapon_%s_%s.png" % [id, view[0]])
		print("SHOT ", id)
		holder.queue_free()
		await process_frame
	quit()
