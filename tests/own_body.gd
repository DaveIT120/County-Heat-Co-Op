extends SceneTree
## Blick nach unten: eigener Körper sichtbar, Kopf und Arme der Figur nicht; Blut auch auf den Armen der Ich-Ansicht.
var failures := 0
var shots := false
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func own(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3); var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	p.camera.rotation.x = -1.2; await frames(30)
	check(p.model.visible and not p.third_person,"eigener Körper in der Ich-Ansicht"); await own("unten")
	check(p.model._head.find_children("*","MeshInstance3D",true,false).all(func(m): return m.layers==p.OWN_LAYER) and p.camera.cull_mask&p.OWN_LAYER==0,"Kopf und Arme verdecken nichts")
	p.camera.rotation.x = 0.0; await frames(5); await own("gerade")
	p.camera.rotation.x = -0.7; Input.action_press("move_forward"); await frames(25); await own("laufen"); Input.action_release("move_forward")
	p._crouched = true; p.camera.rotation.x = -1.2; await frames(30); await own("hocke"); p._crouched = false
	p.model.stain(0.3); p.gear.select_slot(4) if p.gear.has_method("select_slot") else null; await frames(30); p.camera.rotation.x = -0.35; await frames(5)
	check(p.gear.rig._sleeve.next_pass!=null and p.gear.rig._skin[0].next_pass!=null,"Arme sind auch blutig"); await own("blut")
	p.model.stain(-1.0); await frames(3); check(p.gear.rig._sleeve.next_pass==null,"nach dem Waschen sauber")
	p._set_third_person(true); p.camera.rotation.x = -0.2; await frames(40); check(p.model.visible and p.model.position.z==0.0,"Schulterblick unverändert"); await own("schulter")
	print("failures: %d" % failures); quit(failures)
