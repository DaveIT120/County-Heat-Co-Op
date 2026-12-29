extends SceneTree
## Molotows (Spieler, Banden, Bosse), Brände, Feuerwehr, Hubschrauber-Ausführungen und Kauf übers Handy.
const Kits := preload("res://aircraft_kits.gd")
const Gangs := preload("res://county_gangs.gd")
var w: Node3D
var fails := 0


func _init() -> void: call_deferred("run")


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	fails += int(not ok)


func frames(n: int) -> void:
	for i in n: await physics_frame


func shot(name: String, at: Vector3, to: Vector3) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam := Camera3D.new(); root.add_child(cam); cam.look_at_from_position(at,to); cam.far = 600; cam.make_current(); await frames(2)
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	RenderingServer.force_draw(); root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % name)
	RenderingServer.render_loop_enabled = false; cam.queue_free()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("FEUER"); w.in_game = true; await frames(30)
	for box in root.find_children("*","Window",true,false): box.hide()
	w._show_panel(null)
	w.clock.minutes = 12*60
	var p: CharacterBody3D = w.players.get_node("1"); var fleet: Node3D = w.population.fleet; var fires: Node3D = w.fires; var ord: Node3D = w.ordnance
	if p.appearance.is_empty() or not p.appearance.has("id"): p.appearance = {"id":"feuer-test","name":"Feuer","boxers":0,"skin":1,"hair":1,"eyes":1,"face":0,"cut":0,"build":0}
	# Startplatz
	check(get_nodes_in_group("player_helicopter").filter(func(h): return h.global_position.distance_to(Vector3(-46,0,-10))<60).is_empty(),"keine Hubschrauber mehr am Start")
	var clinic: Node3D = w.city.buildings.filter(func(b): return b.get_meta("kind","")=="hospital")[0]
	check(clinic.get_node_or_null("Dachhubschrauber")!=null,"Bettenhaus mit Rettungshubschrauber auf dem Dach")
	await shot("klinik_vorn",clinic.to_global(Vector3(22,19,34)),clinic.to_global(Vector3(0,8,-4)))
	await shot("klinik_hinten",clinic.to_global(Vector3(-26,24,-38)),clinic.to_global(Vector3(0,9,-10)))
	# Wachen
	var stations: Array = w.city.buildings.filter(func(b): return b.get_meta("kind","")=="firehouse")
	check(stations.size()==3,"drei Feuerwachen (%d)" % stations.size())
	check(w.world_map.landmarks.get("firehouse",[]).size()==3,"auf der Karte")
	var station: Node3D = stations[0]
	p.teleport_on_foot(station.to_global(Vector3(4.5,1.1,5))); await frames(150)
	check(p.global_position.distance_to(station.to_global(Vector3(4.5,1,5)))<1.0,"man steht frei in der Halle")
	var engine: Array = fleet.get_node("Vehicles").get_children().filter(func(c): return c.get("emergency")=="fire")
	check(engine.size()>=1,"Löschfahrzeug steht in der Halle")
	await shot("wache_vorn",station.to_global(Vector3(11,7,24)),station.to_global(Vector3(0,3,2)))
	await shot("wache_innen",station.to_global(Vector3(8.5,3.3,7.4)),station.to_global(Vector3(-4,1,-4)))
	if not engine.is_empty():
		var e: Node3D = engine[0]
		await shot("fahrzeug",e.to_global(Vector3(-4.2,2.6,-5.0)),e.to_global(Vector3(0,1.2,0)))
		await shot("fahrzeug_heck",e.to_global(Vector3(3.8,2.9,7.0)),e.to_global(Vector3(0,1.4,1)))
	# Molotow auf offener Straße
	var road: Vector3 = w.population._ground(Vector2(-20,28)); p.teleport_on_foot(road+Vector3.UP); await frames(20)
	var target := road+Vector3(9,0,0)
	ord.throw_item(1,&"molotov",road+Vector3.UP*1.6,preload("res://boss_powers.gd")._lob(road+Vector3.UP*1.6,target,1.0))
	check(ord._flying.size()==1,"Flasche fliegt")
	for i in 150:
		await physics_frame
		if not ord._fires.is_empty(): break
	check(ord._flying.is_empty() and ord._fires.size()>=4,"zerspringt beim Aufprall, %d Flammen" % ord._fires.size())
	if ord._fires.is_empty(): print("Abbruch"); quit(1); return
	var hot: Vector3 = ord._fires[0].at
	await frames(20); await shot("molotow",hot+Vector3(5,3,5),hot+Vector3.UP*0.6)
	for i in 600:
		await physics_frame
		if not fires.blazes.is_empty(): break
	check(fires.blazes.size()==1,"daraus wird ein Brand")
	var fire: Dictionary = fires.blazes[0]
	await frames(60*6)
	check(float(fire.called)>=0.0,"Feuerwehr gerufen")
	var unit := {}
	for i in 60*90:
		await physics_frame
		for data in w.population._dispatches:
			if data.role=="fire": unit = data
		if not unit.is_empty() and float(unit.arrival)>=0.0: break
	check(not unit.is_empty(),"Löschfahrzeug ist unterwegs"); check(not unit.is_empty() and float(unit.arrival)>=0.0,"und kommt an")
	check(not w.population._dispatches.any(func(d): return d.role=="medical" and d.approach.distance_to(fire.at)<10),"kein Rettungswagen für bloßes Feuer")
	if not unit.is_empty():
		check(unit.car.emergency=="fire" and unit.crew.size()==3 and unit.crew.all(func(m): return m.response_uniform=="fire" and not m.armed),"drei Feuerwehrleute ohne Waffen")
		var seen := false
		for i in 60*60:
			await physics_frame
			if fires.blazes.is_empty(): break
			if not seen and unit.crew.any(func(m): return is_instance_valid(m.body) and m.body.get_node_or_null("Strahlrohr") and m.body.get_node("Strahlrohr").visible):
				seen = true; await frames(40)
				var man: Node3D = unit.crew.filter(func(m): return m.body.get_node_or_null("Strahlrohr"))[0]
				await shot("loeschen",(man.global_position+fire.at)*0.5+Vector3(5,2.6,5),(man.global_position+fire.at)*0.5+Vector3.UP)
				await shot("feuerwehrmann",man.global_position-man.global_basis.z*1.6+man.global_basis.x*1.5+Vector3.UP*1.6,man.global_position+Vector3.UP*1.1)
		check(seen,"mit Strahlrohr"); check(fires.blazes.is_empty(),"Brand gelöscht")
		for i in 60*30:
			await physics_frame
			if not w.population._dispatches.any(func(d): return d.role=="fire"): break
		check(not w.population._dispatches.any(func(d): return d.role=="fire"),"danach rücken sie ab")
	# Kleines Feuer geht allein aus
	ord.ignite(target+Vector3(0,0.3,12),0,3.0); await frames(60*6); check(fires.blazes.is_empty(),"eine einzelne Flamme ruft niemanden")
	# Banden werfen
	var record := {}
	var spot: Vector3 = w.population._ground(Vector2(-20,28)); var index := -1
	for i in w.gangs.areas.size():
		if str(w.gangs.areas[i].kind)=="gang": index = i; break
	if index>=0:
		record = w.gangs.enlist(index,spot+Vector3(-12,0,0)); record.data.bottles = 1; record.data.bottle_at = 0.0; await frames(3)
		var threw: bool = w.gangs._molotov(record,spot,w.clock.seconds())
		check(threw and ord._flying.any(func(s): return s.kind==&"molotov"),"Bandenmitglied wirft einen Molotow")
		check(not w.gangs._molotov(record,spot,w.clock.seconds()),"aber nicht mehrere hintereinander")
		w.extras.remove(record.id)
	else: check(false,"keine Bande gefunden")
	await frames(240); ord.quench(spot,40.0); fires.blazes.clear()
	# Hubschrauber
	p.teleport_on_foot(w.population._ground(Vector2(-20,28))+Vector3.UP); await frames(20)
	w.market.accounts[1] = {"money":500000,"xp":0}
	fleet.order_helicopter("fire"); check(int(w.market.account(1).money)==500000,"unter der Stufe nicht zu kaufen")
	w.market.accounts[1].xp = 99999; w.phone._show_store(); w.phone._department = "Luftfahrt"; w.phone._fill_shelf(); check(w.phone._shelf.get_child_count()==15,"fünf Angebote im Handy")
	w._show_panel(null)
	var field: Vector3 = _open_spot(); p.teleport_on_foot(field+Vector3.UP); await frames(30)
	fleet.order_helicopter("fire"); await frames(10)
	check(int(w.market.account(1).money)==500000-int(Kits.KINDS.fire.price),"Löschhubschrauber gekauft")
	var mine: Array = fleet.garage_list(1); check(mine.size()==1 and mine[0].style=="fire" and mine[0].price==Kits.KINDS.fire.price,"steht bei den eigenen Fahrzeugen")
	var craft: Node3D = null
	for car in fleet.get_node("Vehicles").get_children():
		if car.is_in_group("player_helicopter"): craft = car
	check(craft!=null and craft.role=="fire" and craft.player_owned,"und steht vor einem")
	if craft:
		fleet._retire(fleet._records[mine[0].id],craft); await frames(3); fleet.summon_owned(1,mine[0].id); await frames(5)
		craft = fleet._records[mine[0].id].car; check(is_instance_valid(craft) and craft.role=="fire","lässt sich wieder rufen")
		w.car_manager.selected = mine[0].id; w.car_manager.receive(fleet.garage_list(1)); check(w.car_manager._stand.get_child_count()==1,"Vorschau bei „Meine Autos“")
		var below: Vector3 = w.population._ground(Vector2(craft.global_position.x,craft.global_position.z))
		fires.start(below,0,0.5); var before: float = fires.blazes[0].strength
		craft.global_position.y += 14.0; craft.driver_id = 1; craft._door_time = 0.0; craft.work(Vector3.DOWN); check(fires.blazes[0].strength<before-0.2 and craft.charges==craft.TANKS-1,"Wasser von oben löscht")
		craft.driver_id = 0; craft.global_position.y -= 13.5; fires.blazes.clear(); ord.quench(below,30.0)
	var saved: Dictionary = load("res://county_checkpoint.gd").county(w); check(saved.garages.has(mine[0].id) and int(saved.garages[mine[0].id][2])==-25,"im Spielstand")
	for role: String in Kits.KINDS:
		var model: String = fleet.HELICOPTERS.find_key(role)
		for car in fleet.get_node("Vehicles").get_children():
			if car.is_in_group("player_helicopter") or car.global_position.distance_to(field)<16.0: car.free()
		p.teleport_on_foot(field+Vector3.UP); await frames(5)
		check("gespawnt" in fleet.cheat_spawn(1,model),"/spawn "+model); await frames(20)
		for car in fleet.get_node("Vehicles").get_children():
			if car.is_in_group("player_helicopter"):
				check(car.role==role,"Ausführung "+role); await shot("heli_"+role,car.to_global(Vector3(-6.2,3.0,-6.2)),car.to_global(Vector3(0,1.2,0.8)))
				if role=="military":
					ord._flying.clear(); car.driver_id = 1; car._door_time = 0.0; car.work(-car.global_basis.z); check(ord._flying.size()==1 and ord._flying[0].kind==&"rocket","Rakete aus dem Behälter")
					await frames(6); check(not car.wrecked,"trifft nicht den eigenen Hubschrauber"); car.driver_id = 0
	print("fire_and_flight: ",fails," fehlgeschlagen"); quit(1 if fails else 0)


func _open_spot() -> Vector3:
	for x in range(-400,400,40):
		for z in range(-400,400,40):
			var at: Vector3 = w.population._ground(Vector2(x,z))
			var box := BoxShape3D.new(); box.size = Vector3(26,8,30)
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = box; q.transform.origin = at+Vector3.UP*5.2; q.collision_mask = 1
			if w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(): return at
	return Vector3.ZERO
