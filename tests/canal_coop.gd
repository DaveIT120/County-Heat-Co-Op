extends SceneTree
## Zwei Spieler im Kanal: eigene Karte je Spieler, Ereignisse, Schützen und Händler auf beiden Seiten. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR.
var failures := 0
var network := ENetMultiplayerPeer.new()
var dir := OS.get_environment("CREW_TEST_DIR")
var who := "host" if "host" in OS.get_cmdline_user_args() else "guest"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func until(condition: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		await process_frame
	return false
func meet(step: String) -> void:
	FileAccess.open(dir.path_join("%s_%s" % [step,who]),FileAccess.WRITE).store_line("x")
	if not await until(func(): return FileAccess.file_exists(dir.path_join("%s_%s" % [step,"guest" if who=="host" else "host"])),80.0): check(false,"Treffpunkt %s" % step)
func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected); mp.peer_connected.disconnect(w._configure_link)
	var host := who=="host"
	if host: network.create_server(27989,1); mp.multiplayer_peer = network
	await meet("start")
	if host: await until(func(): return not mp.get_peers().is_empty(),60.0)
	else:
		network.create_client("127.0.0.1",27989); mp.multiplayer_peer = network
		await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED)
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id())); player.godmode = true; player.map_movement = true
	await create_timer(1.5).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.kuro._raid = 1e9
	var c: Node3D = w.canals; var ev: Node3D = c.happenings; ev._next = INF
	var guest: int = other if host else mp.get_unique_id()
	if host: w.market.accounts[guest] = {"money":5000,"xp":6000}; w.market._publish(guest,w.market.accounts[guest])
	for peer in [1,guest]: c.people._calm[peer] = INF
	var there: RefCounted = c.plan(5); var rooms: Array = [there.rooms[1],there.rooms[2]]
	player.teleport_on_foot(there.place(there._near_floor(rooms[0 if host else 1].get_center()))+Vector3.UP*0.95); await create_timer(3.0).timeout
	check(c.level_at(player.global_position)==5 and c.chart.is_known(5,there._near_floor(rooms[0 if host else 1].get_center())) and c.chart.share(5).x==1,"nur der eigene Raum auf der eigenen Karte")
	var mine: Dictionary = load("res://county_checkpoint.gd").character(player); c.chart.reset(); load("res://county_checkpoint.gd").restore_character(player,mine); player.teleport_on_foot(there.place(there._near_floor(rooms[0 if host else 1].get_center()))+Vector3.UP*0.95); check(c.chart.share(5).x==1,"eigene Karte steht im Spielstand der Figur")
	await meet("karte")
	if host:
		var gun: Dictionary = c.people.place(&"kanal_schuetze",5,player.global_position+Vector3(1.8,-0.92,1.8)); gun.data.calm = false
	check(await until(func(): return w.extras.all.values().any(func(r): return r.kind==&"kanal_schuetze" and is_instance_valid(r.actor) and r.actor.armed and r.actor.duty_weapon==&"machine_pistol")),"Schütze mit Waffe auf beiden Seiten")
	await meet("schuetze")
	if host:
		for record in c.people.locals(): w.extras.remove(record.id)
		for i in 30:
			if ev.start("trader",player,5): break
			await process_frame
	check(await until(func(): return ev.state.get("kind","")=="trader" and ev.marks(5).size()==1),"Händler auf beiden Karten")
	await meet("haendler")
	if not host:
		player.teleport_on_foot(ev.state.at+Vector3(0.9,0.95,0)); await create_timer(1.5).timeout; var before: int = w.market.account(guest).money
		var rows: Array = c.offers(player); check(rows.size()>=5,"Gast sieht die Ware"); c.act(player,rows[0].id); check(await until(func(): return w.market.account(guest).money<before,6.0),"Gast kauft ein")
	await meet("gekauft")
	if host: ev._finish(false); await create_timer(0.3).timeout; ev.start("dark",player,5)
	check(await until(func(): return ev.dark()),"Stromausfall bei beiden"); await create_timer(2.5).timeout; check(c._environment.ambient_light_energy<0.4 if c._inside==5 else true,"dunkel (%.2f)" % c._environment.ambient_light_energy)
	await meet("dunkel")
	if host: ev._finish(false)
	check(await until(func(): return ev.state.is_empty()),"Licht wieder an")
	await meet("ende"); await create_timer(0.5).timeout; print("failures: ",failures); quit(failures)
