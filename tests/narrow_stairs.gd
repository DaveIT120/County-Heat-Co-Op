extends SceneTree
## Der Spieler steigt in schmalen Häusern bis unters Dach; die erste Bude hat mehrere eigene Etagen.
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
func own(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func climb(row: Node3D) -> bool:
	for level in range(1,row.storeys+1):
		var f: Dictionary = row.tower_flight(level); var foot: Vector3 = row.to_global(row._tower_landing(f,false,level-1))+Vector3.UP*0.95
		p.teleport_on_foot(foot); var way: Vector3 = row.global_basis*Vector3(f.direction.x,0,f.direction.y); p._view_yaw = atan2(-way.x,-way.z); await frames(8)
		Input.action_press("move_forward"); var there := false
		for i in 260:
			await physics_frame
			if row.to_local(p.global_position).y>row.floor_height(level)+0.75: there = true; break
		Input.action_release("move_forward"); await frames(6)
		if not there:
			print("  hängt ",row.name," Etage ",level," ",row.to_local(p.global_position)," ",row.footprint," Lauf ",row.stair_run())
			for i in p.get_slide_collision_count(): print("    an ",p.get_slide_collision(i).get_collider()," ",p.get_slide_collision(i).get_normal())
			for c in get_nodes_in_group("county_actor").filter(func(c): return c.global_position.distance_to(p.global_position)<1.6): print("    bei ",c.name," ",row.to_local(c.global_position))# c.global_position.distance_to(p.global_position)<1.6: print("    bei ",c.name," ",row.to_local(c.global_position))
			return false
	return true
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	const Row := preload("res://row_house.gd"); var town: Node3D = w.city.infill
	var closed := 0; var narrow := []
	for i in town.houses.size():
		var h: Array = town.houses[i]; var s: Array = Row.style_for(h[2],h[3],h[5])
		if s[0]>=Row.FLAT and int(h[5])>1: closed += 1
		if s[0]==Row.NARROW: narrow.append(i)
	check(closed==0,"kein hohes Haus ohne Treppe"); check(narrow.size()>700,"%d schmale Häuser" % narrow.size())
	narrow.sort_custom(func(a,b): return maxf(town.houses[a][2],town.houses[a][3])<maxf(town.houses[b][2],town.houses[b][3]))
	var up := 0; var tried := 0
	w.city.set_physics_process(false)
	for i in [0,3,60,200,350,500,650,narrow.size()-1]:
		var row: Node3D = town.open(w.city,narrow[i],w.clock.layout_epoch()); row.ensure_ground_room(); for l in row.storeys: row._load_upper_room(l)
		await frames(3); for c in get_nodes_in_group("county_actor"): if c.global_position.distance_to(row.global_position)<12.0: c.global_position.y -= 60.0
		tried += 1; up += int(await climb(row))
		if i in [0,350]: p._view_yaw += PI*0.75; await frames(12); await own("oben%d" % i)
	check(up==tried,"Treppen hoch bis ganz oben (%d von %d)" % [up,tried])
	p.appearance = preload("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"}); w.starter.grant(1); w.starter.wake(p); await frames(60)
	var key: String = w.starter.key_for(str(p.appearance.id)); var home: Node3D = w.city.get_node(key)
	check(home.style==Row.NARROW and home.storeys>=1,"erste Bude mit %d Etagen" % (home.storeys+1)); await own("bude1"); p._view_yaw += PI; await frames(12); await own("bude2")
	check(w.furniture.home_for(1)==key and await climb(home),"alle Etagen gehören dazu"); p._view_yaw += PI; await frames(20); await own("bude3")
	check(w.furniture.home_for(1)==key,"auch oben ist man zu Hause")
	print("failures: %d" % failures); quit(failures)
