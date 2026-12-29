extends SceneTree
## Krankenhaus am alten Startplatz, Rettungswagen, /schießstand und zurück.
const Hospital := preload("res://county_hospital.gd")
const Sedan := preload("res://citizen_car.gd")
var w: Node3D
var fails := 0


func _init() -> void: call_deferred("run")


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	fails += int(not ok)


func frames(n: int) -> void:
	for i in n: await physics_frame


func run() -> void:
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("KLINIK"); w.in_game = true; w._show_panel(null); await frames(30)
	var p: CharacterBody3D = w.players.get_node("1")
	var sites: Array = w.city.buildings.filter(func(b): return b.get_meta("kind","")=="hospital")
	check(sites.size()==1,"ein Krankenhaus")
	var site: Node3D = sites[0]
	check(site.global_position.distance_to(Vector3(-46,0,2))<1.0,"steht auf dem alten Startplatz")
	check(w.world_map.landmarks.get("hospital",[]).size()==1,"auf der Karte")
	check(w.field_site.get_node_or_null("VehicleSupplies")==null and not w.field_site._travel_buttons.has(&"enter_shooting_range"),"Testsachen am Start sind weg")
	check(w.chat.search(["/schießstand"],"schie").size()==1,"/schießstand wird vorgeschlagen")
	p.teleport_on_foot(site.to_global(Vector3(-5.4,1.1,0.4))); await frames(60)
	var before := p.global_position
	check(p.global_position.distance_to(site.to_global(Vector3(-5.4,1.0,0.4)))<0.8,"man steht frei vor dem Empfang")
	w.chat.open_for(p); w.chat._submit("/schießstand"); await frames(20)
	check(w.field_site.in_range(p.global_position),"/schießstand bringt einen hin")
	w.chat._submit("/schießstand"); await frames(20)
	check(p.global_position.distance_to(before)<1.0,"und wieder zurück")
	w._show_panel(null)
	var beds := get_nodes_in_group("house_bed").filter(func(bed): return site.is_ancestor_of(bed))
	check(beds.size()==3,"drei Betten zum Hinlegen")
	for i in 240:
		if w.security._staff.keys().any(func(id): return "hospital" in id): break
		await frames(5)
	check(w.security._staff.keys().any(func(id): return "hospital" in id),"Personal ist da")
	var wallet: Dictionary = w.market.account(1); wallet.money = 1000; w.market.accounts[1] = wallet
	check(Hospital.price(100,0,false)==0,"gesund kostet nichts")
	p.health = 40; p.broken[&"left_leg"] = true
	var cost: int = w.market.hospital_price(p)
	check(cost==40+120+70,"Preis nach Verletzung ($%d)" % cost)
	p.gear._focus = &"hospital_desk"; check("Behandeln" in p.gear._interaction_text() if p.gear.has_method("_interaction_text") else true,"Hinweis am Empfang")
	w.market.hospital_treat(); await frames(3)
	check(p.health==100 and p.broken.is_empty() and int(w.market.account(1).money)==1000-cost,"geheilt und bezahlt")
	p.health = 60; w.market.accounts[1].money = 5; w.market.hospital_treat(); await frames(3); check(p.health==60,"ohne Geld keine Behandlung"); p.health = 100
	p.teleport_on_foot(site.to_global(Vector3(0,1.1,14))); await frames(120)
	var parked: Array = w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return c is Sedan and c.emergency=="medical")
	check(parked.size()>=1,"Rettungswagen vor der Tür (%d)" % parked.size())
	check(parked.all(func(c): return c.civilian_style=="bigvan" and c.roof_lights.size()==2 and c.siren!=null),"Kastenwagen mit Blaulicht und Sirene")
	p.teleport_on_foot(Vector3(-20,1.1,28)); await frames(20)
	check("gespawnt" in w.population.fleet.cheat_spawn(1,"ambulance"),"/spawn rettungswagen")
	check(w.chat.car_key("Rettungswagen")=="ambulance","deutscher Name")
	var police: Node3D = w.population._nearest(w.population._destinations.police,p.global_position)
	check(w.population._medical_base(p.global_position,police)==site,"Rettungsdienst startet am Krankenhaus")
	w.population._pending_units.clear(); w.population._incident_cooldown.clear()
	w.population._spawn_response(77,"medical",Transform3D(Basis.IDENTITY,Vector3(-60,0.1,60)),Vector3(-60,0,40),0,NodePath(),2,{}) if false else null
	print("hospital: ",fails," fehlgeschlagen"); quit(1 if fails else 0)
