extends SceneTree
## Zwei Spieler: Der Gast kauft Grundstück und Haus, baut, heuert Leute an, wird überfallen und ruft die Polizei. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27994,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27994)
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
	if host:
		w.market.accounts[guest] = {"money":900000,"xp":6000}
		w.market._publish(guest,w.market.accounts[guest])
	await until(func(): return w.market.account(guest).money==900000,10.0)
	# Grundstück
	if not host: w.purchase_home("plot_02")
	check(await until(func(): return w.property_owners.has("plot_02"),10.0),"Grundstück des Gasts bei beiden")
	var plot: Node3D = w.plots.sites["plot_02"]
	player.teleport_on_foot(plot.to_global(Vector3(2.0 if host else 0.0,1.2,plot.half-3))); await create_timer(3.0).timeout
	const Parts := preload("res://plot_parts.gd")
	var wall := Parts.fresh("wall",Vector3(0,0,2)); wall.holes = [["door",0.0,0.0,1.0,2.1,0]]
	if not host: w.plots.change("plot_02","put",[{901:wall}])
	check(await until(func(): return plot.parts.size()==1,10.0),"Wand steht bei beiden (%d)" % plot.parts.size())
	if host: w.plots.change("plot_02","put",[{902:Parts.fresh("wall",Vector3(6,0,2))}]); await create_timer(1.5).timeout
	check(plot.parts.size()==1,"Host darf ohne Erlaubnis nicht mitbauen")
	# Haus
	var key := ""
	for id in w.city.estate_listings:
		var house: Node3D = w.city.estate_listings[id]
		if house.get_meta("kind","")=="house" and house.uses_generated_rooms(): key = id; break
	if not host: w.purchase_home(key)
	check(await until(func(): return w.property_owners.has(key),10.0),"Haus gekauft")
	var site: Node3D = w.city.get_node(NodePath(key)); var middle: Vector3 = w.security._staff_spot(site,0,3,0)
	player.teleport_on_foot(middle+Vector3(0.0 if host else 0.6,0.95,0)); await create_timer(4.0).timeout
	var st: Node = w.staff
	if not host: st.ask("hire",key,0,{"role":"guard"}); st.ask("hire",key,0,{"role":"robot","model":"r_wache"}); st.ask("hire",key,0,{"role":"bodyguard"})
	elif st.homes(1).has(key): check(false,"Host verwaltet fremdes Haus")
	check(await until(func(): return st.of(key).size()==3,10.0),"drei Leute bei beiden")
	check(await until(func(): return w.extras.of(&"staff").size()==3,20.0),"drei Figuren bei beiden (%d)" % w.extras.of(&"staff").size())
	if not host: st.ask("look",key,st.of(key)[0].id,{"name":"Gastwache","look":{"cut":5,"beard":2},"outfit":{},"dyes":{}}); st.ask("point",key,st.of(key)[0].id,{"at":middle,"turn":0.0}); st.ask("mode",key,st.of(key)[0].id,{"mode":"stand"})
	check(await until(func(): return st.of(key)[0].name=="Gastwache" and st.of(key)[0].points.size()==1 and w.extras.of(&"staff").any(func(r): return r.actor.profile.owner=="Gastwache"),15.0),"Gast ändert Aussehen und Posten")
	await create_timer(3.0).timeout
	if host: w.raids.start(key,"gang",3)
	check(await until(func(): return w.raids.active.has(key) and w.extras.of(&"raider").size()==3,15.0),"Bande bei beiden zu sehen")
	check(await until(func(): return w.raids.active.get(key,{}).get("alarm",false) or not w.raids.active.has(key),60.0),"Alarm bei beiden")
	if not host and w.raids.active.has(key):
		check(w.raids.can_call(guest,key),"Gast kann Polizei rufen"); w.raids.call_police(key); w.open_people(key); await create_timer(0.5).timeout; w._show_panel(null)
	check(await until(func(): return not w.raids.active.has(key),130.0),"Überfall vorbei bei beiden")
	await create_timer(4.0).timeout
	print("failures=",failures); quit(failures)
