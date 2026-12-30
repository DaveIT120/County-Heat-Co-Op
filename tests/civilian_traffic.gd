extends SceneTree
## Verkehr, Wege auf der Karte und Verfolgung abseits der Straße:
## godot --headless --fixed-fps 60 --path . -s res://tests/civilian_traffic.gd

var w: Node3D
var p: CharacterBody3D
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func length_of(route: Array, from: Vector2) -> float:
	var total := 0.0
	for point in route:
		total += from.distance_to(point.at)
		from = point.at
	return total


func run() -> void:
	seed(5)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("VERKEHR")
	w.in_game = true
	w._show_panel(null)
	await frames(60)
	var population: Node3D = w.population
	var traffic: Node3D = population.road_traffic
	var roads: Node3D = population.roads
	p = w.players.get_node("1")
	p.godmode = true
	check(w.find_children("*","StaticBody3D",true,false).all(func(node): return node.name!=&"PoliceOfficer"),"keine Polizeipuppe mehr")

	# Wege
	var station := Vector2(12,-36)
	for from: Vector2 in [Vector2(-38,7),Vector2(150,34),Vector2(-370,-206),Vector2(64,-315)]:
		var way := length_of(roads.travel.navigation_route(from,station),from)
		check(way>0.0 and way<from.distance_to(station)*2.0+260.0,"zum Hauptbahnhof von %s: %d m, Luftlinie %d m" % [from,way,from.distance_to(station)])
	for line in w.transit.lines.slice(0,3):
		check(line!=null,"Linie fährt noch")

	# Fließender Verkehr
	var edge: Dictionary = roads.travel.start_edge(Vector2(257,-206))
	p.teleport_on_foot(population._ground(edge.at+edge.direction.orthogonal()*(edge.segment.width+2.5))+Vector3.UP)
	await frames(60*8)
	var born := {}
	var known: Array = traffic.rides.keys()
	var last := {}
	var step := 0.0
	var driven := 0.0
	for i in 60*30:
		await physics_frame
		for id in traffic.rides:
			var at: Vector3 = traffic.rides[id].car.global_position
			if last.has(id):
				step = maxf(step,at.distance_to(last[id]))
				driven += at.distance_to(last[id])
			elif id not in known:
				born[id] = at.distance_to(p.global_position)
			last[id] = at
	check(traffic.rides.size()>=8 and traffic.rides.size()<=traffic.COUNT,"%d Autos unterwegs" % traffic.rides.size())
	check(born.values().all(func(gap): return gap>=traffic.NEAREST_SPAWN-3.0),"%d neue, keines näher als %d m entstanden" % [born.size(),traffic.NEAREST_SPAWN])
	check(traffic.rides.values().all(func(ride): return ride.car.global_position.distance_to(p.global_position)<traffic.SIGHT_SEEN+6.0),"weiter weg gibt es keine")
	check(step<1.0 and driven>300.0,"sie fahren ohne Sprünge (%d m, größter Schritt %.2f)" % [driven,step])
	check(traffic.rides.values().all(func(ride): return is_instance_valid(ride.car.traffic_driver)),"überall sitzt jemand am Steuer")

	# An der roten Ampel hupt niemand den Spieler an.
	var patient := {}
	for i in 60*40:
		await physics_frame
		for id in traffic.rides:
			if traffic.rides[id].red and traffic.rides[id].speed<0.5 and traffic.rides[id].crash<=0.0:
				patient = traffic.rides[id]
				break
		if not patient.is_empty(): break
	check(not patient.is_empty(),"ein Auto wartet an der roten Ampel")
	if not patient.is_empty():
		var waiter: Node3D = patient.car
		p.set_physics_process(false)
		p.global_position = waiter.global_position-waiter.global_basis.z*4.6+Vector3.UP*0.8
		var rude := false
		var seen := 0
		while patient.red and is_instance_valid(waiter):
			await physics_frame
			seen += 1
			rude = rude or waiter.get_children().any(func(node): return node is AudioStreamPlayer3D and node.stream==w.taxi._horn_sound and w.taxi._horn_sound!=null)
		check(not rude and seen>5,"bei Rot hupt niemand (%.1f s gewartet)" % (seen/60.0))
		p.set_physics_process(true)
		p.teleport_on_foot(population._ground(edge.at+edge.direction.orthogonal()*(edge.segment.width+2.5))+Vector3.UP)
		await frames(120)

	# Spieler blockiert: anhalten, hupen, wenden oder verschwinden
	var ride: Dictionary = {}
	var ride_id := 0
	for id in traffic.rides:
		if traffic.rides[id].speed>6.0 and traffic.rides[id].speed<11.0 and not traffic.rides[id].red and not traffic._on_junction(traffic._xz(traffic.rides[id].car.global_position)):
			ride = traffic.rides[id]
			ride_id = id
	check(not ride.is_empty(),"ein fahrendes Auto gefunden")
	if not ride.is_empty():
		var car: Node3D = ride.car
		var figure: Node3D = car.get_meta("figure")
		check(figure.find_children("*","GeometryInstance3D",true,false).filter(func(part): return part.visible and not part is Label3D).all(func(part): return (part.global_transform*part.get_aabb()).size.y<0.9),"Fahrer ohne dunklen Kasten")
		var closest := INF
		var honked := false
		p.set_physics_process(false)
		var front: Vector3 = traffic._point_at(ride,ride.gone+16.0)
		p.global_position = front+Vector3.UP*0.8
		for i in 60*8:
			await physics_frame
			closest = minf(closest,Vector2(car.global_position.x-p.global_position.x,car.global_position.z-p.global_position.z).length())
			honked = honked or car.get_children().any(func(node): return node is AudioStreamPlayer3D and node.stream==w.taxi._horn_sound and w.taxi._horn_sound!=null)
		check(closest>2.4,"hält vor dem Spieler (%.1f m)" % closest)
		check(honked,"und hupt")
		# Auto dahinter und daneben: Er muss vorbei, wenden oder aufgeben.
		var free := false
		var spot := car.global_position
		var waited := 0.0
		for i in 60*45:
			await physics_frame
			waited += 1.0/60.0
			if not traffic.rides.has(ride_id) or car.global_position.distance_to(spot)>25.0:
				free = true
				break
		check(free,"nach %.0f s ist er weg oder vorbei" % (waited+8.0))
		var other_id: int = traffic.rides.keys()[0]
		var other: Dictionary = traffic.rides[other_id]
		traffic._try_turn(other_id,other)
		check(other.points.size()>4 and other.length.size()==other.points.size() and other.pace.size()==other.points.size() and other.turn.size()==other.points.size(),"Wendebogen passt")
		await frames(60*6)
		if traffic.rides.has(other_id):
			traffic.rides[other_id].stuck = traffic.GIVE_UP+1.0
			traffic.rides[other_id].stuck_at = traffic.rides[other_id].gone
			traffic._tidy()
		check(not traffic.rides.has(other_id),"nach 30 s ohne Vorankommen verschwindet er")
		p.set_physics_process(true)

	# Auto nehmen
	await frames(60*4)
	var target: Node3D
	for id in traffic.rides:
		target = traffic.rides[id].car
	var parts: int = target.get_meta("parts").size()
	target.speed = 0.0
	p.global_position = target.door_position()+Vector3.UP*0.5
	target._use_control(1,&"enter_car")
	await frames(30)
	check(target.driver_id==1 and target.player_owned and traffic.rides.values().all(func(r): return r.car!=target),"Auto genommen")
	check(parts>40 and not target.has_meta("parts") and target.is_physics_processing(),"es ist wieder ein volles Auto (%d Teile)" % parts)
	check(population._cheat_npcs.values().any(func(actor): return actor.has_meta("driver") and actor.panic_until>0.0),"der Fahrer läuft weg")
	target._use_control(1,&"exit_car")
	await frames(60)
	population.gunshot(p.global_position,1)
	w.crime.put_on_mask(1)
	population.gunshot(p.global_position,1)
	check(traffic._scared_until>w.clock.seconds(),"Schüsse erschrecken die Fahrer")

	# Abseits der Straße
	var goal := Vector2(760,-560)
	for ring in 40:
		var spot := Vector2(760,-560)+Vector2.from_angle(ring*2.4)*ring*3.0
		var near: Dictionary = roads.travel.start_edge(spot)
		if near.at.distance_to(spot)>70.0 and population.rough._passable(population.rough.cell_of(spot)):
			goal = spot
			break
	var road: Dictionary = roads.travel.start_edge(goal)
	for unit in population._dispatches.duplicate():
		population._remove_unit(unit.serial)
	population._pending_units.clear()
	var getaway: Node3D = w.field_site.car
	getaway.global_position = population._ground(goal)+Vector3.UP*0.4
	getaway.driver_id = 1
	p.vehicle = getaway
	p.car_pose = 1.0
	p.global_position = getaway.driver_position()
	w.crime._state(1).stars = 2
	population.dispatch(9900,Transform3D(Basis(Vector3.UP,atan2(-road.direction.x,-road.direction.y)),population._ground(road.at)+Vector3.UP*0.1),p.global_position,"police",1,NodePath(),2)
	await frames(2)
	var chaser: Dictionary = population._dispatches.back()
	var best := INF
	for i in 60*28:
		w.crime.spot(1,p.global_position)
		await physics_frame
		if is_instance_valid(chaser.car):
			best = minf(best,chaser.car.global_position.distance_to(getaway.global_position))
		if best<12.0:
			break
	print("   von ",road.at," nach ",goal," Wagen ",chaser.car.global_position if is_instance_valid(chaser.car) else "weg")
	check(best<14.0,"Streife fährt %d m quer über das Gelände bis auf %.1f m heran" % [road.at.distance_to(goal),best])
	print("failures: ",failures)
	quit(failures)
