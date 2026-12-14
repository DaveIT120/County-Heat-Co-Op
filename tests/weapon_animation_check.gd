extends SceneTree
## Schießt, lädt nach und inspiziert jede Waffe in der Ego-Ansicht und prüft, dass alle Teile
## danach wieder in Ruhe stehen. godot --headless --path . --script res://tests/weapon_animation_check.gd
const Catalog := preload("res://weapon_catalog.gd")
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
	world._start_solo("WEAPON QA")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frame
	var player: Node3D = world.players.get_node("1")
	var rig: Node = player.gear.rig
	for id in Catalog.WEAPONS:
		rig.set_weapon(id)
		rig.set_equipped(true)
		var parts: Dictionary = rig._parts
		var slide_rest: Vector3 = parts.slide.position
		var moved := 0.0
		for shot in 3:
			rig.kick()
			for i in 12:
				rig.update_view(1.0/60.0, true, 0.0, true)
				moved = maxf(moved, parts.slide.position.distance_to(slide_rest)+absf(parts.slide.rotation.z)+(absf(parts.lever.rotation.x) if parts.has("lever") else 0.0))
				await process_frame
		for i in 60:
			rig.update_view(1.0/60.0, true, 0.0, true)
			await process_frame
		var style: StringName = Catalog.weapon(id).style
		if style not in [&"revolver", &"break", &"pump"]:
			check(moved>0.01, "%s: Schlitten/Verschluss bewegt sich beim Schuss (%.3f)" % [id, moved])
		for act in [&"reload", &"inspect"]:
			rig.play_action(act)
			var frames := 0
			while rig.action!=&"" and frames<400:
				rig.update_view(1.0/60.0, true, 0.0, true)
				frames += 1
				await process_frame
			check(rig.action==&"", "%s: %s läuft durch (%d Bilder)" % [id, act, frames])
		for i in 5:
			rig.update_view(1.0/60.0, true, 0.0, true)
			await process_frame
		var rested: bool = parts.slide.position.distance_to(slide_rest)<0.002 and rig._geometry.transform.origin.length()<0.002
		check(rested, "%s: alles wieder in Ruhe" % id)
	print("FINISH %d" % failures)
	quit(failures)
