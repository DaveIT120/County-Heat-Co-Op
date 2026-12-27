extends SceneTree
## Gast fliegt als Ragdoll, verliert einen Arm, wird verbunden; Autoscheiben und Hinauslehnen auf beiden Seiten. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
	player.godmode = host
	var S: Vector3 = w.population._ground(Vector2(-960,-420))
	var friend: CharacterBody3D = w.players.get_node(str(guest))
	await create_timer(3.0).timeout
	player.teleport_on_foot(S+Vector3(4.0 if host else 0.0,0.95,0))
	await create_timer(1.5).timeout
	if not host:
		check(w.tumble.knock(Vector3(-6,5,0)),"Gast wird umgehauen")
	check(await until(func(): return w.tumble.active(guest) and not friend.model.visible,8.0),"Ragdoll auf beiden Seiten")
	check(await until(func(): return not w.tumble.active(guest),12.0),"steht auf beiden Seiten auf")
	await create_timer(0.6).timeout
	check(friend.model.visible!=(not host) and friend.global_position.x<S.x-2.0,"liegt dort, wo er hinflog (%.1f)" % (friend.global_position.x-S.x))
	if not host:
		player.break_bone(&"left_leg"); player.lose_arm(Vector3(1,1,0))
	check(await until(func(): return friend.lost_arm and friend.broken.has(&"left_leg") and not friend.model._arms[0].visible,6.0),"Arm ab auf beiden Seiten")
	await create_timer(0.5).timeout
	if not host:
		player.treat(&"first_aid")
	check(await until(func(): return not friend.lost_arm and friend.broken.is_empty() and friend.model._arms[0].visible,6.0),"wieder angenäht")
	# Auto: Gast sitzt hinten rechts auf dem Beifahrersitz
	var car: Node3D = preload("res://field_car.gd").new()
	car.name = "KoopAuto"; car.civilian_style = "wagon"
	w.add_child(car); car.global_position = S+Vector3(0,0.4,9); car.traffic_mode = false
	await create_timer(1.5).timeout
	if host:
		car.passenger_id = guest; car._publish_state()
	check(await until(func(): return is_instance_valid(friend.vehicle) and friend.car_pose>0.98,10.0),"Gast sitzt im Wagen")
	if not host:
		player.gear.receive_stack(&"light_carbine",1,{})
		Input.action_press("aim_weapon")
	check(await until(func(): return friend.lean>0.98 and friend.model.position.length()>(0.2 if host else 0.1),8.0),"Gast lehnt sich hinaus (%.2f)" % friend.lean)
	if host:
		car.glass.damage(0,&"pistol")
	check(await until(func(): return car.glass.broken(0),6.0),"Frontscheibe auf beiden Seiten kaputt")
	await create_timer(1.0).timeout
	print("failures ",failures)
	quit(failures)
