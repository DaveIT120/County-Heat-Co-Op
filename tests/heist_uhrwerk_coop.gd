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
		var guest_id: int = world.motion_peer
		var vesper: Node3D = world.bar.cast.members.vesper
		# Der Auftrag ist erst frei, wenn das Gebiet am Uhrwerk geräumt ist. Hier zählt nur der Heist selbst.
		world.gangs.found_all()
		for area in world.gangs.areas:
			if area.kind=="uhrwerk": area.done = true
		heist._place_peer(guest_id,vesper.global_position+Vector3.BACK*0.8)
		world.open_lobby()
		world.groups.open_button.pressed.emit()
		check(world.groups.visible and world.groups.rows.get_child_count()>=4,"host opens roster")
		world.groups.request("create")
		world.groups.request("invite",guest_id)
		check(await wait_until(func(): return world.groups.leaders.get(guest_id)==1),"guest joined host group")
		check(await wait_until(func(): return heist.cinema.id=="c1"),"guest Vesper offer plays for host")
		check(paused and not heist.security.can_process() and not world.field_site.can_process() and world.clock.can_process(),"NPCs and firing pause while clock runs")
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("intro"))),"guest sees intro")
		heist.quest.scene = ""
		heist._publish()
		check(not paused,"simulation resumes")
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
		heist._begin_infiltration()
		heist.quest.opened = PackedStringArray(["cut_outer","cut_inner"])
		heist._publish()
		check(await wait_until(func(): return heist.is_downed(guest_id)),"host confirms guest down during entry")
		heist._handle(1,"revive_start",guest_id)
		check(heist.quest.revive.has(1),"host can revive guest during entry")
		if heist.quest.revive.has(1):
			heist.quest.revive[1].start -= 6.0
			heist._handle(1,"revive_done",guest_id)
		var ladder: Vector3 = heist.entries.markers.ladder.global_position
		heist._place_peer(1,ladder)
		heist._place_peer(guest_id,ladder)
		heist.request("route_ladder")
		check(not paused and heist.cinema.id=="c4c" and not heist.quest.ladder_times.has(guest_id),"individual ladder")
		heist._tick_ladders(world.clock.seconds()+11)
		var landing := player.global_position
		check(heist._player(guest_id).global_position==ladder,"other player remains at ladder")
		check(await wait_until(func(): return heist.quest.ladder_times.has(guest_id)),"guest initiates own climb")
		heist._tick_ladders(world.clock.seconds()+11)
		check(not heist.quest.entry_pending and player.global_position==landing,"second climb preserves first landing")
		heist.quest.route = "b"
		heist._begin_infiltration()
		heist.quest.opened = PackedStringArray(["drain"])
		heist._place_peer(guest_id,heist.entries.drain_end())
		heist._tick_drain(guest_id,heist._player(guest_id))
		check(heist.cinema.id=="c4b" and paused,"guest triggers shared canal exit")
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("canal"))),"guest sees shared canal scene")
		heist.quest.scene_ends = world.clock.seconds()
		heist._tick_mission(0.0)
		landing = player.global_position
		var before: Vector3 = heist._player(guest_id).global_position
		check(landing.distance_to(before)<1.0 and landing.distance_to(heist.building.to_global(heist.ENTRY_POINTS.b))<0.1,"both leave canal together")
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("inside"))),"guest confirms landing")
		heist._scene("c6")
		heist.quest.scene = ""
		heist._publish()
		check(player.global_position==landing and heist._player(guest_id).global_position==before,"drill preserves both positions")
		heist._start_boss(true)
		heist.quest.boss_hp = 1337
		heist.boss.health = 1337
		heist._publish()
		check(await wait_until(func(): return FileAccess.file_exists(rendezvous.path_join("seen"))),"guest observed boss HP and synchronized cinematic start")
		heist.quest.scene = ""
		heist._stage_tower_intro()
		heist.quest.scene_ends = world.clock.seconds()
		heist._tick_mission(0.0)
		check(heist.quest.roof_reached and player.global_position.distance_to(heist._player(guest_id).global_position)<3.0,"crew reunited on roof")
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
		check(await wait_until(func(): return world.groups.invitations.has(me)),"guest receives invitation")
		world.open_lobby()
		world.groups.open_button.pressed.emit()
		check(world.groups.visible and world.groups.rows.get_child_count()>=5,"guest sees invitation controls")
		world.groups.request("accept")
		check(await wait_until(func(): return world.groups.leaders.get(me)==1),"membership replicated")
		for area in heist.world.gangs.areas:
			if area.kind=="uhrwerk": area.done = true
		heist.request("offer",{"trust":1,"day":-1})
		check(await wait_until(func(): return heist.cinema.id=="c1" and paused),"guest watches Vesper")
		FileAccess.open(rendezvous.path_join("intro"),FileAccess.WRITE).store_line("intro")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.OFFERED and heist.quest.ready.has(1)),"guest sees host waiting at the van")
		heist.request("board")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.BOARDING and world.clock.night),"guest boards at night")
		FileAccess.open(rendezvous.path_join("night"),FileAccess.WRITE).store_line("night")
		check(await wait_until(func(): return heist.quest.phase==Quest.Phase.DRIVING),"guest sees planning phase")
		heist.request("vote","c")
		check(await wait_until(func(): return heist.quest.entry_pending and "cut_inner" in heist.quest.opened),"guest reaches infiltration")
		var stale: Dictionary = heist._snapshot().duplicate(true)
		player.apply_damage(500,player.global_position)
		heist._receive_snapshot(stale)
		player.apply_damage(500,player.global_position)
		check(player.health==1 and heist.is_downed(me),"older snapshot and follow-up hit cannot kill guest")
		check(await wait_until(func(): return player.health==heist.REVIVE_HEALTH and not heist.is_downed(me)),"guest receives revive")
		check(await wait_until(func(): return heist.quest.ladder_times.get(1)==-1.0),"host climb replicated")
		check(heist.cinema.id.is_empty() and not paused,"guest still free")
		heist.request("route_ladder")
		check(await wait_until(func(): return heist.cinema.id=="c4b" and paused),"guest watches canal scene")
		FileAccess.open(rendezvous.path_join("canal"),FileAccess.WRITE).store_line("canal")
		check(await wait_until(func(): return not paused and player.global_position.distance_to(heist.building.to_global(heist.ENTRY_POINTS.b))<1.0),"guest inside after canal")
		FileAccess.open(rendezvous.path_join("inside"),FileAccess.WRITE).store_line("inside")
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
