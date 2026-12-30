extends SceneTree
## Zwei Spieler: Sprachchat: der Gast redet, der Host hört ihn je nach Abstand, Wand und Einstellung; Bewohner hören ihn auch. Aufruf wie brawl_coop.gd.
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
	player.godmode = true
	await create_timer(2.0).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	player.map_movement = true
	for body in w.players.get_children(): body.appearance = preload("res://county_profiles.gd").sanitize({"id":("a" if body.name==&"1" else "b").repeat(32),"name":"Spieler %s" % body.name})
	w.gangs.set_physics_process(false); w.fbi._wait = INF; w.villains._tick = INF; w.guests._tick = INF; w.population.set_physics_process(not host)
	var c: Node = w.voice; c.reset_options(); var s: Node3D = w.security
	var gast: CharacterBody3D = w.players.get_node(str(guest)); var wirt: CharacterBody3D = w.players.get_node("1")
	check(await until(func(): return c._mic!=null,5.0),"Mikrofon läuft, sobald jemand da ist")
	var field := Vector3(0,1.0,0)
	for site in w.city.buildings:
		if site.has_method("uses_generated_rooms"): field = site.to_global(Vector3(0,1.0,site.footprint.y*0.5+5.0)); break
	player.teleport_on_foot(field+Vector3(0 if host else 2,0,0)); await create_timer(2.0).timeout
	var tone := AudioStreamWAV.new(); tone.format = AudioStreamWAV.FORMAT_16_BITS; tone.mix_rate = 16000; var data := PackedByteArray(); data.resize(32000)
	for i in 16000: data.encode_s16(i*2,int(12000*(sin(TAU*160*i/16000.0)*0.6+sin(TAU*900*i/16000.0)*0.4)))
	tone.data = data; tone.loop_mode = AudioStreamWAV.LOOP_FORWARD; tone.loop_end = 16000
	var dir := OS.get_environment("CREW_TEST_DIR"); var done := func(n): return FileAccess.file_exists(dir.path_join("step%d" % n))
	var say := func(n): FileAccess.open(dir.path_join("step%d" % n),FileAccess.WRITE).store_line("x")
	if not host:
		check(not c.talking,"ohne Taste stumm"); await create_timer(0.8).timeout; say.call(0)
		await until(func(): return done.call(1),20.0); c._mic.stream = tone; c._mic.play(); c.force_key = true; await create_timer(1.0).timeout; check(c.talking and c.level_db>-30.0,"Gast redet (%.0f dB)" % c.level_db); say.call(2)
		await until(func(): return done.call(3),30.0); player.teleport_on_foot(field+Vector3(17,0,0)); await create_timer(1.5).timeout; say.call(4)
		await until(func(): return done.call(5),30.0); player.teleport_on_foot(field+Vector3(0,0,200)); await create_timer(1.5).timeout; say.call(6)
		await until(func(): return done.call(7),30.0); c.set_option("noise",false); await create_timer(1.0).timeout; say.call(8)
		await until(func(): return done.call(9),30.0); c.set_option("noise",true); await create_timer(1.0).timeout; say.call(10)
		await until(func(): return done.call(11),30.0); check(c.heard>0.0,"Gast sieht „Zu laut“"); c.force_key = false; await create_timer(1.0).timeout; check(not c.talking,"Taste los: stumm"); say.call(12)
	else:
		await until(func(): return done.call(0),30.0); check(not c.speakers.has(guest),"nichts empfangen ohne Taste"); say.call(1)
		await until(func(): return done.call(2),30.0); check(c.speaking(guest) and c.speakers[guest].volume>0.9,"Host hört den Gast laut (%.2f)" % c.speakers[guest].volume)
		var bus := AudioServer.get_bus_index(c.speakers[guest].bus); var peak := -200.0
		for i in 40: await process_frame; peak = maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
		check(peak>-35.0,"es kommt wirklich Ton heraus (%.0f dB)" % peak); var got: int = c.speakers[guest].got; await create_timer(2.0).timeout; check(c.speakers[guest].got-got>40,"%d Pakete in 2 s" % (c.speakers[guest].got-got))
		check(c._ducking>0.2,"Spiel wird leiser"); c.set_person(guest,100,true); await create_timer(0.6).timeout; check(not c.speaking(guest),"stumm schalten wirkt"); c.set_person(guest,100,false)
		say.call(3); await until(func(): return done.call(4),30.0); var far: float = c.speakers[guest].volume; check(far<0.7 and far>0.0,"17 m weiter: leiser (%.2f)" % far)
		say.call(5); await until(func(): return done.call(6),30.0); check(c.speakers[guest].volume<0.01,"200 m weiter: nichts"); c.set_option("everywhere",true); await create_timer(0.5).timeout; check(c.speakers[guest].volume>0.9,"außer man will es"); c.set_option("everywhere",false)
		w.crime.put_on_mask(guest);
		say.call(7); await until(func(): return done.call(8),30.0); c._noise_next.clear(); await create_timer(1.5).timeout; check(c._noise_next.is_empty(),"abgeschaltet: Bewohner hören nichts")
		say.call(9); await until(func(): return done.call(10),30.0); check(c._noise_next.has(guest),"eingeschaltet: der Host meldet den Lärm im Haus"); say.call(11)
		await until(func(): return done.call(12),30.0); await create_timer(0.5).timeout; check(not c.speaking(guest),"Gast ist still")
	c.reset_options(); await create_timer(1.5).timeout
	print("failures: %d" % failures); quit(failures)
