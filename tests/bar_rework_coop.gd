extends SceneTree

var network := ENetMultiplayerPeer.new()

func _initialize():
	run.call_deferred()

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
		var result := network.create_server(27979,1,2)
		if result!=OK:
			push_error("Server creation: %s" % error_string(result))
			quit(2)
			return
		mp.multiplayer_peer = network
		FileAccess.open(rendezvous.path_join("ready"),FileAccess.WRITE).store_line("ready")
		world.motion_peer = await mp.peer_connected
	else:
		var result := network.create_client("127.0.0.1",27979,2)
		if result!=OK:
			quit(2)
			return
		mp.multiplayer_peer = network
		await mp.connected_to_server
		world.motion_peer = 1
	var id := mp.get_unique_id()
	for peer: int in [id,world.motion_peer]:
		world.players.add_child(world._make_player(peer))
	world.in_game = true
	world._show_panel(null)
	var player := world.players.get_node(str(id)) as CharacterBody3D
	var other := world.players.get_node(str(world.motion_peer)) as CharacterBody3D
	var bar: Node3D = world.bar
	player.teleport_on_foot(bar.outside)
	player.set_physics_process(false)
	if host:
		await create_timer(0.65).timeout
	for pass_index in 2:
		if host and pass_index==1:
			await create_timer(0.45).timeout
		bar.use(player,true)
		var frames := 0
		while bar.transitioning() and frames<120:
			bar.tick_player(player,0.25)
			frames+=1
			await process_frame
		if not bar.contains(player.global_position) or bar._exit.get_meta("bar_state")!=0:
			print("FAIL local entry cycle ",pass_index)
			quit(1)
			return
		for i in 1560:
			if bar.contains(other.global_position):
				break
			await physics_frame
		if not bar.contains(other.global_position):
			print("FAIL remote entry cycle ",pass_index)
			quit(1)
			return
		FileAccess.open(rendezvous.path_join("inside_%s_%d" % [host,pass_index]),FileAccess.WRITE).store_line("inside")
		for i in 1560:
			if FileAccess.file_exists(rendezvous.path_join("inside_%s_%d" % [not host,pass_index])):
				break
			await physics_frame
		print("PASS both clients in the bar with closed door, cycle ",pass_index)
		if not host and pass_index==1:
			await create_timer(0.45).timeout
		bar.use(player,false)
		frames = 0
		while bar.transitioning() and frames<120:
			bar.tick_player(player,0.25)
			frames+=1
			await process_frame
		if player.global_position.distance_to(bar.outside)>0.3 or bar._entry.get_meta("bar_state")!=0:
			print("FAIL local exit cycle ",pass_index)
			quit(1)
			return
		for i in 1560:
			if other.global_position.distance_to(bar.outside)<3.0:
				break
			await physics_frame
		if other.global_position.distance_to(bar.outside)>=3.0:
			print("FAIL remote exit cycle ",pass_index)
			quit(1)
			return
		print("PASS both clients exit to the house, cycle ",pass_index)
		await create_timer(0.65).timeout
	await create_timer(0.8).timeout
	quit()
