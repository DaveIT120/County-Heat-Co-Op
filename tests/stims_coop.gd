extends SceneTree
## Zwei Spieler: Weckruf hebt einen toten Mitspieler auf, Verstecken sehen beide gleich, Gast kauft seine Sterne ab. Aufruf wie brawl_coop.gd.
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
		network.create_server(28017,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",28017)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = false
	await create_timer(2.0).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	player.map_movement = true
	for body in w.players.get_children(): body.appearance = preload("res://county_profiles.gd").sanitize({"id":("a" if body.name==&"1" else "b").repeat(32),"name":"Spieler %s" % body.name})
	w.gangs.set_physics_process(false); w.fbi._wait = INF; w.villains._tick = INF; w.population.set_physics_process(false)
	var storage := preload("res://county_body_storage.gd"); var h: Node3D = w.hideout; var mate: CharacterBody3D = w.players.get_node(str(other))
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var ground: Vector3 = w.population._ground(f.point); var box := storage.build(w,"dumpster","coop_box",ground,0.0)
	if host: player.gear.inventory.add(&"stim_revive",1)
	player._view_yaw = 0.0
	player.teleport_on_foot(ground+Vector3(0 if not host else 1.6,0.97,1.4 if not host else 2.0)); await create_timer(1.5).timeout
	check(player.global_position.distance_to(mate.global_position)<4.0,"beide stehen beisammen")
	# Weckruf
	if not host:
		check(await until(func(): return w.stims.can_wake(other),6.0),"Gast weiß: der andere hat einen Weckruf")
		player.apply_damage(900,player.global_position+Vector3.FORWARD)
		check(player.health<=0,"Gast ist tot"); await create_timer(1.0).timeout
	else:
		check(await until(func(): return w.stims.down(guest),15.0),"Host sieht den Toten"); await create_timer(1.5).timeout
		player.gear._picks[2] = &"stim_revive"; check(player.gear.use_medicine() and player.gear.caring(),"Host setzt die Spritze")
	check(await until(func(): return not w.stims.down(guest) and (host or player.health>0),12.0),"wieder auf den Beinen (%d)" % (mate if host else player).health); await create_timer(1.0).timeout
	check((mate if host else player).global_position.distance_to(ground)<4.5 and (host or player.camera.current or player.third_person_camera.current),"steht dort, wo er lag, und kann weiterspielen")
	if host: check(player.gear.inventory.count(&"stim_revive")==0,"Spritze verbraucht")
	w.market.accounts[guest] = {"money":5000,"xp":0}
	check(mate.model.visible or not host,"aufgeweckter Mitspieler ist zu sehen"); check(get_nodes_in_group("county_corpses").filter(func(c): return c.has_meta("fallen_player")).is_empty(),"seine Leiche ist weg"); check(host or not w.wounds._shade.visible and w.wounds._watching<0.0 and player.hud.visible,"Vorhang ist offen")
	# Verstecken
	if not host:
		player.teleport_on_foot(ground+Vector3(0,0.97,1.4)); player._view_yaw = 0.0; await create_timer(0.6).timeout; h._search = 0; h.request(player)
	check(await until(func(): return h.hides(guest),8.0),"beide wissen: der Gast steckt im Container"); await create_timer(1.0).timeout
	if host:
		check(not mate.model.visible and mate.global_position.distance_to(ground)<1.2,"Host sieht ihn nicht mehr")
		player.teleport_on_foot(ground+Vector3(0,0.97,1.5)); player._view_yaw = 0.0; await create_timer(0.6).timeout; h._search = 0; print("   Behälter ",h.near(player)," belegt ",h.near(player) and h.occupied())
		await create_timer(1.0).timeout; w.crime.put_on_mask(guest); w.crime._confirm(guest,mate.global_position,2);
	else:
		check(h._screen.visible and h._camera.current,"Gast schaut hinaus")
		check(await until(func(): return player.hud._chase>0.0,10.0),"Gast sieht die Verfolgungsuhr (%.0f)" % player.hud._chase); check(h.hides(guest),"bleibt versteckt")
		await create_timer(1.0).timeout; h.leave()
	check(await until(func(): return not h.hides(guest),12.0),"wieder draußen, auf beiden Seiten"); await create_timer(1.0).timeout
	check((mate if host else player).model.visible or not host,"Host sieht ihn wieder")
	# Freikaufen
	if not host: w.crime.request_bribe()
	check(await until(func(): return w.crime.wanted(guest)==0,8.0),"Sterne abgekauft"); await create_timer(0.6).timeout
	check(w.market.account(guest).money<5000,"bezahlt (noch $%d)" % w.market.account(guest).money)
	await create_timer(2.0).timeout
	print("failures: ",failures); quit(failures)
