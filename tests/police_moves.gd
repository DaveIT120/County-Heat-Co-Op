extends SceneTree
## PIT-Manöver, Nagelsperre und FBI-Sperre.
var failures := 0
var w: Node
var p: CharacterBody3D
var car: Node3D
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(title: String, at: Vector3, from: Vector3) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam := Camera3D.new(); w.add_child(cam); cam.global_position = from; cam.look_at(at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free()
func drive(control: Vector3) -> void:
	car._control_age = 0.0; car._controls = control
func put(pose: Transform3D, speed := 0.0) -> void:
	w.traffic_stops._place_car(w.get_path_to(car),pose)
	car.speed = speed
func road() -> Transform3D:
	var travel = w.population.roads.travel
	for k in 200:
		var seg: Dictionary = travel.street_segments[(k*53+7)%travel.street_segments.size()]
		var a: Vector2 = travel.graph.get_point_position(seg.a); var b: Vector2 = travel.graph.get_point_position(seg.b)
		if not w.population.roads.CITY_BOUNDS.has_point(a) or a.distance_to(b)<60.0: continue
		var way := a.direction_to(b)
		var at: Vector2 = a.lerp(b,0.25)+travel.right(way)*2.65
		var pose := Transform3D(Basis.looking_at(Vector3(way.x,0,way.y),Vector3.UP),w.population._ground(at)+Vector3.UP*0.2)
		put(pose)
		car.speed = 15.0
		var ride: Dictionary = w.police_moves._road_ahead(car)
		if not ride.is_empty() and float(ride.length[-1])-ride.gone>190.0: return pose
	return Transform3D.IDENTITY
func clear_posts() -> void:
	for id in w.police_moves.posts.keys(): w.police_moves._tell_state(id,"gone")
	for unit in w.population._dispatches.duplicate():
		w.population._free_unit(unit); w.population._dispatches.erase(unit)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	seed(9)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = not shots
	w._start_solo("Moves"); w.in_game = true; w._show_panel(null)
	await frames(40)
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	p = w.players.get_node("1"); p.godmode = true
	car = w.field_site.car
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.3); await frames(4)
	car.take_driver_seat(1); car.engine_on = true
	await frames(110)
	p.set_physics_process(false); p.car_pose = 1.0
	w.crime.set_process(false); w.crime.set_physics_process(false)
	w.crime._state(1).stars = 3
	check(w.crime.wanted(1)==3,"3 Sterne")
	# Nagelsperre
	w.police_moves.set_physics_process(false)
	var pose := road(); put(pose,0.0); car.speed = 12.0
	check(w.police_moves.plan(1,car,&"spikes"),"Nagelsperre vor dem Wagen geplant")
	var id: int = w.police_moves.posts.keys()[0]
	var post: Dictionary = w.police_moves.posts[id]
	await frames(20)
	var unit: Dictionary = w.population._dispatches.filter(func(u): return u.has("post"))[0]
	check(unit.crew.size()==2 and unit.crew.all(func(o): return o.global_position.distance_to(post.at)<13.0 and not is_instance_valid(o.seated_car)),"Zwei Beamte warten daneben")
	check(post.at.distance_to(car.global_position)>90.0,"Weit genug voraus (%d m)" % roundi(post.at.distance_to(car.global_position)))
	await snap("1nagelband",post.at+Vector3.UP*0.5,post.at-post.way*8.0+Vector3.UP*3.2+post.way.cross(Vector3.UP)*2.0)
	# Bei Fahrt ohne Berührung: gleich dahinter setzen
	w.police_moves.set_physics_process(true); w.police_moves._tick = 9999.0
	var facing := Basis.looking_at(post.way,Vector3.UP)
	put(Transform3D(facing,post.at-post.way*34.0+Vector3.UP*0.2)); car.speed = 14.0
	check(not post.node.visible and unit.car.response_model=="undercover" and unit.car.emergency=="police","Band versteckt hinter einer Zivilstreife")
	var rolled_at := 0.0
	for i in 190:
		drive(Vector3(0,1,0)); await physics_frame
		if rolled_at==0.0 and post.rolled:
			rolled_at = (post.at-car.global_position).dot(post.way)
			if shots:
				for k in 14: await physics_frame
				await snap("1bausgerollt",post.at+Vector3.UP*0.4,post.at-post.way*9.0+Vector3.UP*3.0-post.way.cross(Vector3.UP)*2.0)
	check(rolled_at>6.0 and rolled_at<28.0,"Es rollt erst %.0f m vor dem Wagen aus" % rolled_at)
	for i in 20: await process_frame
	check(p.hud._car_status._warning.text.contains("Reifen"),"Warnung: %s" % p.hud._car_status._warning.text)
	if shots:
		p.hud._car_status._warn_left = 1.0
		car.condition = Vector4(55,20,80,70)
		RenderingServer.render_loop_enabled = true
		for i in 30: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/x_1czustand.png"); RenderingServer.render_loop_enabled = false
		car.condition = Vector4.ONE*100.0
	check(car.wheel_entities.all(func(wheel): return wheel.health<=0.0),"Alle vier Reifen platt")
	check(not w.police_moves.posts.has(id) or w.police_moves.posts[id].state=="collect","Danach packen sie ein")
	var waited := 0
	while w.police_moves.posts.has(id) and waited<900:
		drive(Vector3(0,0,1)); await physics_frame; waited += 1
	check(not w.police_moves.posts.has(id),"Band ist eingerollt (%.1f s)" % (waited/60.0))
	put(Transform3D(facing,post.at+post.way*70.0+Vector3.UP*0.2))
	w.crime.spot(1,p.global_position)
	waited = 0
	while not (unit.arrival<0.0) and waited<900:
		if waited%30==0: w.crime.spot(1,car.global_position)
		await physics_frame; waited += 1
	check(unit.arrival<0.0,"Beide sitzen wieder im Wagen und fahren hinterher (%.1f s)" % (waited/60.0))
	clear_posts()
	# FBI
	for wheel in car.wheel_entities: wheel.set_health(100.0)
	car.condition = Vector4.ONE*100.0
	w.crime._state(1).stars = 4
	pose = road(); put(pose); car.speed = 12.0
	w.police_moves.set_physics_process(false)
	check(w.police_moves.plan(1,car,&"fbi"),"FBI-Sperre geplant")
	await frames(20)
	id = w.police_moves.posts.keys()[0]; post = w.police_moves.posts[id]
	var units: Array = w.population._dispatches.filter(func(u): return u.has("post"))
	check(units.size()==2 and units.all(func(u): return u.car.response_model=="fbi"),"Zwei schwarze FBI-Wagen quer")
	check(units.all(func(u): return u.crew.all(func(o): return o.response_uniform=="fbi")),"Vier Agenten")
	await snap("2fbi",post.at+Vector3.UP*0.8,post.at-post.way*13.0+Vector3.UP*3.4+post.way.cross(Vector3.UP)*4.0)
	await snap("3agent",units[0].crew[0].global_position+Vector3.UP*1.2,units[0].crew[0].global_position+Vector3.UP*1.8+post.way*2.6+post.way.cross(Vector3.UP)*1.2)
	w.police_moves.set_physics_process(true)
	put(Transform3D(Basis.looking_at(post.way,Vector3.UP),post.at+post.way*30.0+Vector3.UP*0.2)); car.speed = 12.0
	await frames(6)
	check(not w.police_moves.posts.has(id),"Vorbei: Sperre löst sich auf")
	clear_posts()
	pose = road(); put(pose); car.speed = 12.0
	w.police_moves.set_physics_process(false)
	w.police_moves.plan(1,car,&"police"); await frames(20)
	post = w.police_moves.posts.values()[0]
	check(w.population._dispatches.filter(func(u): return u.has("post") and u.role=="police").size()==2 and not post.has("node"),"Polizeisperre: zwei Streifen quer, keine Kegel")
	await snap("3bpolizei",post.at+Vector3.UP*0.8,post.at-post.way*13.0+Vector3.UP*3.4+post.way.cross(Vector3.UP)*4.0)
	clear_posts()
	# PIT
	var floor := StaticBody3D.new(); var shape := CollisionShape3D.new(); shape.shape = BoxShape3D.new(); shape.shape.size = Vector3(600,1,600); floor.add_child(shape); w.add_child(floor)
	floor.global_position = Vector3(0,-0.4,0)
	pose = road(); put(pose)
	var way := -pose.basis.z
	w.population._dispatch_sequence += 1
	w.population.dispatch(w.population._dispatch_sequence,pose.translated_local(Vector3(0.6,0,9.0)),car.global_position,"police",1,NodePath(),2,{})
	unit = w.population._dispatches.back()
	unit.chasing = true; unit.car.speed = 16.0; car.speed = 14.0
	var heading: float = car._heading; var seen := false; var turned := 0.0
	for i in 260:
		if car.pit_spin==0.0 and not seen: car.speed = maxf(car.speed,13.0)
		drive(Vector3(0,0.6,0)); await physics_frame
		seen = seen or unit.has("pit") or car.pit_spin!=0.0
		turned = maxf(turned,absf(angle_difference(heading,car._heading)))
		if car.pit_spin!=0.0 and shots:
			await snap("4pit",car.global_position,car.global_position+Vector3(7,6,7)); shots = false
	check(seen,"Streife setzt zum PIT an")
	check(turned>1.0,"Der Wagen dreht sich weg (%.2f rad)" % turned)
	print("failures: ",failures)
	quit(failures)
