extends SceneTree
## Koop am Boden: tödlicher Treffer -> am Boden (kriechen), Kamerad belebt mit 5 s [E] wieder,
## Verbluten ohne Hilfe, Wachen ignorieren Liegende.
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
	world._start_solo("Downed QA")
	world.population.set_physics_process(false) # Keep ragdoll bodies in the physics space.
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	for i in 4:
		await physics_frame
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	var made: Node = world._make_player(2)
	if made.get_parent()==null:
		world.players.add_child(made)
	var mate: CharacterBody3D = world.players.get_node_or_null("2")
	check(mate!=null,"zweite Figur vorhanden")
	heist.quest.crew.append(2)
	mate.global_position = player.global_position+Vector3(1.0,0,0)
	mate._remote_position = mate.global_position
	mate.set_physics_process(false)
	await physics_frame
	heist.quest.route = "c"
	heist.quest.entry_pending = true
	heist.quest.opened.append("cut_inner")
	player.global_position = heist.entries.traversal_points("c")[0]
	mate.global_position = player.global_position+Vector3.BACK
	mate._remote_position = mate.global_position
	heist.quest.ladder_times[1] = world.clock.seconds()
	check(heist.would_down(player),"mit stehendem Kameraden geht man zu Boden")
	player.apply_damage(500,player.global_position+Vector3.FORWARD*3.0,&"",&"head")
	await physics_frame
	check(not heist.quest.ladder_times.has(1),"Treffer beendet den Leiteraufstieg")
	check(player.health>0 and heist.is_downed(1),"tödlicher Treffer: am Boden statt tot (HP %d)" % player.health)
	player.apply_damage(500,player.global_position+Vector3.FORWARD*3.0,&"",&"head")
	check(player.health>0,"am Boden kein weiterer Schaden")
	check(heist.security._closest_crew(player.global_position)!=player,"Wachen zielen nicht auf Liegende")
	# Kriechen ist langsam
	check(player.CRAWL_SPEED<1.0,"Kriechtempo langsam")
	# Wiederbeleben durch Crew 2
	heist._handle(2,"revive_start",1)
	check(heist.quest.revive.has(2),"Wiederbeleben gestartet")
	heist._handle(2,"revive_done",1)
	check(heist.is_downed(1),"zu frühes Ende wird abgelehnt")
	heist.quest.revive[2].start = world.clock.seconds()-6.0
	heist._handle(2,"revive_done",1)
	await physics_frame
	check(not heist.is_downed(1) and player.health>=heist.REVIVE_HEALTH,"nach 5 s wiederbelebt (HP %d)" % player.health)
	heist.quest.entry_pending = false
	# Verbluten
	player.apply_damage(500,player.global_position,&"",&"head")
	check(heist.is_downed(1),"wieder am Boden")
	heist.quest.downed[1] = world.clock.seconds()-1.0
	heist._tick_downed(world.clock.seconds())
	await physics_frame
	check(player.health==0 and not heist.is_downed(1),"ohne Hilfe verblutet")
	# Ohne stehenden Kameraden: sofort tot
	player.health = 100
	mate.health = 0
	check(not heist.would_down(player),"allein: kein Am-Boden-Zustand")
	print("failures: ",failures)
	quit(1 if failures>0 else 0)
