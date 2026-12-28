extends SceneTree
## Getränke bei Vesper: Karte, Cinematic mit Balken, Kamera-Rückgabe, Rausch und Filmriss.
## godot --headless --path . --script res://tests/bar_drink_cinematic.gd
const C := preload("res://underground_bar_config.gd")
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("DRINK QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var cast: Node3D = world.bar.cast
	cast.wander = false
	var drinks: Node3D = cast.drinks
	await physics_frame
	var vesper: Node3D = cast.member("vesper")
	player.teleport_on_foot(vesper.stand_point()+Vector3.UP*C.RIDER_CENTER)
	await physics_frame
	cast.open(vesper.action, player)
	await process_frame
	var labels := []
	for button in cast._options.get_children():
		labels.append(button.text)
	check(labels.has("Getränkekarte"), "Vesper bietet eine Getränkekarte an")
	cast._menu = true
	cast._refresh()
	check(cast._list.get_child_count()==drinks.MENU.size(), "Karte zeigt alle %d Getränke" % drinks.MENU.size())
	world.market._publish(1, {"money":1000,"xp":0})
	var whisky := 3
	cast.request(&"drink", "vesper", whisky)
	await process_frame
	check(world.market.account(1).money==1000-int(drinks.MENU[whisky].price), "Whisky kostet $%d" % drinks.MENU[whisky].price)
	check(drinks.playing() and get_root().get_camera_3d()==drinks._camera, "Cinematic läuft mit eigener Kamera")
	check(not cast.dialog.visible and not player.input_enabled and world.train_view, "Dialog zu, Steuerung gesperrt, HUD aus")
	check(vesper.serving, "Vesper serviert")
	var saw_glass := false
	var saw_sip := false
	var max_bar := 0.0
	for i in 600:
		await process_frame
		max_bar = maxf(max_bar, drinks._top.size.y)
		saw_glass = saw_glass or (is_instance_valid(drinks._glass) and drinks._glass.visible and drinks._glass.get_child_count()>0)
		saw_sip = saw_sip or player.gear.service_item==&"bar_drink_whisky"
		if not drinks.playing():
			break
	print("bars ", drinks._top.size, " ", drinks._bottom.size, " ", drinks._bottom.position)
	check(max_bar>get_root().get_visible_rect().size.y*0.09 and is_equal_approx(drinks._bottom.size.y, drinks._top.size.y), "schwarze Balken oben und unten wie bei den anderen Cinematics (%.0f px)" % max_bar)
	check(saw_glass and saw_sip, "Glas gleitet über die Theke, Figur trinkt")
	check(not drinks.playing() and player.input_enabled and not world.train_view, "Cinematic endet, Steuerung zurück")
	var cam := get_root().get_camera_3d()
	check(cam==player.camera or cam==player.third_person_camera, "Spielerkamera wieder aktiv")
	check(not vesper.serving and drinks.level>0.2, "Rausch steigt (%.2f, %s)" % [drinks.level, drinks.state_label()])
	for i in 30:
		await process_frame
	check(drinks._haze.visible and absf(player.camera.rotation.z)>0.0001, "Rausch: Bild schwankt")
	var before: float = drinks.level
	cast.request(&"drink", "vesper", drinks.MENU.size()-1)
	for i in 600:
		await process_frame
		if not drinks.playing():
			break
	check(drinks.level<before and world.market.account(1).money==1000-int(drinks.MENU[whisky].price), "Wasser ist gratis und macht nüchterner")
	cast.request(&"drink", "vesper", 99)
	await process_frame
	check(not drinks.playing(), "unbekanntes Getränk wird abgelehnt")
	world.market._publish(1, {"money":5,"xp":0})
	cast.request(&"drink", "vesper", whisky)
	await process_frame
	check(not drinks.playing() and world.market.account(1).money==5, "ohne Geld kein Whisky")
	drinks.level = 1.05
	for i in 360:
		await process_frame
	check(not world.bar.contains(player.global_position) and drinks.level<0.6, "Filmriss bei Vollrausch: Vesper bringt dich nach oben")
	check(drinks._fade.modulate.a<0.05, "Schwarzblende wieder weg")
	print("FINISH ", failures)
	quit(failures)
