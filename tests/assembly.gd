extends SceneTree
## Möbel aufbauen: einfache ohne Schrauben, Technik mit passenden Schritten, jeder Schritt spielbar.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func mouse(game: Control, at: Vector2, press := 0) -> void:
	var event: InputEventMouse = InputEventMouseMotion.new() if press==0 else InputEventMouseButton.new()
	if press!=0: event.button_index = MOUSE_BUTTON_LEFT; event.pressed = press>0
	event.position = game.canvas.get_global_transform_with_canvas()*at; event.global_position = event.position
	game._input_game(event)
func shot(name: String) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % name)
func run() -> void:
	var Game := load("res://assembly_game.gd"); var store: Node3D = load("res://county_furniture.gd").new(); store.set_process(false); store.set_physics_process(false)
	var seen := {}
	for kind: String in store.STOCK:
		if not Game.needs(kind): continue
		var game: Control = Game.new(); game.setup(store,kind); var won := [false]
		if game.has_signal("finished"): game.finished.connect(func(ok): won[0] = ok)
		root.add_child(game); game._begin()
		for i in 3: await process_frame
		var phases := []
		for turn in 60:
			if phases.is_empty() or phases[-1]!=game._phase: phases.append(game._phase)
			if game._phase=="end": break
			var phase: String = game._phase
			if seen.has(phase) or phase in ["place","Wasser","Strom"]:
				game.skip_step(); continue
			seen[phase] = kind; await shot(phase)
			for i in 1500:
				if game._phase!=phase: break
				match phase:
					"bolt","unbolt":
						if game._bolt<0:
							for b in game._bolts: if not b.done: mouse(game,b.at,1); break
						elif phase=="bolt" and game._turn>0.70: mouse(game,Vector2.ZERO,-1)
					"level": game._screw = move_toward(game._screw,-game._tilt,0.02)
					"silicone","cable":
						if not game._hold: mouse(game,game._path_at(game._along),1)
						mouse(game,game._path_at(game._along+12.0))
					"clips":
						if not game._hold and game._next_clip<4: mouse(game,game._clips[game._next_clip].at,1)
					"foil":
						if not game._hold: mouse(game,Vector2(125,95),1)
						mouse(game,Vector2(140+fmod(i*20.0,350),110+float((int(i*20.0/350)*36)%200)))
				await process_frame
			check(game._phase!=phase,"Schritt %s bei %s spielbar" % [phase,kind])
		check(game._phase=="end","%s: %s" % [kind,phases])
		if not Game.technical(kind): check(not phases.has("bolt"),"%s ohne Schrauben" % kind)
		game.queue_free(); await process_frame
	print("failures ",failures); store.free(); quit(failures)
