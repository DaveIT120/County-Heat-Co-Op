extends SceneTree
## Streifenwagen: in Reichweite aussteigen, selten draufhalten; dazu Maske in der Hand und Aufwachen nach dem Tod.
## godot --headless --fixed-fps 60 --path . -s res://tests/police_cars.gd

var failures := 0
var w
var p
var population


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60.0):
		if test.call():
			return true
		await physics_frame
	return false


func clear() -> void:
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	population._pending_units.clear()
	w.crime.reset_session()
	await frames(5)


## Streife 30 m entfernt auf derselben Straße, Blick zum Spieler.
func unit(serial: int, spot: Vector3, apart: float, lethal: bool) -> Dictionary:
	w.crime.put_on_mask(1)
	w.crime._confirm(1,p.global_position)
	w.crime._state(1).stars = 1
	w.crime._state(1).nonlethal = not lethal
	w.crime._publish(1)
	population._pending_units.clear()
	var from := spot+Vector3(apart,0,0)
	from.y = population._ground(Vector2(from.x,from.z)).y+0.1
	population.dispatch(serial,Transform3D(Basis(Vector3.UP,PI*0.5),from),p.global_position,"police",1,NodePath(),2)
	return population._dispatches.back()


func run() -> void:
	seed(2)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("STREIFE")
	w.in_game = true
	w._show_panel(null)
	await frames(90)
	p = w.players.get_node("1")
	population = w.population
	population.road_traffic.set_physics_process(false)
	population.road_traffic.reset()
	population._event_at = INF
	population._patrol_at = INF
	# Gerade Straße suchen, auf der 40 m frei sind
	var spot := Vector3.INF
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for z in range(-200,220,4):
		for x in range(-200,160,10):
			var good := true
			for step in range(-6,42,4):
				good = good and population.roads.paved_at(Vector2(x+step,z)) and absf(population._ground(Vector2(x+step,z)).y-population._ground(Vector2(x,z)).y)<0.4
			var at: Vector3 = population._ground(Vector2(x,z))
			if good and not spot.is_finite() and space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(-3,1,0),at+Vector3(40,1,0),1)).is_empty():
				spot = at
	print("  Straße bei ",spot)
	p.godmode = true
	for lethal in [false,true]:
		p.teleport_on_foot(spot+Vector3.UP*0.95)
		await frames(10)
		var serial := 900+int(lethal)
		var data: Dictionary = unit(serial,spot,30.0,lethal)
		data.ram_choice = false
		var begin: float = w.clock.seconds()
		var gap := [INF]
		check(await until(func():
			gap[0] = data.car.global_position.distance_to(p.global_position)
			return data.arrival>=0.0,12.0),"%s: steigen aus (%.0f m, nach %.1f s)" % ["gelb" if lethal else "blau",gap[0],w.clock.seconds()-begin])
		check(gap[0]>4.0 and gap[0]<30.0,"und fahren nicht bis vor die Füße")
		await clear()
	# Festgehängt hinter einem Hindernis
	p.teleport_on_foot(spot+Vector3.UP*0.95)
	var stuck: Dictionary = unit(910,spot,36.0,true)
	stuck.ram_choice = false
	stuck.next_route = INF
	stuck.driving = []
	check(await until(func():
		stuck.car.speed = 0.0
		return stuck.arrival>=0.0,6.0),"steht der Wagen, steigen sie trotzdem aus")
	await clear()
	# Draufhalten
	var chosen := 0
	for serial in 400:
		chosen += int(absi(hash([serial,"ram"]))%100<population.RAM_CHANCE)
	check(chosen>30 and chosen<90,"selten: %d von 400 Wagen" % chosen)
	for dodge in [false,true]:
		while w.tumble.active(1): await physics_frame
		p.godmode = false
		p.health = 100
		p.teleport_on_foot(spot+Vector3.UP*0.95)
		await frames(10)
		var ram: Dictionary = unit(920+int(dodge),spot,32.0,true)
		ram.ram_choice = true
		ram.ram_since = w.clock.seconds()
		for officer in ram.crew:
			officer.next_response_action = INF
		var fastest := 0.0
		for i in 60*7:
			await physics_frame
			fastest = maxf(fastest,ram.car.speed)
			if dodge and ram.car.global_position.distance_to(p.global_position)<9.0 and p.global_position.distance_to(spot)<3.0:
				p.global_position += Vector3(0,0,6)
			if ram.get("ram_hit",false) or ram.arrival>=0.0:
				break
		await frames(3)
		if dodge:
			check(p.health==100 and ram.arrival>=0.0,"ausgewichen: vorbei, dann steigen sie aus")
		else:
			check(fastest>9.0 and p.health<85,"umgefahren (%.0f m/s, noch %d Leben)" % [fastest,p.health])
			check(await until(func(): return ram.arrival>=0.0,5.0),"danach steigen sie aus")
		await clear()
	# Maske
	p.gear.outfit[&"mask"] = &"white_mask"
	p.gear.service_pose = Vector2(0.5,-1.0)
	check(p.gear.activity_tool()==&"white_mask","Animation nimmt die weiße Maske")
	p.model._set_service_item(&"white_mask")
	p.gear.rig._update_service_prop(&"white_mask")
	check(p.model._service_model.find_children("*","MeshInstance3D",true,false).size()>4 and p.gear.rig._service_prop.find_children("*","MeshInstance3D",true,false).size()>4,"in beiden Ansichten")
	p.gear.outfit[&"mask"] = &""
	check(p.gear.activity_tool()==&"face_mask","ohne: die normale")
	p.gear.service_pose = Vector2(-1,0)
	p.gear.end_service_pose()
	# Tod: die Figur bleibt weg, bis man woanders aufwacht
	p._set_third_person(true)
	p.godmode = false
	p.health = 5
	p.apply_damage(200,p.global_position+Vector3(2,0,0))
	var seen := 0
	var dead := 0.0
	while p.health<=0 and dead<12.0:
		await process_frame
		dead += 1.0/60.0
		seen += int(p.health<=0 and p.model.visible and dead>0.1)
	check(seen==0 and dead<7.5,"keine zweite Figur über der Leiche (%d Bilder), wach nach %.1f s" % [seen,dead])
	await frames(5)
	check(p.model.visible,"danach wieder zu sehen")
	print("DONE ",failures)
	quit(failures)
