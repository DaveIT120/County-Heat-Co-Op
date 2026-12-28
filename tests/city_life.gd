extends SceneTree
## K.-o.-Schlag, Festnahme, Polizei nimmt mit, Zivilisten, Mörder, Fußstreifen, eine Stimme zurzeit, Ziele in Wohnungen,
## Möbel versetzen, Maske zu Hause, /home.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label, "" if w==null or w.crime.wanted(1)==0 else "   [gesucht: %d]" % w.crime.wanted(1))
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func clear() -> void:
	for r in w.extras.all.values(): w.extras.remove(r.id)
	await frames(2)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(21)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF
	# Freier Platz: Parkplatz oder Kreuzung
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var at: Vector3 = w.population._ground(f.point)
	p.teleport_on_foot(at+Vector3.UP*0.95); await frames(20)
	# Erster Schlag: k. o., nicht tot
	var thief: Dictionary = w.characters.place(&"thief",at+Vector3(1.2,0,0)); await frames(5)
	thief.actor.receive_strike(10,p.global_position,1,2.0)
	check(thief.actor.ko==1 and thief.actor.health==100,"erster Schlag: bewusstlos, nicht tot")
	await frames(60); await shot("ko",thief.actor.global_position+Vector3(2.0,1.7,2.0),thief.actor.global_position)
	p.teleport_on_foot(thief.actor.global_position+Vector3(0.8,0.95,0)); await frames(5)
	check(w.knockout.target(p)==thief.actor,"Festnehmen wird angeboten")
	w.knockout.request(p); await frames(20)
	check(thief.actor.ko==2,"festgenommen"); await shot("fest",thief.actor.global_position+Vector3(1.4,2.2,1.4),thief.actor.global_position)
	var money: int = w.market.account(1).money
	w.street_cops.officer(-1,at+Vector3(4,0,3))
	check(await until(func(): return not w.extras.all.has(thief.id),900) and w.market.account(1).money>money,"Polizei nimmt den Dieb mit, es gibt Belohnung")
	# Unbeteiligter wird losgemacht
	var bob: Dictionary = w.extras.spawn(&"neighbor",at+Vector3(2,0,0),0.0,{"title":"Test","seed":3},{"phase":"calm","pause":0.0,"goal":at,"side":1.0,"next":0.0})
	bob.actor.receive_strike(10,p.global_position,1,2.0); bob.actor.ko = 2
	check(await until(func(): return bob.actor.ko==0,900) and bob.actor.health>0,"Unbeteiligte macht die Polizei los")
	await clear()
	# Zeuge ruft an
	bob = w.extras.spawn(&"neighbor",at+Vector3(2,0,0),0.0,{"title":"Test","seed":3},{"phase":"calm","pause":0.0,"goal":at,"side":1.0,"next":0.0})
	bob.actor.receive_strike(10,p.global_position,1,2.0)
	w.extras.spawn(&"tourist",at+Vector3(2,0,7),0.0,{"title":"Zeuge","seed":4},{"phase":"calm","pause":0.0,"goal":at+Vector3(2,0,7),"side":1.0,"next":0.0})
	w.population._incident_cooldown.clear()
	check(await until(func(): return w.population._pending_units.any(func(u): return u.role=="police" and u.peer==0) or w.population._dispatches.any(func(u): return u.role=="police" and u.peer==0),1200),"Zeuge ruft die Polizei")
	# Noch ein Schlag tötet
	bob.actor.receive_strike(10,p.global_position,1,2.0); await frames(2)
	check(not is_instance_valid(bob.actor) or bob.actor.health<=0,"zweiter Schlag am Boden tötet")
	await clear()
	# Häufigkeiten
	var count := {}
	for i in 20000:
		var pick := randi()%1000
		for kind in w.characters.KINDS:
			pick -= w.characters.KINDS[kind]
			if pick<0: count[kind] = int(count.get(kind,0))+1; break
	var total := 0
	for kind in w.characters.KINDS: total += w.characters.KINDS[kind]
	check(total==1000 and count.get(&"thief",0)<320 and (count[&"neighbor"]+count[&"jogger"]+count[&"tourist"]+count[&"granny"])>14000,"drei von vier sind nett und normal, Diebe unter 1 %% (%d von 20000)" % count.get(&"thief",0))
	for kind in w.characters.KINDS:
		w.characters.place(kind,at+Vector3(randf_range(-9,9),0,randf_range(-9,9)))
	p.gear.set_equipped(true); await frames(60*14)
	var angry: Array = w.extras.live().filter(func(r): return r.actor.defense_peer==1 or str(r.data.get("phase","")) in ["fight","duel"])
	check(angry.is_empty(),"ohne Maske greift niemand an %s" % [angry.map(func(r): return r.kind)])
	w.gore._scenes.clear(); w.crime.states.clear(); w.population._pending_units.clear()
	await shot("leute",at+Vector3(9,5,9),at); await clear()
	# Mörder
	var prey: Dictionary = w.extras.spawn(&"neighbor",at+Vector3(9,0,0),0.0,{"title":"Opfer","seed":3},{"phase":"calm","pause":INF,"goal":at,"side":1.0,"next":0.0})
	var killer: Dictionary = w.characters.place(&"psycho",at+Vector3(1,0,3)); killer.data.next_hunt = 0.0
	var hunted := await until(func(): return killer.data.phase=="hunt",300)
	await until(func(): return killer.label=="Jagt",600); await shot("moerder",killer.actor.global_position+Vector3(1.5,1.7,1.5),killer.actor.global_position+Vector3.UP)
	check(hunted and await until(func(): return not is_instance_valid(prey.actor) or prey.actor.health<=0,1200),"Mörder geht auf Passanten los")
	await clear()
	# Nur einer redet
	var a: Dictionary = w.extras.spawn(&"neighbor",at+Vector3(2,0,0),0.0,{"title":"A","seed":3},{"phase":"calm","pause":INF,"goal":at,"side":1.0,"next":0.0})
	var b: Dictionary = w.extras.spawn(&"neighbor",at+Vector3(4,0,0),0.0,{"title":"B","seed":5},{"phase":"calm","pause":INF,"goal":at,"side":1.0,"next":0.0})
	a.data.greeted = true; b.data.greeted = true; await frames(2)
	load("res://voice_bank.gd")._talks.clear()
	w.extras.say(a,"Hallo! Neu hier in der Gasse?"); w.extras.say(b,"Grüß dich! Alles gut bei dir?")
	check(a.actor.has_node("Blase") and not b.actor.has_node("Blase"),"es redet immer nur einer")
	a.actor.suffer(9999,p.global_position,1); await frames(2)
	check(not is_instance_valid(a.actor) or not a.actor.get_node("Blase").visible,"wer stirbt, ist sofort still")
	load("res://voice_bank.gd").chatter = false; load("res://voice_bank.gd")._talks.clear()
	w.extras.say(b,"Grüß dich! Alles gut bei dir?"); check(not b.actor.has_node("Blase"),"Einstellung: Gerede aus"); load("res://voice_bank.gd").chatter = true
	await clear()
	# Aufträge
	var inside := 0; var half := true
	for i in 200:
		var hit: Dictionary = w.quests._hit("vesper"); inside += int(int(hit.floor)>=0)
		half = half and int(w.quests._steal("vesper").share)==50
	check(inside>165 and inside<200,"%d von 200 Zielen sitzen in einer Wohnung" % inside); check(half,"Raub: immer das halbe Haus")
	var home: Node3D = w.city.buildings.filter(func(x): return str(x.name)=="apartment_old_05")[0]
	var quest := {"type":"hit","giver":"vesper","id":str(home.name),"who":"X","trade":"Spitzel","seed":7,"floor":0,"stars":1,"stage":"waiting","ready":false,"reward":1,"xp":1,"x":home.position.x,"z":home.position.z}
	w.quests._place_target("vesper",quest,home.global_position); await frames(3)
	var goal: Dictionary = w.extras.of(&"target")[0]
	check(home.inside_footprint(goal.actor.global_position,0.0),"Ziel steht im Haus"); await clear()
	w.gore._scenes.clear(); w.crime.states.clear()
	# Eigenes Haus: Maske, Möbel versetzen, /home
	w.property_owners[str(home.name)] = {"id":p.appearance.get("id",1),"name":"Test"}
	if not p.appearance.has("id"): p.appearance["id"] = 1
	check(w.go_home(p).begins_with("Willkommen"),"/home"); await frames(10)
	check(p.global_position.distance_to(home.front_door.global_position)<4.0,"steht vor der eigenen Tür")
	home.ensure_ground_room(); await frames(5)
	var spot: Vector3 = w.characters._free_spot(home); p.teleport_on_foot(spot+Vector3(0,0.95,0)); await frames(10)
	check(w.crime.can_change_mask(1,p),"Maske geht im eigenen Haus"); w.crime.put_on_mask(1); check(w.crime.can_change_mask(1,p),"und wieder ab"); w.crime.clear_mask(1)
	var key := str(home.name); var fur: Node3D = w.furniture
	w.property_owners[key].furniture = [{"item":"coffee_table","at":spot,"yaw":0.0,"built":-99.0,"id":501},{"item":"computer","at":spot+Vector3.UP*0.45,"yaw":0.0,"built":-99.0,"id":502}]
	p.teleport_on_foot(spot+Vector3(0,0.95,1.3)); fur._stream_objects(); await frames(5)
	check(fur.start_moving(key,501) and fur.placing() and not fur._prop(501).visible,"stehendes Möbel angefasst"); fur.rotate_ghost(1)
	fur.cancel(); check(fur._prop(501).visible,"abbrechen lässt es stehen")
	fur._move(1,key,501,spot+Vector3(0.10,0,0),0.7); await frames(3)
	var list: Array = w.property_owners[key].furniture
	check(absf(float(list[0].yaw)-0.7)<0.01 and list[1].at.distance_to(list[0].at)<0.6 and absf(float(list[1].yaw)-0.7)<0.01 and fur._prop(501).global_position.distance_to(list[0].at)<0.01,"versetzt und gedreht, was darauf steht, kommt mit")
	fur.start_moving(key,502); fur.pack(); await frames(3)
	check(int(fur.stock_of(key).get("computer",0))==1 and fur.placing(),"ins Lager zurück"); fur.cancel()
	# Paketwagen bleibt auf der Straße
	var route: PackedVector2Array = fur._delivery_route(home); var away: PackedVector2Array = fur._way_off(route); var off := 0
	for q in away: off += int(not w.population._street_at(q) and w.city.infill.solid(Vector2i(q.floor())))
	check(away.size()>5 and off==0,"Paketwagen fährt über die Straße weg (%d Punkte)" % away.size())
	w.gore._scenes.clear(); w.crime.states.clear()
	# Polizeirevier: Fußstreifen, nicht feindlich
	var police: int = w.gangs.areas.map(func(x): return x.kind).find("police")
	check(police>=0,"es gibt ein Polizeirevier")
	if police>=0:
		var walk: Dictionary = w.characters.sidewalk(w.gangs.areas[police].center); p.teleport_on_foot(walk.at+Vector3.UP*0.95)
		check(await until(func(): return w.extras.of(&"officer").size()>=3,3600),"mehr Streifen zu Fuß: %d" % w.extras.of(&"officer").size())
		check(w.extras.of(&"officer").all(func(r): return r.actor.defense_peer==0) and w.crime.wanted(1)==0,"Streifen sind nicht feindlich")
		for i in 3: w.crime.killed(1,false,p.global_position)
		check(w.street_cops.uneasy(police),"nach drei Toten schauen sie öfter in die Häuser")
		for r in w.extras.of(&"officer"): r.data.house_next = 0.0
		check(await until(func(): return w.extras.of(&"officer").any(func(r): return r.data.has("house")),1800),"Streife kontrolliert ein Haus")
	print("failures ",failures); quit(failures)
