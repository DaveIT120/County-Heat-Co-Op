extends SceneTree
## Zwei Spieler: Panik nach dem Schuss des Gasts, gleicher Suchkreis auf beiden Seiten, Bar löscht
## die Sterne des Gasts. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27971,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27971)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	await create_timer(3.0).timeout
	var shooter: CharacterBody3D = w.players.get_node(str(guest))
	var spot := Vector3(0,1.0,40) if host else Vector3(3,1.0,14)
	player.teleport_on_foot(spot)
	await create_timer(1.5).timeout
	var population: Node3D = w.population
	if host:
		w.crime.put_on_mask(guest)
		var pose := Transform3D(Basis.IDENTITY,shooter.global_position+Vector3(6,-0.8,0))
		population._spawn_cheat_npc(1,"civilian",pose,100)
		population._spawn_cheat_npc.rpc(1,"civilian",pose,100)
	check(await until(func(): return population._cheat_npcs.has(1) and w.crime.masked(guest)),"Zivilist und Maske auf beiden Seiten")
	var actor: Node3D = population._cheat_npcs[1]
	await create_timer(1.0).timeout
	var before := actor.global_position.distance_to(shooter.global_position)
	if not host:
		w.field_site._request_shot.rpc_id(1,player.global_position+Vector3.UP*0.6,Vector3.UP,&"pistol",0.0,true,false,Vector3.INF)
	await create_timer(1.0).timeout
	check(actor.panic_until<0.0,"Schalldämpfer des Gasts: keine Panik")
	# Beide Seiten laufen nicht im Gleichschritt: der laute Schuss erst, wenn auch der Host geprüft hat.
	if not host:
		await create_timer(3.0).timeout
	if not host:
		w.field_site._request_shot.rpc_id(1,player.global_position+Vector3.UP*0.6,Vector3.UP,&"pistol",0.0,false,false,Vector3.INF)
	check(await until(func(): return actor.panic_until>0.0,8.0),"lauter Schuss des Gasts: Panik")
	await create_timer(5.0).timeout
	check(actor.global_position.distance_to(shooter.global_position)>before+6.0,"Zivilist läuft weg (%.1f -> %.1f m)" % [before,actor.global_position.distance_to(shooter.global_position)])
	if host:
		w.crime._confirm(guest,shooter.global_position,4)
	check(await until(func(): return population._air_units.has(Vector2i(guest,0)) and w.crime.wanted(guest)>=3),"Hubschrauber jagt den Gast")
	var pilot: Node3D = population._air_units[Vector2i(guest,0)]
	check(await until(func(): return pilot.aim.is_finite() and pilot.aim.distance_to(shooter.global_position)<3.0,45.0),"Kreis liegt auf dem Gast")
	await create_timer(2.0).timeout
	if not host:
		player.set_physics_process(false)
		player.global_position = preload("res://underground_bar_config.gd").CELL+Vector3(0,1.0,0)
		for i in 40:
			player._render_and_sync(0.05,Vector2.ZERO,true,0.0)
			await create_timer(0.05).timeout
	check(await until(func(): return w.crime.wanted(guest)==0 and not population._air_units.has(Vector2i(guest,0)),12.0),"Bar: Sterne und Hubschrauber weg")
	await create_timer(2.0).timeout
	print("failures: ",failures)
	quit(failures)
