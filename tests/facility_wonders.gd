extends SceneTree
## Tesla-Tore, 079, 914, 087, 1471, 939, 2521, 049, 131. Mit „-- shots" im Fenster: Bilder nach /tmp/perf.
const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
var failures := 0
var shots := false
var w
var p
var f
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(what: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if what.call(): return true
		await physics_frame
	return false
func shot(n: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_w_%s.png" % n); RenderingServer.render_loop_enabled = false
func look(actor: Node3D, up := 0.9) -> void:
	var to: Vector3 = actor.global_position+Vector3.UP*up-p.camera.global_position; p._view_yaw = atan2(-to.x,-to.z); p.camera.rotation.x = atan2(to.y,Vector2(to.x,to.z).length()); f.horror._veil.hide(); p.hud.hide(); await frames(3)
func stand(level: int, cell: Vector2i, yaw := 0.0) -> void:
	f._place(p,level,f.plan(level).place(cell)+Vector3.UP*0.95,yaw); await frames(6)
func run() -> void:
	# Braucht --fixed-fps 60
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(31)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; f = w.facility; var g: Node = p.gear
	var seed_value := 0; var all := Plan.new()
	for i in 4000:
		all.roll(i); if ["ai","clock","stairs"].all(func(k): return all.spots.has(k)) and not all.teslas.is_empty(): seed_value = i; break
	f.start_run(1); f.run.seed = seed_value; f._drop_plans(); f.crew.clear(); f._events.clear(); f.run.breach = f.now()-5.0; f.run.nuke = INF; f.run.twists = []; f.run.dark = 0.0; f.run.objects = []; f.run.ai = "an"; f.run.photo = false; f.run.listener = false; var site: Plan = f.plan(1); var quiet := func(): f.wonders._next = f.now()+9999.0
	quiet.call(); await stand(1,site.spots.spawn[0]); f._need(1,p.global_position,900.0)
	while not f._queue.is_empty(): f._build_next()
	f.horror._veil.hide(); p.hud.hide()
	# Tesla
	var gate: Array = site.teslas[0]; var at := site.place(gate[0]); p.godmode = false; p.health = 100; await stand(1,gate[0]-gate[1]*2); p._view_yaw = atan2(-float(gate[1].x),-float(gate[1].y)); await frames(5); check(not f.wonders._gates.has(0),"Tesla schweigt, solange keiner drinsteht")
	var man: Dictionary = f.crew.prisoner(1,at,"angst"); man.data.frozen = INF; check(await until(func(): return man.actor.health<=0,3.0),"Tesla grillt einen Häftling"); await shot("tesla"); await frames(240)
	var watch: Dictionary = f.crew.guard(1,at); await frames(60); check(watch.actor.health>0,"Wachen haben einen Sender"); f.crew.clear(); await frames(200)
	p.teleport_on_foot(at+Vector3.UP*0.95); check(await until(func(): return p.health<=0,3.0),"und einen selbst"); await until(func(): return f.again.visible,5.0); f.again.choose("heim"); await until(func(): return f.here==0 and p.health>0,20.0); await frames(120)
	p.godmode = true; f.run.on = true; f.run.seed = seed_value; f._empty = 0.0; f._drop_plans(); site = f.plan(1); await stand(1,site.spots.spawn[0]); f.run.on = true; f._need(1,p.global_position,900.0); f.run.photo = false; f.run.listener = false; f.run.ai = "an"; f.run.nuke = INF; f._events.clear(); f.crew.clear(); quiet.call()
	while not f._queue.is_empty(): f._build_next()
	# 079
	var near_ai: Vector3 = site.place(site.spots.ai)+Vector3(0,0.95,1.7); p.teleport_on_foot(near_ai); p._view_yaw = 0.0; await frames(8); f.horror._card.text = ""; f.horror._black.color = Color(0,0,0,0); await shot("rechner"); var rows: Array = f.offers(p); check(not rows.is_empty() and rows[0].id=="ai","079 lässt sich abschalten"); var knob: Dictionary = site.doors.filter(func(d): return d.kind=="knopf")[0]
	f._bar(knob.id,f.now()+5.0); f._press(1,knob.id); check(not f.is_open(1,knob.id),"079 sperrt Türen"); for i in 12: f.wonders._scheme(); await frames(2)
	check(f.horror._queue.any(func(x): return "079" in x[1]) or "079" in f.horror._call.text,"079 redet"); p.teleport_on_foot(near_ai); await frames(8); f.act(p,"ai"); check(await until(func(): return f.run.ai=="aus",20.0),"Stecker gezogen"); f._press(1,knob.id); check(f.is_open(1,knob.id),"danach gehen die Türen wieder"); man = f.crew.prisoner(1,site.place(site.teslas[0][0]),"angst"); await frames(90); check(man.actor.health>0,"und die Tesla-Tore sind tot"); f.crew.clear()
	# 914
	var clock: Vector3 = site.place(site.spots.clock); p.teleport_on_foot(clock+Vector3(0,0.95,4.2)); p._view_yaw = 0.0; await frames(8); await shot("uhrwerk"); f.run.dial = 2; p.teleport_on_foot(clock+Vector3(0,0.95,1.6)); await frames(5); rows = f.offers(p); check(not rows.is_empty() and rows[0].id=="dial","Regler"); f.act(p,"dial"); check(int(f.run.dial)==3,"eins weiter: FEIN")
	g.receive_stack(&"card_2",1,{}); p.teleport_on_foot(clock+Vector3(-1.9,0.95,1.4)); await frames(5); rows = f.offers(p); check(not rows.is_empty() and rows[0].id=="feed","Karte lässt sich hineinlegen %s" % str(rows)); f.act(p,"feed"); check(g.inventory.count(&"card_2")==0,"Karte ist drin")
	var tally := {}; seed(1); for i in 400: var out: StringName = f.wonders.refine(&"card_2",3); tally[out] = int(tally.get(out,0))+1
	check(int(tally.get(&"card_3",0))>300 and int(tally.get(&"",0))>20,"fein: meist besser, manchmal Schrott %s" % str(tally)); await frames(330)
	for id in f.wonders.LADDERS.reduce(func(a,b): return a+b,[]): if preload("res://weapon_catalog.gd").item(id).is_empty(): check(false,"unbekanntes Stück %s" % id)
	# 939
	var hall := Vector2i.ZERO
	for i in site.rooms.size(): if site.kinds[i].kind in ["halt_a","lager","kantine","leer_a","halt_x","uhrwerk"]: hall = site._near_floor(site.rooms[i].get_center()+Vector2i(2,1)); break
	await stand(1,hall); var pack: Dictionary = f.crew.object("939",1,site.place(site.somewhere(hall,2,3))); pack.data.pause = f.now()+3.0; await frames(90); check(not pack.data.has("sound"),"939 hört niemanden, der stillsteht"); await look(pack.actor); await shot("939"); f.wonders._note(1,true,false); check(await until(func(): return pack.actor.strike>0.0,9.0),"aber wer redet, wird gefunden"); f.crew.clear()
	# 2521
	f.run.listener = true; await stand(1,hall); await frames(60); check(w.extras.of(&"anlage_objekt").is_empty(),"2521 bleibt weg, solange keiner redet"); for i in 16: f.wonders._note(1,true,false)
	check(await until(func(): return w.extras.of(&"anlage_objekt").size()==1,3.0),"viel reden ruft 2521"); var ear: Dictionary = w.extras.of(&"anlage_objekt")[0]; await look(ear.actor,1.2); await shot("2521"); var from: Vector3 = p.global_position; for i in 14: f.wonders._note(1,true,false); await frames(20); if p.global_position.distance_to(from)>8.0: break
	check(await until(func(): return p.global_position.distance_to(from)>8.0,6.0),"2521 nimmt einen mit"); f.run.listener = false; f.crew.clear(); await frames(200)
	# 049
	await stand(1,hall); var doc: Dictionary = f.crew.object("049",1,site.place(site.somewhere(hall,3,4))); f.crew.prisoner(1,site.place(site.somewhere(hall,3,5)),"angst").actor.suffer(9999,Vector3.ZERO,0); await frames(150); await look(doc.actor,1.1); await shot("049"); p.teleport_on_foot(site.place(site.spots.spawn[0])+Vector3.UP*0.95); check(await until(func(): return f.crew.locals().any(func(r): return r.data.id=="patient"),150.0),"049 flickt einen Toten zusammen"); f.crew.clear()
	# 131 und 173
	seed(2); await stand(1,hall); var pod: Dictionary = f.crew.pod(1,site.place(site.somewhere(hall,3,5))); check(await until(func(): return pod.actor.global_position.distance_to(p.global_position)<4.5,12.0),"Äuglein läuft mit"); await look(pod.actor,0.2); await shot("131"); var statue: Dictionary = f.crew.object("173",1,site.place(site.somewhere(hall,2,3))); var to: Vector3 = statue.actor.global_position-p.global_position; p._view_yaw = atan2(to.x,to.z); await frames(20); var still: Vector3 = statue.actor.global_position; await frames(150); check(statue.actor.global_position.distance_to(still)<0.1,"und hält die Statue fest"); f.crew.clear()
	# 1471
	f.run.photo = true; await stand(1,hall); f.wonders._photo = 0.0; f.wonders._stage = 3; RenderingServer.render_loop_enabled = shots; await frames(3)
	if shots:
		RenderingServer.render_loop_enabled = true; for i in 40: await process_frame
	await shot("1471"); check(f.wonders._turn>0.0,"ein Foto kommt"); p._view_yaw += PI; await frames(3); check(f.wonders._stage==1,"umdrehen vertreibt es"); f.wonders._photo = 0.0; await frames(400); check(f.wonders._stage==2,"nicht hinsehen: es kommt näher"); f.run.photo = false
	# 087
	p.teleport_on_foot(site.place(site.spots.stairs)+Vector3(0,0.95,1.8)); p._view_yaw = 0.0; p.camera.rotation.x = -0.4; await frames(8); await shot("luke"); rows = f.offers(p); check(not rows.is_empty() and rows[0].id=="stairs","Luke"); f.act(p,"stairs"); check(await until(func(): return f.here==4 and p.input_enabled,9.0),"Treppenhaus"); await frames(30); check(p.is_on_floor(),"man steht"); await shot("treppe_oben")
	var before: float = p.global_position.y; var s := 0.0; var fell := false
	for i in 260:
		s += 0.4; var spot: Vector3 = f.wonders.top()+f.wonders.along(s); p.teleport_on_foot(spot+Vector3.UP*1.0); await frames(2); fell = fell or p.global_position.y<spot.y-0.6
	check(not fell and p.global_position.y<before-20.0,"Stufen tragen einen nach unten (%.0f m)" % (before-p.global_position.y)); check(absf(f.wonders.depth_of(p.global_position-Vector3.UP*0.92)-s)<1.6,"Tiefe stimmt %.1f %.1f" % [f.wonders.depth_of(p.global_position-Vector3.UP*0.92),s])
	check(await until(func(): return f.crew.locals().any(func(r): return r.data.id=="objekt/087"),3.0),"etwas ist unten"); var low: Dictionary = f.crew.locals().filter(func(r): return r.data.id=="objekt/087")[0]; g.phone_switch = false; var far: float = low.data.s; await frames(120); var mine: float = f.wonders.depth_of(p.global_position-Vector3.UP*0.92); check(absf(low.data.s-mine)<absf(far-mine)-1.0,"und kommt näher"); low.data.s = f.wonders.depth_of(p.global_position-Vector3.UP*0.92)+4.2; await frames(2)
	to = low.actor.global_position-p.global_position; p._view_yaw = atan2(-to.x,-to.z); g.phone_switch = true; await frames(40); await look(low.actor); await frames(10); await shot("087"); var held: float = low.data.s; await frames(60); check(absf(low.data.s-held)<0.6,"im Licht hält es an"); g.phone_switch = false; check(await until(func(): return low.actor.strike>0.0,8.0),"ohne Licht nicht")
	check(w.field_site._pickups.values().any(func(x): return x.global_position.z>f.plan(4).base.z-5.0 and x.global_position.x>19000.0),"unterwegs liegt Beute"); f.crew.clear(); await stand(4,f.plan(4).spots.lift); f.act(p,"back"); check(await until(func(): return f.here==1,9.0),"wieder oben")
	print("failures: ",failures); quit(failures)
