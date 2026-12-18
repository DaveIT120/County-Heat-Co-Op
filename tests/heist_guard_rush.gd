extends SceneTree
## Bei Alarm rücken alle Wachen (auch vom Hof) zum Spieler vor; Verstärkung kommt ab dem Alarm.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Guard QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	player.set_physics_process(false)
	var heist: Node3D = world.heist
	for i in 4:
		await physics_frame
	heist.debug(PackedStringArray(["start","c"]),player)
	heist.quest.scene = ""
	var security: Node3D = heist.security
	player.global_position = heist.building.to_global(Vector3(18,0.95,26))
	heist.set_alarm(2)
	for i in 3:
		await physics_frame
	var outside: Node3D = null
	for data in security.units.values():
		if String(data.actor.name).begins_with("perimeter"):
			outside = data.actor
			break
	check(outside!=null,"Hofwache vorhanden")
	var start: float = outside.global_position.distance_to(player.global_position)
	var t := Time.get_ticks_msec()+25000
	var frames := 0
	var guard_name := String(outside.name)
	while Time.get_ticks_msec()<t and frames<400:
		await physics_frame
		frames += 1
		player.health = 100
		if not is_instance_valid(outside):
			print("  guard freed at frame ",frames," phase ",heist.quest.phase," units ",security.units.size()," alarm ",heist.quest.alarm)
			outside = security.units[guard_name].actor if security.units.has(guard_name) else null
			if outside==null:
				break
	if outside==null:
		check(false,"Hofwache bleibt bestehen")
		quit(1)
		return
	var after: float = outside.global_position.distance_to(player.global_position)
	print("  Hofwache: %.1f m -> %.1f m nach %d Frames" % [start,after,frames])
	check(after<start-3.0,"Hofwache läuft zum Spieler ins Gebäude")
	var backups_before := 0
	for id in security.units:
		if String(id).begins_with("backup_"):
			backups_before += 1
	security._next_reinforcements = world.clock.seconds()
	for i in 6:
		await physics_frame
		player.health = 100
	var backups := []
	for id in security.units:
		if String(id).begins_with("backup_"):
			backups.append(security.units[id].actor)
	check(backups.size()>backups_before,"Verstärkung erscheint nach dem Alarm (%d)" % backups.size())
	if not backups.is_empty():
		var b: Node3D = backups[-1]
		var d0: float = b.global_position.distance_to(player.global_position)
		t = Time.get_ticks_msec()+20000
		frames = 0
		while Time.get_ticks_msec()<t and frames<300:
			await physics_frame
			frames += 1
			player.health = 100
		var d1: float = b.global_position.distance_to(player.global_position)
		print("  Verstärkung: %.1f m -> %.1f m" % [d0,d1])
		check(d1<d0-3.0,"Verstärkung stürmt hinein")
	print("failures: ",failures)
	quit(1 if failures>0 else 0)
