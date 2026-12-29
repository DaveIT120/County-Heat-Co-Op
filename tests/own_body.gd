extends SceneTree
## Ich-Ansicht: eigene Figur unsichtbar, nur auf dem Zweirad die Arme am Lenker; keine Arme beim Blick durchs Gitter; Blut an den Armen.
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
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.fbi._wait = INF; w.vents._flank = INF
	p.camera.rotation.x = -1.2; await frames(30)
	check(not p.model.visible,"beim Runterschauen kein eigener Körper"); await own("unten")
	p.model.stain(0.3); await frames(5); check(p.gear.rig._sleeve.next_pass!=null,"Arme sind blutig"); p.model.stain(-1.0); await frames(3); check(p.gear.rig._sleeve.next_pass==null,"nach dem Waschen sauber")
	p._set_third_person(true); await frames(40); check(p.model.visible,"Schulterblick zeigt die Figur"); p._set_third_person(false); await frames(3); check(not p.model.visible,"und zurück")
	# Motorrad
	p.teleport_on_foot(w.population._ground(Vector2(-290,2))+Vector3.UP); await frames(20)
	p.camera.rotation.x = -0.35; print("  ",w.population.fleet.cheat_spawn(1,"motorbike")); await frames(40)
	var bikes := get_nodes_in_group("two_wheeler").filter(func(b): return b.name.contains("Cheat"))
	if not bikes.is_empty():
		var bike: Node3D = bikes[0]; p.teleport_on_foot(bike.door_position()); await frames(20); bike.request_control(&"enter_car"); await frames(150)
		var arm: Array = p.model._arms[0].find_children("*","MeshInstance3D",true,false); var leg: Array = p.model._thighs[0].find_children("*","MeshInstance3D",true,false)
		check(p.model.visible and arm[0].layers!=p.OWN_LAYER and leg.all(func(m): return m.layers==p.OWN_LAYER),"auf dem Motorrad nur die Arme am Lenker"); await own("motorrad")
		p._set_third_person(true); await frames(20); check(leg.all(func(m): return m.layers!=p.OWN_LAYER),"von außen die ganze Figur"); p._set_third_person(false)
		bike.request_control(&"exit_car") if true else null; await frames(60)
	else: check(false,"Motorrad da")
	# Gitter
	var Plan = load("res://vent_plan.gd")
	var site: Node3D = w.city.buildings.filter(func(s): return Plan.has(s) and s.get_meta("kind","")=="house")[0]; var grill: Dictionary = Plan.level(site,0).grills[0]
	p.car_pose = 0.0; p.teleport_on_foot(site.global_position+Vector3.UP); await frames(5); w.vents._inside = false; p.teleport_on_foot(w.vents.point(site,0,grill.node)+Vector3.UP*0.92); await frames(30); check(p.gear.rig.visible,"im Schacht sieht man die Arme"); w.vents.perform(p,"peek"); await frames(30)
	check(not w.vents.act.is_empty() and not p.gear.rig.visible,"am Gitter keine Arme im Bild"); await own("gitter"); w.vents._leave_act(); await frames(5); check(p.gear.rig.visible,"danach wieder da")
	print("failures: %d" % failures); quit(failures)
