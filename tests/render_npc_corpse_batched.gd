extends SceneTree
## Leichen zusammengefasster NPC-Körper (npc_render) müssen sichtbar bleiben: user://npc_corpse_batched.png.
## godot --path . --script res://tests/render_npc_corpse_batched.gd
func _initialize(): run.call_deferred()

func run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.4,0.44,0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.55,0.55,0.55)
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50,30,0); w.add_child(sun)
	var ground := StaticBody3D.new(); w.add_child(ground)
	var shape := CollisionShape3D.new(); shape.shape = BoxShape3D.new(); shape.shape.size = Vector3(20,0.2,20); shape.position.y = -0.1; ground.add_child(shape)
	var plane := MeshInstance3D.new(); plane.mesh = PlaneMesh.new(); plane.mesh.size = Vector2(20,20); w.add_child(plane)
	var kinds := [["",false],["",true],["swat",true]]
	for i in kinds.size():
		var c := preload("res://crew_model.gd").new(); c.npc_render = true; w.add_child(c)
		c.position = Vector3((i-1)*1.3,0.84,0)
		c.build(Color("#7a3b30") if i==0 else Color("#2c3342"), kinds[i][1], kinds[i][0], preload("res://county_profiles.gd").appearance(3+i))
		var corpse := preload("res://county_ragdoll.gd").new(); w.add_child(corpse)
		corpse.build(c.global_position, 0.0, Color.RED, Vector3(0,0,-1.5), Vector3.INF, c)
		c.queue_free()
	for f in 150: await physics_frame
	var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(0,2.4,2.6); cam.look_at(Vector3(0,0.1,-0.3))
	for f in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("user://npc_corpse_batched.png")
	print("SHOT npc_corpse_batched")
	quit()
