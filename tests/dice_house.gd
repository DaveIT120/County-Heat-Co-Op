extends SceneTree
## Würfelstube: Szene läuft, Leertaste springt zum Ergebnis, Augen stimmen, ausgezahlt wird erst danach.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func space() -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = KEY_SPACE; e.keycode = KEY_SPACE; e.pressed = true; return e
func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args(); var Dice: Script = load("res://kuro_games/dice.gd")
	for v in range(1,7):
		var up: Vector3 = Dice._face(v).inverse()*(Dice._face(v)*Vector3.UP); if not up.is_equal_approx(Vector3.UP): check(false,"Fläche %d" % v)
	if shots:
		var host := Node.new(); host.set_script(null); var life: Node = load("res://kuro_life.gd").new(); life._font = load(life.FONT)
		var scene: Control = Dice.new(); scene.dice = [5,2]; scene.stake = 250; scene.guess = false; root.add_child(scene); scene.open(life); scene.set_process(false)
		for t: float in [0.8,2.3,3.5,5.0,5.85,7.6]:
			scene._time = t; scene._line = "Gerade … oder ungerade?" if t<6 else "Heute mag dich der Becher."
			for i in 4: scene._pose(); scene._paper.queue_redraw(); await process_frame
			root.get_texture().get_image().save_png("/tmp/perf/x_dice_%d.png" % roundi(t*10))
		scene.free(); life.free(); quit(); return
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for i in 40: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	var venue: Dictionary = w.kuro.venues.filter(func(v): return v.kind=="dice")[0]; p.teleport_on_foot(venue.front+Vector3.UP*0.95); w.market.reward(1,5000-int(w.market.account(1).money),0,"")
	for i in 60: await physics_frame
	w.kuro._offer_dice(); check(w.kuro._choices.size()==7,"sechs Wetten zur Wahl"); w.kuro.ask("dice",[true,250]); await process_frame
	var game: Control = w.kuro._game; check(is_instance_valid(game) and root.disable_3d,"Szene läuft, die Welt pausiert im Bild"); check(w.market.account(1).money==4750,"Einsatz weg, Ergebnis noch geheim")
	for i in 60: await process_frame
	check(game._time>0.5 and game._time<Dice.SHOWN,"Vorspiel"); w.kuro.handle(space()); check(game._time>=Dice.SHOWN and w.market.account(1).money==4750,"Leertaste springt zum Ergebnis")
	var tops := []
	for k in 2: tops.append((game._cubes[k].basis*(Dice._face(int(game.dice[k]))*Vector3.UP)).is_equal_approx(Vector3.UP))
	check(tops==[true,true],"oben liegen %d und %d" % [game.dice[0],game.dice[1]]); var won: bool = (int(game.dice[0])+int(game.dice[1]))%2==0
	for i in 40: await process_frame
	w.kuro.handle(space())
	for i in 6: await process_frame
	check(w.market.account(1).money==(5250 if won else 4750),"danach ausgezahlt"); check(not root.disable_3d and is_instance_valid(w.kuro._talk),"zurück am Tisch: noch eine Runde?")
	w.kuro.ask("dice",[true,50]); await process_frame; var t := 0
	while is_instance_valid(w.kuro._game) and t<1200: await process_frame; t += 1
	check(t>300 and t<900,"läuft auch von allein zu Ende (%.1f s)" % (t/60.0)); w.kuro.close()
	w.kuro.ask("dice",[true,50]); await process_frame; w.kuro.close()
	for i in 6: await process_frame
	check(w.kuro._bets.is_empty() and p.input_enabled and not root.disable_3d,"mittendrin gegangen: trotzdem abgerechnet")
	print("failures: ",failures); quit(failures)
