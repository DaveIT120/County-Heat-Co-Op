extends SceneTree
## Sitzen, Schlafen, Duschen, Baden: gekaufte Möbel, Hausbett, Parkbank.
var failures := 0
var w: Node
var p: CharacterBody3D
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(title: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func look(from: Vector3, at: Vector3) -> void:
	p.teleport_on_foot(from)
	p.rotation.y = atan2(-(at-from).x,-(at-from).z); p._view_yaw = p.rotation.y
	await frames(12)
	p._view_yaw = atan2(-(at-p.global_position).x,-(at-p.global_position).z); p.rotation.y = p._view_yaw
	var eye: Vector3 = p.camera.global_position
	p.camera.rotation.x = atan2(at.y-eye.y,Vector2(at.x-eye.x,at.z-eye.z).length())
	await frames(14)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = not shots
	w._start_solo("Rest"); w.in_game = true; w._show_panel(null)
	await frames(40)
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	p = w.players.get_node("1"); p.godmode = true
	w.population.set_process(false)
	# Plattform hoch über der Stadt mit Möbeln
	var floor := StaticBody3D.new(); var shape := CollisionShape3D.new(); shape.shape = BoxShape3D.new(); shape.shape.size = Vector3(40,1,40); floor.add_child(shape)
	var top := MeshInstance3D.new(); top.mesh = BoxMesh.new(); top.mesh.size = shape.shape.size; top.material_override = StandardMaterial3D.new(); top.material_override.albedo_color = Color("#8d8577"); floor.add_child(top)
	w.add_child(floor); floor.global_position = Vector3(0,299.5,0)
	var site := Node3D.new(); w.add_child(site)
	var at := {}
	var x := -12.0
	for item in ["chair","sofa","stool","single_bed","shower","bath","table"]:
		at[item] = w.furniture._furnish(site,{"id":hash(item),"item":item,"at":Vector3(x,300,0),"yaw":0.0,"built":-99.0})
		x += 4.0
	await frames(3)
	for item in ["chair","sofa","stool"]:
		var seat: Node3D = at[item]
		await look(seat.global_position+Vector3(0.1,0.9,-1.5),seat.global_position+Vector3(0,0.42,-0.05))
		var text: String = w.resting.prompt(p)
		check(text=="Hinsetzen","%s: %s" % [item,text])
		check(w.resting.use(p) and w.resting.busy(1),"sitzt")
		await frames(50)
		await snap("1"+item)
		var hip: float = p.global_position.y-300.0
		check(absf(hip-w.resting.SEATS[item]-0.125)<0.03,"Höhe %.2f" % hip)
		w.resting._stop(1)
		await frames(20)
		check(not w.resting.busy(1) and p.global_position.distance_to(seat.global_position+Vector3(0,0.9,-0.7))<0.8,"steht wieder davor")
	await look(at.table.global_position+Vector3(0,0.9,-1.4),at.table.global_position+Vector3(0,0.7,0))
	check(w.resting.prompt(p)=="","Auf den Tisch setzt man sich nicht")
	# Parkbank ohne besondere Markierung
	var bench: Node3D = null
	for marker in get_nodes_in_group("park_seat"):
		if bench==null or marker.global_position.length()<bench.global_position.length(): bench = marker
	if bench:
		p.teleport_on_foot(bench.global_position+Vector3(0,3,3)); await frames(90)
		var front := Vector3.ZERO
		for side in [1.0,-1.0]:
			var spot: Vector3 = bench.global_position+bench.global_basis.z*side*1.25
			await look(spot+Vector3.UP*0.95,bench.global_position+Vector3.UP*0.50)
			if w.resting.prompt(p)=="Hinsetzen": front = spot; break
		check(front!=Vector3.ZERO,"Parkbank: Hinsetzen")
	# Schlafen
	await look(at.single_bed.global_position+Vector3(1.2,0.9,0.2),at.single_bed.global_position+Vector3(0,0.5,0.1))
	check(w.resting.prompt(p)=="Schlafen","Bett: %s" % w.resting.prompt(p))
	w.resting.use(p)
	check(w.sleep_picker.visible,"Stundenwahl offen")
	w.resting._hours.value = 6
	await snap("4wahl")
	var before: float = w.clock.minutes
	p.health = 40
	w.resting._lie_down()
	check(w.resting.busy(1) and w.resting.active[1].hours==6,"6 Stunden")
	for i in 110: await process_frame
	await snap("5schlaf")
	while w.resting.busy(1): await process_frame
	await frames(5)
	check(absf(w.clock.minutes-before-360.0)<25.0,"Uhr %.0f Minuten weiter" % (w.clock.minutes-before))
	check(p.health==100,"ausgeschlafen")
	# Duschen mit Blut
	for item in ["shower","bath"]:
		p.model.stain(0.6)
		check(w.resting._blood_of(p.model)>0.3,"blutig")
		var spot: Vector3 = at[item].global_position
		await look(spot+(Vector3(0,0.9,-1.6) if item=="shower" else Vector3(-1.3,0.9,0)),spot+Vector3(0,0.5,0))
		check(w.resting.prompt(p)==("Duschen" if item=="shower" else "Baden"),"%s" % w.resting.prompt(p))
		w.resting.use(p)
		for i in 100: await process_frame
		await snap("6ausziehen"+item)
		for i in 90: await process_frame
		check(not w.resting.active[1].body._dressed.is_empty(),"nur noch Boxershorts")
		await snap("7nass"+item)
		for i in 420: await process_frame
		await snap("8sauber"+item)
		while w.resting.busy(1): await process_frame
		await frames(5)
		check(w.resting._blood_of(p.model)<0.01 and p.model.visible==p.third_person,"sauber und angezogen")
	print("failures: ",failures)
	quit(failures)
