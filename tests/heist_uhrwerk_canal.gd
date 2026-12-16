extends SceneTree
const L := preload("res://heist_central/central_layout.gd")
var world: Node3D
var walker: CharacterBody3D
func _initialize() -> void:
	run.call_deferred()
func walk_to(target: Vector3) -> bool:
	var timeout := Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<timeout:
		await physics_frame
		var offset := target-walker.global_position
		var horizontal := Vector3(offset.x,0,offset.z)
		if horizontal.length()<0.3:
			return true
		var move := horizontal.normalized()*minf(4.5,horizontal.length()*15.0)
		walker.velocity = Vector3(move.x,walker.velocity.y-9.8/60.0,move.z)
		walker.move_and_slide()
		if walker.global_position.y<L.FLOOR-4.0:
			print("FELL at ",walker.global_position); return false
	print("STUCK at ",walker.global_position," -> ",target)
	return false
func run() -> void:
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Canal QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var heist: Node3D = world.heist
	var player := world.players.get_node("1") as CharacterBody3D
	player.set_physics_process(false)
	heist.debug(PackedStringArray(["start","b"]),player)
	heist.quest.opened.clear()
	heist._begin_infiltration()
	heist.set_process(false)
	print("entry pending ",heist.quest.entry_pending," route ",heist.quest.route)
	walker = CharacterBody3D.new()
	walker.collision_layer = 0
	walker.collision_mask = 1
	walker.floor_snap_length = 0.32
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.shape.radius = 0.32
	capsule.shape.height = 1.8
	walker.add_child(capsule)
	world.add_child(walker)
	var start: Vector3 = heist.entries.start_point("b",0)
	walker.global_position = start
	for f in 10: await physics_frame
	var grate_blocks := not await walk_to(L.point(Vector2(-660,-610),0.0))
	print("PASS " if grate_blocks else "FAIL ","grate blocks while closed at ",walker.global_position)
	heist._finish_entry("drain")
	heist.entries.update(heist.quest.route,heist.quest.opened,heist.quest.entry_pending)
	print("scene after drain: '",heist.quest.scene,"'")
	for f in 5: await physics_frame
	var ok := await walk_to(heist.entries.drain_end())
	print("PASS " if ok else "FAIL ","walked to canal end ",walker.global_position)
	# Seitwärts in der Rinne laufen: darf nicht durchfallen
	walker.global_position = start
	for f in 5: await physics_frame
	var side_ok := true
	for target in [L.point(Vector2(-669.5,-608.0),0.0),L.point(Vector2(-669.5,-612.0),0.0),L.point(Vector2(-668,-610),0),L.point(Vector2(-669,-608.5),0)]:
		await walk_to(target)
		side_ok = side_ok and walker.global_position.y>L.FLOOR-3.0
	print("PASS " if side_ok else "FAIL ","no fall around channel ",walker.global_position)
	player.global_position = heist.entries.drain_end()
	heist._tick_drain(1,player)
	print("PASS " if heist.quest.scene=="c4b" else "FAIL ","arrival starts c4b: ",heist.quest.scene)
	heist.quest.scene_ends = 0.0
	heist._tick_mission(0.016)
	var entry: Vector3 = heist.building.to_global(heist.ENTRY_POINTS.b)
	print("PASS " if player.global_position.distance_to(entry)<1.0 else "FAIL ","placed in hall after scene ",player.global_position.distance_to(entry))
	quit()
