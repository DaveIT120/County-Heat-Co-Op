extends SceneTree
## Viertel, Banden, Warnungen, Boss mit Auftritt, Räumung und Übernahme. Mit -- shots: Bilder.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var g: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	var before := root.get_camera_3d()
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); before.make_current()
## Freie Richtung um den Spieler, in den Gassen steht sonst schnell eine Wand dazwischen.
func open_way(reach: float) -> Vector3:
	var best := Vector3.FORWARD; var far := 0.0
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/16.0)
		var hit := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position,p.global_position+way*reach,1))
		var gap: float = reach if hit.is_empty() else p.global_position.distance_to(hit.position)
		if gap>far: far = gap; best = way
	return best
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(12)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); g = w.gangs; p.godmode = true
	await frames(90)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF
	g.found_all(77)
	for area in g.areas: print("  ",area.name," · ",area.title," · ",area.kind," · ",area.total," · ",area.boss.name," (",area.boss.title,")")
	var kinds: Array = g.areas.map(func(a): return a.kind)
	check(g.areas.size()==9 and kinds.count("uhrwerk")==1 and kinds.has("police") and kinds.has("rich") and kinds.count("gang")>=5,"neun Viertel, gemischt")
	var titles := {}
	for a in g.areas:
		if a.kind=="gang": titles[a.title] = true
	check(titles.size()==kinds.count("gang"),"jede Bande hat eigenen Namen")
	var index: int = kinds.find("gang")
	w._show_panel(w.world_map); await frames(10); w.world_map.show_view(2); await frames(20); await shot("karte")
	w.world_map._pick_area(w.world_map._chart.get_center()+(g.areas[index].center-w.world_map._center)*w.world_map._chart.size.x/w.world_map._span)
	await frames(60); await shot("boss_vorschau")
	check(w.world_map._gang_panel.visible,"Boss-Vorschau"); w._show_panel(null)
	# In das Viertel gehen
	var area: Dictionary = g.areas[index]
	var spot: Dictionary = w.characters.sidewalk(area.center)
	p.teleport_on_foot(spot.at+Vector3.UP*0.95)
	check(await until(func(): return g.members(index).size()>=2,3000),"Mitglieder laufen herum: %d" % g.members(index).size())
	# Niemand ist von sich aus feindlich, auch nicht mit Maske und Waffe
	for r in g.members(index): w.extras.remove(r.id)
	await frames(3)
	var one: Dictionary = g.enlist(index,p.global_position-Vector3.UP*0.85+open_way(12)*5.0)
	w.crime.put_on_mask(1); p.gear.set_equipped(true)
	await frames(60*12)
	check(one.actor.defense_peer==0 and not g.hostile(index,1),"Bande lässt auch einen Maskierten in Ruhe")
	one.actor.global_position = p.global_position-Vector3.UP*0.85+open_way(12)*6.0; one.actor.suffer(20,p.global_position,1)
	check(await until(func(): return one.actor.defense_peer==1,600),"erst nach einem Angriff schießt sie zurück")
	var others: Array = range(9).filter(func(i): return i!=index and g.hostile(i,1))
	check(others.is_empty(),"andere Banden halten sich heraus")
	await shot("angriff",one.actor.global_position+Vector3(2,1.8,2.6),one.actor.global_position+Vector3.UP*1.2)
	# Aufräumen bis zum Boss
	var money: int = w.market.account(1).money
	one.actor.suffer(9999,p.global_position,1); await frames(3)
	check(int(area.alive)==0 or int(g.areas[index].alive)==int(g.areas[index].total)-1 and w.market.account(1).money>money,"Abschuss zählt und bringt Geld")
	# Entdeckt: Anruf, Trupp, am Ende der Boss. Keine Polizei, keine Sanitäter
	for r in g.members(index): w.extras.remove(r.id)
	w.crime.set_masked(1,true) if w.crime.has_method("set_masked") else null
	g._alarm.clear(); g._dead.clear(); g._heat.clear()
	g.areas[index].alive = 7
	var near: Dictionary = g.enlist(index,p.global_position-Vector3.UP*0.85+Vector3(0,0,-9)); near.actor.rotation.y = PI
	var other: Dictionary = g.enlist(index,p.global_position-Vector3.UP*0.85+Vector3(2,0,-10)); other.actor.rotation.y = PI
	near.actor.suffer(9999,p.global_position,1)
	check(await until(func(): return int(g._alarm.get(index,{}).get("caller",0))==other.id,300),"der andere ruft an")
	await shot("anruf",other.actor.global_position+Vector3(1.6,1.7,2.4),other.actor.global_position+Vector3.UP*1.3)
	check(await until(func(): return g.members(index).size()>=4,600),"Trupp rückt an: %d" % g.members(index).size())
	check(w.crime.wanted(1)==0 and not w.population._pending_units.any(func(u): return u.role in ["medical","police"]) and w.gore._scenes.is_empty(),"weder Polizei noch Sanitäter noch Tatort")
	check(g.war_zone(p.global_position,1),"Umstehende mischen sich nicht ein")
	for i in 90:
		for r in g.members(index): r.actor.suffer(9999,p.global_position,1)
		await frames(20)
		if g.areas[index].phase!="held": break
	await frames(20); await shot("zaehler")
	check(await until(func(): return not g.boss_of(index).is_empty(),3000),"alle weg: Boss tritt an")
	var boss: Dictionary = g.boss_of(index)
	if boss.is_empty(): quit(1); return
	check(g._show>=0.0 and g._cam.current and w.execution.protects(1),"kurze Szene, Spieler ist geschützt")
	await until(func(): return g._show>1.2,200); await shot("szene_a")
	await until(func(): return g._show>3.4,300); await shot("szene_b")
	check(await until(func(): return g._show<0.0,400) and p.input_enabled and not g._cam.current,"Szene zu Ende, Steuerung zurück")
	check(await until(func(): return boss.actor.defense_peer==1,900),"Boss kämpft"); await frames(30); await shot("bosskampf")
	var full: int = boss.actor.health
	boss.actor.receive_shot(200,p.global_position,1,1.0); await frames(2)
	check(full>=900 and boss.actor.health>=full-70,"Boss hält viel aus: %d Leben, ein Schuss nimmt höchstens 65" % full)
	var near_npc: Dictionary = w.extras.spawn(&"neighbor",p.global_position+Vector3(6,-0.85,0),0.0,{"title":"Test","seed":3},{"phase":"calm","pause":0.0,"goal":p.global_position+Vector3(30,-0.85,0),"side":1.0,"next":0.0})
	boss.actor.suffer(9999,p.global_position,1); await frames(4)
	check(boss.actor.health>0 and g._mode=="tod","Todesszene statt Umfallen")
	var stood: Vector3 = near_npc.actor.global_position
	await frames(60); await shot("tod_a"); await frames(120); await shot("tod_b")
	check(near_npc.actor.global_position.distance_to(stood)<0.05,"Umstehende sind so lange eingefroren")
	check(await until(func(): return not is_instance_valid(boss.actor) or boss.actor.health<=0,400),"danach ist er wirklich tot")
	for i in 30:
		for r in g.members(index): r.actor.suffer(9999,p.global_position,1)
		await frames(10)
		if g.areas[index].phase=="free": break
	check(g.areas[index].phase=="free","Viertel geräumt")
	check(w.market.account(1).money>money+3000,"Belohnung $%d" % (w.market.account(1).money-money))
	var state: Array = g.export_state()
	g.areas[index].until = 0.0
	check(await until(func(): return g.areas[index].phase=="held",200),"später übernimmt: %s" % g.areas[index].title)
	g.restore(state); check(g.areas[index].phase=="free" and g.areas.size()==9,"Speichern und Laden")
	# Seltener Boss mit passenden Leuten und Beute; Fähigkeiten laufen alle durch
	g.areas[index].phase = "held"
	print("  ",g.cheat_boss(&"metzger",p))
	check(g.areas[index].boss.get("id","")==&"metzger" and g.members(index).all(func(r): return r.look.has("appearance") and r.look.appearance.sets==["m_metzger"]),"Metzger mit Leuten in passender Kleidung")
	await until(func(): return g._show>1.4,300); await shot("metzger_a"); await until(func(): return g._show>3.2,300); await shot("metzger_b")
	await until(func(): return g._show<0.0,500)
	boss = g.boss_of(index)
	for r in g.members(index): w.extras.remove(r.id)
	boss.actor.suffer(9999,p.global_position,1); await until(func(): return boss.actor.health<=0,500); await frames(20)
	check(w.field_site._pickups.values().any(func(x): return x.item==&"trophy_metzger"),"Schweinsmaske liegt da")
	for power in (g.powers.SPEC if not shots else {}):
		for r in w.extras.all.values(): w.extras.remove(r.id)
		g.areas[index].phase = "held"; g.areas[index].alive = 6
		p.teleport_on_foot(spot.at+Vector3.UP*0.95); await frames(3)
		g.enter_boss(index,w.population._ground(Vector2(p.global_position.x,p.global_position.z)+Vector2(0,-6)),p)
		boss = g.boss_of(index); g._end_show()
		boss.data.power = power; boss.data.since = -99.0; boss.data.power_at = 0.0
		for r in g.members(index): w.extras.remove(r.id)
		var ran := await until(func(): return int(boss.data.get("act",{}).get("stage",0))==1,400)
		await frames(26); await shot("kraft_"+power,p.global_position+Vector3(5,2.6,3.5),p.global_position+Vector3(0,0.3,-3))
		check(ran and await until(func(): return boss.data.get("act",{}).is_empty(),400),"Fähigkeit "+power)
		await frames(200)
	# Krieg und Nachwuchs
	for r in w.extras.all.values(): w.extras.remove(r.id)
	g.found_all(77)
	var front: Array = g._fronts.filter(func(f): return g._rivals(f[0],f[1]))[0]
	p.teleport_on_foot(w.population._ground(g._centers[front[1]]+Vector2(25,0))+Vector3(0,0.95,0)); await frames(60)
	for r in w.extras.all.values(): w.extras.remove(r.id)
	var made := false
	for i in 20:
		made = g._visit(front[0],front[1],p,w.clock.seconds())
		if made: break
		await frames(5)
	check(made,"eine Bande taucht im Viertel der anderen auf")
	var before: int = g.areas[front[0]].alive+g.areas[front[1]].alive
	await frames(200); await shot("bandenkrieg")
	check(await until(func(): return g.areas[front[0]].alive+g.areas[front[1]].alive<before,3000),"sie schießen sich gegenseitig ab")
	g.areas[index].alive = 5; g.areas[index].erase("hunted")
	for i in 60:
		g._join_tick = 0.0; g._wage_war(w.clock.seconds())
	check(g.areas[index].alive>5,"Nachwuchs: jetzt %d" % g.areas[index].alive)
	# Uhrwerk: Wachen, Kranich ohne Kräfte, Münze, Auftrag frei
	for r in w.extras.all.values(): w.extras.remove(r.id)
	var clock: int = g.areas.map(func(a): return a.kind).find("uhrwerk")
	var save: Dictionary = w.heist._save_data(); save.erase("completed_count"); w.heist._set_save(save)
	check(not g.clock_open(),"Auftrag für das Uhrwerk ist noch gesperrt")
	p.teleport_on_foot(w.population._ground(Vector2(g.CLOCK_SITE.get_center().x,g.CLOCK_SITE.end.y+30.0))+Vector3(0,0.95,0)); await frames(20)
	check(await until(func(): return g.members(clock).size()>=2,3000),"Uhrwerk-Wachen stehen draußen: %d" % g.members(clock).size())
	await shot("uhrwerk")
	for i in 120:
		for r in g.members(clock): r.actor.suffer(9999,p.global_position,1)
		await frames(20)
		if g.areas[clock].phase!="held": break
	check(await until(func(): return not g.boss_of(clock).is_empty(),3000),"Kranich kommt selbst")
	var king: Dictionary = g.boss_of(clock)
	if not king.is_empty():
		check(str(king.data.power)=="","ohne Kräfte")
		await until(func(): return g._show<0.0,500)
		var cut: int = king.actor.health
		while is_instance_valid(king.actor) and not king.actor.has_meta("dying"): king.actor.suffer(60,p.global_position,1); await frames(2)
		await frames(3); check(g._mode=="münze" and king.actor.health>cut*0.3,"kurzer Kampf, dann die Münze")
		await until(func(): return g._show>2.0,300); await shot("muenze_a"); await until(func(): return g._show>4.0,300); await shot("muenze_b")
		check(w.players.get_node("1").heist_time_scale<0.5,"Spieler ist verlangsamt")
		await until(func(): return g.clock_open(),500); print("  DBG ",g.boss_of(clock)," ",g.areas[clock].phase," ",g.areas[clock].get("done"))
		check(await until(func(): return g.clock_open(),50) and g.boss_of(clock).is_empty(),"er ist weg, der Auftrag ist frei")
		check(g.export_state()[clock].get("done",false),"bleibt gespeichert")
	print("failures ",failures)
	quit(failures)
