extends SceneTree
## Zwei Spieler: Lumpen, eigene Buden, Hausraub in der Altstadt, Faustkampf des Gastes und gegeneinander. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
func spar(w: Node3D, player: CharacterBody3D, man: Node3D, guest: int) -> void:
	for i in 90:
		if not w.brawl.fights.has(guest): return
		var foe: Vector3 = man.global_position
		if foe.distance_to(player.global_position)>1.7: player.teleport_on_foot(foe+(player.global_position-foe).slide(Vector3.UP).normalized()*1.3+Vector3.UP*0.95)
		w.brawl.throw([0,1,2,3][i%4],i%2,0.8); await create_timer(0.55).timeout
func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected)
	mp.peer_connected.disconnect(w._configure_link)
	var host := "host" in OS.get_cmdline_user_args()
	var flag := OS.get_environment("CREW_TEST_DIR").path_join("ready")
	if host:
		network.create_server(27984,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27984)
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
	# Jeder bekommt eine eigene Bude
	if host:
		w.starter.grant(1); w.starter.grant(guest)
	var friend: CharacterBody3D = w.players.get_node(str(other))
	check(await until(func(): return w.starter.key_for(str(player.appearance.id))!="" and w.starter.key_for(str(friend.appearance.id))!="",8.0),"beide haben eine Bude")
	var mine: String = w.starter.key_for(str(player.appearance.id)); var theirs: String = w.starter.key_for(str(friend.appearance.id))
	check(mine!=theirs,"zwei verschiedene (%s, %s)" % [mine,theirs])
	check(w.city.has_node(mine) and w.city.has_node(theirs),"beide Häuser gebaut")
	check(w.starter.wake(player),"in der eigenen aufgewacht"); await create_timer(2.0).timeout
	var home: Node3D = w.city.get_node(mine)
	check(absf(player.global_position.y-home.global_position.y)<1.6 and player.global_position.distance_to(home.global_position)<8.0,"steht im Zimmer (%s)" % home.to_local(player.global_position))
	check(await until(func(): return friend.global_position.distance_to(w.city.get_node(theirs).global_position)<8.0,6.0),"der andere liegt drüben")
	# Haus der Altstadt: Tür auf beiden Seiten
	const Row := preload("res://row_house.gd")
	var town: Node3D = w.city.infill; var index := -1
	for i in town.houses.size():
		var h: Array = town.houses[i]
		if Row.style_for(h[2],h[3],h[5])[0]==Row.FLAT and not w.property_owners.has("row_%04d" % i) and w.city.infill.houses[i][2]>5.0: index = i; break
	var h: Array = town.houses[index]; var out := Vector3(sin(h[4]),0,cos(h[4])); var front := Vector3(h[0],0,h[1])+out*(float(h[3])*0.5+2.0)
	player.teleport_on_foot(front+out*(0.0 if not host else 1.4)+Vector3.UP*0.95); await create_timer(3.5).timeout
	check(town.rows.has(index),"Haus bei beiden aufgebaut")
	var row: Node3D = town.rows[index]
	print("BEUTE ",row.find_children("*","StaticBody3D",true,false).filter(func(f): return f.get("kind") in ["closet","cabinet","drawer","safe","loose"]).map(func(f): return "%s%s" % [f.kind,f.position.snappedf(0.1)]).hash())
	# Faustkampf des Gastes gegen einen Passanten, der Host entscheidet
	if host:
		w.population._spawn_cheat_npc(91,"civilian",Transform3D(Basis.IDENTITY,front+out*1.4+Vector3.UP*0.1),100)
		if not mp.get_peers().is_empty(): w.population._spawn_cheat_npc.rpc(91,"civilian",Transform3D(Basis.IDENTITY,front+out*1.4+Vector3.UP*0.1),100)
		player.teleport_on_foot(front+out*6.0+Vector3.UP*0.95)
	check(await until(func(): return w.population._cheat_npcs.has(91),6.0),"Gegner auf beiden Seiten")
	var man: Node3D = w.population._cheat_npcs[91]; man.set_meta("stationary",true)
	await create_timer(0.5).timeout
	if not host:
		player.gear.select_slot(4) if player.gear.has_method("select_slot") else null
		player.look_at(Vector3(man.global_position.x,player.global_position.y,man.global_position.z)); player._view_yaw = player.rotation.y
		w.brawl._ask_begin.rpc_id(1,w.get_path_to(man))
	check(await until(func(): return w.brawl.fights.has(guest),6.0),"Kampf läuft auf beiden Seiten")
	var full: float = w.brawl.fights[guest].hp if w.brawl.fights.has(guest) else 0.0
	if not host:
		spar(w,player,man,guest)
	check(await until(func(): return w.brawl._dolls.has(man) or man.ko!=0,45.0) and man.ko==0,"Balance voll: Gegner fliegt auf beiden Seiten um")
	check(man.body.gash>0.2,"sein Blut sieht jeder (%.2f)" % man.body.gash)
	check(await until(func(): return man.ko!=0,45.0),"Gegner auf beiden Seiten k. o. (von %.0f)" % full)
	check(await until(func(): return not w.brawl.fights.has(guest),4.0),"Kampf überall zu Ende")
	# Gegeneinander
	await create_timer(1.0).timeout
	player.godmode = false; player.health = 100
	if host: player.teleport_on_foot(front+out*3.0+Vector3.UP*0.95)
	else: player.teleport_on_foot(front+out*1.7+Vector3.UP*0.95)
	await create_timer(1.2).timeout
	player.look_at(Vector3(friend.global_position.x,player.global_position.y,friend.global_position.z)); player._view_yaw = player.rotation.y
	if host: w.brawl._begin(1,w.get_path_to(friend)); w.brawl._begin(guest,w.get_path_to(player))
	check(await until(func(): return w.brawl.fights.has(1) and w.brawl.fights.has(guest),5.0),"Boxen gegeneinander")
	await create_timer(0.4).timeout
	if host:
		w.brawl._land(1,1,0,1.0); await create_timer(1.0).timeout
	else:
		check(await until(func(): return player.health<100,4.0),"Haken trifft den Gast (%d)" % player.health)
		var before: int = player.health
		w.brawl._ask_land.rpc_id(1,0,1,1.0)
	if host: check(await until(func(): return player.health<100,6.0),"Gerade trifft den Host (%d)" % player.health)
	check(await until(func(): return friend.model.gash>0.05 and w.brawl.tilts.get(other,0.0)>0.05,5.0),"Blut und Balance des anderen kommen an (%.2f, %.2f)" % [friend.model.gash,w.brawl.tilts.get(other,0.0)])
	if host:
		for i in 7:
			w.brawl._land(1,3,0,1.0); await create_timer(0.4).timeout
			if w.tumble.active(guest): break
	check(await until(func(): return w.tumble.active(guest),6.0),"voll geladen: der Gast fliegt auf beiden Seiten um")
	check(await until(func(): return not w.tumble.active(guest),8.0),"und steht wieder auf")
	await create_timer(0.5).timeout
	if not host: w.brawl.leave(player)
	check(await until(func(): return not w.brawl.fights.has(guest),5.0),"Gast bricht ab")
	print("failures: %d" % failures)
	await create_timer(3.0).timeout
	quit(failures)
