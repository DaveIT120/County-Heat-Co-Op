extends SceneTree
## Zwei Spieler sehen denselben Verkehr, der Gast stiehlt ein Auto daraus. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR = gemeinsamer Ordner.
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
		network.create_server(27973,1)
		mp.multiplayer_peer = network
		FileAccess.open(flag,FileAccess.WRITE).store_line("ready")
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		if not await until(func(): return FileAccess.file_exists(flag),90.0): print("FAIL kein Host"); quit(2); return
		network.create_client("127.0.0.1",27973)
		mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id()))
	player.godmode = true
	var traffic: Node3D = w.population.road_traffic
	var share := OS.get_environment("CREW_TEST_DIR").path_join("traffic")
	await create_timer(3.0).timeout
	player.teleport_on_foot(Vector3(-138,1.1,26) if host else Vector3(-134,1.1,26))
	check(await until(func(): return traffic.rides.size()>=8,40.0),"Verkehr da (%d)" % traffic.rides.size())
	await create_timer(12.0).timeout
	if host:
		for i in 60:
			var lines := {}
			for id in traffic.rides:
				var car: Node3D = traffic.rides[id].car
				lines[str(id)] = [car.global_position.x,car.global_position.z,car.civilian_style,car.body_color.to_html(),traffic.rides[id].speed]
			var file := FileAccess.open(share+".tmp",FileAccess.WRITE)
			file.store_string(JSON.stringify(lines))
			file.close()
			DirAccess.rename_absolute(share+".tmp",share)
			await create_timer(0.1).timeout
	else:
		var worst := 0.0
		var same := 0
		var missing := 0
		var looks := true
		for i in 30:
			await create_timer(0.15).timeout
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(share))
			if not data is Dictionary:
				continue
			for id in data:
				var ride: Dictionary = traffic.rides.get(int(id),{})
				if ride.is_empty():
					missing += 1
					continue
				same += 1
				looks = looks and ride.car.civilian_style==data[id][2] and ride.car.body_color.to_html()==data[id][3]
				worst = maxf(worst,Vector2(ride.car.global_position.x-data[id][0],ride.car.global_position.z-data[id][1]).length())
		check(same>100 and missing<same/10,"gleiche Autos auf beiden Seiten (%d Vergleiche, %d fehlten)" % [same,missing])
		check(looks,"gleiche Modelle und Farben")
		check(worst<8.0,"gleiche Orte (höchstens %.1f m)" % worst)
	# Gast nimmt ein Auto
	await create_timer(5.0).timeout
	if not host:
		var taken: Node3D
		for attempt in 40:
			var slow: Array = traffic.rides.values().filter(func(ride): return ride.speed<0.4)
			if not slow.is_empty():
				taken = slow[0].car
				player.teleport_on_foot(taken.door_position()+Vector3.UP*0.6)
				await create_timer(0.25).timeout
				taken.request_control(&"enter_car")
				await create_timer(0.6).timeout
				if is_instance_valid(taken) and taken.driver_id==guest:
					break
			await create_timer(0.4).timeout
		check(is_instance_valid(taken) and taken.driver_id==guest and not taken.has_meta("parts"),"Gast sitzt am Steuer")
	else:
		check(await until(func(): return get_nodes_in_group("county_vehicle").any(func(car): return car.driver_id==guest),30.0),"Host sieht den Gast am Steuer")
	print("failures: ",failures)
	await create_timer(2.0).timeout
	quit(failures)
