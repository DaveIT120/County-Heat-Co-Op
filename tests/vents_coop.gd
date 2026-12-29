extends SceneTree
## Zwei Spieler: Lüftung, Beamter im Schacht, FBI-Sprungtritt, Motorrad. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27987,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27987)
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
	w.vents._flank = INF; w.fbi._wait = INF
	# Gast kriecht in die Lüftung
	var Plan = load("res://vent_plan.gd")
	var site: Node3D = w.city.buildings.filter(func(s): return Plan.has(s) and s.get_meta("kind","")=="house" and s.storeys>=1)[0]
	var list: Array = Plan.spots(site,0); var index := -1
	for i in list.size(): if list[i].low and not list[i].outside and not Plan.welded(site,0,i): index = i
	print("NETZ ",hash([list.map(func(s): return [s.at.snappedf(0.01),s.low]),Plan.level(site,0).edges.keys(),Plan.level(site,1).edges.keys()]))
	var pose: Transform3D = site.global_transform*Plan.pose(site,0,list[index])
	player.teleport_on_foot(Vector3(pose.origin.x,site.global_position.y+1.0,pose.origin.z)+pose.basis.z*(1.0 if not host else 2.4)); await create_timer(4.0).timeout
	player._view_yaw = atan2(pose.basis.z.x,pose.basis.z.z)
	if not host: await create_timer(0.3).timeout; w.vents.perform(player,"enter")
	else:
		check(await until(func(): return not w.vents._cuts.is_empty(),6.0),"Host sieht den Gast hineinkriechen")
	var crawler: CharacterBody3D = friend if host else player
	check(await until(func(): return w.vents.inside(crawler.global_position),8.0),"Gast ist im Schacht"); await create_timer(1.5).timeout
	check(w.vents.site_at(crawler.global_position)==site and w.vents.nets.size()==1 and crawler.prone>0.8,"richtiges Haus, liegt auf beiden Seiten"); check(w.vents.loose.size()==1,"das Gitter ist auf beiden Seiten lose")
	# Beamter im Schacht jagt den Gast
	if host:
		w.crime._confirm(guest,crawler.global_position); w.crime._state(guest).next_dispatch = 1e9; await create_timer(0.3).timeout
		check(not w.vents._send_flanker(true).is_empty(),"Streife im Schacht")
	check(await until(func(): return w.extras.of(&"vent_cop").size()==1,6.0),"beide sehen die Streife"); await create_timer(3.0).timeout
	var cop: Node3D = w.extras.of(&"vent_cop")[0].actor
	check(w.vents.inside(cop.global_position) and cop.low>0.5,"sie kriecht")
	if host: w.extras.remove(w.extras.of(&"vent_cop")[0].id)
	else:
		await create_timer(1.0).timeout; var grill: Dictionary = Plan.level(site,0).grills.filter(func(g): return not Plan.welded(site,0,list.find(g.spot)))[0]; player.teleport_on_foot(w.vents.point(site,0,grill.node)+Vector3.UP*0.92); await create_timer(0.5).timeout; w.vents.perform(player,"peek"); await create_timer(0.5).timeout; w.vents.climb_out()
	check(await until(func(): return not w.vents.inside(crawler.global_position),10.0),"Gast ist wieder draußen"); await create_timer(1.5).timeout
	# FBI tritt den Gast um
	var spot: Dictionary = w.characters.sidewalk(Vector2(0,60)); var side := Vector3(spot.direction.x,0,spot.direction.y)
	player.teleport_on_foot(spot.at+side*(0.0 if not host else 14.0)+Vector3.UP*0.95); await create_timer(2.5).timeout
	if host: w.crime._confirm(guest,crawler.global_position); w.crime._state(guest).next_dispatch = 1e9; w.fbi.spawn(w.population._ground(Vector2(spot.at.x,spot.at.z)+Vector2(side.x,side.z)*6.0),crawler)
	var marked := func() -> bool:
		if host: w.crime._confirm(guest,crawler.global_position)
		return w.tumble.active(guest)
	check(await until(marked,20.0),"Sprungtritt wirft den Gast auf beiden Seiten um")
	check(await until(func(): return w.brawl.fights.has(guest),15.0),"danach schlägt er auf beiden Seiten sichtbar zu"); await create_timer(0.8).timeout
	if host:
		w.brawl._end(guest,""); for r in w.extras.of(&"fbi_ghost"): w.extras.remove(r.id)
		w.crime._state(guest).stars = 0
	await create_timer(2.0).timeout
	# Motorrad
	if not host: player.teleport_on_foot(w.population._ground(Vector2(spot.at.x,spot.at.z))+Vector3.UP*0.95); await create_timer(1.0).timeout; w.population.fleet.request_cheat_spawn.rpc_id(1,"motorbike")
	check(await until(func(): return get_nodes_in_group("two_wheeler").any(func(b): return b.name.contains("Cheat")),10.0),"Motorrad bei beiden"); await create_timer(1.0).timeout
	var bikes := get_nodes_in_group("two_wheeler").filter(func(b): return b.name.contains("Cheat")); var bike: Node3D = bikes[0]
	if not host: player.teleport_on_foot(bike.door_position()); await create_timer(0.8).timeout; bike.request_control(&"enter_car")
	check(await until(func(): return bike.driver_id==guest and crawler.car_pose>0.9,8.0),"Gast sitzt auf"); await create_timer(0.8).timeout
	check(absf(crawler.model._thighs[0].rotation.x)>0.5,"Haltung auf dem Sattel")
	if host: bike._damage(12.0,1.0)
	check(await until(func(): return w.tumble.active(guest),5.0),"Sturz auf beiden Seiten zu sehen"); check(await until(func(): return not w.tumble.active(guest) and crawler.car_pose<0.05,10.0),"steht wieder")
	print("failures: %d" % failures)
	await create_timer(3.0).timeout
	quit(failures)
