extends SceneTree
## Tasten, Lehnen (Q/E, ALT), Ducken und Hinlegen (Strg), Treffer im Liegen und hinter der Ecke, Polizei in Deckung,
## Hinrichtungen am Boden.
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
func hold(action: StringName, on := true) -> void:
	if on: Input.action_press(action)
	else: Input.action_release(action)
func own(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func look(title: String, side := 1.0) -> void:
	if not shots: return
	p._set_third_person(true); p.model.visible = true
	var way := -p.global_basis.z; var right := p.global_basis.x
	await frames(1); p.model.visible = true
	await shot(title,p.global_position+way*2.6+right*side*1.3+Vector3.UP*0.5,p.global_position+Vector3.DOWN*0.25)
	p._set_third_person(false)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(21)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	const Keys := preload("res://keybindings.gd")
	check(Keys.display_name(&"interact")=="F" and Keys.display_name(&"vehicle_brake")=="Space" and Keys.display_name(&"lean_left")=="Q" and Keys.display_name(&"lean_right")=="E","neue Tasten: F benutzen, Leertaste driften, Q/E lehnen")
	check(Keys.conflict_for(&"interact",InputMap.action_get_events(&"interact")[0])==&"" and Keys.conflict_for(&"inspect_weapon",InputMap.action_get_events(&"inspect_weapon")[0])==&"" and Keys.conflict_for(&"lean_right",InputMap.action_get_events(&"lean_right")[0])==&"" and Keys.conflict_for(&"toggle_flashlight",InputMap.action_get_events(&"toggle_flashlight")[0])==&"","keine Taste doppelt")
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var at: Vector3 = w.population._ground(f.point)
	p.teleport_on_foot(at+Vector3.UP*0.95); await frames(20)
	var eye: Vector3 = p.camera.global_position
	await look("stand")
	hold(&"lean_right"); await frames(30)
	var near: Vector3 = p.global_basis.inverse()*(p.camera.global_position-eye)
	check(p.tilt==1.0 and near.x>0.28 and near.x<0.4,"E lehnt nach rechts (%.2f m)" % near.x); await look("lean"); await own("lean_ego")
	hold(&"lean_far"); await frames(30)
	var far: Vector3 = p.global_basis.inverse()*(p.camera.global_position-eye)
	check(far.x>0.6 and far.y<near.y-0.05,"ALT lehnt weiter und tiefer (%.2f m)" % far.x); await look("lean_far")
	hold(&"lean_right",false); hold(&"lean_left"); await frames(70)
	check((p.global_basis.inverse()*(p.camera.global_position-eye)).x<-0.6,"Q lehnt nach links"); await look("lean_left",-1.0)
	hold(&"lean_left",false); hold(&"lean_far",false); await frames(30)
	check(p.tilt==0.0 and p.camera.rotation.z==0.0,"wieder gerade")
	# Strg antippen: ducken
	hold(&"fly_down"); await frames(4); hold(&"fly_down",false); await frames(20)
	check(p._crouched and p.prone==0.0,"Strg antippen duckt")
	hold(&"lean_right"); hold(&"lean_far"); hold(&"fly_down"); await frames(40)
	check(p.prone==0.0 and p.tilt>1.9 and p.camera.global_position.y<eye.y-0.5,"Strg+Alt+E: geduckt weit hinauslehnen"); await look("crouch_lean")
	hold(&"lean_right",false); hold(&"lean_far",false); hold(&"fly_down",false); await frames(30)
	hold(&"fly_down"); await frames(50)
	check(p.prone==1.0 and p.camera.global_position.y<eye.y-1.1,"Strg halten: hinlegen"); await look("prone"); await own("prone_ego")
	var yaw: float = p.rotation.y; var from: Vector3 = p.global_position
	
	for i in 20: p._look(Vector2(-60,0))
	hold(&"move_forward"); await frames(60); hold(&"move_forward",false)
	check(absf(angle_difference(p.rotation.y,yaw))<0.001 and absf(angle_difference(yaw,p._view_yaw)-PI/2)<0.01,"Körper dreht nicht, Blick nur bis 90 Grad")
	var gone: Vector3 = (p.global_position-from).slide(Vector3.UP)
	check(gone.length()>0.5 and gone.length()<1.6 and gone.normalized().dot(-p.global_basis.z)>0.95,"kriecht nach vorn (%.2f m)" % gone.length()); await look("prone_side")
	hold(&"fly_down",false); await frames(30)
	check(p.prone==0.0 and p._crouched,"loslassen: wieder in der Hocke")
	hold(&"fly_down"); await frames(4); hold(&"fly_down",false); await frames(30)
	check(not p._crouched,"noch einmal antippen: aufstehen")
	# Kugeln von vorn: im Liegen treffen viel weniger
	var cop: Node3D = w.street_cops.officer(-1,at+Vector3(0,0,9)).actor if w.street_cops.has_method("officer") else null
	cop.global_position = at+Vector3(0,0,14); cop.set_meta("stationary",true); w.extras.set_physics_process(false)
	var own_rid: Array[RID] = [cop.get_rid()]
	var rate := func(low: bool) -> int:
		p._reset_posture(); p.rotation.y = PI; p._prone_heading = PI; p.prone = float(low); p._prone_held = low
		var hits := 0
		for i in 400:
			var goal: Vector3 = p.body_line()[0] if low else p.collider.global_position
			var gun: Vector3 = cop.gun_point(); var spread := 0.16+gun.distance_to(goal)*0.034
			var end: Vector3 = gun+gun.direction_to(goal+Vector3(randf_range(-spread,spread),randf_range(-spread,spread),0))*46.0
			var wall: Dictionary = w.field_site._shot_ray(gun,end,own_rid)
			hits += int(w.field_site._player_bullet_impact(p,gun,wall.get("position",end)).is_finite())
		return hits
	p.global_position = at+Vector3.UP*0.95
	var tall: int = rate.call(false); var flat: int = rate.call(true); p._reset_posture()
	check(flat*2<tall and flat>0,"liegend treffen sie viel seltener (%d statt %d von 400)" % [flat,tall])
	# Deckung: Wand, hinter der ein Polizist sich hinauslehnt
	var wall := StaticBody3D.new(); var box := CollisionShape3D.new(); box.shape = BoxShape3D.new(); box.shape.size = Vector3(2.4,2.6,0.3); wall.add_child(box); w.add_child(wall)
	var mesh := MeshInstance3D.new(); mesh.mesh = BoxMesh.new(); mesh.mesh.size = box.shape.size; wall.add_child(mesh)
	wall.global_position = at+Vector3(0,1.3,10.6); await frames(3)
	p.global_position = at+Vector3.UP*0.95; await frames(2)
	cop.global_position = at+Vector3(1.6,0,11.6)
	var seen: Vector3 = p.collider.global_position; var post := {}
	for i in 40:
		post = w.cover.find(cop.global_position,seen,cop.get_rid())
		if not post.is_empty(): break
	check(not post.is_empty() and post.kind=="peek","Polizist findet eine Ecke")
	if not post.is_empty():
		var full: Dictionary = post.duplicate(); full.until = w.clock.seconds()+30.0; full.seen = seen
		w.cover._set_post(w.population.get_path_to(cop),full)
		cop.global_position = post.at; cop.rotation.y = 0.0
		var out := 0; var inside := 0; var clear_out := 0; var clear_in := 0
		for i in 420:
			w.cover.tend(cop,p,Vector3.INF if i%2 else seen,w.clock.seconds())
			cop.armed = true; cop.response_look = seen; cop.pose(1.0/60.0,Vector3.ZERO,"Im Einsatz",false); await physics_frame
			var sight: bool = w.population._suspect_sight(cop,p).is_finite()
			if absf(cop.peek)>=absf(post.side)-0.01: out += 1; clear_out += int(sight)
			elif cop.peek==0.0: inside += 1; clear_in += int(sight)
			if i==80: await shot("cop_peek",at+Vector3(-1.5,1.7,7.2),cop.global_position+Vector3.UP)
		check(out>120 and inside>60,"lehnt sich hinaus und geht wieder in Deckung (%d / %d)" % [out,inside])
		check(clear_out>out*0.9 and clear_in<inside*0.1,"sieht nur hinausgelehnt etwas (%d%% / %d%%)" % [clear_out*100/maxi(1,out),clear_in*100/maxi(1,inside)])
		w.cover.leave(cop)
	wall.queue_free()
	cop.global_position = at+Vector3(0,0,8)
	for i in 60: cop.low_goal = 1.0; cop.armed = true; cop.response_look = p.global_position; cop.pose(1.0/60.0,Vector3.ZERO,"Im Einsatz",false); await physics_frame
	check(cop.low==1.0 and cop.gun_point().y<at.y+0.6,"Polizist legt sich hin"); await shot("cop_low",cop.global_position+Vector3(1.8,1.1,-2.8),cop.global_position+Vector3.UP*0.2)
	w.extras.set_physics_process(true)
	# Hinrichtungen am Boden: Schuss und Tritte
	for armed in [true,false]:
		var man: Dictionary = w.extras.spawn(&"neighbor",at+Vector3(3,0,0),0.0,{"title":"Test","seed":3},{"phase":"calm","pause":0.0,"goal":at,"side":1.0,"next":0.0})
		man.actor.receive_strike(10,p.global_position,1,0.0); await frames(40)
		p.teleport_on_foot(man.actor.global_position+Vector3(1.0,0.95,0)); p._view_yaw = PI/2; p.rotation.y = PI/2; await frames(20)
		if armed:
			p.gear.pick_up_weapon(&"pistol") if p.gear.has_method("pick_up_weapon") else null
		check(w.execution.target(p)==man.actor,"Hinrichtung am Boden wird angeboten")
		var style: int = w.execution.FINISH if armed else w.execution.STOMP
		w.execution._start(1,w.population.get_path_to(man.actor),style,w.clock.seconds(),&"pistol",false)
		var kill: float = w.execution.STYLES[style][1]
		var body: Node3D = man.actor; var spot: Vector3 = body.global_position
		await frames(int((kill-0.18 if armed else 0.50)*60))
		check(body.ko==1 and body.health>0,"liegt noch, bis der letzte %s kommt" % ("Schuss" if armed else "Tritt"))
		await own("floor_ego_%d" % style)
		p.model.visible = true; await shot("floor_%d" % style,spot+Vector3(0.7,1.4,2.7),spot+Vector3(0.4,0.6,0)); p.model.visible = false
		await frames(150)
		check(not is_instance_valid(body) or body.health<=0,"tot durch %s" % ("Schuss" if armed else "Tritte"))
		await frames(60)
	print("failures: %d" % failures); quit(1 if failures else 0)
