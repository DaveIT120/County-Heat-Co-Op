extends SceneTree
## Boss, Bande und Fähigkeiten auf beiden Rechnern. Alt: Gast fliegt als Ragdoll, verliert einen Arm, wird verbunden; Autoscheiben und Hinauslehnen auf beiden Seiten. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27977,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27977)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	var S: Vector3 = w.population._ground(Vector2(w.gangs._centers[_gang(w)]) if not w.gangs._centers.is_empty() else Vector2(-960,-420))
	var friend: CharacterBody3D = w.players.get_node(str(guest))
	await create_timer(3.0).timeout
	player.teleport_on_foot(S+Vector3(4.0 if host else 0.0,0.95,0))
	await create_timer(1.5).timeout
	var g: Node3D = w.gangs
	if host:
		var spot: Dictionary = w.characters.sidewalk(g.areas[_gang(w)].center)
		player.teleport_on_foot(spot.at+Vector3(2,0.95,0))
	check(await until(func(): return g.areas.size()==9,20.0),"beide kennen die Viertel")
	if not host:
		var spot: Dictionary = w.characters.sidewalk(g.areas[_gang(w)].center)
		player.teleport_on_foot(spot.at+Vector3(-1,0.95,0))
	await create_timer(1.5).timeout
	if host: print(g.cheat_boss(&"puppe",player))
	check(await until(func(): return not w.extras.of(&"gang_boss").is_empty(),8.0),"Boss auf beiden Seiten")
	var boss: Dictionary = w.extras.of(&"gang_boss")[0]
	check(await until(func(): return g._show>=0.0,4.0),"Auftritt auf beiden Seiten")
	check(boss.look.appearance.merchant==&"puppe" and w.extras.of(&"gang").all(func(r): return r.look.appearance.sets==["m_puppe"]),"gleiches Aussehen")
	await until(func(): return g._show<0.0,9.0)
	if host: boss.data.power_at = 0.0
	check(await until(func(): return w.extras.of(&"gang_double").size()>=2,25.0),"Doppelgänger auf beiden Seiten")
	if host:
		await create_timer(1.0).timeout
		boss.data.power = "rats"; boss.data.act = {}; boss.data.power_at = 0.0
	check(await until(func(): return not g.powers._swarms.is_empty(),25.0),"Schwarm auf beiden Seiten")
	if host:
		await create_timer(1.0).timeout
		boss.actor.suffer(9999,player.global_position,1)
	check(await until(func(): return w.field_site._pickups.values().any(func(x): return x.item==&"trophy_puppe"),8.0),"Beute auf beiden Seiten")
	check(await until(func(): return w.extras.of(&"gang_double").is_empty(),8.0),"Doppelgänger weg")
	print("failures ",failures)
	await create_timer(1.5).timeout
	quit(failures)


func _gang(w: Node3D) -> int:
	for i in w.gangs.areas.size():
		if w.gangs.areas[i].kind=="gang": return i
	return 0
