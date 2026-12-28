extends SceneTree
## Rückmeldungen vom 28. Dezember: Laden verrät nichts, Katalog-Meldung je Seltenheit, belegte Stühle, Kampfmodus nur freiwillig, Waffe ansehen beim Laufen, Kopf im Kampf.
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
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam: Camera3D = null
	if from.is_finite(): cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: before.make_current(); cam.queue_free()
func press(action: StringName, on := true) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = on; Input.parse_input_event(e); Input.flush_buffered_events()
func key(action: StringName) -> void:
	for source in InputMap.action_get_events(action):
		if source is InputEventKey:
			var e: InputEventKey = source.duplicate(); e.pressed = true; Input.parse_input_event(e); Input.flush_buffered_events(); await physics_frame
			e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); Input.flush_buffered_events(); return
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	const Book := preload("res://encyclopedia.gd"); Book.dry = true
	seed(5); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.vents._flank = INF; w.fbi._wait = INF
	Book.use("feedback"); Book._found = {}
	# Läden
	const Shop := preload("res://clothing_shop_panel.gd"); Shop.tab = "Kopf"; var shop: Control = Shop.new(); shop.gear = p.gear; shop.market = w.market
	var layer := CanvasLayer.new(); layer.layer = 40; root.add_child(layer); var back := ColorRect.new(); back.color = Color("#10181c"); back.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(back); layer.add_child(shop); shop.size = Vector2(900,560); await frames(6)
	var texts := func(box: Node) -> Array: return box.find_children("*","Label",true,false).map(func(l): return l.text)
	check("????" in texts.call(shop) and not texts.call(shop).any(func(t): return "Zylinder" in t),"Laden verrät Vespers Zylinder nicht"); Shop.chosen = &"vespers_hat"; shop._show(); await frames(2); check(not texts.call(shop).any(func(t): return "Zylinder" in t),"auch angeklickt nicht"); await shot("laden")
	w.market._unlock_keepsake(1,&"vespers_hat"); shop._fill(); await frames(2); check(texts.call(shop).any(func(t): return "Zylinder" in t),"freigeschaltet steht er da"); shop.free()
	const Guns := preload("res://gun_shop_panel.gd"); Guns.tab = "Sammlerstücke"; var guns: Control = Guns.new(); guns.gear = p.gear; guns.market = w.market; layer.add_child(guns); guns.size = Vector2(900,560); await frames(6)
	check(not texts.call(guns).any(func(t): return "Kranich" in t) and guns.find_children("*","TextureRect",true,false).any(func(t): return t.modulate.a==0.0),"Waffenladen verrät Kranichs Revolver nicht"); await shot("waffen"); layer.free()
	# Katalog-Meldung
	const Popup := preload("res://unlock_popup.gd")
	check(Popup.rank(&"vespers_hat")==5 and Popup.rank(&"county_blazer")<5 and Popup.LOOKS[5][0]>Popup.LOOKS[0][0] and Popup.LOOKS[5][2]>Popup.LOOKS[0][2],"Sammlerstück größer und lauter als ein gewöhnliches Stück")
	Popup.show_unlock(w,&"county_blazer","Im Katalog freigeschaltet · ab jetzt im Kleidungsladen"); Popup.show_unlock(w,&"vespers_hat","Test"); await frames(40)
	var pops := get_nodes_in_group(&"unlock_popup"); check(pops.size()==2 and pops[0].visible and not pops[1].visible,"Meldungen nacheinander"); await shot("meldung")
	check(await until(func(): return get_nodes_in_group(&"unlock_popup").size()==1 and get_nodes_in_group(&"unlock_popup")[0].visible,8.0),"dann die nächste"); await frames(40); await shot("meldung_gross")
	var van: Node3D = w.market.vans.values()[0]; var pattern: StringName = preload("res://outfit_catalog.gd").PATTERNS.keys()[1]
	van.trunk.inventory.slots.append({"item":pattern,"quantity":1,"seller":1}); var offer: Dictionary = w.market.quote(van,1); check(offer.unlocks.size()==1,"Muster wird erkannt")
	# Stühle
	var S := Vector3(3,0.1,14); p.teleport_on_foot(S+Vector3(0,0.95,1.5)); await frames(20)
	var chair := StaticBody3D.new(); w.add_child(chair); chair.global_position = S+Vector3(0,0,0.2); var box := CollisionShape3D.new(); var shape := BoxShape3D.new(); shape.size = Vector3(0.43,0.6,0.43); box.shape = shape; box.position.y = 0.3; chair.add_child(box); await frames(5)
	p._view_yaw = 0.0; p.camera.rotation.x = -0.85; await frames(10); p.camera.look_at(S+Vector3(0,0.6,0.2)); check(not w.resting.find(p).is_empty(),"leerer Sitz: hinsetzen möglich")
	w.field_site.spawn_collectible(&"cash_bundle",1,{},S+Vector3(0,0.72,0.2)); await frames(50); p.camera.look_at(S+Vector3(0,0.55,0.3)); check(w.resting.find(p).is_empty(),"Geld darauf: erst aufheben")
	for pick in w.find_children("*","RigidBody3D",true,false).filter(func(n): return n.get("item")==&"cash_bundle"): pick.free()
	await frames(5); p.camera.look_at(S+Vector3(0,0.6,0.2)); check(not w.resting.find(p).is_empty(),"danach wieder frei"); chair.free()
	# Waffe ansehen
	p.gear.inventory.add(&"pistol",1); p.gear._weapons[&"pistol"] = {"loaded":12,"parts":load("res://weapon_catalog.gd").factory_parts(&"pistol")}; p.gear.equip_weapon(&"pistol"); await frames(90)
	p.gear.inspect(); await frames(10); check(p.gear.rig.action==&"inspect","Waffe ansehen")
	for free in [&"move_forward",&"move_left",&"crouch",&"fly_down",&"jump",&"fly_boost"]:
		for source in InputMap.action_get_events(free): var e: InputEvent = source.duplicate(); e.pressed = true; check(not p.gear.interrupt(e),"%s bricht nicht ab" % free)
	Input.action_press("move_forward"); await frames(20); check(p.gear.rig.action==&"inspect","läuft beim Gehen, Ducken und Springen weiter"); Input.action_release("move_forward")
	var five := InputEventKey.new(); five.physical_keycode = KEY_5; five.keycode = KEY_5; five.pressed = true; p.gear.interrupt(five); await frames(3); check(p.gear.rig.action!=&"inspect","Waffe wechseln bricht ab"); p.gear.set_equipped(false); p.gear._set_carried_item(&""); await frames(60)
	# Kampfmodus
	w.population._spawn_cheat_npc(61,"police",Transform3D(Basis.IDENTITY,S),100); await frames(8); var cop: Node3D = w.population._cheat_npcs[61]
	p.teleport_on_foot(S+Vector3(0,0.95,1.4)); await frames(10); cop.global_position = S; w.brawl._begin(1,w.get_path_to(cop),0.0,0.9,false,true); await frames(5); print("  ",w.brawl.fights.keys()," fair ",w.brawl.fair(cop)," zieht ",p.has_drawn_firearm()," weit ",cop.global_position.distance_to(p.global_position)," Leben ",cop.health)
	check(w.brawl.fights.has(1) and not w.brawl.mine(),"angegriffen: nicht im Kampfmodus"); p.godmode = false; p.health = 100
	check(await until(func(): return p.health<100,14.0),"Schläge tun trotzdem weh (%d)" % p.health); p.godmode = true; check(not w.brawl.mine(),"immer noch frei")
	var hp: float = w.brawl.fights[1].hp if w.brawl.fights.has(1) else -1.0
	if not w.brawl.fights.has(1): w.brawl._begin(1,w.get_path_to(cop),0.0,0.9,false,true)
	p._view_yaw = 0.0; w.brawl.open_with(1,cop,false,&""); await frames(3); check(w.brawl.mine() and w.brawl.fights[1].foe==cop,"selbst zugeschlagen: Kampfmodus (%.0f/%.0f)" % [w.brawl.fights[1].hp,hp])
	# Kopf bleibt gerade, egal wie viele Haken
	var worst := 0.0
	for i in 12:
		if not w.brawl.fights.has(1): break
		w.brawl.fights[1].hp = 90.0; w.brawl.fights[1].tilt = 0.0; w.brawl._land(1,1,i%2,1.0); await frames(14)
	var middle: Vector3 = (cop.global_position+p.global_position)*0.5; await shot("kopf",middle+Vector3(1.9,0.9,-1.4),cop.global_position+Vector3.UP*1.3)
	if is_instance_valid(cop.body): await frames(40); worst = maxf(absf(cop.body._head.rotation.y),absf(cop.body._head.rotation.z)); check(worst<0.9,"Kopf sitzt gerade (%.2f)" % worst)
	w.brawl.fights[1].beat = {"kind":"wind","type":0,"side":0,"since":w.clock.seconds(),"secs":2.0}; var r := InputEventAction.new(); r.action = &"reload"; r.pressed = true; w.brawl.input(r,p.gear); await frames(3)
	check(not w.brawl.mine(),"R beendet den Kampfmodus mitten im Schlag des Gegners")
	print("failures: %d" % failures); quit(failures)
