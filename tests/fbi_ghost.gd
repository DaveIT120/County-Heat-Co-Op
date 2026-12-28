extends SceneTree
## Schatten des FBI: kommt aus der Lüftung, tritt um, prügelt, zwingt in den Faustkampf, schießt gedämpft.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
const Plan := preload("res://vent_plan.gd")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); var before := root.get_camera_3d(); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	before.make_current(); cam.queue_free()
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func star() -> void:
	w.crime._confirm(1,p.global_position); w.crime._state(1).next_dispatch = 1e9; w.population._pending_units.clear()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.vents._flank = INF; w.fbi._wait = INF
	# Draußen: Sprungtritt
	var spot: Dictionary = w.characters.sidewalk(Vector2(p.global_position.x,p.global_position.z)); p.teleport_on_foot(spot.at+Vector3.UP*0.95); await frames(30); star()
	var side: Vector3 = Vector3(spot.direction.x,0,spot.direction.y).normalized()
	var agent: Dictionary = w.fbi.spawn(w.population._ground(Vector2(p.global_position.x,p.global_position.z)+Vector2(side.x,side.z)*9.0),p); var actor: Node3D = agent.actor
	check(actor.uniform and actor.health==150 and actor.response_uniform=="ghost","Schatten steht da"); await frames(10); actor.rotation.y = 0; await shot("schatten",actor.global_position+Vector3(0.6,1.5,-1.9),actor.global_position+Vector3.UP*1.05)
	var leapt := await until(func(): star(); return agent.data.has("leap"),12.0); check(leapt,"springt"); await frames(18); await shot("sprung",(actor.global_position+p.global_position)*0.5+side.cross(Vector3.UP)*3.4+Vector3.UP*0.6,(actor.global_position+p.global_position)*0.5+Vector3.UP*0.2)
	check(await until(func(): return w.tumble.active(1),1.5),"Spieler fliegt als Ragdoll"); await frames(20); await shot("ragdoll",(actor.global_position+p.global_position)*0.5+side.cross(Vector3.UP)*3.6+Vector3.UP*1.2,(actor.global_position+p.global_position)*0.5+Vector3.UP*0.2)
	p.godmode = false; p.health = 100; agent.data.beat = 0.0; var low := [100]; print("  Abstand ",actor.global_position.distance_to(p.global_position)," ",agent.data)
	check(await until(func(): low[0] = mini(low[0],p.health); return not w.tumble.active(1),9.0) ,"steht wieder auf"); check(low[0]<100,"tritt auf den Liegenden ein (%d)" % low[0]); p.godmode = true
	check(await until(func(): return w.brawl.fights.has(1) and w.brawl.fights[1].foe==actor and not w.brawl.mine(),3.0),"prügelt weiter, der Spieler bleibt frei"); await frames(50); await shot("kampf",(actor.global_position+p.global_position)*0.5+side.cross(Vector3.UP)*3.2+Vector3.UP*0.7,(actor.global_position+p.global_position)*0.5+Vector3.UP*0.3)
	# Arm: zwei Treffer
	w.brawl._end(1,""); var bit := 0
	actor.wound_power = 1; actor.wound_point = actor.to_global(Vector3(0.27,1.1,0)); actor.suffer(20,p.global_position,1); check(actor.lost_arms==0,"erster Armtreffer hält"); actor.wound_point = actor.to_global(Vector3(0.27,1.1,0)); actor.suffer(20,p.global_position,1); check(actor.lost_arms!=0,"zweiter reißt ihn ab (Leben %d)" % actor.health)
	w.extras.remove(agent.id); await frames(5)
	# Aus der Ferne, kein Herankommen: gedämpfter Schuss
	agent = w.fbi.spawn(w.population._ground(Vector2(p.global_position.x,p.global_position.z)+Vector2(side.x,side.z)*20.0),p); p.godmode = false; p.health = 100; agent.data.kick = INF
	check(await until(func(): star(); return p.health<100,16.0),"schießt gedämpft, wenn er nicht herankommt"); p.godmode = true; w.extras.remove(agent.id)
	# Im Haus: aus der Lüftung
	var home: Node3D = null
	for s in w.city.buildings:
		if Plan.has(s) and s.get_meta("kind")=="house" and s.storeys>=1: home = s; break
	var rooms: Array = home.generated_floor(0).rooms.filter(func(r): return r.use!="stairs"); var mid: Vector2 = rooms[0].rect.get_center(); p.teleport_on_foot(w.extras.fit(home.to_global(Vector3(mid.x,0.08,mid.y)),home)+Vector3.UP*0.95); await frames(120); star(); w.crime._state(1).escape_until = 0.0
	agent = w.fbi.send(p); check(not agent.is_empty() and w.vents.inside(agent.actor.global_position),"kommt durch die Lüftung")
	check(await until(func(): star(); return not w.vents.inside(agent.actor.global_position),60.0),"steigt ins Zimmer"); check(await until(func(): star(); return w.tumble.active(1) or w.brawl.fights.has(1),25.0),"greift im Haus an"); if is_instance_valid(agent.actor): print("  ",home.to_local(agent.actor.global_position)," Spieler ",home.to_local(p.global_position)," ",agent.data," nav ",agent.actor.nav_blocked," sicht ",w.extras.sees(agent.actor,p,30,true)," ",agent.label); w.extras.remove(agent.id); w.brawl._end(1,""); await until(func(): return not w.tumble.active(1),9.0)
	# Spieler im Haus, Schatten draußen: nimmt den Einstieg
	p.teleport_on_foot(home.to_global(Vector3(0,home.floor_height(1)+1.0,0))); await frames(60); seed(1)
	agent = w.fbi.spawn(w.population._ground(Vector2(home.front_door.to_global(Vector3(0,0,6)).x,home.front_door.to_global(Vector3(0,0,6)).z)),p); var crept := [false]
	check(await until(func(): star(); crept[0] = crept[0] or w.vents.inside(agent.actor.global_position); return crept[0] and not w.vents.inside(agent.actor.global_position) or w.tumble.active(1),90.0) and crept[0],"klettert von selbst in die Lüftung")
	# Ohne Stern verschwindet er
	w.crime._state(1).stars = 0; check(await until(func(): return w.extras.of(&"fbi_ghost").is_empty(),20.0),"ohne Stern verschwindet er")
	print("failures: %d" % failures); quit(failures)
