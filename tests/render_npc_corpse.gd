extends SceneTree
## Render: vier Figuren lebend (oben) und als Leiche (unten) auf einer freien Fläche.
const Crew := preload("res://crew_model.gd")
const Ragdoll := preload("res://county_ragdoll.gd")
const Profiles := preload("res://county_profiles.gd")


func _initialize():
	run.call_deferred()


func run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#cfd6d8")
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment.ambient_light_energy = 0.7
	scene.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	scene.add_child(sun)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40, 1, 40)
	shape.position.y = -0.5
	floor.add_child(shape)
	var plane := MeshInstance3D.new()
	plane.mesh = BoxMesh.new()
	plane.mesh.size = Vector3(40, 1, 40)
	plane.position.y = -0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8f9590")
	plane.material_override = mat
	floor.add_child(plane)
	scene.add_child(floor)
	var kinds := [["", false, Color("#ce833c"), 1361], ["", true, Color("#354e75"), 6000], ["military", true, Color("#566349"), 77], ["swat", true, Color("#303740"), 404]]
	for i in kinds.size():
		var k: Array = kinds[i]
		for dead in [false, true]:
			var looks := Profiles.appearance(k[3])
			looks["detail_seed"] = k[3]*13+7
			var body := Crew.new()
			scene.add_child(body)
			body.position = Vector3(i*1.3, 0.84, -1.2 if not dead else 1.0)
			body.rotation.y = 0.0
			body.build(k[2], k[1], k[0], looks)
			body.animate(0.05, Vector2.ZERO, true, 0.0, 0.0, 0.0)
			if dead:
				var rag := Ragdoll.new()
				scene.add_child(rag)
				rag.build(body.global_position, 0.0, k[2], Vector3(0, 0, 2.2), body.global_position+Vector3.UP*0.5, body)
				body.queue_free()
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.fov = 38
	cam.position = Vector3(1.95, 3.4, -4.6)
	cam.look_at(Vector3(1.95, 0.2, 0.3))
	cam.make_current()
	for i in 150:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/corpse_row.png")
	quit(0)
