extends SceneTree
## Züge, die weit entfernt waren und in die Nähe kommen, dürfen die Physik nicht blockieren.
## Außerdem darf ein fahrender Zug nicht jedes Bild als Sprung zählen.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Zug"); w.in_game = true; w._show_panel(null)
	for f in 60: await process_frame
	var line: Dictionary
	for entry in w.transit.lines:
		if entry.has("rail") and entry.car.coaches.size()>=7: line = entry
	check(not line.is_empty(),"ICE gefunden")
	w.transit.set_physics_process(false)
	var stop_at := float(line.route[line.stops[0].index].track_m)
	var worst := 0.0
	var pairs := 0.0
	# Der Spieler steht am Bahnsteig, sonst gilt der Zug als weit weg und hat keine Kollision.
	var platform: Vector3 = w.transit._rail_frame(line.rail,stop_at).origin
	w.players.get_node("1").global_position = platform+Vector3(6,1.5,0)
	w.players.get_node("1").set_physics_process(false)
	line.display = Vector2(platform.x,platform.z)
	for round_number in 3:
		line.display_distance = stop_at+900.0
		w.transit._place(line,true)
		for f in 5: await physics_frame
		line.display_distance = stop_at
		w.transit._place(line,true)
		for f in 4:
			var start := Time.get_ticks_usec()
			await physics_frame
			worst = maxf(worst,(Time.get_ticks_usec()-start)/1000.0)
			pairs = maxf(pairs,Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	check(pairs<20000.0,"Kollisionspaare beim Sprung bleiben klein (%d)" % pairs)
	print("  längstes Bild %.1f ms" % worst)
	var coach: Node3D = line.car.coaches.back()
	var state := PhysicsServer3D.body_get_state(coach.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
	check(state.origin.distance_to(coach.global_position)<0.1,"Physik steht dort, wo der letzte Wagen zu sehen ist")
	check(PhysicsServer3D.body_get_mode(coach.get_rid())==PhysicsServer3D.BODY_MODE_KINEMATIC,"Wagen ist wieder beweglich")
	var ray := PhysicsRayQueryParameters3D.create(coach.global_position+Vector3.UP*8.0,coach.global_position,1)
	var hit := w.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider==coach,"Wagendach ist an der neuen Stelle fest")
	var walker: Node3D = w.players.get_node("1")
	walker.global_position = platform+Vector3(0,1.5,0)+Vector3(200,0,0)
	w.transit._place(line,true)
	await physics_frame
	check(line.car.visible and line.car.coaches.all(func(c): return c.collision_layer==0 or c.global_position.distance_to(walker.global_position)<80.0),"weiter weg sichtbar, aber ohne Kollision")
	walker.global_position = coach.global_position+Vector3(6,1.5,0)
	w.transit._place(line,true)
	await physics_frame
	check(coach.collision_layer==1,"neben dem Wagen wieder fest")
	var before: Vector3 = line.car.position
	line.display_distance = stop_at+0.4
	w.transit._place(line,true)
	check(line.car.position.distance_to(before)>0.3 and line.car.position.distance_to(before)<0.5,"normale Fahrt bewegt den Zug um 0,4 m")
	print("failures: ",failures)
	quit(failures)
