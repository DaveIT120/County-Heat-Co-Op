extends SceneTree
## Die zehn neuen Kreaturen und die Einheiten, die für sie anrücken. Mit „-- shots" im Fenster: Bilder nach /tmp/perf.
const Teams := preload("res://facility/teams.gd")
const Breeds := preload("res://facility/breeds.gd")
const Response := preload("res://facility/response.gd")
var failures := 0
var w
var p
var f
var site
var hall: Vector2i
var shots := false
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
	f._place(p,1,site.place(cell)+Vector3.UP*0.95,0.0); await frames(12)
func near(n: int, m := 2) -> Vector3: return site.place(site.somewhere(hall,n,n+m))
func clear() -> void:
	f.crew.clear(); f._later.clear(); f.perils.reset(); f.run.cases = []; f.run.held = []; f.crew.response.reset(); w.ordnance.reset_session(); await frames(4); p.health = 100
func of(id: String) -> Array: return f.crew.locals().filter(func(r): return r.data.get("id","")==id and r.actor.health>0)
func look(at: Vector3) -> void:
	var to: Vector3 = at-p.camera.global_position; p._view_yaw = atan2(-to.x,-to.z); p.camera.rotation.x = atan2(to.y,Vector2(to.x,to.z).length())
func shot(n: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true; p.hud.hide()
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_b_%s.png" % n); RenderingServer.render_loop_enabled = false
func run() -> void:
	# Braucht --fixed-fps 60
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(11); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; f = w.facility
	# Wer kommt, hängt davon ab, was ausgewürfelt wurde
	var right := true; var some := 0
	for s in range(200,212):
		f.start_run(s); var loose: Array = f.run.objects.duplicate()
		for event in f._events:
			if event.do=="unit" and event.has("for"):
				some += 1; var id: String = event["for"]; right = right and (id in loose or id in ["079","087"]) and Teams.UNITS[event.pick].name==Response.expert(id)[0]
		if s==200: print("   Beispiel: ",loose," -> ",f._events.filter(func(e): return e.do in ["unit","group"]).map(func(e): return [roundi(e.at-f.run.breach),(Teams.UNITS if e.do=="unit" else Teams.GROUPS)[e.pick].name,e.get("for","-")]))
	check(right and some>12,"zu den Kreaturen kommt die passende Einheit (%d Einsätze in 12 Durchgängen)" % some)
	for id in Response.EXPERTS: if Response.number(Teams.UNITS,Response.EXPERTS[id][0])<0: check(false,"Einheit fehlt: "+id)
	for id in Response.FRIENDS: if Response.number(Teams.GROUPS,Response.FRIENDS[id])<0: check(false,"Gruppe fehlt: "+id)
	for s in range(70,120):
		f.start_run(s); site = f.plan(1)
		if site.spots.has("manhole") and site.kinds.any(func(row): return row.kind in ["kantine","leer_a","blut"]) and not "dunkel" in f.run.twists and not "nebel" in f.run.twists: break
	f._events.clear(); f.run.breach = f.now()-60.0; f.run.nuke = INF; f.run.hunt = 0.0; f.run.photo = false; f.run.listener = false; f.run.ai = ""; f.run.dark = 0.0
	hall = site._near_floor(site.rooms[range(site.rooms.size()).filter(func(i): return site.kinds[i].kind in ["kantine","leer_a","blut"])[0]].get_center()); await stand(hall); await clear()
	f.horror._card.text = ""; f.horror._black.color = Color(0,0,0,0); await frames(200)
	# Jede steht, hat einen Körper und überlebt den ersten Treffer
	for id: String in Breeds.IDS:
		await clear(); await stand(hall); var r: Dictionary = f.crew.object(id,1,near(1,1)); if id=="990": r.data.erase("away"); r.data.gone = f.now()+30.0
		await frames(30); check(is_instance_valid(r.get("beast")) and r.beast._clips.size()==6,"%s hat Körper und sechs Bewegungen" % r.data.row.name); look(r.actor.global_position+Vector3.UP*float(r.actor.get_meta("wesen")[1])*0.6); await frames(3); await shot(id); var life: int = r.actor.health; r.actor.receive_shot(30,p.global_position,1,1.0,r.actor.global_position+Vector3.UP); check(r.actor.health>0 and r.actor.health<life,"  ein Treffer tötet sie nicht (%d von %d)" % [r.actor.health,life])
	# 457
	await clear(); await stand(site.spots.spawn[0]); var a: Dictionary = f.crew.object("457",1,near(0,1)); var man: Dictionary = f.crew.prisoner(1,near(1,1),"angst"); var was: int = a.actor.health
	check(await until(func(): return not w.ordnance._fires.is_empty(),20.0),"457 legt Feuer"); check(await until(func(): return f.perils.size_of(a.id)>1.0,45.0),"457 wächst mit jedem Opfer"); man = {}
	# 009
	await clear(); a = f.crew.object("009",1,near(0,1)); check(await until(func(): return f.perils.ice.size()>=6,25.0),"009 breitet sich aus (%d Felder)" % f.perils.ice.size()); var cold: Vector2i = f.perils.ice.keys()[1]
	man = f.crew.prisoner(1,site.place(cold),"angst"); man.data.frozen = INF; check(await until(func(): return not w.extras.all.has(man.id),10.0),"wer darauf stehen bleibt, erstarrt"); check(f.perils._statues.size()==1,"und steht als Eisfigur da"); p.godmode = false; await stand(cold); await until(func(): return p.health<90,8.0); check(p.health<90,"Eis tut auch dem Spieler weh (%d)" % p.health); p.godmode = true
	await stand(site.somewhere(cold,3,4)); look(site.place(cold)+Vector3.UP*0.4); await frames(20); await shot("eis"); a.actor.suffer(9999,a.actor.global_position,1); check(await until(func(): return f.perils.ice.is_empty(),25.0),"ohne Kern schmilzt alles")
	# 217 und 008: wer stirbt, steht wieder auf; Fieber und Heilung
	for id: String in ["217","008"]:
		await clear(); await stand(site.spots.spawn[0]); a = f.crew.object(id,1,near(0,1)); f.crew.prisoner(1,near(1,1),"angst").data.frozen = INF; check(await until(func(): return of("objekt/"+id).size()>=2,45.0),"%s: das Opfer steht wieder auf" % id)
		await clear(); await stand(hall); p.godmode = false; a = f.crew.object(id,1,near(1,1)); check(await until(func(): return f.perils._sick==id,20.0),"%s steckt an" % id); f.crew.clear(); await frames(200); var sick: int = p.health; check(f.perils._sick==id,"  das Fieber bleibt (%d Leben)" % sick); p.health = mini(100,p.health+25); await frames(3); check(f.perils._sick=="" and not f.perils._ill.has(1),"  Heilung hilft"); p.godmode = true
	# 066
	await clear(); await stand(hall); p.godmode = false; a = f.crew.object("066",1,near(4,3)); check(await until(func(): return f.perils._deaf>0.0,40.0),"066 rollt heran und macht taub"); check(AudioServer.get_bus_effect_count(0)>0,"  alles klingt dumpf"); var fx: int = AudioServer.get_bus_effect_count(0); f.crew.clear(); await frames(60*12); check(AudioServer.get_bus_effect_count(0)==fx-1,"  und danach wieder normal"); p.godmode = true
	# 250
	await clear(); f.opened[1].clear(); var locked: Array = site.doors.filter(func(d): return d.kind=="karte"); var gate: Dictionary = locked[0]; await stand(site.cell_of(site.place(gate.cell)+Vector3(gate.way.x,0,gate.way.y)*6.0)); p.godmode = false; a = f.crew.object("250",1,site.place(gate.cell)-Vector3(gate.way.x,0,gate.way.y)*4.0); a.data.goal = p.global_position; a.data.goal_until = f.now()+40.0; check(await until(func(): return f.is_open(1,gate.id) or p.health<100,30.0),"250 bricht durch"); p.health = 100; await stand(hall); f.crew.clear(); a = f.crew.object("250",1,near(3,2)); check(await until(func(): return p.health<100 or p.tumbling(),40.0),"250 beißt zu (%d, %s)" % [p.health,a.actor.global_position.distance_to(p.global_position)]); p.godmode = true; await frames(120)
	# 822
	await clear(); await stand(site.spots.spawn[0]); a = f.crew.object("822",1,near(0,1)); check(await until(func(): return of("klein/822k").size()>=5,40.0),"822 streut Ableger (%d)" % of("klein/822k").size()); var mine: Dictionary = of("klein/822k")[0]; await shot("822_gang"); var n: int = of("klein/822k").size(); mine.actor.receive_shot(40,p.global_position,1,1.0); check(await until(func(): return of("klein/822k").size()<n,3.0),"  aus der Ferne sprengbar")
	await clear(); await stand(hall); mine = f.crew.breeds.seedling("822k",1,near(1,1)); await frames(120); p.godmode = false; p.teleport_on_foot(mine.actor.global_position+Vector3(1.2,0.95,0)); await frames(60); check(w.extras.all.has(mine.id),"  wer stillsteht, löst nichts aus")
	check(await until(func(): p.velocity = Vector3(4,0,0); return not w.extras.all.has(mine.id),4.0),"  wer rennt, schon"); p.godmode = true; await frames(150)
	# 1360
	await clear(); await stand(site.spots.spawn[0]); a = f.crew.object("1360",1,near(0,1)); await frames(10); a.actor.health -= 300; var low: int = a.actor.health; await frames(60*7); check(a.actor.health>low+40,"1360 flickt sich (%d -> %d)" % [low,a.actor.health]); var rob: int = Response.number(Teams.GROUPS,"Anderson Robotics"); var bots: Array = f.crew.squad(&"anlage_gruppe","gruppe/%d" % rob,1,near(1,1),Teams.GROUPS[rob],2); await frames(200); check(bots.all(func(r): return r.data.get("foe")!=a.actor) and a.data.get("foe")==null,"  und Anderson Robotics lässt er in Ruhe")
	# 3199
	await clear(); a = f.crew.object("3199",1,near(0,1)); a.data.lay = f.now(); check(await until(func(): return of("klein/3199e").size()==1,10.0),"3199 legt ein Ei"); of("klein/3199e")[0].data.born = f.now()-60.0; check(await until(func(): return of("objekt/3199").size()==2,5.0),"  und es schlüpft"); check(of("objekt/3199").any(func(r): return f.perils.size_of(r.id)<0.7),"  das Junge ist klein")
	# 990
	await clear(); await stand(hall); a = f.crew.object("990",1,near(1,1)); a.data.away = f.now(); check(await until(func(): return not a.data.has("away"),30.0),"990 taucht auf"); await frames(10); look(a.actor.global_position+Vector3.UP*1.7); await frames(5); await shot("990_da"); var before: Vector3 = p.global_position
	check(await until(func(): look(a.actor.global_position+Vector3.UP*1.7); return f.perils._dream>0.0,12.0),"wer hinsieht, schläft ein"); check(f.perils._doors.size()>=1,"  im Traum gibt es falsche Ausgänge"); if not f.perils._doors.is_empty(): look(f.perils._doors[0].global_position+Vector3.UP*1.2); await frames(150); await shot("traum")
	check(await until(func(): return f.perils._dream<=0.0 and p.global_position.distance_to(before)>6.0,20.0),"  und wacht woanders auf"); await frames(120)
	# Einsperren: jede eigene Einheit gegen ihre Kreatur
	for id: String in ["457","009","217","066","250","822","008","1360","3199","990","610","173","106"]:
		await clear(); await stand(site.spots.spawn[0]); f.opened[1].clear(); a = f.crew.object(id,1,near(5,3)); if id=="990": a.data.erase("away"); a.data.gone = INF
		if id=="173": p.godmode = true
		f._happen({"do":"unit","pick":Response.number(Teams.UNITS,Response.expert(id)[0]),"for":id}); var crowd: Array = f.crew.locals().filter(func(r): return r.data.has("task"))
		for r in crowd: r.actor.global_position = near(0,2)
		var ok := await until(func(): return id in f.run.held,120.0); check(ok and not f.crew.response.open_case(id),"%s sperren %s ein (%d von %d leben noch)" % [Response.expert(id)[0],Response.label(id),crowd.filter(func(r): return is_instance_valid(r.actor) and r.actor.health>0).size(),crowd.size()])
		if not ok: print("     noch da: ",of("objekt/"+id).map(func(r): return [r.actor.health,r.data.get("bound",0.0)-f.now(),f.crew.response._work.get(r.id)])," Trupp ",crowd.filter(func(r): return is_instance_valid(r.actor)).map(func(r): return [r.actor.health,r.actor.global_position.distance_to(a.actor.global_position) if is_instance_valid(a.actor) else -1,r.data.get("task"),r.data.get("foe")]))
		await frames(20)
	# Verstärkung
	await clear(); await stand(site.spots.spawn[0]); a = f.crew.object("250",1,near(5,3)); f._happen({"do":"unit","pick":Response.number(Teams.UNITS,"Clever Girls"),"for":"250"}); for r in f.crew.locals(): if r.data.has("task"): r.actor.suffer(9999,r.actor.global_position,0)
	check(await until(func(): return f.crew.locals().any(func(r): return r.data.get("task","")=="250" and r.actor.health>0),50.0),"Trupp gefallen: Verstärkung kommt (%s)" % str(f.crew.locals().filter(func(r): return r.data.has("task")).map(func(r): return r.data.row.name).slice(0,1)))
	# Bild vom Fangen
	await clear(); await stand(hall); a = f.crew.object("457",1,near(2,1)); f._happen({"do":"unit","pick":Response.number(Teams.UNITS,"Fire Eaters"),"for":"457"}); for r in f.crew.locals(): if r.data.has("task"): r.actor.global_position = near(1,1)
	await until(func(): return not f.perils._rays.is_empty(),20.0); await frames(30); look(a.actor.global_position+Vector3.UP*1.1); await frames(3); await shot("fangen"); await until(func(): return "457" in f.run.held,60.0); if not f.perils._crates.is_empty(): look(f.perils._crates[0].global_position+Vector3.UP); await frames(50); await shot("behaelter")
	print("failures: ",failures); quit(failures)
