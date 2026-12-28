extends SceneTree
## Motorrad und Fahrrad: aufsteigen, fahren, Kurvenlage, Sturz, geparkte in der Stadt.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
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
	p = w.players.get_node("1"); p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	var fleet: Node3D = w.population.fleet
	var parked: Array = fleet._records.keys().filter(func(id): return str(id).begins_with("Zweirad_"))
	check(parked.size()>=40,"%d Zweiräder stehen in der Stadt" % parked.size())
	for model in ["motorbike","bicycle"]:
		var names: PackedStringArray = PackedStringArray(fleet.SPAWN_MODELS.keys()); check(model in names,"/spawn %s" % model)
		p.teleport_on_foot(Vector3(0,0,0)); var edge: Dictionary = w.population.roads.travel.start_edge(Vector2(30,-60)); var way: Vector2 = edge.direction
		p.teleport_on_foot(w.population._ground(edge.at)+Vector3.UP*0.95); p.rotation.y = atan2(-way.x,-way.y); p._view_yaw = p.rotation.y; await frames(20)
		var said: String = fleet.cheat_spawn(1,model); check(said.contains("gespawnt"),said); await frames(40)
		var bike: Node3D = fleet.get_node("Vehicles").get_children().filter(func(c): return c.is_in_group("two_wheeler") and c.name.contains("Cheat"))[-1]
		bike.global_basis = Basis(Vector3.UP,atan2(-way.x,-way.y)); bike._heading = bike.horizontal_heading(); await frames(20)
		var side := bike.global_basis.x; await shot(model+"_steht",bike.global_position+side*1.9-bike.global_basis.z*1.4+Vector3.UP*1.1,bike.global_position+Vector3.UP*0.6)
		p.teleport_on_foot(bike.door_position()); await frames(5); bike.request_control(&"enter_car"); check(await until(func(): return p.car_pose>0.99,3.0),"%s: sitzt auf" % model); await frames(10)
		p._set_third_person(true); await frames(10); side = bike.global_basis.x; await shot(model+"_fahrer",bike.global_position+side*2.3-bike.global_basis.z*1.2+Vector3.UP*1.3,bike.global_position+Vector3.UP*0.95); await shot(model+"_seite",bike.global_position+side*2.9+Vector3.UP*1.1,bike.global_position+Vector3.UP*0.9)
		p._set_third_person(false); await frames(5); p._seat_pitch = -0.35; await frames(3); await shot(model+"_sicht"); p._seat_pitch = 0.0
		var from := bike.global_position; var best := 0.0
		Input.action_press("vehicle_forward"); for i in 170: await physics_frame; best = maxf(best,bike.speed)
		check(best>(16.0 if model=="motorbike" else 7.0) and bike.global_position.distance_to(from)>12.0,"%s fährt (%.0f km/h)" % [model,best*3.6])
		Input.action_press("vehicle_right"); await frames(22); side = bike.global_basis.x; check(absf(bike._roll)>0.1,"legt sich in die Kurve (%.2f)" % bike._roll); await shot(model+"_kurve",bike.global_position-bike.global_basis.z*3.4+side*0.5+Vector3.UP*1.0,bike.global_position+Vector3.UP*0.8); Input.action_release("vehicle_right"); Input.action_release("vehicle_forward")
		if model=="motorbike":
			p.health = 100; bike._damage(12.0,1.0); check(await until(func(): return w.tumble.active(1),1.0) and bike.driver_id==0,"harter Aufprall wirft den Fahrer ab"); check(await until(func(): return not w.tumble.active(1),9.0),"steht wieder auf (%d)" % p.health); await frames(20)
			check(p.car_pose<0.03 and p.model.position.length()<0.6 and not is_instance_valid(p.vehicle),"zu Fuß weiter")
		else:
			Input.action_press("vehicle_brake"); await until(func(): return absf(bike.speed)<0.3,5.0); Input.action_release("vehicle_brake"); bike.request_control(&"exit_car"); check(await until(func(): return p.car_pose<0.03,3.0),"steigt ab"); check(bike.fuel==100.0 and not bike._engine.playing,"kein Tank, kein Motor")
	# geparkt
	var there := 0
	for id in parked.slice(0,14):
		var spot: Dictionary = fleet._records[id]; p.teleport_on_foot(spot.pose.origin+spot.pose.basis.x*3.0+Vector3.UP); there += int(await until(func(): return is_instance_valid(spot.car),2.5))
	check(there>=9,"%d von 14 geparkten Rädern tauchen auf" % there)
	var record: Dictionary = fleet._records[parked.filter(func(id): return is_instance_valid(fleet._records[id].car))[-1]]; p.teleport_on_foot(record.pose.origin+record.pose.basis.x*3.0+Vector3.UP); check(await until(func(): return is_instance_valid(record.car),6.0),"geparktes Rad taucht auf"); await frames(30)
	if is_instance_valid(record.car): await shot("geparkt",record.car.global_position+record.pose.basis.x*-2.6+Vector3.UP*1.4+record.pose.basis.z*1.3,record.car.global_position+Vector3.UP*0.5)
	# Beschuss
	for model in ["motorbike","bicycle"]:
		p.teleport_on_foot(Vector3(3,1.05,14)); await frames(20); fleet.cheat_spawn(1,model); await frames(40); var mine: Node3D = get_nodes_in_group("two_wheeler").filter(func(b): return b.name.contains("Cheat") and not b.wrecked and b.pedal==(model=="bicycle"))[-1]
		p.teleport_on_foot(mine.door_position()); await frames(20); mine.request_control(&"enter_car"); check(await until(func(): return p.car_pose>0.95,5.0),"%s: aufgestiegen" % model)
		check(mine.model_title()==("Fahrrad" if model=="bicycle" else "Motorrad"),mine.model_title()); await shot("status_"+model)
		w.population._spawn_cheat_npc(66,"police",Transform3D(Basis.IDENTITY,mine.global_position+mine.global_basis.x*7.0),100); await frames(8); var cop: Node3D = w.population._cheat_npcs[66]; cop.global_position = mine.global_position+mine.global_basis.x*7.0
		p.godmode = false; p.health = 100; var hits := 0; var whole: float = mine.condition.x
		for i in 14:
			var had: int = p.health; w.field_site.police_shot(cop,p.global_position+Vector3.UP*0.2,p,null,3); await frames(2); hits += int(p.health<had)
		check(hits>=5,"%s: %d von 14 Schüssen treffen den Fahrer" % [model,hits]); p.godmode = true; p.health = 100
		for i in 12:
			if mine.wrecked: break
			w.field_site.police_shot(cop,mine.global_position+Vector3.UP*0.6,p,null,3); await frames(2)
		check(mine.condition.x<whole,"%s nimmt Schaden (%.0f auf %.0f)" % [model,whole,mine.condition.x])
		if not mine.wrecked: mine.receive_bullet_damage(12,[] as Array[int],&"pistol"); await frames(30); check(mine.wrecked or mine.burning,"%s geht kaputt" % model)
		w.population._remove_cheat_npc(66); await until(func(): return not w.tumble.active(1),8.0); if p.car_pose>0.1: mine._set_driver(0); await frames(90)
	print("failures: %d" % failures); quit(failures)
