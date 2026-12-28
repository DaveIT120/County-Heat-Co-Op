extends SceneTree
## Zwei Spieler: Verletzter, Hinrichtung durch den Gast, Leiche ohne Kopf und Tatort auf beiden Seiten. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27971,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27971)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	await create_timer(3.0).timeout
	var shooter: CharacterBody3D = w.players.get_node(str(guest))
	var spot := Vector3(0,1.0,40) if host else Vector3(3,1.0,14)
	player.teleport_on_foot(spot)
	await create_timer(1.5).timeout
	var population: Node3D = w.population
	preload("res://city_resident.gd").injure_chance = 1.0
	population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	if host:
		w.crime.put_on_mask(guest)
		var pose := Transform3D(Basis.IDENTITY,Vector3(3,0.1,12.4))
		population._spawn_cheat_npc(1,"civilian",pose,100)
		population._spawn_cheat_npc.rpc(1,"civilian",pose,100)
	check(await until(func(): return population._cheat_npcs.has(1) and w.crime.masked(guest)),"Opfer auf beiden Seiten")
	var actor: Node3D = population._cheat_npcs[1]
	await create_timer(1.0).timeout
	if host:
		var at: Vector3 = actor.global_position
		w.field_site._resolve_shot(guest,shooter.global_position+Vector3.UP*0.6,(shooter.global_position+Vector3.UP*0.6).direction_to(at+Vector3.UP),&"pistol",0.0,true)
	check(await until(func(): return actor.is_injured(),8.0),"verletzt auf beiden Seiten")
	await create_timer(0.6).timeout
	if not host:
		player.health = 60
		player._view_yaw = 0.0
		check(w.execution.target(player)==actor,"Gast sieht das Ziel")
		w.execution.request(player)
	check(await until(func(): return w.execution.active(guest),6.0),"Hinrichtung läuft auf beiden Seiten")
	check(await until(func(): return actor.health==0 and not w.execution.active(guest),8.0),"Opfer tot, Ablauf vorbei")
	var bodies := get_nodes_in_group("county_corpses")
	check(bodies.size()==1 and bodies[0].get_node_or_null("Head")==null,"Leiche ohne Kopf")
	check(await until(func(): return w.gore._scenes.size()==2 and w.bodies._bodies.size()==1,3.0),"Tatort und Leiche bekannt")
	if not host:
		check(player.health==110,"Gast bekommt Leben (%d)" % player.health)
		w.gore.request_clean(w.gore._scenes[0].id)
	check(await until(func(): return w.gore.clean_progress(guest)>=0.0,4.0),"Wischen sichtbar")
	check(await until(func(): return w.gore._scenes.all(func(s): return s.body!=""),8.0),"Blut weg auf beiden Seiten")
	var id: String = w.bodies._bodies.keys()[0]
	var body: Node3D = w.bodies._bodies[id].corpse
	if not host:
		player.teleport_on_foot(body.resting_place()+Vector3(0,0.9,0.8))
		await create_timer(0.6).timeout
		w.bodies.request_grab(id)
	check(await until(func(): return w.bodies.carried_by(guest)==id,6.0),"Gast trägt die Leiche")
	if not host:
		await create_timer(0.8).timeout
		player.teleport_on_foot(player.global_position+Vector3(6,0.2,5))
	await create_timer(2.0).timeout
	check(body.resting_place().distance_to(shooter.global_position)<1.5,"sie hängt auf beiden Seiten am Gast (%.2f m)" % body.resting_place().distance_to(shooter.global_position))
	if not host:
		w.bodies.request_release(false)
	check(await until(func(): return w.bodies.carried_by(guest)=="",6.0),"abgelegt")
	await create_timer(4.5).timeout
	check(body.resting_place().distance_to(shooter.global_position)<2.2 and body.resting_place().y<0.6,"liegt auf beiden Seiten beim Gast")
	# Arm ab: auf beiden Seiten, und er verblutet
	if host:
		var pose := Transform3D(Basis.IDENTITY,shooter.global_position+Vector3(2.5,-0.85,-2.5))
		population._spawn_cheat_npc(2,"police",pose,100)
		population._spawn_cheat_npc.rpc(2,"police",pose,100)
	check(await until(func(): return population._cheat_npcs.has(2),6.0),"Polizist auf beiden Seiten")
	var officer: Node3D = population._cheat_npcs[2]
	await create_timer(0.8).timeout
	if host:
		officer.wound_power = 3
		officer.wound_point = officer.to_global(Vector3(0.27,1.2,0))
		officer.receive_shot(40,shooter.global_position,guest,1.0,officer.wound_point)
		await create_timer(1.2).timeout
		officer.wound_power = 3
		officer.wound_point = officer.to_global(Vector3(-0.27,1.2,0))
		officer.receive_shot(40,shooter.global_position,guest,1.0,officer.wound_point)
	check(await until(func(): return is_instance_valid(officer) and officer.lost_arms==6,8.0),"beide Arme ab auf beiden Seiten")
	check(not officer.armed and not officer.body._arms[1].visible,"ohne Waffe, Arm unsichtbar")
	check(await until(func(): return not is_instance_valid(officer) or officer.health==0,12.0),"verblutet auf beiden Seiten")
	print("failures: ",failures)
	await create_timer(1.5).timeout
	quit(failures)
