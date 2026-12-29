extends SceneTree
## Neues Spiel: Müllcontainer, Geld, Faustkampf, Aufwachen in der eigenen Bude mit Radio.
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
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func until(t: float) -> void:
	for i in 60*40:
		if w.intro.time>=t or w.intro.phase=="": return
		await physics_frame
func press(action: StringName, on := true) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = on; p.gear.handle_input(e)
func mouse(way: Vector2) -> void:
	for i in 4:
		var e := InputEventMouseMotion.new(); e.relative = way/4; p.gear.handle_input(e)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	const Profiles := preload("res://county_profiles.gd")
	var id := "0123456789abcdef0123456789abcdef"
	w.profiles.entries = {id:Profiles.sanitize({"id":id,"name":"Test","skin":0,"hair":1,"boxers":1})}; w.profiles.active_id = id
	await frames(5)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.new_checkpoint(); p = w.players.get_node("1")
	w.population.road_traffic.set_physics_process(false); w.events._wait = INF
	check(w.intro.phase=="alley" and w.intro.showing(),"neues Spiel beginnt mit dem Intro")
	var key: String = w.starter.key_for(id)
	check(key!="" and w.furniture.can_order(1,key) and w.property_owners[key].furniture.size()>=9,"eigene Bude %s mit %d Möbeln" % [key,w.property_owners[key].furniture.size()])
	check(w.save_request>0,"schon gespeichert")
	for at in [2.6,3.6,4.9,5.7,6.2,7.9,10.1,12.2,14.7,16.8,18.4,21.3]:
		await until(at); await own("a%04.1f" % at)
	check(p.velocity==Vector3.ZERO,"man schaut nur zu")
	for i in 200:
		if w.intro.phase=="fight": break
		await physics_frame
	await frames(8)
	check(w.intro.phase=="fight" and w.brawl.mine() and w.brawl.fights[1].gentle and p.input_enabled,"dann der Kampf ums Geld")
	await frames(30); await own("kampf1")
	press(&"reload"); check(w.brawl.mine(),"weglaufen geht nicht")
	# Zu verlieren ist der Kampf nicht: ein Lebenspunkt bleibt immer, und aus der Gasse kommt keiner heraus.
	check(is_instance_valid(w.intro._fence),"unsichtbare Wände stehen")
	p.health = 6
	for i in 60*25:
		await physics_frame
		if p.health==1: break
	for i in 60*4: await physics_frame
	check(w.intro.phase=="fight" and p.health==1 and w.brawl.mine(),"bei 1 HP geht es weiter")
	p.apply_damage(500,p.global_position); check(p.health==1,"auch von außen nicht tot zu kriegen")
	var foe: Node3D = w.brawl.fights[1].foe; var kinds := []
	for i in 60*60:
		if i%50==0 and w.brawl.mine():
			p.health = 100; w.brawl.stamina = 1.0
			press(&"fire" if i%100==0 else &"aim_weapon"); mouse(Vector2(0,-90) if i%150==0 else Vector2(90 if i%100==0 else -90,0)); press(&"fire",false); press(&"aim_weapon",false)
		if w.brawl.mine() and w.brawl.fights[1].beat.kind=="wind" and not kinds.has(int(w.brawl.fights[1].beat.type)):
			kinds.append(int(w.brawl.fights[1].beat.type)); await frames(14); await own("lernen%d" % kinds.back())
		await physics_frame
		if w.intro.phase!="fight": break
	check(w.intro.phase=="win" and foe.ko==1 and not is_instance_valid(w.intro._fence),"gewonnen, Wände weg")
	for at in [2.4,3.9,5.6,7.6]:
		await until(at); await own("w%.1f" % at)
	var money: int = w.market.account(1).money
	for i in 60*8:
		await physics_frame
		if w.intro.phase=="bed": break
	check(w.intro.phase=="bed","Aufwachen")
	for at in [2.8,4.6,6.2,7.6]:
		await until(at); await own("b%.1f" % at)
	for i in 60*8:
		await physics_frame
		if w.intro.phase=="": break
	await frames(20)
	check(w.intro.phase=="" and p.input_enabled and not w.intro._layer.visible,"danach kann man spielen")
	var row: Node3D = w.city.get_node(key)
	check(row.inside_footprint(p.global_position,0.0),"man steht in der eigenen Wohnung")
	check(w.market.account(1).money==money+1000,"das Geld gehört dir ($%d)" % w.market.account(1).money)
	check(fposmod(w.clock.minutes,1440.0)>=479.0 and fposmod(w.clock.minutes,1440.0)<500.0,"es ist Morgen")
	var radio: Node3D = null
	for prop in get_nodes_in_group("home_furniture"):
		if prop.get_meta("furniture_item")=="radio": radio = prop
	check(radio!=null and radio.has_node("Musik") and radio.get_node("Musik").stream.resource_path.ends_with("regenfenster.ogg"),"das Radio spielt")
	var names := {}
	for i in 3:
		w.home_use._do(1,"radio",key,int(radio.get_meta("furniture_id")),{}); await frames(20)
		names[radio.get_node("Musik").stream.resource_path if radio.has_node("Musik") else "aus"] = true
	check(names.size()==3 and names.has("aus"),"Sender lassen sich umstellen %s" % str(names.keys()))
	w.home_use._do(1,"radio",key,int(radio.get_meta("furniture_id")),{}); await frames(5)
	check(not w.crime.viable(row) and not w.security.is_locked(row.front_door),"niemand bricht ein, die Tür ist offen")
	if shots:
		await own("wohnung1"); p._view_yaw += PI*0.5; p._sync_cameras(); await frames(3); await own("wohnung2"); p._view_yaw += PI*0.75; p._sync_cameras(); await frames(3); await own("wohnung3")
		var cam := Camera3D.new(); w.add_child(cam); cam.fov = 80; var m: Rect2 = row.generated_floor(0).rooms[0].rect
		cam.look_at_from_position(row.to_global(Vector3(m.end.x-0.2,2.6,m.end.y-0.2)),row.to_global(Vector3(m.position.x+0.6,0.4,m.position.y+1.2))); cam.make_current(); await own("wohnung4"); cam.queue_free()
	# Weg und nach dem Tod wieder zu Hause
	p.teleport_on_foot(Vector3(300,1,15)); await frames(60*15)
	check(w.city.has_node(key) and w.go_home(p).begins_with("Willkommen"),"/home findet die Bude")
	p.teleport_on_foot(Vector3(200,1,15)); await frames(5); p.apply_damage(999,p.global_position+Vector3.RIGHT,&"",&"head"); await frames(5)
	for i in 900:
		await physics_frame
		if p._respawn_after>0.0: p.wake_clock(1.0/60.0)
		if p.health>0: break
	await frames(5); check(row.inside_footprint(p.global_position,0.0),"nach dem Tod wacht man in der Bude auf")
	# Überspringen
	w.intro.start(); await frames(60); var e := InputEventAction.new(); e.action = &"jump"; e.pressed = true; w.intro._unhandled_input(e)
	check(w.intro.phase=="bed","Leertaste überspringt zum Aufwachen")
	for i in 60*10: await physics_frame
	check(w.intro.phase=="" and p.input_enabled,"und weiter geht es")
	for file in preload("res://county_checkpoint.gd").files(id): DirAccess.remove_absolute(ProjectSettings.globalize_path(preload("res://county_checkpoint.gd").DIR+file))
	print("ERGEBNIS ",failures); quit(failures)
