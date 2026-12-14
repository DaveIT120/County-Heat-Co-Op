extends SceneTree
## Koop-Test der Bar-Figuren: Gast heißt Dowompi, nimmt per RPC an, Host sichert Beute,
## Gast liefert bei Vesper ab, Host wechselt die Besetzung.
## BAR_TEST_DIR auf denselben leeren Ordner setzen, zuerst Host, dann Gast starten:
## godot --headless --path . --script res://tests/bar_cast_coop.gd -- host
## godot --headless --path . --script res://tests/bar_cast_coop.gd -- guest
const C := preload("res://underground_bar_config.gd")
var network := ENetMultiplayerPeer.new()
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func wait_for(condition: Callable, frames := 1500) -> bool:
	for i in frames:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func run():
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(world._connected)
	mp.peer_connected.disconnect(world._configure_link)
	var host := "host" in OS.get_cmdline_user_args()
	var rendezvous := OS.get_environment("BAR_TEST_DIR")
	if host:
		if network.create_server(27979, 1, 2)!=OK:
			quit(2)
			return
		mp.multiplayer_peer = network
		FileAccess.open(rendezvous.path_join("ready"), FileAccess.WRITE).store_line("ready")
		world.motion_peer = await mp.peer_connected
	else:
		if network.create_client("127.0.0.1", 27979, 2)!=OK:
			quit(2)
			return
		mp.multiplayer_peer = network
		await mp.connected_to_server
		world.motion_peer = 1
	var id := mp.get_unique_id()
	for peer: int in [id, world.motion_peer]:
		world.players.add_child(world._make_player(peer))
	world.in_game = true
	world._show_panel(null)
	var player := world.players.get_node(str(id)) as CharacterBody3D
	var cast: Node3D = world.bar.cast
	cast.wander = false
	while not cast.roster().has("rosalie"):
		cast.shift += 1
	cast._spawn_roster()
	var dealer_id: String = cast.roster()[0]
	if host:
		world.players.get_node(str(world.motion_peer)).appearance = {"name":"Dowompi"}
		player.appearance = {"name":"Host"}
		player.teleport_on_foot(cast.member("vesper").stand_point()+Vector3.UP*C.RIDER_CENTER+Vector3(0.8,0,0))
		cast.sync_peer(world.motion_peer)
		check(cast.is_darling(world.motion_peer) and not cast.is_darling(1), "Host erkennt den Gast Dowompi als Darling")
		check(await wait_for(func(): return not cast.active.is_empty(), 4000), "Host erhält den Auftrag des Gasts")
		cast.loot_taken(cast.target(cast.active))
		check(await wait_for(func(): return cast.active.is_empty(), 4000), "Gast liefert bei Vesper ab")
		check(world.market.account(1).money>200, "Host bekommt seinen Anteil")
		FileAccess.open(rendezvous.path_join("paid"), FileAccess.WRITE).store_line("paid")
		await wait_for(func(): return FileAccess.file_exists(rendezvous.path_join("rotate")), 4000)
		cast.rotate_roster()
		await wait_for(func(): return FileAccess.file_exists(rendezvous.path_join("guest_done")), 4000)
	else:
		player.teleport_on_foot(cast.member(dealer_id).stand_point()+Vector3.UP*C.RIDER_CENTER)
		check(await wait_for(func(): return cast.is_darling(id)), "Gast weiß, dass er Darling ist")
		cast.open(cast.member(dealer_id).action, player)
		check(await wait_for(func(): return cast.offers.get(dealer_id, []).size()==2), "Gast sieht zwei Aufträge von %s" % dealer_id)
		var chosen: Dictionary = cast.offers[dealer_id][1]
		cast.request(&"accept", dealer_id, 1)
		check(await wait_for(func(): return cast.active.get("id","")==chosen.id), "Annahme läuft über den Host")
		check(world.waypoints.marker.distance_to(Vector2(chosen.x, chosen.z))<0.5, "Gast bekommt den Wegpunkt")
		check(await wait_for(func(): return cast.active.get("looted", false), 4000), "Gast sieht die gesicherte Beute")
		world._show_panel(null)
		player.teleport_on_foot(cast.member("vesper").stand_point()+Vector3.UP*C.RIDER_CENTER)
		await create_timer(0.6).timeout
		var before: int = world.market.account(id).money
		cast.request(&"turn_in", "vesper")
		check(await wait_for(func(): return world.market.account(id).money==before+int(chosen.reward)), "Gast wird bei Vesper ausgezahlt (+$%d)" % int(chosen.reward))
		world._show_panel(null)
		player.teleport_on_foot(cast.member("rosalie").stand_point()+Vector3.UP*C.RIDER_CENTER)
		await create_timer(0.6).timeout
		cast.open(cast.member("rosalie").action, player)
		var labels := []
		for button in cast._options.get_children():
			labels.append(button.text)
		check(labels.has("Wie geht's dir, Rosalie?") and labels.has("Hast du was für mich?"), "Gast sieht Darling-Optionen bei Rosalie")
		before = world.market.account(id).money
		cast.request(&"gift", "rosalie")
		check(await wait_for(func(): return world.market.account(id).money==before+cast.GIFT), "Darling-Geschenk kommt beim Gast an")
		var old: Array = cast.roster()
		var old_shift: int = cast.shift
		FileAccess.open(rendezvous.path_join("rotate"), FileAccess.WRITE).store_line("rotate")
		check(await wait_for(func(): return cast.shift==old_shift+1, 4000), "Besetzungswechsel des Hosts kommt beim Gast an")
		var present := true
		for dealer in cast.roster():
			present = present and cast.members.has(dealer)
		check(present and cast.members.size()==4, "Gast zeigt die neue Besetzung %s (vorher %s)" % [cast.roster(), old])
		FileAccess.open(rendezvous.path_join("guest_done"), FileAccess.WRITE).store_line("done")
	print("FINISH %d" % failures)
	await create_timer(0.5).timeout
	quit(failures)
