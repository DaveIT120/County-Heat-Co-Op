extends SceneTree
## Leichen verstecken und Eingeschüchterte hinrichten:
## godot --headless --fixed-fps 60 --path . -s res://tests/body_storage.gd

var failures := 0
var w
var p
var serial := 60


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func body(at: Vector3) -> String:
	serial += 1
	w.population._spawn_cheat_npc(serial,"civilian",Transform3D(Basis.IDENTITY,at),100)
	await frames(4)
	var victim = w.population._cheat_npcs[serial]
	victim.wound = 128
	victim.suffer(9999,at,1,0.0)
	await frames(20)
	return w.bodies.latest()


func run() -> void:
	seed(3)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("LEICHEN")
	w.in_game = true
	w._show_panel(null)
	await frames(90)
	p = w.players.get_node("1")
	p.godmode = true
	var population = w.population
	population.road_traffic.set_physics_process(false)
	population.road_traffic.reset()
	population._event_at = INF
	population._patrol_at = INF
	var storage = w.storage
	const S := Vector3(3,0.1,14)
	p.teleport_on_foot(S+Vector3(0,0.95,0))
	await frames(10)
	for kind in storage.KINDS:
		if kind in ["closet","boot"]:
			continue
		var box = storage.build(storage,kind,"test_"+kind,S+Vector3(0,0,-1.6),0.0)
		p.teleport_on_foot(S+Vector3(0,0.95,0))
		p._view_yaw = 0.0
		var id: String = await body(S+Vector3(0.3,0,0.3))
		w.bodies.request_grab(id)
		await frames(40)
		check(w.bodies.carrying(1) and storage.near(p,true)==box,"%s: davor mit Leiche" % storage.label(box))
		p.gear._take_pressed = true
		await frames(2)
		check(not w.bodies.carrying(1) and w.bodies._bodies.has(id) and w.bodies._bodies[id].store=="test_"+kind,"%s: verstaut" % storage.label(box))
		Input.action_press("move_right")
		await frames(100)
		Input.action_release("move_right")
		check(absf(p.global_position.x-S.x)<0.2 and p.gear.activity_blocks_movement(),"%s: fester Ablauf, kein Weglaufen" % storage.label(box))
		await frames(85)
		check(not p.gear.activity_blocks_movement(),"%s: danach wieder frei" % storage.label(box))
		if kind=="manhole":
			check(not w.bodies._bodies.has(id),"Gully: weg")
		else:
			check(storage.hidden(id),"%s: niemand findet sie" % storage.label(box))
			check(storage.full(box)==(kind!="dumpster") and w.bodies.reachable(p)=="","%s: Platz richtig gezählt" % storage.label(box))
			var place: Dictionary = w.gore._scenes.filter(func(entry): return entry.body==id).front()
			check(place!=null and place.until>w.clock.seconds(),"%s: Tatort bleibt gemerkt" % storage.label(box))
			await frames(8)
			p.gear._take_pressed = true
			await frames(8)
			check(w.bodies.carrying(1) and w.bodies._bodies[id].corpse.visible,"%s: wieder herausgeholt" % storage.label(box))
			w.bodies._let_go(1,false)
			w.bodies._erase(id)
		box.queue_free()
		await frames(10)
	# Schrank im Haus
	var closets := []
	var boxes := {}
	var near_doors := 0
	for site in w.city.residences.slice(0,40):
		if site.ground_height<=0.0:
			continue
		site.ensure_ground_room()
		for child in site.ground_room.get_children():
			if child.is_in_group("body_container"):
				var kind: String = storage.kind_of(child)
				boxes[kind] = int(boxes.get(kind,0))+1
				if kind in ["closet","boot"]:
					closets.append(child)
	print("  in 40 Häusern unten: ",boxes)
	check(boxes.size()>=3 and closets.size()>5,"Behälter in den Häusern")
	var closet = closets.filter(func(entry): return not w.security.is_locked(entry))[0]
	p.teleport_on_foot(closet.to_global(Vector3(0,0.95,1.3)))
	p._view_yaw = closet.global_rotation.y
	var id: String = await body(closet.to_global(Vector3(0.2,0,1.2)))
	w.bodies.request_grab(id)
	await frames(40)
	check(storage.near(p,true)==closet,"vor dem Schrank")
	p.gear._take_pressed = true
	await frames(190)
	check(storage.hidden(id),"im Schrank versteckt")
	closet.apply(1)
	await frames(40)
	check(w.bodies._bodies[id].corpse.visible and not storage.hidden(id),"Schrank offen: man sieht sie")
	closet.apply(2)
	await frames(40)
	check(storage.hidden(id),"Schrank zu: wieder versteckt")
	# Draußen
	var kinds := {}
	for site in w.city.residences.slice(0,60):
		var spot: Dictionary = storage._beside(site)
		kinds[spot.get("kind","nichts")] = int(kinds.get(spot.get("kind","nichts"),0))+1
	print("  an 60 Häusern: ",kinds)
	check(int(kinds.get("nichts",0))<30,"Tonnen an den meisten Häusern")
	# Eingeschüchtert
	for item in [&"knife",&""]:
		for turn in [0.0,PI]:
			w.gore.reset_session()
			w.crime.reset_session()
			p.gear.set_equipped(false)
			p.gear._set_carried_item(&"")
			if item!=&"":
				p.gear.inventory.add(item,1)
				p.gear.hold_item(item)
			serial += 1
			population._spawn_cheat_npc(serial,"civilian",Transform3D(Basis(Vector3.UP,turn),S),100)
			await frames(5)
			var victim = population._cheat_npcs[serial]
			w.security._subdue(String(victim.name),w.clock.seconds()+100.0)
			w.crime.put_on_mask(1)
			w.crime._confirm(1,S)
			p.teleport_on_foot(S+Vector3(0,0.95,1.3))
			p._view_yaw = 0.0
			await frames(15)
			victim.rotation.y = turn
			w.execution._cowed_tick = 0
			check(w.execution.target(p)==victim,"eingeschüchtert: Ziel (%s, %s)" % [item,"von vorn" if turn>0.0 else "von hinten"])
			w.execution._cowed_tick = 0
			w.execution.request(p)
			await frames(190)
			check(not is_instance_valid(victim) or victim.health<=0,"eingeschüchtert: hingerichtet, trotz Sternen")
	print("failures: ",failures)
	quit(failures)
