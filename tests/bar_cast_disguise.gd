extends SceneTree
## Händlerinnen ohne Schicht sitzen verkleidet auf Parkbänken und flüchten per Rauchbombe.
## godot --headless --path . --script res://tests/bar_cast_disguise.gd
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
	world._start_solo("PARK QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var cast: Node3D = world.bar.cast
	for i in 40:
		await process_frame
	var today: Array = cast.roster()
	var off: Array = cast.dealer_ids.filter(func(id): return not id in today)
	check(cast.disguised.size()==off.size() and off.size()==2, "zwei Händlerinnen ohne Schicht sind in der Stadt (%s)" % ", ".join(off))
	var positions := {}
	var clean := true
	for id in cast.disguised:
		var node: Node3D = cast.disguised[id]
		positions[id] = node.global_position
		clean = clean and not node.body.has_meta("tail") and node.body.get_meta("wings", []).is_empty()
		check(not world.bar.contains(node.global_position) and node.seat.is_in_group("park_seat") and node.global_position.distance_to(node.seat.global_position)<0.8, "%s sitzt auf einer Parkbank" % id)
		check(not cast.members.has(id), "%s ist nicht gleichzeitig in der Bar" % id)
	check(clean, "Verkleidung: keine Flügel, kein Schwanz")
	cast._spawn_disguises()
	var same := true
	for id in cast.disguised:
		same = same and cast.disguised[id].global_position.is_equal_approx(positions.get(id, Vector3.INF))
	check(same, "Bank hängt nur vom Tag ab (Host und Gäste sehen dieselbe)")
	var first: String = off[0]
	var node: Node3D = cast.disguised[first]
	var forward: Vector3 = -node.global_basis.z
	player.teleport_on_foot(node.global_position+forward*9.0+Vector3.UP*1.0)
	for i in 30:
		await process_frame
	check(cast.disguised.has(first) and not node.gone, "aus 9 m Entfernung bleibt sie sitzen")
	check(cast.prompt(node.action).contains("ansprechen"), "Ansprech-Hinweis für die Frau auf der Bank")
	player.teleport_on_foot(node.global_position+forward*1.6+Vector3.UP*1.0)
	for i in 60:
		await process_frame
		if not cast.disguised.has(first):
			break
	check(is_instance_valid(node) and node.gone and not cast.disguised.has(first) and int(cast.vanished.get(first, -1))==cast.day(), "beim Näherkommen: Rauchbombe, sie ist weg")
	check(is_instance_valid(node) and node.get_node_or_null("Rauchbombe")!=null, "Rauchwolke entsteht")
	var waited := Time.get_ticks_msec()
	while is_instance_valid(node) and Time.get_ticks_msec()-waited<8000:
		await process_frame
	check(not is_instance_valid(node), "Figur ist nach der Wolke entfernt")
	cast._spawn_disguises()
	check(not cast.disguised.has(first), "kommt am selben Tag nicht zurück")
	# Ansprechen per E löst ebenfalls die Rauchbombe aus.
	var second: String = off[1]
	var other: Node3D = cast.disguised[second]
	player.teleport_on_foot(other.global_position-other.global_basis.z*3.4+Vector3.UP*1.0)
	await physics_frame
	cast.open(other.action, player)
	check(other.gone and not cast.disguised.has(second), "Ansprechen: sofort weg")
	cast.reset()
	check(cast.disguised.size()==2 and cast.vanished.is_empty(), "nach Neustart sitzen beide wieder")
	print("FINISH ", failures)
	quit(failures)
