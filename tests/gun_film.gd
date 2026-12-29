extends SceneTree
## Bilderreihe von Nachladen und Ansehen. Aufruf mit Fenster: GUNS=id,id ACT=reload VIEW=1|3, Bilder nach /tmp/perf/film_*.png
var world: Node3D


func _init() -> void:
	call_deferred("run")


func run() -> void:
	world = load("res://world.tscn").instantiate(); root.add_child(world); current_scene = world
	world._start_solo("FILM"); world.in_game = true; world._show_panel(null); world.population.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.render_loop_enabled = false
	for i in 10: await process_frame
	for box in root.find_children("*","Window",true,false): box.hide()
	world._show_panel(null)
	var p: Node3D = world.players.get_node("1")
	var act := StringName(OS.get_environment("ACT")); var part := StringName(OS.get_environment("MAG"))
	var third := OS.get_environment("VIEW")=="3"
	p.hud.hide(); p.hud.modulate.a = 0.0
	var eye := Camera3D.new(); root.add_child(eye); eye.fov = 40
	for id in OS.get_environment("GUNS").split(","):
		var gear: Node = p.gear
		if not gear._assigned.has(StringName(id)):
			gear.receive_stack(StringName(id),1,{"loaded":0,"parts":gear.Catalog.factory_parts(StringName(id))})
		gear.equip_weapon(StringName(id)); gear.loaded = 0
		for i in 30: await process_frame
		if gear.rig.action!=&"": gear.rig.cancel_action()
		if part!=&"":
			gear.attachments[&"magazine"] = part; gear.rig.set_parts(gear.attachments)
		gear.rig.fresh = 2
		gear.rig.play_action(act)
		if third:
			p._set_third_person(true)
		for shot in 12:
			var due := (shot+0.5)/12.0
			while gear.rig.action!=&"" and gear.rig.action_progress()<due: await process_frame
			if third:
				eye.global_position = p.global_position+p.global_basis*Vector3(-1.1,0.75,-1.5); eye.look_at(p.global_position+Vector3.UP*0.52)
				eye.make_current(); p.model.show()
			RenderingServer.force_draw(); await process_frame; RenderingServer.force_draw()
			root.get_texture().get_image().save_png("/tmp/perf/film_%s_%02d.png" % [id,shot])
		while gear.rig.action!=&"": await process_frame
	quit()
