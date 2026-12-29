extends SceneTree
const Crew := preload("res://crew_model.gd")
const Outfits := preload("res://outfit_catalog.gd")
func _init() -> void: run.call_deferred()
func run() -> void:
	root.size = Vector2i(1500,1200)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#8a959c"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7,PI+0.5,0); root.add_child(sun)
	var ids := Outfits.ITEMS.keys().filter(func(id): return str(id).begins_with("heist_"))
	for i in ids.size():
		for k in 2:
			var c := Crew.new(); root.add_child(c); c.build(Color("#3a4a5a")); c.position = Vector3((i%5)*0.8+k*0.40,-(i/5)*0.85,0); c.rotation.y = 0.25 if k==0 else 1.15
			var outfit := {&"shirt":&"crew_tee",&"pants":&"dark_jeans"}
			outfit[&"mask"] = ids[i]; c.set_outfit(outfit)
			if c._mask: c._mask.show()
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.0; cam.position = Vector3(1.75,0.32,-4); cam.rotation.y = PI; root.add_child(cam); cam.make_current(); cam.size = 1.9; cam.keep_aspect = Camera3D.KEEP_WIDTH; cam.size = 4.3
	for i in 10: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/ui/masks.png"); quit()
