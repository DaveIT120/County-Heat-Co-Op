extends SceneTree
## Inventar und Kleidung: user://menu_<name>.png

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Menus")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node = world.players.get_node("1")
	var gear: Node = player.gear
	for item in [&"hawaiian_shirt",&"sunglasses",&"light_vest",&"county_blazer"]:
		gear.inventory.add(item,1)
	gear.wear(&"burgundy_tee")
	for i in 10:
		for d in root.find_children("*","Window",true,false): d.hide()
		await process_frame
	var menu: Control = world.field_menu
	menu.open(gear,false,false)
	world._show_panel(menu)
	await _save("inventory")
	menu.close()
	menu.open(gear,false,true)
	world._show_panel(menu)
	await _save("wardrobe")
	# Anziehen per Ziehen simulieren
	var panel: Node = menu.find_children("*","HBoxContainer",true,false).filter(func(n): return n.has_method("wear"))[0]
	panel.wear(&"hawaiian_shirt")
	for i in 3: await process_frame
	await _save("wardrobe_hawaii")
	print("OUTFIT ",gear.outfit)
	quit()


func _save(name: String) -> void:
	for f in 8:
		for d in root.find_children("*","Window",true,false): d.hide()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://menu_%s.png" % name)
	print("SHOT ",name)
