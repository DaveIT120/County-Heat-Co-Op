extends SceneTree
## Waffenplätze 1 bis 4, Kofferraum je Wagen und Ausbau, Körper im Kofferraum, Polizei rufen, Geld für Täter.
const Trunk := preload("res://car_trunk.gd")
const Inventory := preload("res://field_inventory.gd")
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
func until(condition: Callable, seconds := 15.0) -> bool:
	for i in int(seconds*60):
		if condition.call(): return true
		await physics_frame
	return false
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.fov = 55; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); before.make_current()
func options() -> Array:
	p.gear._gather_options(p.gear.usable() if p.gear.has_method("usable") else true,false); return p.gear.options.map(func(o): return o.id) if p.gear.get("options")!=null else []
func culprit(kind: StringName, at: Vector3) -> Dictionary:
	w.characters.place(kind,at,{}); var record: Dictionary = w.extras.of(kind).back(); w.extras.brains.erase(kind); return record
func money() -> int: return int(w.market.account(1).money)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	preload("res://encyclopedia.gd").dry = true
	seed(5)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF; w.population._event_at = INF; w.alleys._tick = INF; w.events._wait = INF
	# --- Plätze 1 bis 4
	var gear = p.gear; var bag = gear.inventory; bag.slots.clear(); gear._weapons.clear(); gear._assigned = [&"",&""] as Array[StringName]; gear._refresh()
	for id in [&"light_carbine",&"pistol"]: gear.receive_stack(id,1,{"loaded":5,"parts":gear.Catalog.factory_parts(id)})
	gear.receive_stack(&"knife",1,{}); gear.receive_stack(&"grenade",1,{}); gear.receive_stack(&"grenade",1,{}); gear.receive_stack(&"gold_watch",1,{}); await frames(4)
	gear.equip_weapon(&"light_carbine"); await frames(80); gear.equip_weapon(&"pistol"); await frames(80)
	check([gear.belt_item(0),gear.belt_item(1),gear.belt_item(2),gear.belt_item(3)]==[&"light_carbine",&"pistol",&"grenade",&"knife"],"vier Plätze belegt")
	check(bag.used_cells()==2,"nur Uhr und zweite Granate im Raster (%d)" % bag.used_cells())
	var menu = w.field_menu; menu.open(gear,false); w._show_panel(menu); await frames(4)
	var boxes: Array = menu.find_children("Platz*","PanelContainer",true,false); check(boxes.size()==5 and boxes.all(func(b): return b.global_position.x>menu.find_children("*","SubViewportContainer",true,false)[0].global_position.x),"fünf Kästen (1 bis 4 und X) rechts neben der Figur")
	await shot("inventar"); menu._selection = menu._belt_index(3); menu._populate(); await frames(3); await shot("inventar_messer")
	gear.unequip_slot(3); await frames(2); check(gear.belt_item(3)==&"" and bag.used_cells()==3 and bag.count(&"knife")==1,"Messer in den Rucksack")
	gear.hold_item(&"knife"); await frames(2); check(gear.belt_item(3)==&"knife" and bag.used_cells()==2,"in die Hand nehmen steckt es wieder in Platz 4")
	while bag.add(&"gold_watch",1)==1: pass
	gear.receive_stack(&"heavy_pistol",1,{"loaded":5,"parts":gear.Catalog.factory_parts(&"heavy_pistol")}); check(bag.count(&"heavy_pistol")==0,"voll: zweite Pistole passt nicht")
	bag.slots.remove_at(bag.slots.size()-1); bag.slots.remove_at(bag.slots.size()-1); gear.receive_stack(&"heavy_pistol",1,{"loaded":5,"parts":gear.Catalog.factory_parts(&"heavy_pistol")}); await frames(2)
	gear.set_equipped(false); await frames(60); var before: int = bag.used_cells(); gear.equip_weapon(&"heavy_pistol"); await frames(80); check(gear.belt_item(1)==&"heavy_pistol" and bag.used_cells()==before and bag.slots.all(func(s): return not Inventory.belted(s) or s.item!=&"pistol"),"Tausch auch im vollen Rucksack")
	gear.discard(bag.slots.find(bag.slots.filter(func(s): return s.item==&"heavy_pistol")[0])); await frames(4); check(gear.belt_item(1)==&"" and bag.count(&"heavy_pistol")==0,"Waffe aus dem Platz abgelegt")
	w._show_panel(null); bag.slots.clear(); gear._weapons.clear(); gear._assigned = [&"",&""] as Array[StringName]; gear._set_carried_item(&""); gear.equipped = false; gear._refresh()
	# --- Größen
	var last := 0
	for style in ["sport","hatchback","muscle","","offroad","wagon","pickup","van","bigvan"]:
		var room: Vector2i = Trunk.room_of(style,1,false); if room.x*room.y<=last: check(false,"größerer Wagen, mehr Platz: %s" % style)
		last = room.x*room.y
	for style in Trunk.ROOM:
		for small in [false,true]:
			for level in range(2,6):
				var a: Vector2i = Trunk.room_of(style,level-1,small); var b: Vector2i = Trunk.room_of(style,level,small)
				if b.x*b.y<=a.x*a.y: check(false,"Stufe %d größer" % level)
	check(last==60,"Größen je Wagen und Stufe")
	const S := Vector3(3,0.1,14)
	p.teleport_on_foot(S+Vector3(0,0.95,0)); p._view_yaw = 0.0; await frames(20)
	print("  ",w.population.fleet.cheat_spawn(1,"wagon")); await frames(30)
	var car: Node3D = w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return c.civilian_style=="wagon" and c.has_meta("fleet_record") and str(c.get_meta("fleet_record")).begins_with("Cheat"))[0]
	car.trunk.measure(); check(car.trunk.inventory.width==7 and car.trunk.inventory.height==5,"Kombi: 35 Felder")
	check(car.workshop_error(&"trunk_l3")!="" and car.workshop_error(&"trunk_l2")=="" and car.apply_workshop_service(&"trunk_l2"),"Ausbau Stufe für Stufe")
	for service in [&"trunk_l3",&"trunk_l4",&"trunk_l5",&"glove_l2",&"glove_l3"]: car.apply_workshop_service(service)
	check(car.storage_level==Vector2i(5,3) and car.trunk.inventory.width*car.trunk.inventory.height==63 and car.glovebox.inventory.width*car.glovebox.inventory.height==8,"voll ausgebaut: 63 Felder, Handschuhfach 8")
	check(w.market.workshop_cost({"service":&"trunk_l5"})==1400 and w.market.workshop_cost({"service":&"glove_l2"})==60,"Preise")
	var back := func(): return car.to_global(car.cargo_position()+Vector3(0,0.15,1.3))
	# --- Dieb töten, in den Kofferraum
	w.market.accounts[1] = {"money":1000,"xp":0}
	var thief := culprit(&"thief",S+Vector3(5,0,2)); await frames(20); var man = thief.actor
	man.receive_strike(200,p.global_position,1,1.0) if false else null
	man.health = 1; man.receive_strike(80,p.global_position,1,1.0); await frames(2)
	if man.ko==1: man.receive_strike(80,p.global_position,1,1.0)
	await frames(60)
	check(man==null or not is_instance_valid(man) or man.health<=0,"Dieb ist tot"); var id: String = w.bodies.latest(); check(w.bodies.culprits.get(id)==&"thief" and w.gore._scenes.filter(func(s): return s.body==id).is_empty(),"als Täter vermerkt, kein Tatort")
	p.teleport_on_foot(w.bodies.place(id)+Vector3(0,0.95,0.8)); await frames(10); w.bodies.request_grab(id); await frames(40); check(w.bodies.carried_by(1)==id,"getragen")
	p.teleport_on_foot(back.call()); p._view_yaw = car.rotation.y; await frames(20)
	w.storage._boot_search = 0; check(w.storage.boot(p,true)==car,"Kofferraum angeboten"); w.storage.request_boot(car,true); await frames(70); await shot("hinein",p.global_position+Vector3(3.2,1.4,1.2),car.to_global(car.cargo_position())); await frames(130)
	check(car.trunk.inventory.used_cells()==6 and w.storage.hidden(id) and not w.bodies.carrying(1),"Leiche im Kofferraum, 6 Felder")
	menu.open(gear,false,false,car.trunk); w._show_panel(menu); await frames(6); await shot("kofferraum")
	car.global_position += Vector3(0,0,0); car.global_position.x += 60.0; await frames(5); check(w.bodies.place(id).distance_to(car.global_position)<1.0,"fährt mit"); car.global_position.x -= 60.0; await frames(20)
	w._show_panel(menu); await frames(3); var saved: Dictionary = w.population.fleet.car_state(car); check(saved.trunk[0].body==id and saved.room==Vector2i(5,3),"im Wagenzustand gespeichert")
	menu.open(gear,false,false,car.trunk); w._show_panel(menu); await frames(4); car.trunk.unload(car.trunk.inventory.slots[0].cell,car.trunk.revision); await frames(50)
	check(w.bodies.carried_by(1)==id and car.trunk.inventory.slots.is_empty() and w.bodies.place(id).distance_to(p.global_position)<1.8,"wieder herausgeholt"); w._show_panel(null)
	# --- Zum Revier
	var station: Node3D = w.population._nearest(w.population._destinations.police,p.global_position); var door: Vector3 = w.population._entrance(station)
	p.teleport_on_foot(door+Vector3(0,1.0,1.5)); await frames(90); check(w.tipoff.station_offer(p).contains("$160"),"Revier: %s" % w.tipoff.station_offer(p)); await shot("revier")
	var had := money(); w.tipoff.request_hand_over(); await frames(5); check(money()==had+160 and not w.bodies._bodies.has(id),"abgeliefert: +160")
	# --- Polizei rufen: tot, bewusstlos, festgenommen
	for mode in ["tot","bewusstlos","festgenommen"]:
		w.population._incident_cooldown.clear(); p.teleport_on_foot(S+Vector3(0,0.95,0)); await frames(30)
		thief = culprit(&"thief",S+Vector3(1.5,0,-2)); await frames(20); man = thief.actor
		if mode=="tot": man.health = 1
		man.receive_strike(80 if mode=="tot" else 80,p.global_position,1,1.0); await frames(3)
		if mode=="tot" and is_instance_valid(man) and man.ko==1: man.receive_strike(90,p.global_position,1,1.0)
		await frames(60)
		if mode=="festgenommen": p.teleport_on_foot(man.global_position+Vector3(0,0.95,1.0)); await frames(8); w.knockout.request(p); await frames(10); check(man.ko==2,"festgenommen")
		await frames(70); check(w.tipoff.state().text.contains("$120"),"%s: Handy zeigt %s" % [mode,w.tipoff.state().text])
		if mode=="tot":
			w._show_panel(w.phone); w.phone._show_contacts(); await frames(5); check(w.phone.find_child("Polizei",true,false)!=null,"Polizei steht in den Kontakten"); await shot("handy"); w._show_panel(null)
		had = money(); w.tipoff.request_call(); await frames(5); check(not w.population._pending_units.is_empty() or w.population._dispatches.any(func(u): return u.role=="police"),"Streife losgeschickt")
		p.teleport_on_foot(S+Vector3(0,0.95,4)); var paid := await until(func(): return money()>had,110.0); check(paid and money()==had+120,"%s: abgeholt, +%d" % [mode,money()-had])
		await frames(200); check(money()==had+120,"nicht doppelt bezahlt"); check(w.crime.wanted(1)==0,"kein Stern")
	w.tipoff.request_call(); await frames(3); check(w.population._pending_units.size()+w.population._dispatches.size()>0,"auch ohne Täter kommt eine Streife")
	print("failures: %d" % failures); quit(failures)
