extends SceneTree
## Eigener Panzer: Innenraum mit Bildschirmen, Zielen durchs Rohr, Schießen, Luke, Autos wegschieben, viel Leben.
var w: Node3D
var p: CharacterBody3D
var fails := 0


func _init() -> void: call_deferred("run")


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	fails += int(not ok)


func frames(n: int) -> void:
	for i in n: await physics_frame


func shot(name: String, from := Vector3.INF, to := Vector3.ZERO) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam: Camera3D
	if from.is_finite():
		cam = Camera3D.new(); root.add_child(cam); cam.look_at_from_position(from,to); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 9: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % name)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); (p.third_person_camera if p.third_person else p.camera).make_current()


func street() -> Dictionary:
	var road: Array = w.population.roads.travel.route(Vector2(-300,40),Vector2(300,40))
	var best := {}
	for i in range(1,road.size()):
		var gap: float = road[i-1].at.distance_to(road[i].at)
		if gap>float(best.get("gap",0.0)): best = {"gap":gap,"a":road[i-1].at,"b":road[i].at}
	return best


func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("PANZER"); w.in_game = true; await frames(40)
	for box in root.find_children("*","Window",true,false): box.hide()
	w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); var fleet: Node3D = w.population.fleet
	var line := street(); print("Straße ",line)
	var way: Vector2 = line.a.direction_to(line.b)
	p.teleport_on_foot(w.population._ground(line.a+way*4.0)+Vector3.UP); p.rotation.y = atan2(-way.x,-way.y); p._view_yaw = p.rotation.y; await frames(20)
	var said: String = fleet.cheat_spawn(1,"tank"); check("gespawnt" in said,"/spawn panzer: "+said)
	var t: Node3D = null
	for car in fleet.get_node("Vehicles").get_children():
		if car.is_in_group("player_tank"): t = car
	if not t: quit(1); return
	await frames(60); check(t._contact_count>=4 and absf(t.global_position.y-w.population._ground(Vector2(t.global_position.x,t.global_position.z)).y)<0.35,"steht auf der Straße")
	p.teleport_on_foot(t.door_position()+t.global_basis.x*-0.8); await frames(5)
	t.request_control(&"enter_car"); await frames(90)
	check(t.driver_id==1 and p._seat_engaged and t.engine_on,"man sitzt drin, Motor läuft")
	p._set_third_person(false); await frames(5)
	check(t._cabin!=null and t._cabin.visible and p.camera.cull_mask==t._cabin.LAYER and p.camera.far<10,"innen nur der Innenraum")
	check(t._cabin._ports.size()==4,"vier Bildschirme"); check(t.shelters(1),"unter Panzerung geschützt")
	await shot("innen_vorn")
	p._car_look_yaw = 1.2; await frames(2); await shot("innen_links"); p._car_look_yaw = -1.2; await frames(2); await shot("innen_rechts"); p._car_look_yaw = PI; await frames(2); await shot("innen_hinten"); p._car_look_yaw = 0.0
	var before: float = t.look; await frames(30); check(is_equal_approx(before,t.look),"Umschauen dreht den Turm nicht")
	# Fahren
	var start := t.global_position
	for i in 200: t._set_controls(Vector3(0,1,0)); await physics_frame
	check(t.global_position.distance_to(start)>15.0,"fährt (%.0f m, %.1f m/s)" % [t.global_position.distance_to(start),t.speed])
	for i in 90: t._set_controls(Vector3(0,0,1)); await physics_frame
	var yaw := t._heading as float
	for i in 60: t._set_controls(Vector3(1,0,0)); await physics_frame
	check(absf(angle_difference(yaw,t._heading))>0.6,"dreht auf der Stelle")
	for i in 60: t._set_controls(Vector3(-1,0,0)); await physics_frame
	# Durchs Rohr
	t.ask(false,true); await frames(4)
	check(t._scoping and p.camera.fov<30.0 and p.camera.cull_mask!=t._cabin.LAYER and not t._cabin.visible,"Zielfernrohr, Innenraum aus")
	check(p.camera.global_position.distance_to(t.sight_transform().origin)<0.1,"Kamera sitzt am Rohr"); await shot("zielen")
	p._car_look_yaw = 0.3; await frames(40); check(t.look>0.2,"Turm folgt dem Blick"); await shot("zielen_gedreht")
	t.shoot(); await frames(2); check(w.ordnance._flying.any(func(s): return s.kind==&"tank" and s.peer==1) and t.load_left>3.0,"Schuss, danach laden"); t.shoot()
	check(w.ordnance._flying.filter(func(s): return s.kind==&"tank").size()==1,"kein zweiter Schuss beim Laden")
	await frames(120); check(p.health==100,"eigener Schuss schadet nicht")
	t.ask(false,false); await frames(4); check(not t._scoping and p.camera.fov>50 and t._cabin.visible,"zurück in den Innenraum")
	p._set_third_person(true); await frames(5); check(not t._cabin.visible and p.camera.cull_mask!=t._cabin.LAYER,"Außenansicht"); p._car_look_yaw = 0.0; await frames(60); await shot("aussen")
	# Auto wegschieben
	var ahead := -t.global_basis.z
	for car in get_nodes_in_group("county_vehicle"):
		if car!=t and car.global_position.distance_to(t.global_position)<16.0 and car.get_parent()==fleet.get_node("Vehicles"): car.free()
	fleet._cheat_serial += 1; var prey: Node3D = fleet._spawn_vehicle({"home":"Cheat_%d" % fleet._cheat_serial,"pose":Transform3D(t.global_basis.rotated(Vector3.UP,0.7),t.global_position+ahead*9.0+Vector3.UP*0.2),"state":{},"cheat_seed":0}); await frames(20)
	var stood := prey.global_position; var boom := false; var pushed := 0.0; var pic := false
	for i in 400:
		t._set_controls(Vector3(0,1,0)); await physics_frame
		if is_instance_valid(prey) and not prey.wrecked: pushed = maxf(pushed,prey.global_position.distance_to(stood))
		if pushed>1.5 and not pic: pic = true; await shot("schieben",t.global_position+t.global_basis.x*8.0+ahead*5.0+Vector3.UP*4.0,t.global_position+ahead*3.0)
		if not is_instance_valid(prey) or prey.wrecked: boom = true; break
	check(pushed>1.0,"schiebt das Auto vor sich her (%.1f m)" % pushed); check(boom,"bis es explodiert"); await frames(4); await shot("zerdrueckt",t.global_position+t.global_basis.x*8.0+ahead*5.0+Vector3.UP*4.0,t.global_position+ahead*3.0)
	var at := t.global_position
	for i in 200: t._set_controls(Vector3(0,1,0)); await physics_frame
	check(t.global_position.distance_to(at)>8.0,"das Wrack hält ihn nicht auf (%.0f m)" % t.global_position.distance_to(at)); check(p.health==100 and t.condition.x>95,"Fahrer und Panzer unversehrt")
	# Leben
	for i in 60: t._set_controls(Vector3(0,0,1)); await physics_frame
	t.receive_bullet_damage(50,[] as Array[int],&"heavy_mg"); check(t.condition.x>95,"Kugeln prallen ab")
	var hits := 0
	while not t.wrecked and hits<30:
		w.ordnance.explode(t.global_position+Vector3.UP*2.0,7.5,0,Vector3.UP,1.0,t); hits += 1; await frames(2)
		if hits==3: check(p.health==100 and t.condition.x<80,"drei Raketen: Panzer beschädigt, Fahrer heil")
	check(hits>=7 and hits<=10,"hält %d Raketentreffer aus" % hits); await frames(120)
	check(p.camera.cull_mask!=(1<<17) and p.camera.far>50.0,"Kamera wieder normal")
	check(w.get_tree().get_nodes_in_group("player_tank").size()>=2,"zwei Panzer auf der Luftwaffenbasis")
	print("tank_drive: ",fails," fehlgeschlagen"); quit(1 if fails else 0)
