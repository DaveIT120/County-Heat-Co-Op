extends SceneTree
## Kopftreffer, Leichen im Aussehen der Wache, Munitionsabwurf.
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
	world._start_solo("Combat QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	player.set_physics_process(false)
	var heist: Node3D = world.heist
	for i in 4:
		await physics_frame
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	await physics_frame
	var security: Node3D = heist.security
	var guard: Node3D = null
	for data in security.units.values():
		if data.role=="guard" and data.actor.health>0:
			guard = data.actor
			break
	check(guard!=null,"Wache vorhanden")
	player.gear.weapon_id = &"pistol"
	var before_pickups: int = world.field_site._pickups.size()
	var head_point: Vector3 = guard.global_position+Vector3.UP*1.5
	check(world.field_site.HEADSHOT_DAMAGE>=150,"Kopftreffer-Schaden hoch")
	guard.receive_shot(world.field_site.HEADSHOT_DAMAGE,player.global_position,1,1.35,head_point)
	await physics_frame
	check(guard.health==0,"Kopftreffer tötet die Wache")
	var corpses := get_nodes_in_group("heist_corpses")
	check(corpses.size()==1,"Leiche entsteht")
	var meshes := 0
	if not corpses.is_empty():
		for node in corpses[0].find_children("*","GeometryInstance3D",true,false):
			meshes += 1
	check(meshes>12,"Leiche trägt die Körperteile der Wache (%d Meshes)" % meshes)
	var ammo := 0
	for id in world.field_site._pickups:
		var body = world.field_site._pickups[id]
		if is_instance_valid(body) and String(body.get("item")).begins_with("ammo") or (is_instance_valid(body) and body.get("item")==&"rounds"):
			ammo += 1
	check(world.field_site._pickups.size()>before_pickups,"Munition fällt (%d neue Gegenstände)" % (world.field_site._pickups.size()-before_pickups))
	# Lautlos von hinten: kein Alarm. Laut erschossen: Alarm (siehe publish_actor).
	heist.quest.alarm = 0
	var quiet: Node3D = null
	for data in security.units.values():
		if data.role=="guard" and data.actor.health>0 and data.actor.visible:
			quiet = data.actor
			break
	quiet.armed = false
	quiet.response_look = Vector3.INF
	player.global_position = quiet.global_position+quiet.global_basis.z*0.9+Vector3.UP*0.8
	player._crouched = true
	world.crime.states.clear()
	world.crime.heist_locks.clear()
	check(world.execution.stealth_target(player)==quiet,"Heist-Wache von hinten würgbar")
	world.execution.request(player)
	check(world.execution.active(1),"Würgen läuft")
	var job: Dictionary = world.execution._active[1]
	world.execution._kill(1,player,quiet,job)
	check(quiet.health==0 and heist.alarm_level==0,"Wache tot, kein Alarm")
	# Treffermarker
	world.field_site._receive_hit_feedback(&"headshot")
	check(player.hud._marker_kind==&"headshot","Kopftreffer-Marker gesetzt")
	print("failures: ",failures)
	quit(1 if failures>0 else 0)
