extends SceneTree
## Alle Bar-Figuren mit Blender-Körper bei neutralem Licht: user://cast_bodies*.png.
## godot --path . --script res://tests/render_cast_bodies.gd
const Crew := preload("res://crew_model.gd")

func _initialize(): run.call_deferred()

func run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.32,0.3,0.34)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.58,0.6)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35,25,0); w.add_child(sun)
	var files := []
	for file in DirAccess.get_files_at("res://bar_cast/characters"):
		if file.ends_with(".gd"):
			files.append(file)
	files.sort()
	for i in files.size():
		var character: GDScript = load("res://bar_cast/characters/"+files[i])
		var c := Crew.new(); c.defer_texture = true; w.add_child(c)
		c.build(character.JACKET, false, "", character.APPEARANCE)
		character.dress(c)
		c.texture_up()
		c.scale = character.SCALE
		c.position = Vector3((i-(files.size()-1)*0.5)*0.8,0.84*character.SCALE.y,0); c.rotation.y = PI
	var cam := Camera3D.new(); w.add_child(cam)
	cam.position = Vector3(-1.6,1.1,2.4); cam.look_at(Vector3(-1.6,0.85,0)); cam.fov = 50
	for f in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("user://cast_bodies_a.png")
	cam.position = Vector3(1.6,1.1,2.4); cam.look_at(Vector3(1.6,0.85,0))
	for f in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("user://cast_bodies_b.png")
	print("SHOT cast_bodies")
	quit()
