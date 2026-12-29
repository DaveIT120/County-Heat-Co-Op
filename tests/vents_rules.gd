extends SceneTree
## Regeln der Lüftung: abschrauben, verschweißte Gitter, Lärm, Sensor, Ventilator, Reizgas.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var v: Node3D
const Plan := preload("res://vent_plan.gd")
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
func calm() -> void:
	w.crime._state(1).stars = 0; w.crime.put_on_mask(1); v._crawlers.clear(); w.security._alarms.clear(); w.population._pending_units.clear()
func own(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/g_%s.png" % title)
	RenderingServer.render_loop_enabled = false
## Durch das Hindernis kriechen, von a nach b.
func through(site: Node3D, level: int, h: Dictionary, fast := false) -> void:
	var a: Vector3 = v.point(site,level,h.a); var b: Vector3 = v.point(site,level,h.b); var way := (b-a).normalized(); var middle := (a+b)*0.5
	p.teleport_on_foot(middle-way*0.75+Vector3.UP*0.92); p._view_yaw = atan2(-way.x,-way.z); await frames(3)
	if fast: Input.action_press("fly_boost")
	Input.action_press("move_forward")
	await until(func(): return (p.global_position-middle).dot(way)>0.6,3.0)
	Input.action_release("move_forward"); Input.action_release("fly_boost")
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; v = w.vents; v._flank = INF
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF
	w.crime.put_on_mask(1); p.godmode = true
	var welded := 0; var none := 0; var sensors := 0; var fans := 0; var easy := 0; var site: Node3D = null; var index := -1; var total := 0
	for s in w.city.buildings:
		if not Plan.has(s): continue
		total += 1
		for level in s.storeys+1:
			var list: Array = Plan.spots(s,level); var open := 0; var low := 0
			for i in list.size():
				welded += int(Plan.welded(s,level,i)); low += int(list[i].low); open += int(list[i].low and not Plan.welded(s,level,i))
			none += int(low>0 and open==0)
			var h: Array = Plan.hazards(s,level); sensors += h.filter(func(x): return x.kind=="sensor").size(); fans += h.filter(func(x): return x.kind=="fan").size()
			if s.profile.difficulty<3.4: easy += h.size()
		if not site and s.storeys>=1 and s.storeys<4 and Plan.hazards(s,0).size()>=2 and s.profile.difficulty<7.5:
			var spots: Array = Plan.spots(s,0)
			for i in spots.size():
				if spots[i].low and not spots[i].outside and not Plan.welded(s,0,i): site = s; index = i
	print("  %d Häuser: %d verschweißt, %d Sensoren, %d Ventilatoren" % [total,welded,sensors,fans])
	check(welded>40 and none==0,"wertvolle Zimmer verschweißt, ein Einstieg bleibt"); check(sensors>50 and fans>20 and easy==0,"Hindernisse nur in besseren Häusern")
	# Abschrauben
	var pose: Transform3D = site.global_transform*Plan.pose(site,0,Plan.spots(site,0)[index])
	p.teleport_on_foot(Vector3(pose.origin.x,site.global_position.y+1.0,pose.origin.z)+pose.basis.z*1.0); await frames(90); p._view_yaw = atan2(pose.basis.z.x,pose.basis.z.z); p.camera.rotation.x = -0.5; await frames(20); calm()
	check(v.offers(p).any(func(r): return r.text=="Gitter abschrauben"),"Gitter ist fest"); v.perform(p,"enter"); await frames(100); check(v.act.get("kind")=="screw","schraubt noch"); await own("schrauben")
	v._leave_act(); check(v.act.is_empty() and v.loose.is_empty(),"abbrechen geht"); var began: float = w.clock.seconds(); v.perform(p,"enter")
	check(await until(func(): return v.inside(p.global_position) and v.act.is_empty(),8.0),"nach %.1f s drin" % (w.clock.seconds()-began)); check(w.clock.seconds()-began>5.0 and v.loose.size()==1,"dauert und bleibt danach lose")
	# Tempo und Lärm
	var h: Array = Plan.hazards(site,0); w.power.out[String(site.name)] = 1; await frames(20)
	for fast in [false,true]:
		calm(); var heard := 0; await through(site,0,h[0],fast); var pace: float = v._crawlers[1].pace; print("  Tempo ",pace)
		check((v._crawlers[1].noise>-0.7 and v._crawlers[1].noise!=0.0 and pace>1.0 if fast else v._crawlers[1].noise<=0.0),"schnell ist laut" if fast else "ruhig ist leise")
	w.power.out.clear()
	var sensor: Dictionary = h.filter(func(x): return x.kind=="sensor")[0]; var fan: Dictionary = h.filter(func(x): return x.kind=="fan")[0]
	calm(); await until(func(): return not v.hazard_on(site,0,sensor),6.0); await through(site,0,sensor); check(w.crime.wanted(1)==0,"Sensor: in der Pause unbemerkt")
	await until(func(): return not v.hazard_on(site,0,sensor),6.0); await until(func(): return v.hazard_on(site,0,sensor),6.0); await through(site,0,sensor); check(w.crime.wanted(1)>0,"Sensor: sonst Alarm")
	var mid: Vector3 = v._hazard_at(site,0,sensor); var out: Vector3 = (v.point(site,0,sensor.b)-v.point(site,0,sensor.a)).normalized()
	calm(); p.teleport_on_foot(mid-out*0.85+Vector3.UP*0.92); p._view_yaw = atan2(-out.x,-out.z); p.camera.rotation.x = -0.1; await frames(20); await until(func(): return v.hazard_on(site,0,sensor),6.0); await frames(5); await own("sensor")
	check(v.offers(p).any(func(r): return r.id=="cut"),"Kappen wird angeboten"); v.perform(p,"cut"); check(await until(func(): return v.act.is_empty(),4.0),"gekappt"); await until(func(): return fposmod(w.clock.seconds()+sensor.id*1.7,4.6)<0.3,6.0); check(not v.hazard_on(site,0,sensor),"Sensor ist aus")
	p.godmode = false; p.health = 100; await until(func(): return not v.hazard_on(site,0,fan),6.0); await through(site,0,fan); check(p.health==100,"Ventilator steht: durch")
	await until(func(): return v.hazard_on(site,0,fan),6.0); mid = v._hazard_at(site,0,fan); out = (v.point(site,0,fan.b)-v.point(site,0,fan.a)).normalized(); await through(site,0,fan); check(p.health<100 and p.health>50,"läuft er, tut es weh (%d)" % p.health)
	p.teleport_on_foot(mid-out*0.9+Vector3.UP*0.92); p._view_yaw = atan2(-out.x,-out.z); await frames(30); await own("ventilator")
	# Reizgas
	calm(); p.health = 100; w.crime._confirm(1,v.surface(p.global_position)); var cops := []
	for i in 2:
		var cop := CharacterBody3D.new(); cop.set_script(load("res://tests/dummy_cop.gd")); w.add_child(cop); cop.global_position = v.surface(p.global_position)+Vector3(i*2,0,12); cops.append(cop)
	var unit := {"crew":cops}; v.set_script(v.get_script()) if false else null
	w.population._dispatches.append({"crew":cops,"car":null,"role":"police","peer":99}); w.population.set_physics_process(false)
	check(v._cops_near(v.surface(p.global_position),40.0)>=2,"Polizei steht am Haus"); await frames(60*12); check(p.health==100,"erst die Warnung"); await frames(60*9); check(p.health<100,"dann Reizgas (%d)" % p.health)
	w.population._dispatches.clear()
	print("failures: %d" % failures); quit(failures)
