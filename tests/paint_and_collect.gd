extends SceneTree
## Lackierwerkstatt, Waffenladen, Sammlerwaffen und Enzyklopädie.
const Book := preload("res://encyclopedia.gd")
const Kit := preload("res://paint_kit.gd")
const Catalog := preload("res://weapon_catalog.gd")
const GOLD := &"gold_revolvers"
var failures := 0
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
func run() -> void:
	Book.dry = true
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1")
	p.godmode = true
	await frames(60)
	Book.use(str(p.appearance.get("id","")))
	Book._found = {}
	var market: Node3D = w.market
	market.accounts[1] = {"money":1000,"xp":0}
	# Farbwerte
	check(Kit.hex("#FF8000")==Color("#ff8000") and Kit.hex("0af")!=null and Kit.hex("quatsch")==null,"Hexcode wird gelesen")
	check(Kit.clean({0:"zz",99:"#fff","x":1},17).is_empty(),"Unsinn aus dem Netz fällt weg")
	# Werkstatt: durch die Gasse hineinfahren.
	var g: Node3D = w.mod_garage
	check(g.ready_to_use,"Werkstatt gefunden")
	p.teleport_on_foot(g.approach()+Vector3.UP)
	await frames(30)
	var car: CharacterBody3D = null
	for q in w.find_children("*","CharacterBody3D",true,false):
		if q.name=="CountySedan": car = q
	var start: float = w.city.mod_garage.front-w.city.mod_garage.back-g.DEPTH+3.0
	car._heading = g.global_rotation.y
	car.global_transform = Transform3D(g.global_basis,g.to_global(Vector3(0,0.7,start)))
	car.speed = 0.0
	await frames(20)
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.5)
	await frames(5)
	car.take_driver_seat(1)
	car.engine_on = true
	await frames(60)
	# Rundumblick vom Fahrersitz: Haube, Kofferraum und Räder tauchen nicht auf, der Innenraum schon.
	var around := {}
	var seat_eye := Camera3D.new()
	w.add_child(seat_eye)
	seat_eye.make_current()
	for yaw in range(-180,180,9):
		for pitch in range(-60,31,9):
			seat_eye.global_transform = Transform3D(car.global_basis*Basis.from_euler(Vector3(deg_to_rad(pitch),deg_to_rad(yaw),0)),p.tracer_eye_origin())
			around[w.field_site.looked_at(p)] = true
	print("Sitz: ",around.keys())
	check(not around.keys().any(func(id): return id in [&"car_hood",&"car_trunk"] or str(id).begins_with("car_wheel")) and around.has(&"car_ignition"),"Vom Sitz aus nur der Innenraum")
	p.camera.make_current(); seat_eye.queue_free()
	var stuck := 0
	var reached := false
	for i in 900:
		var at: Vector3 = g.to_local(car.global_position)
		car.speed = 0.0 if at.z<-4.4 else 4.0
		if at.z<-4.4:
			reached = true
			break
		var before := at.z
		await physics_frame
		stuck = stuck+1 if absf(g.to_local(car.global_position).z-before)<0.005 else 0
		if stuck>120: break
	print("Ort ",g.to_local(car.global_position))
	check(reached,"Auto kommt durch die Gasse in die Werkstatt")
	check(await until(func(): return w._active_panel==w.paint_view),"Tor zu, Licht an, Lackierung offen")
	check(g._closed>0.99 and g._lamps[0].visible,"Tor geschlossen und Lampen an")
	var view: Control = w.paint_view
	view.select(Kit.Zone.HOOD); view.choose(Color("#c81e3a"))
	view.select(Kit.Zone.RIMS); view.choose(Color("#25c2c7"))
	check(car.paint_job.is_empty(),"Erst beim Bezahlen wird das Auto lackiert")
	market.account(1).money = 1000
	view._finish()
	check(await until(func(): return not car.paint_job.is_empty()),"Auto lackiert")
	check(car.zone_color(Kit.Zone.HOOD).is_equal_approx(Color("#c81e3a")) and market.account(1).money==1000-g.PRICE,"Farbe stimmt, $%d bezahlt" % g.PRICE)
	check(await until(func(): return g.peer==0 and g._closed<0.01),"Tor geht wieder auf")
	await frames(200)
	check(g.peer==0 and w._active_panel==null,"Bleibt offen, bis der Wagen draußen war")
	car._use_control(1,&"exit_car") if car.has_method("_use_control") else null
	await frames(60)
	# Waffenladen
	p.teleport_on_foot(market.shop.to_global(Vector3(0,1,2.0)))
	check(await until(func(): return w.security._staff.keys().any(func(id): return "guns" in id)),"Verkäufer steht hinter dem Tresen")
	market.account(1).money = 500
	market.purchase(&"pistol")
	check(market.account(1).money==390,"Pistole gekauft")
	check(p.gear.inventory.count(&"pistol")==1,"Gekauftes liegt im Inventar")
	# Schon dabei: Die zweite Pistole liegt auf der Werkbank und lässt sich trotz „Waffe lackieren“ greifen.
	market.account(1).money = 1000
	var bench: Vector3 = market.shop.to_global(Vector3(6.1,1.0,-2.0))
	p.teleport_on_foot(market.shop.to_global(Vector3(6.1,1.0,-0.8)))
	await frames(40)
	var known_pickups: Array = w.field_site._pickups.keys()
	market.purchase(&"pistol")
	await frames(60)
	var laid: Array = w.field_site._pickups.keys().filter(func(id): return id not in known_pickups)
	check(laid.size()==1 and p.gear.inventory.count(&"pistol")==1,"Was nicht geht, liegt auf dem Tisch")
	if laid.size()==1:
		var goods: Node3D = w.field_site._pickups[laid[0]]
		check(goods.global_position.distance_to(bench)<0.9 and goods.global_position.y>bench.y-0.1,"Liegt oben auf der Werkbank")
		var eye := Camera3D.new()
		w.add_child(eye)
		eye.look_at_from_position(p.global_position+Vector3.UP*0.7,goods.global_position)
		eye.make_current()
		await frames(2)
		check(w.field_site.looked_at(p)==laid[0],"E hebt die Ware auf statt zu lackieren")
		eye.look_at_from_position(p.global_position+Vector3.UP*0.7,bench+Vector3(-0.75,0.15,0.05))
		await frames(2)
		check(w.field_site.looked_at(p)==&"gun_paint","Daneben bleibt es beim Lackieren")
		p.camera.make_current(); eye.queue_free()
	p.teleport_on_foot(market.shop.to_global(Vector3(0,1,2.0)))
	await frames(20)
	market.account(1).money = 50000
	market.purchase(GOLD)
	check(market.account(1).money==50000,"Sammlerwaffe ohne Fund nicht käuflich")
	# Vom Mitspieler bekommen zählt nicht als Fund.
	p.gear.receive_stack(GOLD,1,{"parts":Catalog.factory_parts(GOLD),"loaded":12})
	p.gear._refresh()
	check(p.gear.inventory.count(GOLD)==1 and not Book.found(GOLD),"Geschenkte Sammlerwaffe schaltet nichts frei")
	p.gear.receive_stack(&"compact_pistol",1,{"parts":Catalog.factory_parts(&"compact_pistol"),"loaded":5})
	p.gear._refresh()
	check(Book.found(&"compact_pistol"),"Normale Waffe steht in der Enzyklopädie")
	check(Book.status(GOLD,market,1).state==Book.State.MISSING and Book.status(&"light_mg",market,1).state==Book.State.LOCKED and Book.status(&"heavy_pistol",market,1).state==Book.State.BUYABLE,"Zustände: fehlt, gesperrt, käuflich")
	# Fund bei Kranich
	var heist: Node3D = w.heist
	check(not w.collectors.spot(GOLD).is_finite(),"Vor dem Kampf liegt nichts da")
	heist.quest.boss_down = true
	heist.quest.scene = "c7"
	if not 1 in heist.crew: heist.quest.crew = PackedInt32Array([1])
	check(1 in heist.crew and w.collectors.spot(GOLD).is_finite(),"Nach Kranichs Tod liegen die Revolver da")
	await frames(40)
	check(w.collectors._stands.has(GOLD) and w.collectors._stands[GOLD].visible,"Stück sichtbar")
	w.collectors.take(&"collector_gold_revolvers",p.gear)
	check(Book.found(GOLD) and p.gear.inventory.count(GOLD)==1,"Selbst gefunden: freigeschaltet, kein doppeltes Paar")
	await frames(40)
	check(not w.collectors._stands[GOLD].visible,"Fundstück ist weg")
	heist.quest.boss_down = false
	market.purchase(GOLD)
	check(market.account(1).money==50000-market.COLLECTOR_PRICE,"Danach für $%d im Laden" % market.COLLECTOR_PRICE)
	# Waffe lackieren
	market.account(1).money = 100
	market.paint_gun(GOLD,{0:Color("#112233")})
	check(not p.gear.finish(GOLD).is_empty() and market.account(1).money==40,"Waffe lackiert und bezahlt")
	market.paint_gun(GOLD,{})
	check(not p.gear.finish(GOLD).is_empty(),"Ohne Geld bleibt alles, wie es ist")
	# Enzyklopädie: alles hat einen Eintrag
	var broken: Array = []
	for id in Book.all():
		if Catalog.item(id).is_empty() or not Catalog.item(id).has("name"): broken.append(id)
	check(broken.is_empty(),"Alle %d Einträge gültig %s" % [Book.all().size(),broken])
	check(Book.entries("Fahrzeugteile").size()==load("res://vehicle_parts.gd").PARTS.size(),"Jedes Fahrzeugteil steht nur einmal da")
	check(GOLD in Book.entries("Waffen") and GOLD in Book.entries("Sammlerstücke") and &"vespers_hat" in Book.entries("Kleidung") and &"vespers_hat" in Book.entries("Sammlerstücke"),"Sammlerstücke stehen in beiden Reitern")
	check(Catalog.item(&"vespers_hat").rarity==Catalog.COLLECTOR and Book.status(&"vespers_hat",market,1).state==Book.State.MISSING,"Vespers Zylinder ist ein Sammlerstück")
	p.gear.receive_stack(&"vespers_hat",1,{}); p.gear.receive_stack(&"tires_l2",1,{}); p.gear.receive_stack(&"tires_l4",1,{})
	p.gear._refresh()
	check(not Book.found(&"vespers_hat"),"Geschenkter Zylinder zählt nicht")
	check(Book.known(&"tires") and Book.levels(&"tires")==[2,4] and Book.rarity(&"tires")==4 and not Book.known(&"fuel_can"),"Reifen: zwei Seltenheiten, Rahmen zeigt die beste")
	w.field_menu.open(p.gear,false); w._show_panel(w.field_menu)
	for tab: String in Book.TABS:
		preload("res://encyclopedia_panel.gd").tab = tab
		w.field_menu.show_encyclopedia()
		await process_frame
	preload("res://encyclopedia_panel.gd").tab = "Sammlerstücke"
	w.field_menu.show_encyclopedia()
	await process_frame
	w.field_menu._content.get_child(0)._open(GOLD)
	await frames(5)
	check(is_instance_valid(w.field_menu._inspect),"Gefundenes groß ansehen")
	w.field_menu.stop_inspecting()
	preload("res://encyclopedia_panel.gd").tab = "Fahrzeugteile"
	w.field_menu.show_encyclopedia()
	await process_frame
	w.field_menu._content.get_child(0)._open(&"tires")
	await frames(5)
	check(w.field_menu._inspect.current().levels==[2,4] and w.field_menu._inspect._title.text=="Ersatzreifen","Fahrzeugteil zeigt Werte je Seltenheit")
	w.field_menu.stop_inspecting()
	w._show_panel(null)
	market._hand_over(1,&"spark_plug",1)
	check(p.gear.inventory.count(&"spark_plug")==1,"Werkstattteile landen auch im Inventar")
	# Cheat /collector
	Book._found = {}
	for id: StringName in [GOLD,&"vespers_hat"]:
		for i in range(p.gear.inventory.slots.size()-1,-1,-1):
			if p.gear.inventory.slots[i].item==id: p.gear.inventory.slots.remove_at(i)
		p.gear._weapons.erase(id)
	var chat: Control = root.find_children("*","PanelContainer",true,false).filter(func(node): return node.has_method("_give_collector"))[0]
	chat.player = p
	chat._submit("/collector 1")
	check(Book.found(GOLD) and p.gear.inventory.count(GOLD)==1 and not Book.found(&"vespers_hat"),"/collector 1: Goldrevolver")
	chat._submit("/collector %d" % (Book.entries("Sammlerstücke").find(&"vespers_hat")+1))
	check(Book.found(&"vespers_hat") and p.gear.inventory.count(&"vespers_hat")==1 and market.clothing_unlocked(market.account(1),&"vespers_hat"),"/collector 2: Vespers Zylinder")
	chat._submit("/collector 1")
	check(p.gear.inventory.count(GOLD)==1,"Kein zweites Paar")
	for bad in ["/collector","/collector 0","/collector 99","/collector abc"]: chat._submit(bad)
	print(chat.history.text)
	print("failures ",failures)
	quit(1 if failures else 0)
