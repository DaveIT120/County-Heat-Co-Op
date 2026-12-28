extends SceneTree
## Jedes Haus der Altstadt ist begehbar und ausraubbar: Grundrisse, Wege, Beute, Bewohner, Auf- und Abbau, Kosten.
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
func shot(title: String, from: Vector3, at: Vector3, fov := 75.0) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.fov = fov; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(4)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	var town: Node3D = w.city.infill
	const Row := preload("res://row_house.gd")
	# Alle Grundrisse rechnen (ohne sie zu bauen)
	var counts := {}; var broken := 0; var narrow := 0; var rooms := 0
	for i in town.houses.size():
		var h: Array = town.houses[i]
		var row := Row.new(); row.name = "row_%04d" % i; row.prepare(h,town._slots[i].high)
		counts[row.style] = counts.get(row.style,0)+1
		for level in row.storeys+1:
			var plan: Dictionary = row.generated_floor(level)
			if plan.is_empty(): broken += 1; continue
			rooms += plan.rooms.size()
			var area := Rect2(-row.footprint*0.5,row.footprint).grow(0.02)
			for spec in plan.rooms:
				if not area.encloses(spec.rect): narrow += 1
			var reach := {0:true}; var grown := true
			while grown:
				grown = false
				for e in plan.walls:
					if e.kind in ["door","open"] and reach.has(e.a)!=reach.has(e.b): reach[e.a] = true; reach[e.b] = true; grown = true
			if reach.size()<plan.rooms.size(): broken += 1; if broken<4: print("  kaputt ",i," Stil ",row.style," Etage ",level," quer ",row.turned," ",row.footprint," ",plan.rooms)
		row.free()
	print("  Familienhaus/Treppenhaus/Wohnung/Schuppen ",counts,"  Zimmer ",rooms)
	check(broken==0 and narrow==0,"alle %d Häuser: jedes Zimmer erreichbar und im Haus (%d, %d)" % [town.houses.size(),broken,narrow])
	# Bauen: je Art ein paar, mit Wegen durch alle Zimmer
	var picks := {}
	for i in town.houses.size():
		var h: Array = town.houses[(i*37)%town.houses.size()]; var s: Array = Row.style_for(h[2],h[3],h[5]); var key := "%d%s" % [s[0],"q" if s[1] else ""]
		if not picks.has(key): picks[key] = []
		if picks[key].size()<3: picks[key].append((i*37)%town.houses.size())
	var slow := 0.0; var build := 0.0; var made := 0; var loot := {}; var lost := 0; var walked := 0
	w.city.set_physics_process(false); w.security.set_physics_process(false)
	if "kurz" in OS.get_cmdline_user_args(): picks = {"1":[185]}
	for key in picks:
		for index in picks[key]:
			var t := Time.get_ticks_usec(); var row: Node3D = town.open(w.city,index,w.clock.layout_epoch()); var a := (Time.get_ticks_usec()-t)/1000.0
			t = Time.get_ticks_usec(); row.ensure_ground_room(); for l in row.storeys: row._load_upper_room(l)
			var b: float = (Time.get_ticks_usec()-t)/1000.0/(row.storeys+1); made += 1; build += a; slow = maxf(slow,b)
			await frames(2)
			var boxes: int = row.find_children("*","StaticBody3D",true,false).filter(func(f): return f.get("kind") in ["closet","cabinet","drawer","safe","loose","vase","painting"]).size()
			loot[key] = loot.get(key,0)+boxes
			check(w.city.nearest_building(row.to_global(Vector3(0,1,0)),3.0)==row,"%s Nr. %d: %s, %d Etagen, %d Möbel mit Beute, %.1f + %.1f ms" % [key,index,row.profile.title,row.storeys+1,boxes,a,b])
			# Ein Bewohner läuft von draußen in jedes Zimmer
			var man: Node3D = null
			w.population._spawn_cheat_npc(90,"civilian",Transform3D(Basis.IDENTITY,row.to_global(Vector3(0,0.1,row.footprint.y*0.5+1.6))),100); man = w.population._cheat_npcs[90]; man.set_meta("stationary",true)
			w.population._cheat_npcs.erase(90); await frames(2)
			for level in row.storeys+1:
				var plan: Dictionary = row.generated_floor(level)
				for r in plan.rooms.size():
					var spec: Dictionary = plan.rooms[r]
					if spec.use=="stairs" and r>1: continue
					var c: Vector2 = spec.rect.get_center(); var goal: Vector3 = row.to_global(Vector3(c.x,row.floor_height(level)+0.02,c.y))
					man.navigation.clear(); man.nav_target = Vector3.INF; man.nav_retry = 0.0
					var ok := false
					for i in 60*22:
						var m: Vector3 = w.population._follow_building_route(man,goal,4.0,1.0/60.0,w.clock.seconds()); man.pose(1.0/60.0,m,"Geht",false); await physics_frame
						var off: Vector3 = man.global_position-goal
						if Vector2(off.x,off.z).length()<1.35 and absf(off.y)<0.7: ok = true; break
					walked += 1
					if not ok: lost += 1; print("  hängt: ",key," ",index," Etage ",level," Zimmer ",r," ",spec.use," bei ",row.to_local(man.global_position)," Ziel ",c," ",row.footprint," Weg ",man.navigation.map(func(n): return row.to_local(n.p).snappedf(0.01)))
			man.queue_free()
			if shots and index==picks[key][0]:
				var f: Vector2 = row.footprint; var g := func(v: Vector3) -> Vector3: return row.to_global(v)
				row.front_door.apply(1); await frames(40)
				await shot(key+"_vorn",g.call(Vector3(1.2,1.7,f.y*0.5+4.0)),g.call(Vector3(0,1.3,0)))
				await shot(key+"_innen",g.call(Vector3(0,1.65,f.y*0.5-0.35)),g.call(Vector3(-0.3,1.0,-f.y*0.5)),95.0)
				if row.storeys>0:
					var plan: Dictionary = row.generated_floor(1); var big: Rect2 = plan.rooms.filter(func(s): return s.use!="stairs")[0].rect; var y: float = row.floor_height(1)
					await shot(key+"_wohnung",g.call(Vector3(big.end.x-0.3,y+1.8,big.end.y-0.3)),g.call(Vector3(big.position.x,y+0.4,big.position.y)),95.0)
					var hall: Rect2 = plan.rooms.filter(func(s): return s.use=="stairs")[0].rect
					await shot(key+"_flur",g.call(Vector3(hall.get_center().x,y+1.7,hall.end.y-0.3)),g.call(Vector3(hall.get_center().x+0.6,y+0.6,hall.position.y)),95.0)
	check(lost<=walked/40,"Leute kommen in jedes Zimmer (%d von %d hängen)" % [lost,walked])
	check(loot.values().all(func(n): return n>=3),"überall gibt es Beute %s" % str(loot))
	print("  Bauen im Schnitt %.1f ms, Etage höchstens %.1f ms" % [build/made,slow])
	# Von selbst: hingehen, Tür, hinein, wieder weg
	for index in town.rows.keys(): town.close(w.city,index)
	w.city.set_physics_process(true); w.security.set_physics_process(true)
	await frames(5)
	var index: int = picks["1"][1]; var h: Array = town.houses[index]; var front: Vector3 = Vector3(h[0],0,h[1])+Vector3(sin(h[4]),0,cos(h[4]))*(h[3]*0.5+1.8)
	p.teleport_on_foot(front+Vector3.UP*0.95); await frames(180)
	check(town.rows.has(index),"steht man davor, ist das Haus gebaut (%d in der Nähe)" % town.rows.size())
	var row: Node3D = town.rows[index]
	check(town._slots[index].shape.disabled and is_instance_valid(row.ground_room),"Klotz ist durch Räume ersetzt")
	check(w.security._nearby.has(row) or w.security._staff.values().any(func(s): return s.get_meta("staff_site")==row),"Bewohner und Sicherheit gehören dazu")
	var door: Node3D = row.front_door
	row.profile.difficulty = 1.0; w.field_site.interiors.use(1,door.action,false); await frames(60)
	check(door.opened,"die Haustür geht auf")
	var from: Vector3 = p.global_position; var inward: Vector3 = -row.global_basis.z
	p._view_yaw = atan2(-inward.x,-inward.z); Input.action_press(&"move_forward"); await frames(75); Input.action_release(&"move_forward")
	check(row.inside_footprint(p.global_position,0.0),"hineingegangen (%.1f m)" % p.global_position.distance_to(from))
	w.crime.force_mask(1); w.crime.put_on_mask(1); await frames(5)
	var chest: Array = row.find_children("*","StaticBody3D",true,false).filter(func(f): return f.get("kind") in ["closet","cabinet","drawer"])
	var before: int = w.field_site._pickups.size(); p.global_position = chest[0].global_position+Vector3.UP*0.95+chest[0].global_basis.z*0.9
	w.field_site.interiors.use(1,chest[0].action,false,false,true); await frames(20)
	check(chest[0].opened,"ein Möbel ist ausgeraubt")
	var action: StringName = chest[0].action
	p.teleport_on_foot(Vector3(0,1,15)+Vector3(300,0,0)); await frames(60*14)
	check(not town.rows.has(index) and not town._slots[index].shape.disabled,"weit weg: wieder abgeräumt")
	p.teleport_on_foot(front+Vector3.UP*0.95); await frames(180)
	var again: Node = root.get_tree().get_first_node_in_group(action)
	check(again!=null and again.opened,"der ausgeraubte Schrank bleibt leer")
	# Kosten beim Laufen durch die Gassen
	var worst := 0.0; var total := 0.0; var n := 0
	for i in 240:
		p.global_position += Vector3(0.12,0,0.05); var t := Time.get_ticks_usec(); w.city._physics_process(1.0/60.0); var ms := (Time.get_ticks_usec()-t)/1000.0; worst = maxf(worst,ms); total += ms; n += 1; await physics_frame
	print("  city._physics_process beim Laufen: Mittel %.2f ms, höchstens %.1f ms, gebaut %d" % [total/n,worst,town.rows.size()])
	check(town.rows.size()<60,"es stehen nur die Häuser in der Nähe (%d)" % town.rows.size())
	print("ERGEBNIS ",failures); quit(failures)
