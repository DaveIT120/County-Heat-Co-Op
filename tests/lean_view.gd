extends SceneTree
## Bilder: Lehnen mit Waffe, Visier, Fäusten; eigene Sicht und von vorn/hinten.
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func own(title: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	p.teleport_on_foot(w.population._ground(f.point)+Vector3.UP*0.95); await frames(20)
	p.gear.inventory.add(&"light_carbine",1); var kit: Dictionary = p.gear.Catalog.factory_parts(&"light_carbine"); kit[&"sight"] = &"dot"; p.gear._weapons[&"light_carbine"] = {"loaded":7,"parts":kit}; p.gear.equip_weapon(&"light_carbine"); await frames(60)
	for kind in ["gun","fists"]:
		if kind=="fists":
			p.gear.set_equipped(false); await frames(60)
			Input.action_press(&"aim_weapon")
		await frames(20); await own(kind+"_0")
		Input.action_press(&"lean_right"); await frames(30); await own(kind+"_E")
		p._set_third_person(true); await frames(10); await own(kind+"_E3"); p._set_third_person(false)
		if kind=="gun":
			Input.action_press(&"aim_weapon"); await frames(30); await own("gun_E_ads"); Input.action_release(&"aim_weapon")
		Input.action_release(&"lean_right"); await frames(20)
		Input.action_press(&"lean_left"); await frames(40); await own(kind+"_Q")
		Input.action_release(&"lean_left"); await frames(30)
	quit()
