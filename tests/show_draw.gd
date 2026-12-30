extends SceneTree
## Einstellung „Waffe beim Ziehen ansehen“: spielt beim Ziehen, läuft beim Gehen weiter, Schuss und Zielen brechen ab.
const Play := preload("res://county_play_settings.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
var me: CharacterBody3D
func slots(event: InputEvent) -> bool:
	for slot in me.Bindings.SLOT_ACTIONS.size():
		if event.is_action_pressed(me.Bindings.SLOT_ACTIONS[slot]) and not me.gear.busy(): me.gear.select_slot(slot)
	return true
func press(action: StringName, down := true) -> void:
	var event: InputEvent = InputMap.action_get_events(action)[0].duplicate(); event.pressed = down
	if event is InputEventKey: event.keycode = event.physical_keycode
	if down: Input.action_press(action)
	else: Input.action_release(action)
	me.gear.interrupt(event) or me.gear.handle_input(event) or slots(event); await frames(2)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	var p: CharacterBody3D = w.players.get_node("1"); var g: Node = p.gear; me = p; p.godmode = true; p.input_enabled = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print(g.give_full_kit()); await frames(5)
	for on in [false,true]:
		Play.show_draw = on; g.set_equipped(false); await frames(5); await press(&"select_primary"); await press(&"select_primary",false)
		check(g.equipped and (g.rig.action==&"inspect")==on,"Ziehen mit Option %s: %s" % ["an" if on else "aus",g.rig.action])
	await press(&"move_forward"); await press(&"fly_boost"); await frames(20)
	check(g.rig.action==&"inspect","läuft beim Rennen weiter"); await press(&"move_forward",false); await press(&"fly_boost",false)
	var before: int = g.loaded; p.godmode = false; await press(&"fire"); await frames(4); check(g.rig.action!=&"inspect","Schießen bricht ab"); await press(&"fire",false); check(g._fire_delay>0.0 or g.loaded<before,"und der Schuss geht sofort los"); p.godmode = true
	await frames(40); await press(&"select_secondary"); check(g.rig.action==&"inspect" and g.weapon_id==&"double_revolver","zweite Waffe wird auch gezeigt")
	await press(&"aim_weapon"); await frames(3); check(g.rig.action!=&"inspect" and g.wants_aim(),"Zielen bricht ab und zielt sofort"); await press(&"aim_weapon",false)
	await press(&"select_secondary",false); await press(&"select_secondary"); check(g.rig.action!=&"inspect","schon in der Hand: keine Wiederholung"); await press(&"select_secondary",false)
	await press(&"aim_weapon"); await press(&"select_primary"); check(g.rig.action!=&"inspect","wer beim Ziehen zielt, sieht keine Vorführung"); await press(&"aim_weapon",false); await press(&"select_primary",false)
	await press(&"select_melee"); await press(&"select_melee",false); check(g.rig.action==&"inspect" and g.held_item==&"knife","Messer auch")
	Play.show_draw = false; print("failures: ",failures); quit(failures)
