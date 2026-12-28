extends SceneTree
## Aufträge, Kontakte, Geschenke, Ziele mit Flucht zur Polizei. Mit -- shots: Bilder.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var q: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	var before := root.get_camera_3d()
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); before.make_current()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(4)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w.gangs.set_physics_process(false); w.characters._cast_tick = INF; w._show_panel(null)
	w.clock.set_period("day")
	w.profiles.active_id = "qa_quests"
	p = w.players.get_node("1"); p.godmode = true; q = w.quests
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var book: RefCounted = q.bonds()
	book.points = {}; book.met = {}; book.gifted = {}
	check(q.everyone().size()==38,"38 besondere Figuren (%d)" % q.everyone().size())
	var missing := []
	for id in q.everyone():
		if not load("res://friend_rewards.gd").GIFTS.has(id) or q.person(id).is_empty(): missing.append(id)
	check(missing.is_empty(),"jede hat ein eigenes Geschenk %s" % [missing])
	# Waffenladen: Ruth oder Magnus treffen
	var shop: Node3D = w.city.buildings.filter(func(site): return site.get_meta("kind","")=="guns")[0]
	p.teleport_on_foot(shop.front_door.to_global(Vector3(0,0.95,1.2))); await frames(150)
	var rig: Node3D = null
	for r in get_nodes_in_group("merchant"):
		if not rig or r.global_position.distance_to(p.global_position)<rig.global_position.distance_to(p.global_position): rig = r
	p.teleport_on_foot(rig.figure.global_position+rig.figure.global_basis*Vector3(0,0.1,-2.3)); await frames(90)
	var id := str(rig.id)
	check(not book.met.has(id),"Vorbeigehen macht noch keinen Kontakt")
	p._view_yaw = rig.figure.global_rotation.y+PI; p.rotation.y = p._view_yaw; await frames(20)
	check(q.partner(p)==id and p.gear._options.any(func(row): return row.id==&"quest"),"am Tresen kann man über Aufträge reden")
	check(rig.has_node("Auftragszeichen") and rig.get_node("Auftragszeichen").text=="?","Fragezeichen über dem Kopf")
	var clerk: Node3D = rig.figure.get_parent(); p._crouched = true
	check(load("res://county_execution.gd").spared(clerk) and w.execution.target(p)==null and w.execution.stealth_target(p)==null,"Auftraggeber kann man nicht hinrichten"); p._crouched = false
	p.gear._finisher = &"quest"; p.gear._partner = id; p.gear._finish_off(); await frames(3); w._show_panel(null)
	check(book.met.has(id),"%s ist nach dem Ansprechen ein Kontakt" % id)
	await shot("frage")
	w.open_contact(id); await frames(5)
	check(q.offers[id].size()==(3 if load("res://county_stories.gd").SIDE.has(id) else 2) and w.phone._people.person==id,"Handy zeigt Person mit zwei Aufträgen")
	await shot("handy_person")
	w.phone.go_back(); await frames(2); await shot("handy_liste"); w._show_panel(null)
	# Geschenk
	q.add_points(id,100)
	var gift: StringName = load("res://friend_rewards.gd").GIFTS[id]
	check(not book.gifted.has(id) and q.wants_bond(id),"bei 100/100 kommt eine persönliche Bitte")
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	book.stories.erase("ruth")
	for kind in ["bond","side"]:
		var who: String = id if kind=="bond" else "ruth"
		if kind=="side": book.met["ruth"] = Vector2(p.global_position.x,p.global_position.z)
		w.open_contact(who); await frames(5); await shot("handy_"+kind)
		var at_index: int = q.offers[who].map(func(o): return q.class_of(o)).find(kind)
		check(at_index>=0,"%s wird angeboten" % kind); w._show_panel(null)
		q.request(&"accept",who,at_index); await frames(3)
		var guard := 0
		while not q.active[who].ready and guard<12:
			guard += 1
			var step: String = q.active[who].steps[q.active[who].step][0]; var number: int = q.active[who].step
			p.teleport_on_foot(Vector3(q.active[who].x,0.95,q.active[who].z)+Vector3(0.6,0,0.6)); await frames(40)
			if step=="find":
				check(q.findable(p)==who and q._finds.has(who),"Fundstück liegt da"); await shot("fund_"+kind,); q.take_find(p); await frames(5)
			elif step=="fight":
				for i in 12:
					await frames(20)
					for r in w.extras.of(&"alley"):
						if r.data.has("quest") and r.actor.ko==0 and r.actor.health>0: r.actor.receive_strike(10,p.global_position,1,1.0); break
					if q.active[who].step!=number or q.active[who].ready: break
			else: await frames(420)
			if q.active[who].step==number and not q.active[who].ready: await frames(60)
			check(q.active[who].ready or q.active[who].step>number,"%s: Schritt %d (%s) geschafft" % [kind,number+1,step])
		var world_before: int = w.world_xp.points
		q.request(&"turn_in",who); await frames(5)
		check(w.world_xp.points>=world_before+25,"%s abgegeben, Welt-XP" % kind)
		if kind=="bond": check(book.gifted.has(who) and p.gear.inventory.count(gift)==1,"Geschenk: %s" % gift)
		else: check(book.stories.has("ruth") and q._open_stories("ruth")&2==0,"Nebenquest nur einmal")
	for one in w.alleys.scenes.keys(): w.alleys.remove(one)
	q.request(&"open",id); await frames(2)
	q.offers[id].assign(q.offers[id].filter(func(o): return q.class_of(o)=="hustle"))
	# Klauen zu einem Anteil
	q.request(&"accept",id,0); await frames(2)
	var quest: Dictionary = q.active[id]
	var home: Node3D = w.city.get_node(NodePath(quest.id))
	p.teleport_on_foot(home.front_door.to_global(Vector3(0,0.95,2.5)))
	for i in 600:
		await physics_frame
		if w.crime.loot_manifest(home).next>home.storeys: break
	var key := "%s/%d" % [home.name,home.room_generation()]
	var things: Array = w.crime.loot_manifest(home).items.keys()
	var need := ceili(things.size()*quest.share/100.0)
	for i in maxi(0,need-1): w.crime._record_loot(key,things[i])
	await frames(40)
	check(not q.active[id].ready,"unter %d %% noch nicht fertig (%d von %d Stücken)" % [quest.share,need-1,things.size()])
	w.crime._record_loot(key,things[need-1]); await frames(40)
	check(q.active[id].ready,"ab %d %% fertig" % quest.share)
	w._show_panel(w.world_map); await frames(20); await shot("karte"); w.world_map.show_view(1); await frames(10); await shot("karte_bar"); w._show_panel(null)
	var money: int = w.market.account(1).money
	q.request(&"turn_in",id); await frames(2)
	check(w.market.account(1).money==money+int(quest.reward),"ausgezahlt")
	# Ziel
	q.request(&"open",id); q.offers[id][1].stars = 3; q.request(&"accept",id,1); await frames(2)
	quest = q.active[id]
	var spot: Vector3 = w.population._ground(Vector2(quest.x,quest.z))
	p.teleport_on_foot(spot+Vector3(0,0.95,9)); await frames(60)
	var targets: Array = q._targets(id)
	check(targets.size()==1 and w.extras.of(&"target_guard").size()==2,"Ziel und zwei Leibwächter sind da")
	var actor: Node3D = targets[0].actor
	for i in 400:
		if i%40==0: p.teleport_on_foot(actor.global_position+Vector3(sin(i*0.02),0,cos(i*0.02))*4.5+Vector3.UP*0.95)
		p._view_yaw = atan2(p.global_position.x-actor.global_position.x,p.global_position.z-actor.global_position.z)
		await physics_frame
		if q.active[id].stage=="seen": break
	if q.active[id].stage!="seen": print("DBG ",p.global_position," ",actor.global_position," dot ",p.view_direction().dot(p.global_position.direction_to(actor.global_position))," ",root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*0.6,actor.global_position+Vector3.UP*1.3,1)).get("collider"))
	check(q.active[id].stage=="seen" and actor.has_meta("outlined"),"gesehen: Rand um das Ziel")
	await frames(60); await shot("ziel",actor.global_position+Vector3(3,1.9,3.5),actor.global_position+Vector3.UP)
	# Ein Stern: rennt zur Streife, steigt ein, wird weggefahren
	for g in w.extras.of(&"target_guard"): w.extras.remove(g.id)
	w.crime._state(1).stars = 1; w.crime._state(1).points = 120
	var road: Dictionary = w.population.roads.travel.start_edge(Vector2(actor.global_position.x,actor.global_position.z))
	w.population._dispatch_sequence += 1
	w.population.dispatch(w.population._dispatch_sequence,Transform3D(Basis(Vector3.UP,atan2(-road.direction.x,-road.direction.y)),w.population._ground(road.at)+Vector3.UP*0.1),p.global_position,"police",1,NodePath(),2)
	var seated := false
	for i in 60*50:
		await physics_frame
		w.crime._state(1).stars = 1
		if i==40: check(targets[0].data.phase=="flee","mit Stern rennt es zur Polizei (%s)" % targets[0].data.phase)
		if is_instance_valid(actor) and is_instance_valid(actor.seated_car):
			seated = true; print("sitzt nach ",i/60.0," s"); break
	check(seated,"Ziel sitzt hinten im Streifenwagen")
	if seated:
		await shot("rueckbank",actor.seated_car.to_global(Vector3(4,2.2,-3)),actor.seated_car.global_position+Vector3.UP)
		for i in 60*90:
			await physics_frame
			w.crime._state(1).stars = 1
			if i%600==0:
				var u: Dictionary = targets[0].data.get("unit",{})
				if not u.is_empty() and is_instance_valid(u.car): print("DBG fahrt ",i/60," ",u.car.global_position.distance_to(p.global_position)," v=",u.car.speed," arr=",u.arrival," chasing=",u.chasing," crew ",u.crew.map(func(o): return is_instance_valid(o.seated_car))," ",targets[0].data.phase)
			if not q.active.has(id): print("weg nach ",i/60.0," s"); break
		check(not q.active.has(id) and w.extras.of(&"target").is_empty(),"weggefahren: Auftrag gescheitert")
	# Ziel erledigen
	w.crime._state(1).stars = 0
	q.active.clear(); q.request(&"open",id); q.request(&"accept",id,1); await frames(2)
	quest = q.active[id]
	p.teleport_on_foot(w.population._ground(Vector2(quest.x,quest.z))+Vector3(0,0.95,8)); await frames(60)
	actor = q._targets(id)[0].actor
	actor.suffer(9999,p.global_position,1); await frames(3)
	check(q.active[id].ready and not actor.visible,"Ziel erledigt, Auftrag fertig")
	await frames(240)
	check(w.extras.of(&"target").is_empty(),"Figur aufgeräumt")
	print("failures ",failures)
	quit(failures)
