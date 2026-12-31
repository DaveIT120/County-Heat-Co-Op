extends SceneTree
## Faustkampf-Modus: R, Gegner-Lock, Schwung mit der Maus, Ausweichen, Blocken in die richtige Richtung, Bauch und Kopf.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var b: Node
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
func third(title: String, foe: Node3D) -> void:
	if not shots: return
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 45
	var m: Vector3 = (p.global_position+foe.global_position+Vector3.UP*0.9)*0.5; var side: Vector3 = (foe.global_position-p.global_position).slide(Vector3.UP).normalized().cross(Vector3.UP)
	cam.look_at_from_position(m+side*3.4+Vector3.UP*0.5,m+Vector3.UP*0.1); p._set_third_person(true); cam.make_current(); p.model.visible = true
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame; p.model.visible = true
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); p._set_third_person(false)
func press(action: StringName, on := true) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = on
	if on: Input.action_press(action)
	else: Input.action_release(action)
	p.gear.handle_input(e)
func mouse(way: Vector2, n := 4) -> void:
	for i in n:
		var e := InputEventMouseMotion.new(); e.relative = way/n; p.gear.handle_input(e)
func person(at: Vector3, slot: int) -> Node3D:
	w.population._spawn_cheat_npc(slot,"civilian",Transform3D(Basis.IDENTITY,at),100); return w.population._cheat_npcs[slot]
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(8)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.map_movement = true; b = w.brawl; b.set_meta("test",true)
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.population._patrol_at = INF
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var at: Vector3 = w.population._ground(f.point)
	p.teleport_on_foot(at+Vector3.UP*0.95); p.gear.set_equipped(false); await frames(20)
	press(&"reload"); press(&"reload",false); await frames(2)
	check(not b.mine(),"ohne Gegner kein Kampf")
	var way := Vector3.FORWARD.rotated(Vector3.UP,p.facing_heading())
	var foe := person(at+way*2.4,70); await frames(5)
	p._view_yaw += 0.5
	press(&"reload"); press(&"reload",false); await frames(2)
	check(b.mine() and b._foe(b.fights[1])==foe,"R fixiert den Gegner")
	await frames(40)
	var to: Vector3 = (foe.global_position-p.global_position).slide(Vector3.UP)
	check(Vector3.FORWARD.rotated(Vector3.UP,p.facing_heading()).dot(to.normalized())>0.995,"der Blick bleibt am Gegner")
	check(to.length()<1.6 and foe.ko==0,"er kommt heran und stellt sich (%.2f m)" % to.length())
	await own("stellung"); await third("stellung3",foe)
	var entry: Dictionary = b.fights[1]
	var still := func(cover := ""): b._set_beat(1,"stagger",0,0,99.0); entry.guard = cover
	# Schläge
	var before: float
	for blow in [["Haken links",&"fire",[Vector2(-130,0),Vector2(80,0)],1],["Haken rechts",&"aim_weapon",[Vector2(130,0),Vector2(-80,0)],1],["Aufwärtshaken",&"aim_weapon",[Vector2(0,70),Vector2(0,-80)],2],["Von oben",&"fire",[Vector2(0,-70),Vector2(0,80)],3]]:
		entry.hp = 60.0; entry.tilt = 0.0; still.call(); before = entry.hp; b.stamina = 1.0
		press(blow[1]); for m in blow[2]: mouse(m,8)
		check(not b._swing.is_empty() and b._swing.type==blow[3] and b._swing.hand==int(blow[1]==&"aim_weapon"),"%s mit der %s Hand" % [blow[0],"rechten" if blow[1]==&"aim_weapon" else "linken"])
		await frames(9); await own(blow[0].replace(" ","_")); if blow[3]>0: await third(blow[0].replace(" ","_")+"3",foe)
		await frames(30); press(blow[1],false)
		check(entry.hp<before-6.0,"%s trifft (-%.0f)" % [blow[0],before-entry.hp])
	var took := []
	for pull in [0.0,60.0,110.0,175.0]:
		entry.hp = 60.0; entry.tilt = 0.0; entry.most = 400.0; still.call(); b.stamina = 1.0; b._wait = 0.0; before = entry.hp; press(&"fire"); if pull>0.0: mouse(Vector2(-pull,0),8)
		check(absf(b.pulled()-pull*0.006)<0.08 or pull>=167.0 and b.pulled()>0.97,"Anzeige: %d Punkte gezogen = %.2f" % [pull,b.pulled()]); if pull==110.0: b._panel.queue_redraw(); await own("wucht")
		mouse(Vector2(80,0),5); await frames(40); press(&"fire",false); took.append(snappedf(before-entry.hp,0.1))
	print("  Schaden nach Zugweite: ",took); check(took[0]<took[1] and took[1]<took[2] and took[2]<took[3] and took[3]>took[0]*2.5,"weiter gezogen, mehr Schaden"); entry.most = 60.0
	still.call(); press(&"fire"); mouse(Vector2(0,90)); check(b._swing.is_empty() and b._load=="low" and b.intent()=="low_left","nur nach unten ziehen schlägt nicht, es holt aus"); await own("ausholen"); press(&"fire",false); await frames(12)
	press(&"fire"); mouse(Vector2(0,-90)); check(b._swing.is_empty() and b._load=="top" and b.intent()=="top","nur nach oben auch nicht: keine Gerade in die Mitte mehr"); press(&"fire",false); await frames(12)
	entry.hp = 60.0; entry.tilt = 0.0; still.call(); b.stamina = 1.0; b._wait = 0.0; before = entry.hp; var middle := InputEventMouseButton.new(); middle.button_index = MOUSE_BUTTON_MIDDLE; middle.pressed = true; p.gear.handle_input(middle)
	check(not b._swing.is_empty() and b._swing.type==b.KICK,"Mausrad drücken tritt"); await frames(9); await own("tritt"); await frames(3); await third("tritt3",foe); await frames(40)
	check(entry.hp<before-9.0 and entry.tilt>0.55,"Tritt trifft (-%.0f) und nimmt ihm fast die Balance (%.2f)" % [before-entry.hp,entry.tilt])
	b.tilts = {}; entry.tilt = 0.0; entry.hp = 60.0; still.call(); entry.beat.kind = "rest"; entry.guard = "mid"; entry.cover_next = INF; before = entry.hp; b.stamina = 1.0; b._wait = 0.0; b.kick(); await frames(30)
	check(entry.hp>before-3.0 and float(b.tilts.get(1,0.0))>0.2,"er pariert den Tritt in der Mitte, ich wanke (%.2f)" % float(b.tilts.get(1,0.0))); b.tilts = {}; await frames(40)
	# Er folgt der Hand mit Verspätung: Finte
	entry.slip_next = INF; entry.skill = 0.5; still.call(); entry.beat.kind = "rest"; entry.guard = "low"; entry.cover_next = INF; press(&"fire"); mouse(Vector2(30,0),1); for i in 3: b._trail.clear(); mouse(Vector2(10,0),1)
	await frames(6); check(b.intent()=="left" and entry.guard=="low","er reagiert nicht sofort auf die Hand"); await frames(40); check(entry.guard=="left","dann deckt er die angedeutete Seite"); await frames(12); await own("deckt_links"); await third("deckt_links3",foe)
	entry.hp = 60.0; before = entry.hp; b.stamina = 1.0; b._trail.clear(); mouse(Vector2(-20,65),6); mouse(Vector2(0,-90),6); await frames(14); check(entry.hp<before-6.0 and b._said=="Aufwärtshaken!","angetäuscht: der Aufwärtshaken kommt durch (%s)" % b._said); press(&"fire",false); await frames(30)
	for key in b.COVER:
		still.call(); entry.beat.kind = "rest"; entry.guard = key; entry.cover_next = INF; entry.hint = ""; await frames(25); await third("deckt_%s3" % key,foe); if key in ["top","mid"]: await own("deckt_%s" % key)
	entry.hp = 60.0; still.call(); entry.beat.kind = "rest"; entry.guard = "left"; entry.cover_next = INF; before = entry.hp; b.stamina = 1.0; b._wait = 0.0; entry.skill = 0.0
	press(&"fire"); mouse(Vector2(80,0)); await frames(30); press(&"fire",false)
	check(entry.hp>before-3.0 and entry.hp<before,"seine Deckung links hält den Haken")
	check(b.sector(1,-1)=="left" and b.sector(2,1)=="low_right" and b.sector(3,0)=="top" and b.sector(0,0)=="mid","Richtungsring: jede Schlagart hat ihr Feld")
	# Schläge des Gegners
	var test := func(type: int, side: int, setup: Callable) -> int:
		p.health = 100; b.tilts = {}; b.stamina = 1.0; still.call(); p.dash = Vector3.ZERO; p.teleport_on_foot(foe.global_position+(p.global_position-foe.global_position).slide(Vector3.UP).normalized()*1.3+Vector3.UP*0.95); await frames(3); setup.call(); await frames(25)
		b._set_beat(1,"wind",type,side,0.3); await frames(14); await frames(18); var lost: int = 100-p.health
		press(&"interact",false); Input.action_release(&"lean_left"); Input.action_release(&"lean_right"); p._wants_crouch = false; b.dodge = 0.0; await frames(25); return lost
	var nothing := func(): pass
	check(await test.call(0,0,nothing)>0 and await test.call(1,-1,nothing)>0 and await test.call(2,-1,nothing)>0 and await test.call(3,0,nothing)>0,"ohne Abwehr trifft alles")
	check(await test.call(0,0,func(): press(&"interact"))==0,"F in der Mitte pariert den Tritt")
	check(await test.call(1,-1,func(): press(&"interact"))>0,"F allein reicht gegen den Haken nicht")
	check(await test.call(1,-1,func(): press(&"interact"); mouse(Vector2(-90,0)))==0,"Block nach links führen stoppt den Haken von links")
	check(await test.call(1,-1,func(): press(&"interact"); mouse(Vector2(90,0)))>0,"falsche Seite hilft nicht")
	check(await test.call(1,1,func(): press(&"interact"); mouse(Vector2(90,0)))==0,"Block nach rechts gegen den Haken von rechts")
	check(await test.call(3,0,func(): press(&"interact"))>0,"Block in der Mitte reicht von oben nicht"); check(await test.call(3,0,func(): press(&"interact"); mouse(Vector2(0,-90)))==0,"Block nach oben stoppt den Schlag von oben"); check(await test.call(1,-1,func(): p._wants_crouch = true)>0,"Ducken allein hilft nicht mehr")
	check(await test.call(3,0,func(): Input.action_press(&"lean_left"))==0,"Q weicht dem Schlag von oben aus")
	check(await test.call(1,-1,func(): Input.action_press(&"lean_right"))==0,"E weicht dem Haken von links aus")
	check(await test.call(2,-1,func(): press(&"interact"))>0,"Aufwärtshaken trotz Block in der Mitte")
	check(await test.call(2,-1,func(): press(&"interact"); mouse(Vector2(-30,80)))==0,"Block nach unten stoppt den Aufwärtshaken")
	p.health = 100; b.tilts = {}; b.stamina = 1.0; still.call(); await frames(30); b._set_beat(1,"wind",3,0,0.3); await frames(10); var here: Vector3 = p.global_position; b._dodge_wait = 0.0; press(&"lean_far"); await frames(20); press(&"lean_far",false)
	check(p.health==100 and p.global_position.distance_to(here)>0.4,"ALT weicht mit einem Schritt aus (%.2f m)" % p.global_position.distance_to(here))
	if shots:
		still.call(); press(&"interact"); mouse(Vector2(-90,0)); b._set_beat(1,"wind",1,-1,0.8); await frames(44); await own("block_links"); await third("block_links3",foe); press(&"interact",false)
		press(&"interact"); mouse(Vector2(40,90)); b._set_beat(1,"wind",2,1,0.8); await frames(40); await own("block_bauch"); await third("block_bauch3",foe); press(&"interact",false); p._wants_crouch = false
		press(&"interact"); mouse(Vector2(0,-90)); b._set_beat(1,"wind",3,0,0.8); await frames(38); await own("von_oben"); await third("von_oben3",foe); press(&"interact",false)
	# Balance: voll geladen wirft der nächste Treffer um
	entry.hp = 400.0; entry.most = 400.0; entry.tilt = 0.0; p.health = 100; p.godmode = true
	var hits := 0
	for i in 12:
		still.call(); p.teleport_on_foot(foe.global_position+(p.global_position-foe.global_position).slide(Vector3.UP).normalized()*1.3+Vector3.UP*0.95); await frames(3)
		b._swing = {}; b._wait = 0.0; b.stamina = 1.0; b.throw(1,i%2,1.0); await frames(24); hits += 1
		if i==1: check(entry.tilt>0.3 and entry.tilt<0.7,"Treffer laden seine Balance (%.2f)" % entry.tilt); await own("balance")
		if entry.beat.kind=="down": break
	check(entry.beat.kind=="down" and hits>=4 and hits<=8,"voll: der nächste Treffer wirft ihn um (nach %d)" % hits)
	await own("umgeworfen"); await third("umgeworfen3",foe); await frames(50); await own("liegt"); await third("liegt3",foe)
	before = entry.hp; var kind: String = entry.beat.kind
	p.teleport_on_foot(foe.global_position+(p.global_position-foe.global_position).slide(Vector3.UP).normalized()*1.1+Vector3.UP*0.95); await frames(3)
	b._swing = {}; b._wait = 0.0; b.throw(2,0,1.0); await frames(12); await third("drauf3",foe); await frames(14); check(entry.hp<before-5.0 and kind=="down" and entry.beat.kind=="down","am Boden trifft man weiter (-%.0f)" % (before-entry.hp))
	var hurt := false
	for i in 60*4:
		if entry.beat.kind=="wind": hurt = true
		await physics_frame
		if i==60: await third("aufstehen3",foe)
		if entry.beat.kind!="down": break
	check(not hurt and entry.beat.kind!="down" and b._dolls.is_empty() and foe.body.visible,"danach steht er wieder auf"); await frames(40); check(foe.low<0.05 and foe.global_position.y<p.global_position.y-0.5,"und steht richtig"); await third("steht3",foe)
	# Ich selbst
	p.godmode = false; p.health = 100; b.tilts = {}; still.call(); hits = 0
	for i in 12:
		p.health = 100; b._set_beat(1,"wind",1,-1,0.2); await frames(16); hits += 1
		if b.floored(): break
	check(b.floored() and hits>=4,"meine Balance ist voll, ich fliege um (nach %d)" % hits); await frames(30); await own("ich_liege")
	b._set_beat(1,"rest",0,0,9.0); await frames(45); p.health = 100; b._set_beat(1,"wind",0,0,0.2); await frames(16); check(p.health<100,"am Boden bin ich wehrlos"); press(&"fire"); mouse(Vector2(90,0)); press(&"fire",false); check(b._swing.is_empty(),"und kann nicht schlagen"); still.call()
	for i in 60*5:
		await physics_frame
		if not b.floored(): break
	check(not b.floored() and b.mine() and b.tilts[1]<0.1,"ich stehe wieder, der Kampf geht weiter"); await frames(40)
	entry.hp = 60.0; entry.most = 60.0
	# Er denkt selbst, und am Ende liegt er
	b._set_beat(1,"rest",0,0,0.2); var kinds := {}; p.godmode = true
	for i in 60*25:
		await physics_frame
		if entry.beat.kind=="wind": kinds[int(entry.beat.type)] = true
	check(kinds.size()>=3,"er greift verschieden an (%s)" % str(kinds.keys()))
	b.tilts = {}
	for i in 400:
		b.tilts = {}; b._set_beat(1,"stagger",0,0,99.0); await physics_frame
		if not b.floored() and i>60: break
	entry.hp = 5.0; b._set_beat(1,"stagger",0,0,99.0); entry.guard = ""
	for i in 40:
		if (foe.global_position-p.global_position).slide(Vector3.UP).length()<1.5: break
		p.global_position += (foe.global_position-p.global_position).slide(Vector3.UP).normalized()*0.1; await frames(1)
	b.stamina = 1.0; press(&"fire"); mouse(Vector2(90,0)); await frames(30); press(&"fire",false); print("  zuletzt ",entry.hp," ",entry.beat," gap ",(foe.global_position-p.global_position).length()," ",b._said," boden ",b.floored()," wait ",b._wait," kampf ",b.fights.keys())
	check(foe.ko==1 and foe.health>0 and not b.mine(),"ohne Kraft geht er k. o., der Kampf ist vorbei")
	var other := person(p.global_position-Vector3.UP*0.9+Vector3.FORWARD.rotated(Vector3.UP,p.facing_heading())*2.0,71); await frames(5)
	press(&"reload"); press(&"reload",false); await frames(5); check(b.mine(),"nächster Gegner")
	press(&"reload"); press(&"reload",false); await frames(5); check(not b.mine() and other.brawl==Vector3.ZERO,"R beendet den Kampf")
	print("ERGEBNIS ",failures); quit(failures)
