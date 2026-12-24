extends SceneTree
## Kranich und die Wachen behalten auch im Gedränge (viele Bewaffnete) aus der Nähe ihr volles Modell.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Boss"); w.in_game = true; w._show_panel(null)
	for f in 60: await process_frame
	var player: CharacterBody3D = w.players.get_node("1")
	var heist: Node3D = w.heist
	heist.debug(PackedStringArray(["start","a"]),player)
	heist._start_boss(false)
	heist.quest.scene = ""
	heist._begin_roof_fight()
	heist.quest.scene = ""
	heist.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_physics_process(false)
	var boss: Node3D = heist.boss
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_position = boss.to_global(Vector3(0,1.6,-9))
	camera.look_at(boss.global_position+Vector3.UP)
	camera.make_current()
	var crowd := []
	for i in 24:
		var guard: Node3D = preload("res://city_resident.gd").new()
		w.population.add_child(guard)
		guard.build({"seed":i,"owner":"Wache","description":"","uniform":"swat"},true)
		guard.armed = true
		guard.global_position = camera.global_position+Vector3((i%8-3.5)*0.9,-1.6,-2.0-(i/8)*1.0)
		crowd.append(guard)
	for f in 90:
		boss.pose(0.016,Vector3.ZERO,"",false)
		boss.update_revolvers(true)
		for guard in crowd: guard.pose(0.016,Vector3.ZERO,"",false)
		await process_frame
	check(w.clock.crowded_combat,"Gedränge erkannt")
	check(is_instance_valid(boss.body) and boss.body.visible,"Boss zeigt sein volles Modell")
	check(not boss._proxy.visible,"Boss ist nicht die einfache Ersatzfigur")
	check(boss.revolvers.all(func(gun): return gun.visible),"Revolver sichtbar")
	check(crowd.all(func(g): return is_instance_valid(g.body) and g.body.visible),"alle 24 nahen Wachen voll sichtbar")
	if DisplayServer.get_name()!="headless":
		for l in root.find_children("*","CanvasLayer",true,false): l.hide()
		for d in root.find_children("*","Window",true,false): d.hide()
		paused = true
		var t := []
		for f in 60:
			var s := Time.get_ticks_usec(); await process_frame; t.append(Time.get_ticks_usec()-s)
		t.sort()
		print("KAMPF draws %d  median %.2f ms" % [RenderingServer.get_rendering_info(2),t[30]/1000.0])
		if OS.get_environment("BILD"):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("BILD"))
	print("failures: ",failures)
	quit(failures)
