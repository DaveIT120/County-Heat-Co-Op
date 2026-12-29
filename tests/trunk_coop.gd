extends SceneTree
## Gast legt einen Dieb in den Kofferraum, holt ihn wieder heraus, ruft die Polizei und baut den Kofferraum aus. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27981,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27981)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	var S: Vector3 = w.population._ground(Vector2(-960,-420))
	await create_timer(3.0).timeout
	player.teleport_on_foot(S+Vector3(6.0 if host else 0.0,0.95,0)); player._view_yaw = 0.0
	await create_timer(2.0).timeout
	if host:
		w.market.accounts[guest] = {"money":1000,"xp":0}; w.market._publish(guest,w.market.accounts[guest])
		w.characters._cast_tick = INF; w.extras.brains.erase(&"thief")
		print("  ",w.population.fleet.cheat_spawn(guest,"wagon"))
		w.characters.place(&"thief",S+Vector3(1.0,0,1.0),{}); await create_timer(1.0).timeout
		var thief: Node3D = w.extras.of(&"thief").back().actor; thief.wound = 128; thief.suffer(9999,S,guest,0.0)
	check(await until(func(): return w.bodies._bodies.size()==1,15.0),"Leiche auf beiden Seiten")
	var id: String = w.bodies._bodies.keys()[0]
	var cars := func(): return w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return str(c.get_meta("fleet_record","")).begins_with("Cheat"))
	check(await until(func(): return cars.call().size()==1,15.0),"Wagen auf beiden Seiten")
	var car: Node3D = cars.call()[0]; await create_timer(1.0).timeout
	if host:
		car.apply_workshop_service(&"trunk_l2"); car.apply_workshop_service(&"glove_l2")
	check(await until(func(): return car.storage_level==Vector2i(2,2) and car.trunk.inventory.width==8,10.0),"Ausbau auf beiden Seiten")
	if not host:
		player.teleport_on_foot(w.bodies.place(id)+Vector3(0,0.95,0.6)); await create_timer(1.0).timeout
		w.bodies.request_grab(id)
	check(await until(func(): return w.bodies.carried_by(guest)==id,10.0),"Gast trägt")
	if not host:
		await create_timer(1.0).timeout; player.teleport_on_foot(car.to_global(car.cargo_position()+Vector3(0,0.15,1.3))); await create_timer(1.0).timeout
		w.storage._boot_search = 0; check(w.storage.boot(player,true)==car,"Kofferraum angeboten"); w.storage.request_boot(car,true)
	check(await until(func(): return car.trunk.inventory.slots.size()==1 and w.storage.hidden(id),15.0),"liegt im Kofferraum")
	if not host:
		await create_timer(1.5).timeout; w.storage._boot_search = 0; check(w.storage.boot(player,false)==car,"herausholen angeboten"); w.storage.request_boot(car,false)
	check(await until(func(): return w.bodies.carried_by(guest)==id and car.trunk.inventory.slots.is_empty(),10.0),"wieder in den Armen")
	if not host:
		await create_timer(1.0).timeout; w.bodies.request_release(false)
		check(await until(func(): return w.tipoff.state().text.contains("$120"),10.0),"Handy: "+w.tipoff.state().text)
		var had: int = w.market.account(guest).money; w.tipoff.request_call()
		check(await until(func(): return w.market.account(guest).money>had,110.0),"Polizei hat abgeholt, Geld da (+%d)" % (w.market.account(guest).money-had))
		FileAccess.open(OS.get_environment("CREW_TEST_DIR").path_join("done"),FileAccess.WRITE).store_line("x")
	else: await until(func(): return FileAccess.file_exists(OS.get_environment("CREW_TEST_DIR").path_join("done")),125.0)
	check(w.bodies._bodies.is_empty(),"Körper ist weg"); print("failures: %d" % failures); quit(failures)
