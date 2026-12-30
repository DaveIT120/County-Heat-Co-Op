extends SceneTree
## Straßenrennen: Rennfahrer im Verkehr, Herausfordern vom Sitz, Aufstellung, Fahrt mit Drift, Ziel, Preisgeld, Polizei.
const Race := preload("res://street_race.gd")
var failures := 0
var w: Node
var p: CharacterBody3D
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(title: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func _initialize() -> void: run.call_deferred()

## Rennfahrer auf eine lange Straße setzen und den Wagen des Spielers daneben.
func meet(model: int) -> int:
	var traffic: Node = w.population.road_traffic
	var travel = w.population.roads.travel
	for id in traffic.rides.keys(): traffic._end(id)
	traffic._tick = 999.0
	for attempt in 60:
		var road: Dictionary = travel.street_segments[(attempt*37+11)%travel.street_segments.size()]
		if not road.get("urban",true) or travel.graph.get_point_position(road.a).distance_to(travel.graph.get_point_position(road.b))<70.0 or traffic._dead_ends.has(road.a) or traffic._dead_ends.has(road.b): continue
		if not w.population.roads.CITY_BOUNDS.has_point(travel.graph.get_point_position(road.a)): continue
		var next: int = traffic._next_node(road.a,road.b)
		if next<0: continue
		traffic._sequence += 1
		var id: int = traffic._sequence
		traffic._begin(id,PackedInt32Array([road.a,road.b,next]),travel.graph.get_point_position(road.a).lerp(travel.graph.get_point_position(road.b),0.35),model)
		if not traffic.rides.has(id) or w.races._course(traffic.rides[id]).is_empty(): continue
		return id
	return 0

func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	seed(5)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = not shots
	w._start_solo("Race"); w.in_game = true; w._show_panel(null)
	await frames(40)
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	p = w.players.get_node("1"); p.godmode = true
	var traffic: Node = w.population.road_traffic
	for k in 4:
		var car: Node3D = traffic._build_car(Race.FIRST+k)
		var data: Dictionary = Race.CARS[k]
		check(car.mods.size()>=5 and car.civilian_style==data.style and car.get_meta("figure").find_child("MerchantRig",true,false)!=null,"%s: Wagen getunt, eigene Figur am Steuer" % data.who)
		traffic._spare.append(car)
	var before: int = traffic._built
	check(before<100,"Rennwagen bringen die Zählung nicht durcheinander")
	var id := await meet(Race.FIRST+2)
	check(id!=0,"Rennfahrer unterwegs")
	var ride: Dictionary = traffic.rides[id]
	var car: Node3D = w.field_site.car
	w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.3)
	await frames(4)
	car.take_driver_seat(1); car.engine_on = true
	for i in 100:
		w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
		await physics_frame
	p.car_pose = 1.0
	await frames(60)
	check(ride.speed<0.6,"Rennfahrer hält neben dir (%.1f m/s)" % ride.speed)
	for i in 20: await process_frame
	check(w.races._offered==id and w.races._offer.visible,"Angebot erscheint")
	await snap("1angebot")
	var press := InputEventAction.new(); press.action = "race_challenge"; press.pressed = true
	w.races.handle(press)
	check(w.races.races.has(id),"Rennen angenommen")
	if not w.races.races.has(id):
		print("failures: ",failures); quit(failures); return
	var race: Dictionary = w.races.races[id]
	race.cops = -1.0
	var side: Vector3 = ride.car.to_local(car.global_position)
	check(absf(side.z)<1.2 and side.x< -4.0 and side.x> -6.5,"Beide nebeneinander am Start %s" % side)
	check(race.field.size()==4 and race.field.all(func(r): return traffic.rides.has(int(r.ride)) and traffic.rides[int(r.ride)].has("race")),"fünf Fahrer: du und vier Gegner")
	var spots: Array = race.field.map(func(r): return traffic.rides[int(r.ride)].car.global_position)+[car.global_position]
	var near := INF
	for i in spots.size():
		for k in i: near = minf(near,spots[i].distance_to(spots[k]))
	check(near>4.6,"Startaufstellung ohne Überlappung (%.1f m)" % near)
	check(race.goal-race.from>1800.0 and race.laps>=2 and race.lap>400.0,"%d Runden zu %d m, zusammen %d m" % [race.laps,roundi(race.lap),roundi(race.goal-race.from)])
	check(race.finish.distance_to(race.start)<1.5,"Start und Ziel sind dieselbe Stelle (%.1f m)" % race.finish.distance_to(race.start))
	check(w.races._preview.visible and w.races._plan.track.size()>40,"Streckenkarte vor dem Start")
	check(w.races.own_track().size()>40 and w.races._gates[id].size()==2,"Strecke auf der Karte und auf der Straße")
	await frames(60)
	await snap("2start")
	check(car.global_position.distance_to(ride.car.global_position)<8.0,"Vor dem Start bleiben beide stehen")
	while w.races.races.has(id) and w.races.races[id].phase==Race.LINE: await physics_frame
	check(not car.race_hold,"Los!")
	traffic._tick = 0.0
	var top := 0.0; var drift := 0.0; var jump := 0.0; var last: Vector3 = ride.car.global_position; var time := 0.0
	var shot := false
	while w.races.races.has(id) and time<460.0:
		await physics_frame
		time += 1.0/60.0
		top = maxf(top,ride.speed); drift = maxf(drift,absf(ride.car.slip))
		jump = maxf(jump,ride.car.global_position.distance_to(last) if ride.has("race") else 0.0); last = ride.car.global_position
		if time>4.0 and not shot:
			shot = true
			if shots:
				var cam := Camera3D.new(); w.add_child(cam); cam.global_position = ride.car.to_global(Vector3(3.5,3.2,8)); cam.look_at(ride.car.global_position); cam.make_current()
				await snap("3fahrt"); cam.queue_free()
	check(top>19.0,"Gegner gibt Gas (%.1f m/s)" % top)
	check(drift>0.2,"Gegner driftet durch Kurven (%.2f)" % drift)
	# Außerhalb des Bilds wird ein Wagen nur jedes dritte Mal versetzt (sim_lod.gd), das sind bis zu 1,9 m.
	check(shots or jump<2.2,"ohne Sprünge (%.2f m)" % jump)
	check(not w.races.races.has(id) and time<450.0,"nach %.0f s ist das Rennen zu Ende, Rest DNF" % time)
	print("   ",race.field.map(func(r): return [r.who,r.state,r.get("place",0),r.get("dead",false)]))
	check(race.field.filter(func(r): return r.state=="home").size()>=2,"mehrere kommen ins Ziel")
	check(w.races._table(race).contains("DNF  Du"),"Ergebnisliste mit DNF")
	check(race.field.all(func(r): return not traffic.rides.has(int(r.ride)) or not traffic.rides[int(r.ride)].has("race")),"danach fahren sie normal weiter")
	# Zweites Rennen: gewinnen
	id = await meet(Race.FIRST)
	ride = traffic.rides[id]
	w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
	await frames(5)
	w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
	var money: int = w.market.account(1).money
	w.races._challenge(1,id)
	check(w.races.races.has(id),"zweites Rennen")
	w.races.races[id].cops = -1.0
	while w.races.races.has(id) and w.races.races[id].phase==Race.LINE: await physics_frame
	await frames(30)
	var end: Vector3 = w.races.races[id].finish
	w.traffic_stops._place_car(w.get_path_to(car),Transform3D(Basis.IDENTITY,end+Vector3.UP*0.3)); await frames(5)
	check(int(w.races.races[id].place)==0,"Auf der Startlinie stehen reicht nicht zum Sieg")
	w.races.races[id].done = w.races.races[id].goal-20.0
	w.traffic_stops._place_car(w.get_path_to(car),Transform3D(Basis.IDENTITY,end+Vector3.UP*0.3))
	await frames(5)
	check(w.market.account(1).money==money+600,"Gewonnen: $%d Preisgeld" % (w.market.account(1).money-money))
	await snap("4sieg")
	check(w.races.races.has(id) and int(w.races.races[id].place)==1,"Sieger, die anderen fahren noch weiter")
	# PIT, Ausfall, Tod, Ersatz
	race = w.races.races[id]
	var rival: Dictionary = race.field[1]; var other: Dictionary = traffic.rides[int(rival.ride)]
	w.traffic_stops._place_car(w.get_path_to(car),other.car.global_transform.translated_local(Vector3(1.9,0.1,2.2)))
	other.speed = 14.0; w.population.traffic_collision(car,other.car,6.0); await frames(2)
	check(other.get("whirl",0.0)>0.0 and rival.state=="drive","PIT: Gegner dreht sich")
	await frames(20); await snap("5pit")
	var old: String = w.races.name_of(rival.who); var bond: Variant = w.quests.person(str(rival.who)).get("name","")
	var tries2 := 0
	while w.races.name_of(rival.who)==old and tries2<1:
		w.races._knock_out(race,int(rival.ride),other); tries2 += 1
		if not rival.get("dead",false): traffic.kill_driver(other.car,1,other.car.global_position,p.global_position,2,false)
	check(rival.state=="out" and w.races.name_of(rival.who)!=old and w.quests.person(str(rival.who)).name==w.races.name_of(rival.who),"tot: %s wird durch %s ersetzt" % [old,w.races.name_of(rival.who)])
	var worn: float = car.condition.x; car._damage(12.0,1.0)
	check(worn-car.condition.x<6.0,"harter Aufprall kostet nur noch %.1f %% Karosserie" % (worn-car.condition.x))
	w.races._finish(id,""); await frames(5)
	# Polizei erwischt den Gegner, danach den Spieler
	id = await meet(Race.FIRST+1)
	ride = traffic.rides[id]
	w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
	await frames(5)
	w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0)))
	w.crime.states.clear(); w.races._challenge(1,id)
	check(w.races.races.has(id),"drittes Rennen")
	while w.races.races[id].phase==Race.LINE: await physics_frame
	w.races._bust(id,w.races.races[id],w.races.races[id].field[0],ride)
	await frames(10)
	check(ride.crash>0.0 and w.races.races[id].field[0].state=="out" and w.races.races.has(id),"Polizei holt den Gegner heraus, das Rennen läuft weiter")
	var tries := 0
	while w.traffic_stops.phase(1)<0 and tries<30:
		w.races._send_police(id,w.races.races[id],w.races.races[id].field[0],ride,car); tries += 1
	check(w.traffic_stops.phase(1)==w.traffic_stops.BLUE,"oder sie jagt dich mit blauem Stern")
	print("failures: ",failures)
	quit(failures)
