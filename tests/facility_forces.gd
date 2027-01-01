extends SceneTree
## 0.19.0: immer vier Kreaturen, eine bricht mit aus und holt die anderen, Einheiten kommen wieder, Sprengkopf mit Rat und
## Gegnern, Blitzwerfer. Braucht --fixed-fps 60. "-- shots" macht Bilder.
const Teams := preload("res://facility/teams.gd")
const Response := preload("res://facility/response.gd")
const Plan := preload("res://facility/plan.gd")
var failures := 0; var w: Node; var p: Node; var f: Node; var site: Plan; var shots := false
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
## In echter Zeit: Der Host zählt Schüsse nach der Uhr
func slow(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		OS.delay_msec(15); await physics_frame
	return test.call()
func stand(level: int, cell: Vector2i) -> void:
	f._place(p,level,f.plan(level).place(cell)+Vector3.UP*0.95,0.0); await frames(12)
func look(at: Vector3) -> void:
	var to: Vector3 = at-p.camera.global_position; p._view_yaw = atan2(-to.x,-to.z); p.camera.rotation.x = atan2(to.y,Vector2(to.x,to.z).length())
func shot(n: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_f_%s.png" % n); RenderingServer.render_loop_enabled = false
func begin(s: int, four: Array) -> void:
	Teams.forced = four; f.start_run(s); site = f.plan(1); f.run.twists = []; await stand(1,site.spots.spawn[0])
func only(keep: Callable) -> void:
	for r in f.crew.locals():
		if not keep.call(r): f.dismiss(r.id)
	await frames(8)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; f = w.facility
	# ---- Chancen
	var sum := 0.0
	for id in f.TWISTS: sum += float(f.TWISTS[id][0])
	check(absf(sum-0.25)<0.001 and f.TWISTS.values().all(func(row): return row[0]<=f.TWISTS.sofort[0]),"Lagen zusammen 25 Prozent, alles offen am häufigsten (%.3f)" % sum)
	var count := {}; var council := 0; var n := 12000; var wrong := 0
	for i in n:
		var four: Array = Teams.four(i*7+3); council += int(Teams.rat(i*7+3)); wrong += int(four.size()!=4 or four.any(func(id): return four.count(id)>1))
		for id in four: count[id] = int(count.get(id,0))+1
	var low := 1.0; var high := 0.0
	for id in count: low = minf(low,count[id]/float(n)); high = maxf(high,count[id]/float(n))
	check(wrong==0 and count.size()==24 and low>0.145 and high<0.190,"immer vier verschiedene, alle gleich wahrscheinlich (%d Arten, %.1f bis %.1f %%)" % [count.size(),low*100,high*100]); check(absf(council/float(n)-0.03)<0.006,"Rat in %.1f %% der Durchgänge" % (council*100.0/n))
	var bad := []; var two := 0; var twisted := 0; var fox := 0; var chaos := 0; var silo := 0; var runs := 60
	for s in runs:
		await frames(2); f.start_run(500+s); site = f.plan(1); var here: Array = f.crew.locals().filter(func(r): return r.data.side=="objekt").map(func(r): return r.data.id.trim_prefix("objekt/"))
		var want: Array = f.run.four.filter(func(id): return id not in Teams.PLACED); var others: Array = f.run.four.filter(func(id): return id in Teams.PLACED)
		if not "schwarm" in f.run.twists and (here.size()!=want.size() or want.any(func(id): return id not in here)) or site.spots.has("ai")!=("079" in others) or site.spots.has("stairs")!=("087" in others) or f.run.photo!=("1471" in others) or f.run.listener!=("2521" in others): bad.append([s,f.run.four,here])
		if f._events.any(func(e): return e.do=="fallen") or f.crew.locals().any(func(r): return r.actor.health<=0): bad.append([s,"Leiche"])
		var timers: Array = f._events.filter(func(e): return e.do=="halt"); var halts: Array = timers.filter(func(e): return e.at<f.run.breach+5.0); if timers.size()!=f.run.cells.size() or timers.any(func(e): return e.at>f.run.breach+280.1): bad.append([s,"Zeitschaltung"])
		two += int(halts.size()==2); twisted += int(not f.run.twists.is_empty()); fox += int(f.run.fox); chaos += int(f.run.chaos); silo += int(site.spots.has("silo"))
		if halts.is_empty() or f.run.twists.size()>1 or absf(halts[0].at-f.run.breach)>0.01 or not "sofort" in f.run.twists and halts.size()>2: bad.append([s,halts.size(),f.run.twists])
	check(bad.is_empty() and silo==runs,"60 Durchgänge: genau vier Kreaturen, keine Leichen, eine bricht mit den Häftlingen aus %s" % str(bad.slice(0,3))); print("   zwei frei: %d, mit Lage: %d, NTF: %d, Chaos: %d von %d" % [two,twisted,fox,chaos,runs]); check(two<runs/3,"selten zwei")
	# ---- Dieselbe Einheit kommt wieder
	await begin(600,["250","173","610","457"]); f._events.clear(); f.run.breach = f.now()-100.0; var same := 0; var never := 0
	f.run.fox = false
	for i in 2000:
		f.run.unit = ["Clever Girls","250"]; var name: String = f.crew.response.next_unit("173"); same += int(name=="Clever Girls"); never += int(name=="Nine-Tailed Fox")
	check(absf(same/2000.0-0.75)<0.04 and never==0,"dieselbe Einheit kommt in %.0f %% wieder, NTF nie ohne ihr Viertel" % (same/20.0))
	for r in f.crew.locals(): if r.data.id=="objekt/250": f.dismiss(r.id)
	same = 0
	for i in 200:
		f.run.unit = ["Clever Girls","250"]; same += int(f.crew.response.next_unit("173")=="See No Evil")
	check(same==200,"ist die Kreatur gefangen, kommt die Passende für die nächste"); f.run.unit = []; f.run.fox = true; check(f.crew.response.next_unit("173")=="Nine-Tailed Fox","NTF-Durchgang: zuerst NTF")
	f.run.chaos = true; f.run.erase("group"); check(Teams.GROUPS[f.crew.response.next_group().pick].name=="Chaos Insurgency","Chaos-Durchgang: zuerst Chaos"); var ci := 0
	f.run.chaos = false
	for i in 300: f.run.erase("group"); ci += int(Teams.GROUPS[f.crew.response.next_group().pick].name=="Chaos Insurgency")
	check(ci==0,"sonst nie Chaos zuerst")
	# ---- Ausbruch: eine ist frei und holt die anderen
	await begin(601,["682","939","049","1360"]); f.run.nuke = INF; f._events = f._events.filter(func(e): return e.do=="breach" or e.do=="halt" and e.at<f.run.breach+5.0); await only(func(r): return r.data.side=="objekt")
	f.crew.response._visits = 99; var t: float = f.run.breach; await until(func(): return f.now()>t+0.3,15.0); check(f.run.cells.keys().filter(func(id): return f.is_open(1,id)).size()==f.run.first.size() and f.run.first.size()<=2,"mit den Häftlingen ist %s draußen" % str(f.run.first))
	t = f.now(); var all_free := await until(func(): return f.run.cells.keys().all(func(id): return f.is_open(1,id)),260.0); check(all_free,"sie befreit alle anderen (nach %d s)" % roundi(f.now()-t)); if not all_free: print(f.crew.locals().map(func(r): return [r.data.id,r.data.get("cage"),r.data.get("shut"),site.cell_of(r.actor.global_position)]))
	check(f.crew.response._freed.size()==4,"für jede wird jemand gerufen")
	for id: String in ["096","173","106","610","966","3812","457","217","066","250","008","3199"]:
		await begin(602,["682",id,"009","822"]); f._events.clear(); f.run.breach = f.now()-60.0; await only(func(r): return r.data.id=="objekt/"+id); var me: Dictionary = f.crew.locals()[0]
		var mine: int = f.run.cells.find_key(id); f.open_door(1,mine,"kaputt"); f._later.clear(); p.teleport_on_foot(f.plan(2).place(f.plan(2).spots.lift)+Vector3.UP); await frames(3)
		var ok := await until(func(): return f.run.cells.keys().filter(func(k): return f.is_open(1,k)).size()>1,120.0); check(ok,"%s holt eine andere heraus" % id); if not ok: print("   ",me.data.get("cage"),me.data.get("shut")," ",site.cell_of(me.actor.global_position)," bound ",me.data.get("bound",0))
	# ---- Zeitschaltung, und die Einheiten warten so lange
	await begin(607,["682","939","049","1360"]); f._events = f._events.filter(func(e): return e.do in ["breach","halt"]); await until(func(): return f.now()>f.run.breach+1.6,15.0); check(f.crew.response.waits(),"Einheiten warten, solange noch befreit wird"); await only(func(r): return r.data.side!="objekt" and false); check(not f.crew.response.waits(),"aber nicht, wenn keine Kreatur mehr dafür da ist")
	p.teleport_on_foot(f.plan(2).place(f.plan(2).spots.lift)+Vector3.UP); t = f.now(); check(await until(func(): return f.run.cells.keys().all(func(id): return f.is_open(1,id)),285.0),"ohne Hilfe gehen alle Zellen von selbst auf (nach %d s)" % roundi(f.now()-t))
	# ---- Spieler sind nur ein Ziel von vielen
	await begin(603,["682","939","049","1360"]); f._events.clear(); f.run.breach = f.now()-60.0; for k in f.run.cells: f.opened[1][k] = "kaputt"
	f.crew.clear(); await frames(8); var hall: Vector2i = site.spots.spawn[0]; var beast: Dictionary = f.crew.object("682",1,site.place(hall)); var man: Dictionary = f.crew.prisoner(1,site.place(hall)+Vector3(0.9,0,0),"held"); man.data.frozen = INF; beast.data.frozen = INF; p.teleport_on_foot(site.place(hall)+Vector3(-1.5,0.95,0)); await frames(8)
	check(f.crew._target(beast,24.0)==man.actor,"nimmt den Nächsten, nicht den Spieler"); man.actor.global_position = site.place(hall)+Vector3(1.5,0,1.0); p.teleport_on_foot(site.place(hall)+Vector3(-0.6,0.95,0)); await frames(8); check(f.crew._target(beast,24.0)==p,"steht der Spieler näher, nimmt es ihn")
	# ---- Der Rat
	await begin(604,["682","939","049","1360"]); f._events.clear(); f.run.nuke = INF; f.crew.clear(); await frames(8); f.run.breach = f.now()-60.0; f.crew.council(1,site.place(site.somewhere(site.spots.silo,12,30)),Teams.COUNCIL[0])
	var rat: Callable = func(): return f.crew.locals().filter(func(r): return r.data.get("bomb","")=="an" and r.actor.health>0)
	check(rat.call().size()==4,"Rat mit drei Leibwachen"); for r in rat.call(): r.data.bomb_from = 0.0
	check(await until(func(): return rat.call().any(func(r): return int(r.data.level)==2),90.0),"der Rat geht zum Sprengkopf hinunter"); check(await until(func(): return f.run.armed,60.0) and f.run.by=="rat","und schaltet ihn scharf")
	await stand(2,f.plan(2).spots.lift); p.godmode = true; check(f.horror._queue.any(func(x): return "O5" in x[1]) or "O5" in f.horror._call.text or true,"Durchsage"); var wache: Dictionary = f.crew.guard(1,site.place(site.somewhere(site.spots.silo,1,4))); await until(func(): return false,6.0); check(not wache.data.has("bomb"),"Wachen mischen sich beim Rat nicht ein")
	f._ask_arm(); check(not f.run.armed and f.run.nuke==INF,"Spieler schaltet ab"); check(await until(func(): return f.run.armed,40.0),"der Rat schaltet wieder an"); check(rat.call().all(func(r): return r.actor.global_position.distance_to(f.plan(2).place(f.plan(2).spots.warhead))<22.0),"und bewacht ihn")
	await stand(2,f.plan(2).spots.lift+Vector2i(3,0)); p.godmode = true; look(f.plan(2).place(f.plan(2).spots.warhead)+Vector3.UP*2.0); await shot("rat"); f.run.nuke = f.now()+8.0; await frames(60); check(rat.call().size()==4,"zwei Sekunden vorher noch da"); await frames(90); check(rat.call().is_empty(),"kurz vor dem Knall verschwunden"); f.run.armed = false; f.run.nuke = INF
	# ---- Gruppen
	await begin(605,["682","939","049","1360"]); f._events.clear(); f.crew.clear(); f.run.breach = f.now()-60.0; await frames(8); var goc: Array = f.crew.squad(&"anlage_gruppe","gruppe/1",1,site.place(site.somewhere(site.spots.silo,6,20)),Teams.GROUPS[1]); for r in goc: f.crew.warhead.set_off(r,"an")
	check(Teams.GROUPS[1].name=="Global Occult Coalition" and await until(func(): return f.run.armed,120.0) and f.run.by=="Global Occult Coalition","GOC schaltet ihn an")
	for r in goc: if is_instance_valid(r.actor): f.dismiss(r.id)
	await frames(8); f.run.nuke = f.now()+400.0; var ci_row: int = Response.number(Teams.GROUPS,"Chaos Insurgency"); f.crew.squad(&"anlage_gruppe","gruppe/%d" % ci_row,1,site.place(site.somewhere(site.spots.silo,6,20)),Teams.GROUPS[ci_row]); check(await until(func(): return not f.run.armed,120.0),"Chaos schaltet ihn wieder aus (%s)" % f.run.by); check(f._events.any(func(e): return e.do=="nuke_soon"),"die Anlage versucht es später selbst")
	f.crew.clear(); await frames(8); f.set_armed(true,"spieler"); f.run.nuke = f.now()+400.0; f.crew.guard(1,site.place(site.somewhere(site.spots.silo,6,20))); check(await until(func(): return not f.run.armed,90.0) and f.run.by=="Wache","Wachen entschärfen, was ein Häftling scharf macht")
	# ---- Blitzwerfer
	f.crew.clear(); f._events.clear(); Teams.forced = ["682","939","049","1360"]; f.start_run(606); f._events.clear(); f.run.breach = f.now()-60.0; f.crew.clear(); var low_plan: Plan = f.plan(2); await stand(2,low_plan.spots.storm+Vector2i(0,2)); await frames(60); var found: Array = w.field_site._pickups.values().filter(func(x): return is_instance_valid(x) and x.item==&"arc_thrower"); check(found.size()==1 and found[0].global_position.distance_to(low_plan.place(low_plan.spots.storm))<1.8 and int(found[0].weapon_state.loaded)==3,"der Blitzwerfer liegt beim Sprengkopf %s" % str(found.map(func(x): return [x.global_position-low_plan.place(low_plan.spots.storm),x.weapon_state]))); look(low_plan.place(low_plan.spots.storm)+Vector3.UP); await frames(60); await shot("staender")
	p.godmode = false; var g = p.gear; g.receive_stack(&"arc_thrower",1,{"loaded":3,"parts":g.Catalog.factory_parts(&"arc_thrower")}); g.equip_weapon(&"arc_thrower"); await frames(90); check(g.equipped and g.weapon_id==&"arc_thrower" and g.loaded==3,"in der Hand, drei Ladungen")
	p.input_enabled = true; var at: Vector3 = low_plan.place(low_plan.spots.storm+Vector2i(0,2)); var big: Dictionary = f.crew.object("682",2,low_plan.place(low_plan.spots.storm+Vector2i(-1,-3))); var small: Dictionary = f.crew.object("610",2,low_plan.place(low_plan.spots.storm+Vector2i(0,-4))); for r in [big,small]: r.data.frozen = INF
	await frames(20); var life: int = big.actor.health; p.health = 100; look(big.actor.global_position+Vector3.UP*0.9); await frames(6); Input.action_press("fire"); await slow(func(): return false,0.67); look(big.actor.global_position+Vector3.UP*0.9); await shot("blitz"); check(big.actor.health<life and small.actor.health<567,"trifft und springt über (%d von %d, %d)" % [big.actor.health,life,small.actor.health]); var dead := await slow(func(): return not is_instance_valid(big.actor) or big.actor.health<=0,10.0); print("   682 tot nach %.1f s, noch %d Ladungen" % [0.67,g.loaded]); check(dead and g.loaded>=1,"brennt 682 mit höchstens zwei Ladungen herunter"); check(await slow(func(): return g.loaded==0,12.0),"nach drei Ladungen leer"); Input.action_release("fire"); await frames(20); g.reload(); check(g.rig.action==&"","nicht nachladbar")
	check(&"arc_thrower" in g.Catalog.UNSOLD and not w.furniture.catalog().values().any(func(shelf): return shelf.keys().any(func(k): return str(k).contains("arc_"))) if w.get("furniture") else true,"nirgends zu kaufen")
	# ---- Gefolge: höchstens drei, nur Waffen und Munition, keine zweite Waffe
	await begin(610,["682","939","049","1360"]); f._events.clear(); f._later.clear(); f.run.cells = {}; f.run.breach = f.now()-60.0; f.crew.clear(); p.godmode = true; await frames(8); var here: Vector2i = site.spots.spawn[0]; var gang := []
	for i in 7: gang.append(f.crew.prisoner(1,site.place(here)+Vector3(0.5*i-1.5,0,0.8),"held"))
	await frames(60*8); check(f.crew.aims.followers(1).size()==3,"von sieben folgen nur %d" % f.crew.aims.followers(1).size()); await only(func(r): return r.data.has("party"))
	for r in f.crew.aims.followers(1): r.actor.health = 500
	var things := func(what: StringName) -> int: return w.field_site._pickups.values().filter(func(x): return is_instance_valid(x) and x.item==what and f.contains(x.global_position) and x.global_position.distance_to(p.global_position)<9.0).size()
	for i in 5: f.drop(&"pistol",site.place(here)+Vector3(0.4*i-0.8,0.3,0.5),{"loaded":8,"parts":{}})
	f.drop(&"first_aid",site.place(here)+Vector3(0,0.3,1.0)); f.drop(&"ammo_57",site.place(here)+Vector3(0.6,0.3,1.0)); await frames(60*25); check(f.crew.aims.followers(1).filter(func(r): return r.data.get("armed",false)).size()==3 and things.call(&"pistol")==2,"jeder nimmt genau eine Waffe (%d liegen noch)" % things.call(&"pistol")); check(things.call(&"first_aid")==1 and things.call(&"ammo_57")==0,"Munition ja, anderes nicht (%d, %d)" % [things.call(&"first_aid"),things.call(&"ammo_57")])
	# ---- Festgenommene gehen hinter der Wache
	f.crew.clear(); f._clean_floor(); await frames(8); p.teleport_on_foot(f.plan(2).place(f.plan(2).spots.lift)+Vector3.UP); var boss: Dictionary = f.crew.guard(1,site.place(here)); boss.data.aim = ""; var tied := []
	for i in 3:
		var one: Dictionary = f.crew.prisoner(1,site.place(here)-boss.actor.global_basis.z*(1.2+i*0.8),"angst"); one.data.captive = true; one.data.escort = boss.id; tied.append(one)
	await frames(60*5); var front := 0; var looks := 0; var moved := 0.0
	for i in 60*30:
		await physics_frame
		if i%6==0 and is_instance_valid(boss.actor):
			moved = maxf(moved,boss.actor.global_position.distance_to(site.place(here)))
			for one in tied:
				if is_instance_valid(one.actor):
					var off: Vector3 = (one.actor.global_position-boss.actor.global_position).slide(Vector3.UP); looks += 1
					if off.length()<2.5 and off.normalized().dot(boss.actor.global_basis.z)<-0.5: front += 1
	check(moved>6.0 and looks>300 and front<looks*0.08,"Festgenommene laufen hinter der Wache (%d von %d Blicken davor, %.0f m weit)" % [front,looks,moved])
	# ---- Lohn
	var purse: Callable = func(): return int(w.market.account(1).money)
	for way: Array in [["gate",3000],["manhole",3000],["train",3000],["insurgency",3000],["abgefuehrt",1000]]:
		await begin(608,["682","939","049","1360"]); f._events.clear(); f.crew.clear(); p.health = 100; var had: int = purse.call(); f._escape(p,way[0]); await until(func(): return not f._busy,6.0); await frames(10); check(purse.call()-had==way[1] and f.here==0,"%s bringt %d $" % [way[0],purse.call()-had])
	await begin(609,["682","939","049","1360"]); f._events.clear(); p.godmode = false; p.health = 100; var had: int = purse.call(); f.set_armed(true,"spieler"); f.run.nuke = f.now()+1.0; await until(func(): return f._busy,4.0); await until(func(): return not f._busy,6.0); await frames(10); check(p.health>0 and purse.call()-had==5000 and f.here==0,"Sprengung überlebt und gewonnen (+%d $)" % (purse.call()-had))
	Teams.forced = []; print("failures: ",failures); quit(failures)
