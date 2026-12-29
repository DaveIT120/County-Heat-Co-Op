extends SceneTree
## Inventar: Doppelklick, Ansehen, Kofferraum, Maskenplatz, Modelle:
## godot --headless --fixed-fps 60 --path . -s res://tests/inventory_view.gd

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	current_scene._input(event)
	await frames(2)
	var up := InputEventAction.new()
	up.action = action
	current_scene._input(up)
	await frames(2)


func click(grid: Control, index: int, double := false) -> void:
	var cell: Vector2i = grid.inventory.slots[index].cell
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = double and down
		event.shift_pressed = true
		event.position = (Vector2(cell)+Vector2.ONE*0.5)*float(grid.CELL)
		if is_instance_valid(grid):
			grid._gui_input(event)


func run() -> void:
	const Pictures := preload("res://item_pictures.gd")
	const Catalog := preload("res://weapon_catalog.gd")
	const Outfits := preload("res://outfit_catalog.gd")
	var empty := []
	for id in Catalog.item_ids():
		var stand := Node3D.new()
		root.add_child(stand)
		Pictures.stand(stand,id,{})
		if stand.get_child(0).get_child(0).get_child_count()==0:
			empty.append(id)
		stand.free()
	check(empty.is_empty(),"jeder Gegenstand hat ein Modell %s" % [empty])
	for id in Outfits.list(&"mask"):
		check(Outfits.decode(Outfits.encode({&"mask":id,&"gloves":&"knit_gloves",&"headwear":&"vespers_hat"}))[&"mask"]==id,"Maske übertragen: %s" % id)
	var w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("INVENTAR")
	w.in_game = true
	w._show_panel(null)
	await frames(60)
	var p = w.players.get_node("1")
	p.godmode = true
	var gear = p.gear
	var menu = w.field_menu
	gear.inventory.slots.clear()
	gear.inventory.add(&"knife",1)
	gear.inventory.add(&"lockpick",3)
	gear.inventory.add(&"white_mask",1)
	menu.open(gear,false)
	w._show_panel(menu)
	await frames(3)
	click(menu._grids[0],0,true)
	await frames(3)
	check(gear.held_item==&"knife","Doppelklick links nimmt in die Hand")
	await press(&"inspect_weapon")
	check(menu.inspecting() and not menu.visible,"F öffnet die große Ansicht")
	check(menu._inspect.current().item==&"knife","sie zeigt, was in der Hand ist")
	await press(&"move_right")
	check(menu._inspect.current().item==&"lockpick","nächster Gegenstand")
	await press(&"interact")
	check(not menu.inspecting() and menu.visible and gear.held_item==&"lockpick","E nimmt ihn in die Hand")
	menu.inspect()
	await press(&"inspect_weapon")
	check(not menu.inspecting() and menu.visible,"F schließt sie wieder")
	gear.wear(&"white_mask")
	await frames(2)
	check(gear.outfit[&"mask"]==&"white_mask" and p.model._mask_design.get_child_count()>3,"Maske im eigenen Platz, Figur trägt sie")
	gear.remove_outfit_item(&"mask")
	check(p.model._mask_design.get_child_count()==0 and gear.inventory.count(&"white_mask")==1,"abgelegt, wieder die normale")
	w._show_panel(null)
	# Kofferraum
	var car: Node3D
	var at := Vector3(3,0.1,14)
	w.population.road_traffic.set_physics_process(false)
	w.population.road_traffic.reset()
	car = w.field_site.car if false else get_nodes_in_group("county_vehicle").filter(func(c): return c.get("trunk")!=null and not c.has_meta("county_taxi") and str(c.get("emergency"))=="" and not c.wrecked)[0]
	p.teleport_on_foot(car.to_global(car.cargo_position()+Vector3(0,0.4,1.0)))
	await frames(20)
	var trunk = car.trunk
	trunk.inventory.slots.clear()
	trunk.inventory.add(&"gold_watch",1)
	trunk.inventory.add(&"rounds",12)
	trunk.inventory.add(&"pistol",1)
	trunk.inventory.slots.back()["weapon_state"] = {"loaded":3,"parts":{&"sight":&"dot",&"magazine":&"",&"barrel":&"",&"light":&""}}
	trunk._publish()
	check(trunk.accessible(p),"am Kofferraum")
	gear.inventory.slots.clear()
	gear._refresh()
	menu.open(gear,false,false,trunk)
	w._show_panel(menu)
	await frames(3)
	var lying: int = w.field_site._pickups.size()
	for i in 3:
		click(menu._grids[1],0)
		await frames(4)
	check(gear.inventory.count(&"gold_watch")==1 and gear.inventory.count(&"rounds")==12 and gear.inventory.count(&"pistol")==1,"Umschalt-Klick im Kofferraum: alles im Inventar")
	check(trunk.inventory.slots.is_empty() and w.field_site._pickups.size()==lying,"nichts liegt am Boden")
	check(gear._weapons[&"pistol"].loaded==3 and gear._weapons[&"pistol"].parts[&"sight"]==&"dot","Waffe behält Magazin und Visier")
	gear.inventory.slots.clear()
	while gear.inventory.add(&"gold_watch",1)==1:
		pass
	trunk.inventory.add(&"gold_watch",1)
	trunk._publish()
	await frames(3)
	click(menu._grids[1],0)
	await frames(4)
	check(trunk.inventory.count(&"gold_watch")==1 and w.field_site._pickups.size()==lying,"Inventar voll: es bleibt im Kofferraum")
	menu.close()
	print("DONE ",failures)
	quit(failures)
