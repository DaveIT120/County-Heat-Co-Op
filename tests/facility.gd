extends SceneTree
## Anlage im Spiel: Festnahme, Paket, Zelle, Ausbruch, Kreaturen, Einheiten, Beute, Flucht, Tod. "-- shots" macht Bilder.
const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var f: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_f_%s.png" % title)
	print("   ",title," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled = false
func stand(level: int, cell: Vector2i, yaw := 0.0) -> void:
	f._place(p,level,f.plan(level).place(cell)+Vector3.UP*0.95,yaw); await frames(20)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280,800); seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(30)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; f = w.facility; var g: Node = p.gear
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF
	# Vor dem Tor
	p.appearance = preload("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"}); w.starter.grant(1); await frames(5); print("   Zuhause ",f.address(1))
	g.receive_stack(&"light_carbine",1,{}); g.inventory.add(&"bandage",3); g.outfit[&"shirt"] = &"hawaiian_shirt"; g._outfit_changed()
	p.teleport_on_foot(f.gate.outside()); await frames(60); check(f.gate.door.distance_to(p.global_position)>20.0 and p.is_on_floor(),"Gate A steht in den Bergen, %.0f m hoch" % p.global_position.y)
	var way: Vector3 = f.gate.door-p.global_position; p._view_yaw = atan2(-way.x,-way.z); await frames(5); await shot("tor")
	p.teleport_on_foot(f.gate.door+(f.gate.get_meta("front") as Vector3)*8.0+Vector3.UP*0.6); p._view_yaw = atan2(-way.x,-way.z); await frames(90); check(f.gate._caught and not p.input_enabled,"wer davorsteht, wird festgenommen"); check(w.extras.of(&"anlage_wache").size()==4,"vier Wachen (%d)" % w.extras.of(&"anlage_wache").size()); await shot("festnahme")
	check(await until(func(): return f.here==1,25.0),"in der Zelle aufgewacht"); await frames(420); await shot("zelle")
	check(g.inventory.slots.is_empty() and g.outfit[&"shirt"]==&"d_shirt" and not g.equipped,"nur noch Häftlingskleidung %s %s %s" % [g.inventory.slots.map(func(s): return s.item),g.outfit,g.equipped]); var key: String = f.address(1); var parcels: Array = w.property_owners[key].get("parcels",[]); check(parcels.any(func(x): return x.has("pack")),"Paket ist nach Hause unterwegs")
	var site: Plan = f.plan(1); print("   Lage ",f.run.twists," Kreaturen ",f.run.objects," Ausgänge ",["manhole","train","gate"].filter(func(k): return site.spots.has(k))," Ereignisse ",f._events.map(func(e): return e.do))
	p.godmode = true; check(p.input_enabled,"man darf laufen"); check(await until(func(): return f.now()>f.run.breach+0.5,45.0) and site.doors.all(func(d): return d.kind!="zelle" or f.is_open(1,d.id)),"Ausbruch öffnet die Zellen"); check(f.horror._call.text.begins_with("ACHTUNG") or "stumm" in f.run.twists,"Durchsage"); await frames(30); await shot("ausbruch")
	# Türen
	f.crew.clear(); f.opened[1].clear(); var locked: Array = site.doors.filter(func(d): return d.kind=="karte" and int(d.card)==2); var door: Dictionary = locked[0]; await stand(1,door.cell-door.way); p.teleport_on_foot(site.place(door.cell)-Vector3(door.way.x,0,door.way.y)*1.5+Vector3.UP*0.95); await frames(10); var rows: Array = f.offers(p); check(not rows.is_empty() and "Stufe 2" in rows[0].text,"ohne Ausweis zu %s" % str(rows)); f.act(p,rows[0].id); await frames(5); check(not f.is_open(1,door.id),"bleibt zu"); g.receive_stack(&"card_3",1,{}); f.act(p,"door/%d" % door.id); await frames(40); check(f.is_open(1,door.id),"mit Ausweis offen")
	if shots:
		var seen := {}
		for i in site.rooms.size():
			if seen.has(site.kinds[i].kind): continue
			seen[site.kinds[i].kind] = true; var room: Rect2i = site.rooms[i]; var spot := site._near_floor(room.position+Vector2i.ONE); await stand(1,spot); var to := site.place(room.get_center())-p.global_position; p._view_yaw = atan2(-to.x,-to.z); await frames(25); await shot("raum_"+str(site.kinds[i].kind))
		for t in site.teslas: await stand(1,t[0]-t[1]); p._view_yaw = atan2(-float(t[1].x),-float(t[1].y)); await frames(20); await shot("tesla"); break
		for h in site.holes: await stand(1,h); p._view_yaw = atan2(-float(site.holes[h].x),-float(site.holes[h].y)); await frames(20); await shot("loch"); break
	# Kreaturen
	f.run.objects = []; f.crew.clear(); await frames(5); f._events.clear(); f._later.clear(); f.run.cells = {}; f.run.four = []; f.run.photo = false; f.run.listener = false; f.crew.response.reset(); var hall := Vector2i.ZERO
	for i in site.rooms.size():
		if site.kinds[i].kind in ["halt_a","lager","kantine","leer_a","halt_x"]: hall = site._near_floor(site.rooms[i].get_center()); break
	if hall==Vector2i.ZERO: hall = site._near_floor(site.rooms[0].get_center())
	for row in Teams.OBJECTS.filter(func(r): return not r.get("guest",false) and r.id!="939" and not r.id in load("res://facility/breeds.gd").IDS):
		f.crew.clear(); await frames(3); p.health = 100; p.godmode = false; f.run.hunt = 1.0; await stand(1,hall); var cell := site.somewhere(hall,2,3); var r: Dictionary = f.crew.object(row.id,1,site.place(cell)); r.data.stare = 0.0
		var to: Vector3 = r.actor.global_position-p.global_position; p._view_yaw = atan2(-to.x,-to.z); if row.id=="966": g.phone_switch = true
		await frames(30); await shot("k_"+str(row.id)); var still: Vector3 = r.actor.global_position
		if row.id=="173":
			await frames(60); check(r.actor.global_position.distance_to(still)<0.05,"173 steht still, solange man hinsieht"); p._view_yaw += PI
		if row.id=="096": await frames(70); check(r.data.get("rage",false),"096 merkt den Blick"); await frames(50); await shot("k_096_wach")
		if row.id in ["610","035","966","049"]:
			# Tödlich: mit Godmode zählt nur der Zugriff
			p.godmode = true; if row.id=="035": await stand(1,site.cell_of(r.actor.global_position)); p.teleport_on_foot(r.actor.global_position+Vector3(0.8,0.95,0)); await frames(12); var pick: Array = f.offers(p); check(not pick.is_empty() and "aufheben" in pick[0].text,"Maske liegt als Gegenstand da"); if not pick.is_empty(): f.act(p,pick[0].id)
			check(await until(func(): return r.actor.strike>0.0,22.0),"%s tötet bei Berührung" % row.name); await shot("k_%s_zugriff" % row.id)
		else:
			var start := p.global_position; var hit := await until(func(): return p.health<100 or p.tumbling() or p.global_position.distance_to(start)>12.0,22.0); check(hit,"%s erwischt einen (%d Leben)" % [row.name,p.health]); await frames(20)
		g.phone_switch = false; p.godmode = true; await frames(90)
	# Einheiten und Gruppen
	for entry: Array in [["unit",20],["unit",32],["group",9],["group",1],["group",7]]:
		f.crew.clear(); await frames(3); p.health = 100; await stand(1,hall); var list: Array = Teams.UNITS if entry[0]=="unit" else Teams.GROUPS; var row: Dictionary = list[entry[1]]
		var made: Array = f.crew.squad(&"anlage_einheit" if entry[0]=="unit" else &"anlage_gruppe","stiftung" if entry[0]=="unit" else "gruppe/1",1,site.place(site.somewhere(hall,2,3)),row); var to: Vector3 = made[0].actor.global_position-p.global_position; p._view_yaw = atan2(-to.x,-to.z); await frames(25); await shot("%s_%d" % entry); p.godmode = false; f.crew.aims.provoke(1,60.0); check(made.size()>=row.count[0]-1 and await until(func(): return p.health<100,16.0),"%s schießt (%d Mann)" % [row.name,made.size()]); p.godmode = true
	f.crew.clear(); f.crew.squad(&"anlage_gruppe","gruppe/0",1,site.place(hall),Teams.GROUPS[0],4); f.crew.squad(&"anlage_einheit","stiftung",1,site.place(site.somewhere(hall,2,3)),Teams.UNITS[0],3); var began: float = f.now(); check(await until(func(): return f.crew.locals().filter(func(r): return r.actor.health>0).size()<=4,60.0),"Fraktionen kämpfen gegeneinander (%.0f s)" % (f.now()-began))
	# Häftlinge mit eigenem Kopf
	f.crew.clear(); await frames(3); p.godmode = true; await stand(1,hall); var near := func(n: int) -> Vector3: return site.place(site.somewhere(hall,n,n+2))
	var thief: Dictionary = f.crew.prisoner(1,near.call(2),"gierig"); thief.data.itch = 1.0; for old in w.field_site._pickups.keys(): if str(old).begins_with("dropped_"): w.field_site._forget_pickup(old)
	f.drop(&"first_aid",near.call(1)); check(await until(func(): return thief.data.get("sack",[]).size()==1,40.0),"Dieb steckt Beute ein"); thief.actor.suffer(9999,thief.actor.global_position,1,0.2); await frames(10); check(w.field_site._pickups.values().any(func(x): return x.item==&"first_aid"),"und lässt sie im Tod fallen")
	f.crew.clear(); await frames(3); var hero: Dictionary = f.crew.prisoner(1,p.global_position+Vector3(0.8,-0.92,0.8),"held"); check(await until(func(): return hero.actor.global_position.distance_to(p.global_position)<4.6,14.0),"Helfer läuft mit")
	f.crew.clear(); await frames(3); var calm: Dictionary = f.crew.prisoner(1,near.call(1),"angst"); await frames(240); check(calm.actor.strike<=0.0 and not is_instance_valid(calm.data.get("foe")),"Unbewaffnete tun einem nichts"); f.crew.clear(); await frames(3); var mad: Dictionary = f.crew.prisoner(1,p.global_position+Vector3(1.5,-0.92,1.5),"wild"); check(await until(func(): return f.crew.locals().any(func(r): return r.actor.strike>0.0 or r.actor.armed),14.0),"Wilder greift an")
	f.crew.clear(); await frames(3); range(5).map(func(_n): return f.crew.prisoner(1,near.call(2),"wahn")); var open_before: int = f.opened[1].size(); check(await until(func(): return f.opened[1].size()!=open_before or f.now()<float(f.run.dark),50.0),"Verrückte drücken Knöpfe")
	f.crew.clear(); await frames(3); var exits: Array = ["manhole"].filter(func(k): return site.spots.has(k)); f.run.breach = f.now()-60.0
	if not exits.is_empty():
		var sly: Dictionary = f.crew.prisoner(1,site.place(site.somewhere(site.spots.manhole,2,3)),"schlau"); check(await until(func(): return not w.extras.all.has(sly.id),70.0),"Häftling findet den Gully und entkommt")
	f.crew.clear(); await frames(3); var seeker: Dictionary = f.crew.prisoner(1,site.place(site.spots.spawn[0]),"angst"); await frames(60*40); check(seeker.data.get("been",{}).size()>=6 or seeker.actor.health<=0 or not w.extras.all.has(seeker.id),"Häftling sucht (%d Ecken in 40 s)" % seeker.data.get("been",{}).size())
	f.crew.clear(); await frames(3); for old in w.field_site._pickups.keys(): if str(old).begins_with("dropped_"): w.field_site._forget_pickup(old)
	await stand(1,hall); var finder: Dictionary = f.crew.prisoner(1,near.call(2),"schlau"); finder.data.itch = 1.0; await frames(5); f.drop(&"pistol",finder.actor.global_position+Vector3(0,0.3,0),{"loaded":8,"parts":{}}); check(await until(func(): return f.crew.locals().any(func(r): return r.data.get("armed",false)),20.0),"Häftling hebt eine Waffe auf und hat sie in der Hand"); print("   danach: ",f.crew.locals().map(func(r): return [r.data.nature,r.look.sidearm,r.look.title]))
	f.crew.clear(); await frames(3); var guard: Dictionary = f.crew.guard(1,site.place(site.somewhere(hall,7,12))); var rat: Dictionary = f.crew.prisoner(1,near.call(1),"petze"); check(await until(func(): return rat.data.has("tattle"),14.0),"Petze verrät einen")
	# Flummi
	f.crew.clear(); await frames(3); f.crew.guard(1,site.place(hall)); f.crew.guard(1,site.place(site.somewhere(hall,1,2))); await frames(5); p.teleport_on_foot(site.place(site.spots.spawn[0])+Vector3.UP); w.ordnance.throw_item(1,&"flummi",site.place(hall)+Vector3.UP*1.4,Vector3(9,1,5)); check(await until(func(): return f.crew.locals().filter(func(r): return r.actor.health>0).size()<=1,12.5),"Flummi räumt den Raum %s" % str(f.crew.locals().filter(func(r): return r.actor.health>0).map(func(r): return [r.data.id,r.actor.health,r.actor.global_position.distance_to(site.place(hall))])))
	# Karte
	f.crew.clear(); await stand(1,hall); check(f.chart.share(1).x>=1 and f.chart.share(1).x<site.rooms.size(),"Karte deckt nur Betretenes auf (%d von %d)" % [f.chart.share(1).x,site.rooms.size()]); w.world_map.show_view(w.world_map.View.CANALS); w._show_panel(w.world_map); await frames(8); await shot("karte"); w._show_panel(null)
	# Silo und Hof
	f._place(p,2,f.plan(2).place(f.plan(2).spots.warhead)+Vector3.UP*0.95,-PI*0.5); await frames(40); check(f.here==2,"Silo"); await shot("silo"); g.receive_stack(&"card_4",1,{}); f.act(p,"arm"); await frames(5); check(f.run.armed and f.run.nuke-f.now()<91.0,"Sprengkopf scharf"); f.act(p,"arm"); await frames(3); check(not f.run.armed,"und wieder aus")
	f._place(p,3,f.plan(3).place(f.plan(3).spots.lift)+Vector3(2,0.95,0),-PI*0.5); await frames(40); check(f.here==3,"Hof"); await shot("hof")
	# Flucht: Beute bleibt
	g.receive_stack(&"flummi",1,{}); f._place(p,3,f.plan(3).place(f.plan(3).spots.exit+Vector2i.LEFT)+Vector3.UP*0.95,0.0); await frames(20); f.act(p,"exit"); check(await until(func(): return f.here==0,14.0) and g.inventory.count(&"flummi")==1,"entkommen, Beute behalten"); await frames(200); check(p.input_enabled and p.camera.environment==null,"draußen ist alles normal"); check(await until(func(): return not f.run.on,14.0) and f.crew.locals().is_empty(),"Anlage ist danach leer")
	# Paket
	for x in parcels: x.at = 0.0
	var house: Node3D = w.city.get_node(NodePath(key)); p.teleport_on_foot(house.front_door.to_global(Vector3(1.4,1.0,2.4))); await frames(90); await shot("paket"); w.furniture.begin(key); await frames(10); check(g.inventory.count(&"light_carbine")==1 and g.outfit[&"shirt"]==&"hawaiian_shirt","alles aus dem Paket zurück")
	# Zweiter Durchgang: anders, und wer stirbt, verliert alles
	var last: int = f.run.seed; f.enter(p); await frames(60); check(f.here==1 and int(f.run.seed)!=last,"neuer Grundriss"); g.receive_stack(&"flummi",1,{}); p.godmode = false; p.apply_damage(9999,p.global_position); await until(func(): return f.again.visible,5.0); f.again.choose("heim"); check(await until(func(): return p.health>0 and f.here==0,20.0) and g.inventory.count(&"flummi")<=1,"gestorben: zu Hause aufgewacht"); await frames(200); print("   dabei nach dem Tod: ",g.inventory.slots.map(func(s): return s.item))
	check(w.remains.state==0,"kein Totenkopf auf der Karte"); print("failures: ",failures); quit(failures)
