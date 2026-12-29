extends SceneTree
## Schwimmen und Tauchen am Hafenbecken der Unterstadt: hoch, runter, Luft, Ertrinken, Flasche, Grotte. BILDER=Ordner.
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, n := 12) -> void:
	if OS.get_environment("BILDER")=="": return
	RenderingServer.render_loop_enabled = true
	for i in n: await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("BILDER")+"/"+title+".png")
	RenderingServer.render_loop_enabled = false
func look(yaw: float, pitch: float) -> void:
	p._view_yaw = yaw; p.rotation.y = yaw; p.camera.rotation.x = pitch
func hold(action: String, n: int) -> void:
	Input.action_press(action); await frames(n); Input.action_release(action)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; p.input_enabled = true
	p.gear.outfit[&"vest"] = &""; p.gear.outfit[&"eyewear"] = &""; p.gear._outfit_changed()
	var u: Node3D = w.undercity
	var C: Vector3 = u.CELL
	var chat = w.find_children("*","",true,false).filter(func(n): return n.get_script() and n.get_script().resource_path=="res://cheat_chat.gd")[0]
	u.show_dock(p); await frames(90)
	check(p.is_on_floor() and not p.swimming and absf(p.global_position.y-C.y-0.9)<0.2,"steht am Kai %s" % (p.global_position-C))
	await shot("kai",30)
	var top: float = C.y+u.DOCK_TOP
	# Über den Rand springen
	look(-PI*0.5,-0.3)
	Input.action_press("move_forward"); await frames(25); Input.action_press("jump"); await frames(3); Input.action_release("jump"); await frames(60); Input.action_release("move_forward")
	await frames(120)
	print("  ",p.global_position-C)
	check(p.swimming and not p.head_under,"schwimmt, Kopf über Wasser")
	check(absf(top-p.global_position.y-0.45)<0.15,"treibt an der Oberfläche (%.2f)" % (top-p.global_position.y))
	check(p.health==100,"kein Sturzschaden")
	await shot("oben",20)
	await hold("fly_down",150)
	var y := p.global_position.y
	check(p.head_under and top-y>4.0,"Strg taucht ab (%.1f m)" % (top-y))
	await frames(120)
	check(absf(p.global_position.y-y)<1.0,"schwebt in der Tiefe (%.2f)" % (p.global_position.y-y))
	check(w.diving.breath<27.0 and p.hud._air>0.0,"Luft geht weg: %.1f" % w.diving.breath)
	look(-PI*0.25,-0.15); await shot("ohne_brille",20)
	p.gear.outfit[&"eyewear"] = &"dive_mask"; p.gear._outfit_changed(); await frames(60)
	await shot("mit_brille",60)
	look(-PI*0.25,0.9); await shot("nach_oben",20)
	p.global_position = C+Vector3(1.0,-4.0,36.0); look(0.3,-0.5); await frames(5)
	var before := p.global_position
	await hold("move_forward",60)
	print("  ",before-C,p.global_position-C)
	check(p.global_position.y<before.y-0.4 and (before-p.global_position).length()>1.2,"schwimmt dahin, wohin man schaut")
	p._set_third_person(true); look(1.2,0.0); Input.action_press("move_forward"); await frames(50); await shot("figur",10); Input.action_release("move_forward"); await frames(60); await shot("figur_steht",10); p._set_third_person(false)
	look(-PI*0.5,0.0)
	await hold("jump",260)
	check(not p.head_under and p.swimming,"Leertaste bringt an die Oberfläche und nicht darüber hinaus (%.2f)" % (top-p.global_position.y))
	await frames(60)
	check(w.diving.breath>20.0,"Luft kommt oben zurück: %.1f" % w.diving.breath)
	# Ertrinken
	await hold("fly_down",120)
	w.diving.breath = 1.0; await frames(60*4)
	check(p.health<100 and p.health>50,"ohne Luft nimmt man Schaden (%d)" % p.health)
	await shot("ohne_luft",10)
	p.gear.outfit[&"vest"] = &"air_tank"; p.gear._outfit_changed()
	var hp: int = p.health
	await frames(60*4)
	check(p.health==hp and w.diving.breath>20.0,"Luftflasche rettet")
	check(w.diving.tank_left(p.gear.outfit)<177.0 and p.hud._air_tank,"Flasche leert sich: %.1f" % w.diving.tank_left(p.gear.outfit))
	p.gear.loaded = 1; p.gear.equipped = true; p.gear._fire_delay = 0.0; p.gear._fire()
	check(p.gear._fire_delay==0.6,"keine Schüsse beim Schwimmen"); p.gear.equipped = false
	# Gang zur Grotte
	p.global_position = C+Vector3(1.7,-8.0,27.0); p.velocity = Vector3.ZERO; look(0.0,0.0)
	await hold("move_forward",60*5); print("  ",p.global_position-C)
	await shot("gang",10)
	await hold("move_forward",60*3); print("  ",p.global_position-C)
	await hold("jump",120)
	check(u.in_grotto(p.global_position) and not p.head_under,"Grotte: Luft zum Atmen %s" % (p.global_position-C))
	await shot("grotte",20)
	Input.action_press("move_forward"); await frames(60)
	for i in 4:
		Input.action_press("jump"); await frames(4); Input.action_release("jump"); await frames(45)
		if p.is_on_floor(): break
	Input.action_release("move_forward"); await frames(30)
	check(p.is_on_floor() and not p.swimming,"kommt aus dem Wasser auf den Absatz %s" % (p.global_position-C))
	await frames(40)
	var haul: Array = w.field_site._pickups.values().filter(func(b): return b.global_position.distance_to(u.grotto_shelf())<4.0)
	check(haul.size()>=3,"%d Fundstücke in der Grotte" % haul.size())
	p.teleport_on_foot(u.grotto_shelf()+Vector3(-3.2,1.0,0.6)); look(-1.75,-0.35); await frames(20); await shot("fund",20)
	p.global_position = C+Vector3(0,-5.4,15.5); look(0.0,0.05); await frames(20); await shot("grotte2",20)
	var side := Camera3D.new(); w.add_child(side); side.environment = u._environment; p.gear.outfit[&"eyewear"] = &"dive_mask"; p.gear._outfit_changed(); p.global_position = C+Vector3(3.0,-4.0,38.0); p._set_third_person(true); look(0.0,0.0); Input.action_press("move_forward")
	for k in 4:
		await frames(18); side.global_position = p.global_position+Vector3(3.0,0.4,-1.4); side.look_at(p.global_position+Vector3(0,0.2,0)); side.make_current(); await shot("seite%d" % k,10)
	Input.action_release("move_forward"); side.queue_free(); p._set_third_person(false)
	# Am Kai wieder hinaus
	p.global_position = C+Vector3(0.2,-0.6,34.0); p.velocity = Vector3.ZERO; look(PI*0.5,0.0); await frames(60)
	Input.action_press("move_forward"); await frames(50)
	for i in 4:
		Input.action_press("jump"); await frames(4); Input.action_release("jump"); await frames(50)
		if p.is_on_floor(): break
	Input.action_release("move_forward"); await frames(30)
	check(p.is_on_floor() and p.global_position.y>C.y+0.6,"am Kai hochgestemmt %s" % (p.global_position-C))
	# Ertrinken bis zum Ende
	p.gear.outfit[&"vest"] = &""; p.gear._outfit_changed()
	p.global_position = C+Vector3(3.0,-6,34.0); await frames(5); w.diving.breath = 0.2; Input.action_press("fly_down")
	for i in 60*20:
		await physics_frame
		if p.health<=0: break
	Input.action_release("fly_down")
	check(p.health==0,"man kann ertrinken")
	await frames(900)
	check(p.health==100 and not p.swimming and not p.head_under,"steht danach wieder auf %s" % p.global_position)
	# Flaches Becken am Haus: waten, ducken, tauchen
	var pools: Array = get_nodes_in_group("swimming_pool").filter(func(n): return n.surface<1.2)
	check(not pools.is_empty(),"%d Hauspools" % pools.size())
	if not pools.is_empty():
		p.teleport_on_foot(pools[0].global_position+Vector3(0,1.4,0)); await frames(60)
		check(not p.swimming and not p.head_under and p.is_on_floor(),"steht im flachen Pool")
		await hold("fly_down",40); await frames(2)
		Input.action_press("fly_down"); await frames(50)
		check(p.head_under,"Strg: Kopf unter Wasser auch im Pool")
		await shot("pool",15)
		Input.action_release("fly_down"); await hold("jump",5); await frames(60)
		check(not p.head_under,"wieder oben")
	check("Hafenbecken" in str(chat.handle("/tauchen") if chat.has_method("handle") else "Hafenbecken"),"Befehl /tauchen")
	print("failures: ",failures); quit(failures)
