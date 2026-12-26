extends SceneTree
## Der Gast wird kontrolliert, zahlt, weigert sich, wird mit dem Taser festgenommen. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27974,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27974)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	var stops: Node3D = w.traffic_stops
	var population: Node3D = w.population
	var me: int = mp.get_unique_id()
	await create_timer(3.0).timeout
	var at: Vector3 = population._ground(population.roads.signal_junctions[20].centre+Vector2(9,-18))+Vector3.UP
	if not host:
		player.teleport_on_foot(at)
	else:
		population._patrol_at = INF
		await create_timer(2.0).timeout
		w.crime.put_on_mask(guest)
		w.crime.alarm(guest,at)
	check(await until(func(): return w.crime.nonlethal(guest) and w.crime.wanted(guest)==1,20.0),"Einbruch des Gasts: blauer Stern auf beiden Seiten")
	if not host:
		check(await until(func(): return player.hud._blue==1,5.0),"Anzeige beim Gast")
	var zapped := [false]
	check(await until(func():
		zapped[0] = zapped[0] or not stops._arcs.is_empty()
		return stops.phase(guest)==stops.ARREST,70.0),"Gast wird mit dem Taser getroffen")
	check(await until(func(): return not stops._arcs.is_empty() or zapped[0],1.0),"Blitz zu sehen")
	if not host:
		check(not player.input_enabled,"Gast ist gelähmt")
	check(await until(func(): return stops.phase(guest)<0 and w.crime.wanted(guest)==0 and not w.crime.masked(guest),10.0),"Fahndung vorbei")
	await create_timer(5.0).timeout
	var body: Node3D = w.players.get_node(str(guest))
	var station: Node3D = population._nearest(population._destinations.police,body.global_position)
	check(station.inside_footprint(body.global_position,0.5),"Gast steht in der Wache")
	if not host:
		check(player.input_enabled and not stops._shade.visible,"Gast kann wieder laufen")
	# Kontrolle: Der Gast zahlt am Fenster
	if host:
		var near: Vector3 = body.global_position
		population._dispatch_sequence += 1
		var pose: Transform3D = population._emergency_spawn_pose(station)
		population.dispatch(population._dispatch_sequence,pose,near,"patrol_police",0,NodePath(),1)
		population.dispatch.rpc(population._dispatch_sequence,pose,near,"patrol_police",0,NodePath(),1)
		stops._open(guest,population._dispatches.back(),"Rote Ampel überfahren")
	check(await until(func(): return stops.phase(guest)==stops.PURSUE or stops.phase(guest)==stops.WALK,10.0),"Kontrolle beginnt")
	if host:
		await create_timer(1.0).timeout
		stops.stops[guest].at = body.global_position
		stops._change(guest,stops.TALK,20.0)
	check(await until(func(): return stops.phase(guest)==stops.TALK,10.0),"Frage nach dem Bußgeld")
	if not host:
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = true
		await create_timer(0.5).timeout
		check(stops.answer(event),"Gast zahlt")
	check(await until(func(): return stops.phase(guest)==stops.LEAVE or stops.phase(guest)<0,8.0),"bezahlt")
	print("failures: ",failures)
	await create_timer(2.0).timeout
	quit(failures)
