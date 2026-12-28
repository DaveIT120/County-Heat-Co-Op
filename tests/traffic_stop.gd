extends SceneTree
## Rote Ampel, Kontrolle, Bußgeld, blauer Stern, Taser und Wache:
## godot --headless --fixed-fps 60 --path . -s res://tests/traffic_stop.gd

var w: Node3D
var p: CharacterBody3D
var car: Node3D
var stops: Node3D
var population: Node3D
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(condition: Callable, seconds: float) -> bool:
	for i in int(seconds*60.0):
		if condition.call():
			return true
		await physics_frame
	return false


func hold(at: Vector3, yaw: float) -> void:
	car.global_position = at
	car.rotation.y = yaw
	car.speed = 0.0
	car.velocity = Vector3.ZERO


func press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	check(stops.answer(event),"Taste kommt an")


## Kreuzung mit einer Streife am Posten; der Spieler fährt quer dazu über die Haltelinie.
func cross(red: bool) -> void:
	for attempt in 4:
		await _cross(red)
		# Eine Bahn kann der Streife die Sicht nehmen: noch einmal.
		if not red or stops.phase(1)>=0:
			return


func _cross(red: bool) -> void:
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	population._pending_units.clear()
	var junction: Dictionary = population.roads.signal_junctions[20]
	var way: Vector2 = junction.east
	population._dispatch_sequence += 1
	var spot: Vector2 = junction.centre-junction.south*26.0+population.roads.travel.right(junction.south)*2.65
	population.dispatch(population._dispatch_sequence,Transform3D(Basis(Vector3.UP,atan2(-junction.south.x,-junction.south.y)),population._ground(spot)+Vector3.UP*0.1),population._ground(junction.centre),"patrol_police",0,NodePath(),1)
	var unit: Dictionary = population._dispatches.back()
	unit.driving = []
	var lane: Vector2 = population.roads.travel.right(way)*2.65
	hold(population._ground(junction.centre-way*24.0+lane)+Vector3.UP*0.1,atan2(-way.x,-way.y))
	await until(func(): return w.clock.cars_may_cross(true)==false and w.clock.signal_phase()>12.0 if red else w.clock.signal_phase()>0.5 and w.clock.signal_phase()<4.0,35.0)
	for i in 60*4:
		var at: Vector2 = junction.centre-way*(24.0-i*0.12)+lane
		if i*0.12>30.0:
			break
		car.global_position = population._ground(at)+Vector3.UP*0.1
		car.speed = 7.2
		await physics_frame
	car.speed = 0.0


func run() -> void:
	seed(6)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("KONTROLLE")
	w.in_game = true
	w._show_panel(null)
	await frames(60)
	population = w.population
	stops = w.traffic_stops
	p = w.players.get_node("1")
	p.godmode = true
	population._patrol_at = INF
	population._event_at = INF
	population.road_traffic.set_physics_process(false)
	population.road_traffic.reset()
	car = w.field_site.car
	car.set_physics_process(false)
	car._set_driver(1)
	p.vehicle = car
	p.car_pose = 1.0
	await frames(5)
	check(w.field_site.occupied_car(1)==car,"Spieler sitzt im Wagen")

	await cross(false)
	check(stops.phase(1)<0,"bei Grün passiert nichts")
	await cross(true)
	check(stops.phase(1)==stops.PURSUE,"bei Rot vor der Streife: sie fährt hinterher")
	var unit: Dictionary = population._dispatches.back()
	await frames(30)
	check(unit.car.siren_on,"mit Blaulicht")
	check(await until(func(): return stops.phase(1)==stops.WALK,30.0),"Spieler hält: der Beamte steigt aus")
	var behind: Vector3 = car.to_local(unit.car.global_position)
	check(behind.length()<17.0,"die Streife steht %.1f m entfernt" % behind.length())
	check(await until(func(): return stops.phase(1)==stops.TALK,25.0),"er kommt ans Fenster (%.1f m)" % unit.crew[0].global_position.distance_to(car.door_position()))
	var money: int = w.market.account(1).money
	press(&"interact")
	await frames(5)
	check(w.market.account(1).money==money-stops.FINE and stops.phase(1)==stops.LEAVE,"bezahlt: $%d" % stops.FINE)
	check(await until(func(): return stops.phase(1)<0 and unit.arrival<0.0,30.0),"er steigt ein und fährt weiter")
	check(w.crime.wanted(1)==0 and stops.blue(1)==0,"keine Sterne")

	# Weigern: blauer Stern, Taser, Wache
	await cross(true)
	check(await until(func(): return stops.phase(1)==stops.TALK,50.0),"zweite Kontrolle")
	press(&"zoom_out"); press(&"interact")
	await frames(10)
	check(stops.blue(1)==1 and w.crime.wanted(1)==0,"weigern gibt einen blauen Stern, keinen gelben")
	check(p.hud._blue==1,"die Anzeige zeigt ihn")
	unit = population._dispatches.back()
	money = w.market.account(1).money
	var health: int = p.health
	var drawn := await until(func(): return population._dispatches.any(func(data): return data.crew.any(func(officer): return is_instance_valid(officer) and is_instance_valid(officer.body) and officer.armed and officer.body._taser and officer.body._taser.visible)) or stops.phase(1)==stops.ARREST,20.0)
	check(drawn,"der Beamte zieht den Taser")
	check(await until(func(): return stops.phase(1)==stops.ARREST,30.0),"getroffen")
	check(p.health==health,"ohne Schaden")
	check(await until(func(): return stops.phase(1)<0,8.0),"festgenommen")
	await frames(200)
	var station: Node3D = population._nearest(population._destinations.police,p.global_position)
	check(station.inside_footprint(p.global_position,0.5) and car.driver_id==0,"Spieler steht in der Wache")
	check(car.global_position.distance_to(station.global_position)<45.0,"sein Wagen steht davor (%.0f m)" % car.global_position.distance_to(station.global_position))
	check(w.market.account(1).money==maxi(0,money-stops.ARREST_FINE) and p.input_enabled,"Strafe bezahlt, Spieler ist frei")

	# Weiterfahren statt halten
	car._set_driver(1)
	p.vehicle = car
	p.car_pose = 1.0
	await cross(true)
	check(stops.phase(1)==stops.PURSUE,"dritte Kontrolle")
	for i in 60*32:
		car.speed = 5.0
		car.global_position += -car.global_basis.z*0.01
		await physics_frame
		if stops.phase(1)==stops.BLUE:
			break
	check(stops.phase(1)==stops.BLUE,"wer nicht hält, bekommt den blauen Stern")
	check(await until(func(): return population._dispatches.filter(func(data): return stops.controls(data)).size()>=2,25.0),"Verstärkung kommt")
	car.global_position = Vector3(-1500,3,-60)
	check(await until(func():
		car.global_position = Vector3(-1500,3,-60)
		return stops.phase(1)<0,60.0),"weit weg: entkommen")
	# Schwere Straftat: normale Fahndung übernimmt
	await cross(true)
	w.crime.put_on_mask(1)
	w.crime._confirm(1,p.global_position)
	await frames(5)
	check(stops.phase(1)<0 and w.crime.wanted(1)>0 and population._dispatches.any(func(data): return data.peer==1),"schwere Straftat: gelber Stern, normale Fahndung")
	await burglary()
	print("failures: ",failures)
	quit(failures)


