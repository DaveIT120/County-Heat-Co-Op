extends SceneTree
## Eigenes Haus umbauen: Wände, Türen, Böden, Treppe auf die andere Seite. Mit -- shots: Bilder.
const Plan := preload("res://house_plan.gd")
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
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func walk(site: Node3D, path: Array) -> void:
	for at: Vector3 in path:
		for i in 240:
			var goal := site.to_global(at)
			var gap := (goal-p.global_position)*Vector3(1,0,1)
			if gap.length()<0.25: break
			p.velocity.x = gap.normalized().x*4.0; p.velocity.z = gap.normalized().z*4.0
			p.velocity.y -= 0.4
			p.move_and_slide()
			await physics_frame
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	p.appearance["id"] = "probe"
	w.market.accounts[1] = {"money":3000,"xp":0}
	var key := ""
	for name_of in w.city.estate_listings:
		var house: Node3D = w.city.get_node(NodePath(name_of))
		if house.get_meta("kind","")=="house" and not house.has_meta("stash_tier") and house.can_remodel(): key = name_of; break
	var site: Node3D = w.city.get_node(NodePath(key))
	w._receive_property_owners({key:{"id":"probe","name":"Test","color":Color.RED}})
	p.teleport_on_foot(site.front_door.to_global(Vector3(0,1,-1.4))); await frames(60)
	w.open_remodel(key); await frames(5)
	var ed: Control = w.plan_editor
	check(ed.visible and ed.plans.size()==site.storeys+1,"Editor offen, %d Etagen" % ed.plans.size())
	await shot("editor")
	ed.level = 0
	var plan: Dictionary = ed.plans[0]
	var before: int = plan.rooms.size()
	# Wand schieben
	var wall: Dictionary = plan.walls.filter(func(e): return Plan.movable(plan,e))[0]
	var middle: Vector2 = wall.from.lerp(wall.to,0.5)
	var axis := 0 if is_equal_approx(wall.from.x,wall.to.x) else 1
	var line: Dictionary = Plan.line_of(plan,wall)
	var span: Vector2 = Plan.limits(plan,line)
	var step := 0.5 if span.y-line.at>0.6 else -0.5
	ed.tool = "move"; ed.poke(middle)
	var goal := middle; goal[axis] += step
	ed.drag(goal); ed.poke(goal,false)
	check(ed.plans[0].walls.any(func(e): return e.has("a") and absf(e.from[axis]-snappedf(goal[axis],0.25))<0.02),"Wand verschoben")
	ed.undo(); plan = ed.plans[0]
	# Neue Wand
	var largest := 0
	for i in plan.rooms.size():
		if plan.rooms[i].use!="stairs" and plan.rooms[i].rect.get_area()>plan.rooms[largest].rect.get_area() or plan.rooms[largest].use=="stairs": largest = i
	var rect: Rect2 = plan.rooms[largest].rect
	ed.tool = "split"; ed._axis = 0 if rect.size.x>rect.size.y else 1
	ed.poke(rect.get_center()); plan = ed.plans[0]
	check(plan.rooms.size()==before+1 and Plan.problem(plan).is_empty(),"Zimmer geteilt, mit Tür")
	# Türen zu: nicht baubar
	ed._remember()
	for e in plan.walls:
		if e.has("a") and (e.a==plan.rooms.size()-1 or e.b==plan.rooms.size()-1): Plan.set_kind(e,"wall")
	ed._refresh()
	check(ed._build.disabled,"Zimmer ohne Tür lässt sich nicht bauen (%s)" % ed._info.text)
	ed.undo(); plan = ed.plans[0]
	ed.tool = "floor"; ed.use = "washroom"; ed.poke(plan.rooms[largest].rect.get_center())
	check(ed.plans[0].rooms[largest].use=="washroom","neuer Boden")
	ed._swap_stairs()
	check(ed.side==-1 and ed.plans.values().all(func(q): return Plan.valid(q,site.footprint)),"Treppe links, alle Etagen gültig")
	await shot("editor2")
	ed._apply(); await frames(10)
	check(site.plan_revision==1 and site.stair_side==-1 and w.market.account(1).money==2750,"umgebaut und bezahlt")
	check(site.generated_floor(0).rooms.size()==before+1,"neuer Grundriss im Haus")
	await frames(40)
	# Treppe hoch laufen
	var lane: float = site._stair_lane()
	var run: float = site.stair_run()
	check(lane<0.0,"Treppe liegt links")
	p.teleport_on_foot(site.to_global(Vector3(lane,1.05,run*0.5+0.9))); await frames(30)
	p.set_physics_process(false)
	await walk(site,[Vector3(lane,0,run*0.5),Vector3(lane,0,0),Vector3(lane,0,-run*0.5-0.8)])
	check(site.floor_for(p.global_position)==1,"die neue Treppe hoch gelaufen (%.2f)" % site.to_local(p.global_position).y)
	# Alte Treppe ist weg: dort ist oben Boden
	var space := w.get_world_3d().direct_space_state
	var over: Vector3 = site.to_global(Vector3(-lane,site.floor_height(1)+1.0,0))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(over,over+Vector3.DOWN*2.0,1))
	check(not hit.is_empty() and absf(site.to_local(hit.position).y-site.floor_height(1))<0.12,"wo die alte Treppe war, ist jetzt Boden")
	p.set_physics_process(true)
	if shots:
		var cam := Camera3D.new(); w.add_child(cam); cam.fov = 75; w.get_node("Interface").hide(); p.hud.hide(); p.gear.rig._surface.hide()
		for q in [["treppe",Vector3(lane+4.0,1.9,run*0.5+1.6),Vector3(lane,1.2,0)],["zimmer",Vector3(1.0,1.9,5.0),Vector3(5.0,1.0,2.0)],["oben",Vector3(lane+3.0,site.floor_height(1)+1.8,-run*0.5-1.0),Vector3(lane,site.floor_height(1),0)],["aussen",Vector3(-13,5,16),Vector3(0,2,0)]]:
			cam.look_at_from_position(site.to_global(q[1]),site.to_global(q[2])); cam.make_current(); await frames(40); await shot(q[0])
	var route: Array = site.pursuit_route(site.front_door.to_global(Vector3(0,0,3)),site.to_global(Vector3(2,site.floor_height(1)+0.1,3)))
	check(route.any(func(s): return s.get("stair",false) and site.to_local(s.p).x<0.0),"Polizei findet über die neue Treppe hoch")
	# Haus wieder her: alles wie vorher
	w._receive_property_owners({}); await frames(10)
	check(site.stair_side==1 and site.generated_floor(0).rooms.size()==before,"verkauft: ursprünglicher Grundriss")
	print("failures ",failures)
	quit(failures)
