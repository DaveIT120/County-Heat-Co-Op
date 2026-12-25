extends SceneTree
## Bahnen und Busse: Kollision nur bis 20 m um einen Spieler, Fahrplan läuft ohne Physik weiter,
## Sprünge aus der Ferne blockieren die Physik nicht, KI-Autos erkennen ferne Busse.
var failures := 0
var w: Node3D
var player: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func in_physics(coach: Node3D) -> bool:
	return PhysicsServer3D.body_get_space(coach.get_rid()).is_valid() and coach.collision_layer==1
func hits(coach: Node3D) -> bool:
	var at := coach.global_position
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*8.0,at,1)
	var hit := w.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider==coach
func beside(coach: Node3D, gap: float) -> Vector3:
	return coach.global_transform*Vector3(1.39+gap,1.2,0)
func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Zug"); w.in_game = true; w._show_panel(null)
	for f in 60: await process_frame
	var transit: Node3D = w.transit
	player = w.players.get_node("1")
	player.set_physics_process(false)
	# 1. Fahrplan: Spieler weit weg von allem, trotzdem fahren alle Linien und erreichen Halte.
	player.global_position = Vector3(-1900,60,1900)
	for f in 5: await physics_frame
	var all := []
	for line in transit.lines: all.append_array(line.car.coaches)
	check(all.size()>20 and all.all(func(c): return not in_physics(c)),"ohne Spieler in der Nähe ist keiner der %d Wagen in der Physik" % all.size())

	var travelled := PackedFloat32Array(); travelled.resize(transit.lines.size())
	var stops := {}
	for step in 1800:
		w.clock._process(0.1)
		for i in transit.lines.size():
			var line: Dictionary = transit.lines[i]
			var before: Vector2 = line.position
			transit._drive(line,0.1)
			travelled[i] += before.distance_to(line.position)
			if line.stop>=0: stops[[i,line.stop]] = true
	check(Array(travelled).all(func(m): return m>50.0),"alle %d Linien fahren weiter (kürzeste Strecke %.0f m in 3 Minuten)" % [travelled.size(),Array(travelled).min()])
	check(stops.size()>transit.lines.size()*2,"Halte werden angefahren (%d)" % stops.size())
	# 2. Sprung und 20-m-Grenze am ICE.
	var line: Dictionary
	for entry in transit.lines:
		if entry.has("rail") and entry.car.coaches.size()>=7: line = entry
	transit.set_physics_process(false)
	var stop_at := float(line.route[line.stops[0].index].track_m)
	var platform: Vector3 = transit._rail_frame(line.rail,stop_at).origin
	line.display = Vector2(platform.x,platform.z)
	line.stop = 0
	var pairs := 0.0
	for round_number in 3:
		line.display_distance = stop_at+900.0
		transit._place(line,true)
		player.global_position = beside(line.car.coaches.back(),2.0)
		transit._place(line,true)
		for f in 5: await physics_frame
		player.global_position = platform+Vector3(4,1.5,0)
		line.display_distance = stop_at
		transit._place(line,true)
		for f in 4:
			await physics_frame
			pairs = maxf(pairs,Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	check(pairs<20000.0,"Kollisionspaare beim Sprung bleiben klein (%d)" % pairs)
	var coach: Node3D = line.car.coaches[line.car.coaches.size()/2]
	for expectation in [[2.0,true],[19.0,true],[24.0,false],[60.0,false],[19.0,true]]:
		player.global_position = beside(coach,expectation[0])
		transit._place(line,true)
		for f in 2: await physics_frame
		check(in_physics(coach)==expectation[1] and hits(coach)==expectation[1] and line.car.visible,"%d m neben dem Wagen: %s, sichtbar" % [expectation[0],"fest" if expectation[1] else "ohne Physik"])
	player.global_position = beside(coach,2.0)
	transit._place(line,true)
	var far := 0
	for c in line.car.coaches: far += int(not in_physics(c))
	check(far>=2,"%d von %d Wagen desselben Zugs bleiben ohne Physik" % [far,line.car.coaches.size()])
	var before_ride: Vector3 = coach.global_position
	line.display_distance += 0.4
	transit._place(line,true)
	await physics_frame
	var state: Transform3D = PhysicsServer3D.body_get_state(coach.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	check(coach.global_position.distance_to(before_ride)>0.3 and state.origin.distance_to(coach.global_position)<0.1,"fährt an, Physik bleibt am sichtbaren Wagen")
	# 3. KI-Autos und ferne Busse.
	var bus: Dictionary
	for entry in transit.lines:
		if entry.kind=="bus" and not bus: bus = entry
	player.global_position = Vector3(-1900,60,1900)
	var ahead := Vector2(-sin(bus.display_yaw),-cos(bus.display_yaw))
	var side := Vector2(-ahead.y,ahead.x)
	var ask := func(offset: Vector2, facing: Vector2) -> bool:
		var at: Vector2 = bus.display+offset
		return transit.vehicle_ahead(transit._ground(at,0.1),facing,5.0)
	var half := float(bus.car.length_m)*0.5
	check(ask.call(-ahead*(half+4.0),ahead),"Auto hinter dem Bus hält")
	check(not ask.call(-ahead*(half+12.0),ahead),"Auto weit dahinter fährt")
	check(not ask.call(ahead*(half+3.0),ahead),"Auto vor dem Bus fährt weiter")
	check(not ask.call(side*3.4,-ahead),"Gegenverkehr fährt vorbei")
	check(ask.call(side*5.5,-side),"Querendes Auto hält vor dem Bus")
	print("failures: ",failures)
	quit(failures)
