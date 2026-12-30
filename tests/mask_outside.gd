extends SceneTree
## Draußen geht die Maske immer ab, auch mit fünf Sternen; im fremden Haus nicht.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; var c: Node = w.crime
	c.put_on_mask(1); c._state(1).stars = 5; c._publish(1); await frames(5)
	check(c.wanted(1)==5 and c.masked(1),"maskiert mit fünf Sternen"); check(c.can_change_mask(1,p),"auf der Straße darf sie ab")
	c._mask_input(1,true); await frames(240); check(not c.masked(1),"und sie ist ab"); check(c.wanted(1)>0,"gesucht bleibt man trotzdem")
	c.put_on_mask(1); var home: Node3D = w.city.residences.filter(func(h): return h.get_meta("kind","")=="house" and h.ground_height>0)[0]; p.teleport_on_foot(home.to_global(Vector3(0,1.1,1))); await frames(20)
	check(not c.can_change_mask(1,p),"im fremden Haus bleibt sie auf")
	print("failures: ",failures); quit(failures)
