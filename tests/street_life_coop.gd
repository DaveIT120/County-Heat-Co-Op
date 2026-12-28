extends SceneTree
## Zwei Spieler: Lehnen und Liegen beim anderen sichtbar, Leute in Gassen, Ereignis und Kleingeld durch den Gast, Unterstadt. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27983,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27983)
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
	var spot: Array = w.city.infill.spots.filter(func(s): return s[4]=="bunt" and s[3]>3.0)[6]
	var out := Vector3(sin(spot[2]),0,cos(spot[2])); var at := Vector3(spot[0],0,spot[1])
	player.teleport_on_foot(at+out*(2.2 if host else 3.4)+Vector3.UP*0.95)
	await create_timer(1.5).timeout
	var friend: CharacterBody3D = w.players.get_node(str(other))
	# Haltung
	if not host:
		Input.action_press("lean_right"); Input.action_press("lean_far"); await create_timer(2.5).timeout
		Input.action_release("lean_right"); Input.action_release("lean_far"); await create_timer(0.5).timeout
		Input.action_press("fly_down"); await create_timer(3.0).timeout; Input.action_release("fly_down")
	else:
		check(await until(func(): return friend.tilt>1.8 and friend.model.tilt>1.8 and friend.body_line().size()==3,8.0),"Host sieht den Gast lehnen")
		check(await until(func(): return friend.lying() and friend.model.prone>0.95 and friend.body_line().size()==2,8.0),"Host sieht den Gast liegen")
	await create_timer(2.0).timeout
	# Szene und Kleingeld
	if host:
		w.market.reward(guest,500,0,"Test"); w.alleys.stage("obdach_nett",spot)
	check(await until(func(): return w.extras.of(&"alley").size()==1,10.0),"Obdachloser auf beiden Seiten")
	var man: Dictionary = w.extras.of(&"alley")[0]
	check(man.actor.has_meta("beggar") and man.actor.has_node("Sachen"),"mit Pappe und Becher")
	await create_timer(1.0).timeout
	if not host:
		player.teleport_on_foot(man.actor.global_position+out*1.4+Vector3.UP*0.95); player._view_yaw = spot[2]; await create_timer(1.0).timeout
		check(w.alleys.beggar(player)==man.actor,"Gast kann geben"); w.alleys.give(player)
	check(await until(func(): return man.actor.has_meta("thanked"),8.0),"Dank kommt auf beiden Seiten an")
	check(await until(func(): return w.world_xp.points==2,5.0),"Welt-XP gemeinsam (%d)" % w.world_xp.points)
	# Ereignis durch den Gast
	if host:
		for id in w.alleys.scenes.keys(): w.alleys.remove(id)
		for i in 20:
			if w.events.start("haendler",player.global_position)>0: break
	check(await until(func(): return w.events.active.size()==1,8.0),"Ereignis auf beiden Seiten")
	var event: Dictionary = w.events.active.values()[0]
	if not host:
		player.teleport_on_foot(Vector3(event.x,0.95,event.z)); await create_timer(1.0).timeout
		check("kaufen" in str(w.events.offer(player).get("text","")),"Gast sieht das Angebot"); w.events.act(player)
	check(await until(func(): return w.events.active.values().any(func(e): return e.phase=="over") or w.events.active.is_empty(),8.0),"Kauf des Gastes angekommen")
	# Unterstadt
	if host: w.world_xp.gain(200,"Test")
	check(await until(func(): return w.world_xp.unlocked("Unterstadt"),6.0),"Stufe 1 auf beiden Seiten")
	if not host:
		player.teleport_on_foot(w.undercity._entry+Basis(Vector3.UP,w.undercity._entry_yaw)*Vector3(0,0.95,1.4)); await create_timer(0.8).timeout
		w.undercity.act(player,"down")
		check(await until(func(): return w.undercity.contains(player.global_position) and not w.undercity._moving,6.0),"Gast ist unten")
	else:
		check(await until(func(): return w.undercity.contains(friend.global_position),12.0),"Host sieht den Gast unten")
	check(await until(func(): return w.extras.of(&"under").size()>=9,8.0),"Leute der Unterstadt auf beiden Seiten")
	if not host:
		await create_timer(1.0).timeout
		player.teleport_on_foot(w.undercity.CELL+w.undercity.STALLS.krimskrams[0]+Vector3(2.4,0.95,0)); await create_timer(1.0).timeout
		var goods: Array = w.undercity.ware("krimskrams"); w.undercity.act(player,"buy/krimskrams/0")
		check(await until(func(): return player.gear.inventory.count(goods[0][0])>=1,5.0),"Gast hat eingekauft")
		player.teleport_on_foot(w.undercity.CELL+w.undercity.ring.DOOR+Vector3(0,0.95,1.1)); await create_timer(0.8).timeout; w.undercity.act(player,"fight")
	check(await until(func(): return not w.undercity.bout.is_empty(),8.0),"Kampf des Gastes läuft auf beiden Seiten")
	await create_timer(2.0).timeout
	print("failures: %d" % failures)
	await create_timer(3.0).timeout
	quit(failures)
