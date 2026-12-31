extends SceneTree
## Grundstücke: kaufen, bauen, Tiefgarage mit 20 Plätzen, Hochhaus mit Aufzug, Türen, Tore, Lüftung, Wege, Spielstand.
const Kits := preload("res://plot_kits.gd")
const Parts := preload("res://plot_parts.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
var cam: Camera3D
var shots := "shots" in OS.get_cmdline_user_args()
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func settle(site: Node3D, most := 900) -> void:
	await frames(3)
	for i in most:
		if site.ready_to_walk(): break
		await physics_frame
	await frames(3)
func shot(name_of: String, site: Node3D, from: Vector3, to: Vector3) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	cam.global_position = site.to_global(from); cam.look_at(site.to_global(to)); cam.make_current(); await frames(8)
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_plot_%s.png" % name_of); RenderingServer.render_loop_enabled = false
func buy(key: String) -> Node3D:
	w.market.refund(1,60000000); w.purchase_home(key); await frames(4); return w.plots.sites[key]
func go(site: Node3D, at: Vector3) -> void:
	p.teleport_on_foot(site.to_global(at)); await frames(12)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	cam = Camera3D.new(); cam.far = 1500; cam.fov = 70; root.add_child(cam)
	p = w.players.get_node("1"); p.godmode = true; p.input_enabled = true; p.map_movement = true
	p.appearance = load("res://county_profiles.gd").sanitize({"id":"a".repeat(32),"name":"Test"})
	w.clock.minutes = 12*60
	if shots:
		for c in root.find_children("*","CanvasLayer",true,false): c.hide()
		w.get_node("Interface").hide()
	var plots: Node = w.plots
	var space := w.get_world_3d().direct_space_state
	# Alle Plätze: Boden da, Zufahrt eben genug
	for row in plots.PLOTS:
		var site: Node3D = plots.sites[row.key]
		await go(site,Vector3(0,1.2,site.half-3)); await settle(site)
		check(absf(site.to_local(p.global_position).y-0.95)<0.5 and p.is_on_floor(),"%s: man steht auf dem Boden (%.2f)" % [row.key,site.to_local(p.global_position).y])
		var rough := 0.0; var last := INF
		for i in 40:
			var from: Vector3 = site.to_global(Vector3(0.33,6,site.half-4.07+i*0.5)); var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*14,1,[p.get_rid()]))
			var y: float = hit.position.y if not hit.is_empty() else -99.0
			if is_finite(last): rough = maxf(rough,absf(y-last))
			last = y
		check(rough<0.4,"%s: Zufahrt zur Straße ohne Stufe (%.2f)" % [row.key,rough])
		if row.key in ["plot_04","plot_05","plot_08"]: await shot(row.key,site,Vector3(site.half*0.7,site.half*0.7,site.half*1.5),Vector3(0,0,0))
	# Villa
	var site: Node3D = await buy("plot_04")
	check(w.property_owners.has("plot_04"),"Grundstück gekauft"); await go(site,Vector3(0,1.2,site.half-3))
	check(plots.offers(p).any(func(o): return o.id=="build"),"Angebot zum Bauen"); plots.act(p,"build"); await frames(3)
	check(plots.editor.active() and not p.input_enabled,"Baumodus an")
	var money: int = w.market.account(1).money; var plan := Kits.make("villa",90); var cost: int = plots.editor.plan_cost(plan)
	plots.editor.raise(plan); await settle(site)
	check(site.parts.size()==plan.parts.size(),"Villa steht: %d Teile für $%d" % [site.parts.size(),cost]); check(money-int(w.market.account(1).money)==cost,"Preis abgezogen")
	check(site.parts.values().filter(func(x): return x.k=="slot").size()==20,"zwanzig Stellplätze"); check(site.depth_at(Vector3(-5,0,-10))>3.0,"Keller ausgehoben")
	await shot("villa",site,Vector3(24,17,42),Vector3(0,0,-4)); await shot("villa_front",site,Vector3(4,1.8,24),Vector3(0,3,-6)); await shot("garage",site,Vector3(13,-1.4,-3.5),Vector3(-8,-2.6,-13)); await shot("salon",site,Vector3(8,1.8,-4),Vector3(-4,1.0,-14)); await shot("stairs",site,Vector3(-2,1.8,-4),Vector3(1.5,2.0,-15)); await shot("ramp",site,Vector3(13,3,20),Vector3(12,-2,-2))
	plots.editor.undo(); await settle(site); check(site.parts.is_empty() and int(w.market.account(1).money)==money and site.depth_at(Vector3(-5,0,-10))==0.0,"Rückgängig nimmt alles zurück (%d Teile, %d Geld fehlt, %.1f tief)" % [site.parts.size(),money-int(w.market.account(1).money),site.depth_at(Vector3(-5,0,-10))])
	plots.editor.raise(plan); await settle(site); plots.editor.leave(); await frames(3); check(p.input_enabled,"Baumodus aus")
	# Laufen: Rampe hinunter
	await go(site,Vector3(13,1.1,18)); p.rotation.y = site.global_rotation.y; p._view_yaw = p.rotation.y; Input.action_press("move_forward"); await frames(420); Input.action_release("move_forward")
	check(site.to_local(p.global_position).y<-1.8,"zu Fuß die Rampe hinunter (%s)" % site.to_local(p.global_position))
	await go(site,Vector3(1,1.1,-9.5)); p.rotation.y = site.global_rotation.y; p._view_yaw = p.rotation.y; Input.action_press("move_forward"); await frames(170); Input.action_release("move_forward")
	check(site.to_local(p.global_position).y>3.6,"Treppe in den ersten Stock (%s)" % site.to_local(p.global_position))
	# Aufzug
	var lift: int = site.parts.keys().filter(func(id): return site.parts[id].k=="elevator")[0]; var shaft: Dictionary = site.parts[lift]
	await go(site,Parts.pose(shaft)*Vector3(0,1.15,0)); await frames(20); var low: float = p.global_position.y
	check(plots.offers(p).any(func(o): return o.id=="lift/%d/2" % lift),"Aufzug bietet Etagen an"); plots.act(p,"lift/%d/2" % lift); await frames(400)
	check(p.global_position.y-low>6.0,"Aufzug fährt zwei Etagen hoch (%.2f)" % (p.global_position.y-low))
	# Tür und Tor
	var door: int = site.parts.keys().filter(func(id): return site.parts[id].get("holes",[]).any(func(h): return h[0]=="door_double"))[0]; var n: int = 0
	for i in site.parts[door].holes.size():
		if site.parts[door].holes[i][0]=="door_double": n = i
	var mid: Vector3 = Parts.pose(site.parts[door])*Vector3(site.parts[door].holes[n][1],1,0)
	await go(site,mid+Vector3(0,0.2,1.3)); await frames(20)
	var through := func() -> bool: return space.intersect_ray(PhysicsRayQueryParameters3D.create(site.to_global(mid+Vector3(0.4,0.2,1)),site.to_global(mid+Vector3(0.4,0.2,-1)),1,[p.get_rid()])).is_empty()
	check(not through.call(),"Haustür zu"); plots._use(1,"plot_04",PackedStringArray(["door",str(door),str(n)])); await frames(50); check(through.call(),"Haustür offen")
	# Wege
	for i in 1500:
		if site.has_paths(): break
		await physics_frame
	check(site.has_paths(),"Wegenetz gebacken")
	await frames(5)
	for goal in [["Podest oben",Vector3(0.8,3.3,-18)],["Treppe Mitte",Vector3(0.8,1.6,-14)],["Flur oben",Vector3(-3,3.3,-6)],["Garage",Vector3(-10,-3.1,-10.5)],["Obergeschoss",Vector3(8,3.3,-8)],["Salon",Vector3(-10,0.1,-12)]]:
		var way: PackedVector3Array = site.path(site.to_global(Vector3(0,0,site.half+9)),site.to_global(goal[1])); check(way.size()>1 and way[-1].distance_to(site.to_global(goal[1]))<1.2,"Weg von der Straße: %s (%d Punkte, %.1f m daneben)" % [goal[0],way.size(),way[-1].distance_to(site.to_global(goal[1])) if way.size()>0 else 99.0])
	print("Netz: ",site._nav.get_polygon_count()," Flächen"); var q0 := Time.get_ticks_usec(); site.path(site.to_global(Vector3(0,0,site.half+9)),site.to_global(Vector3(8,3.3,-8))); print("Wegsuche ",Time.get_ticks_usec()-q0," us")
	# Figur läuft hin
	var record: Dictionary = w.extras.spawn(&"helper",site.to_global(Vector3(0,0.1,site.half-4)),0.0,{"name":"Test"},{"doors":"plot_04"}); w.extras.brains[&"helper"] = func(r,d): r.there = w.extras.go(r,d,site.to_global(Vector3(8,3.3,-8)),4.0,"Läuft")
	for i in 2400:
		await physics_frame
		if record.get("there",false): break
		if i%150==0: print("LAUF ",i," ",site.to_local(record.actor.global_position).snapped(Vector3.ONE*0.1)," ",record.actor.navigation.size()," ",site.to_local(record.actor.navigation[0].p).snapped(Vector3.ONE*0.1) if record.actor.navigation.size() else null," ",snappedf(record.actor.nav_blocked,0.1))
	check(record.get("there",false),"Figur findet durch Tor, Tür und Treppe ins Obergeschoss (%s)" % site.to_local(record.actor.global_position)); w.extras.remove(record.id)
	# Spielstand
	var saved: Dictionary = plots.export_state(); var before: int = site.parts.size(); var raw := var_to_bytes(saved); print("Spielstand Grundstücke: ",raw.size()," Bytes"); plots.import_state(bytes_to_var(raw)); await settle(site); check(site.parts.size()==before and site.depth_at(Vector3(-5,0,-10))>3.0,"Spielstand geladen")
	# Hochhaus
	var tall: Node3D = await buy("plot_03"); await go(tall,Vector3(0,1.2,tall.half-3)); await settle(tall); plots.editor.enter("plot_03"); var start := Time.get_ticks_msec(); plots.editor.raise(Kits.make("tower",64)); await settle(tall,3000); print("Hochhaus: ",tall.parts.size()," Teile, ",Time.get_ticks_msec()-start," ms"); plots.editor.leave()
	check(tall.parts.size()>150,"Hochhaus steht"); await shot("tower",tall,Vector3(38,30,60),Vector3(0,24,0)); await shot("tower_in",tall,Vector3(-7,22.4+1.7,6),Vector3(3,22.8,-6)); await shot("tower_top",tall,Vector3(-14,58,16),Vector3(0,51,0))
	for kind in ["bungalow","hall","bunker"]:
		plots.editor.enter("plot_03"); plots.change("plot_03","cut",[tall.parts.keys()]); plots.change("plot_03","dig",[Rect2i(0,0,tall.cells,tall.cells),0]); plots.editor.raise(Kits.make(kind,64)); await settle(tall,2000); check(tall.parts.size()>12,kind+" steht"); await shot(kind,tall,Vector3(14,11,22) if kind!="bunker" else Vector3(8.5,-1.2,-3),Vector3(0,1.5,-2) if kind!="bunker" else Vector3(5,-1.0,-9)); plots.editor.leave()
	# Jedes Teil einmal, bemalt
	plots.editor.enter("plot_03"); plots.change("plot_03","cut",[tall.parts.keys()]); plots.change("plot_03","dig",[Rect2i(0,0,tall.cells,tall.cells),0]); var puts := {}; var i := 0
	for kind: String in Parts.KINDS:
		var part := Parts.fresh(kind,Vector3(-24+(i%7)*8,0,-22+int(i/7)*8)); if kind=="pool": part.at.y = -1.97
		part.look = [i%16,Color.from_hsv(fmod(i*0.13,1.0),0.5,0.8),i%16,Color("#f4f4f0"),0.8]
		if kind=="wall": part.holes = [["door",-1.2,0.0,1.0,2.1,false],["window",0.9,0.9,1.2,1.3,false]]; part.stick = [[2,0,0.0,1.1,0.7,0.0]]
		if kind in ["roof_gable","roof_hip","roof_shed","ramp","helipad"]: part.size *= 0.5; part.size = part.size.max(Parts.KINDS[kind].low)
		puts[i+1] = part; i += 1
	plots.change("plot_03","put",[puts]); await settle(tall,2000); check(tall.parts.size()==puts.size(),"alle %d Bauteile stehen (%d)" % [puts.size(),tall.parts.size()])
	await shot("all",tall,Vector3(0,26,34),Vector3(0,0,0)); await shot("all_near",tall,Vector3(-14,5,-8),Vector3(-18,1,-22)); await shot("all_mid",tall,Vector3(4,6,4),Vector3(-4,1,-10))
	# Leiter auf ein Dach, Schacht hinauf und hindurchkriechen
	plots.change("plot_03","cut",[tall.parts.keys()]); var d := Parts.DUCT; puts = {}
	puts[1] = Parts.fresh("slab",Vector3(0,3.05,0),0.0,Vector3(8,0.2,8)); puts[2] = Parts.fresh("ladder",Vector3(0,0,4.1),0.0,Vector3(0.6,3.25,0.12))
	puts[3] = Parts.fresh("slab",Vector3(14,3.05,0),0.0,Vector3(6,0.2,6)); puts[4] = Parts.fresh("ladder",Vector3(14,0,0),0.0,Vector3(0.6,3.25,0.12))
	for n2 in 4: puts[10+n2] = Parts.fresh("duct",Vector3(-10*d,n2*d,0)); 
	puts[10].open = 1
	for n2 in 5: puts[20+n2] = Parts.fresh("duct",Vector3((-9+n2)*d,3*d,0))
	puts[24].open = 1<<4
	plots.change("plot_03","put",[puts]); await settle(tall,2000); plots.editor.leave(); await frames(3)
	var climb := func(way: String, n3: int) -> void:
		w.climbing.start(p,way); Input.action_press("move_forward"); await frames(n3); Input.action_release("move_forward"); await frames(30)
	await go(tall,Vector3(0,1.0,4.8)); check(w.climbing.offers(p).size()==1,"Leiter wird angeboten"); await climb.call("up",100); check(tall.to_local(p.global_position).y>3.9 and p.is_on_floor(),"über die Leiter aufs Dach (%s)" % tall.to_local(p.global_position))
	await go(tall,Vector3(14,1.0,0.6)); await climb.call("up",100); check(tall.to_local(p.global_position).y>3.9,"Leiter durch die Decke (%s)" % tall.to_local(p.global_position))
	await go(tall,Vector3(-10*d,1.0,0)); check(w.climbing.offers(p).size()==1,"Schacht wird angeboten"); p._view_yaw = tall.global_rotation.y-PI*0.5; w.climbing.start(p,"up"); await frames(40); p._view_yaw = tall.global_rotation.y-PI*0.5; p._sync_cameras(); Input.action_press("move_forward"); await frames(150)
	check(tall.to_local(p.global_position).y>3.0 and p.prone>0.5,"oben im Quergang angekommen (%s)" % tall.to_local(p.global_position)); await frames(560); Input.action_release("move_forward"); await frames(40)
	check(tall.to_local(p.global_position).x>-3.5*d,"durch den Schacht gekrochen und am Ende heraus (%s)" % tall.to_local(p.global_position))
	check(Parts.clean({"k":"wall","at":Vector3(500,0,0),"size":Vector3(4,3,0.2),"yaw":0.0,"look":[]},32.0).is_empty(),"außerhalb wird abgelehnt")
	print("failures: ",failures); quit(failures)
