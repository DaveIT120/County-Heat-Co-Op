extends SceneTree
## Verfolgung in eine Gasse: kein Wagen passt hinein, also steigen alle Besatzungen aus und laufen dem Spieler nach.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func gap(a: Vector3, b: Vector3) -> float: return Vector2(a.x-b.x,a.z-b.z).length()
func run() -> void:
	seed(5)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	var pop: Node3D = w.population
	# Straßen sind nie gesperrt, Gassenplätze meistens
	var open := 0; var streets: Array = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)
	for f in streets: open += int(pop.car_barred(pop._ground(f.point)))
	check(open==0,"auf der Straße fährt die Polizei weiter (%d von %d gesperrt)" % [open,streets.size()])
	var shut := []
	for s in w.city.infill.spots:
		var at: Vector3 = pop._ground(Vector2(s[0],s[1])+Vector2(sin(s[2]),cos(s[2]))*1.3)
		if pop.car_barred(at): shut.append(at)
	check(shut.size()>w.city.infill.spots.size()/3,"Gassen sind für Autos zu (%d von %d Plätzen)" % [shut.size(),w.city.infill.spots.size()])
	for round in 3:
		var here: Vector3 = shut[(round*97+31)%shut.size()]
		p.teleport_on_foot(here+Vector3.UP*0.95); await frames(20)
		w.crime.put_on_mask(1); w.crime._confirm(1,p.global_position); w.crime._state(1).stars = 3; w.crime._publish(1)
		pop.ensure_pursuit(1,3,p.global_position)
		var on_foot := {}; var closest := INF; var late := 0; var units := {}
		for i in 60*110:
			if i%60==0: w.crime.spot(1,p.global_position)
			await physics_frame
			for unit in pop._dispatches:
				if unit.peer!=1 or not is_instance_valid(unit.car): continue
				var near: bool = gap(unit.car.global_position,p.global_position)<pop.ALLEY_RANGE-4.0
				units[unit.serial] = true
				if near and unit.arrival<0.0: late += 1
				if unit.arrival>=0.0:
					for cop in unit.crew:
						if is_instance_valid(cop) and cop.health>0 and not is_instance_valid(cop.seated_car):
							on_foot[unit.serial] = true; closest = minf(closest,gap(cop.global_position,p.global_position))
			if on_foot.size()>=3 and closest<9.0: break
		check(on_foot.size()>=2 and late<20,"Gasse %d: %d von %d Einheiten zu Fuß, keine bleibt sitzen (%d)" % [round,on_foot.size(),units.size(),late])
		check(closest<16.0,"sie kommen bis in die Gasse (%.1f m)" % closest)
		w.crime._state(1).stars = 0; w.crime._publish(1)
		for unit in pop._dispatches.duplicate(): pop._remove_unit(unit.serial)
		pop._pending_units.clear(); pop._pursuit_wait.clear(); await frames(10)
	print("ERGEBNIS ",failures); quit(failures)
