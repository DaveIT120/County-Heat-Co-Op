extends SceneTree
## Beim Tippen gehören alle Tasten dem Textfeld, Medizin stapelt sich, Auftragszeichen verdecken keine Logos.
const Inventory := preload("res://field_inventory.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await process_frame
func press(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new(); key.keycode = code; key.physical_keycode = code; key.unicode = code if code<128 else 0; key.pressed = down
		root.push_input(key); await frames(2)
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	w._show_panel(w.phone); w.phone._show_store(); w.phone._show_store(); await frames(5)
	var field: LineEdit = w.phone._loadout_name
	if not field.is_visible_in_tree():
		for button: Button in w.phone.find_children("*","Button",true,false):
			if button.text=="Loadouts" and button.is_visible_in_tree(): button.pressed.emit(); break
		await frames(5); field = w.phone._loadout_name
	check(field.is_visible_in_tree(),"Loadout-Name zu sehen"); field.grab_focus(); field.edit(); await frames(3)
	for code in [KEY_P,KEY_E,KEY_M,KEY_I]: await press(code)
	check(w._active_panel==w.phone,"Handy bleibt offen"); check(field.text.to_lower()=="pemi","Text steht da: %s" % field.text)
	await press(KEY_ENTER); check(field.is_editing(),"Enter beendet das Schreiben nicht")
	await press(KEY_ESCAPE); check(w._active_panel==w.phone and not field.has_focus(),"Escape beendet nur das Schreiben"); await press(KEY_P); check(w._active_panel!=w.phone,"danach schließt P das Handy wieder")
	var bag := Inventory.new(); bag.width = 6; bag.height = 4
	bag.add(&"bandage",3); bag.add(&"bandage",4,{"id":"x"}); bag.add(&"stim_speed",2); bag.add(&"stim_speed",1)
	check(bag.slots.size()==3 and bag.count(&"bandage")==7,"7 Verbände auf zwei Feldern, Stims auf einem (%d)" % bag.slots.size())
	var old := Inventory.new(); old.width = 6; old.height = 4
	for i in 4: old.slots.append({"item":&"first_aid","quantity":1,"cell":Vector2i(i,0),"size":Vector2i.ONE})
	old.stack_medicine(); check(old.slots.size()==2 and old.count(&"first_aid")==4,"alter Spielstand wird zusammengelegt")
	var gear: Node = w.players.get_node("1").gear; gear.inventory.slots.clear(); gear.inventory.add(&"bandage",3); gear._refresh(); await frames(3); check(str(w.players.get_node("1").hud.item_names[5]).begins_with("3"),"Medizin-Slot zeigt 3×: %s" % w.players.get_node("1").hud.item_names[5])
	w.players.get_node("1").health = 40; gear.use_medicine(); await frames(3); check(gear.inventory.count(&"bandage")==2,"einer verbraucht")
	# Karte
	for id in w.quests.everyone(): w.quests.meet(id,w.players.get_node("1").global_position)
	w.quests.offers.clear(); w._show_panel(w.world_map); await frames(30)
	print("Zeichen ",w.world_map._pins.size()); var worst := INF
	for i in w.world_map._pins.size():
		for j in i: worst = minf(worst,w.world_map._pins[i].distance_to(w.world_map._pins[j]))
	if "shots" in OS.get_cmdline_user_args(): root.get_texture().get_image().save_png("/tmp/perf/x_map.png")
	w._show_panel(null)
	# Spur zieht mit dem Auftrag mit
	var q: Node = w.quests; var giver: String = q.everyone().filter(func(id): return q.whereabouts(id).is_finite())[0]
	q.active[giver] = {"type":"story","giver":giver,"title":"Test","step":0,"steps":[["go","","Geh hin"]],"stage":"there","ready":false,"x":300.0,"z":40.0,"kind":"go","reward":1,"xp":1}; q.track(giver); await frames(3)
	check(w.waypoints.marker.distance_to(Vector2(300,40))<1.0,"Spur zum Auftrag"); q.active[giver].x = 500.0; q._publish(); await frames(3); check(w.waypoints.marker.distance_to(Vector2(500,40))<1.0,"nächster Schritt: Spur zieht mit")
	q.active[giver].ready = true; q._publish(); await frames(3); check(w.waypoints.marker.distance_to(q.whereabouts(giver))<1.0,"fertig: Spur führt zum Auftraggeber"); q.active.erase(giver); q._publish(); await frames(3); check(not w.waypoints.marker.is_finite(),"abgegeben: Spur weg")
	var plain: Node3D = load("res://citizen_car.gd").new(); plain.response_model = "undercover"; check(w.world_map.hidden_police(plain),"Zivilstreife nicht auf der Karte"); plain.free()
	print("typing failures=",failures); quit(failures)
