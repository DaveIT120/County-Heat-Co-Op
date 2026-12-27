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
	# Warnungen
	for r in g.members(index): w.extras.remove(r.id)
	await frames(3)
	var one: Dictionary = g.enlist(index,p.global_position-Vector3.UP*0.85+Vector3(0,0,-6)); one.actor.rotation.y = PI
	p.gear.set_equipped(false)
	check(await until(func(): return int(g._temper(index,1).level)==1,300),"erste Warnung")
	check(one.actor.defense_peer==0,"schießt noch nicht")
	await shot("warnung",one.actor.global_position+Vector3(2,1.8,2.6),one.actor.global_position+Vector3.UP*1.2)
	var start: float = w.clock.seconds()
	check(await until(func(): return one.actor.defense_peer==1,60*30),"nach drei Warnungen schießt er (%.0f s)" % (w.clock.seconds()-start))
	check(w.clock.seconds()-start>9.0,"mehr als neun Sekunden Zeit zum Gehen")
	# Aufräumen bis zum Boss
	var money: int = w.market.account(1).money
	one.actor.suffer(9999,p.global_position,1); await frames(3)
	check(int(area.alive)==0 or int(g.areas[index].alive)==int(g.areas[index].total)-1 and w.market.account(1).money>money,"Abschuss zählt und bringt Geld")
	g.areas[index].alive = ceili(g.areas[index].total*0.35)
	for r in g.members(index): w.extras.remove(r.id)
	check(await until(func(): return not g.boss_of(index).is_empty(),3000),"Boss tritt an")
	var boss: Dictionary = g.boss_of(index)
	check(g._show>=0.0 and g._cam.current and w.execution.protects(1),"kurze Szene, Spieler ist geschützt")
	await until(func(): return g._show>1.2,200); await shot("szene_a")
	await until(func(): return g._show>3.4,300); await shot("szene_b")
	check(await until(func(): return g._show<0.0,400) and p.input_enabled and not g._cam.current,"Szene zu Ende, Steuerung zurück")
	check(await until(func(): return boss.actor.defense_peer==1,900),"Boss kämpft")
	boss.actor.suffer(9999,p.global_position,1); await frames(4)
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
	print("failures ",failures)
	quit(failures)
