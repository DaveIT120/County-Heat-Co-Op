extends SceneTree
## Fahrer im Verkehr töten oder hinauswerfen, Streifen und Rettungsdienst bei gesuchten Spielern:
## godot --headless --fixed-fps 60 --path . -s res://tests/driver_seat.gd

var w: Node3D
var p: CharacterBody3D
var population: Node3D
var traffic: Node3D
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func ride_now(fast: bool) -> Node3D:
	for i in 60*20:
		for ride in traffic.rides.values():
			if not ride.has("dead") and is_instance_valid(ride.car.traffic_driver) and ride.car.civilian_style!="supercar" and (ride.speed>5.0 if fast else true) and ride.crash<=0.0:
				return ride.car
		await physics_frame
	return null


func head(car: Node3D) -> Vector3:
	return car.crew_seat_position(0)+car.global_basis.y*0.57


func corpses() -> int:
	return get_nodes_in_group("county_corpses").size()


func shoot(car: Node3D, weapon: StringName) -> void:
	var from: Vector3 = head(car)-car.global_basis.x*2.6
	p.global_position = from-Vector3.UP*0.55
	w.field_site._last_shot.clear()
	w.field_site._resolve_shot(1,from,from.direction_to(head(car)),weapon,0.0,true)


func dispatch(role: String, at: Vector3, crew := 1) -> Dictionary:
	var road: Dictionary = population.roads.travel.start_edge(Vector2(at.x,at.z))
	population._dispatch_sequence += 1
	population.dispatch(population._dispatch_sequence,Transform3D(Basis(Vector3.UP,atan2(-road.direction.x,-road.direction.y)),population._ground(road.at)+Vector3.UP*0.1),at,role,0,NodePath(),crew)
	return population._dispatches.back()


