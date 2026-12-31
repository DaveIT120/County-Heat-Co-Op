extends SceneTree
## Nahkampfwaffen im Faustkampf: rechte Hand stärker, Schlagring beide, Polizisten mit Schlagstock.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
const Arms := preload("res://melee_arms.gd")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam: Camera3D = null
	if from.is_finite(): cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: before.make_current(); cam.queue_free()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF
	for item in w.population.Property.Valuables.MELEE if "Valuables" in w.population.Property else Arms.ARMS.keys(): check(Arms.has(item) and not load("res://weapon_catalog.gd").item(item).is_empty(),"%s im Spiel" % item)
	var S := Vector3(3,0.1,14); var serial := 90
	for item in [&"bat",&"katana",&"machete",&"brass_knuckles",&"hammer"]:
		serial += 1; p.teleport_on_foot(S+Vector3(0,0.95,1.4)); p.gear.inventory.add(item,1); p.gear.hold_item(item)
		w.population._spawn_cheat_npc(serial,"police" if item==&"bat" else "civilian",Transform3D(Basis.IDENTITY,S),100); await frames(8)
		var foe: Node3D = w.population._cheat_npcs[serial]; foe.global_position = S
		w.brawl._begin(1,w.get_path_to(foe)); check(w.brawl.fights.has(1) and w.brawl.fights[1].held,"%s: Kampf mit %s" % [item,"Polizist" if foe.uniform else "Zivilist"]); await frames(20)
		var entry: Dictionary = w.brawl.fights[1]; entry.skill = 0.0; var lost := []
		for hand in 2:
			entry.hp = 90.0; entry.guard = ""; entry.beat.kind = "rest"; entry.tilt = 0.0; var before: float = entry.hp; w.brawl._land(1,1,hand,1.0); lost.append(before-float(entry.hp))
		check(lost[1]>lost[0]*1.3 if item in [&"machete",&"hammer"] else is_equal_approx(lost[0],lost[1]) and lost[0]>12.0,"%s: links %.0f, rechts %.0f" % [item,lost[0],lost[1]])
		entry.hp = 400.0; entry.beat = {"kind":"rest","type":0,"side":1,"since":w.clock.seconds(),"secs":9.0}; w.brawl.set_meta("test",true); await frames(30)
		if foe.uniform: check(is_instance_valid(foe.body) and foe.body._carried_id==&"baton","Polizist hält den Schlagstock")
		w.brawl._wait = 0.0; w.brawl.throw(1,1,1.0); await frames(8); await shot("%s_ich" % item); var m: Vector3 = (foe.global_position+p.global_position)*0.5; await shot("%s_seite" % item,m+Vector3(2.6,0.9,0.0),m+Vector3.UP*0.2) if item in [&"bat",&"katana"] else null
		w.brawl._end(1,""); w.population._remove_cheat_npc(serial); await frames(30)
	print("failures: %d" % failures); quit(failures)
