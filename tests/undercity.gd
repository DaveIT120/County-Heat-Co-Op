extends SceneTree
## Unterstadt: verschlossen bis Weltstufe 1, Einkauf, drei Ringkämpfe, Tor zum Kai mit Stufe 2, Lieferung nach oben.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label, "" if w==null or w.crime.wanted(1)==0 else "   [gesucht: %d]" % w.crime.wanted(1))
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func rows() -> Array: return w.undercity.offers(p).map(func(r): return r.id)
func stand(at: Vector3) -> void:
	p.teleport_on_foot(w.undercity.CELL+at+Vector3.UP*0.95); await frames(12)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.population.road_traffic.set_physics_process(false)
	var u: Node3D = w.undercity; var turn := Basis(Vector3.UP,u._entry_yaw)
	check(u._entry.is_finite() and Vector2(u._entry.x,u._entry.z).length()<200.0,"Eingang in der Altstadt bei %s" % u._entry)
	p.teleport_on_foot(u._entry+turn*Vector3(0,0.95,1.4)); await frames(20); w.world_xp.points = 0
	await shot("treppe",u._entry+turn*Vector3(1.6,1.7,4.6),u._entry+Vector3.UP*1.2)
	check(rows()==["locked"],"ohne Weltstufe 1 verschlossen")
	w.world_xp.points = 130; w.world_xp.changed.emit()
	w.crime._state(1).stars = 1; u.act(p,"down"); await frames(90); check(not u.contains(p.global_position),"mit Stern kein Einlass"); w.crime._state(1).stars = 0
	var t0 := Time.get_ticks_msec(); u.act(p,"down"); print("DBG bauen ",Time.get_ticks_msec()-t0," ms")
	check(await until(func(): return u.contains(p.global_position) and not u._moving,200),"unten angekommen"); await frames(60)
	check(p.is_on_floor() and p.camera.environment==u._environment and not w.minimap.visible,"steht auf dem Boden, eigenes Licht, keine Karte")
	check(w.extras.of(&"under").size()==9,"Händler, Ringrichter und Gäste (%d)" % w.extras.of(&"under").size())
	if shots: RenderingServer.render_loop_enabled = true; for i in 3: await process_frame
	print("DBG draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); if shots: RenderingServer.render_loop_enabled = false
	var c: Vector3 = u.CELL
	await stand(Vector3(0,0,20)); await shot("markt",c+Vector3(0.5,1.7,21),c+Vector3(0,2.0,0)); await stand(Vector3(0,0,-10)); await shot("markt2",c+Vector3(-1.5,1.7,-14),c+Vector3(1,1.8,6))
	w.market.reward(1,3000,0,"Test")
	for key in ["waffen","stoffe","krimskrams"]:
		await stand(u.STALLS[key][0]+Basis(Vector3.UP,u.STALLS[key][1])*Vector3(0,0,-2.4))
		var offer: Array = u.offers(p); var goods: Array = u.ware(key); var money: int = w.market.account(1).money
		check(offer.size()==3 and p.gear._options.filter(func(r): return str(r.id).begins_with("under:")).size()==3,"%s: %s" % [key,", ".join(offer.map(func(r): return r.text))])
		u.act(p,offer[0].id); await frames(3); check(w.market.account(1).money==money-goods[0][1] and p.gear.inventory.count(goods[0][0])>=1,"gekauft: %s" % goods[0][0])
	await shot("stand",c+Vector3(1.5,1.7,6.5),c+Vector3(4.6,1.2,3))
	# Ring
	await stand(u.RING+Vector3(0,0,5.4)); check(rows()==["fight"],"Kampf wird angeboten"); u.act(p,"fight"); await frames(4)
	var before: int = w.market.account(1).money
	await stand(u.RING+Vector3(0,0.2,1.0))
	for round in 3:
		check(await until(func(): return not u.bout.is_empty() and u.bout.round==round and w.extras.all.has(u.bout.id),400),"Runde %d" % (round+1)); await frames(150)
		var foe: Node3D = w.extras.all[u.bout.id].actor
		if round==0: await shot("ring",c+u.RING+Vector3(5.4,2.6,5.6),c+u.RING+Vector3(0,0.9,-0.5)); check(foe.global_position.distance_to(p.global_position-Vector3.UP*0.9)<2.4,"Gegner kommt heran (%.1f m)" % foe.global_position.distance_to(p.global_position-Vector3.UP*0.9))
		var blows := 0
		while foe.ko==0 and blows<20: foe.receive_strike(34,p.global_position,1,1.0); blows += 1; await frames(8)
		check(blows>=3,"hält %d Schläge aus" % blows)
	await frames(330); check(u.bout.is_empty() and w.market.account(1).money==before+1170,"drei Kämpfe gewonnen, $%d" % (w.market.account(1).money-before))
	# Tor
	p.teleport_on_foot(c+Vector3(0,0.95,22)); Input.action_press("move_back"); p._view_yaw = 0.0
	w.world_xp.points = 130; w.world_xp.changed.emit(); await frames(5); check(u._gate.visible,"Kai noch zu"); await frames(90); check(p.global_position.z-c.z<24.2,"Tor hält auf"); Input.action_release("move_back")
	w.world_xp.points = 330; w.world_xp.changed.emit(); await frames(5); check(not u._gate.visible,"Weltstufe 2 öffnet den Kai")
	await stand(u.STALLS.schmuggler[0]+Vector3(0.8,0,-1.4)); await frames(60); await shot("kai",c+u.KAI+Vector3(-4.0,2.2,-7.5),c+u.KAI+Vector3(1.6,0.7,1.5))
	check("run" in rows(),"Lieferung wird angeboten"); u.act(p,"run"); await frames(5); check(not u.run.is_empty(),"Lieferung läuft")
	await stand(Vector3(-3.9,0,12.7)); check(rows()==["up"],"Ausgang"); u.act(p,"up"); check(await until(func(): return not u.contains(p.global_position) and not u._moving,200),"wieder oben"); await frames(30)
	check(p.camera.environment==null and w.minimap.visible and p.is_on_floor(),"Licht und Karte wieder normal"); await until(func(): return w.extras.of(&"under").is_empty(),60)
	check(w.extras.of(&"under").is_empty(),"unten ist niemand mehr zu rechnen")
	before = w.market.account(1).money; p.teleport_on_foot(Vector3(u.run.x,0.95,u.run.z)); await frames(40); check(u.run.is_empty() and w.market.account(1).money==before+420,"Lieferung bezahlt")
	print("failures: %d" % failures); quit(1 if failures else 0)