func run() -> void:
	seed(7)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("FAHRER")
	w.in_game = true
	w._show_panel(null)
	await frames(60)
	population = w.population
	traffic = population.road_traffic
	p = w.players.get_node("1")
	p.godmode = true
	var edge: Dictionary = population.roads.travel.start_edge(Vector2(257,-206))
	var stand: Vector3 = population._ground(edge.at+edge.direction.orthogonal()*(edge.segment.width+2.5))+Vector3.UP
	p.teleport_on_foot(stand)
	await frames(60*8)
	p.set_physics_process(false)

	# Erschießen (Waffen gehen nur mit Maske)
	w.crime.put_on_mask(1)
	await frames(150)
	var car := await ride_now(true)
	var id: int = car.get_meta("ride")
	var before := corpses()
	shoot(car,&"pistol")
	await frames(2)
	check(car.has_meta("dead_driver") and not is_instance_valid(car.traffic_driver),"Schuss durchs Fenster tötet den Fahrer")
	check(car.condition.x>99.0,"der Treffer geht nicht ins Blech")
	check(traffic.rides.has(id) and traffic.rides[id].speed>2.0,"der Wagen rollt erst aus")
	p.global_position = stand
	await frames(60*5)
	check(is_instance_valid(car) and not traffic.rides.has(id) and absf(car.speed)<0.01,"und bleibt stehen")
	check(corpses()==before and is_instance_valid(car.get_meta("dead_driver").figure),"die Leiche sitzt noch am Steuer")
	check(w.gore._scenes.any(func(place): return place.at.distance_to(car.global_position)<5.0),"Blut neben der Tür ist ein Tatort")
	var rest: Vector3 = car.global_position
	await frames(60*4)
	check(car.global_position.distance_to(rest)<0.3,"der leere Wagen fährt nicht von allein weg")
	p.global_position = car.door_position()+Vector3.UP*0.5
	car._use_control(1,&"throw_out")
	await frames(30)
	check(corpses()==before+1 and not car.has_meta("dead_driver") and car.driver_id==0,"Leiche herausgezogen, niemand eingestiegen")
	check(w.bodies.latest()!="" and w.bodies.place(w.bodies.latest()).distance_to(car.global_position)<4.5,"sie liegt neben dem Wagen und lässt sich tragen")
	await frames(60)
	car._use_control(1,&"enter_car")
	await frames(10)
	check(car.driver_id==1,"danach kann man einsteigen")
	await frames(60)
	car._use_control(1,&"exit_car")
	await frames(60)

	# Vorbeischießen
	p.global_position = stand
	car = await ride_now(false)
	var from: Vector3 = head(car)-car.global_basis.x*2.6+Vector3.UP*0.9
	p.global_position = from
	w.field_site._last_shot.clear()
	w.field_site._resolve_shot(1,from,-car.global_basis.z,&"pistol",0.0,true)
	check(not car.has_meta("dead_driver"),"daneben ist daneben")

	# Schrot, dann sofort einsteigen, während er noch rollt
	p.global_position = stand
	car = await ride_now(true)
	shoot(car,&"pump_shotgun" if load("res://weapon_catalog.gd").WEAPONS.has(&"pump_shotgun") else &"pistol")
	await frames(3)
	check(car.has_meta("dead_driver"),"Schrot tötet auch")
	before = corpses()
	for i in 60*6:
		if absf(car.speed)<0.8: break
		await physics_frame
	p.global_position = car.door_position()+Vector3.UP*0.5
	car._use_control(1,&"enter_car")
	await frames(20)
	check(car.driver_id==1 and corpses()==before+1 and not car.has_meta("dead_driver"),"einsteigen wirft die Leiche hinaus")
	await frames(60)
	car._use_control(1,&"exit_car")
	await frames(60)

	# Schlagen
	p.global_position = stand
	car = await ride_now(false)
	traffic._set_crash(int(car.get_meta("ride")),w.clock.seconds())
	await frames(10)
	p.global_position = car.to_global(Vector3(-1.45,0,0.13))+Vector3.UP*0.95
	var fist: Vector3 = p.global_position+Vector3.UP*0.44
	# Fäuste töten nur noch langsam: mehrere Schläge.
	for blow in 12:
		w.field_site.melee._next_strike.clear()
		if not car.has_meta("dead_driver"):
			w.field_site.melee._resolve(1,fist.direction_to(car.crew_seat_position(0)+car.global_basis.y*0.4),true)
	check(car.has_meta("dead_driver"),"schwere Schläge durchs Fenster töten")
	check(w.crime.masked(1),"danach ist die Maske auf")

	# Nur hinauswerfen
	p.global_position = stand
	car = await ride_now(false)
	traffic._set_crash(int(car.get_meta("ride")),w.clock.seconds())
	await frames(10)
	var model: int = car.get_meta("model")
	p.gear._focus = &"enter_car"
	w.field_site.focused_car = car
	p.gear._gather_options(true,false)
	var texts_seen: Array = p.gear._options.map(func(row): return row.text)
	check(p.gear._options.any(func(row): return row.id==&"throw_out") and p.gear._options.any(func(row): return row.id==&"focus"),"zur Wahl: %s" % [texts_seen])
	p.global_position = car.door_position()+Vector3.UP*0.5
	car._use_control(1,&"throw_out")
	await frames(20)
	var out: Array = population._cheat_npcs.values().filter(func(actor): return actor.health>0 and int(actor.get_meta("look",-1))==model and actor.global_position.distance_to(car.global_position)<8.0)
	check(out.size()==1 and out[0].panic_until>0.0,"Fahrer liegt draußen und läuft weg")
	check(not out.is_empty() and out[0].appearance_choices()==traffic.driver_looks(model),"es ist derselbe Mensch wie am Steuer")
	check(car.driver_id==0 and not car.player_owned and not traffic.rides.values().any(func(r): return r.car==car),"der Wagen steht leer, der Spieler ist draußen")
	rest = car.global_position
	await frames(60*5)
	check(car.global_position.distance_to(rest)<0.5,"und bleibt dort")

	# Streife am Steuer erschießen
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	population._pending_units.clear()
	w.crime._state(1).stars = 0
	p.global_position = stand
	var unit := dispatch("patrol_police",stand+Vector3(40,0,0))
	await frames(5)
	before = corpses()
	shoot(unit.car,&"heavy_mg" if load("res://weapon_catalog.gd").WEAPONS.has(&"heavy_mg") else &"pistol")
	for i in 6:
		await frames(20)
		if unit.crew.is_empty() or not is_instance_valid(unit.crew[0]) or unit.crew[0].health<=0: break
		shoot(unit.car,&"pistol")
	await frames(20)
	check(corpses()==before+1,"Polizist am Steuer stirbt")
	await frames(90)
	var fallen: Vector3 = w.bodies.place(w.bodies.latest())
	check(absf(unit.car.to_local(fallen).x)>0.9 or absf(unit.car.to_local(fallen).z)>2.0,"seine Leiche hängt nicht im Wagen")

	# Sterne: niemand ermittelt, niemand verarztet. Vorher die leeren Wagen von eben wegräumen.
	for left in traffic._left_cars:
		if is_instance_valid(left.car): left.car.queue_free()
	for junk in population._deserted: population._free_unit(junk)
	population._deserted.clear()
	for old in population._dispatches.duplicate():
		population._remove_unit(old.serial)
	population._pending_units.clear()
	p.global_position = stand
	w.crime._state(1).stars = 0
	population._incident_cooldown.clear()
	population._report_incident(stand+Vector3(12,0,0),0,true)
	check(population._pending_units.any(func(r): return r.role=="medical"),"ohne Sterne kommt der Rettungsdienst")
	population._pending_units.clear()
	var police := dispatch("police",stand+Vector3(20,0,0),2)
	var medics := dispatch("medical",stand+Vector3(30,0,0))
	await frames(5)
	population._disembark(police)
	population._disembark(medics)
	# Wer die Taten von eben gesehen hat, darf jetzt nicht dazwischenfunken.
	for i in 60:
		w.crime._state(1).stars = 0
		await frames(1)
	check(police.crew[0].nameplate.text.contains("Ermittelt") or police.crew[0].nameplate.text.contains("Sammelt Beweis"),"ohne Sterne wird ermittelt (%s)" % police.crew[0].nameplate.text.replace("\n"," "))
	w.crime._state(1).stars = 1
	w.crime._state(1).nonlethal = true
	population._incident_cooldown.clear()
	population._report_incident(stand+Vector3(12,0,0),0,true)
	check(not population._pending_units.any(func(r): return r.peer==0 and r.role in ["police","medical"]),"mit blauem Stern kommt keiner nur zum Ermitteln oder Verarzten")
	w.crime.spot(1,p.global_position)
	var gap: float = medics.car.global_position.distance_to(p.global_position)
	var closest := INF
	var texts := {}
	for i in 60*14:
		await physics_frame
		w.crime.spot(1,p.global_position)
		if is_instance_valid(police.crew[0]) and police.crew[0].health>0 and i>60:
			texts[police.crew[0].nameplate.text.get_slice("\n",police.crew[0].nameplate.text.get_slice_count("\n")-1)] = true
		if is_instance_valid(medics.crew[0]):
			closest = minf(closest,medics.crew[0].global_position.distance_to(p.global_position))
	check(police.peer==1,"die Streife jagt jetzt den Gesuchten")
	check(not texts.keys().any(func(text): return text.contains("Ermittelt")),"niemand ermittelt mehr (%s)" % [texts.keys()])
	check(not is_instance_valid(medics.car) or medics.car.global_position.distance_to(p.global_position)>gap+15.0,"der Rettungswagen fährt weg")
	check(closest>8.0,"kein Sanitäter kommt näher als %.0f m" % closest)
	print("failures: ",failures)
	quit(failures)
