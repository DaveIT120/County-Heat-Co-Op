extends SceneTree
## Tankstellen in beiden Städten und Tanken an der Säule.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20); w.clock.minutes = 720
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.market.refund(1,500)
	var stations: Array = w.city.buildings.filter(func(b): return b.has_meta("forecourt"))
	check(stations.size()==6 and stations.filter(func(b): return b.get_meta("style","")=="japan").size()==3,"je drei Tankstellen in beiden Städten (%d)" % stations.size())
	var cam := Camera3D.new(); cam.fov = 70; root.add_child(cam); var shots := "shots" in OS.get_cmdline_user_args()
	if shots:
		for c in root.find_children("*","CanvasLayer",true,false): c.hide()
	var space := w.get_world_3d().direct_space_state
	for site in stations:
		cam.global_position = site.to_global(Vector3(7,7,30)); p.teleport_on_foot(site.to_global(Vector3(1.5,1.0,site.footprint.y*0.5+6.2))); await frames(90)
		# Zufahrt: von der Straße zu den Säulen ohne Hindernis und ohne Stufe
		var free := true; var rough := 0.0; var last := INF; var hits := []
		for i in 24:
			var from: Vector3 = site.to_global(Vector3(0,5,site.footprint.y*0.5+6.0+i*0.5)); var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(site.to_global(Vector3(0,3.4,site.footprint.y*0.5+6.0+i*0.5)),from+Vector3.DOWN*9,1,[p.get_rid()]))
			var y: float = ground.position.y if not ground.is_empty() else -9.0
			if is_finite(last): rough = maxf(rough,absf(y-last))
			last = y
		check(rough<0.35,"%s: Zufahrt frei (Stufe %.2f)" % [site.name,rough])
		if shots:
			RenderingServer.render_loop_enabled = true; cam.global_position = site.to_global(Vector3(7,7,30)); cam.look_at(site.to_global(Vector3(0,1.0,6))); cam.make_current()
			for i in 6: await process_frame
			root.get_texture().get_image().save_png("/tmp/perf/x_fuel_%s.png" % site.name); RenderingServer.render_loop_enabled = false
	var site: Node3D = stations[0]; var pump: Vector3 = site.to_global(Vector3(4,0.1,site.footprint.y*0.5+6.2))
	p.teleport_on_foot(site.to_global(Vector3(4,1.0,site.footprint.y*0.5+7.8))); await frames(20)
	check(w.fuel_stations.offers(p)[0].id=="none","ohne Wagen nur ein Hinweis"); w.population.fleet.cheat_spawn(1,"sedan"); await frames(30)
	var car: Node3D = null
	for one in get_nodes_in_group("county_vehicle"):
		if "fuel" in one and "condition" in one and (car==null or one.global_position.distance_to(pump)<car.global_position.distance_to(pump)): car = one
	car.global_position = site.to_global(Vector3(1.6,0.6,site.footprint.y*0.5+6.2)); car.fuel = 20.0; await frames(40)
	var money: int = w.market.account(1).money; var offer: Array = w.fuel_stations.offers(p); check(offer[0].id=="start","Angebot: %s" % offer[0].text); w.fuel_stations.act(p,"start"); await frames(180)
	check(car.fuel>38.0 and car.fuel<44.0,"nach 3 s bei %d %%" % car.fuel); check(is_instance_valid(w.fuel_stations.filling[1].node),"Schlauch hängt")
	if shots:
		RenderingServer.render_loop_enabled = true; cam.global_position = site.to_global(Vector3(5.5,2.2,site.footprint.y*0.5+11)); cam.look_at(car.global_position+Vector3.UP*0.5)
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/x_fuel_hose.png"); RenderingServer.render_loop_enabled = false
	await frames(620); check(car.fuel>=99.9 and w.fuel_stations.filling.is_empty(),"Tank voll, Säule stoppt"); check(absi(money-int(w.market.account(1).money)-72)<=2,"bezahlt: $%d" % (money-int(w.market.account(1).money)))
	car.fuel = 10.0; w.fuel_stations.act(p,"start"); await frames(60); p.teleport_on_foot(site.to_global(Vector3(4,1.0,30))); await frames(10); check(w.fuel_stations.filling.is_empty(),"weggehen beendet das Tanken")
	print("fuel failures=",failures); quit(failures)
