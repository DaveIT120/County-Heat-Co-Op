extends SceneTree
## Host fährt einen Panzer, der Gast sitzt in der Luke, zielt, schießt und setzt sich um. Danach Molotow, Brand und Löschhubschrauber. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27987,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27987)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	var S: Vector3 = w.population._ground(Vector2(-292,2))
	await create_timer(3.0).timeout
	player.teleport_on_foot(S+Vector3(4.0 if host else -2.0,0.95,0)); player._view_yaw = -PI*0.5; player.rotation.y = -PI*0.5
	await create_timer(2.0).timeout
	player.set("input_enabled",true)
	if host: print("  ",w.population.fleet.cheat_spawn(1,"tank"))
	var tanks := func(): return w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return c.is_in_group("player_tank"))
	check(await until(func(): return tanks.call().size()==1,15.0),"Panzer auf beiden Seiten")
	var t: Node3D = tanks.call()[0]; await create_timer(2.0).timeout
	if host: player.teleport_on_foot(t.door_position()-t.global_basis.x*0.7); await create_timer(0.7).timeout; t.request_control(&"enter_car")
	else: player.teleport_on_foot(t.passenger_door_position()+t.global_basis.x*0.7); await create_timer(3.0).timeout; t.request_control(&"enter_passenger")
	check(await until(func(): return t.driver_id==1 and t.passenger_id==guest and t.hatch_id==guest,12.0),"Host fährt, Gast ist in der Luke")
	await create_timer(2.0).timeout
	var gunner: Node3D = w.players.get_node(str(guest))
	check(gunner.global_position.y>t.global_position.y+1.7 and not t.shelters(guest) and t.shelters(1),"Gast schaut oben heraus und ist zu treffen, der Host nicht (%.1f)" % (gunner.global_position.y-t.global_position.y))
	if not host: player._set_third_person(false); await create_timer(0.3).timeout; check(not (t._cabin and t._cabin.visible),"aus der Luke sieht man nach draußen"); t.ask(false,true)
	check(await until(func(): return t.sighted and t.shelters(guest),8.0),"beim Zielen taucht er ab, Deckel zu")
	if not host: await create_timer(0.3).timeout; check(t._scoping,"Zielfernrohr beim Gast"); player._car_look_yaw = 0.6
	else: check(not t._scoping and t.gunner()==guest,"der Host bekommt kein Zielfernrohr")
	await create_timer(1.5).timeout
	check(await until(func(): return t.look>0.25,8.0),"Turm dreht sich auf beiden Seiten (%.2f)" % t.look)
	if not host: t._ask_shot.rpc_id(1)
	check(await until(func(): return t.load_left>0.0,8.0),"Schuss auf beiden Seiten")
	if not host: await create_timer(1.0).timeout; t.ask(true)
	check(await until(func(): return t.hatch_id==0 and t.passenger_id==guest,8.0),"Gast sitzt innen")
	await create_timer(1.0).timeout
	if not host: check(t._cabin and t._cabin.visible and t.shelters(guest),"und sieht die Bildschirme")
	check(t.gunner()==1,"jetzt hat der Fahrer das Geschütz")
	var from: Vector3 = t.global_position
	if host:
		for i in 160: t._set_controls(Vector3(0,1,0)); await physics_frame
	check(await until(func(): return t.global_position.distance_to(from)>3.0,10.0),"Panzer fährt auf beiden Seiten")
	await create_timer(3.0).timeout
	if host: w.fires.start(S+Vector3(55,0,1),0,0.6)
	check(await until(func(): return w.fires.blazes.size()==1 and w.ordnance._fires.size()>=3,10.0),"Brand auf beiden Seiten")
	await create_timer(9.0).timeout; check(w.ordnance._fires.size()>=3,"brennt nach neun Sekunden auf beiden Seiten weiter (%d)" % w.ordnance._fires.size())
	if host: await create_timer(2.0).timeout; w.fires.drop_water(S+Vector3(55,20,1)); w.fires.drop_water(S+Vector3(55,20,1)); w.fires.drop_water(S+Vector3(55,20,1))
	check(await until(func(): return w.fires.blazes.is_empty() and w.ordnance._fires.is_empty(),12.0),"gelöscht auf beiden Seiten")
	await create_timer(2.0).timeout; print("failures: %d" % failures); quit(failures)
