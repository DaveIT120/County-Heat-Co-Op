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
	check(p.is_on_floor() and p.camera.environment==u._environment,"steht auf dem Boden, eigenes Licht")
	check(w.extras.of(&"under").size()==17,"Händler, Ringrichter und Gäste (%d)" % w.extras.of(&"under").size())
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
	# Karte
	check(w.minimap.visible and w.minimap._below(),"Minikarte zeigt die Unterstadt"); w.world_map.show_view(3); check(w.world_map.view==3,"eigene Ansicht auf der großen Karte"); if shots: w._show_panel(w.world_map); await frames(20); RenderingServer.render_loop_enabled = true; for i in 8: await process_frame
	if shots: root.get_texture().get_image().save_png("/tmp/perf/x_karte.png"); RenderingServer.render_loop_enabled = false; w._show_panel(null)
	# Ring
	await stand(u.ring.DOOR+Vector3(0,0,1.1)); check(rows()==["fight","watch"],"Kampf und Zuschauen an der Tür"); await shot("tuer",c+Vector3(2.4,1.8,-17.5),c+u.ring.DOOR+Vector3(0,1.9,0))
	Input.action_press("move_forward"); p._view_yaw = 0.0; await frames(60); Input.action_release("move_forward"); check(p.global_position.z-c.z>-24.4,"Tür ist zu"); await stand(u.ring.DOOR+Vector3(0,0,1.1))
	u.act(p,"fight"); await frames(4)
	var before: int = w.market.account(1).money; p.godmode = false
	check(u.ring.showing() and not p.input_enabled,"Szene läuft")
	for at in [0.6,1.9,3.4,4.8,6.6,7.4,9.2]:
		await until(func(): return u.ring.time>=at,400)
		if shots:
			RenderingServer.render_loop_enabled = true
			for i in 4: await process_frame
			root.get_texture().get_image().save_png("/tmp/perf/x_szene%.1f.png" % at); RenderingServer.render_loop_enabled = false
	for round in 3:
		check(await until(func(): return not u.bout.is_empty() and u.bout.round==round and w.brawl.mine() and not u.ring.showing(),900),"Runde %d: Faustkampf-Modus" % (round+1)); await frames(20)
		var foe: Node3D = w.brawl.fights[1].foe
		if round==0:
			var e := InputEventAction.new(); e.action = &"reload"; e.pressed = true; p.gear.handle_input(e); await frames(3); check(w.brawl.mine(),"R kommt hier nicht heraus")
			Input.action_press("move_back"); await frames(100); Input.action_release("move_back"); check(p.global_position.distance_to(c+u.RING)<9.0,"man bleibt beim Ring"); await shot("ring",c+u.RING+Vector3(5.4,2.6,5.6),c+u.RING+Vector3(0,0.9,-0.5))
		var blows := 0
		while foe.ko==0 and blows<60:
			p.health = 100; p.teleport_on_foot(foe.global_position+Vector3(0,0.95,1.2)); w.brawl._swing = {}; w.brawl._wait = 0.0; w.brawl.stamina = 1.0; w.brawl.throw([1,0,2,3][blows%4],blows%2,1.2); blows += 1; await frames(20)
		check(blows>=6 and foe.ko==1,"hält %d Schläge aus" % blows)
	await frames(330); check(u.bout.is_empty() and w.market.account(1).money==before+1170,"drei Kämpfe gewonnen, $%d" % (w.market.account(1).money-before))
	# Verlieren
	await stand(u.ring.DOOR+Vector3(0,0,1.1)); u.act(p,"fight"); check(await until(func(): return w.brawl.mine(),900),"noch ein Kampf"); p.health = 4; w.brawl._incoming(p,w.brawl.fights[1].foe,w.brawl.fights[1],1,1) if (w.brawl.fights[1].foe.global_position-p.global_position).slide(Vector3.UP).length()<1.9 else w.brawl._fell()
	check(await until(func(): return u.bout.is_empty() and p.global_position.z-c.z>-23.0 and not u._moving,400) and p.health>0,"verloren: auf den Markt getragen, nicht gestorben"); p.godmode = true; p.health = 100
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
