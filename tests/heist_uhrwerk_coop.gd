extends SceneTree

const Quest := preload("res://heist_central/heist_quest.gd")
var network := ENetMultiplayerPeer.new()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ",message)
	if not ok:
		failures += 1


func wait_until(condition: Callable,timeout := 34.0) -> bool:
	var deadline := Time.get_ticks_msec()+roundi(timeout*1000)
	while Time.get_ticks_msec()<deadline:
		if condition.call():
			return true
		await process_frame
	return false


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(world._connected)
	mp.peer_connected.disconnect(world._configure_link)
	var host := "host" in OS.get_cmdline_user_args()
	var rendezvous := OS.get_environment("UHRWERK_TEST_DIR")
	if host:
		var result := network.create_server(27968,1)
		if result!=OK:
			print("FAIL server socket ",error_string(result))
			quit(2)
			return
		mp.multiplayer_peer = network
		FileAccess.open(rendezvous.path_join("ready"),FileAccess.WRITE).store_line("ready")
		check(await wait_until(func(): return not mp.get_peers().is_empty(),85.0),"host accepted guest")
		if mp.get_peers().is_empty():
			quit(2)
			return
	else:
		if not await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("ready")),85.0):
			quit(2)
			return
		var result := network.create_client("127.0.0.1",27968)
		if result!=OK:
			print("FAIL client socket ",error_string(result))
			quit(2)
			return
		mp.multiplayer_peer = network
		check(await wait_until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED),"guest connected")
		if network.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
			quit(2)
			return
	var me := mp.get_unique_id()
	world.motion_peer = mp.get_peers()[0] if host else 1
	for identity in [me,world.motion_peer]:
		world.players.add_child(world._make_player(identity))
	world.in_game = true
	world._show_panel(null)
	var heist: Node3D = world.heist
	var player: CharacterBody3D = world.players.get_node(str(me))
	player.set_physics_process(false)
	heist.set_process(false)
	if host:
		world.clock.sync_clock.rpc_id(world.motion_peer,world.clock.minutes,world.clock.seconds())
		heist._debug_route("a",1)
		heist.quest.phase = Quest.Phase.OFFERED
		world.clock.set_period("day")
		var at: Vector3 = heist.van.to_global(Vector3(1.7,1.0,0.2))
		heist._place_peer(1,at)
		heist._place_peer(world.motion_peer,at+Vector3.BACK*0.7)
		heist.request("board")
		heist._depart_now()
		check(heist.quest.phase==Quest.Phase.OFFERED and not world.clock.night,"host cannot start until every connected player is ready")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.BOARDING), "both players start boarding")
		check(world.clock.night and world.motion_peer in heist.crew,"host begins the full-crew heist at night")
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("night"))),"guest receives the night clock")
		heist.quest.scene = ""
		heist.quest.phase = Quest.Phase.DRIVING
		heist.quest.route = ""
		heist._publish()
		check(await wait_until(func(): return heist.quest.votes.get(world.motion_peer)=="c"),"host receives guest route vote")
		heist.quest.route = heist.quest.vote_winner()
		check(heist.quest.route=="c","guest vote determines route")
		heist._enter_site()
		heist._start_boss(true)
		heist.quest.boss_hp = 1337
		heist.boss.health = 1337
		heist._publish()
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("seen"))),"guest observed boss HP and synchronized cinematic start")
		heist.quest.scene = ""
		heist.quest.boss_down = true
		heist.quest.boss_hp = 0
		heist.quest.key_inserted = true
		heist.quest.drill_progress = 100.0
		heist.quest.phase = Quest.Phase.VAULT_OPEN
		heist._update_objects()
		var guest: CharacterBody3D = world.players.get_node(str(world.motion_peer))
		guest.global_position = heist._markers.work.global_position
		heist._place_peer(world.motion_peer,guest.global_position)
		heist._publish()
		check(await wait_until(func(): return heist.quest.work_peer==world.motion_peer),"host validates guest as carrier")
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("done"))),"guest sees carried objective")
	else:
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.OFFERED and heist.quest.ready.has(1)),"guest sees host waiting at the van")
		heist.request("board")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.BOARDING and world.clock.night),"guest boards at night")
		FileAccess.open(rendezvous.path_join("night"),FileAccess.WRITE).store_line("night")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.DRIVING),"guest sees planning phase")
		heist.request("vote","c")
		check(await wait_until(func(): return heist.quest.boss_hp==1337 and heist.cinema.id=="c5_vault"),"guest sees host HP and boss cinematic")
		check(absf(heist.cinema.start-heist.quest.scene_start)<0.1,"cinematic start uses host timestamp")
		FileAccess.open(rendezvous.path_join("seen"),FileAccess.WRITE).store_line("seen")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.VAULT_OPEN),"guest sees opened vault")
		heist.request("work")
		var carried := await wait_until(func(): return heist.quest.work_peer==me)
		check(carried,"guest carries the work")
		if carried:
			FileAccess.open(rendezvous.path_join("done"),FileAccess.WRITE).store_line("done")
	print("FINISH ",failures)
	quit(failures)
