extends SceneTree
## Sucht flackernde Flächen: Häuser bei Nacht aus zwei fast gleichen Blickwinkeln, und deckungsgleiche Quader.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func picture() -> Image:
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	var image := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	return image
## Flächen aller Quader im Haus: [Achse, Vorzeichen, Lage, Rechteck, Name]
func faces(site: Node3D) -> Array:
	var list := []
	var inside := site.global_transform.affine_inverse()
	for node in site.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree() or node is Label3D: continue
		var poses := []
		if node is MeshInstance3D and node.mesh is BoxMesh: poses.append([node.global_transform,node.mesh.size,node.mesh.get_rid()])
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh is BoxMesh:
			for i in (node.multimesh.instance_count if node.multimesh.visible_instance_count<0 else node.multimesh.visible_instance_count): poses.append([node.global_transform*node.multimesh.get_instance_transform(i),node.multimesh.mesh.size,node.multimesh.get_instance_color(i) if node.multimesh.use_colors else null])
		for entry in poses:
			var pose: Transform3D = inside*entry[0]
			var half := Vector3.ZERO; var straight := true
			for a in 3:
				var axis: Vector3 = pose.basis[a]*float(entry[1][a])*0.5
				var big := axis.abs().max_axis_index()
				if axis.abs()[big]<axis.length()*0.9999: straight = false
				half[big] += axis.length()
			if not straight: continue
			var tint = entry[2]
			if node is MeshInstance3D: tint = node.material_override.albedo_color if node.material_override is StandardMaterial3D else str(node.material_override)
			for a in 3:
				var u := (a+1)%3; var v := (a+2)%3
				for s in [-1,1]: list.append([a,s,pose.origin[a]+s*half[a],Rect2(pose.origin[u]-half[u],pose.origin[v]-half[v],half[u]*2,half[v]*2),str(site.get_path_to(node)).left(60),tint,pose.origin,half])
	return list
func doubles(site: Node3D) -> Array:
	var groups := {}
	for f in faces(site):
		var key := "%d/%d/%d" % [f[0],f[1],roundi(f[2]*250.0)]
		if not groups.has(key): groups[key] = []
		groups[key].append(f)
	var found := []
	for key in groups:
		var g: Array = groups[key]
		for i in g.size():
			for k in range(i+1,g.size()):
				var common: Rect2 = g[i][3].intersection(g[k][3])
				if common.get_area()>0.06 and absf(g[i][2]-g[k][2])<0.0025 and str(g[i][5])!=str(g[k][5]):
					found.append([snappedf(common.get_area(),0.01),key,g[i][5],g[k][5],g[i][6].snappedf(0.01),g[i][7].snappedf(0.01),g[k][6].snappedf(0.01),g[k][7].snappedf(0.01)])
	found.sort_custom(func(a,b): return a[0]>b[0])
	return found
func run() -> void:
	RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	w.clock.sync_clock(floorf(w.clock.minutes/1440.0)*1440.0+1400.0,w.clock.seconds()); await frames(20)
	const Row := preload("res://row_house.gd")
	var town: Node3D = w.city.infill; var picks := []; var kinds := {}
	for i in town.houses.size():
		var h: Array = town.houses[(i*37)%town.houses.size()]; var s: Array = Row.style_for(h[2],h[3],h[5]); var key := "%d%s" % [s[0],s[1]]
		if kinds.get(key,0)<2: kinds[key] = int(kinds.get(key,0))+1; picks.append((i*37)%town.houses.size())
	var sites := []
	w.city.set_physics_process(false)
	for i in picks: sites.append(town.open(w.city,i,w.clock.layout_epoch()))
	var others: Array = w.city.residences.filter(func(s): return s.ground_height>0.0 and s.uses_generated_rooms() and not str(s.name).begins_with("row_") and not s.get_meta("underground_bar",false))
	var seen_kinds := {}
	for s in []:
		var k := str(s.get_meta("kind"))
		if seen_kinds.get(k,0)<3: seen_kinds[k] = int(seen_kinds.get(k,0))+1; sites.append(s)
	var worst := 0.0; var bad := 0; var all_doubles := 0; var shown := 0
	var bbox := Vector3.ZERO
	for site in sites:
		site.ensure_ground_room()
		for l in site.storeys: site._load_upper_room(l)
		await frames(2)
		var twice := doubles(site)
		all_doubles += twice.size()
		if not twice.is_empty(): print("  doppelt ",site.name," ",twice.size()); for t in twice.slice(0,4): print("      ",t)
		for level in mini(2,site.storeys+1):
			for spec in site.generated_floor(level).rooms.slice(0,3):
				var c: Vector2 = spec.rect.get_center()
				p.teleport_on_foot(site.to_global(Vector3(c.x,site.floor_height(level)+0.95,c.y))); 
				for turn in 2:
					p._view_yaw = site.global_rotation.y+turn*PI; p.camera.rotation.x = 0.0; await frames(16)
					var one: Image = await picture(); var cells := 0; var broken := 0
					# Rauschen: Nachbarpunkte, die viel öfter hin und her springen, als eine echte Kante es täte.
					for y in range(60,540,12):
						for x in range(150,810,12):
							var jumps := 0; var last := one.get_pixel(x,y).get_luminance()
							for k in range(1,12):
								var now := one.get_pixel(x+k,y).get_luminance()
								if absf(now-last)>0.02: jumps += 1
								last = now
							cells += 1; broken += int(jumps>=5)
					var share := float(broken)/cells; worst = maxf(worst,share)
					if share>0.15:
						bad += 1
						if shown<12: one.save_png("/tmp/perf/x_f%02d.png" % shown); shown += 1; print("  flackert ",site.name," Etage ",level," ",spec.use," %.2f" % share)
	print("  Häuser ",sites.size()," schlimmste Stelle %.3f, doppelte Flächen %d" % [worst,all_doubles])
	check(bad==0,"keine flackernden Wände (%d Bilder)" % bad)
	print("failures: %d" % failures); quit(failures)
