extends SceneTree
## Kanäle: Deckel fast in jeder Straße, hinunter und woanders wieder hinauf, alle Ebenen durchgehend begehbar, Leitern
## bleiben offen, Bewohner bekämpfen Spieler, einander und die Polizei. Mit "-- shots" Bilder nach /tmp/perf.
const Plan := preload("res://canal_plan.gd")
const People := preload("res://canal_people.gd")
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
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_c_%s.png" % title)
	print("   ",title," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled = false
func go(level: int, spot: Array) -> void:
	w.canals._go(p,level,spot); await until(func(): return not w.canals._moving,6.0); await frames(20)
func clear() -> void:
	for record in w.canals.people.locals(): w.extras.remove(record.id)
	await frames(2)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(30)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.godmode = true
	var c: Node3D = w.canals; var folk: Node3D = c.people; var t := Time.get_ticks_msec()
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF
	var one: Plan = c.plan(1); var roads: Node3D = w.get_node("Landscape").roads
	var streets: int = roads.travel.street_segments.filter(func(s): return roads.in_city(s.curve[s.curve.size()/2])).size()
	var south: int = one.shafts.filter(func(s): return s[2].z>650.0).size()
	print("   Straßenstücke ",streets," Deckel ",one.shafts.size()," davon Kurogane ",south," Abstiege ",one.downs.size()); check(one.shafts.size()>260 and south>90 and one.downs.size()==7,"Gullideckel fast in jeder Straße")
	var reach := one._flood(one.shafts[0][0]); check(one.shafts.all(func(s): return reach.has(s[0])) and one.downs.all(func(s): return reach.has(s[0])),"Ebene 1 hängt zusammen, auch zwischen beiden Städten")
	var taken := one.shafts.filter(func(s): return not w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s[2]+Vector3.UP*3.0,s[2]+Vector3.UP*0.5,1)).is_empty()).size(); for s in one.shafts:
		var hit := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s[2]+Vector3.UP*3.0,s[2]+Vector3.UP*0.5,1))
		if not hit.is_empty(): print("   Deckel ",s[2]," unter ",hit.collider.get_path())
	check(taken==0,"kein Deckel steckt in einem Haus (%d)" % taken)
	for level in range(2,9):
		var deep: Plan = c.plan(level); var way := deep._flood(deep.up[0]); var ends: Array = [deep.ladder]+deep.downs
		check(ends.all(func(s): return s.size()==2 and way.has(s[0])) and deep.loot.size()>=4 and deep.loot.all(func(cell): return way.has(cell)),"Ebene %d: %d Räume, %d Beutestellen, alles erreichbar" % [level,deep.rooms.size(),deep.loot.size()])
	# Hinunter an der Straße
	var shaft: Array = one.shafts[40]; p.teleport_on_foot(shaft[2]+Vector3.UP*0.95); await frames(20)
	check(c.offers(p).map(func(r): return r.id)==["in"],"F am Deckel: in die Kanalisation"); await shot("deckel")
	c.act(p,"in"); await until(func(): return not c._moving,5.0); await frames(40); check(c.level_at(p.global_position)==1 and absf(p.global_position.y+89.05)<0.3 and p.health>0,"unten auf Ebene 1 (y %.2f)" % p.global_position.y); check(p.camera.environment==c._environment and c._lamps.any(func(l): return l.visible),"eigenes Licht"); await shot("ebene1")
	# Laufen und an anderer Stelle hinauf
	var from := p.global_position; p._view_yaw += PI*0.5; Input.action_press(&"move_forward"); await frames(90); Input.action_release(&"move_forward"); check(p.global_position.distance_to(from)>3.0 and p.global_position.y>-89.4,"unten laufen (%.1f m)" % p.global_position.distance_to(from))
	check(c.surface(p).distance_to(shaft[2])<40.0,"Karte zeigt den Ort darüber"); var other: Array = one.shafts[55]; p.teleport_on_foot(one.place(other[0])+Vector3.UP*0.95); await frames(30)
	check(c.offers(p).map(func(r): return r.id)==["out"],"Leiter nach oben"); c.act(p,"out"); await until(func(): return not c._moving,5.0); await frames(20); check(p.global_position.distance_to(other[2])<2.0 and p.camera.environment==null,"in einer anderen Straße heraus")
	# Tiefer, Leiter öffnen, Abkürzung
	c._note_hole(p.global_position); await go(2,c.plan(2).up); check(c.level_at(p.global_position)==2,"Ebene 2"); p.teleport_on_foot(c.plan(2).place(c.plan(2).ladder[0])+Vector3.UP*0.95); await frames(30)
	check(c.offers(p)[0].id=="ladder","Leiter gefunden"); c.act(p,"ladder"); await frames(3); check(2 in c.opened,"Leiter ist offen"); c.act(p,"ladder"); await until(func(): return not c._moving,5.0); await frames(20); check(p.global_position.distance_to(other[2])<2.5,"kommt am eigenen Deckel heraus")
	check(c.offers(p).map(func(r): return r.id)==["in","floor/2"],"jeder Deckel führt jetzt auch direkt zu Ebene 2"); c.act(p,"floor/2"); await until(func(): return not c._moving,5.0); check(c.level_at(p.global_position)==2,"Abkürzung benutzt")
	var data: Dictionary = load("res://county_checkpoint.gd").county(w) if load("res://county_checkpoint.gd").has_method("county") else {}; c.import_state([]); c.import_state([2,3,99]); check(c.opened==[2,3],"Leitern im Spielstand")
	# Bewohner kommen von selbst
	p.teleport_on_foot(c.plan(3).place(c.plan(3).up[0])+Vector3.UP*0.95); check(await until(func(): return folk.locals().size()>0,25.0),"Bewohner tauchen auf: %s" % str(folk.locals().map(func(r): return r.look.title))); await frames(120)
	# Alle Arten kämpfen
	folk._calm[1] = INF; w.clock.set_period("day")
	for kind: StringName in People.KINDS.keys().filter(func(k): return k!=&"kanal_echo"):
		await clear(); folk._calm[1] = INF
		var deep: Plan = c.plan(3); var hall := p.global_position; var cell := deep.somewhere(deep.cell_of(hall),3,3); if cell.x<0: check(false,"Platz"); continue
		p.godmode = false; p.health = 100; var r: Dictionary = folk.place(kind,3,deep.place(cell)+Vector3.UP*0.03); r.data.calm = false; await frames(20)
		var look: Vector3 = r.actor.global_position-p.global_position; p._view_yaw = atan2(-look.x,-look.z); await frames(15); if shots: await shot(str(kind))
		var hit := await until(func(): return p.health<100 or p.tumbling(),14.0); check(hit and r.has("bar") and (not is_instance_valid(r.actor) or r.actor.health>0),"%s greift an (%d Leben, Lv. %d)" % [r.look.title,r.look.health,r.look.grade]); p.godmode = true; await frames(60); p.health = 100
		if is_instance_valid(r.actor) and p.tumbling(): await until(func(): return not p.tumbling(),8.0)
		p.teleport_on_foot(hall); await frames(5)
	# Untereinander
	await clear(); folk._calm[1] = INF; var room: Plan = c.plan(3); var middle := room.somewhere(room.cell_of(p.global_position),3,4)
	var rat: Dictionary = folk.place(&"kanal_kroko",3,room.place(middle)+Vector3.UP*0.03); var man: Dictionary = folk.place(&"kanal_penner",3,room.place(room.somewhere(middle,1,2))+Vector3.UP*0.03); man.data.calm = true; w.hideout.at[1] = {"kind":"bin","key":"x","pose":Transform3D(Basis.IDENTITY,p.global_position),"car":NodePath(),"from":p.global_position,"seen":false,"since":0.0}; p.set_physics_process(false)
	check(await until(func(): return not is_instance_valid(man.actor) or man.actor.health<man.look.health or rat.actor.health<rat.look.health,14.0),"Monster und Kanalbewohner bekämpfen sich")
	await clear(); folk._calm[1] = INF; w.hideout.at.clear(); p.set_physics_process(true)
	# Polizei
	w.crime.put_on_mask(1); w.crime._confirm(1,c.surface(p),3); check(w.crime.wanted(1)>0,"gesucht"); folk._patrol[1] = 0.0; check(await until(func(): return w.extras.of(folk.COP).size()>0,12.0),"Polizei steigt hinterher")
	check(await until(func(): return w.extras.of(folk.COP).any(func(r): return r.data.get("foe")==p and r.actor.armed),30.0),"sie findet den Spieler und zielt"); check(w.crime._state(1).position.x<2000.0,"Funk meldet den Ort an der Oberfläche"); await shot("polizei")
	folk._calm[1] = INF; var cop: Dictionary = w.extras.of(folk.COP)[0]; var beast: Dictionary = folk.place(&"kanal_assel",3,cop.actor.global_position+Vector3(1.2,0,0)); check(await until(func(): return not is_instance_valid(cop.actor) or cop.actor.health<cop.look.health or not is_instance_valid(beast.actor) or beast.actor.health<beast.look.health,15.0),"Polizei und Monster kämpfen gegeneinander")
	await clear()
	# Besiegen: Geld, Beute, Enzyklopädie
	folk._calm[1] = INF; var money: int = w.market.account(1).money; var prey: Dictionary = folk.place(&"kanal_ratte",3,p.global_position+Vector3(0,-0.9,-1.5)); await frames(10); prey.actor.suffer(9999,p.global_position,1); await frames(30); check(w.market.account(1).money>money,"Belohnung für Besiegte"); check(load("res://bestiary.gd").entry(&"kanal_ratte").get("group",-1)==5,"steht in der Enzyklopädie")
	# König
	c._note_hole(shaft[2]); await go(8,c.plan(8).up); p.teleport_on_foot(c.plan(8).place(c.plan(8).throne)+Vector3(0,0.95,7.5)); check(await until(func(): return w.extras.of(&"kanal_koenig").size()==1,8.0),"der König sitzt auf seinem Thron"); await frames(30); var king: Node3D = w.extras.of(&"kanal_koenig")[0].actor; var face := king.global_position-p.global_position; p._view_yaw = atan2(-face.x,-face.z); await frames(10); await shot("koenig")
	if shots:
		for level in [2,3,4,5,6,7]:
			await clear(); folk._calm[1] = INF; await go(level,c.plan(level).up); var big: Rect2i = c.plan(level).rooms.reduce(func(a,b): return a if a.get_area()>=b.get_area() else b); p.teleport_on_foot(c.plan(level).place(c.plan(level)._near_floor(big.position+Vector2i.ONE))+Vector3.UP*0.95); p._view_yaw = atan2(-1.0,-1.0); await frames(60); await clear(); await shot("ebene%d" % level)
		w.world_map.show_view(w.world_map.View.UNDER); w._show_panel(w.world_map); await frames(5); await shot("karte"); w._show_panel(null)
	print("failures: ",failures); quit(failures)
