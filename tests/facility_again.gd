extends SceneTree
## Tod in der Anlage: "Nochmal" und "Zurück nach County Heat"; Festnahme: Waffen weg, Beute bleibt.
var failures := 0
var w
var f
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(what: Callable, secs: float) -> bool:
	for i in int(secs*60): 
		if what.call(): return true
		await physics_frame
	return false
func run() -> void:
	# Braucht --fixed-fps 60
	RenderingServer.render_loop_enabled = false; root.size = Vector2i(1280,800); seed(4); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(30)
	for x in root.find_children("*","Window",true,false): x.hide()
	var p = w.players.get_node("1"); p.map_movement = true; f = w.facility; var g = p.gear
	g.receive_stack(&"gold_watch",1,{}); f.enter(p); check(await until(func(): return f.here==1 and p.input_enabled,25.0),"in der Zelle"); var first: int = f.run.id
	g.receive_stack(&"pistol",1,{}); p.apply_damage(9999,p.global_position+Vector3.FORWARD); await frames(5); check(p.health==0 and not f.again.visible,"tot")
	check(await until(func(): return f.again.visible,3.0) and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"Knöpfe kommen sofort"); await frames(60*20); check(p.health==0 and f.contains(p.global_position),"wartet auf die Wahl")
	if "shots" in OS.get_cmdline_user_args():
		for x in root.find_children("*","Control",true,false).filter(func(c): return c is Label and c.text=="Charakter erstellen"):
			while x.get_parent() is Control and not x.get_parent() is Window and x.get_parent().name!="Interface": x = x.get_parent()
			x.hide()
		RenderingServer.render_loop_enabled = true
		for i in 8: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/again.png"); RenderingServer.render_loop_enabled = false
	f.again._retry.pressed.emit(); check(await until(func(): return p.health==100,2.0) and f.contains(p.global_position) and f.run.id!=first and not f.again.visible,"Nochmal: neuer Ausbruch, neue Zelle")
	check(await until(func(): return p.input_enabled and p.camera.current,12.0),"kann wieder laufen, Kamera zurück"); check(g.outfit[&"shirt"]==&"d_shirt" and g.inventory.count(&"pistol")==0,"Häftlingskleidung, leere Taschen")
	# Festnahme
	g.receive_stack(&"pistol",1,{}); g.receive_stack(&"gold_ingot",2,{}); g.receive_stack(&"card_2",1,{}); var before := get_nodes_in_group("collectibles").size()
	f._arrested(0); await frames(3); check(g.inventory.count(&"pistol")==0 and g.inventory.count(&"gold_ingot")==2 and g.inventory.count(&"card_2")==1,"Festnahme nimmt nur die Waffe"); print("   am Boden: ",get_nodes_in_group("collectibles").size()-before)
	var floor_: Array = w.find_children("*","",true,false).filter(func(n): return n is Node3D and n.get("item")==&"pistol" and n.global_position.distance_to(p.global_position)<3.0); check(not floor_.is_empty(),"Pistole liegt daneben")
	f.led_out(1); check(await until(func(): return not f.contains(p.global_position),8.0),"abgeführt nach draußen"); await frames(90); check(g.inventory.count(&"gold_ingot")==2,"Beute behalten")
	# Zurück in die Stadt
	await frames(120); f.enter(p); await until(func(): return f.here==1 and p.input_enabled,25.0); p.apply_damage(9999,p.global_position+Vector3.FORWARD); await until(func(): return f.again.visible,3.0); f.again._home.pressed.emit()
	check(await until(func(): return p.health==100 and not f.contains(p.global_position),3.0),"Zurück nach County Heat"); await frames(90); check(p.input_enabled and not f.again.visible and f.horror._black.color.a<0.1,"Bild frei, Steuerung frei")
	p.apply_damage(9999,p.global_position+Vector3.FORWARD); check(await until(func(): return p.health==100,20.0),"in der Stadt stirbt man wie immer")
	print("failures: ",failures); quit(failures)
