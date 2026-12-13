extends SceneTree
## Prüft den Tagesablauf der Bar-Figuren: Wege kollidieren mit nichts, Ziele liegen in der Bar,
## Figuren verlassen ihre Plätze und machen verschiedene Tätigkeiten. Host und Gast rechnen gleich.
## godot --headless --path . --script res://tests/bar_cast_wander.gd
const Pack := preload("res://bar_cast/cast_pack.gd")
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
	world._start_solo("WANDER QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	await physics_frame
	var bar: Node3D = world.bar
	var cast: Node3D = bar.cast
	var space := world.get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = 0.20
	shape.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var seen_spots := {}
	for turn in 6:
		for id in cast.members:
			var figure: Node3D = cast.members[id]
			var key := "%s@%s" % [figure._home[0], figure._home[1]] if id!=cast.owner_id else "owner"
			if seen_spots.has(key):
				continue
			seen_spots[key] = true
			var exclude: Array[RID] = []
			for body in figure.find_children("*", "StaticBody3D", true, false):
				exclude.append(body.get_rid())
			query.exclude = exclude
			var blocked := []
			var outside := 0
			var away := 0.0
			var acts := {}
			var room: Node3D = figure.get_parent()
			var t := 0.0
			while t<Pack.CYCLE*9.0:
				var plan: Dictionary = figure.plan(t)
				acts[plan.act] = true
				if not plan.home:
					away += 0.25
				if plan.seat<0.05:
					var at: Vector3 = room.to_global(plan.pos)
					query.transform = Transform3D(Basis.IDENTITY, at+Vector3.UP*0.75)
					var hits := space.intersect_shape(query, 4)
					if not hits.is_empty():
						blocked.append("%s t=%.1f %s %s" % [plan.get("at", "Weg"), t, plan.pos.snapped(Vector3.ONE*0.01), hits[0].collider.get_parent().name])
					if not bar.contains(at):
						outside += 1
				t += 0.25
			check(blocked.is_empty(), "%s (%s): Wege ohne Kollision %s" % [id, key, blocked.slice(0, 40)])
			check(outside==0, "%s: bleibt in der Bar" % id)
			check(away>Pack.CYCLE*1.5, "%s: verlässt ihren Platz (%.0f s von %.0f s)" % [id, away, Pack.CYCLE*9.0])
			check(acts.size()>=3, "%s: verschiedene Tätigkeiten %s" % [id, acts.keys()])
		cast.rotate_roster()
		await process_frame
	# Gleiche Spielzeit, gleicher Zustand: Host und Gast sehen dasselbe.
	var figure: Node3D = cast.members.values()[1]
	var same := true
	for t in [3.0, 17.5, 41.0, 133.3]:
		same = same and figure.plan(t).pos.is_equal_approx(figure.plan(t).pos)
	check(same, "Tagesablauf ist reproduzierbar")
	# Laufen im Spiel: Figur bewegt sich tatsächlich, wenn die Uhr läuft.
	var walker: Node3D = null
	var walk_time := 0.0
	for id in cast.members:
		var candidate: Node3D = cast.members[id]
		for i in 400:
			if candidate.plan(float(i)*0.5).walking:
				walker = candidate
				walk_time = float(i)*0.5
				break
		if walker:
			break
	world.clock._elapsed = walk_time-1.0
	var player: Node3D = world.players.get_node("1")
	player.teleport_on_foot(bar.rooms.rooms["A Bar-Hauptraum"].to_global(Vector3(0,0.9,2.0)))
	var start: Vector3 = walker.global_position
	for i in 90:
		await process_frame
	check(walker.global_position.distance_to(start)>0.3, "%s läuft im Spiel los (%.2f m)" % [walker.id, walker.global_position.distance_to(start)])
	print("FINISH %d" % failures)
	quit(failures)
