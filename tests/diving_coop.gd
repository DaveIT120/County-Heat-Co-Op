extends SceneTree
## Zwei Spieler: Gast taucht, Host sieht ihn schwimmen; ein Gegner zählt in der Enzyklopädie dessen, der ihn besiegt hat. Aufruf wie brawl_coop.gd.
const Beasts := preload("res://bestiary.gd")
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
		network.create_server(27991,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27991)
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
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	player.map_movement = true
	for body in w.players.get_children(): body.appearance = preload("res://county_profiles.gd").sanitize({"id":("a" if body.name==&"1" else "b").repeat(32),"name":"Spieler %s" % body.name})
	preload("res://encyclopedia.gd").dry = true
	Beasts._beaten = {}
	player.godmode = false
	var dock: Vector3 = w.undercity.CELL+Vector3(3.0,-5.0,34.0)
	w.undercity._build()
	var friend: CharacterBody3D = w.players.get_node(str(other))
	if host:
		player.teleport_on_foot(w.undercity.CELL+Vector3(-2.6,0.95,34.0))
		check(await until(func(): return friend.head_under and friend.swimming,20.0),"Host sieht den Gast unter Wasser")
		check(await until(func(): return friend.model.swim>0.9 and friend.model.swim_speed>0.4,15.0),"Schwimmhaltung beim Gast (%.2f, %.2f)" % [friend.model.swim,friend.model.swim_speed])
		check(not player.swimming and w.diving.breath>29.0,"der Host selbst steht trocken")
		w.population.cheat_spawn_npc(1,"police"); await create_timer(0.5).timeout
		var actor: Node3D = null
		for a in get_nodes_in_group("county_actor"):
			if str(a.name).begins_with("CheatNPC"): actor = a
		check(actor!=null,"Polizist da")
		if actor:
			actor.last_attacker = guest; actor.health = 0; w.population.publish_actor(actor)
		await create_timer(3.0).timeout
		check(Beasts.count(&"officer")==0,"zählt nicht beim Host")
		await create_timer(5.0).timeout
	else:
		await create_timer(1.0).timeout
		player.teleport_on_foot(dock); player._view_yaw = 0.0
		var until_ms := Time.get_ticks_msec()+14000
		var turn := 0.0
		while Time.get_ticks_msec()<until_ms:
			turn += 0.004
			player._view_yaw = turn; Input.action_press("move_forward"); await process_frame
		Input.action_release("move_forward")
		check(player.swimming and player.head_under and w.diving.breath<26.0,"Gast taucht, Luft %.1f" % w.diving.breath)
		check(not friend.swimming,"Host steht für den Gast am Kai")
		check(await until(func(): return Beasts.count(&"officer")==1,20.0),"Gegner zählt beim Gast")
	print("failures: ",failures); quit(failures)