func clean() -> void:
	w.crime.arrested(1)
	stops._set_stop(1,{})
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	population._pending_units.clear()
	population._pursuit_seen.clear()
	population._pursuit_wait.clear()
	await frames(5)


## Einbruch: Taser, solange kein Toter bekannt ist.
func burglary() -> void:
	await clean()
	car._set_driver(0)
	await until(func(): return not p._seat_engaged and p.car_pose<=0.0,4.0)
	await frames(5)
	var site: Node3D = w.city.nearest_building(Vector3(-430,0,-150),400.0)
	var inside: Vector3 = site.to_global(Vector3(0,1.0,site.footprint.y*0.18))
	site.ensure_ground_room()
	p.teleport_on_foot(inside)
	w.crime.put_on_mask(1)
	w.crime.alarm(1,p.global_position)
	await frames(10)
	check(w.crime.wanted(1)==1 and w.crime.nonlethal(1) and p.hud._blue==1,"Einbruch: blauer Stern")
	var health: int = p.health
	var fled := await until(func(): return stops.phase(1)==stops.ARREST,90.0)
	check(fled and p.health==health,"Polizei kommt ins Haus und benutzt den Taser")
	check(await until(func(): return w.crime.wanted(1)==0,6.0),"festgenommen: Fahndung vorbei")
	await frames(200)
	var station: Node3D = population._nearest(population._destinations.police,p.global_position)
	check(station.inside_footprint(p.global_position,0.5) and not w.crime.masked(1),"auf der Wache, Maske ab")
	# Unbeobachteter Mord ändert nichts, ein Fund schon
	await clean()
	p.teleport_on_foot(inside)
	w.crime.put_on_mask(1)
	w.crime.alarm(1,p.global_position)
	w.crime._state(1).last_seen = w.clock.seconds()-10.0
	w.crime.killed(1,false,p.global_position)
	check(w.crime.nonlethal(1),"Mord ohne Zeugen: weiter blau")
	w.crime.confirm_blood(1,p.global_position)
	check(w.crime.wanted(1)==1 and not w.crime.nonlethal(1),"Leiche gefunden: gelber Stern")
	await frames(10)
	check(p.hud._blue==0 and p.hud._wanted==1,"Anzeige wird gelb")
	await clean()
	w.crime.put_on_mask(1)
	w.crime.alarm(1,p.global_position)
	w.crime.killed(1,true,p.global_position)
	check(not w.crime.nonlethal(1) and w.crime.wanted(1)==1,"toter Polizist: gelber Stern")
	await clean()
