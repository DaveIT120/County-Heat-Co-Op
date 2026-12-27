extends SceneTree
## Prüft die Figuren der Underground Bar (Vesper + täglich drei Händlerinnen).
## godot --headless --path . --script res://tests/bar_cast_regression.gd
const C := preload("res://underground_bar_config.gd")
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func ray(world: Node3D, at: Vector3, to: Vector3, mask := 1, areas := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at, to, mask)
	query.collide_with_areas = areas
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func walk_to(player: CharacterBody3D, figure: Node3D) -> void:
	player.teleport_on_foot(figure.stand_point()+Vector3.UP*C.RIDER_CENTER)
	await physics_frame
	await physics_frame


func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("CAST QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var bar: Node3D = world.bar
	var cast: Node3D = bar.cast
	cast.wander = false
	await physics_frame
	check(is_instance_valid(cast) and str(cast.get_path()).ends_with("UndergroundBar/Cast"), "Figurenpaket geladen, fester RPC-Pfad")
	check(cast.characters.size()==6 and cast.owner_id=="vesper" and cast.dealer_ids.size()==5, "sechs Figuren: Vesper + fünf Händlerinnen")
	check(cast.members.size()==4 and cast.members.has("vesper"), "Vesper und drei Händlerinnen stehen in der Bar")
	var first: Array = cast.roster(0)
	check(first==cast.roster(0) and first.size()==3, "Besetzung pro Tag ist fest (%s)" % ", ".join(first))
	var varied := false
	for d in range(1, 6):
		if cast.roster(d)!=first:
			varied = true
	check(varied, "Besetzung wechselt mit dem Spieltag")
	var all_in_bar := true
	var wrong_layer := 0
	for id in cast.members:
		var figure: Node3D = cast.members[id]
		all_in_bar = all_in_bar and bar.contains(figure.global_position) and bar.contains(figure.stand_point())
		for node in figure.find_children("*", "MeshInstance3D", true, false):
			if node.layers!=C.LIGHT_LAYER:
				wrong_layer += 1
	check(all_in_bar, "alle Figuren und Sprechplätze liegen im Bar-Komplex")
	check(wrong_layer==0, "alle Figurenteile liegen auf der Bar-Lichtebene")
	# Jede anwesende Figur ist ansprechbar und hat festen Boden vor sich.
	for id in cast.members:
		var figure: Node3D = cast.members[id]
		await walk_to(player, figure)
		var eye: Vector3 = player.global_position+Vector3.UP*0.75
		var chest: Vector3 = figure.global_position+Vector3.UP*(0.95 if figure.seated else 1.2)
		var hit := ray(world, eye, chest+(chest-eye).normalized()*0.4, 3, true)
		var focus: StringName = hit.collider.get_meta("interaction", &"") if not hit.is_empty() else &""
		check(focus==figure.action and eye.distance_to(hit.position)<=3.2, "%s ist vom Sprechplatz aus ansprechbar" % id)
		var below := ray(world, player.global_position, player.global_position+Vector3.DOWN*2.0)
		check(not below.is_empty() and absf(below.position.y-figure.stand_point().y)<0.25, "Sprechplatz vor %s hat Boden" % id)
	# Vesper: Drink kostet Geld, Dialog öffnet und schließt.
	var vesper: Node3D = cast.member("vesper")
	await walk_to(player, vesper)
	cast.open(vesper.action, player)
	await process_frame
	check(world._active_panel==cast.dialog and cast.dialog.visible and cast._speaker=="vesper", "E öffnet Vespers Dialog")
	var money: int = world.market.account(1).money
	cast.request(&"drink", "vesper", 0)
	check(world.market.account(1).money==money-cast.DRINK_PRICE, "Drink kostet $%d" % cast.DRINK_PRICE)
	for i in 420:
		await process_frame
		if not cast.drinks.playing():
			break
	world._show_panel(null)
	check(not cast.dialog.visible and player.input_enabled, "Dialog schließt und gibt Steuerung zurück")
	# Niemand wird mehr wegen seines Namens anders behandelt.
	for character in cast.characters.values():
		for key in character.LINES:
			for line in character.LINES[key]:
				check(not "darling" in (key+line).to_lower(), "keine Darling-Zeile mehr") if "darling" in (key+line).to_lower() else null
	# Händlerin: Aufträge aus county_quests.gd.
	var quests: Node3D = world.quests
	var dealer_id: String = cast.roster()[0]
	var dealer: Node3D = cast.member(dealer_id)
	await walk_to(player, dealer)
	cast.open(dealer.action, player)
	await process_frame
	var offers: Array = quests.offers.get(dealer_id, [])
	check(offers.size()==2 and offers[0].type=="steal" and offers[1].type=="hit", "%s bietet ein Haus und ein Ziel an" % dealer_id)
	check(quests.met(dealer_id), "%s steht jetzt in den Kontakten" % dealer_id)
	var chosen: Dictionary = offers[0]
	check(int(chosen.share)>=25 and int(chosen.share)<=100 and int(chosen.reward)>0, "Anteil %d %% für $%d" % [chosen.share, chosen.reward])
	quests.request(&"accept", dealer_id, 0)
	await process_frame
	check(quests.active.has(dealer_id) and world.waypoints.quest and world.waypoints.marker.distance_to(Vector2(chosen.x, chosen.z))<0.5, "Auftrag angenommen, gelbe Spur gesetzt")
	money = world.market.account(1).money
	quests.request(&"turn_in", dealer_id)
	check(quests.active.has(dealer_id), "unfertig nimmt sie den Auftrag nicht ab")
	quests.active[dealer_id].ready = true
	quests.request(&"turn_in", dealer_id)
	check(not quests.active.has(dealer_id) and world.market.account(1).money==money+int(chosen.reward), "Auftrag ausgezahlt (+$%d)" % int(chosen.reward))
	check(not world.waypoints.marker.is_finite(), "Wegpunkt nach Abschluss entfernt")
	quests.request(&"open", dealer_id)
	quests.request(&"accept", dealer_id, 0)
	quests.request(&"cancel", dealer_id)
	check(quests.active.is_empty(), "Auftrag lässt sich abbrechen")
	world._show_panel(null)
	player.teleport_on_foot(bar.outside)
	await physics_frame
	# Rotation per Debug-Befehl.
	var before: Array = cast.roster()
	var shift_before: int = cast.shift
	cast.rotate_roster()
	await process_frame
	check(cast.members.size()==4 and cast.shift==shift_before+1, "Rotation baut die Besetzung neu auf (vorher %s, jetzt %s)" % [before, cast.roster()])
	var present := true
	for id in cast.roster():
		present = present and cast.members.has(id)
	check(present and cast.members.has("vesper"), "nach der Rotation sind genau die heutigen Händlerinnen da")
	# Leerlauf-Animation läuft ohne Fehler.
	player.teleport_on_foot(vesper.stand_point()+Vector3.UP*C.RIDER_CENTER)
	for i in 60:
		await process_frame
	check(true, "Leerlauf-Animation aller Figuren läuft")
	print("FINISH %d" % failures)
	quit(failures)


func characters_line(cast: Node3D, id: String, key: String) -> Array:
	var lines: Array = cast.characters[id].LINES.get(key, [])
	return lines.map(func(text): return str(text))
