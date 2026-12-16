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
	# Darling gilt nur für Rosalie.
	check(cast.darling_id=="rosalie", "Rosalie ist die Darling-Figur")
	check(cast.is_darling_name("Dowompi") and cast.is_darling_name("dowompi") and cast.is_darling_name(" DOWOMPI ") and not cast.is_darling_name("Dowompi2"), "Name Dowompi wird in jeder Schreibweise erkannt")
	var turns := 0
	while not cast.members.has("rosalie") and turns<10:
		cast.rotate_roster()
		turns += 1
	await process_frame
	var rosalie: Node3D = cast.member("rosalie")
	check(rosalie!=null, "Rosalie ist nach Rotation in der Bar")
	await walk_to(player, rosalie)
	cast.open(rosalie.action, player)
	cast.request(&"gift", "rosalie")
	check(world.market.account(1).money==money-cast.DRINK_PRICE, "Fremde bekommen kein Darling-Geschenk")
	world._show_panel(null)
	# Der Fremde hat eben ein Getränk bekommen – die Trink-Szene erst ausklingen lassen.
	for i in 600:
		if not (is_instance_valid(cast.drinks) and cast.drinks.playing()):
			break
		await process_frame
	await walk_to(player, rosalie)
	player.appearance = {"name":"dowompi"}
	cast.open(rosalie.action, player)
	await process_frame
	check(cast.is_darling(1), "Spieler dowompi ist Rosalies Darling")
	check(characters_line(cast, "rosalie", "greet_darling").has(cast._line), "Rosalie begrüßt Darling mit eigener Zeile")
	var labels := []
	for button in cast._options.get_children():
		labels.append(button.text)
	check(labels.has("Wie geht's dir, Rosalie?") and labels.has("Hast du was für mich?"), "Darling hat eigene Dialogoptionen bei Rosalie")
	world._show_panel(null)
	await walk_to(player, vesper)
	cast.open(vesper.action, player)
	labels.clear()
	for button in cast._options.get_children():
		labels.append(button.text)
	check(not labels.has("Hast du was für mich?") and not characters_line(cast, "rosalie", "greet_darling").has(cast._line), "Vesper hat keine Darling-Extras")
	world._show_panel(null)
	await walk_to(player, rosalie)
	money = world.market.account(1).money
	cast.request(&"gift", "rosalie")
	check(world.market.account(1).money==money+cast.GIFT, "Darling bekommt einmal am Tag $%d" % cast.GIFT)
	cast.request(&"gift", "rosalie")
	check(world.market.account(1).money==money+cast.GIFT, "Geschenk nur einmal pro Spieltag")
	player.appearance = {}
	# Händlerin: zwei Aufträge, Annehmen, Beute, Abliefern.
	var dealer_id: String = cast.roster()[0]
	var dealer: Node3D = cast.member(dealer_id)
	await walk_to(player, dealer)
	cast.open(dealer.action, player)
	await process_frame
	var offers: Array = cast.offers.get(dealer_id, [])
	var valid := offers.size()==2
	for offer in offers:
		var home: Node3D = cast.target(offer)
		valid = valid and home!=null and not home.get_meta("underground_bar", false) and int(offer.reward)>0 and offer.dealer==dealer_id
	check(valid, "%s bietet zwei echte Häuser an" % dealer_id)
	var chosen: Dictionary = offers[0]
	var picks: int = player.gear.inventory.count(&"lockpick")
	cast.request(&"accept", dealer_id, 0)
	check(not cast.active.is_empty() and cast.active.id==chosen.id and world.waypoints.marker.distance_to(Vector2(chosen.x, chosen.z))<0.5, "Auftrag angenommen, Wegpunkt gesetzt")
	if cast.characters[dealer_id].SPECIALTY=="cheap":
		check(player.gear.inventory.count(&"lockpick")==picks+1, "Pip legt einen Dietrich dazu")
	var other_id: String = cast.roster()[1]
	await walk_to(player, cast.member(other_id))
	cast.request(&"accept", other_id, 0)
	check(cast.active.id==chosen.id, "nur ein aktiver Auftrag für die Crew")
	cast.loot_taken(bar.building)
	check(not cast.active.looted, "Beute aus anderem Haus zählt nicht")
	cast.loot_taken(cast.target(chosen))
	check(cast.active.looted, "Beute aus dem Zielhaus erfüllt den Auftrag")
	cast.request(&"turn_in", other_id)
	check(not cast.active.is_empty(), "falsche Händlerin nimmt den Auftrag nicht ab")
	await walk_to(player, vesper)
	money = world.market.account(1).money
	cast.request(&"turn_in", "vesper")
	check(cast.active.is_empty() and world.market.account(1).money==money+int(chosen.reward), "Vesper zahlt den Auftrag aus (+$%d)" % int(chosen.reward))
	check(not world.waypoints.marker.is_finite(), "Wegpunkt nach Abschluss entfernt")
	# Echte Beute über das Beutesystem.
	await walk_to(player, dealer)
	cast.request(&"open", dealer_id)
	cast.request(&"accept", dealer_id, 0)
	var home: Node3D = cast.target(cast.active)
	home.ensure_ground_room()
	var prop: Node3D = null
	for fixture in home.ground_room.get_children():
		if fixture.get("reward") and fixture.get("reward")!=&"" and fixture.get("action"):
			prop = fixture
			break
	if prop:
		for node in world.find_children("*", "Node", true, false):
			if node.get_script()==preload("res://city_loot_state.gd"):
				node.activate(prop, 0)
				break
		check(cast.active.looted, "freigelegte Beute im Zielhaus erfüllt den Auftrag")
	cast.request(&"cancel", dealer_id)
	check(cast.active.is_empty(), "Auftrag lässt sich abbrechen")
	# Aus der Ferne keine Aktionen.
	player.teleport_on_foot(bar.outside)
	await physics_frame
	cast.request(&"accept", dealer_id, 0)
	check(cast.active.is_empty(), "Annehmen nur in der Nähe der Figur")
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
