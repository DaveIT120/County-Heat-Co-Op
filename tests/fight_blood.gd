extends SceneTree
## Bilder: Blut im Gesicht in fünf Stufen, der Mann im Mantel beim Bücken, Fäuste. Dazu: Füße bleiben am Boden.
const Crew := preload("res://crew_model.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func shot(title: String, from: Vector3, at: Vector3, fov: float, cam: Camera3D) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	cam.fov = fov; cam.look_at_from_position(from,at); cam.make_current()
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
func run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#5a6a78"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6,2.7,0); w.add_child(sun)
	var cam := Camera3D.new(); cam.near = 0.03; w.add_child(cam)
	var bodies := []
	for i in 6:
		var b := Crew.new(); w.add_child(b); b.build(Color("#6a5a3a"),false,"",{"skin":[1,2,3,0,2,1][i],"hair":i%4,"eyes":0,"face":0,"cut":0,"build":1,"shirt":5,"pants":1,"shoes":0,"style":1})
		b.position = Vector3(i*0.5,0.9,0); b.expression = &"hurt" if i<5 else &"grim"
		if i<5: b.batter([0.2,0.4,0.6,0.86,0.0][i],[0.2,0.4,0.6,0.85,0.75][i],[0.2,0.4,0.6,0.8,0.0][i]); b.stain(0.08*i)
		b.animate(1/60.0,Vector2.ZERO,true,0,0,0); bodies.append(b)
	check(bodies[3]._head.has_node("Schlagspuren") and bodies[4]._head.get_node("Schlagspuren").multimesh.instance_count<8,"Blut und blaues Auge getrennt")
	print("  Teile: ",bodies[3]._head.get_node("Schlagspuren").multimesh.instance_count)
	for i in 6: await shot("blut%d" % i,Vector3(i*0.5+0.10,1.52,-0.62),Vector3(i*0.5,1.49,0),34.0,cam)
	bodies[3].wipe_face(); check(not bodies[3]._head.has_node("Schlagspuren"),"abgewaschen")
	# Bücken
	var b: Node3D = bodies[5]; var worst := 0.0; var low := 9.0
	var base: float = b._shins[0].to_global(Vector3(0,-0.41,0)).y
	for i in 101:
		b.animate(1/60.0,Vector2.ZERO,true,0,0,0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(i/100.0,-10))
		for k in 2: worst = maxf(worst,absf(b._shins[k].to_global(Vector3(0,-0.41,0)).y-base))
		low = minf(low,b._forearms[1].to_global(Vector3(0,-0.26,0)).y-base)
		if i in [15,40,70]: await shot("buecken%d" % i,Vector3(2.5+1.7,1.0,-1.6),Vector3(2.5,0.7,0),45.0,cam)
	check(worst<0.03,"Füße bleiben beim Bücken am Boden (%.3f m)" % worst)
	check(low<0.30,"Hand kommt bis zum Boden (%.2f m)" % low)
	print("failures: %d" % failures); quit(failures)
