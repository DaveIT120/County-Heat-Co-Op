extends SceneTree
## Altstadt: Häuser und Gassen zwischen den Straßen, Wege hindurch, nichts zugebaut. Mit -- shots: Bilder.
var failures := 0
var shots := false
var w: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 72; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	w.city.infill.hide(); for i in 4: await process_frame
	print("  ohne Altstadt: ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," / ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	w.city.infill.show(); for i in 4: await process_frame
	print("  ",title," Aufrufe ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," Dreiecke ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled = false
	cam.queue_free()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5)
	var began := Time.get_ticks_msec()
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	print("  Laden ",Time.get_ticks_msec()-began," ms")
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF
	var town: Node3D = w.city.infill
	check(town.houses.size()>2000,"%d Häuser in den Blocks" % town.houses.size())
	# Steht irgendwas in einem Haus?
	var space := w.get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); shape.shape = box; shape.collision_mask = 0xFFFFFFFF
	var clash := {}
	for house in town.houses:
		if town.houses.find(house) in town.GONE: continue
		box.size = Vector3(house[2]-0.3,1.8,house[3]-0.3)
		shape.transform = Transform3D(Basis(Vector3.UP,house[4]),Vector3(house[0],1.4,house[1]))
		for hit in space.intersect_shape(shape,8):
			if town.is_ancestor_of(hit.collider): continue
			var n: Node = hit.collider; var tag := str(n.name)
			while n.get_parent() and n.get_parent()!=w: n = n.get_parent(); tag = str(n.name)+"/"+tag
			clash[tag] = [house[0],house[1]]
	for tag in clash: print("   in Haus: ",tag," ",clash[tag])
	check(clash.size()<=1,"nichts steht in den Häusern (%d)" % clash.size())
	var stuck := 0
	for site in w.city.buildings:
		if site.get("front_door")==null: continue
		var out: Vector3 = site.to_global(Vector3(0,0.1,site.footprint.y*0.5+1.6))
		if site.has_meta("forecourt"): out = site.to_global(Vector3(3,0.1,site.footprint.y*0.5+11.5))
		if town.solid(Vector2i(floori(out.x),floori(out.z))): stuck += 1; print("   Tür: ",site.name)
	check(stuck==0,"jede Haustür ist frei")
	var spots: Array = w.city.buildings.filter(func(b): return str(b.name).begins_with("apartment_old"))
	check(spots.size()>=30 and spots.all(func(b): return b.uses_generated_rooms() and not b.generated_floor(0).is_empty()),"%d neue begehbare Häuser mit Zimmern" % spots.size())
	# Wege quer durch die Blocks
	var ok := 0; var bent := 0; var tested := 0; var longest := 0.0
	for i in 60:
		var a: Array = town.lamps[(i*37)%town.lamps.size()]; var b: Array = {}.get(0,[])
		for other in town.lamps:
			var gap := Vector2(a[0],a[1]).distance_to(Vector2(other[0],other[1]))
			if gap>25.0 and gap<60.0: b = other; break
		if b.is_empty(): continue
		var from := Vector2(a[0]+sin(a[2])*1.3,a[1]+cos(a[2])*1.3); var to := Vector2(b[0]+sin(b[2])*1.3,b[1]+cos(b[2])*1.3)
		tested += 1; await frames(1)
		town._calls = 0; town._routed = Engine.get_physics_frames(); var t := Time.get_ticks_usec(); var way: PackedVector2Array = town.route(from,to); longest = maxf(longest,(Time.get_ticks_usec()-t)/1000.0)
		var last := from; var free := true
		for q in way+PackedVector2Array([to]): free = free and town.clear(last,q); last = q
		if not free and tested<12: print("   ",from," ",way," ",to)
		ok += int(free); bent += int(way.size()>0)
	print("  längste Suche %.1f ms" % longest)
	check(ok>=tested*0.88 and bent>10,"Wege durch die Gassen: %d von %d, davon %d um Ecken" % [ok,tested,bent])
	# Jemand läuft wirklich hindurch
	var home: Node3D = spots[3]; var start: Vector3 = home.to_global(Vector3(0,0.1,home.footprint.y*0.5+2.0)); var back: Vector3 = home.to_global(Vector3(0,0.1,-home.footprint.y*0.5-1.6))
	p.teleport_on_foot(start+Vector3(0,0.95,0)+home.global_basis.z*3.0); await frames(30)
	var walker: Dictionary = w.extras.spawn(&"probe",start,0.0,{"title":"Test","seed":4}); var arrived := [false]
	w.extras.brains[&"probe"] = func(r,d): arrived[0] = w.extras.go(r,d,back,3.0,"Test") or arrived[0]
	for i in 1500:
		if arrived[0]: break
		await physics_frame
	check(arrived[0],"Fußgänger kommt hinter das Haus")
	if shots:
		var l: Array = town.lamps[300]
		for i in [300,520,90]:
			l = town.lamps[i]
			var at := Vector3(l[0]+sin(l[2])*1.2,1.65,l[1]+cos(l[2])*1.2); var side := Vector3(cos(l[2]),0,-sin(l[2]))
			p.teleport_on_foot(at); await frames(40)
			await shot("gasse%d" % i,at-side*3.0,at+side*6.0)
		var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[120]
		var road := Vector3(f.point.x,1.7,f.point.y); var along := Vector3(-f.normal.y,0,f.normal.x)
		p.teleport_on_foot(road); await frames(60)
		await shot("strasse",road,road+along*10.0)
		await shot("gegenueber",road-Vector3(f.normal.x,0,f.normal.y)*4.0,road+Vector3(f.normal.x,0,f.normal.y)*10.0+Vector3.UP*2)
		await shot("oben",road+Vector3(-60,62,60),road+Vector3(40,0,-40))
		await shot("fern",road+Vector3(-60,130,160),road+Vector3(100,0,-250))
		w.clock.set_period("night"); await frames(120)
		l = town.lamps[300]; var at := Vector3(l[0]+sin(l[2])*1.2,1.65,l[1]+cos(l[2])*1.2); var side := Vector3(cos(l[2]),0,-sin(l[2]))
		p.teleport_on_foot(at); await frames(60)
		await shot("nacht",at-side*3.0,at+side*6.0)
		p.teleport_on_foot(road); await frames(60)
		await shot("nachtstrasse",road,road+along*10.0)
	print("failures ",failures); quit(failures)
