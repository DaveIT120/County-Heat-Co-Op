extends SceneTree
## Der Gast versteckt eine Leiche, der Host holt sie wieder heraus; der Gast richtet einen Eingeschüchterten hin. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27975,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27975)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	# Abseits der Straße, sonst fährt der Verkehr die Spieler um.
	var S: Vector3 = w.population._ground(Vector2(-960,-420))
	var spot: Vector3 = w.population._ground(Vector2(S.x,S.z+3.0))
	var storage: Node3D = w.storage
	await create_timer(3.0).timeout
	player.teleport_on_foot(S+Vector3(3.0 if host else 0.0,0.95,0))
	player._view_yaw = 0.0
	var box: Node3D = storage.build(storage,"trunk","coop_truhe",S+Vector3(0,0,-1.6),0.0)
	await create_timer(1.5).timeout
	if host:
		w.population._spawn_cheat_npc(70,"civilian",Transform3D(Basis.IDENTITY,S+Vector3(0.3,0,0.3)),100)
		w.population._spawn_cheat_npc.rpc(70,"civilian",Transform3D(Basis.IDENTITY,S+Vector3(0.3,0,0.3)),100)
		await create_timer(1.0).timeout
		var victim: Node3D = w.population._cheat_npcs[70]
		victim.wound = 128
		victim.suffer(9999,S,guest,0.0)
	check(await until(func(): return w.bodies._bodies.size()==1,10.0),"Leiche auf beiden Seiten")
	if w.bodies._bodies.is_empty():
		quit(1)
		return
	var id: String = w.bodies._bodies.keys()[0]
	await create_timer(1.0).timeout
	if not host:
		w.bodies.request_grab(id)
	check(await until(func(): return w.bodies.carried_by(guest)==id,6.0),"Gast trägt sie")
	if not host:
		await create_timer(1.0).timeout
		check(storage.near(player,true)==box,"Gast steht vor der Truhe")
		storage.request_stow(box)
	check(await until(func(): return storage.hidden(id),8.0),"in der Truhe versteckt")
	if host:
		player.teleport_on_foot(S+Vector3(0.2,0.95,-0.2))
		player._view_yaw = 0.0
		await create_timer(1.0).timeout
		storage.request_take(box)
	check(await until(func(): return w.bodies.carried_by(1)==id and w.bodies._bodies[id].corpse.visible,8.0),"Host holt sie heraus")
	if host:
		await create_timer(1.5).timeout
		w.bodies.request_release(false)
		await create_timer(1.0).timeout
		player.teleport_on_foot(S+Vector3(5,0.95,3))
		w.population._spawn_cheat_npc(71,"civilian",Transform3D(Basis(Vector3.UP,PI),spot),100)
		w.population._spawn_cheat_npc.rpc(71,"civilian",Transform3D(Basis(Vector3.UP,PI),spot),100)
		await create_timer(0.5).timeout
		w.security._subdue("CheatNPC_71",w.clock.seconds()+100.0)
		w.security._subdue.rpc("CheatNPC_71",w.clock.seconds()+100.0)
	check(await until(func(): return w.population._cheat_npcs.has(71) and w.security.is_subdued(w.population._cheat_npcs[71]),10.0),"jemand ist eingeschüchtert")
	var prey: Node3D = w.population._cheat_npcs[71]
	if not host:
		player.teleport_on_foot(w.population._ground(Vector2(S.x,S.z+4.3))+Vector3.UP*0.95)
		player._view_yaw = 0.0
		await create_timer(1.0).timeout
		check(w.execution.target(player)==prey,"Gast kann ihn hinrichten")
		w.execution.request(player)
	check(await until(func(): return not is_instance_valid(prey) or prey.health<=0,10.0),"hingerichtet")
	print("failures: ",failures)
	await create_timer(2.0).timeout
	quit(failures)
