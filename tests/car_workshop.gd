extends SceneTree
## Werkstatt-Mechaniker, Anbauteile in der Mod-Garage und die Fahrzeugansicht. Mit -- shots: Bilder.
const Mods := preload("res://car_mods.gd")
const Rig := preload("res://car_mod_rig.gd")
const Parts := preload("res://vehicle_parts.gd")
const Catalog := preload("res://weapon_catalog.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(condition: Callable, limit := 900) -> bool:
	for i in limit:
		if condition.call(): return true
		await physics_frame
	return false
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	preload("res://encyclopedia.gd").dry = true
	# Katalog
	for id: StringName in Mods.ITEMS:
		if Rig.parts(id).is_empty() or Catalog.item(id).is_empty(): check(false,"Modell und Eintrag für %s" % id)
	check(Mods.ITEMS.size()==22,"22 Anbauteile mit Modell")
	check(Mods.clean({"spoiler":"mod_duck",&"roof":&"mod_duck","x":1,3:&"mod_fin"})=={&"roof":&"mod_duck"},"Falsche Plätze fallen weg")
	var tuned := 0
	for i in 1000: tuned += int(not Mods.street(i).is_empty())
	check(tuned>25 and tuned<90,"%d von 1000 Autos sind getunt" % tuned)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for c in root.find_children("*","Window",true,false): c.hide()
	w.clock.set_period("day")
	p = w.players.get_node("1")
	p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var market: Node3D = w.market
	market.accounts[1] = {"money":5000,"xp":0}
	var action: StringName = market._workshop_controls.keys()[0]
	var entry: Dictionary = market._workshop_controls[action]
	var site: Node3D = entry.site
	p.teleport_on_foot(entry.control.to_global(Vector3(0,-0.6,1.7)))
	await frames(40)
	# Ohne Auto: Teile mitnehmen geht.
	market.order_workshop(action,{"service":&"spark_plug","install":false})
	await frames(4)
	check(p.gear.inventory.count(&"spark_plug")==1 and market.account(1).money==4976,"Teil zum Mitnehmen gekauft")
	market.order_workshop(action,{"service":&"repair"})
	check(market.account(1).money==4976 and w.workshop.jobs.is_empty(),"Ohne Auto in der Bucht keine Reparatur")
	var car: CharacterBody3D = null
	for q in w.find_children("*","CharacterBody3D",true,false):
		if q.name=="CountySedan": car = q
	car.global_transform = Transform3D(entry.bay.global_basis,entry.bay.global_position+Vector3.UP*0.35)
	car._heading = car.horizontal_heading(); car.speed = 0.0
	await frames(40)
	check(market.workshop_car(action)==car,"Wagen steht in der Bucht")
	w.open_workshop(p.gear,action)
	await frames(6)
	check(w.field_menu.visible and w.field_menu._title.text=="Werkstatt","Werkstatt-Menü geht auf")
	var panel: Node = w.field_menu._content.get_child(0)
	check(panel._slots.get_child_count()==15,"15 Plätze am Wagen")
	check(not w.field_menu.find_children("*","Button",true,false).any(func(b): return "ack" in b.text),"Kein Lackieren in der Werkstatt")
	await frames(30); await shot("werkstatt")
	# Reparatur mit Szene
	car.condition = Vector4(40,50,100,30)
	car.wheel_entities[1].set_health(20.0)
	market.order_workshop(action,{"service":&"repair"})
	await frames(2)
	check(w.workshop.watching.size()>0 and car.in_service and market.account(1).money==4676,"Reparatur bezahlt, Szene läuft")
	check(not p.input_enabled and not w.field_menu.visible,"Während der Szene keine Steuerung")
	car.request_control(&"enter_car")
	await frames(2)
	check(car.driver_id==0,"Niemand steigt während der Arbeit ein")
	var worst := 9.0
	for part in w.workshop.watching.plan:
		if part.kind=="work":
			var chest: Vector3 = w.workshop.watching.base*(part.at as Vector3)+Vector3.UP*1.1
			for k in 8:
				var q := PhysicsRayQueryParameters3D.create(chest,chest+Vector3(sin(k*TAU/8.0),0,cos(k*TAU/8.0))*0.32,1)
				q.exclude = [car.get_rid(),p.get_rid()]; q.hit_from_inside = true
				if not w.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): worst = 0.0
	check(worst>0.0,"Mechaniker steckt an keinem Arbeitsplatz in einer Wand")
	var hood := [false]
	var seen := {}
	var job: Dictionary = w.workshop.watching
	while not w.workshop.jobs.is_empty():
		hood[0] = hood[0] or car.hood_open
		var index: int = w.workshop._segment(job)
		if not seen.has(index) and job.time>job.plan[index].from+(job.plan[index].to-job.plan[index].from)*0.5:
			seen[index] = true
			await shot("rep%d_%s" % [index,job.plan[index].kind])
			var eye: Vector3 = w.workshop._camera.global_position
			var worker: Vector3 = job.worker.global_position+Vector3.UP*0.4
			check(w.workshop._camera.current and w.workshop._room(job,worker,eye)>0.9,"Freie Sicht in Einstellung %d" % index)
		await physics_frame
	check(hood[0] and not car.hood_open,"Haube auf und wieder zu")
	check(car.condition==Vector4(100,100,100,100) and car.wheel_entities[1].health==100.0,"Alles repariert")
	check(p.input_enabled and p.camera.current and not car.in_service and w.workshop.get_child_count()<=3+24,"Danach läuft das Spiel normal weiter")
	# Eigenes Teil einbauen lassen, bessere Teile bleiben drin
	car.wheel_entities[2].set_health(10.0)
	p.gear.receive_stack(&"tires_l4",1,{})
	market.order_workshop(action,{"service":&"tires_l4","own":true,"wheel":2})
	await frames(50)
	check(p.gear.inventory.count(&"tires_l4")==0 and car.wheel_entities[2].health<20.0,"Eigenes Teil abgegeben, noch nicht fertig")
	if shots:
		while w.workshop.watching.time<w.workshop.watching.plan[1].from+1.2: await physics_frame
		await shot("rad")
	w.workshop.skip()
	await frames(2)
	check(car.wheel_entities[2].part==&"tires_l4" and car.wheel_entities[2].health==100.0 and w.workshop.jobs.is_empty(),"Überspringen baut sofort ein")
	check(car._wheels[2].visible,"Rad ist wieder zu sehen")
	car.wheel_entities[2].set_health(10.0)
	market.order_workshop(action,{"service":&"tires","wheel":2})
	await frames(2); w.workshop.skip(); await frames(2)
	check(car.wheel_entities[2].part==&"tires_l4" and car.wheel_entities[2].health==100.0,"Besserer Reifen bleibt drauf")
	market.order_workshop(action,{"service":&"tires","wheel":2})
	await frames(2)
	check(w.workshop.jobs.is_empty(),"Heiles wird nicht verkauft")
	market.order_workshop(action,{"service":&"tune"})
	await frames(2); w.workshop.skip(); await frames(2)
	check(car.installed_parts[&"engine"]==&"engine_block_l3","Tuning Stufe 3")
	# Selbst einbauen aus der Fahrzeugansicht
	car.condition.z = 30.0
	p.teleport_on_foot(car.to_global(Vector3(1.4,1.0,-1.9)))
	await frames(20)
	w.field_menu.open(p.gear,false); w.field_menu.show_vehicle(); w._show_panel(w.field_menu)
	await frames(8)
	panel = w.field_menu._content.get_child(0)
	check(panel.car==car and panel.fits("ignition",&"spark_plug") and not panel.fits("engine",&"spark_plug"),"Ansicht zeigt den Wagen und passende Plätze")
	await shot("ansicht")
	panel.use(&"spark_plug","ignition")
	await create_timer(0.6).timeout
	await frames(4)
	check(w.service_dialog.visible and w.service_dialog.game!=null and car.hood_open,"Haube geht auf, Minispiel startet")
	await shot("spiel")
	w.service_dialog.game.win("ok")
	await until(func(): return not w.service_dialog.visible,240)
	await frames(4)
	check(car.condition.z>90.0 and p.gear.inventory.count(&"spark_plug")==0,"Zündkerze selbst eingebaut")
	# Tanken: das Ergebnis des Minispiels zählt
	car.fuel = 20.0; car.hood_open = true
	p.gear.receive_stack(&"fuel_can",1,{}); p.gear.site.focused_car = car
	p.gear.request_vehicle_service(&"fuel_can")
	await frames(3)
	check(is_equal_approx(w.service_dialog.game.tank,0.2),"Anzeige beginnt beim echten Tankstand")
	w.service_dialog.game.tank = 0.6
	w._show_panel(null); await frames(3)
	check(is_equal_approx(car.fuel,60.0) and p.gear.inventory.count(&"fuel_can")==0,"Abgebrochen: 60 Prozent bleiben drin")
	p.gear.receive_stack(&"fuel_can",1,{}); p.gear.site.focused_car = car
	p.gear.request_vehicle_service(&"fuel_can")
	await frames(3)
	w.service_dialog.game.tank = 1.0; w.service_dialog.game.win("ok")
	await until(func(): return not w.service_dialog.visible,240)
	check(is_equal_approx(car.fuel,100.0),"Geschafft: 100 Prozent im Tank")
	# Mod-Garage
	var g: Node3D = w.mod_garage
	car.global_transform = Transform3D(g.global_basis,g.to_global(Vector3(0,0.4,-4.7)))
	car._heading = car.horizontal_heading()
	await frames(20)
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.5)
	await frames(5)
	car.hood_open = false
	car.take_driver_seat(1)
	for id in [&"mod_duck",&"mod_gt_wing",&"mod_glow_pink"]: p.gear.receive_stack(id,1,{})
	check(await until(func(): return w.paint_view.visible,900),"Garage geht zu, Ansicht geht auf")
	var view: Control = w.paint_view
	view._show_mode(true)
	view.choose_slot(&"roof"); view.fit_part(&"mod_duck")
	view.fit_part(&"mod_fin")
	check(view.mods=={&"roof":&"mod_duck"},"Nur Teile, die man hat")
	view.choose_slot(&"spoiler"); view.fit_part(&"mod_gt_wing")
	check(car.mods.size()==2 and car._mod_rig.get_child_count()>=2 and view.total()==2*g.MOUNT,"Vorschau direkt am Wagen, Preis $%d" % view.total())
	await frames(20); await shot("garage")
	view.closed.emit()
	await frames(5)
	check(car.mods.is_empty() and p.gear.inventory.count(&"mod_duck")==1,"Abbrechen baut nichts ein")
	g._done_car = null
	await until(func(): return w.paint_view.visible,1500)
	view._show_mode(true)
	view.choose_slot(&"roof"); view.fit_part(&"mod_duck")
	view.choose_slot(&"glow"); view.fit_part(&"mod_glow_pink")
	var cash: int = market.account(1).money
	view._finish()
	await frames(5)
	check(car.mods=={&"roof":&"mod_duck",&"glow":&"mod_glow_pink"} and p.gear.inventory.count(&"mod_duck")==0 and market.account(1).money==cash-120,"Eingebaut und bezahlt")
	check(w.population.fleet.car_state(car).mods.size()==2,"Anbauteile stehen im gespeicherten Zustand")
	g._done_car = null
	await until(func(): return w.paint_view.visible,1500)
	view._show_mode(true)
	view.choose_slot(&"roof"); view.fit_part(&"")
	view._finish()
	await frames(5)
	check(not car.mods.has(&"roof") and p.gear.inventory.count(&"mod_duck")==1 and market.account(1).money==cash-120,"Abgebautes Teil kommt gratis zurück ins Inventar")
	# Geklauten Wagen kaufen
	check(g.price_for(car)==0,"Der Crew-Wagen steht nicht zum Verkauf")
	car.global_position += Vector3(0,0.3,40); car._set_driver(0); await frames(120)
	await frames(10)
	var fleet: Node = w.population.fleet
	p.teleport_on_foot(Vector3(-30,1.2,30))
	await frames(30)
	print(fleet.cheat_spawn(1,"muscle"))
	await frames(20)
	var loot: CharacterBody3D = fleet.get_node("Vehicles").get_children().filter(func(c): return c.civilian_style=="muscle")[0]
	loot.set_mods({&"spoiler":&"mod_biplane"}); loot.set_body_paint(Color("#123456"))
	loot.global_transform = Transform3D(g.global_basis,g.to_global(Vector3(0,0.4,-4.7)))
	loot._heading = loot.horizontal_heading()
	p.teleport_on_foot(loot.door_position()+Vector3.UP*0.5)
	await frames(5)
	loot.take_driver_seat(1)
	await until(func(): return w.paint_view.visible,1500)
	p.appearance["id"] = "probe"
	market.accounts[1].money = 5000
	check(view._buy.visible and "2090" in view._buy.text,"Kaufpreis ist Standard plus 10 Prozent (%s)" % view._buy.text)
	view.buy_wanted.emit()
	await frames(10)
	var own: Dictionary = market.account(1).get("vehicles",{})
	check(own.size()==1 and market.account(1).money==2910,"Gekauft und in der Garage eingetragen")
	var mine: Node3D = p.vehicle
	check(mine!=null and mine!=loot and str(mine.get_meta("fleet_record")).begins_with("Own_") and mine.mods=={&"spoiler":&"mod_biplane"} and mine.body_color==Color("#123456"),"Man sitzt weiter drin, Farbe und Teile bleiben")
	check(not is_instance_valid(loot),"Den alten Wagen gibt es nicht doppelt")
	mine._set_driver(0)
	await frames(130)
	w.car_manager.open()
	await frames(10)
	check(w.car_manager.visible and w.car_manager.cars.size()==1 and w.car_manager._stand.get_child_count()==1,"Garage-Menü zeigt den Wagen")
	w.car_manager._stand.get_child(0)
	check(not w.car_manager._stand.get_child(0).is_in_group("county_vehicle"),"Vorschau stört die Stadt nicht")
	await shot("menue")
	var id: String = w.car_manager.selected
	w.car_manager._do("name","Blaues Wunder")
	check(market.account(1).vehicles[id].name=="Blaues Wunder","Umbenannt")
	# Speichern und laden
	var Check := preload("res://county_checkpoint.gd")
	var saved: Dictionary = Check.county(w)
	fleet._retire(fleet._records[id],mine); fleet._records.erase(id)
	for key in saved.garages.keys():
		if key!=id: saved.garages.erase(key)
	Check.restore_county(w,saved)
	check(fleet._records.has(id) and fleet._records[id].state.mods.size()==1,"Eigener Wagen überlebt Speichern und Laden")
	p.teleport_on_foot(Vector3(-30,1.2,30)); await frames(30)
	fleet.manage(id,"call")
	await frames(10)
	check(is_instance_valid(fleet._records[id].car) and fleet._records[id].car.global_position.distance_to(p.global_position)<12.0,"Herbringen lassen")
	var back: Node3D = fleet._records[id].car
	back._explode(); await frames(5)
	w.car_manager.open(); await frames(3)
	check(w.car_manager.current().wrecked,"Schrott wird angezeigt")
	w.car_manager._do("rebuild"); await frames(5)
	check(not fleet._records[id].state.wrecked and fleet._records[id].state.mods.size()==1 and market.account(1).money==2910-475,"Wieder aufgebaut")
	w.car_manager._sell(); check(market.account(1).vehicles.size()==1,"Verkaufen fragt nach")
	w.car_manager._sell(); await frames(3)
	check(market.account(1).vehicles.is_empty() and market.account(1).money==2910-475+1140,"Verkauft für 60 Prozent")
	print("failures ",failures)
	quit(failures)
