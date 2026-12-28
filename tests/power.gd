extends SceneTree
## Lampen und Schalter in den Häusern, Lampen abschießen, Sicherungskasten, Elektriker, Suchtrupp, eigene Lampen.
var failures := 0
var w: Node
var p: CharacterBody3D
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.global_position = from; cam.look_at(at); cam.make_current()
		for i in 60: await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p.camera.make_current()
func look(at: Vector3) -> void:
	p._view_yaw = atan2(-(at-p.global_position).x,-(at-p.global_position).z); p.rotation.y = p._view_yaw
	var eye: Vector3 = p.camera.global_position
	p.camera.rotation.x = atan2(at.y-eye.y,Vector2(at.x-eye.x,at.z-eye.z).length())
	await frames(12)
func someone() -> Node3D:
	for other in get_nodes_in_group("county_actor"):
		if other.get("heard_until")!=null and other.health>0 and not other.uniform and other.get_parent()==w.population and not other.has_meta("cashier") and not is_instance_valid(other.seated_car): return other
	return null
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	seed(4)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = not shots
	w._start_solo("Power"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("night")
	await frames(60)
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	p = w.players.get_node("1"); p.godmode = true
	var site: Node3D = null
	for house in w.city.get_children():
		if house.get("footprint") is Vector2 and w.lighting.has_rooms(house) and house.uses_generated_rooms() and house.get_meta("kind","") in ["house","villa","terrace"]:
			site = house; break
	print("Haus ",site.name," ",site.get_meta("kind"))
	p.teleport_on_foot(site.to_global(Vector3(0,1.0,site.footprint.y*0.5-1.6)))
	await frames(150)
	w.clock.set_period("night")
	await frames(60)
	check(w.lighting.house_at(p.global_position)==site,"Im Haus")
	var power: Node = w.power
	for i in 40: await process_frame
	var rooms: Array = w.lighting._floor_rooms(site,site.floor_for(p.global_position))
	check(power._switches.size()>=rooms.size()-1,"%d Zimmer, %d Schalter an der Wand" % [rooms.size(),power._switches.size()])
	var plate: Dictionary = power._switches[0]
	var stand: Vector3 = plate.at-power._plates.multimesh.get_instance_transform(0).basis.z*0.9
	p.teleport_on_foot(Vector3(stand.x,site.global_position.y+1.0,stand.z)); await frames(20)
	await look(plate.at)
	var text: String = power.prompt(p)
	check(text in ["Licht an","Licht aus"],"Schalter: %s" % text)
	var room: Dictionary = rooms.filter(func(r): return r.stable==plate.key)[0]
	var before: bool = room.lit
	await snap("1schalter")
	check(power.use(p),"E schaltet")
	await frames(3); for i in 30: await process_frame
	var find := func(): return w.lighting._floor_rooms(site,site.floor_for(p.global_position)).filter(func(r): return r.stable==plate.key)[0]
	check(find.call().lit!=before,"Zimmer ist jetzt %s" % ("hell" if not before else "dunkel"))
	await frames(12)
	if not find.call().lit:
		power._aim = {}; power._aim_wait = 0.0; power.prompt(p); power.use(p)
	check(find.call().lit,"wieder hell")
	for i in 30: await process_frame
	await snap("2hell")
	var lamp: Vector3 = site.to_global(power.lamp_at(site,site.floor_for(p.global_position),room))
	power.shot(p.camera.global_position,lamp+Vector3.UP*0.1)
	check(not find.call().lit and w.lighting.dark_at(lamp-Vector3.UP),"Lampe abgeschossen, Zimmer dunkel")
	for i in 40: await process_frame
	await snap("3dunkel")
	# Sicherungskasten
	var pose: Transform3D = power.box_pose(site)
	check(pose.origin.is_finite(),"Kasten hängt außen")
	var out: Vector3 = pose.origin-pose.basis.z*1.2
	p.teleport_on_foot(Vector3(out.x,w.population._ground(Vector2(out.x,out.z)).y+1.0,out.z)); await frames(30)
	await look(pose.origin)
	power._aim_wait = 0.0
	check(power.prompt(p).begins_with("Sicherungskasten"),"Außen: %s" % power.prompt(p))
	for i in 80: await process_frame
	await snap("4kasten",pose.origin-pose.basis.z*2.6+pose.basis.x*0.8+Vector3.UP*0.5,pose.origin)
	power.use(p)
	check(is_instance_valid(power._game) and not p.input_enabled,"Minispiel offen")
	await snap("5minispiel")
	power._game.finished.emit(true)
	await frames(3)
	check(power.out.has(String(site.name)) and p.input_enabled,"Strom weg")
	check(range(site.storeys+1).all(func(level): return w.lighting._floor_rooms(site,level).all(func(r): return not r.lit)),"Ganzes Haus dunkel")
	# Bewohner probiert den Schalter und ruft an
	var job: Dictionary = power._jobs[String(site.name)]
	var actor: Node3D = someone()
	actor.global_position = site.to_global(Vector3(0,0.2,0)); actor.show()
	var waited := 0
	while job.phase=="dark" and waited<3000:
		if waited%60==0 and is_instance_valid(actor) and w.lighting.house_at(actor.global_position+Vector3.UP)!=site: actor.global_position = site.to_global(Vector3(0,0.2,0))
		await physics_frame; waited += 1
	check(job.phase=="coming","Bewohner hat nach %.0f s den Elektriker gerufen" % (waited/60.0))
	var unit := {}
	waited = 0
	while unit.is_empty() and waited<1500:
		await physics_frame; waited += 1
		for data in w.population._dispatches:
			if data.role=="electrician": unit = data
	check(not unit.is_empty() and unit.car.civilian_style=="van","Weißer Van unterwegs")
	check(not unit.crew[0].uniform and str(unit.crew[0].profile.merchant)=="egon","Egon Kurzschluss am Steuer")
	waited = 0
	while unit.arrival<0.0 and waited<10000:
		await physics_frame; waited += 1
	check(unit.arrival>=0.0,"angekommen nach %.0f s" % (waited/60.0))
	waited = 0
	while not unit.has("work") and waited<3000:
		await physics_frame; waited += 1
	check(unit.has("work"),"am Kasten nach %.0f s" % (waited/60.0))
	await frames(30)
	await snap("6reparatur",pose.origin-pose.basis.z*3.0+pose.basis.x*2.2+Vector3.UP*0.6,pose.origin)
	waited = 0
	while power.out.has(String(site.name)) and waited<4500:
		await physics_frame; waited += 1
	check(not power.out.has(String(site.name)),"Strom wieder da, insgesamt %.0f s" % (w.clock.seconds()-job.start))
	waited = 0
	while unit in w.population._dispatches and waited<10000:
		await physics_frame; waited += 1
		if waited==1500: p.teleport_on_foot(p.global_position+Vector3(300,60,0))
	check(not unit in w.population._dispatches,"und wieder weggefahren")
	# Zweiter Ausfall: Elektriker verschwindet, Polizei kommt
	p.teleport_on_foot(Vector3(out.x,w.population._ground(Vector2(out.x,out.z)).y+1.0,out.z)); await frames(20)
	power._cut(1,String(site.name))
	job = power._jobs[String(site.name)]
	job.phase = "missing"; job.since = w.clock.seconds()-59.0; job.van = pose.origin
	actor = someone(); actor.global_position = site.to_global(Vector3(0,0.2,0)); actor.show()
	waited = 0
	while job.phase!="police" and waited<2400:
		if waited%60==0 and is_instance_valid(actor) and not job.has("checker"): actor.global_position = site.to_global(Vector3(0,0.2,0))
		await physics_frame; waited += 1
	check(job.phase=="police","Jemand findet den leeren Van und ruft die Polizei")
	for i in 30: await process_frame
	check(power._notice.visible,"„Polizei ermittelt“ bei 0 Sternen")
	var squad := []
	waited = 0
	while squad.is_empty() and waited<10000:
		await physics_frame; waited += 1
		squad = w.population._dispatches.filter(func(d): return d.has("probe") and d.arrival>=0.0)
	check(not squad.is_empty(),"Streife am Haus")
	p.teleport_on_foot(site.to_global(Vector3(0,1.0,site.footprint.y*0.5-1.6)))
	waited = 0
	while w.crime.wanted(1)==0 and waited<3600:
		await physics_frame; waited += 1
	check(w.crime.wanted(1)>0,"Wer drinnen erwischt wird, wird gesucht (%.0f s)" % (waited/60.0))
	job.since = w.clock.seconds()-121.0; power._tick_job(String(site.name),job)
	check(job.phase=="coming","Danach kommt ein neuer Elektriker")
	# Eigene Lampe braucht Schalter
	var rect: Rect2 = room.rect
	var here := Vector3(rect.get_center().x,0.1,rect.get_center().y)
	power.out.clear(); power._jobs.clear(); power._touch(String(site.name))
	w.property_owners[String(site.name)] = {"id":"probe","furniture":[{"item":"floor_lamp","at":site.to_global(here),"yaw":0.0,"built":0.0,"id":77}]}
	check(not w.lighting.room_at(site,site.to_global(here)).lit,"Eigene Lampe ohne Schalter bleibt aus")
	check(power.missing_switch(site,site.to_global(here)),"Hinweis: Schalter fehlt")
	w.property_owners[String(site.name)].furniture.append({"item":"light_switch","at":site.to_global(Vector3(rect.position.x+0.05,1.1,here.z)),"yaw":0.0,"built":0.0,"id":78})
	check(w.lighting.room_at(site,site.to_global(here)).lit,"Mit Schalter brennt sie")
	power._set_room(String(site.name),"own/78",0,p.global_position)
	check(not w.lighting.room_at(site,site.to_global(here)).lit,"und lässt sich ausschalten")
	print("failures: ",failures)
	quit(failures)
