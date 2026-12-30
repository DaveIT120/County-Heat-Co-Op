extends SceneTree
## Zwei Spieler: Sicherheitsgeräte stehen überall gleich, der Gast löst sie aus, wird getroffen und kann sie trennen. Aufruf wie brawl_coop.gd.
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
		network.create_server(28011,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",28011)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.security.gadgets.only = [&"plate",&"turret",&"shutter",&"drone"]
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	await create_timer(2.0).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	player.map_movement = true
	for body in w.players.get_children(): body.appearance = preload("res://county_profiles.gd").sanitize({"id":("a" if body.name==&"1" else "b").repeat(32),"name":"Spieler %s" % body.name})
	w.gangs.set_physics_process(false); w.fbi._wait = INF; w.villains._tick = INF; w.guests._tick = INF; w.population.set_physics_process(not host)
	var g: Node3D = w.security.gadgets; var s: Node3D = w.security
	var site: Node3D = null
	for candidate in w.city.buildings:
		if candidate.has_method("uses_generated_rooms") and candidate.uses_generated_rooms() and candidate.profile.difficulty>=6.0 and w.crime.viable(candidate) and g.choose(candidate,0,candidate.generated_floor(0)).size()==4: site = candidate; break
	var victim: CharacterBody3D = w.players.get_node(str(guest))
	player.teleport_on_foot(site.to_global(Vector3(0 if not host else 2,1.0,site.footprint.y*0.5+3.5)))
	check(await until(func(): return s._installed.has(site) and s._installed[site].has(0),10.0),"Haus ist ausgestattet"); await create_timer(2.0).timeout
	var kit := {}
	for data in s._installed[site][0].gadgets: kit[data.kind] = data
	print("PLÄTZE ",hash(s._installed[site][0].gadgets.map(func(d): return [d.kind,d.spot.at.snappedf(0.01)])))
	for camera in s._installed[site][0].cameras: s._disabled[camera.get_meta("action")] = INF
	if s._installed[site][0].laser: s._disabled[s._installed[site][0].laser.get_meta("action")] = INF
	for actor in s._staff.values(): actor.set_process(false); actor.set_physics_process(false)
	if host:
		s._disable_device(kit[&"drone"].action,INF); w.crime.put_on_mask(guest)
	check(await until(func(): return w.crime.masked(guest),6.0),"Gast trägt eine Maske"); await create_timer(1.0).timeout
	check(not s._device_active(kit[&"drone"].node),"zerstörte Drohne ist auf beiden Seiten aus")
	if not host: player.teleport_on_foot(kit[&"plate"].node.to_global(Vector3(0,0.95,-0.62)))
	check(await until(func(): return w.crime.wanted(guest)>0,10.0),"Gast löst die Druckplatte aus")
	if host: w.crime._state(guest).next_dispatch = 1e9; w.population._pending_units.clear()
	check(await until(func(): return g.alerts.has(String(site.name)),6.0),"Hausalarm auf beiden Seiten")
	check(await until(func(): return kit[&"shutter"].shut>=1.0,8.0),"Rollgitter schließt auf beiden Seiten")
	player.godmode = false
	if not host: player.teleport_on_foot(kit[&"turret"].node.to_global(Vector3(0.6,0.95,1.6)))
	if not host: check(await until(func(): return player.health<100,15.0),"Selbstschussanlage trifft den Gast (%d)" % player.health); player.godmode = true
	else: check(await until(func(): return kit[&"turret"].lock>1.3,15.0),"Anlage hat den Gast im Visier")
	if not host: player.teleport_on_foot(s._devices[kit[&"turret"].action].cable.global_position-Vector3.UP*0.2); await create_timer(0.8).timeout; s.begin_timed(kit[&"turret"].action); check(await until(func(): return is_instance_valid(g.game),4.0),"Minispiel öffnet beim Gast"); await create_timer(1.6).timeout; g._finish_game(kit[&"turret"].action,true,0,false)
	check(await until(func(): return not s._device_active(kit[&"turret"].node),12.0),"Gast trennt sie, beide sehen es")
	await create_timer(2.0).timeout
	print("failures: %d" % failures); quit(failures)
