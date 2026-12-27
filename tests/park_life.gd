extends SceneTree
## Im Park ist den ganzen Tag über etwas los, nicht nur am Nachmittag.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var failures := 0
	var w: Node3D = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for i in 30: await physics_frame
	var pop: Node3D = w.population
	for hour in [10,12,13,14,16,17,19]:
		var total := 0
		for record in pop._homes:
			var now: Dictionary = pop.virtual_activity(record,1440.0+hour*60.0)
			total += int(now.task=="park" and not now.trip)
		var ok: bool = total>=pop._destinations.park.size()
		if not ok: failures += 1
		print("PASS " if ok else "FAIL ","%d Uhr: %d Leute in %d Parks" % [hour,total,pop._destinations.park.size()])
	print("failures ",failures)
	quit(failures)
