extends SceneTree
## Zwei Spieler in Kurogane und in den Kanälen: Der Gast isst, findet Schlüssel, lernt, kämpft im Käfig und öffnet eine Leiter. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
	var friend: CharacterBody3D = w.players.get_node(str(other))
	w.vents._flank = INF; w.fbi._wait = INF; w.kuro._raid = 1e9
	var kuro: Node3D = w.kuro
	print("NETZ ",hash([kuro.venues.map(func(v): return v.at.snappedf(0.01)),kuro.key_spots.map(func(v): return v.snappedf(0.01))]))
	if host:
		w.market.accounts[guest] = {"money":9000,"xp":0}
		w.market._publish(guest,w.market.accounts[guest])
	var ramen: Dictionary = kuro.venues.filter(func(v): return v.kind=="ramen")[0]
	player.teleport_on_foot(ramen.front+Vector3.UP*1.0+(ramen.out*2.0 if host else Vector3.ZERO)); await create_timer(3.0).timeout
	if not host:
		player.health = 40; kuro.act(player,kuro.offers(player)[0].id); kuro._choose(1)
	check(await until(func(): return kuro.state.food==["Höllen-Miso-Ramen"],8.0),"Gericht des Gasts zählt für beide")
	if not host: check(await until(func(): return player.health>=90,4.0) and w.market.account(guest).money==9000-18,"Gast wird satt und bezahlt")
	await create_timer(1.0).timeout
	player.teleport_on_foot(kuro.key_spots[2]+Vector3(1.5 if host else 0.0,0.9,0)); await create_timer(2.0).timeout
	if not host: kuro.act(player,kuro.offers(player)[0].id)
	check(await until(func(): return kuro.state.keys==[2],8.0),"Schlüssel gefunden, beide wissen es"); await create_timer(1.0).timeout
	check(not kuro._keys.has(2),"und er liegt bei keinem mehr da")
	var dojo: Dictionary = kuro.venues.filter(func(v): return v.kind=="master_wind")[0]
	player.teleport_on_foot(dojo.front+Vector3.UP*1.0+(dojo.out*1.5 if host else Vector3.ZERO)); await create_timer(2.0).timeout
	if not host: kuro.ask("lesson",["master_wind"])
	check(await until(func(): return "wirbel" in kuro.state.styles,8.0),"Stil gelernt")
	if not host: w.brawl._take_style("wirbel")
	else: check(await until(func(): return w.brawl._styles_of.get(guest,"")=="wirbel",8.0),"Host kennt den Stil des Gasts")
	# Käfig: Gast tritt an
	player.teleport_on_foot(kuro.cage_at+Vector3(2.0 if host else 0.0,1.0,9.0)); await create_timer(2.5).timeout
	if not host: kuro.ask("cage",[])
	check(await until(func(): return not kuro.cage.is_empty(),8.0),"Käfig ist für beide besetzt")
	check(await until(func(): return w.brawl.fights.has(guest),15.0) and str(w.brawl.fights.get(guest,{}).get("name",""))=="Nudelarm Nobu","beide sehen den Kampf")
	if not host:
		await create_timer(1.0).timeout; w.brawl.heat = 1.0; w.brawl._wait = 0.0; player.global_position = w.brawl.fights[guest].foe.global_position+Vector3(0,0.95,1.3); var before: float = w.brawl.fights[guest].hp; await create_timer(0.3).timeout
		w.brawl.ember(); check(await until(func(): return not w.brawl.fights.has(guest) or float(w.brawl.fights[guest].hp)<before-25.0,5.0),"Glutschlag des Gasts trifft")
	else:
		await create_timer(5.0).timeout; w.brawl._end(guest,"won")
	check(await until(func(): return int(kuro.state.cage)==1,15.0),"Runde eins gewonnen")
	if host:
		await until(func(): return kuro.cage.get("phase","")=="fight",15.0); w.brawl._end(guest,"lost")
	check(await until(func(): return kuro.cage.is_empty(),25.0),"Käfig wieder frei"); await create_timer(1.5).timeout
	if not host: check(player.global_position.distance_to(kuro.cage_at)>8.0,"Gast steht wieder draußen")
	# Kanäle
	var canals: Node3D = w.canals
	print("NETZ2 ",hash([canals.plan(1).shafts.size(),canals.plan(3).ladder,canals.plan(3).cells]))
	canals.people._calm[guest] = INF; canals.people._calm[1] = INF
	if not host:
		var deep = canals.plan(3); player.teleport_on_foot(deep.place(deep.ladder[0])+Vector3.UP*0.95); await create_timer(2.0).timeout; canals.act(player,"ladder")
	check(await until(func(): return 3 in canals.opened,12.0),"Leiter zu Ebene 3 ist für beide offen")
	if host:
		var there = canals.plan(3); canals.people.place(&"kanal_ratte",3,there.place(there.somewhere(there.cell_of(friend.global_position),3,5))+Vector3.UP*0.03)
	check(await until(func(): return w.extras.of(&"kanal_ratte").size()>=1,8.0),"beide sehen den Rattenmenschen")
	await create_timer(3.0).timeout
	print("failures=",failures); quit(failures)
