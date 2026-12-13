extends SceneTree
const C := preload("res://underground_bar_config.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	if not ok:
		failures += 1

func ray(world: Node3D, at: Vector3,to: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,to,1))

func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("BAR QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var bar: Node3D = world.bar
	var rooms: Node3D = bar.rooms
	await physics_frame
	check(str(bar.building.name)==C.HOUSE_ID and bar.building.get_meta("underground_bar",false),"fixed bar house ID")
	bar.building.ensure_ground_room()
	check(is_instance_valid(bar.building.ground_room) and bar.building.ground_room.get_child_count()==0 and bar.building.loot_pool().is_empty(),"house ground floor has no generated furniture or loot")
	check(not world.population._homes.any(func(record):return record.home==bar.building) and not world.population.fleet._records.has(C.HOUSE_ID),"bar house has no residents or vehicle record")
	check(str(bar.building.front_door._swing.get_meta("interaction")).begins_with("interior_door_") and bar._entry.get_parent()==bar.building,"normal front door and independent interior bar access")
	check(rooms.rooms.size()==11 and rooms.doors.size()==8,"all rooms, envelope and doors generated")
	var solid_floors := 0
	var clear := 0
	for i in range(1,30):
		var point: Vector3 = rooms.helix(float(i)/30.0)
		var below := ray(world,point+Vector3.UP*0.08,point-Vector3.UP*0.21)
		var above := ray(world,point+Vector3.UP*0.20,point+Vector3.UP*2.19)
		if not below.is_empty() and absf(below.position.y-point.y)<0.14:
			solid_floors += 1
		if above.is_empty():
			clear += 1
	check(solid_floors==29,"29 sampled spiral steps have continuous ramp collision (%d)" % solid_floors)
	var west_stairs: Node3D = rooms.rooms["G Holztreppe"]
	var connected_steps := 0
	for i in range(1,C.WEST_STEPS):
		var ratio := float(i)/C.WEST_STEPS
		var point := west_stairs.to_global(Vector3(0,-C.FLOOR_DROP*ratio,C.WEST_RUN*ratio))
		var found := ray(world,point+Vector3.UP*0.10,point-Vector3.UP*0.22)
		if not found.is_empty() and absf(found.position.y-point.y)<0.10:
			connected_steps += 1
	check(connected_steps==C.WEST_STEPS-1,"the west stair ramp connects the hall to the WC landing")
	check(clear==29,"all sampled helix steps have 2.2 m overhead (%d)" % clear)
	var sight_checks := 0
	var failures_visibility := []
	for label in rooms.rooms:
		if label=="Außenhülle":
			continue
		var cell: Node3D = rooms.rooms[label]
		var point := cell.global_position+Vector3.UP*1.50
		if label.begins_with("C"):
			point = rooms.helix(0.82)+Vector3.UP*C.HEAD
		for i in 12:
			var angle := TAU*float(i)/12.0
			for tilt in [-0.75,0.0,0.75]:
				var direction := Vector3(cos(angle),tilt,sin(angle)).normalized()
				var hit := ray(world,point,point+direction*70.0)
				if hit.is_empty() or not bar.contains(hit.position):
					failures_visibility.append([label,angle,tilt])
				sight_checks += 1
	for index in C.STEP_COUNT:
		var step: Vector3 = rooms.helix((float(index)+0.4)/C.STEP_COUNT)
		var eye := step+Vector3.UP*C.HEAD
		for i in 12:
			var angle := TAU*float(i)/12.0
			for tilt in [-0.75,0.0,0.75]:
				var direction := Vector3(cos(angle),tilt,sin(angle)).normalized()
				var hit := ray(world,eye,eye+direction*70.0)
				if hit.is_empty() or not bar.contains(hit.position):
					failures_visibility.append(["helix",index,angle,tilt])
				sight_checks += 1
	check(failures_visibility.is_empty(),"closed room and shaft views, %d rays (leaks %s)" % [sight_checks,failures_visibility.slice(0,6)])
	player.set_physics_process(false)
	player.teleport_on_foot(bar.outside)
	player._set_third_person(true)
	for repeat in 5:
		bar.use(player,true)
		check(bar.transitioning() and not player.third_person and not player.hud.visible and not player.input_enabled,"entry cutscene locks controls, run %d" % repeat)
		for f in 1230:
			if not bar.transitioning():
				break
			bar.tick_player(player,1.0/60.0)
		check(bar.contains(player.global_position) and not bar.transitioning() and player.third_person and player.hud.visible and player.input_enabled and bar._exit.get_meta("bar_state")==0,"finished entry and closed door, run %d" % repeat)
		bar.use(player,false)
		for f in 1230:
			if not bar.transitioning():
				break
			bar.tick_player(player,1.0/60.0)
		check(player.global_position.distance_to(bar.outside)<0.10 and not bar.transitioning() and bar._entry.get_meta("bar_state")==0,"exit returns inside house and closes door, run %d" % repeat)
	bar.use(player,true)
	for f in 60:
		bar.tick_player(player,1.0/60.0)
	bar.abort("Kontrollierter Testabbruch")
	await physics_frame
	check(not bar.transitioning() and player.input_enabled and player.third_person and player.hud.visible and not bar._fade.visible and not player.collider.disabled and bar._entry.get_meta("bar_state")==0 and bar._upper.get_meta("bar_state")==0 and bar._exit.get_meta("bar_state")==0,"abort restores perspective, HUD, input, collision and doors")
	var before_doors := player.global_position
	for id in ["bar_room_west","bar_room_lounge","bar_room_coat","bar_room_wc","bar_room_storage"]:
		var door: Node3D = rooms.doors[id]
		var normal := door.global_basis.z
		var at := door.global_position+Vector3.UP*C.RIDER_CENTER
		bar._set_door(door,2,1.0)
		await physics_frame
		var hit := ray(world,at+normal*0.70,at-normal*0.70)
		player.global_position = at+normal*0.65+Vector3.UP*0.09
		if id=="bar_room_wc":
			for frame in 70:
				await physics_frame
				player.velocity = -normal*1.60+Vector3.DOWN*0.54
				player.move_and_slide()
				if door.to_local(player.global_position).z< -0.45:
					break
			check(hit.is_empty() and door.to_local(player.global_position).z< -0.45,"player climbs from the WC through the doorway onto the ramp")
		else:
			var obstruction := player.move_and_collide(-normal*1.30,true)
			check(hit.is_empty() and not obstruction,"player capsule fits through both sides of "+id)
	player.global_position = before_doors
	var lower_door: Node3D = rooms.doors.bar_exit
	var lower_normal := lower_door.global_basis.z
	var lower_threshold := lower_door.global_position+Vector3.UP*C.RIDER_CENTER
	bar._set_door(lower_door,2,1.0)
	await physics_frame
	check(ray(world,lower_threshold+lower_normal*0.65,lower_threshold-lower_normal*0.65).is_empty(),"bar and stair-foot room share a clear physical doorway")
	bar._set_door(lower_door,0,0.0)
	var final_position := player.global_position
	player.set_physics_process(true)
	for f in 9:
		await physics_frame
	check(bar.contains(player.global_position) and final_position.distance_to(player.global_position)<1.0,"walking in the cell does not trigger out-of-bounds")
	print("FINISH ",failures)
	quit(1 if failures>0 else 0)
