extends SceneTree
## Häftlinge in mehreren Trakten, Zellennachbarn kommen mit, kurzes Warten, Leichen in Uniform.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(what: Callable, secs: float) -> bool:
	for i in int(secs*60):
		if what.call(): return true
		await physics_frame
	return false
func run() -> void:
	# Braucht --fixed-fps 60
	RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(9); var w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(30)
	for x in root.find_children("*","Window",true,false): x.hide()
	var p = w.players.get_node("1"); p.map_movement = true; p.godmode = true; var f = w.facility; var least := 99; var most := 0; var blocks := []; var friends := []; var bare := 0; var dead := 0; var waits := []; var escaped := 0
	for round in (1 if "shots" in OS.get_cmdline_user_args() else 5):
		f.start_run(300+round*7); f._bring_in(1); await frames(5); var own: Vector3 = p.global_position; var site = f.plan(1); var ds: Array = f.crew.locals().filter(func(r): return r.data.side=="d")
		least = mini(least,ds.size()); most = maxi(most,ds.size()); var used := {}
		for d in ds:
			for b in site.spots.blocks.size():
				if site.spots.blocks[b].has(site.cell_of(d.actor.global_position)): used[b] = true
		var homes := {}
		for d in ds: homes[site.cell_of(d.actor.global_position)] = true
		check(homes.size()==ds.size() and not homes.has(site.cell_of(own)),"Runde %d: jeder in eigener Zelle (%d Zellen, %d Häftlinge)" % [round,site.spots.spawn.size(),ds.size()])
		blocks.append(used.size()); var begun: float = f.now(); await until(func(): return p.input_enabled,15.0); var free: float = f.now(); await until(func(): return f.now()>f.run.breach,20.0); waits.append(snappedf(f.now()-free,0.1)); escaped += ds.filter(func(d): return d.actor.health>0 and not site.spots.spawn.has(site.cell_of(d.actor.global_position))).size()
		check(ds.all(func(d): return d.actor.health>0),"Runde %d: bis zum Öffnen leben alle %d" % [round,ds.size()]); await frames(120); friends.append(f.crew.aims.followers(1).size())
		await frames(60*14)
		for c in get_nodes_in_group("county_corpses"):
			if f.contains(c.global_position) or f.contains(c.torso().global_position):
				dead += 1
				if c.find_children("*","MeshInstance3D",true,false).is_empty(): continue
				var kit: bool = c.find_children("*","MeshInstance3D",true,false).any(func(m): return m.material_override is ShaderMaterial and m.material_override.shader==load("res://facility/uniform.gdshader")); var prisoner: bool = str(c.get_meta("wer","")).begins_with("d")
				if not kit and not prisoner: bare += 1
	f._events.clear(); f.crew.clear(); p.teleport_on_foot(f.gate.outside()); await frames(200)
	check(not f.contains(p.global_position),"draußen"); w.chat.player = p; w.chat._submit("/scpgenstart"); check(await until(func(): return f.here==1 and p.input_enabled,14.0) and p.health==100 and f.plan(1).spots.blocks[0].has(f.plan(1).cell_of(p.global_position)),"/scpgenstart: als Häftling in der Zelle"); var id: int = f.run.id
	if "shots" in OS.get_cmdline_user_args():
		for x in root.find_children("*","Control",true,false): x.hide()
		var cam := Camera3D.new(); w.add_child(cam); var cell: Vector2i = f.plan(1).cell_of(p.global_position); var front := Vector3.BACK
		for way in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if f.plan(1).door_at.has(cell+way): front = Vector3(way.x,0,way.y)
		p.model.hide(); cam.fov = 80; cam.global_position = f.plan(1).place(cell)+front*2.2+Vector3.UP*2.3; cam.look_at(f.plan(1).place(cell)-front*0.8+Vector3.UP*0.5); cam.current = true; RenderingServer.render_loop_enabled = true
		for i in 8: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/cell.png"); cam.global_position = f.plan(1).place(cell)+front*6.0+front.cross(Vector3.UP)*7.0+Vector3.UP*3.0; cam.look_at(f.plan(1).place(cell)+front*4.0-front.cross(Vector3.UP)*5.0+Vector3.UP)
		for i in 8: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/cell2.png"); quit(); return
	w.chat._submit("/scpgenstart"); check(await until(func(): return f.run.id!=id and f.here==1 and p.input_enabled,14.0),"noch einmal von drinnen: neuer Ausbruch")
	check(least>=12 and most<=20,"12 bis 20 Häftlinge (%d bis %d)" % [least,most]); check(blocks.all(func(n): return n>=3),"in mindestens drei Trakten %s" % str(blocks)); check(escaped==0,"vorher kommt keiner raus (%d)" % escaped)
	check(friends.all(func(n): return n>=2),"Nachbarn kommen mit %s" % str(friends)); check(waits.all(func(t): return t<5.0),"kurzes Warten in der Zelle %s" % str(waits)); print("   Leichen ",dead," ohne Uniform (Häftlinge tragen Orange) ",bare); print("failures: ",failures); quit(failures)
