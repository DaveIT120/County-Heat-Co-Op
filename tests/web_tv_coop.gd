extends SceneTree
## Zwei Spieler vor demselben Fernseher, echter Browser gegen den nachgebauten Player. Aufruf mit "-- host" und "-- guest", CREW_TEST_DIR, GDCEF_DIR, TV_VIDEO.
const Mock := preload("res://tests/web_tv_mock.gd")
var failures := 0
var network := ENetMultiplayerPeer.new()
var dir := OS.get_environment("CREW_TEST_DIR")
var who := "host" if "host" in OS.get_cmdline_user_args() else "guest"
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
## Beide warten aufeinander.
func meet(step: String) -> void:
	FileAccess.open(dir.path_join("%s_%s" % [step,who]),FileAccess.WRITE).store_line("x")
	if not await until(func(): return FileAccess.file_exists(dir.path_join("%s_%s" % [step,"guest" if who=="host" else "host"])),90.0): check(false,"Treffpunkt %s" % step)
## Schreibt die eigene Stelle mit gemeinsamer Uhr auf und vergleicht mit der des anderen.
func compare(tv: Node3D, step: String) -> void:
	if tv.page.get("video","")=="": check(false,step+": kein Bild"); return
	await meet(step)
	var stand := {"video":tv.page.get("video",""),"zero":Time.get_unix_time_from_system()-float(tv.page.get("pos",0.0))-(Time.get_ticks_msec()*0.001-float(tv.page.get("at",0.0)))}
	var file := FileAccess.open(dir.path_join("%s_wert_%s" % [step,who]),FileAccess.WRITE); file.store_var(stand); file.close()
	await meet(step+"_b")
	var theirs: Dictionary = FileAccess.open(dir.path_join("%s_wert_%s" % [step,"guest" if who=="host" else "host"]),FileAccess.READ).get_var()
	check(stand.video==theirs.video and absf(stand.zero-theirs.zero)<2.8,"%s: gleiches Video %s/%s, Abstand %.2f s" % [step,stand.video,theirs.video,absf(stand.zero-theirs.zero)])
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected)
	mp.peer_connected.disconnect(w._configure_link)
	var host := who=="host"
	if host:
		network.create_server(27991,1); mp.multiplayer_peer = network
	await meet("start")
	if host:
		if not await until(func(): return not mp.get_peers().is_empty(),90.0): print("FAIL kein Gast"); quit(2); return
	else:
		network.create_client("127.0.0.1",27991); mp.multiplayer_peer = network
		if not await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED): print("FAIL keine Verbindung"); quit(2); return
	var other: int = mp.get_peers()[0] if host else 1
	w.motion_peer = other
	for id in [mp.get_unique_id(),other]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var guest: int = other if host else mp.get_unique_id()
	var player: CharacterBody3D = w.players.get_node(str(mp.get_unique_id())); player.godmode = true
	await create_timer(2.0).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.kuro._raid = 1e9
	player.map_movement = true
	for body in w.players.get_children(): body.appearance = preload("res://county_profiles.gd").sanitize({"id":("a" if body.name==&"1" else "b").repeat(32),"name":"Spieler %s" % body.name})
	if host:
		w.market.accounts[guest] = {"money":900000,"xp":6000}; w.market._publish(guest,w.market.accounts[guest])
	await until(func(): return w.market.account(guest).money==900000,10.0)
	var key := ""
	for id in w.city.estate_listings:
		var house: Node3D = w.city.estate_listings[id]
		if house.get_meta("kind","")=="house" and house.uses_generated_rooms(): key = id; break
	if not host: w.purchase_home(key)
	check(await until(func(): return w.property_owners.has(key),10.0),"Haus gehört dem Gast")
	var site: Node3D = w.city.get_node(NodePath(key)); var middle: Vector3 = w.security._staff_spot(site,0,3,0)
	var home := middle+Vector3(0.0 if host else 0.6,0.95,0)
	player.teleport_on_foot(home); await create_timer(3.0).timeout
	if host: w.property_owners[key].furniture = [{"item":"tv","at":middle-Vector3(0,0,1.2),"yaw":0.0,"built":-9.0,"id":77}]; w.furniture._sync()
	check(await until(func(): return get_nodes_in_group("home_furniture").any(func(n): return n.get_meta("furniture_id",0)==77),15.0),"Fernseher steht bei beiden")
	var tv: Node3D = w.web_tv; tv.Addon.keep("gpu",false); Mock.arm(tv)
	var tube := func() -> Dictionary: return w.home_use.find_entry(key,77).get("tube",{})
	var plays := func(video: String) -> bool: return tv.page.get("state",-1)==1 and tv.page.get("video","")==video
	await meet("bereit")
	if not host: tv.order(key,77,"set",{"list":"PLabc","video":""})
	check(await until(func(): return plays.call("aaaaaaaaaaa"),60.0),"Gast legt eine Playlist auf, beide sehen sie")
	await create_timer(9.0).timeout
	check(tv.leading()==(tv._lead==mp.get_unique_id()) and tv._lead!=0,"Taktgeber bekannt: %d" % tv._lead)
	await compare(tv,"gleich")
	if host: tv.order(key,77,"next")
	check(await until(func(): return plays.call("bbbbbbbbbbb"),15.0),"Host springt weiter, beide beim zweiten Video")
	await create_timer(9.0).timeout; await compare(tv,"weiter")
	# Einer hängt hinterher (Werbung, langsames Netz)
	if not tv.leading(): tv._do("seek(1)")
	await create_timer(9.0).timeout; await compare(tv,"aufgeholt")
	if host: tv.order(key,77,"pause")
	check(await until(func(): return tv.page.get("state",-1)==2,10.0),"Pause bei beiden")
	await meet("pause")
	if not host: tv.order(key,77,"play")
	check(await until(func(): return tv.page.get("state",-1)==1,10.0),"weiter bei beiden")
	# Der Taktgeber geht weg, der andere übernimmt; später kommt er zurück
	await meet("weg"); var led: bool = tv.leading()
	if led: player.teleport_on_foot(home+Vector3(0,0,40)); await create_timer(1.0).timeout
	await create_timer(7.0).timeout
	check(tv.page.get("state",-1)==2 if led else tv.leading(),"Taktgeber weg: %s" % ("Bild hält an" if led else "der andere übernimmt"))
	await meet("zurueck")
	if led: player.teleport_on_foot(home)
	await create_timer(11.0).timeout; await compare(tv,"zurück")
	# Neue Adresse vom Host, dann aus
	if host: tv.order(key,77,"set",{"list":"","video":"ccccccccccc"})
	check(await until(func(): return plays.call("ccccccccccc"),15.0),"neues Video vom Host")
	await create_timer(8.0).timeout; await compare(tv,"neu")
	if not host: tv.order(key,77,"off")
	check(await until(func(): return not is_instance_valid(tv.view),10.0),"aus bei beiden")
	await meet("ende"); await create_timer(1.0).timeout
	print("failures=",failures); quit(failures)
