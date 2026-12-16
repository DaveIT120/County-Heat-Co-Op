extends SceneTree
## Render: Gesichter der NPCs (Zivil, Polizei, Militär, SWAT) und alle Stimmungen.
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/render_npc_faces.gd
const Crew := preload("res://crew_model.gd")
const Profiles := preload("res://county_profiles.gd")


func _initialize():
	run.call_deferred()


func _figure(parent: Node3D, at: Vector3, uniform: String, seed_value: int, police := false, details := true) -> Node3D:
	var looks := Profiles.appearance(seed_value)
	if details:
		looks["detail_seed"] = seed_value*13+7
	var body := Crew.new()
	parent.add_child(body)
	body.position = at
	var jacket := Color("#566349") if uniform=="military" else Color("#303740") if uniform=="swat" else Color("#354e75") if police else Profiles.color(looks,"shirt")
	body.build(jacket, police, uniform, looks)
	body.animate(0.05, Vector2.ZERO, true, 0.0, 0.0, 0.0)
	return body


func run() -> void:
	var root3d := Node3D.new()
	get_root().add_child(root3d)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#d9d2c4")
	env.environment.ambient_light_color = Color(0.85, 0.82, 0.78)
	env.environment.ambient_light_energy = 0.75
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.4, 0)
	root3d.add_child(sun)
	var camera := Camera3D.new()
	root3d.add_child(camera)
	camera.fov = 30
	# Reihe 1: Zivilisten, Reihe 2: Uniformen, Reihe 3: Stimmungen
	var bodies := []
	for i in 8:
		bodies.append(_figure(root3d, Vector3(i*0.55, 2.0, 0), "", 1000+i*97))
	var kinds := [["",true],["",true],["",true],["military",true],["military",true],["swat",true],["military",true],["",true]]
	for i in 8:
		bodies.append(_figure(root3d, Vector3(i*0.55, 0.0, 0), kinds[i][0], 3000+i*53, kinds[i][1]))
	var moods := [&"neutral", &"smile", &"angry", &"fear", &"pain", &"sleep", &"dead", &"neutral"]
	for i in 8:
		var body := _figure(root3d, Vector3(i*0.55, -2.0, 0), "", 4243, false, false)
		body.expression = moods[i]
		body.animate(0.05, Vector2.ZERO, true, 0.0, 0.0, 0.0)
	camera.fov = 3.2
	var shots := 0
	for row in [2.0, 0.0, -2.0]:
		for i in 8:
			var x := i*0.55
			camera.position = Vector3(x, row+0.62, -7.0)
			camera.look_at(Vector3(x, row+0.62, 0), Vector3.UP)
			for f in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			get_root().get_texture().get_image().save_png("/tmp/face_%02d.png" % shots)
			shots += 1
	quit(0)
