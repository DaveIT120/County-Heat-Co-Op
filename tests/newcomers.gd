extends SceneTree
## Leere Häuser füllen sich wieder: godot --headless --fixed-fps 60 --path . -s res://tests/newcomers.gd

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func run() -> void:
	seed(11)
	var w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("NACHSCHUB")
	w.in_game = true
	w._show_panel(null)
	for i in 40:
		await physics_frame
	var population = w.population
	var news = population.newcomers
	var p = w.players.get_node("1")
	p.godmode = true
	population._event_at = INF
	population._patrol_at = INF
	var sites: Array = w.city.residences.filter(func(home): return home.ground_height>0.0 and not home.get_meta("underground_bar",false) and not home.get_meta("private_property",false) and home.global_position.length()<420.0)
	var good := 0
	var tried := 0
	for k in 6:
		var site = sites[(k*sites.size())/6]
		site.ensure_ground_room()
		p.teleport_on_foot(population._inside(site)+Vector3.UP)
		for i in 90:
			await physics_frame
		news._losses.clear()
		for i in 2:
			news.died(p.global_position)
		if k==0:
			check(news._losses.size()==1 and float(news._losses[site].at)==0.0,"zwei Tote: noch niemand")
		news.died(p.global_position)
		if k==0:
			check(float(news._losses[site].at)>w.clock.seconds()+30.0,"drei Tote: gleich kommt jemand")
		news._losses[site].at = 0.0
		var before: Array = population._active.keys()
		for i in 150:
			await physics_frame
		var arriving: Array = population._active.values().filter(func(data): return data.has("arriving") and data.location==site)
		tried += 1
		if arriving.is_empty():
			print("  start ",news._start(site)," calm ",news._calm(site)," ",news._losses)
			print("  ",site.name,": niemand gestartet")
			continue
		var data: Dictionary = arriving[0]
		var began: Vector3 = data.avatar.global_position
		var saw: bool = news._seen(began)
		var back: bool = data.walking.any(func(step): return step.door==site.rear_door and step.door!=null)
		var took := 0
		for i in 60*115:
			await physics_frame
			took = i
			if not data.has("arriving") or not is_instance_valid(data.avatar):
				break
		var inside: bool = is_instance_valid(data.avatar) and site.inside_footprint(data.avatar.global_position,0.1)
		print("  ",site.name," Start ",roundi(began.distance_to(population._entrance(site)))," m, gesehen ",saw,", hinten ",back,", drin ",inside," nach ",took/60," s")
		good += int(inside)
	check(good>=5,"%d von %d kommen im Haus an" % [good,tried])
	# Ein Toter wird durch einen anderen Menschen ersetzt
	var record: Dictionary = population._homes.filter(func(entry): return entry.has("person"))[0]
	check(news.profile(record).owner!=record.home.profile.owner,"es ist jemand anderes")
	var site2 = sites[3]
	news._losses.clear()
	for i in 4:
		news.died(population._inside(site2)+Vector3.UP)
	p.teleport_on_foot(population._inside(site2)+Vector3.UP)
	w.crime.put_on_mask(1)
	w.crime._confirm(1,p.global_position)
	check(not news._calm(site2),"nicht während einer Fahndung")
	print("failures: ",failures)
	quit(failures)
