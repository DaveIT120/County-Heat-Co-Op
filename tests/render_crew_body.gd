extends SceneTree
## Blender-Körper (crew_body_rig.gd) auf verschiedenen Figuren: Zivilisten, Polizei, SEK, Wache.
## Ergebnis: user://crew_body_*.png. Mit Grafik starten:
## godot --path . --script res://tests/render_crew_body.gd
const Crew := preload("res://crew_model.gd")

func _initialize(): run.call_deferred()

func shot(cam: Camera3D, at: Vector3, target: Vector3, fov: float, file: String) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = fov
	for f in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("user://%s.png" % file)
	print("SHOT ", file)

func run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.42,0.46,0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.55,0.55,0.58)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40,35,0); sun.shadow_enabled = true; w.add_child(sun)
	var floor_mesh := MeshInstance3D.new(); floor_mesh.mesh = PlaneMesh.new(); floor_mesh.mesh.size = Vector2(12,12); w.add_child(floor_mesh)
	var Profiles := preload("res://county_profiles.gd")
	var specs := [["",false,false,11],["",false,false,23],["",true,false,5],["swat",true,true,8],["office_guard",true,false,9],["",false,true,40]]
	for i in specs.size():
		var looks: Dictionary = Profiles.appearance(int(specs[i][3]))
		looks["detail_seed"] = int(specs[i][3])
		if i==1:
			looks["style"] = 2
		var c := Crew.new(); c.npc_render = specs[i][2]; w.add_child(c)
		c.build([Color("#7a3b30"),Color("#3c5a3a"),Color("#354b66"),Color("#2c3342"),Color("#2c3342"),Color("#c9a24b")][i], specs[i][1], specs[i][0], looks)
		c.position = Vector3((i-2.5)*0.85,0.84,0); c.rotation.y = PI
	var cam := Camera3D.new(); w.add_child(cam)
	await shot(cam, Vector3(0,1.15,3.6), Vector3(0,0.8,0), 50, "crew_body_lineup")
	await shot(cam, Vector3(-2.1,1.45,0.75), Vector3(-2.1,1.38,0), 38, "crew_body_face")
	await shot(cam, Vector3(-1.4,0.35,0.9), Vector3(-1.5,0.2,0), 45, "crew_body_feet")
	await shot(cam, Vector3(-1.0,1.0,0.9), Vector3(-1.3,0.75,0), 45, "crew_body_hands")
	quit()
