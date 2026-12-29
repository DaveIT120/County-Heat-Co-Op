extends SceneTree
const Guns := preload("res://weapon_models.gd")
func _init() -> void: run.call_deferred()
func run() -> void:
	root.size = Vector2i(1500,1500)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#6a7680"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8,0.9,0); root.add_child(sun)
	var ids := [&"flare_pistol",&"pdw",&"vector_smg",&"sawed_shotgun",&"drum_shotgun",&"silent_rifle",&"anti_rifle",&"burst_carbine",&"minigun",&"crossbow"]
	for i in ids.size():
		var n := Node3D.new(); root.add_child(n); n.position = Vector3((i%2)*1.45-0.72,1.25-(i/2)*0.56,0); n.rotation = Vector3(0,PI*0.5-0.45,0); if i==0: n.scale = Vector3.ONE*2
		Guns.build(n,ids[i])
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 3.0; c.position = Vector3(0,0.35,5); c.rotation.x = -0.05; root.add_child(c); c.make_current()
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/ui/guns.png"); quit()
