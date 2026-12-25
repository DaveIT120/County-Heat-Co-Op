extends SceneTree
## Bar löscht die Fahndung, Suchkreis des Polizeihubschraubers, Flucht vor lauten Schüssen,
## Schalldämpfer, Außenansicht im Auto.
var failures := 0
var w: Node3D
var player: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(count: int) -> void:
	for f in count: await physics_frame
func shoot(suppressed: bool, weapon := &"pistol") -> void:
	w.field_site._last_shot.clear()
	w.field_site._resolve_shot(1,player.global_position+Vector3.UP*0.6,Vector3.UP,weapon,0.0,suppressed)
func civilian(at: Vector3, model := "civilian") -> Node3D:
	w.population._cheat_npc_serial += 1
	var serial: int = w.population._cheat_npc_serial
	w.population._spawn_cheat_npc(serial,model,Transform3D(Basis.IDENTITY,at),100)
	return w.population._cheat_npcs[serial]
func stars(count: int) -> void:
	w.crime.put_on_mask(1)
	w.crime._confirm(1,player.global_position,count)
	w.crime._state(1).stars = count
func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	await frames(90)
	player = w.players.get_node("1")
	player.godmode = true
	var start := player.global_position

	# Zivilisten: leiser Schuss egal, lauter Schuss treibt sie weg.
	w.crime.put_on_mask(1)
	var near := civilian(start+Vector3(6,-0.85,0))
	var far := civilian(start+Vector3(0,-0.85,9))
	var armed := civilian(start+Vector3(-7,-0.85,3),"armed_civilian")
	await frames(20)
	var at_near := near.global_position
	shoot(true)
	await frames(60)
	check(near.panic_until<0.0 and near.heard_until<0.0 and far.heard_until<0.0 and near.global_position.distance_to(at_near)<0.6,"Schalldämpfer: niemand hört den Schuss")
	var gap := [near.global_position.distance_to(start),far.global_position.distance_to(start)]
	shoot(false)
	check(near.panic_until>0.0 and far.panic_until>0.0,"lauter Schuss: beide Zivilisten geraten in Panik")
	check(armed.panic_until<0.0,"bewaffneter Zivilist läuft nicht weg")
	await frames(300)
	print("  Abstand vorher ",gap," nachher ",[near.global_position.distance_to(player.global_position),far.global_position.distance_to(player.global_position)])
	check(near.global_position.distance_to(player.global_position)>gap[0]+8.0 and far.global_position.distance_to(player.global_position)>gap[1]+8.0,"nach 5 s sind sie deutlich weiter weg")
	check(w.crime.wanted(1)==0,"auf der Flucht ruft noch niemand die Polizei")
	await frames(460)
	check(near.panic_until<0.0 and (near.call_progress>=0.0 or w.crime.wanted(1)>0),"danach ruft ein Augenzeuge die Polizei")
	for i in 40:
		if w.crime.wanted(1)>0: break
		await frames(10)
	check(w.crime.wanted(1)==1,"ein Stern nach dem Notruf")

	# Hubschrauber und Kreis.
	stars(3)
	await frames(30)
	var pilot: Node3D = w.population._air_units.get(1)
	check(pilot!=null,"3 Sterne: Hubschrauber kommt")
	player.set_physics_process(false)
	var open_at := Vector3(start.x,start.y,start.z)
	player.global_position = open_at
	pilot.global_position = open_at+Vector3(30,55,0)
	pilot.aim = open_at
	await physics_frame
	check(pilot.sees(player),"im Kreis unter freiem Himmel: gesehen")
	pilot.aim = open_at+Vector3(9,0,0)
	check(not pilot.sees(player),"neben dem Kreis: nicht gesehen")
	pilot.aim = open_at
	var flat: PackedVector3Array = pilot.footprint(player)
	var spread := 0.0
	for point in flat:
		if point.is_finite(): spread = maxf(spread,Vector2(point.x-open_at.x,point.z-open_at.z).length())
	check(spread>5.5 and spread<9.5,"Kreis liegt mit %.1f m Radius um den Spieler" % spread)
	# Unter jeder Brücke: Strahlen enden auf der Fahrbahn.
	var decks: Array = w.get_node("Landscape").roads._decks
	var under := 0
	var above := 0
	for deck in decks:
		var middle: Vector2 = deck.rect.get_center()
		var top := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(middle.x,90,middle.y),Vector3(middle.x,-5,middle.y),1))
		if top.is_empty(): continue
		var below := Vector3(middle.x,top.position.y-2.2,middle.y)
		player.global_position = below
		pilot.global_position = below+Vector3(8,60,0)
		pilot.aim = below
		await physics_frame
		if not pilot.sees(player): under += 1
		var center: Vector3 = pilot.footprint(player)[0]
		if center.is_finite() and center.y>below.y+1.0: above += 1
	check(decks.size()>=4 and under==decks.size() and above==decks.size(),"unter %d von %d Brücken unsichtbar, Kreis liegt %d-mal oben auf" % [under,decks.size(),above])
	# Im Gebäude: Dach schützt.
	var tested := 0
	var hidden := 0
	for site in w.city.get_children():
		if tested>=12 or not site.has_method("inside_footprint") or site.get("ground_height")==null or site.get_meta("kind","")=="parking": continue
		var inside: Vector3 = site.to_global(Vector3(0,1.0,0))
		player.global_position = inside
		pilot.global_position = inside+Vector3(6,maxf(60.0,site.storeys*4.0+30.0),4)
		pilot.aim = inside
		await physics_frame
		await physics_frame
		pilot.aim = inside
		tested += 1
		if not pilot.sees(player): hidden += 1
		else: print("  sichtbar in ",site.name," ",site.get_meta("kind",""))
	check(tested>5 and hidden==tested,"in %d von %d Gebäuden nicht zu sehen" % [hidden,tested])
	# Der Kreis folgt einem rennenden Spieler und sucht nach Sichtverlust.
	player.global_position = open_at
	pilot.global_position = open_at+Vector3(30,55,0)
	pilot.aim = open_at
	pilot.next_sight = 0.0
	await frames(12)
	var worst := 0.0
	for f in 100:
		player.global_position += Vector3(9.5/60.0,0,0)
		await physics_frame
		worst = maxf(worst,Vector2(pilot.aim.x-player.global_position.x,pilot.aim.z-player.global_position.z).length())
	check(worst<4.0,"Kreis folgt dem rennenden Spieler (größter Rückstand %.1f m)" % worst)

	# Bar.
	stars(5)
	check(w.crime.wanted(1)==5,"5 Sterne gesetzt")
	player.global_position = preload("res://underground_bar_config.gd").CELL+Vector3(0,1.0,0)
	await frames(5)
	check(w.bar.contains(player.global_position) and w.crime.wanted(1)==0,"in der Bar sind alle Sterne weg")
	w.crime.alarm(1,player.global_position); w.crime.vehicle_alarm(1,player.global_position)
	await frames(3)
	check(w.crime.wanted(1)==0,"in der Bar entstehen keine neuen Sterne")
	check(w.population._air_units.is_empty(),"Hubschrauber dreht ab")
	player.global_position = start
	await frames(20)
	check(w.crime.wanted(1)==0,"nach dem Verlassen bleibt es bei null")
	w.crime.alarm(1,player.global_position)
	check(w.crime.wanted(1)==1,"draußen gibt es wieder Sterne")
	w.crime._state(1).stars = 0; w.crime._publish(1)

	# Außenansicht im Auto.
	player.set_physics_process(true)
	var car: Node3D = w.field_site.car
	player.global_position = car.exit_position()
	await frames(5)
	car.take_driver_seat(1)
	player.vehicle = car
	await frames(90)
	check(player.car_pose>=0.99 and not player.third_person,"einsteigen: Ansicht bleibt wie zu Fuß (innen)")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var press := InputEventAction.new(); press.action = &"toggle_camera"; press.pressed = true
	player.input_enabled = true
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player._unhandled_input(press)
	else:
		player._set_third_person(true); player._car_view = 1
	await frames(20)
	var view: Camera3D = root.get_camera_3d()
	var local: Vector3 = car.to_local(view.global_position)
	print("  Kamera relativ zum Auto ",local," Sichtlänge ",player.camera_arm.get_hit_length())
	check(player.third_person and view==player.third_person_camera and local.z>4.0 and local.y>1.5,"Außenkamera steht hinter dem Auto")
	check(player.model.visible,"Fahrer ist von außen zu sehen")
	car.engine_on = false
	check(w.field_site.looked_at(player)==&"car_ignition","Benutzen startet den Motor")
	car.engine_on = true
	check(w.field_site.looked_at(player)==&"exit_car","im Stand steigt Benutzen aus")
	car.speed = 9.0
	check(w.field_site.looked_at(player)==&"","in Fahrt kein Hinweis")
	car.speed = 0.0
	car._use_control(1,&"exit_car")
	await frames(120)
	check(not player.third_person and player.car_pose<0.01 and player.camera_arm.position.distance_to(Vector3(0,0.62,0))<0.05,"nach dem Aussteigen wieder die Ansicht zu Fuß")
	print("failures: ",failures)
	quit(failures)
