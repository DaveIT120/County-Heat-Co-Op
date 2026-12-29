extends SceneTree
## Ereignisse der offenen Welt: jedes einmal bis zum Ende.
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
var home: Vector3
func begin(type: String) -> Dictionary:
	for id in w.events.active.keys(): w.events._close(id)
	for id in w.alleys.scenes.keys(): w.alleys.remove(id)
	p.teleport_on_foot(home); await frames(4)
	var id := 0
	for i in 20:
		id = w.events.start(type,home)
		if id>0: break
	return w.events.active.get(id,{})
func to(record: Dictionary, gap := 1.2) -> void:
	var actor: Node3D = record.actor
	p.teleport_on_foot(actor.global_position-actor.global_basis.z*gap+Vector3.UP*0.95); await frames(6)
func over(event: Dictionary, good: bool, label: String, wait := 600) -> void:
	var done := await until(func(): return event.phase=="over",wait)
	check(done and event.get("good",false)==good,"%s (%s)" % [label,event.phase])
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(8)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF
	var spot: Array = w.city.infill.spots.filter(func(s): return s[4]=="bunt" and s[3]>3.0)[6]
	home = w.population._ground(Vector2(spot[0]+sin(spot[2])*1.5,spot[1]+cos(spot[2])*1.5))+Vector3.UP*0.95
	w.market.reward(1,2000,0,"Test")
	# Von allein
	w.events._wait = 0.5; p.teleport_on_foot(home)
	check(await until(func(): return w.events.active.size()==1,900),"entsteht von allein"); w.events._wait = INF
	# Überfall
	var before: int = w.world_xp.points
	var e: Dictionary = await begin("ueberfall")
	var thug: Dictionary = w.events._one(e,0); await until(func(): return is_instance_valid(thug.actor.body),200)
	await to(thug); check(await until(func(): return e.phase=="fight",120),"Räuber geht auf dich los")
	await shot("ueberfall",thug.actor.global_position+Vector3(2.6,1.8,2.6),thug.actor.global_position+Vector3.UP)
	thug.actor.receive_strike(80,p.global_position,1,1.0); await over(e,true,"Überfall verhindert")
	check(w.world_xp.points>=before+16,"Welt-XP bekommen")
	# Handtasche
	e = await begin("handtasche"); var thief: Dictionary = w.events._one(e,0)
	var start: Vector3 = thief.actor.global_position
	await to(thief,3.0); check(await until(func(): return e.phase=="run",120),"Dieb rennt los"); await frames(200)
	check(thief.actor.global_position.distance_to(start)>5.0,"kommt vom Fleck (%.0f m)" % thief.actor.global_position.distance_to(start))
	thief.actor.receive_strike(80,p.global_position,1,1.0); await over(e,true,"Handtasche zurück")
	# Schlägerei
	e = await begin("schlaegerei"); await to(w.events._one(e,0),1.0)
	check(w.events.offer(p).get("text","")=="Streit schlichten","schlichten möglich"); await shot("schlaegerei",Vector3(e.x,0,e.z)+Vector3(2.8,1.8,2.0),Vector3(e.x,0.9,e.z))
	for i in 8:
		if e.phase!="over": w.events.act(p); await frames(12)
	await over(e,true,"Streit geschlichtet")
	# Verletzter mit Verband
	e = await begin("verletzt"); await to(w.events._one(e,0),1.0); p.gear.receive_stack(&"bandage",1,{})
	await shot("verletzt",Vector3(e.x,0,e.z)+Vector3(1.8,1.6,2.4),Vector3(e.x,0.2,e.z))
	check(w.events.offer(p).get("text","")=="Verband anlegen","Verband anlegen möglich"); w.events.act(p); await over(e,true,"Verletztem geholfen")
	# Geld
	e = await begin("geldsack"); p.teleport_on_foot(Vector3(e.x,0.95,e.z)); await shot("geldsack",Vector3(e.x,0,e.z)+Vector3(2.4,2.0,2.4),Vector3(e.x,0.2,e.z)); await over(e,true,"Geldsack gefunden")
	# Händler
	e = await begin("haendler"); await to(w.events._one(e,0),1.4); var money: int = w.market.account(1).money
	check("kaufen" in str(w.events.offer(p).get("text","")),"Händler bietet an: %s" % w.events.offer(p).get("text","")); w.events.act(p); await over(e,true,"gekauft"); check(w.market.account(1).money==money-int(e.price),"Preis bezahlt")
	# Wettlauf gewonnen und verloren
	e = await begin("wettlauf"); await to(w.events._one(e,0),1.2); money = w.market.account(1).money
	w.events.act(p); await frames(120); check(e.phase=="race","Rennen läuft")
	p.teleport_on_foot(Vector3(e.gx,0.95,e.gz)); await over(e,true,"Wettlauf gewonnen"); check(w.market.account(1).money==money+50,"$50 gewonnen")
	e = await begin("wettlauf"); await to(w.events._one(e,0),1.2); w.events.act(p); await over(e,false,"Wettlauf verloren, Läuferin kommt an",3600)
	# Katze
	e = await begin("katze"); check(w.events._cats.has(e.id),"Katze sitzt irgendwo"); p.teleport_on_foot(Vector3(e.gx+1.0,0.95,e.gz)); await frames(5)
	await shot("katze",Vector3(e.gx,0,e.gz)+Vector3(0.9,0.8,1.0),Vector3(e.gx,0.2,e.gz))
	check(w.events.offer(p).get("text","")=="Horst hochheben","Katze hochheben"); w.events.act(p); await frames(4)
	check(e.phase=="carry" and not w.events._cats.has(e.id),"auf dem Arm"); await to(w.events._one(e,0),1.5); await over(e,true,"Horst ist wieder da")
	await frames(700); check(w.events.active.is_empty(),"alles aufgeräumt")
	print("failures: %d" % failures); quit(1 if failures else 0)
