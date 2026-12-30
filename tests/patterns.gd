extends SceneTree
## Muster und Aufkleber auf Waffen, Autos und Kleidung, alte Farbvarianten der Kleidung.
const Kit := preload("res://paint_kit.gd")
const Coat := preload("res://crew_coat.gd")
const Outfits := preload("res://outfit_catalog.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func covered(node: Node) -> int:
	return node.find_children("*","MeshInstance3D",true,false).filter(func(m): return m.material_overlay is ShaderMaterial and m.material_overlay.shader==Kit.COAT).size()
## Klickt auf die Mitte eines Teils, bis ein Treffer da ist.
func stick(view: Control, key: int) -> bool:
	var size: Vector2 = view.get_viewport_rect().size
	for ring in 30:
		for step in 24:
			var at := size*0.5+Vector2.from_angle(step*TAU/24.0)*ring*7.0
			var hit: Dictionary = view._aim(at)
			if not hit.is_empty() and hit.key==key: return view.stick(at)
	return false
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	preload("res://encyclopedia.gd").dry = true
	# Daten
	var dirty := {3:Color.RED,1003:[2,0.05,1.0,Color.BLUE],1004:[99,1,1,Color.RED],1005:["x",1,1,Color.RED],9000:[4,Vector3.ONE,Vector3.UP,0.05,0.0,-1],9001:[4,Vector3(INF,0,0),Vector3.UP,0.05,0.0,-1],9050:[1,Vector3.ONE,Vector3.UP,0.05,0.0,-1],"x":1,70:Color.RED}
	check(Kit.clean(dirty,64).keys()==[3,1003,9000],"Falsche Einträge fallen weg")
	check(Kit.plain({3:Color.RED,1003:[1,1.0,0.0,Color.RED]})=={3:Color.RED} and Kit.fancy({1003:1}) and not Kit.fancy({3:1}),"Farben ohne Muster")
	var doubles := {}
	for id in Outfits.ITEMS:
		var it: Dictionary = Outfits.ITEMS[id]
		if it.has("old"):
			if Outfits.STORE.has(id) or not Outfits.ITEMS.has(it.old) or Outfits.ITEMS[it.old].has("old"): check(false,"alt: %s" % id)
			doubles[it.old] = true
	check(doubles.size()>=10,"%d Grundstücke ersetzen ihre Farbvarianten" % doubles.size())
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; w.market.accounts[1] = {"money":9000,"xp":99999}
	var gear = p.gear; var view = w.paint_view
	# --- Waffe
	gear.inventory.slots.clear(); gear._weapons.clear(); gear._assigned = [&"",&""] as Array[StringName]
	gear.receive_stack(&"deagle",1,{"loaded":7,"parts":gear.Catalog.factory_parts(&"deagle")}); gear.equip_weapon(&"deagle"); await frames(80); await shot("0_deagle_hand")
	w.open_gun_paint(&"deagle"); await frames(4)
	check(view._layers.size()==3 and view._swatches.size()==Kit.PATTERNS.size(),"Farbe, Muster, Aufkleber")
	view._scopes.select(3); view.scope = 3; view.show_layer(1); view.choose_pattern(6); view.choose(Color("#f58a1f")); await frames(3)
	var first: int = view._keys[0]; check(view.job[Kit.PATTERN+first][0]==6 and view.job[Kit.PATTERN+first][3]==Color("#f58a1f"),"Tiger in Orange auf der ganzen Waffe")
	view._size.value = 0.6; await frames(2); check(float(view.job[Kit.PATTERN+first][1])>view._unit*1.5,"Größe geändert"); await shot("1_waffe_muster")
	view.show_layer(2); view.stamp = 2; var center := Vector2(view.get_viewport_rect().size)*0.5; var stuck := false
	for key in view._keys:
		if stick(view,key): stuck = true; break
	check(stuck and Kit.stickers(view.job).size()==1,"Totenkopf aufgeklebt"); view._print_size.value = 0.5; view._print_angle.value = 25.0; await frames(3); await shot("2_waffe_aufkleber")
	var wanted: Dictionary = view.job.duplicate(true); gear.paint_weapon(&"deagle",Kit.clean(wanted,512)); w._show_panel(null); await frames(10)
	check(covered(gear.rig)>4,"in der Hand zu sehen (%d Teile)" % covered(gear.rig)); await shot("3_waffe_hand")
	p.model.set_finish(gear.finish(&"deagle")); p.model._show_weapon(&"deagle",0); check(covered(p.model)>4,"auch an der Figur")
	var picture := Node3D.new(); root.add_child(picture); preload("res://weapon_models.gd").build_set(picture,&"gold_revolvers",{1002:[9,0.03,0.0,Color.RED]}); check(covered(picture)==2,"Paar: beide Revolver"); picture.free()
	# --- Auto
	p.teleport_on_foot(Vector3(3,1.05,14)); await frames(10); print("  ",w.population.fleet.cheat_spawn(1,"sportscar")); await frames(30)
	var car: Node3D = w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return str(c.get_meta("fleet_record","")).begins_with("Cheat"))[0]
	w._show_panel(view); view.open_car(car,100); await frames(4); view.scope = 2; view.show_layer(1); view.choose_pattern(8); view.choose(Color("#f0532d")); await frames(3); await shot("4_auto_flammen")
	view.show_layer(2); view.stamp = 8; check(stick(view,Kit.Zone.DOOR_LEFT) or stick(view,Kit.Zone.HOOD) or stick(view,Kit.Zone.SIDE_LEFT) or stick(view,Kit.Zone.DOOR_RIGHT),"Dreizehn aufs Auto"); await frames(3); await shot("5_auto_aufkleber")
	var job: Dictionary = view.job.duplicate(true); view.leave(); w._show_panel(null); check(covered(car)==0,"abgebrochen: wie vorher")
	car.set_paint_job(job); var state: Dictionary = w.population.fleet.car_state(car); check(covered(car)>3 and Kit.same(Kit.clean(state.paint_job,Kit.ZONES.size()),car.paint_job),"gespeichert und sichtbar (%d Teile)" % covered(car))
	car.condition.x = 0.0; car._update_damage_state(0.0); await frames(3); check(covered(car)==0,"Wrack ohne Muster")
	# --- Kleidung
	gear.outfit[&"shirt"] = &"burgundy_tee"; gear.outfit[&"shoes"] = &"gold_sneakers"; gear.inventory.add(&"camo_pants",1); gear._refresh(); await frames(5)
	check(gear.outfit[&"shirt"]==&"crew_tee" and gear.dyes[&"crew_tee"]=="842f48" and gear.outfit[&"shoes"]==&"white_sneakers" and gear.inventory.count(&"cargo_pants")==1,"alte Farbvarianten umgetauscht, Farbe behalten")
	for id in [&"navy_suit",&"dark_jeans",&"black_boots",&"black_cap",&"leather_gloves",&"black_balaclava",&"aviators",&"watch_rolax",&"patrol_vest"]:
		gear.outfit[Outfits.item(id).slot] = id
	gear._outfit_changed(); await frames(5)
	for id in [&"navy_suit",&"dark_jeans",&"black_boots",&"black_cap",&"leather_gloves",&"black_balaclava",&"aviators",&"watch_rolax",&"patrol_vest"]:
		w.open_cloth_paint(id); await frames(3); view.scope = 1
		view.show_layer(1); view.choose_pattern([1,4,5,3,11,7,12,2,10][[&"navy_suit",&"dark_jeans",&"black_boots",&"black_cap",&"leather_gloves",&"black_balaclava",&"aviators",&"watch_rolax",&"patrol_vest"].find(id)]); view.choose(Color("#f0c23a")); await frames(2)
		check(view._keys.size()>0 and covered(view._figure)>0,"%s: %d Teile, Muster auf %d Flächen" % [id,view._keys.size(),covered(view._figure)]); await shot("6_%s" % id)
		if id==&"navy_suit":
			view.show_layer(0); view.scope = 0; view.select(1); view.choose(Color("#2f9e44")); view.show_layer(2); view.stamp = 5; check(stick(view,0),"Smiley auf der Brust"); await frames(3); await shot("7_anzug")
			var suit: Dictionary = view.job.duplicate(true); view._finish(); gear.style(id,"",Kit.clean(suit,64)); await frames(5)
			check(covered(p.model)>4 and gear.rig._forearms[0].material_overlay!=null,"am Spieler, auch am Ärmel der Ich-Ansicht")
	w._show_panel(null)
	var sent := Coat.clean(gear.dyes); check(sent.has(&"navy_suit+") and Kit.same(sent[&"navy_suit+"],gear.dyes[&"navy_suit+"]),"übers Netz unverändert")
	# Einfarbig: gespeichert wird genau, was die Vorschau zeigt, nicht eine Grundfarbe mit abgeleiteten Tönen
	w.open_cloth_paint(&"dark_jeans"); await frames(3); view.reset_all(); view.scope = 1; view.show_layer(0); view.choose(Color("#7d1118")); var got := []
	var taken := func(id, base, rest): got.assign([id,base,rest])
	view.styled.connect(taken,CONNECT_ONE_SHOT); view._finish(); check(got[0]==&"dark_jeans" and got[1]=="" and got[2].size()==3 and got[2].values().all(func(tint): return tint==Color("#7d1118")),"einfarbig: jedes Teil hat die Farbe %s" % [got])
	gear.style(&"navy_suit","",{}); gear.paint_weapon(&"deagle",{}); p.model.set_finish({}); p.model._show_weapon(&"deagle",0); await frames(3); check(covered(p.model)==0 and gear.rig._forearms[0].material_overlay==null,"zurückgesetzt: nichts bleibt")
	var before: int = w.market.account(1).money; print("failures: %d" % failures); quit(failures)
