extends SceneTree
## Nachtlicht: Wo zwischen hellem und dunklem Raum keine Wand steht, muss auch Licht hindurchfallen (keine schwarzen Flächen).
var failures := 0
var w: Node3D
var p: CharacterBody3D
var shots := false
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func gaps(site: Node3D, level: int) -> Array:
	var v: Node3D = w.lighting._volumes; v._study(site,level); v.detail = site; v._find_doors(); v._find_arches()
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state; var bad := []
	var y: float = site.floor_height(level) if level>0 else 0.08
	for i in v._detail_rooms.size():
		var room: Dictionary = v._detail_rooms[i]
		if room.lit or y+1.3<room.bottom or y+1.3>room.top: continue
		var r: Rect2 = room.rect
		for side in 4:
			var along: float = r.size.x if side<2 else r.size.y
			for k in int(along/0.4):
				var t: float = (k+0.5)*0.4
				var edge: Vector2 = [Vector2(r.position.x+t,r.position.y),Vector2(r.position.x+t,r.end.y),Vector2(r.position.x,r.position.y+t),Vector2(r.end.x,r.position.y+t)][side]
				var out: Vector2 = [Vector2(0,-1),Vector2(0,1),Vector2(-1,0),Vector2(1,0)][side]
				var there: int = v.detail_room(site.to_global(Vector3(edge.x+out.x*0.3,y+1.3,edge.y+out.y*0.3)))
				if there<0 or not v._detail_rooms[there].lit: continue
				var a: Vector3 = site.to_global(Vector3(edge.x-out.x*0.3,y+1.9,edge.y-out.y*0.3)); var b: Vector3 = site.to_global(Vector3(edge.x+out.x*0.3,y+1.9,edge.y+out.y*0.3))
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1)).is_empty() or not space.intersect_ray(PhysicsRayQueryParameters3D.create(b,a,1)).is_empty(): continue
				if v._gates.any(func(g): return absf(g.at.y-y)<0.6 and Vector2(g.at.x,g.at.z).distance_to(edge)<g.width*0.5+0.35): continue
				bad.append([i,edge,b])
	return bad
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args(); if shots: RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("night"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.set_physics_process(false)
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	w.city.set_physics_process(false); w.lighting.set_process(false); w.lighting.set_physics_process(false)
	var list := []; var kinds := {}
	for site in w.city.get_children():
		if not w.lighting.has_rooms(site): continue
		var kind: String = site.get_meta("kind","")
		if int(kinds.get(kind,0))>=8: continue
		kinds[kind] = int(kinds.get(kind,0))+1; list.append(site)
	const Row := preload("res://row_house.gd"); var town: Node3D = w.city.infill; var per := {}
	for i in range(0,town.houses.size(),7):
		var h: Array = town.houses[i]; var s: Array = Row.style_for(h[2],h[3],h[5]); var key := str(s)
		if int(per.get(key,0))>=(40 if s[0]==Row.NARROW and shots else 9): continue
		per[key] = int(per.get(key,0))+1; list.append(town.open(w.city,i,w.clock.layout_epoch()))
	print("DBG ",kinds," ",per); var sorts := {}; var total := 0
	for site: Node3D in list:
		site.ensure_ground_room()
		if site.has_method("_load_upper_room"): for l in site.storeys: site._load_upper_room(l)
		await frames(2)
		for level in range(0,mini(site.storeys,3)+1):
			total += 1; var bad := gaps(site,level)
			if bad.size()>1:
				var name: String = "%s%s/%d" % [site.get_meta("kind",""),str(site.style)+str(site.turned) if site.has_meta("row") else "",mini(level,1)]
				if not sorts.has(name): sorts[name] = [0,site.name,level,bad.size(),bad[0],site.footprint]
				sorts[name][0] += 1
	for s in sorts: 
		print("DBG   ",s," ",sorts[s]); var q: Node3D = w.city.get_node(NodePath(String(sorts[s][1]))); gaps(q,sorts[s][2])
		for g in w.lighting._volumes._gates: if Vector2(g.at.x,g.at.z).distance_to(sorts[s][4][1])<3.0: print("DBG      gate ",g.at," ",g.way," ",g.width)
		for e in q.generated_floor(sorts[s][2]).get("walls",[]): if e.from.distance_to(sorts[s][4][1])<5.0: print("DBG      wall ",e.kind,e.from,e.to,e.get("width"))
		print("DBG      room ",w.lighting._volumes._detail_rooms[sorts[s][4][0]])
	check(sorts.is_empty(),"%d Etagen ohne schwarze Lücke neben Licht" % total)
	if shots:
		w.lighting.set_process(true); w.lighting.set_physics_process(true); var n := 0
		for site in list:
			if not site.has_meta("row") or site.style!=Row.NARROW: continue
			var rooms: Array = w.lighting._floor_rooms(site,1)
			if rooms.any(func(r): return r.lit)!=(n<4) or n<2 and rooms.size()<2: continue
			var side := {"way":site._to_house(Vector2(1,0))}; var hole: Vector2 = site.stair_hole(); var at: Vector2 = hole-side.way*(site.stair*0.5+1.9)+Vector2(side.way.y,-side.way.x)*0.9
			p.teleport_on_foot(site.to_global(Vector3(at.x,site.floor_height(1)+0.95,at.y))); var way: Vector3 = site.global_basis*Vector3(side.way.x,0,side.way.y); p.rotation.y = atan2(-way.x,-way.z)+0.0; p._view_yaw = p.rotation.y; p._sync_cameras()
			await frames(140); await shot("treppe%d" % n); n += 1
			if n>=6: break
	print("failures: ",failures); quit(failures)
