extends SceneTree
## Mittlere Maustaste mit Waffe: die Menge taumelt zurück, hinter einem bleibt es ruhig, wer dauernd stößt, wird langsamer.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam: Camera3D
	if from.is_finite(): cam = Camera3D.new(); w.add_child(cam); p._set_third_person(true); cam.look_at_from_position(from,at); cam.make_current(); p.model.visible = true
	RenderingServer.render_loop_enabled = true
	for i in 2: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title); RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p._set_third_person(false); p.camera.make_current()
func press() -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_MIDDLE; e.pressed = true; p.gear.handle_input(e)
func run() -> void:
	RenderingServer.render_loop_enabled = not "shots" in OS.get_cmdline_user_args()
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(40)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.population._patrol_at = INF
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var at: Vector3 = w.population._ground(f.point); p.teleport_on_foot(at+Vector3.UP*0.95); await frames(10)
	p.gear.receive_stack(&"light_carbine",1,{}); await frames(120); p.gear.equip_weapon(&"light_carbine"); await frames(90); check(p.gear.equipped,"Waffe gezogen (%s)" % p.gear.weapon_id)
	var way := Vector3.FORWARD.rotated(Vector3.UP,p.facing_heading()); var side := way.cross(Vector3.UP); var crowd := []
	for i in 6:
		var spot: Vector3 = at+way*(1.3 if i<3 else 1.9)+side*((i%3)-1)*0.75 if i<5 else at-way*1.5
		w.population._spawn_cheat_npc(200+i,"civilian",Transform3D(Basis.IDENTITY,spot),100); crowd.append(w.population._cheat_npcs[200+i])
	await frames(4); w.brawl._begin(1,w.get_path_to(crowd[0]),0.0,0.0,false,true); await frames(2)
	for i in 6: crowd[i].global_position = at+way*(1.3 if i<3 else 1.9)+side*((i%3)-1)*0.75 if i<5 else at-way*1.5
	var before := crowd.map(func(a): return a.global_position); var life: Array = crowd.map(func(a): return a.health)
	await shot("stoss_vor"); press(); check(p.gear.rig.shove>0.9,"Stoß läuft"); await frames(4); await shot("stoss_ich0"); await frames(6); await shot("stoss_ich"); await shot("stoss_seite",p.global_position+side*3.6+Vector3.UP*0.5+way*0.8,p.global_position+way*0.9)
	check(w.shove.reels.size()==5,"fünf vor mir taumeln (%d)" % w.shove.reels.size()); await frames(45)
	for i in 5: check((crowd[i].global_position-before[i]).dot(way)>0.7,"Nummer %d weicht %.1f m zurück" % [i+1,(crowd[i].global_position-before[i]).dot(way)])
	check((crowd[5].global_position-before[5]).length()<0.6 or not w.shove.reels.has(crowd[5]),"hinter mir bleibt es ruhig")
	check(crowd.map(func(a): return a.health)==life,"niemand verletzt")
	await frames(60); check(w.shove.reels.is_empty() and crowd[0].brawl.x!=9.0,"danach stehen alle wieder")
	var count := 0; w.shove.tired = 0.0
	for i in 600:
		var old: float = w.shove._ready_at; press(); if w.shove._ready_at!=old: count += 1
		await physics_frame
	check(count>7 and count<18,"zehn Sekunden Dauerstoßen: %d Stöße" % count)
	w.shove.tired = 0.0; await frames(90); p.gear.loaded = 1; p.gear.reload(); await frames(10); if p.gear.rig.action!=&"": press(); check(p.gear.rig.shove>0.9 and p.gear.rig.action!=&"","auch beim Nachladen")
	print("failures: ",failures); quit(failures)
