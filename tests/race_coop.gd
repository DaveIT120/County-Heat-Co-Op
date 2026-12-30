extends SceneTree
## Zwei Spieler: Der Gast fordert zum Rundkurs heraus. Beide sehen dieselbe Strecke, dieselben Gegner und dieselbe Wertung.
var failures := 0
var network := ENetMultiplayerPeer.new()
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func until(condition: Callable, seconds := 40.0) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		await process_frame
	return false
func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected)
	mp.peer_connected.disconnect(w._configure_link)
	var host := "host" in OS.get_cmdline_user_args()
	var flag := OS.get_environment("CREW_TEST_DIR").path_join("ready")
	if host:
		network.create_server(28019,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",28019)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	await create_timer(2.0).timeout
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF; w.guests._tick = INF; player.map_movement = true
	var dir := OS.get_environment("CREW_TEST_DIR"); var races: Node3D = w.races; var traffic: Node3D = w.population.road_traffic; var car: Node3D = w.field_site.car
	var done := func(n): return FileAccess.file_exists(dir.path_join("step%d" % n))
	var say := func(n): FileAccess.open(dir.path_join("step%d" % n),FileAccess.WRITE).store_line("x")
	var sum := func(race: Dictionary) -> String: return str([race.laps,roundi(race.lap),race.points.size(),hash(race.points),race.field.map(func(r): return [r.who,r.ride])])
	if host:
		await until(func(): return done.call(0),40.0)
		var travel = w.population.roads.travel; var id := 0
		for old in traffic.rides.keys(): traffic._end(old); traffic._end.rpc(old)
		traffic._tick = 999.0
		for k in 60:
			var road: Dictionary = travel.street_segments[(k*37+11)%travel.street_segments.size()]; var a: Vector2 = travel.graph.get_point_position(road.a); var b: Vector2 = travel.graph.get_point_position(road.b)
			if not w.population.roads.CITY_BOUNDS.has_point(a) or a.distance_to(b)<70.0: continue
			var next: int = traffic._next_node(road.a,road.b)
			if next<0: continue
			traffic._sequence += 1; id = traffic._sequence; var nodes := PackedInt32Array([road.a,road.b,next]); traffic._begin(id,nodes,a.lerp(b,0.35),1002)
			if traffic.rides.has(id) and not races._course(traffic.rides[id]).is_empty(): traffic._begin.rpc(id,nodes,a.lerp(b,0.35),1002); break
		traffic.rides[id].speed = 0.0
		var pose: Transform3D = traffic.rides[id].car.global_transform.translated_local(Vector3(-4,0.2,0)); w.traffic_stops._place_car(w.get_path_to(car),pose); w.traffic_stops._place_car.rpc(w.get_path_to(car),pose)
		car.take_driver_seat(guest); await create_timer(1.0).timeout
		traffic.rides[id].speed = 0.0; w.traffic_stops._place_car(w.get_path_to(car),traffic.rides[id].car.global_transform.translated_local(Vector3(-4,0.2,0)))
		races._challenge(guest,id); check(races.races.has(id),"Rennen des Gastes läuft beim Host")
		if not races.races.has(id): quit(3); return
		var race: Dictionary = races.races[id]; race.cops = -1.0; var out := FileAccess.open(dir.path_join("strecke"),FileAccess.WRITE); out.store_string(sum.call(race)); out.close(); say.call(1)
		check(not races._preview.visible and races.own_track().is_empty(),"wer nicht mitfährt, bekommt keine Karte")
		await until(func(): return race.phase==1,30.0); await create_timer(6.0).timeout
		var ride: Dictionary = traffic.rides[id]; var f := FileAccess.open(dir.path_join("ort"),FileAccess.WRITE); f.store_string("%f" % ride.gone); f.close(); say.call(2)
		await until(func(): return done.call(3),30.0); race.done = race.goal-15.0; w.traffic_stops._place_car(w.get_path_to(car),Transform3D(Basis.IDENTITY,race.finish+Vector3.UP*0.3)); w.traffic_stops._place_car.rpc(w.get_path_to(car),Transform3D(Basis.IDENTITY,race.finish+Vector3.UP*0.3))
		check(await until(func(): return int(race.place)==1,10.0),"Host wertet den Gast als Sieger"); await until(func(): return done.call(4),30.0)
	else:
		await create_timer(1.0).timeout; player.teleport_on_foot(car.door_position()+Vector3.UP*0.3); say.call(0)
		check(await until(func(): return done.call(1) and not races.races.is_empty(),60.0),"Rennen kommt beim Gast an")
		if races.races.is_empty(): quit(3); return
		var race: Dictionary = races.races.values()[0]
		check(sum.call(race)==FileAccess.get_file_as_string(dir.path_join("strecke")),"gleiche Strecke und Gegner %s" % sum.call(race))
		check(await until(func(): return races._preview.visible,6.0) and races._plan.track.size()>40,"Gast sieht die Streckenkarte")
		check(race.field.all(func(r): return traffic.rides.has(int(r.ride))),"alle vier Gegner sind da")
		await until(func(): return done.call(2),60.0); await create_timer(0.4).timeout
		var there := FileAccess.get_file_as_string(dir.path_join("ort")).to_float(); var here: float = traffic.rides[int(race.field[0].ride)].gone
		check(there>float(race.from)+20.0 and absf(here-there)<35.0,"Gegner fährt bei beiden an derselben Stelle (%.0f und %.0f m)" % [there,here]); check(races._bar.visible and "Runde 1/" in races._bar.text,"Anzeige: %s" % races._bar.text); say.call(3)
		check(await until(func(): return not races.races.is_empty() and int(races.races.values()[0].place)==1,20.0),"Gast ist Erster"); say.call(4)
	await create_timer(1.0).timeout
	print("failures: ",failures); quit(failures)
