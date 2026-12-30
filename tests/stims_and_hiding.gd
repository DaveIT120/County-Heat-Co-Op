extends SceneTree
## Heilen im Gehen mit Balken, Medizin-Slot, Stims, Krankenhaus-Laden, Loadout ohne gesperrte Waffen, Sterne abkaufen,
## Verfolgungsuhr mit ruhiger Musik, Verstecken in Behältern.
const Stims := preload("res://stims.gd")
const Storage := preload("res://county_body_storage.gd")
const Hide := preload("res://hideout.gd")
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
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func press(action: StringName, down := true) -> InputEventAction:
	var e := InputEventAction.new(); e.action = action; e.pressed = down; return e
func key(action: StringName) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey: var k: InputEventKey = e.duplicate(); k.pressed = true; return k
	print("   keine Taste für ",action); return InputEventKey.new()
func use() -> void:
	p.gear.handle_input(press(&"use_medicine")); p.gear.handle_input(press(&"use_medicine",false))
func dose(item: StringName) -> void:
	p.gear.inventory.add(item,1); p.gear._picks[2] = item; p.gear._refresh(); use(); await frames(75)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(11); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.villains._tick = INF; w.population.road_traffic.set_physics_process(false)
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	p.teleport_on_foot(w.population._ground(f.point)+Vector3.UP*0.95); await frames(30)
	for turn in 8:
		p._view_yaw = turn*PI/4; var ahead: Vector3 = Basis(Vector3.UP,p._view_yaw)*Vector3.FORWARD
		if w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position-ahead*9.0,p.global_position+ahead*9.0,1,[p.get_rid()])).is_empty(): break
	var g: Node = p.gear
	# Heilen im Gehen
	check(Stims.STIMS.keys().all(func(id): return g.Catalog.Valuables.ITEMS.has(id) and id in Stims.MEDICINE) and Stims.STIMS.size()==16,"16 Stims im Katalog")
	g.inventory.add(&"bandage",2); g._refresh(); check(g.belt_item(4)==&"bandage" and "Verband" in p.hud.item_names[5],"Verband liegt im Medizin-Slot (%s)" % p.hud.item_names[5])
	p.health = 40; print("   ",g.belt_item(4),g.busy()); use(); check(g.caring(),"X heilt"); var from := p.global_position; Input.action_press(&"move_forward"); g.interrupt(key(&"move_forward")); g.interrupt(key(&"jump")); await frames(50)
	check(g.caring() and p.global_position.distance_to(from)>1.0 and p.hud._care>0.2 and p.hud._care<0.6,"laufen beim Heilen (%.1f m), Balken bei %d %%" % [p.global_position.distance_to(from),roundi(p.hud._care*100)]); await shot("0heilen")
	Input.action_release(&"move_forward"); var ended: bool = await until(func(): return not g.caring(),3.0); await frames(3); check(ended and p.health==70 and p.hud._care<0.0 and g.inventory.count(&"bandage")==1,"fertig: 70 Leben, Balken weg (%d, %d übrig, %.2f, %s)" % [p.health,g.inventory.count(&"bandage"),p.hud._care,g.service_pose])
	use(); await frames(20); g.interrupt(key(&"inspect_weapon")); await frames(2); check(not g.caring() and g.inventory.count(&"bandage")==1 and p.health==70,"Schießen bricht ab, der Verband bleibt")
	# Wechseln
	g.inventory.add(&"stim_speed",1); g._refresh(); g.handle_input(press(&"use_medicine")); g.handle_input(press(&"zoom_out")); g.handle_input(press(&"use_medicine",false)); check(g.belt_item(4)==&"stim_speed" and not g.caring(),"halten und Mausrad wechselt die Sorte"); await frames(2)
	# Stims
	var s: Node = w.stims; use(); await frames(75); check(s.on(&"stim_speed") and g.inventory.count(&"stim_speed")==0 and p.hud._stims.size()==1,"Renner wirkt, Anzeige läuft (%s, %s, %d)" % [s.active,g.belt_item(4),p.hud._stims.size()])
	var pace := func(): from = p.global_position; Input.action_press(&"move_forward"); await frames(12); from = p.global_position; await frames(30); Input.action_release(&"move_forward"); return p.global_position.distance_to(from)
	var quick: float = await pace.call(); s.active.clear(); await frames(20); p._view_yaw += PI; var plain: float = await pace.call(); check(quick>plain*1.25,"schneller zu Fuß: %.2f statt %.2f m" % [quick,plain])
	await dose(&"stim_health"); check(p.health==160 or p.health==130,"Lebenssaft: %d Leben" % p.health); p.health = 50
	await dose(&"stim_regen"); await frames(240); check(p.health>=62,"Nachtschwester heilt nach (%d)" % p.health)
	await dose(&"stim_tough"); p.health = 100; p.apply_damage(50,p.global_position+Vector3.FORWARD); check(p.health==70,"Dickhaut: 30 statt 50 Schaden"); s.active.clear()
	await dose(&"stim_second"); p.health = 20; p.apply_damage(500,p.global_position+Vector3.FORWARD); check(p.health==45 and not s.on(&"stim_second"),"Zweite Luft rettet einmal"); p.health = 100
	await dose(&"stim_power"); check(s.fists(1)>1.7,"Faustkeil"); await dose(&"stim_aim"); check(s.spread()<0.5,"Ruhige Hand"); await dose(&"stim_reload"); check(g.rig.haste>1.5,"Flinke Finger")
	await dose(&"stim_jump"); check(s.leap()>1.4,"Sprungfeder"); await dose(&"stim_quiet"); w.security._footfalls.clear(); w.security.footfall(true); check(w.security._footfalls.is_empty(),"Samtpfote: keine Schritte zu hören")
	await dose(&"stim_sense"); await frames(20); check(p.hud.scent.size()>0,"Spürnase wittert %d Leute" % p.hud.scent.size()); await shot("0stims")
	p.gear.inventory.add(&"stim_revive",1); g._picks[2] = &"stim_revive"; use(); await frames(5); check(not g.caring() and g.inventory.count(&"stim_revive")==1,"Weckruf ohne Verletzten wird nicht verschwendet"); s.active.clear()
	var glass: Node = s._drinks(); check(glass!=null,"Rausch gefunden"); if glass: glass.level = 0.8; await dose(&"stim_sober"); check(glass.level<0.05,"Klarer Kopf macht nüchtern")
	# Krankenhaus
	w.market.accounts[1] = {"money":10000,"xp":0}; w.market.buy_medicine(&"stim_speed"); check(w.market.account(1).money==10000,"draußen gibt es nichts zu kaufen")
	var clinic: Node3D = w.population._destinations.hospital; var spot := p.global_position; p.teleport_on_foot(clinic.to_global(preload("res://county_hospital.gd").DESK+Vector3(0,1.0,1.6))); await frames(20)
	w.hospital_panel.refresh(); w._show_panel(w.hospital_panel); check(w.hospital_panel.visible and w.hospital_panel._list.get_child_count()==18,"Laden am Empfang: 18 Sorten"); await shot("0krankenhaus")
	var had: int = g.inventory.count(&"stim_speed"); w.market.buy_medicine(&"stim_speed"); await frames(3); check(w.market.account(1).money==10000-140 and g.inventory.count(&"stim_speed")==had+1,"Renner gekauft (%s, %d)" % [w.market.account(1).money,g.inventory.count(&"stim_speed")]); w._show_panel(null); p.teleport_on_foot(spot); await frames(20)
	# Gefundene Waffe über dem Level
	g.inventory.slots.clear(); g._refresh(); g.receive_stack(&"minigun",1,{}); g.receive_stack(&"pistol",1,{}); g.equip_weapon(&"minigun"); await frames(30); check(w.market.weapon_level(&"minigun")>w.market.level(1) and g.equipped and g.weapon_id==&"minigun","Minigun gefunden: benutzbar trotz Level %d" % w.market.level(1))
	w.loadouts.save("Test"); await frames(3); var kits: Array = w.market.account(1).get("loadouts",[]); check(kits.size()==1 and kits[0].guns.all(func(gun): return gun.item!=&"minigun") and kits[0].guns.any(func(gun): return gun.item==&"pistol"),"Loadout merkt sich nur die Pistole"); g.set_equipped(false)
	# Fahndung
	var c: Node = w.crime; p.godmode = true; w.population.set_physics_process(false); c.put_on_mask(1); c._confirm(1,p.global_position,2); await frames(10)
	check(c.wanted(1)>0 and c.chase_left(1)>60.0 and p.hud._chase>0.0,"Verfolgung läuft (%.0f s, bis jemand da ist)" % c.chase_left(1)); await shot("0verfolgung")
	c._state(1).arrived = w.clock.seconds(); c._state(1).engaged = true; c.spot(1,p.global_position); await frames(5); check(absf(c.chase_left(1)-30.0)<1.5,"gesehen: Uhr steht auf %.0f" % c.chase_left(1)); await frames(300); check(c.chase_left(1)<26.0 and c.chase_left(1)>23.0,"nicht gesehen: Uhr läuft (%.0f)" % c.chase_left(1))
	w.clock._elapsed += 30.0; await frames(5); check(c.escape_left(1)>0.0 and c.chase_left(1)<0.0,"danach ENTKOMMEN"); var music: Node = root.find_children("*","Node",true,false).filter(func(n): return n.get_script()==load("res://chase_music.gd"))[0]
	await frames(200); check(music.calm.stream!=null and music.calm.playing and music.calm.volume_db>-20.0 and music.player.volume_db<music.calm.volume_db,"ruhige Fassung läuft (%.0f dB, Original %.0f dB)" % [music.calm.volume_db,music.player.volume_db])
	c.spot(1,p.global_position); await frames(300); check(music.player.volume_db>-20.0 and music.calm.volume_db<-40.0,"wieder gesehen: das Original kommt zurück")
	var stars: int = c.wanted(1); var cost: int = c.bribe_price(1); w.market.accounts[1].money = 9000; w.phone.open_person("") if w.phone.has_method("open_person") else null; await frames(3); check(cost>=350,"%d Sterne kosten $%d" % [stars,cost]); await shot("0handy")
	c.request_bribe(); await frames(3); check(c.wanted(1)==0 and w.market.account(1).money==9000-cost,"bezahlt, Sterne weg"); w._show_panel(null)
	c._confirm(1,p.global_position,2); await frames(3); check(c.bribe_price(1)>cost,"beim zweiten Mal teurer ($%d)" % c.bribe_price(1)); w.market.accounts[1].money = 10; c.request_bribe(); await frames(3); check(c.wanted(1)>0,"ohne Geld bleibt der Stern")
	# Verstecken
	var h: Node3D = w.hideout; var ground: Vector3 = w.population._ground(f.point); var side := Vector3(f.get("normal",Vector2.RIGHT).x,0,f.get("normal",Vector2.RIGHT).y) if f.has("normal") else Vector3.RIGHT
	var view := {}
	for kind: String in ["dumpster","bin","freezer","hamper","trunk","locker","manhole"]:
		var box := Storage.build(w,kind,"test_%s" % kind,ground,0.0); await frames(2); p.teleport_on_foot(ground+Vector3(0,0.97,float(Storage.KINDS[kind][2].z)*0.5+0.75)); p._view_yaw = 0.0; await frames(20)
		h._search = 0; var found: bool = h.near(p)==box; var before := p.global_position; h.request(p); await frames(45)
		var ok: bool = found and h.hides(1) and p.global_position.distance_to(box.global_position)<2.2 and h._camera.current and h._screen.visible
		await shot("0h_%s" % kind); view[kind] = h._skin.get_shader_parameter("open")
		h.input(press(&"interact"),p); await frames(5); check(ok and not h.hides(1) and p.global_position.distance_to(before)<0.3 and not h._screen.visible and not p.collider.disabled and (p.camera.current or p.third_person_camera.current),"%s: hinein und wieder heraus" % Storage.KINDS[kind][0]); box.free(); await frames(2)
	# Entdeckt werden
	var box := Storage.build(w,"dumpster","test_a",ground,0.0); p.teleport_on_foot(ground+Vector3(0,0.97,1.3)); p._view_yaw = 0.0; await frames(20)
	c._state(1).last_seen = -100.0; h._search = 0; h.request(p); await frames(5); var seen: float = c._state(1).last_seen; c.spot(1,p.global_position); check(h.hides(1) and not h.at[1].seen and c._state(1).last_seen==seen,"im Container meldet einen niemand")
	var t: Dictionary = w.characters.place(&"neighbor",ground+Vector3(0,0,1.6)); t.actor.uniform = true; h.at[1].seen = true; check(await until(func(): return not h.hides(1),3.0),"wer beim Hineinklettern gesehen wurde, wird herausgeholt"); w.extras.remove(t.id); box.free()
	# Kofferraum
	var car: Node3D = w.field_site.car; car.global_position = ground+Vector3(0,0.3,0); await frames(30); p.teleport_on_foot(car.to_global(car.cargo_position()+Vector3(0,0,1.0))+Vector3.UP*0.6); await frames(10)
	p._view_yaw = car.horizontal_heading(); await frames(30); h._search = 0; var boot: Node3D = h.near(p); print("   Kofferraum ",boot," ",car.trunk.accessible(p))
	if boot: h.request(p); await frames(45); await shot("0h_boot"); var place := p.global_position; car.global_position += Vector3(0,0,6); await frames(5); check(h.hides(1) and p.global_position.distance_to(place)>5.0,"Kofferraum: fährt mit"); h.leave(); await frames(5); check(not h.hides(1) and p.global_position.distance_to(car.global_position)<5.0,"steigt hinter dem Wagen aus")
	print("failures: ",failures); quit(failures)
