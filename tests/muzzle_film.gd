extends SceneTree
## Bilderreihe eines Schusses je Waffe. GUNS=…, VIEW=1|3
func _init() -> void: call_deferred("run")
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("FEUER"); w.in_game = true; w.population.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.render_loop_enabled = false
	for i in 10: await process_frame
	for box in root.find_children("*","Window",true,false): box.hide()
	w._show_panel(null)
	var p: Node3D = w.players.get_node("1"); p.hud.hide(); p.hud.modulate.a = 0.0
	w.field_site.toggle_range(p); for i in 40: await process_frame
	var third := OS.get_environment("VIEW")=="3"
	var eye := Camera3D.new(); root.add_child(eye); eye.fov = 45
	if third: p._set_third_person(true)
	for id in OS.get_environment("GUNS").split(","):
		var gear: Node = p.gear
		if not gear._assigned.has(StringName(id)): gear.receive_stack(StringName(id),1,{"loaded":5,"parts":gear.Catalog.factory_parts(StringName(id))})
		gear.equip_weapon(StringName(id))
		for i in 60: await process_frame
		if gear.rig.action!=&"": gear.rig.cancel_action()
		gear.loaded = 5; gear._fire_delay = 0.0
		if third:
			Input.action_press("aim_weapon"); for i in 30: await process_frame
		gear._fire()
		for shot in 6:
			for i in [1,1,2,6,14,20][shot]: await process_frame
			if third:
				eye.make_current(); p.model.show(); eye.global_position = p.global_position+p.global_basis*Vector3(-2.6,0.9,-1.6); eye.look_at(p.global_position+p.global_basis*Vector3(0,0.6,-0.9))
			RenderingServer.force_draw()
			root.get_texture().get_image().save_png("/tmp/perf/film_%s_%02d.png" % [id,shot])
		Input.action_release("aim_weapon")
	quit()
