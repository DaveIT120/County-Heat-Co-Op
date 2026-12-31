extends SceneTree
## Zwei Spieler: Spezialgegner, Netz, Laser, nasser Boden, neue Waffen und Nahkampf kommen beim Gast an. Aufruf wie brawl_coop.gd.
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
		network.create_server(27993,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27993)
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
	w.gangs.set_physics_process(false); w.fbi._wait = INF; w.villains._tick = INF; w.guests._tick = INF; w.population.set_physics_process(not host)
	const SPOT := Vector3(3,0.1,14)
	var friend: CharacterBody3D = w.players.get_node(str(other))
	player.godmode = true
	if host:
		player.teleport_on_foot(SPOT+Vector3(-14,0.95,-8)); check(await until(func(): return friend.global_position.distance_to(SPOT+Vector3(0,0.95,8))<1.5,20.0),"Gast steht bereit")
		var net: Dictionary = w.villains.place(&"fallensteller",SPOT,guest); net.data.angry = true
		check(await until(func(): return w.villains._nets.size()>0,15.0),"Fallensteller wirft auf den Gast"); await create_timer(2.0).timeout; w.extras.remove(net.id)
		var eye: Dictionary = w.villains.place(&"nadel",SPOT,guest); eye.data.angry = true; check(await until(func(): return w.villains._beams.size()>0,15.0),"Nadel zielt"); await create_timer(4.0).timeout; w.extras.remove(eye.id)
		w.villains.place(&"zuendler",SPOT+Vector3(2,0,0)); w.guests.place(&"zocker",SPOT+Vector3(-3,0,0)); w.guests._all(&"_puddle",[77,SPOT+Vector3(0,0,3)])
		check(await until(func(): return friend._remote_weapon==&"battle_rifle" and w.field_site._muzzle_of(friend)==&"piercer",25.0),"Host kennt die verstärkte Mündung des Gasts (%s)" % w.field_site._muzzle_of(friend))
		check(await until(func(): return friend.model._carried_id==&"sledge",20.0),"Vorschlaghammer beim Gast zu sehen"); check(await until(func(): return friend.appearance_outfit().get(&"mask")==&"heist_owl" if friend.has_method("appearance_outfit") else true,5.0),"Maske")
		await create_timer(6.0).timeout
	else:
		player.teleport_on_foot(SPOT+Vector3(0,0.95,8)); w.crime.send_mask_input(true)
		check(await until(func(): return w.villains._snared>0.0,40.0),"Netz fängt den Gast"); check(w.villains.pace()<0.3,"Gast ist langsam")
		check(w.extras.of(&"fallensteller").size()==1 and w.extras.of(&"fallensteller")[0].has("kit"),"Ausrüstung beim Gast angelegt")
		check(await until(func(): return w.villains._beams.size()>0,30.0),"Gast sieht den Laser"); check(await until(func(): return w.villains._beams.is_empty(),12.0),"Laser geht wieder aus")
		check(await until(func(): return w.guests._wet.has(77) and w.guests._seats.size()==1 and w.extras.of(&"zuendler").size()==1,20.0),"Pfütze, Schreibtisch und Zündler beim Gast")
		var gear: Node = player.gear; gear.inventory.add(&"battle_rifle",1); var parts: Dictionary = gear.Catalog.factory_parts(&"battle_rifle"); parts[&"pierce"] = &"piercer"; parts[&"barrel"] = &"suppressor"; gear._weapons[&"battle_rifle"] = {"loaded":20,"parts":parts}; gear._draw_weapon(&"battle_rifle"); await create_timer(6.0).timeout
		gear.set_equipped(false); gear.inventory.add(&"sledge",1); gear.hold_item(&"sledge"); check(gear.held_item==&"sledge","Vorschlaghammer in der Hand"); await create_timer(8.0).timeout
	print("failures: ",failures); quit(failures)
