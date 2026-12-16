extends SceneTree
## Standbilder aller Uhrwerk-Minispiele (nach /tmp/mini_<name>.png) und ein kurzer Logiktest.
const GAMES := ["wrench_game","cutter_game","wiring_game","tuner_game","breaker_game","coolant_game"]
var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func key(game: Control, code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	game.handle(event)


func step(game: Control, seconds: float) -> void:
	var t := 0.0
	while t<seconds:
		game._process(1.0/30.0)
		t += 1.0/30.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var host := Node.new()
	root.add_child(host)
	var bg := ColorRect.new()
	bg.color = Color("#202020")
	bg.size = Vector2(800,600)
	root.add_child(bg)
	for name in GAMES:
		var game: Control = load("res://heist_central/minigames/%s.gd" % name).new()
		root.add_child(game)
		game.position = Vector2(80,50)
		var won := [false]
		game.finished.connect(func(ok): won[0] = ok)
		game.open(host)
		match name:
			"wrench_game":
				for b in 4:
					for r in 3:
						key(game,KEY_SPACE)
					for t in 8:
						key(game,KEY_A if t%2==0 else KEY_D)
						step(game,0.2)
			"tuner_game":
				game.freq = game.target_freq
				game.phase = game.target_phase
				step(game,1.6)
			"coolant_game":
				game.fill = 0.98
				game.pressure = game.band
				step(game,0.4)
			_:
				step(game,1.3)
		step(game,1.3)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/mini_%s.png" % name)
		if name in ["wrench_game","tuner_game","coolant_game"]:
			check(won[0] or game.done,"%s lässt sich gewinnen" % name)
		game.queue_free()
		await process_frame
	print("FINISH %d" % failures)
	quit(failures)
