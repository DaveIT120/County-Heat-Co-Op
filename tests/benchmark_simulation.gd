extends SceneTree
## Misst die reine Spiellogik + Physik pro Schritt (ohne Zeichnen): headless starten,
## Godot läuft so schnell es kann, ein Physikschritt pro Bild.
## godot --headless --path . --script res://tests/benchmark_simulation.gd
func _initialize() -> void:
	run.call_deferred()
func measure(label: String, steps := 400) -> float:
	for f in 30: await physics_frame
	var t := Time.get_ticks_usec()
	for f in steps: await physics_frame
	var ms := (Time.get_ticks_usec()-t)/1000.0/steps
	print("SIM %-28s %.2f ms/step" % [label, ms])
	return ms
func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Sim")
	world.in_game = true
	world._show_panel(null)
	for f in 300: await physics_frame
	Engine.max_physics_steps_per_frame = 1
	Engine.physics_ticks_per_second = 1000
	await measure("stadt")
	var heist: Node3D = world.heist
	var player := world.players.get_node("1") as CharacterBody3D
	player.teleport_on_foot(heist.building.to_global(Vector3(17,0.93,24.3)))
	await measure("heist")
	quit()
