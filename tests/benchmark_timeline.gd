extends SceneTree
## Wie entwickelt sich die Rechenzeit über die Spielzeit? Mit --fixed-fps 60 headless starten:
## godot --headless --fixed-fps 60 --path . --script res://tests/benchmark_timeline.gd
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Zeitlinie")
	world.in_game = true
	world._show_panel(null)
	for minute in 6:
		var t := Time.get_ticks_usec()
		for f in 900:
			await process_frame
		var ms := (Time.get_ticks_usec()-t)/1000.0/900.0
		var counts := {}
		for c in ["CharacterBody3D","RigidBody3D","Area3D","MeshInstance3D","Label3D"]:
			counts[c] = root.find_children("*",c,true,false).size()
		print("TIME %4.1f min  %.2f ms/Bild  Knoten %d  %s" % [(minute+1)*0.25, ms, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), counts])
	quit()
