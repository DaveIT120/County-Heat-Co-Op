extends SceneTree
## Ziele der Rollen: Wachen bergen Forscher und nehmen D-Klasse fest, Chaos Insurgency befreit, Kreaturen jagen im Rudel, Trupps durch den Eingang.
const Teams := preload("res://facility/teams.gd")
var failures := 0
var w
var f
var p
var site
var hall: Vector2i
var start := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func stand(cell: Vector2i) -> void:
	f._place(p,1,site.place(cell)+Vector3.UP*0.95,0.0); await frames(20)
func near(n: int, m := 2) -> Vector3: return site.place(site.somewhere(hall,n,n+m))
func clear() -> void:
	f.crew.clear(); f._later.clear(); await frames(3)
func shot(n: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_a_%s.png" % n); RenderingServer.render_loop_enabled = false
func run() -> void:
	# Braucht --fixed-fps 60
	RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(21); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; f = w.facility
	for s in range(70,120):
		start = s; f.start_run(s); site = f.plan(1)
		if site.spots.has("manhole") and site.kinds.any(func(row): return row.kind in ["kantine","leer_a","blut"]) and not "hart" in f.run.twists and not "schwarm" in f.run.twists: break
	print("   Lagen ",f.run.twists," Eingänge ",["gate","train","manhole"].filter(func(k): return site.spots.has(k)))
	check(f.crew.locals().filter(func(r): return r.kind==&"anlage_forscher").size()>=1,"Forscher in der Anlage: %d" % f.crew.locals().filter(func(r): return r.kind==&"anlage_forscher").size())
	f._events.clear(); f._later.clear(); f.run.cells = {}; f.run.four = []; f.run.photo = false; f.run.listener = false; f.run.breach = f.now()-60.0; f.run.nuke = INF; f.run.hunt = 0.0
	hall = site._near_floor(site.rooms[0].get_center())
	# Ein Raum mit Platz, weit genug von jedem Ausgang, damit niemand nebenbei entwischt
	var wide := -1
	for i in site.rooms.size():
		if site.kinds[i].kind in ["kantine","leer_a","leer_b","blut","schlaf","lager"]:
			var steps: Dictionary = site.walk_from(site._near_floor(site.rooms[i].get_center())); var gap: int = ["manhole","gate","train"].filter(func(k): return site.spots.has(k)).map(func(k): return site.places(steps,site.spots[k])).min()
			if gap>wide: wide = gap; hall = site._near_floor(site.rooms[i].get_center())
	print("   Ort ",site.kinds[site.room_at(hall)].kind," ",wide); await stand(hall); await clear()
	# Forscher und Wache
	var hidden: Vector2i = site.spots.spawn[0]; await stand(hidden); await clear()
	var doc: Dictionary = f.crew.scientist(1,near(2)); var guard: Dictionary = f.crew.guard(1,near(1)); check(await until(func(): return doc.data.get("escort",-1)==guard.id,30.0),"Forscher schließt sich der Wache an")
	var inmate: Dictionary = f.crew.prisoner(1,near(2),"angst"); check(await until(func(): return inmate.data.has("captive"),40.0),"Wache nimmt Häftling fest, statt zu schießen (%d Leben)" % (inmate.actor.health if is_instance_valid(inmate.actor) else -1)); check(inmate.label=="Hände hoch" or inmate.data.has("captive"),"Hände oben")
	check(await until(func(): return not w.extras.all.has(doc.id) and not w.extras.all.has(inmate.id),300.0),"beide werden hinausgebracht"); check(w.extras.all.has(guard.id),"Wache sucht weiter")
	# Bewaffnet
	await clear(); guard = f.crew.guard(1,near(1)); inmate = f.crew.prisoner(1,near(3),"schlau",&"pistol"); check(await until(func(): return not is_instance_valid(inmate.actor) or inmate.actor.health<=0 or not w.extras.all.has(guard.id) or guard.actor.health<=0,40.0),"mit Waffe wird geschossen")
	# Befreit, wenn der Wärter stirbt
	await clear(); guard = f.crew.guard(1,near(1)); inmate = f.crew.prisoner(1,near(1),"angst"); inmate.data.captive = true; inmate.data.escort = guard.id; await frames(60); guard.actor.suffer(9999,guard.actor.global_position,0); await frames(30); check(not inmate.data.has("captive"),"Wärter tot, Häftling frei")
	# Chaos Insurgency
	await clear(); var ci: Array = f.crew.squad(&"anlage_gruppe","gruppe/0",1,near(1),Teams.GROUPS[0],6); var teams := {}; for r in ci: teams[r.data.lead] = true
	check(teams.size()==2,"sechs Mann, zwei Trupps"); inmate = f.crew.prisoner(1,near(2),"angst"); doc = f.crew.scientist(1,near(3))
	check(await until(func(): return inmate.data.has("escort"),45.0),"Chaos Insurgency sammelt D-Klasse ein"); check(await until(func(): return not is_instance_valid(doc.actor) or doc.actor.health<=0,150.0),"und erschießt Forscher"); check(await until(func(): return not w.extras.all.has(inmate.id),300.0),"Häftling ist draußen")
	# Spieler: umstoßen, fesseln, abführen, losreißen
	await clear(); p.godmode = false; p.health = 100; await stand(hall); p.gear.receive_stack(&"pistol",1,{"loaded":5,"parts":{}}); p.gear.equip_weapon(&"pistol"); await frames(60); guard = f.crew.guard(1,near(3))
	print("   hier ",f.here," an ",f.run.on," Wache ",guard.actor.global_position.distance_to(p.global_position)," Zelle ",f.crew.aims.in_cell(p.global_position)," beschäftigt ",f._busy)
	check(await until(func(): return p.tumbling(),25.0),"Wache stößt einen um, auch mit Waffe in der Hand"); check(await until(func(): return f.rope.holds(1),15.0),"und fesselt einen (%d Leben)" % p.health); check(p.health>60,"ohne zu schießen"); await frames(60); check(p.gear.inventory.count(&"pistol")==0 and w.find_children("*","",true,false).any(func(n): return n is Node3D and n.get("item")==&"pistol" and n.global_position.distance_to(p.global_position)<12.0),"die Waffe liegt am Boden"); await shot("seil")
	var from: Vector3 = p.global_position; await frames(60*8); check(p.global_position.distance_to(from)>4.0 and p.global_position.distance_to(guard.actor.global_position)<6.5,"wird mitgezogen (%.1f m, Abstand %.1f)" % [p.global_position.distance_to(from),p.global_position.distance_to(guard.actor.global_position)])
	for i in 40: f.rope.press(); await frames(5)
	check(not f.rope.holds(1),"Leertaste reißt einen los"); await clear(); await frames(20)
	await stand(hall); guard = f.crew.guard(1,near(2)); check(await until(func(): return f.rope.holds(1),25.0),"wer stillsteht, wird gleich gefesselt"); if not is_instance_valid(guard.actor): print("   Wache weg: ",guard.data," Leben ",p.health," Ort ",p.global_position-site.place(hall)," Gleiche ",f.crew.locals().map(func(r): return [r.look.title,r.data.level])); guard = f.crew.guard(1,near(1)); f.rope.tie(1,guard.id); await frames(5)
	guard.actor.suffer(9999,guard.actor.global_position,0); await frames(20); check(not f.rope.holds(1),"Wache tot, Seil los")
	# Faustkampf und Schüsse
	await clear(); await frames(300); await stand(hall); guard = f.crew.guard(1,near(1)); guard.actor.last_attacker = 1; guard.actor.health -= 5; await frames(60); check(not f.crew.aims.threat(p),"Fäuste: es wird nicht geschossen"); f.crew.aims.reset()
	await clear(); f.rope.tie(1,0); await stand(hall); p.health = 100; guard = f.crew.guard(1,near(3)); doc = f.crew.scientist(1,near(1)); await frames(10); doc.actor.last_attacker = 1; doc.actor.suffer(9999,p.global_position,1); await frames(10); check(f.crew.aims.threat(p),"Forscher vor Zeugen umgebracht: jetzt wird geschossen"); check(await until(func(): return p.health<100 and not p.tumbling(),25.0),"und getroffen"); p.godmode = true; f.crew.aims.reset()
	# Abgeführt
	await clear(); f.rope.tie(1,0); await stand(hall); f.rope._safe.clear(); guard = f.crew.guard(1,near(1)); check(await until(func(): return f.rope.holds(1),25.0),"wieder gefesselt"); var away := await until(func(): return f.here==0 and not f._busy,160.0); check(away,"am Ausgang ist man draußen, ohne Beute"); await frames(200)
	f.start_run(start); f._events.clear(); f._later.clear(); f.run.cells = {}; f.run.four = []; f.run.photo = false; f.run.listener = false; site = f.plan(1); f.run.breach = f.now()-60.0; f.run.nuke = INF
	# Leute rennen
	await stand(hidden); await clear(); var fast: Dictionary = f.crew.prisoner(1,near(1),"angst"); f.crew.object("682",1,near(3)); var top := 0.0; var last: Vector3 = fast.actor.global_position
	for i in 16:
		await frames(15)
		if not is_instance_valid(fast.actor): break
		top = maxf(top,fast.actor.global_position.distance_to(last)*4.0); last = fast.actor.global_position
	check(top>7.0 and top<12.0,"Leute rennen (%.1f m/s)" % top)
	# Gefolge
	await stand(hall); await clear(); f.crew.aims.reset(); var pal: Dictionary = f.crew.prisoner(1,near(1),"held"); check(await until(func(): return pal.data.has("party"),12.0),"Häftling schließt sich dem Spieler an")
	var spot2: Vector2i = site.somewhere(hall,9,14); p.teleport_on_foot(site.place(spot2)+Vector3.UP*0.95); check(await until(func(): return pal.actor.global_position.distance_to(p.global_position)<7.0,20.0),"und läuft hinterher")
	f.drop(&"pistol",pal.actor.global_position+Vector3(0,0.3,0),{"loaded":8,"parts":{}}); check(await until(func(): return f.crew.aims.followers(1).any(func(r): return r.data.get("armed",false)),25.0),"hebt eine Waffe auf und bleibt dabei"); f.crew.aims.followers(1).map(func(r): r.data.nature = "held"; r.actor.health = 500; r.data.life = 500)
	guard = f.crew.guard(1,site.place(site.somewhere(site.cell_of(p.global_position),2,4))); guard.data.catch = p; guard.data.catch_at = f.now(); guard.data.seen_at = f.now(); var gl: float = guard.actor.health; check(await until(func(): return not is_instance_valid(guard.actor) or guard.actor.health<gl or f.crew.aims.followers(1).any(func(r): return r.data.has("left")),20.0),"beschützt den Spieler vor der Wache"); f.rope.tie(1,0)
	for r in f.crew.locals(): if not r.data.has("party"): f.dismiss(r.id)
	var mates: Array = f.crew.aims.followers(1)
	if mates.is_empty(): pal = f.crew.prisoner(1,near(0),"held"); pal.data.party = 1; pal.actor.global_position = p.global_position-Vector3.UP*0.92; mates = [pal]
	mates[0].actor.last_attacker = 1; mates[0].actor.health -= 3; check(await until(func(): return f.crew.aims.followers(1).is_empty(),5.0),"wer auf sie schießt, verliert sie")
	await clear(); pal = f.crew.prisoner(1,site.place(site.cell_of(p.global_position)),"held"); pal.data.party = 1; await frames(30); f._with_me(); await frames(3); check(not w.extras.all.has(pal.id),"am Ausgang kommt das Gefolge mit raus")
	# Chaos Insurgency und Spieler
	await clear(); await stand(hall); ci = f.crew.squad(&"anlage_gruppe","gruppe/0",1,near(2),Teams.GROUPS[0],3); check(await until(func(): return ci.any(func(r): return r.data.has("guest")),20.0),"Chaos Insurgency spricht den Spieler an")
	var out := await until(func():
		var lead: Array = ci.filter(func(r): return r.data.has("guest"))
		if not lead.is_empty() and p.global_position.distance_to(lead[0].actor.global_position)>3.5: p.teleport_on_foot(lead[0].actor.global_position+Vector3(0,0.95,0))
		return f.here==0 and not f._busy,160.0); check(out,"und bringt ihn hinaus"); await frames(200)
	f.start_run(start); f._events.clear(); f._later.clear(); f.run.cells = {}; f.run.four = []; f.run.photo = false; f.run.listener = false; site = f.plan(1); f.run.breach = f.now()-60.0; f.run.nuke = INF; await stand(hidden); await clear()
	# Kreaturen im Rudel
	var a: Dictionary = f.crew.object("682",1,near(1)); var b: Dictionary = f.crew.object("610",1,site.place(site.somewhere(hall,8,14))); guard = f.crew.guard(1,near(3)); check(await until(func(): return b.data.has("goal") and a.data.has("rally"),12.0),"Rudel wird gerufen")
	await clear(); f._receive_run(f.run,{1:{},2:{},3:{},4:{}},true); site = f.plan(1); await stand(hidden)
	if not site.chambers.is_empty():
		var cage: Dictionary = site.doors[site.chambers[0].door]; f.run.cells[cage.id] = "610"; a = f.crew.object("682",1,site.place(cage.cell)-Vector3(cage.way.x,0,cage.way.y)*3.0); check(await until(func(): return f.opened[1].get(cage.id,"")=="kaputt",60.0),"682 bricht die Zelle eines anderen auf")
	# Interessen der Gruppen
	f._receive_run(f.run,{1:{},2:{},3:{},4:{}},true); site = f.plan(1); await stand(hidden); await clear()
	for row in Teams.GROUPS: if not str(row.get("aim","")) in ["jagen","freilassen","sammeln","maschine","opfern","befreien","helfen"]: check(false,"%s hat kein Ziel" % row.name)
	var pick := func(title: String) -> int: return range(Teams.GROUPS.size()).filter(func(i): return Teams.GROUPS[i].name==title)[0]
	var crowd := func(title: String, n: int, at: Vector3) -> Array: return f.crew.squad(&"anlage_gruppe","gruppe/%d" % pick.call(title),1,at,Teams.GROUPS[pick.call(title)],n)
	if not site.chambers.is_empty():
		var cell: Dictionary = site.doors[site.chambers[0].door]; var hand: Array = crowd.call("Serpent's Hand",2,site.place(cell.cell)-Vector3(cell.way.x,0,cell.way.y)*4.0); check(await until(func(): return f.opened[1].get(cell.id,"")=="kaputt",60.0),"Serpent's Hand lässt eine Kreatur frei")
		a = f.crew.object("682",1,hand[0].actor.global_position+Vector3(1.5,0,0)); await frames(240); check(hand[0].actor.health>0 and not is_instance_valid(hand[0].data.get("foe")),"und die Kreaturen lassen sie in Ruhe")
	await clear(); for old in w.field_site._pickups.keys(): if str(old).begins_with("dropped_"): w.field_site._forget_pickup(old)
	var thieves: Array = crowd.call("The Chicago Spirit",2,near(1)); for i in 7: f.drop(&"cash_bundle",near(0,2))
	check(await until(func(): return thieves[0].data.get("sack",[]).size()>=6,60.0),"Chicago Spirit sackt Beute ein (%d)" % thieves[0].data.get("sack",[]).size()); check(await until(func(): return not w.extras.all.has(thieves[0].id),150.0),"und verschwindet damit")
	await clear(); crowd.call("Global Occult Coalition",4,near(1)); b = f.crew.object("610",1,site.place(site.somewhere(hall,6,9))); check(await until(func(): return not is_instance_valid(b.actor) or b.actor.health<400,60.0),"GOC jagt Kreaturen")
	await clear(); crowd.call("Unusual Incidents Unit",2,near(1)); doc = f.crew.scientist(1,near(2)); check(await until(func(): return doc.data.has("escort") and doc.actor.health>0,20.0),"UIU nimmt Forscher mit")
	# Eingang
	await clear(); f._happen({"do":"unit","pick":20}); var at: Array = f.crew.locals().map(func(r): return r.actor.global_position); check(not at.is_empty() and ["gate","train","manhole"].any(func(k): return site.spots.has(k) and at.all(func(x): return x.distance_to(site.place(site.spots[k]))<12.0)),"Einheit kommt durch einen Eingang"); var leads := {}; for r in f.crew.locals(): leads[r.data.lead] = true
	check(leads.size()>=2,"%d Mann in %d Trupps" % [at.size(),leads.size()]); check(await until(func():
		var gaps: Array = f.crew.locals().filter(func(r): return leads.has(r.id)).map(func(r): return r.actor.global_position)
		return gaps.size()>=2 and gaps[0].distance_to(gaps[1])>8.0,90.0),"Trupps verteilen sich")
	print("failures: ",failures); quit(failures)
func _cell_door() -> int:
	var cell: Vector2i = site.cell_of(p.global_position)
	for x in range(-1,2):
		for y in range(-1,2):
			var id: int = site.door_at.get(cell+Vector2i(x,y),-1)
			if id>=0 and site.doors[id].kind=="zelle": return id
	return -1
