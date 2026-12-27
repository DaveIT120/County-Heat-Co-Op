extends SceneTree
## Alle Einbau-Minispiele am Auto werden einmal durchgespielt. Mit -- shots: Standbilder nach /tmp/perf/x_*.png.
const Dialog := preload("res://vehicle_service_dialog.gd")
const Parts := preload("res://vehicle_parts.gd")
var failures := 0
var shots := false
class Gear extends Node:
	var service_wheel := 0
	var service_car: Node
	var service_pose := Vector2.ZERO
	func end_service_pose() -> void: service_pose = Vector2(-1,0)

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1

func key(game: Control, code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	game.handle(event)

func click(game: Control, at: Vector2, pressed := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at+game.canvas.get_global_rect().position
	game.handle(event)

func step(game: Control, seconds: float) -> void:
	var t := 0.0
	while t<seconds and not game.done:
		game._process(1.0/60.0)
		t += 1.0/60.0

func shot(title: String) -> void:
	if not shots: return
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)

## Halten, bis die Bedingung gilt.
func hold(game: Control, until: Callable, limit := 12.0) -> void:
	key(game,KEY_SPACE)
	var t := 0.0
	while t<limit and not until.call() and not game.done:
		game._process(1.0/60.0)
		t += 1.0/60.0
	key(game,KEY_SPACE,false)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	seed(3)
	var back := ColorRect.new()
	back.color = Color("#4a5a60")
	back.size = Vector2(1920,1080)
	root.add_child(back)
	var dialog := Dialog.new()
	root.add_child(dialog)
	var gear := Gear.new()
	root.add_child(gear)
	await process_frame
	var done := []
	dialog.completed.connect(func(item): done.append(item))
	for base: StringName in Parts.PARTS:
		done.clear()
		gear.service_wheel = 2 if base==&"tires" else -1
		dialog.begin(gear,Parts.id_for(base,3))
		dialog.show()
		dialog.set_process(false)
		var game: Control = dialog.game
		game.set_process(false)
		await process_frame
		step(game,0.3)
		match base:
			&"fasteners":
				await shot("panel_a")
				for i in 40:
					if game.stage==1: break
					while not game._on_mark(): step(game,0.02)
					key(game,KEY_SPACE); key(game,KEY_SPACE,false)
				check(game.stage==1,"Dellen ausgebeult")
				key(game,KEY_SPACE); step(game,3.0); key(game,KEY_SPACE,false)
				check(game.at==0,"Überdreht zählt nicht")
				for i in 4:
					hold(game,func(): return game.tight[game.at]>=game.low+0.05)
					if i==1: key(game,KEY_SPACE); step(game,0.4); await shot("panel_b"); game.tight[game.at] = 0.0; key(game,KEY_SPACE,false)
			&"windshield",&"windows":
				for shard: Vector2 in game.shards.duplicate(): click(game,shard)
				check(game.stage==1,"Splitter sind raus")
				click(game,game._edge(0.0))
				var t := 0.0
				while game.stage==1 and t<20.0:
					var move := InputEventMouseMotion.new()
					move.position = game._edge(game.glue)+game.canvas.get_global_rect().position
					game.handle(move); step(game,0.05); t += 0.05
					if absf(t-2.0)<0.026: await shot("glass_a_%s" % base)
				check(game.stage==2,"Kleber liegt ringsum")
				click(game,game.pane)
				var move := InputEventMouseMotion.new()
				move.position = game.FRAME.get_center()+Vector2(3,2)+game.canvas.get_global_rect().position
				game.handle(move); await shot("glass_b_%s" % base); click(game,Vector2.ZERO,false)
				check(game.stage==3,"Scheibe sitzt")
				for i in 4: click(game,game._edge(i/4.0))
			&"spark_plug":
				for i in 8:
					key(game,KEY_A if i%2==0 else KEY_D); step(game,0.2)
					if i==4: await shot("plug_a")
				check(game.stage==1,"Alte Kerze ist raus")
				key(game,KEY_SPACE)
				check(game.stage==1,"Falscher Abstand wird abgelehnt")
				for i in 60:
					if absf(game.gap-0.8)<0.02: break
					key(game,KEY_A if game.gap>0.8 else KEY_D); step(game,0.05)
				await shot("plug_b")
				key(game,KEY_SPACE)
				for i in 8:
					key(game,KEY_A if i%2==0 else KEY_D); step(game,0.2)
				await shot("plug_c")
				key(game,KEY_SPACE)
			&"drive_belt":
				var press: Vector2 = game.WHEELS[0][0]
				click(game,press)
				for i in range(1,6):
					var move := InputEventMouseMotion.new()
					move.position = game.WHEELS[i%5][0]+game.canvas.get_global_rect().position
					game.handle(move)
					step(game,0.1)
					if i==3: await shot("belt_a")
				check(game.stage==1,"Riemen liegt auf")
				var t := 0.0
				var held := false
				while not game.done and t<15.0:
					var want: bool = game.tension<0.63
					if want!=held:
						held = want
						key(game,KEY_SPACE,want)
					step(game,0.03); t += 0.03
					if absf(t-1.5)<0.016: await shot("belt_b")
			&"fuel_line":
				await shot("pipe_a")
				# Suche: Drehungen je Feld entlang eines gültigen Wegs.
				check(solve(game),"Es gibt immer einen Weg")
			&"engine_block":
				key(game,KEY_D); 
				while game.trolley<330.0: step(game,0.02)
				key(game,KEY_D,false); step(game,3.0)
				await shot("engine_a")
				hold(game,func(): return game.stage==1)
				check(game.stage==1,"Alter Motor hängt")
				step(game,2.0)
				key(game,KEY_A)
				while game.stage==1: step(game,0.02)
				key(game,KEY_A,false)
				key(game,KEY_D)
				while game.trolley<329.0: step(game,0.01)
				key(game,KEY_D,false)
				step(game,1.0); await shot("engine_b"); step(game,7.0)
				hold(game,func(): return game.done,14.0)
			&"fuel_can":
				# Alles daneben: Der Kanister ist leer, im Tank ist nichts dazugekommen.
				var clumsy: Control = load("res://car_games/fuel_game.gd").new()
				root.add_child(clumsy); clumsy.start = 0.3; clumsy.spec = {"rarity":1}; clumsy.open(root); clumsy.set_process(false)
				for i in 600:
					clumsy.holding = true; clumsy.can_x = 90.0 if clumsy.funnel_x>300.0 else 510.0
					clumsy._process(1.0/30.0)
				check(clumsy.done and is_equal_approx(clumsy.tank,0.3),"Alles daneben: Tank bleibt bei 30 Prozent")
				clumsy.queue_free()
				var t := 0.0
				while not game.done and t<60.0:
					game.can_x = game.funnel_x
					game.holding = game.bowl<0.7
					step(game,0.05); t += 0.05
					if absf(t-4.0)<0.026: await shot("fuel_a")
			&"tires":
				click(game,game._nut(1)); step(game,1.0); click(game,game._nut(1),false)
				check(game.at==0,"Falsche Mutter zählt nicht")
				for i in 5:
					var nut: int = game.STAR[game.at]
					click(game,game._nut(nut)); step(game,0.3)
					if i==2: await shot("wheel_a")
					step(game,0.4); click(game,game._nut(nut),false)
				check(game.stage==1,"Rad ist ab")
				step(game,0.6); await shot("wheel_b"); step(game,2.0)
				game.turn = 0.02
				key(game,KEY_SPACE); key(game,KEY_SPACE,false)
				for i in 5:
					hold(game,func(): return game.torque>0.65)
					if i==2: key(game,KEY_SPACE); step(game,0.6); await shot("wheel_c"); game.torque = 0.7; key(game,KEY_SPACE,false)
		check(game.done,"%s geschafft" % game.title)
		if base==&"fuel_can": check(game.tank==1.0 and dialog.fuel_level()==100.0,"Sauber gegossen: 100 Prozent")
		await create_timer(1.3).timeout
		check(done==[Parts.id_for(base,3)],"%s meldet den Einbau" % game.title)
		dialog.close()
	check(gear.service_pose.x<0.0,"Figur hört auf zu schrauben")
	print("failures ",failures)
	quit(failures)

## Tiefensuche über alle Drehungen entlang des Wegs.
func solve(game: Control) -> bool:
	var goal := Vector2i(game.COLS-1,game.end_row)
	var found := walk(game,Vector2i(0,game.start_row),8,{},goal)
	if found.is_empty(): return false
	for cell: Vector2i in found:
		for i in 4:
			if game.done or game.tiles[cell]==found[cell]: break
			game._turn(cell)
	return game.done

func walk(game: Control, cell: Vector2i, from: int, used: Dictionary, goal: Vector2i) -> Dictionary:
	if not game.tiles.has(cell) or used.has(cell): return {}
	var bits: int = game.tiles[cell]
	for i in 4:
		bits = game._rotate(bits)
		if not bits&from: continue
		var next := used.duplicate()
		next[cell] = bits
		if cell==goal and bits&2: return next
		for side: int in game.STEP:
			if side!=from and bits&side:
				var rest := walk(game,cell+game.STEP[side],game._opposite(side),next,goal)
				if not rest.is_empty(): return rest
	return {}
