extends SceneTree
## Laser fern von Türen und von beiden Seiten trennbar; Polizei sucht jede Etage und den Lüftungsschacht ab.
## godot --headless --fixed-fps 60 --path . -s res://tests/search_and_lasers.gd
var failures := 0
var w: Node3D
var p: CharacterBody3D


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	failures += int(not ok)


func wait(seconds: float) -> void:
	for i in ceili(seconds*60.0):
		await physics_frame


func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("SUCHE")
	w.in_game = true
	w._show_panel(null)
	await wait(1.0)
	p = w.players.get_node("1")
	p.godmode = true
	w.crime.put_on_mask(1)
	var security: Node3D = w.security
	# 1) Abstand zu Türen
	var tested := 0
	var close := 0
	var least := INF
	var before := 0
	for site in w.city.get_children():
		if site.get("storeys")==null or not site.has_method("uses_generated_rooms") or not site.uses_generated_rooms() or site.profile.difficulty<5.0:
			continue
		var layout: Dictionary = site.generated_floor(0)
		if layout.is_empty():
			continue
		var rooms: Array = layout.rooms.filter(func(spec): return spec.use not in ["stairs","bedroom","washroom","guest"])
		if rooms.is_empty():
			continue
		var line: Dictionary = security._laser_line(site,0,layout,rooms)
		tested += 1
		least = minf(least,line.gap)
		close += int(line.gap<1.0)
		var old: Rect2 = rooms.back().rect
		for door in security._openings(site,0,layout):
			var middle: Vector2 = old.get_center()
			if door.distance_to(Geometry2D.get_closest_point_to_segment(door,middle-Vector2(old.size.x*0.5,0),middle+Vector2(old.size.x*0.5,0)))<1.0:
				before += 1
				break
		if tested>=80:
			break
	check(tested>20 and close==0,"%d Häuser: Laser mindestens %.2f m von jeder Tür (vorher %d zu nah)" % [tested,least,before])
	# 2) Beide Enden
	var laser_site: Node3D
	for site in w.city.get_children():
		if site.get("profile")!=null and site.profile.difficulty>=5.0 and site.get("ground_height")!=null and site.ground_height>0.0 and site.get_meta("kind","") not in ["casino","stash"] and not site.has_meta("stash_tier"):
			security._install_floor(site,0)
			if security._installed[site].get(0,{}).get("laser"):
				laser_site = site
				break
	var laser: Node3D = security._installed[laser_site][0].laser
	var action: StringName = laser.get_meta("action")
	var half: float = laser.get_meta("half_span")
	p.set_physics_process(false)
	for side in [-1.0,1.0]:
		p.global_position = laser.to_global(Vector3(side*half,0.2,0.9))
		check(security._operation_target(1,action)!=null,"Laser vom %s Ende aus trennbar" % ("linken" if side<0.0 else "rechten"))
	check(laser.get_meta("beam").material_override.render_priority>0,"Strahl wird nach der Raumdunkelheit gezeichnet")
	# 3) Jede Etage
	var tall: Node3D
	for site in w.city.get_children():
		if site.has_method("has_room_duct") and site.has_room_duct() and site.storeys>=2 and site.storeys<=4:
			tall = site
			if String(site.name)=="terrace_0033":
				break
	var population: Node3D = w.population
	var plan: Array = population._search_plan(tall)
	var levels := {}
	for spot in plan:
		levels[tall.floor_for(tall.to_global(spot.p))] = true
	check(levels.size()==tall.storeys+1,"Suchplan: %d Stellen auf %d Etagen" % [plan.size(),levels.size()])
	p.global_position = tall.to_global(Vector3(0,1.0,0))
	await wait(3.0)
	w.crime._confirm(1,p.global_position)
	population._pending_units.clear()
	p.global_position = tall.to_global(Vector3(0,1.0,0))+Vector3(60,-40,0)
	for i in 2:
		var pose: Transform3D = population._reinforcement_spawn_pose(tall.global_position)
		population.dispatch(9300+i,pose,tall.to_global(Vector3(0,1.0,0)),"police",1,NodePath(),2)
		await wait(1.0)
	var visited := {}
	var inside := 0
	var began: float = w.clock.seconds()
	w.crime._state(1).next_dispatch = 1e9
	for step in 420:
		await wait(0.25)
		w.crime._state(1).escape_until = 0.0
		w.crime._state(1).last_seen = w.clock.seconds()-5.0
		w.crime._state(1).lead_time = w.clock.seconds()-6.0
		for unit in population._dispatches:
			if unit.peer!=1:
				continue
			for man in unit.crew:
				if is_instance_valid(man) and man.health>0 and not is_instance_valid(man.seated_car) and tall.inside_footprint(man.global_position,0.0):
					inside += 1
					var level: int = tall.floor_for(man.global_position)
					if not visited.has(level):
						visited[level] = roundi(w.clock.seconds()-began)
	print("Zeit im Haus: ab ",visited)
	check(visited.size()==tall.storeys+1,"Beamte waren auf %d von %d Etagen (%d Messungen im Haus)" % [visited.size(),tall.storeys+1,inside])
	# 4) Schacht
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	var front: Vector2 = population._grill_front(tall)
	var shaft: Vector2 = tall.room_duct().get_center()
	p.global_position = tall.to_global(Vector3(front.x,1.0,front.y+0.6))
	await wait(3.0)
	var officer: Node3D = preload("res://city_resident.gd").new()
	population.add_child(officer)
	officer.build({"seed":3,"owner":"Test","description":"","uniform":"police"},true)
	officer.global_position = tall.to_global(Vector3(front.x,tall.floor_height(0)+0.02,front.y))
	p.global_position = tall.to_global(Vector3(shaft.x,tall.floor_height(1)+1.3,shaft.y))
	p._crouched = true
	w.crime._state(1).escape_until = 0.0
	await wait(0.1)
	officer.set_meta("suspect_sight",{})
	var point: Vector3 = population._tracked_suspect(officer,p)
	check(point.is_finite() and (officer.get_meta("duct_shot") as Vector3).is_finite(),"Beamter am Gitter sieht jemanden eine Etage höher im Schacht")
	check(get_nodes_in_group("duct_grill").any(func(g): return g.opened),"das Gitter ist offen")
	p.godmode = false
	p.health = 100
	for i in 30:
		w.field_site.police_shot(officer,point,p,null,24,officer.get_meta("duct_shot"))
		await physics_frame
	check(p.health<100,"Schüsse durch den Schacht treffen (Leben %d)" % p.health)
	p.godmode = true
	check(population._before_grill(p.global_position).distance_to(tall.to_global(Vector3(front.x,tall.floor_height(1),front.y)))<0.5,"wer hinterherläuft, stellt sich vor das Gitter")
	officer.global_position = tall.to_global(Vector3(front.x+2.5,tall.floor_height(0)+0.02,front.y+1.0))
	officer.set_meta("suspect_sight",{})
	check(not population._tracked_suspect(officer,p).is_finite(),"wer nicht am Gitter steht, sieht nichts")
	print("failures: ",failures)
	quit(failures)
