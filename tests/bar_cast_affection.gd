extends SceneTree
## Zuneigungs-Meter: 10 Stufen pro Figur, lokal pro Profil gespeichert, Gewinne aus Plaudern,
## Aufträgen und Drinks. godot --headless --path . --script res://tests/bar_cast_affection.gd
const C := preload("res://underground_bar_config.gd")
const Affection := preload("res://bar_cast/cast_affection.gd")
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
	world._start_solo("BOND QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	world.profiles.active_id = "qa_affection"
	var wipe := ConfigFile.new()
	if wipe.load(Affection.FILE)==OK and wipe.has_section(world.progress_key("qa_affection")):
		wipe.erase_section(world.progress_key("qa_affection"))
		wipe.save(Affection.FILE)
	var player := world.players.get_node("1") as CharacterBody3D
	var cast: Node3D = world.bar.cast
	cast.wander = false
	await physics_frame
	var dealer: String = cast.roster()[0]
	var figure: Node3D = cast.member(dealer)
	player.teleport_on_foot(figure.stand_point()+Vector3.UP*C.RIDER_CENTER)
	await physics_frame
	cast.open(figure.action, player)
	await process_frame
	check(cast.affection.profile==world.progress_key("qa_affection") and cast.affection.value(dealer)==0, "Zuneigung startet bei 0 für neues Profil")
	check(cast._bond_label.text.contains("♡♡♡♡♡♡♡♡♡♡"), "Dialog zeigt 10 leere Herzen")
	var talk: Button
	var bond: Button
	for button in cast._options.get_children():
		if button.text=="Plaudern":
			talk = button
		if button.text=="Beziehung":
			bond = button
	check(talk!=null and bond!=null, "Optionen Plaudern und Beziehung vorhanden")
	talk.pressed.emit()
	check(cast.affection.value(dealer)==Affection.GAIN.talk, "Plaudern bringt +%d" % Affection.GAIN.talk)
	for button in cast._options.get_children():
		if button.text=="Plaudern":
			button.pressed.emit()
	check(cast.affection.value(dealer)==Affection.GAIN.talk, "Plaudern zählt nur einmal pro Tag")
	await process_frame
	var list: Array = world.quests.offers.get(dealer, [])
	check(not list.is_empty(), "%s hat Aufträge" % dealer)
	world.quests.request(&"accept", dealer, 0)
	check(cast.affection.value(dealer)==Affection.GAIN.talk+Affection.GAIN.accept, "Auftrag annehmen bringt +%d" % Affection.GAIN.accept)
	world.quests.active[dealer].ready = true
	world.quests.request(&"turn_in", dealer)
	check(cast.affection.value(dealer)==Affection.GAIN.talk+Affection.GAIN.accept+Affection.GAIN.done, "Auftrag abliefern bringt +%d" % Affection.GAIN.done)
	check(cast.affection.level(dealer)==0, "noch Stufe 0")
	cast.affection.points[dealer] = 95
	world.quests.gain(dealer, "drink")
	check(cast.affection.level(dealer)==1 and cast._bond_label.text.begins_with("Zuneigung  ♥♡"), "Stufe 1 erreicht, erstes Herz voll")
	var stored := Affection.new()
	stored.load_for(world.progress_key("qa_affection"))
	check(stored.value(dealer)==100, "Wert ist im Profil + Spielstand gespeichert")
	stored.load_for("anderes_profil_qa")
	check(stored.value(dealer)==0, "anderes Profil hat eigene Werte")
	cast.affection.points[dealer] = 990
	world.quests.gain(dealer, "done")
	check(cast.affection.value(dealer)==Affection.MAX and cast.affection.level(dealer)==10, "Maximum 10 Stufen")
	for button in cast._options.get_children():
		if button.text=="Beziehung":
			button.pressed.emit()
	await process_frame
	check(cast._bond_view and cast._list.get_child_count()==10, "Beziehungsansicht listet 10 Stufen")
	check(cast._list.get_child(0).text.contains("Geschenk"), "Stufe 1 bringt ein Geschenk")
	world._show_panel(null)
	# Vesper: bezahlter Drink stärkt die Beziehung zu Vesper.
	var vesper: Node3D = cast.member("vesper")
	player.teleport_on_foot(vesper.stand_point()+Vector3.UP*C.RIDER_CENTER)
	await physics_frame
	cast.open(vesper.action, player)
	world.market._publish(1, {"money":500,"xp":0})
	cast.request(&"drink", "vesper", 0)
	check(cast.affection.value("vesper")==Affection.GAIN.drink, "Drink bei Vesper bringt +%d" % Affection.GAIN.drink)
	var cleanup := ConfigFile.new()
	cleanup.load(Affection.FILE)
	cleanup.erase_section("qa_affection")
	cleanup.save(Affection.FILE)
	print("FINISH ", failures)
	quit(failures)
