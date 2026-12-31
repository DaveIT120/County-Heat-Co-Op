extends SceneTree
## Straßenrennen: volle Kollision der Gegner mit Autos, Bus, Bahn und untereinander; kein Karosserieschaden im Rennen.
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

## Tiefste Überschneidung eines Rennfahrers mit irgendeinem Fahrzeug.
func deepest(ride: Dictionary) -> Array:
	var races: Node = w.races; var own: Array = races._outline(ride.car); var most := 0.0; var what := ""
	for thing: Variant in races._solids:
		if not thing is Dictionary and (not is_instance_valid(thing) or thing==ride.car): continue
		var other: Array = races._outline(thing)
		if absf(float(own[4])-float(other[4]))>2.2: continue
		var depth: float = races._overlap(own,other).length()
		if depth>most: most = depth; what = str(thing.kind) if thing is Dictionary else str(thing.name)
	return [most,what]

func run() -> void:
	seed(int(OS.get_environment("RACE_SEED")) if OS.get_environment("RACE_SEED")!="" else 5)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = false
	w._start_solo("Race"); w.in_game = true; w._show_panel(null); await frames(40)
	p = w.players.get_node("1"); p.godmode = true
	var races: Node = w.races; var traffic: Node = w.population.road_traffic; var car: Node3D = w.field_site.car
	var id := await meet(Race.FIRST+2); var ride: Dictionary = traffic.rides[id]
	p.teleport_on_foot(ride.car.global_position+Vector3(-4,0.5,0)); await frames(2)
	for i in 2: w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0))); await frames(2)
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.3); await frames(3); car.take_driver_seat(1); car.engine_on = true
	for i in 60:
		w.traffic_stops._place_car(w.get_path_to(car),ride.car.global_transform.translated_local(Vector3(-4.0,0.2,0))); await physics_frame
	p.car_pose = 1.0; races._challenge(1,id); check(races.races.has(id),"Rennen läuft")
	if not races.races.has(id): quit(1); return
	var race: Dictionary = races.races[id]; race.cops = -1.0
	var all: Array = race.field.map(func(r): return traffic.rides[int(r.ride)])
	check(car.race_safe and all.all(func(r): return r.car.race_safe),"alle fünf Wagen sind geschützt")
	for thing: Node3D in [car]+all.map(func(r): return r.car):
		thing._damage(40.0,1.0); thing.receive_bullet_damage(20,[0,1] as Array[int],&"rifle"); thing.condition.x = maxf(0.0,thing.condition.x-60.0); thing._update_damage_state(0.1)
		if thing.condition!=Vector4(100,100,100,100) or thing.burning or thing.wrecked or thing.tire_health<99.9: check(false,"%s nimmt Schaden: %s" % [thing.name,thing.condition])
	while races.races.has(id) and race.phase==Race.LINE: await physics_frame
	traffic._tick = 0.0
	# Der Wagen des Spielers fährt mit, sonst gäbe es um ihn herum keinen Verkehr.
	var deep := 0.0; var worst := ""; var long_deep := 0; var stand := [0.0,0.0,0.0,0.0]; var longest := 0.0; var hits := 0; var bus_near := 0
	var line: Dictionary = w.transit.lines.filter(func(l): return l.kind=="tram")[0]
	for i in 60*100:
		await physics_frame
		if not races.races.has(id): break
		var lead: Dictionary = all[1]
		if i%10==0 and lead.has("race"):
			var away: float = maxf(0.0,lead.gone-45.0); car.global_transform = Transform3D(Basis.IDENTITY,traffic._point_at(lead,away)+Vector3(0,-0.0,0)+Vector3(0,0.2,0)); race.done = maxf(race.done,away)
			p.global_position = car.global_position+Vector3.UP
		for k in 4:
			var r: Dictionary = all[k]
			if not r.has("race"): continue
			if absf(r.speed)<1.0: stand[k] += 1.0/60.0
			else: longest = maxf(longest,stand[k]); stand[k] = 0.0
			if r.speed<-0.5: hits += 1
			if i%10<5: continue
			var found := deepest(r)
			if found[0]>0.6 and not car.name==found[1]: long_deep += 1
			if found[0]>deep and not car.name==found[1]: deep = found[0]; worst = found[1]
	print("  tiefste Überschneidung %.2f m (%s), %d Bilder über 0,6 m, längster Stand %.1f s, Rückstöße %d Bilder" % [deep,worst,long_deep,longest,hits])
	print("  ",race.field.map(func(r): return [r.who,r.state,roundi(float(r.gone)-float(race.from))]))
	check(long_deep<30,"niemand fährt durch andere Fahrzeuge")
	check(longest<9.0,"niemand bleibt hängen"); check(race.field.any(func(r): return float(r.gone)-float(race.from)>900.0),"das Feld kommt voran")
	# Straßenbahn quer über alle Spuren: Hier kommt keiner durch.
	var racer: Dictionary = {}
	for r in all:
		if r.has("race"): racer = r
	if not racer.is_empty():
		var ahead: Vector3 = traffic._point_at(racer,racer.gone+45.0); var further: Vector3 = traffic._point_at(racer,racer.gone+46.0); var wall: float = racer.gone+45.0
		var tram: Dictionary = line.duplicate(); tram.display = Vector2(ahead.x,ahead.z); tram.display_yaw = atan2(further.x-ahead.x,further.z-ahead.z)+PI*0.5; tram.speed = 0.0
		var most := 0.0; var fast := 0.0
		w.transit.lines.append(tram); w.transit.set_physics_process(false)
		for i in 60*12:
			await physics_frame; tram.display = Vector2(ahead.x,ahead.z); most = maxf(most,racer.gone); fast = maxf(fast,racer.speed) if i>0 else 0.0
		w.transit.lines.erase(tram)
		check(most<wall-2.0 and most>wall-14.0,"Bahn quer: Fahrt endet davor (%.1f m Abstand, vorher %.0f m/s)" % [wall-most,fast])
		tram.display = Vector2(ahead.x,ahead.z)
		var before: float = racer.gone; await frames(60*6); check(racer.gone>before+20.0,"Bahn weg: Er fährt weiter")
		# Bus steht längs auf der eigenen Spur: außen herum, ohne ihn zu berühren
		w.transit.set_physics_process(true)
	races._finish(id,""); await frames(3); check(not car.race_safe,"danach zählt Schaden wieder"); car._damage(12.0,1.0); check(car.condition.x<100.0,"Aufprall kostet wieder Karosserie")
	print("failures: ",failures); quit(failures)
