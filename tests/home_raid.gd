extends SceneTree
## Angeheuerte Leute, Überfälle, eigene Sicherheitstechnik und eingezogene Auftraggeber.
var failures := 0
var w: Node3D
var p: CharacterBody3D
var cam: Camera3D
var shots := "shots" in OS.get_cmdline_user_args()
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60.0/5.0):
		if done.call(): return true
		await frames(5)
	return done.call()
func shot(name_of: String, from: Vector3, to: Vector3) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	cam.global_position = from; cam.look_at(to); cam.make_current(); await frames(8)
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_home_%s.png" % name_of); RenderingServer.render_loop_enabled = false
func man(key: String, role: String) -> Dictionary:
	for one in w.staff.of(key):
		if one.role==role: return one
	return {}
func put(key: String, item: String, at: Vector3, yaw := 0.0, extra := {}) -> Dictionary:
	var entry := {"item":item,"at":at,"yaw":yaw,"built":-100.0,"id":randi()}
	entry.merge(extra)
	var list: Array = w.property_owners[key].get("furniture",[]); list.append(entry); w.property_owners[key].furniture = list; w.furniture._sync(); return entry
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	cam = Camera3D.new(); cam.fov = 75; root.add_child(cam)
	p = w.players.get_node("1"); p.godmode = true; p.input_enabled = true; p.map_movement = true
	p.appearance = load("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"})
	w.clock.minutes = 12*60
	if shots:
		for c in root.find_children("*","CanvasLayer",true,false): c.hide()
	var st: Node = w.staff; var raids: Node = w.raids; var tech: Node = w.home_tech
	w.market.refund(1,900000); w.market.account(1).xp = 6000
	var key := ""
	for id in w.city.estate_listings:
		var house: Node3D = w.city.estate_listings[id]
		if house.get_meta("kind","")=="house" and int(house.storeys)>=1 and house.uses_generated_rooms(): key = id; break
	w.purchase_home(key); await frames(4)
	check(w.property_owners.has(key),"Haus gekauft: "+key)
	var site: Node3D = w.city.get_node(NodePath(key))
	var middle: Vector3 = w.security._staff_spot(site,0,3,0)
	p.teleport_on_foot(middle+Vector3.UP*0.95); await frames(150)
	check(w.furniture.home_for(1)==key,"ich bin zu Hause")
	# Anheuern
	for role in ["guard","bodyguard","worker","mercenary"]: st.ask("hire",key,0,{"role":role})
	for model in st.ROBOTS: st.ask("hire",key,0,{"role":"robot","model":model})
	check(st.of(key).size()==7,"sieben Leute angeheuert"); await frames(90)
	check(st.of(key).filter(func(one): return st.actor_of(one)!=null).size()==7,"alle stehen da (%d)" % st.actors.size())
	var guard := man(key,"guard"); var body := man(key,"bodyguard"); var merc := man(key,"mercenary")
	check(st.actor_of(guard).health==140,"Wachmann hat 140 Leben")
	# Aussehen und Waffe
	st.ask("look",key,guard.id,{"name":"Horst Test","look":{"merchant":&"mix","sets":["h_klappe","b_smoking"],"tints":{"skin":"#aa7755","gang":"#112233"}},"outfit":{},"dyes":{}}); st.ask("gun",key,guard.id,{"gun":&"pump_shotgun"}); await frames(60)
	check(guard.name=="Horst Test" and guard.look.sets.size()==2 and guard.gun==&"pump_shotgun","Name, Kopf, Körper und Waffe geändert"); check(st.actor_of(guard)!=null and st.actor_of(guard).civilian_sidearm==&"pump_shotgun","steht mit neuer Waffe da")
	st.ask("look",key,body.id,{"name":"","look":{"cut":4,"beard":3,"skin_c":"#8a5a3e"},"outfit":{&"shirt":&"black_hoodie","quatsch":&"x"},"dyes":{}}); check(int(body.look.beard)==3 and body.outfit.size()==1,"eigenes Gesicht und Kleidung, Unsinn fliegt raus"); await frames(40)
	# Runde
	var other: Vector3 = w.security._staff_spot(site,0,4,0)
	st.start_marking(key,guard.id); check(st.offers(p).size()>=2,"Punkte setzen im Angebot"); st.act(p,"point"); st.ask("point",key,guard.id,{"at":other,"turn":0.0}); st.act(p,"done"); check(guard.points.size()==2 and st.marking.is_empty(),"zwei Punkte gesetzt"); w._show_panel(null)
	var reached := {}
	await until(func():
		var a: Node3D = st.actor_of(guard)
		for i in 2:
			if a and a.global_position.distance_to(guard.points[i])<1.4: reached[i] = true
		return reached.size()==2,60.0)
	check(reached.size()==2,"Wache läuft beide Punkte ab %s" % [guard.points])
	await shot("staff",p.global_position+Vector3(0,0.8,0),st.actor_of(guard).global_position+Vector3.UP)
	# Bedienfeld
	w.open_people(key,guard.id); await frames(5); check(w.home_panel.visible and w.home_panel._body.get_child_count()>5,"Leute-Ansicht offen"); w.home_panel._edit(guard); await frames(3); check(w.home_panel.editor.visible,"Editor offen"); w.home_panel.editor._save(); await frames(2)
	w.home_panel._edit(man(key,"robot")); await frames(3); w.home_panel.editor._save(); w.home_panel.page = "hire"; w.home_panel.refresh(true); w.home_panel.page = "tech"; w.home_panel.refresh(true); w._show_panel(null); await frames(30)
	# Leibwächter folgt
	check(body.mode=="follow","Leibwächter folgt"); var front: Vector3 = site.front_door.to_global(Vector3(0,1.0,5.0)); p.teleport_on_foot(front); await frames(700)
	check(st.actor_of(body)!=null and st.actor_of(body).global_position.distance_to(p.global_position)<7.0,"und ist draußen bei mir (%.1f m)" % (st.actor_of(body).global_position.distance_to(p.global_position) if st.actor_of(body) else -1.0))
	# Diebe gegen Wachen
	p.teleport_on_foot(middle+Vector3.UP*0.95); await frames(60)
	check(raids.start(key,"thief",2),"Einbruch beginnt"); await frames(60)
	check(raids.members(key).size()==2,"zwei Einbrecher unterwegs"); var alarmed: bool = await until(func(): return raids.active.get(key,{}).get("alarm",false) or not raids.active.has(key),90.0); check(alarmed,"Wache schlägt Alarm")
	check(await until(func(): return not raids.active.has(key),120.0),"Überfall endet"); check(raids.members(key).filter(func(r): return r.actor.health>0).is_empty(),"kein Einbrecher mehr da")
	# Ohne Wachen: sie stehlen, Tote geben alles zurück
	for one in st.of(key).duplicate(): st.ask("fire",key,one.id)
	await frames(30); check(st.of(key).is_empty() and w.extras.of(&"staff").is_empty(),"alle entlassen")
	p.teleport_on_foot(site.front_door.to_global(Vector3(0,1.0,45.0))); await frames(20)
	var money: int = w.market.account(1).money
	put(key,"dresser",middle,0.0,{"slots":[{"item":&"gold_ingot","quantity":1,"cell":Vector2i(0,0),"size":Vector2i(1,1)}]}); await frames(40)
	raids.start(key,"thief",1); var got: bool = await until(func(): return raids.members(key).any(func(r): return int(r.data.cash)>0),140.0)
	check(got,"Dieb hat Bargeld (%d)" % (money-int(w.market.account(1).money)))
	await until(func(): return raids.members(key).is_empty() or not raids.members(key)[0].data.loot.is_empty() or raids.members(key)[0].data.stage=="leave",40.0)
	if not raids.members(key).is_empty():
		var thief: Dictionary = raids.members(key)[0]; print("Beute ",thief.data.loot," ",thief.data.cash," ",thief.data.stage); thief.actor.health = 1; thief.actor.wound_point = thief.actor.global_position+Vector3.UP*1.5; thief.actor.suffer(500,p.global_position,1,1.0); await frames(30)
	check(int(w.market.account(1).money)>=money,"Geld ist zurück (%d)" % (int(w.market.account(1).money)-money)); await until(func(): return not raids.active.has(key),20.0)
	# Weit weg: Kamera, Polizei
	put(key,"sec_camera",middle+Vector3.UP*2); p.teleport_on_foot(site.global_position+Vector3(0,1,420)); await frames(30); money = w.market.account(1).money
	for attempt in 5:
		raids.start(key,"thief",2)
		if await until(func(): return raids.active.get(key,{}).get("seen",false),40.0): break
		raids._finish(key)
	check(raids.active.get(key,{}).get("seen",false),"Kamera meldet Einbruch aufs Handy"); check(not raids.active[key].real,"ausgerechnet statt gespielt")
	seed(4); raids.call_police(key); check(float(raids.active[key].police)>0.0,"Polizei gerufen"); check(await until(func(): return not raids.active.has(key),110.0),"Fall erledigt"); print("Geld danach ",int(w.market.account(1).money)-money)
	# Bande, während ich da bin, Polizei kommt
	p.teleport_on_foot(middle+Vector3.UP*0.95); await frames(120); raids.start(key,"gang",3); await frames(30); raids.call_police(key); check(await until(func(): return w.extras.of(&"home_cop").size()>0,60.0),"Streife kommt")
	check(await until(func(): return raids.members(key).any(func(r): return r.actor.defense_peer==1) or raids.members(key).size()<3,120.0),"Bande greift an"); check(await until(func(): return not raids.active.has(key),160.0),"Bande besiegt")
	check(await until(func(): return w.extras.of(&"home_cop").is_empty(),120.0),"Streife rückt ab")
	# Geräte
	w.property_owners[key].furniture = []; w.furniture._sync(); await frames(30); p.teleport_on_foot(middle+Vector3(0,0.95,0)); await frames(20)
	var level: Dictionary = site.generated_floor(0); var gate := {}
	for spot in w.security.gadgets._doorways(site,level): gate = spot; break
	check(not gate.is_empty(),"Türrahmen gefunden"); var door_at: Vector3 = site.to_global(Vector3(gate.at.x,site.floor_height(0),gate.at.y))
	var fitted: Array = tech.fit_door(door_at+Vector3(0.1,0,0.1),site.global_rotation.y+0.0); check(fitted[2]<2.4 and fitted[0].distance_to(door_at)<0.35,"Gerät passt sich der Tür an (%.2f m breit)" % fitted[2])
	for item in tech.KINDS:
		w.property_owners[key].furniture = []; w.furniture._sync(); await frames(20)
		var at: Vector3 = fitted[0]; var yaw: float = fitted[1]-site.global_rotation.y; var extra := {"wide":fitted[2]}
		match str(tech.KINDS[item][1]):
			"ceiling": at = middle+Vector3.UP*2.2; yaw = 0.0
			"wall": at = middle+site.global_basis*Vector3(0,2.0,1.5); yaw = 0.0
		var entry := put(key,item,at,yaw,extra); await frames(30)
		if not tech.devices.has(entry.id): check(false,item+" steht"); continue
		if item=="sec_bolt": check(raids._door_time(key,site)==raids.WOOD*2.0,"Panzerriegel verdoppelt die Zeit"); continue
		raids.start(key,"thief",1); await frames(40); var r: Dictionary = raids.members(key)[0]; r.data.skill = 0.0; r.data.spots = 99; r.data.nerve = INF; r.data.stage = "pick"; r.data.since = w.clock.seconds()+999.0
		var raid: Dictionary = raids.active[key]; var foot: Vector3 = at if tech.KINDS[item][1]=="door" else middle
		var life: int = r.actor.health
		if item in ["sec_siren","sec_shutter","sec_fogger","sec_gas","sec_turret","sec_drone"]: raids.alarm(key,"test")
		var hit := false
		for i in 260:
			if not is_instance_valid(r.actor) or r.actor.health<=0: hit = true; break
			r.actor.global_position = foot; await physics_frame
			hit = {"sec_siren":tech.devices[entry.id].data.get("eye",p).visible,"sec_shutter":tech.devices[entry.id].data.get("wall",p).collision_layer==tech.BAR,"sec_fogger":r.data.has("blind"),"sec_gas":r.actor.health<life,"sec_turret":r.actor.health<life,"sec_drone":r.actor.health<life,"sec_tripwire":r.data.has("down"),"sec_shock":r.data.has("down") and r.actor.health<life}.get(item,raid.alarm)
			if hit: break
		check(hit,"%s wirkt" % w.furniture.STOCK[item][0]); await shot(item,middle+Vector3(-1.6,1.7,-1.6),at+Vector3.UP*0.3)
		if is_instance_valid(r.actor): w.extras.remove(r.id)
		raids._finish(key)
	# Reparieren
	w.property_owners[key].furniture = []; put(key,"sec_camera",middle+Vector3(0.4,2.0,0.4),0.0,{"broken":true}); st.ask("hire",key,0,{"role":"worker"}); check(await until(func(): return not w.property_owners[key].furniture[0].get("broken",false),80.0),"Handwerker repariert die Kamera"); print("Stand ",w.extras.of(&"staff").map(func(r): return [r.label,r.actor.global_position.distance_to(middle),r.data])," ",tech.broken_at(key)-middle)
	put(key,"workbench",middle); w.property_owners[key].craft_at = 0.0; money = w.market.account(1).money; await frames(60); check(int(w.market.account(1).money)>money,"Werkbank bringt Geld (%d)" % (int(w.market.account(1).money)-money))
	# Auftraggeber
	st.ask("hire",key,0,{"role":"resident","model":"vito","met":true}); var vito := man(key,"resident"); check(not vito.is_empty() and st.lives_at("vito")==key,"Vito zieht ein"); st.ask("point",key,vito.id,{"at":middle,"turn":0.0}); await frames(60)
	p.teleport_on_foot(middle+Vector3(0,0.95,1.6)); p.rotation.y = 0.0; await frames(40); check(await until(func(): return w.quests.partner(p)=="vito",15.0),"zu Hause mit Vito über Aufträge reden")
	st.ask("look",key,vito.id,{"name":"","look":{"merchant":&"vito","sets":["vito:Kopf","b_smoking"],"tints":{"gang":"#223355"}},"outfit":{},"dyes":{}}); await frames(60); check(vito.look.sets.size()==2 and st.actor_of(vito)!=null,"Vito im Smoking"); await shot("vito",middle+Vector3(0,1.6,1.8),middle+Vector3.UP*1.2)
	st.ask("hire",key,0,{"role":"resident","model":"vito","met":true}); check(st.of(key).filter(func(one): return one.role=="resident").size()==1,"nur einmal")
	# Söldner
	st.ask("hire",key,0,{"role":"mercenary"}); merc = man(key,"mercenary"); merc.skill = 1.0; merc.gun = &"full_rifle"; var wins := 0
	for i in 30:
		if merc.is_empty() or merc not in st.of(key): break
		merc.out = 0.0; st.ask("hit",key,merc.id,{"kind":"courier","area":-1}); merc.hit.until = 0.0; var before: int = w.market.account(1).xp; await frames(32); wins += int(int(w.market.account(1).xp)>before)
	check(wins>=3,"Söldner erledigt Aufträge (%d)" % wins)
	st.ask("hire",key,0,{"role":"mercenary"}); merc = st.of(key).back(); var area := -1
	for i in w.gangs.areas.size():
		if w.gangs.areas[i].kind=="gang" and w.gangs.areas[i].phase=="held": area = i
	var freed := false
	for i in 40:
		if merc not in st.of(key): st.ask("hire",key,0,{"role":"mercenary"}); merc = st.of(key).back()
		merc.out = 0.0; merc.skill = 1.0; st.ask("hit",key,merc.id,{"kind":"boss","area":area}); merc.hit.until = 0.0; await frames(32)
		if w.gangs.areas[area].phase=="free": freed = true; break
	check(freed,"Bandenboss erwischt, Viertel frei")
	# Lohn, Spielstand
	money = w.market.account(1).money; w.clock.minutes += 1440.0; await frames(40); check(int(w.market.account(1).money)<money,"Lohn gezahlt ($%d)" % (money-int(w.market.account(1).money)))
	var kept: Dictionary = bytes_to_var(var_to_bytes(w.property_owners)); check(kept[key].staff.size()==st.of(key).size() and kept[key].staff[0].look is Dictionary,"Spielstand behält die Leute")
	# Auto: Leibwächter steigt ein
	st.ask("hire",key,0,{"role":"bodyguard"}); body = st.of(key).back(); w.staff.ask("mode",key,body.id,{"mode":"follow"}); p.teleport_on_foot(site.front_door.to_global(Vector3(0,1.0,6.0))); await frames(60); w.population.fleet.cheat_spawn(1,"sedan"); await frames(60)
	var car: Node3D = null
	for one in get_nodes_in_group("county_vehicle"):
		if one.has_method("enter") or one.has_method("take_driver_seat"):
			if one.global_position.distance_to(p.global_position)<14.0 and (car==null or one.global_position.distance_to(p.global_position)<car.global_position.distance_to(p.global_position)): car = one
	if car:
		p.vehicle = car; car.driver_id = 1; p.car_pose = 1.0; p._seat_engaged = true
		check(await until(func(): return st.actor_of(body)!=null and st.actor_of(body).seated_car==car,20.0),"Leibwächter steigt ein"); p._seat_engaged = false; p.vehicle = null; car.driver_id = 0; p.car_pose = 0.0; await frames(20); check(st.actor_of(body)!=null and not is_instance_valid(st.actor_of(body).seated_car),"und wieder aus")
	else: check(false,"Auto gefunden")
	st.reset_session(); raids.reset_session(); tech.reset_session(); await frames(5)
	print("home_raid failures=",failures); quit(failures)
