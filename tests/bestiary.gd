extends SceneTree
## Gegner-Enzyklopädie: Erkennen, Zählen, Beute stimmt mit dem überein, was wirklich fällt. BILDER=Ordner macht Fotos.
const Beasts := preload("res://bestiary.gd")
const Book := preload("res://encyclopedia.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Panel_ := preload("res://encyclopedia_panel.gd")
var failures := 0
var w: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String) -> void:
	if OS.get_environment("BILDER")=="": return
	RenderingServer.render_loop_enabled = true
	for i in 260: await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("BILDER")+"/"+title+".png")
	RenderingServer.render_loop_enabled = false
func fits(id: StringName, item: StringName) -> bool:
	var pool: Array = Beasts.loot(id).map(func(row): return row[0])
	return item in pool or &"watch" in pool and item in Beasts.watches()
func run() -> void:
	Book.dry = true
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true
	Book.use("bestiarium"); Beasts._for = "?"; Beasts._load(Book); Beasts._beaten = {}; Book._found = {}
	var bad := []
	for id in Beasts.people():
		for row in Beasts.loot(id):
			if row[0]!=&"watch" and Catalog.item(row[0]).is_empty(): bad.append([id,row[0]])
	check(bad.is_empty(),"alle Beutestücke gibt es wirklich %s" % str(bad))
	check(Beasts.people().size()>=36,"%d Gegner" % Beasts.people().size())
	check(Beasts.progress().x==0,"am Anfang keiner besiegt")
	# Figuren hinstellen, töten, Eintrag und Beute prüfen
	var S := Vector3(147,0,87); p.teleport_on_foot(S+Vector3.UP); await frames(30)
	var cases := {"police":&"officer","stash_guard":&"stash_guard","armored_guard":&"armored_guard","civilian":&"","armed_civilian":&"","fbi_ghost":&"ghost"}
	for kind in cases:
		for i in 3:
			var before: Array = get_nodes_in_group("county_actor")
			print("  ",w.population.cheat_spawn_npc(1,kind)); await frames(6)
			var fresh: Array = get_nodes_in_group("county_actor").filter(func(a): return a not in before and a.global_position.distance_to(p.global_position)<12.0)
			if fresh.is_empty(): print("  ",kind," nicht da"); continue
			var actor: Node3D = fresh[-1]
			var found := Beasts.kind_of(actor,w)
			if i==0: check(found==cases[kind],"%s erkannt als „%s“" % [kind,found])
			var old := Beasts.count(cases[kind])
			if cases[kind]!=&"":
				actor.last_attacker = 1; actor.health = 0
				var picks: Array = w.field_site._pickups.keys()
				w.population.publish_actor(actor); await frames(2)
				if i==0: check(Beasts.count(cases[kind])==old+1,"%s gezählt" % kind)
				var drops: Array = w.field_site._pickups.keys().filter(func(k): return k not in picks).map(func(k): return w.field_site._pickups[k].item)
				for item in drops: check(fits(cases[kind],item),"%s: %s steht in der Beuteliste" % [kind,item])
			else:
				w.population._remove_cheat_npc(int(str(actor.name).get_slice("_",1)))
			await frames(2)
	check(w.bestiary!=null and Beasts.progress().x>=4,"%d Einträge frei" % Beasts.progress().x)
	# Bandenleute und Bosse über die Merkmale
	var area := 0
	for i in w.gangs.areas.size(): if w.gangs.areas[i].kind=="gang": area = i
	var member: Dictionary = w.gangs.enlist(area,S+Vector3(3,0,3)); await frames(3)
	check(Beasts.kind_of(member.actor,w)==&"member","Bandenmitglied")
	member.actor.set_meta("boss",true); w.gangs.areas[area].boss = {"id":&"zahnarzt","name":"x"}
	check(Beasts.kind_of(member.actor,w)==&"boss_zahnarzt","seltener Boss")
	w.gangs.areas[area].boss = {"name":"x"}
	check(Beasts.kind_of(member.actor,w)==&"boss","gewöhnlicher Boss")
	# Menü
	for id in [&"boss_zahnarzt",&"kranich",&"swat",&"psycho",&"agent_null",&"member",&"boss_frost",&"office_guard",&"military"]: Beasts.beat(id)
	Book._found["pistol"] = true; Book._found["cash_bundle"] = true; Book._found["heavy_pistol"] = true; Book._found["watch_diver"] = true
	var menu: Node = null
	for n in w.find_children("*","",true,false):
		if n.get_script() and n.get_script().resource_path=="res://field_menu.gd": menu = n
	Panel_.tab = "Gegner"
	menu.gear = p.gear; w._show_panel(menu); menu.show_encyclopedia(); await frames(3)
	var book: Node = menu.find_children("*","",true,false).filter(func(n): return n.get_script()==Panel_)[0]
	check(book._grid.get_child_count()==Beasts.people().size(),"Kachel für jeden Gegner")
	await shot("gegner")
	book._open_enemy(&"boss_zahnarzt"); await frames(3)
	check(menu.inspecting() and menu._inspect._title.text=="Dr. Karies","Ansehen öffnet den Steckbrief")
	var words: Array = menu._inspect._mods.find_children("*","Label",true,false).map(func(l): return l.text)
	check("???" in words and Catalog.item(&"heavy_pistol").name in words,"Unbekannte Beute heißt ???, bekannte nicht")
	await shot("boss")
	for k in 3:
		menu._inspect.show_entry(menu._inspect.index+1); await frames(2); await shot("naechster%d" % k)
	menu.stop_inspecting()
	print("failures: ",failures); quit(failures)
