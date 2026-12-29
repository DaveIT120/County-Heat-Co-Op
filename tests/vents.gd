extends SceneTree
## Lüftung: Netz zu jedem Haus, hinein, hinausschauen, springen, Rampe, Beamter im Schacht.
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
func own(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60): 
		if test.call(): return true
		await physics_frame
	return test.call()
func go(site: Node3D, to: Vector3i, seconds := 60.0) -> bool:
	var v: Node3D = w.vents; var level: int = v.level_at(site,p.global_position); var n: Vector2i = v.nearest_node(site,level,p.global_position)
	var path: Array = v.route(site,Vector3i(n.x,n.y,level),to)
	Input.action_press("move_forward"); var at := 0; var ok := false
	for i in int(seconds*60):
		if at>=path.size(): ok = true; break
		var there: Vector3 = v.point(site,path[at].z,Vector2i(path[at].x,path[at].y)); var gap := there-p.global_position; gap.y = 0
		if gap.length()<0.14: at += 1; continue
		p._view_yaw = atan2(-gap.x,-gap.z); await physics_frame
	Input.action_release("move_forward"); await frames(4)
	if not ok: print("  steckt bei ",at,"/",path.size()," ",site.to_local(p.global_position)," nach ",path[mini(at,path.size()-1)] if not path.is_empty() else "kein Weg"," Ziel ",site.to_local(v.point(site,path[mini(at,path.size()-1)].z,Vector2i(path[mini(at,path.size()-1)].x,path[mini(at,path.size()-1)].y))) if not path.is_empty() else "")
	if not ok:
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = p.collider.shape; q.collision_mask = p.collision_mask; q.exclude = [p.get_rid()]
		print("   Maske ",p.collision_mask," Tempo ",p.velocity," Kapsel ",p.collider.shape.height," ",p.collider.position," boden ",p.is_on_floor())
		for s in [0.1,0.2,0.4]:
			var g: Vector3 = (v.point(site,path[at].z,Vector2i(path[at].x,path[at].y))-p.global_position).slide(Vector3.UP).normalized()
			q.transform = p.collider.global_transform.translated(g*s+Vector3.UP*s*1.1)
			for h in root.world_3d.direct_space_state.intersect_shape(q,6): print("   ",s," trifft ",h.collider," ",h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape)).position," ",h.collider.shape_owner_get_owner(h.collider.shape_find_owner(h.shape)).shape.size," ",h.collider.position)
		for i in p.get_slide_collision_count(): print("   an ",p.get_slide_collision(i).get_normal()," ",p.get_slide_collision(i).get_position()-v.nets.values()[0].root.global_position)
	return ok
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.vents._flank = INF
	var v: Node3D = w.vents
	# Netze aller großen Häuser und einer Auswahl der kleinen
	var lonely := 0; var none := 0; var total := 0; var outer := 0; var grills := 0; var stuck := 0; var began := Time.get_ticks_usec()
	var list: Array = w.city.buildings.filter(func(s): return Plan.has(s))
	var town: Node3D = w.city.infill
	for i in range(0,town.houses.size(),19):
		var row: Node3D = town.open(w.city,i,w.clock.layout_epoch())
		if Plan.has(row): list.append(row)
	for site in list:
		total += 1; var low := 0
		for level in site.storeys+1:
			var plan: Dictionary = Plan.level(site,level); grills += plan.grills.size()
			low += plan.grills.filter(func(g): return g.spot.low).size(); outer += plan.grills.filter(func(g): return g.spot.outside).size()
			lonely += int(plan.grills.is_empty())
			for g in plan.grills: pass
		var a: Vector2i = Plan.level(site,0).nodes.keys()[0]; 
		for g in Plan.level(site,site.storeys).grills:
			if v.route(site,Vector3i(a.x,a.y,0),Vector3i(g.node.x,g.node.y,site.storeys)).is_empty() and Vector3i(a.x,a.y,0)!=Vector3i(g.node.x,g.node.y,site.storeys): stuck += 1; print("  kein Weg ",site.name," ",site.footprint," ",site.storeys)
		none += int(low==0)
	print("  %d Häuser, %d Gitter, %d außen, %d Etagen ohne Gitter, %d Häuser ohne Einstieg, %.2f ms je Haus" % [total,grills,outer,lonely,none,(Time.get_ticks_usec()-began)/1000.0/total])
	check(stuck==0 and total>100,"alle Netze zusammenhängend"); check(none<total/10 and outer>total/8,"Einstiege innen und manchmal außen")
	# Hinein
	var site: Node3D = null; var spot := {}; var index := 0
	for s in w.city.buildings:
		if not Plan.has(s) or s.storeys<1 or s.storeys>3: continue
		var spots: Array = Plan.spots(s,0)
		for i in spots.size():
			if spots[i].low and not spots[i].outside and s.get_meta("kind")=="house": site = s; spot = spots[i]; index = i
		if site: break
	print("  Haus ",site.name," ",site.footprint," ",site.storeys)
	var pose: Transform3D = site.global_transform*Plan.pose(site,0,spot)
	p.teleport_on_foot(Vector3(pose.origin.x,site.global_position.y+1.0,pose.origin.z)+pose.basis.z*1.0); await frames(90)
	p._view_yaw = atan2(pose.basis.z.x,pose.basis.z.z); p.camera.rotation.x = -0.5; await frames(25); await own("gitter")
	check(p.gear._options.any(func(r): return r.id==&"vent:enter"),"Lüftung wird angeboten (%s)" % [p.gear._options.map(func(r): return r.id)])
	p._set_third_person(true); var cam := Camera3D.new(); w.add_child(cam); var side := pose.basis.x*1.7+pose.basis.z*1.5+Vector3.UP*1.0
	v.loose["%s/0/%d" % [site.name,index]] = true; w.power.out[String(site.name)] = 1
	v.perform(p,"enter"); check(v.acting(1),"kriecht los"); await frames(36)
	if shots: cam.look_at_from_position(pose.origin+side,pose.origin); cam.make_current(); await own("hinein1"); await frames(22); await own("hinein2"); cam.look_at_from_position(pose.origin-pose.basis.z*1.6+Vector3.UP*1.2+pose.basis.x*0.7,pose.origin); await own("andere_seite"); p.third_person_camera.make_current()
	p._set_third_person(false)
	check(await until(func(): return v.inside(p.global_position) and v.act.is_empty(),4.0),"ist im Schacht"); await frames(30)
	check(p.is_on_floor() and p.prone>0.9 and v.nets.size()==1,"liegt auf dem Blech"); check(v.whereabouts(p).distance_to(pose.origin)<4.5 and site.inside_footprint(v.whereabouts(p),0.0),"Ort im Haus stimmt"); await own("schacht")
	check(w.city.nearest_building(p.global_position,2.0)==site,"Haus bleibt bekannt"); await frames(60)
	# Zu einem oberen Gitter
	var top := {}
	for g in Plan.level(site,0).grills: if not g.spot.low: top = g
	if top.is_empty(): top = Plan.level(site,0).grills[-1]
	check(await go(site,Vector3i(top.node.x,top.node.y,0)),"kriecht zum Gitter"); await own("gang"); await frames(10)
	check(p.gear._options.any(func(r): return r.id==&"vent:peek"),"Gitter wird angeboten")
	v.perform(p,"peek"); await frames(20); check(root.get_camera_3d()==v._camera and is_instance_valid(site.ground_room),"schaut ins Zimmer"); await own("blick")
	v._leave_act(); await frames(3); check(root.get_camera_3d()==p.camera and v.inside(p.global_position),"bleibt im Schacht")
	# Rampe
	var up: Dictionary = Plan.ramp(site,0); check(await go(site,Vector3i(up.foot.x,up.foot.y,0)),"zur Rampe"); p.camera.rotation.x = 0.1; var d: Vector3 = v.point(site,1,up.top)-p.global_position; p._view_yaw = atan2(-d.x,-d.z); await frames(4); await own("rampe")
	check(await go(site,Vector3i(up.top.x,up.top.y,1)),"Rampe hinauf"); check(v.level_at(site,p.global_position)==1,"eine Etage höher")
	await frames(20); if shots: w.minimap.scale = Vector2(2.6,2.6); w.minimap.position = Vector2(300,20); await own("karte"); w.minimap.scale = Vector2.ONE
	check(is_instance_valid(site.loaded_rooms.get(0)) or await until(func(): return is_instance_valid(site.loaded_rooms.get(0)),3.0),"Zimmer oben sind geladen")
	var above: Dictionary = Plan.level(site,1).grills[0]; check(await go(site,Vector3i(above.node.x,above.node.y,1)),"zum Gitter im ersten Stock"); v.perform(p,"peek"); await frames(20); await own("blick_oben")
	v.climb_out(); check(await until(func(): return v.act.is_empty() and not v.inside(p.global_position),4.0),"springt ins Zimmer"); await frames(60)
	check(p.is_on_floor() and site.floor_for(p.global_position)==1 and site.inside_footprint(p.global_position,0.0),"steht im ersten Stock %s" % site.to_local(p.global_position)); print("  Kamera ",site.to_local(root.get_camera_3d().global_position)," ",root.get_camera_3d().get_path()," Etage ",site.loaded_rooms.keys()); await own("unten_gelandet")
	# Hinaus durch ein unteres Gitter
	var low := {}
	for g in Plan.level(site,1).grills: if g.spot.low: low = g
	p.teleport_on_foot(v.point(site,1,low.node)+Vector3.UP*0.92); await frames(30); p._set_third_person(true); v.perform(p,"peek"); await frames(20); v.climb_out()
	var lp: Transform3D = site.global_transform*Plan.pose(site,1,low.spot); cam.look_at_from_position(lp.origin+lp.basis.x*1.5+lp.basis.z*2.2+Vector3.UP*0.9,lp.origin+lp.basis.z*0.5); await frames(48)
	if shots: cam.make_current(); await own("hinaus")
	check(await until(func(): return v.act.is_empty() and not v.inside(p.global_position),4.0) and site.floor_for(p.global_position)==1,"kriecht unten heraus"); p._set_third_person(false); p.camera.make_current(); await frames(30)
	# Beamter kriecht
	w.crime._confirm(1,p.global_position); w.crime._state(1).next_dispatch = 1e9; w.population._pending_units.clear(); await frames(5)
	var cop: Dictionary = v._send_flanker(true); check(not cop.is_empty() and v.inside(cop.actor.global_position),"Streife ist in der Lüftung")
	check(await until(func(): w.crime._confirm(1,p.global_position); return not v.inside(cop.actor.global_position),60.0),"kommt aus einem Gitter"); await frames(3)
	if shots:
		var o: Vector3 = cop.actor.global_position; var f: Vector3 = -cop.actor.global_basis.z
		for k in 6:
			cam.look_at_from_position(o+f*2.6+f.cross(Vector3.UP)*1.6+Vector3.UP*1.5,o+f*0.6+Vector3.UP*0.5); cam.make_current(); print("  Streife ",site.to_local(cop.actor.global_position)," ",cop.actor.low," ",cop.actor.body.prone," dreh ",cop.actor.global_basis.z," sicht ",cop.actor.body.visible," ",cop.actor.visible); await own("streife%d" % k); await frames(9)
		p.camera.make_current()
	await frames(90); check(site.floor_for(cop.actor.global_position+Vector3.UP*0.2)==1 and cop.actor.global_position.distance_to(p.global_position)<14.0,"steht im selben Stock (%.1f m)" % cop.actor.global_position.distance_to(p.global_position))
	w.extras.remove(cop.id); await frames(5)
	p.teleport_on_foot(v.point(site,1,low.node)+Vector3.UP*0.92); await frames(30); p.godmode = false; p.health = 100
	cop = v._send_flanker(true); check(not cop.is_empty(),"noch einer"); var seen := [false]
	check(await until(func(): w.crime._confirm(1,p.global_position); seen[0] = seen[0] or cop.actor.armed; return p.health<100,60.0) and v.inside(p.global_position),"schießt im Schacht (%d)" % p.health); p.godmode = true; p.health = 100
	var way: Vector3 = cop.actor.global_position-p.global_position; p._view_yaw = atan2(-way.x,-way.z); p.camera.rotation.x = 0.0; await frames(8); await own("streife_im_schacht")
	print("  Abstand %.1f" % way.length())
	print("failures: %d" % failures); quit(failures)
