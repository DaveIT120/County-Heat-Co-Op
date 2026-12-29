extends SceneTree
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func fr(n: int) -> void:
	for i in n: await physics_frame
func gauge(t: String, n := 400) -> void:
	var a := Time.get_ticks_usec(); await fr(n); print("ZEIT %s %.2f ms" % [t,(Time.get_ticks_usec()-a)/1000.0/n])
func run() -> void:
	seed(2)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); p = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.clock.set_period("day")
	await fr(200); p.teleport_on_foot(Vector3(147,0.95,87)); await fr(200)
	var five := "fuenf" in OS.get_cmdline_user_args()
	if five:
		w.crime.force_mask(1); w.crime._state(1).stars = 5; w.crime._state(1).position = p.global_position
		await fr(1800); w.crime._state(1).stars = 5; w.crime._state(1).position = p.global_position
	print("FIGUREN ",get_nodes_in_group("county_actor").size()," nah ",get_nodes_in_group("county_actor").filter(func(a): return a.global_position.distance_to(p.global_position)<60).size())
	EngineDebugger.profiler_enable("scripts",false); EngineDebugger.profiler_enable("scripts",true); print("ANFANG"); await gauge("alles",600); EngineDebugger.profiler_enable("scripts",false); print("SCHLUSS")
	quit()
