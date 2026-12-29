extends SceneTree
## Sechs Sterne: Panzer fahren vor, zielen mit Vorwarnung und schießen; nur Raketen zerstören sie.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current(); p.gear.rig._surface.hide()
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p.camera.make_current(); p.gear.rig._surface.show()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(8)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var road: Array = w.population.roads.travel.route(Vector2(-100,40),Vector2(60,40))
	var spot: Vector3 = w.population._ground(road[road.size()/2].at)
	p.teleport_on_foot(spot+Vector3.UP); await frames(60)
	var state: Dictionary = w.crime._state(1)
	w.crime._confirm(1,p.global_position)
	state.stars = 5; state.victims = 99; state.star_at = -100.0
	w.crime.killed(1,true,p.global_position)
	check(w.crime.wanted(1)==6,"sechster Stern")
	await frames(30); await shot("sterne")
	var t: Node3D = w.tanks
	for i in 1200:
		w.crime.spot(1,p.global_position)
		if not t.units.is_empty(): break
		await physics_frame
	check(not t.units.is_empty(),"Panzer rückt an")
	if t.units.is_empty(): quit(1); return
	var id: int = t.units.keys()[0]
	var unit: Dictionary = t.units[id]
	var start: Vector3 = unit.body.global_position
	print("Start ",start.distance_to(p.global_position)," m entfernt")
	var fired := false
	var warned := false
	var fly := 0
	for i in 60*60:
		w.crime.spot(1,p.global_position)
		if not t.units.has(id): break
		if unit.aim>=0.0 and not warned:
			warned = true
			await shot("zielt",unit.body.global_position+unit.barrel.global_basis*Vector3(-5,1.6,-9),unit.body.global_position+Vector3.UP*1.3)
		for q in w.ordnance._flying:
			# Es sind zwei Panzer unterwegs, nur der beobachtete zählt.
			if q.kind==&"tank" and unit.kick>0.0: fired = true
		if fired: break
		await physics_frame
	check(unit.body.global_position.distance_to(start)>5.0,"Panzer fährt (%.0f m)" % unit.body.global_position.distance_to(start))
	check(warned and fired,"erst Warnlicht, dann Schuss")
	await frames(9); await shot("schuss",unit.body.global_position+unit.barrel.global_basis*Vector3(6,2.5,-3),unit.body.global_position+unit.barrel.global_basis*Vector3(0,1.5,-9))
	var before: int = unit.health
	unit.body.set_meta("x",1)
	w.field_site._resolve_shot(1,p.global_position,Vector3.FORWARD,&"heavy_mg")
	check(unit.health==before,"Kugeln prallen ab")
	var cash: int = w.market.account(1).money
	check(unit.health>=1000,"viel Leben")
	for i in 8:
		w.ordnance.launch(1,&"rocket",unit.body.global_position+Vector3(0.3,14,0.3),Vector3(0.001,-1,0)); await frames(45)
	check(unit.wreck and w.market.account(1).money>=cash+1500,"sieben Raketen, dann ist er hin (+$1500)")
	await shot("wrack",unit.body.global_position+Vector3(7,4,7),unit.body.global_position+Vector3.UP)
	w.crime._state(1).stars = 0
	print("failures ",failures)
	quit(failures)
