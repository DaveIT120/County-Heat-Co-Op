extends SceneTree

# Run three isolated Godot processes with -- host, -- first and -- second.
# Set CREW_TEST_DIR to the same empty directory and use disposable save folders.
var world: Node3D
var role := ""
var folder := ""


func _initialize() -> void:
	run.call_deferred()


func mark(key: String) -> void:
	FileAccess.open(folder.path_join(key),FileAccess.WRITE).store_line(role)
	print("CREW ",role," ",key)


func exists(key: String) -> bool:
	return FileAccess.file_exists(folder.path_join(key))


func wait_for(condition: Callable, stage: String) -> void:
	var deadline := Time.get_ticks_msec()+90000
	while not condition.call():
		if Time.get_ticks_msec()>deadline:
			printerr("CREW timeout ",role," ",stage," ",world.status.text)
			quit(2)
			await process_frame
			return
		await process_frame


func moving() -> bool:
	if not world.in_game or world.players.get_child_count()!=3 or world.motion_targets().size()!=2:
		return false
	var names := {}
	for player in world.players.get_children():
		names[player.appearance.get("name","")] = true
		if not player.is_multiplayer_authority() and player._received_motion_ms<0:
			return false
	return names.size()==3


func run() -> void:
	folder = OS.get_environment("CREW_TEST_DIR")
	if folder.is_empty() or OS.get_cmdline_user_args().is_empty():
		quit(2)
		return
	role = OS.get_cmdline_user_args()[0]
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.profiles.active_id = role.md5_text()
	world.profiles.entries[world.profiles.active_id] = {"id":world.profiles.active_id,"name":role}
	world.open_lobby()
	if role=="host":
		world._host()
		mark("ready")
		await wait_for(func(): return world._guest_profiles.size()==2,"lobby")
		world._start_coop()
	else:
		await wait_for(func(): return exists("ready"),"host")
		if role=="second":
			await wait_for(func(): return exists("first_joined"),"first client")
		world.address.text = "127.0.0.1"
		world._join()
		if role=="first":
			await wait_for(func(): return world.status.text.begins_with("Crew: 2"),"first ready")
			mark("first_joined")
	await wait_for(moving,"movement")
	world.players.get_node(str(root.get_multiplayer().get_unique_id())).health = {"host":97,"first":88,"second":77}[role]
	mark(role+"_moving")
	var car = world.field_site.car
	if role=="host":
		await wait_for(func(): return exists("first_moving") and exists("second_moving"),"guest movement")
		var extra := ENetMultiplayerPeer.new()
		if extra.create_client("127.0.0.1",world.PORT,2)!=OK:
			quit(5)
			return
		var deadline := Time.get_ticks_msec()+1200
		while Time.get_ticks_msec()<deadline:
			extra.poll()
			if extra.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
				printerr("CREW fourth player admitted")
				quit(5)
				return
			if extra.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
				break
			await process_frame
		extra.close()
		mark("cap_checked")
		world.save_checkpoint()
		await wait_for(func(): return not world.saving,"save")
		var files = world.Checkpoint.files()
		if files.is_empty() or world.Checkpoint.read(files[0]).get("guests",{}).size()!=2:
			printerr("CREW bad save")
			quit(3)
			return
		mark("saved")
		var ids = world._guest_profiles.keys()
		car._set_driver(1)
		for id in ids:
			var rider = world.players.get_node(str(id))
			rider.global_position = car.passenger_door_position()
			car._passenger_door_time = 0.0
			car._use_control(id,&"enter_passenger")
	await wait_for(func(): return car.driver_id==1 and car.rear_id!=0 and car.passenger_id!=0 and car.passenger_id!=car.rear_id,"seats")
	mark(role+"_seated")
	if role=="second":
		await wait_for(func(): return exists("first_seated") and exists("host_seated"),"other seats")
		world._leave()
	else:
		await wait_for(func(): return world.players.get_child_count()==2 and world.motion_targets().size()==1 and (car.passenger_id==0 or car.rear_id==0),"disconnect")
		var other = world.players.get_node(str(world.motion_targets()[0]))
		var previous: int = other._received_motion_ms
		await wait_for(func(): return other._received_motion_ms>previous,"remaining motion")
		mark(role+"_remaining")
		await wait_for(func(): return exists("first_remaining") and exists("host_remaining"),"finish")
	mark(role+"_passed")
	if role!="second":
		world._leave()
	await wait_for(func(): return exists("host_passed") and exists("first_passed"),"restart")
	# Reload with the second client first, then join the active session late.
	world.open_lobby()
	if role=="host":
		world._host()
		world.lobby_save.select(1)
		mark("reload")
		await wait_for(func(): return world._guest_profiles.size()==1,"rejoin")
		world._start_coop()
		await wait_for(func(): return world.motion_targets().size()==1,"duo")
		mark("late")
	else:
		await wait_for(func(): return exists("late" if role=="first" else "reload"),"reload")
		world.address.text = "127.0.0.1"
		world._join()
	await wait_for(moving,"late join")
	var local = world.players.get_node(str(root.get_multiplayer().get_unique_id()))
	if local.health!={"host":97,"first":88,"second":77}[role]:
		printerr("CREW wrong health ",role," ",local.health)
		quit(4)
		return
	mark(role+"_restored")
	await wait_for(func(): return exists("host_restored") and exists("first_restored") and exists("second_restored"),"restored")
	quit()
