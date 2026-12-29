extends SceneTree
## Kleidungsladen als eigenes Haus, Anprobe, Kauf, Färben, Uhren und ihre Fundorte.
const Outfits := preload("res://outfit_catalog.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Property := preload("res://property_profile.gd")
const Panel_ := preload("res://clothing_shop_panel.gd")
const Crew := preload("res://crew_model.gd")
var failures := 0
var w: Node
var p: CharacterBody3D
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, limit := 900) -> bool:
	for i in limit:
		if test.call(): return true
		await physics_frame
	return false
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not "shots" in OS.get_cmdline_user_args(): return
	var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.global_position = from; cam.look_at(at); cam.make_current()
		for i in 60: await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p.camera.make_current()
func _initialize() -> void: run.call_deferred()
func run() -> void:
	for id in Outfits.ITEMS:
		var set := {}
		for slot in Outfits.SLOTS: set[slot] = &""
		set[Outfits.item(id).slot] = id
		if Outfits.decode(Outfits.encode(set))!=set: check(false,"Übertragung %s" % id)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	RenderingServer.render_loop_enabled = not "shots" in OS.get_cmdline_user_args()
	w._start_solo("Mode"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	await frames(60)
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	p = w.players.get_node("1"); p.godmode = true
	var store: Node3D = w.market.clothing_store
	check(store!=null,"Kleidungsladen steht in der Stadt")
	if store==null: quit(1); return
	print("Laden bei ",store.global_position)
	check(w.map.landmarks.has("clothing") if w.get("map") else true,"auf der Karte")
	var counter: Node3D = w.market.clothing_shop
	p.teleport_on_foot(counter.to_global(Vector3(0,1.0,1.4)))
	p._view_yaw = counter.global_rotation.y; p.rotation.y = p._view_yaw
	check(await until(func(): return w.security._staff.keys().any(func(id): return "clothing" in id)),"Schneider steht hinter dem Tresen")
	await frames(30)
	var tailor: Node = w.market._tailor()
	check(is_instance_valid(tailor) and str(tailor.profile.get("merchant","")) in ["seidenstich","zwirn"],"eigene Figur")
	check(w.field_site.interaction_at(p)==&"clothing_shop" if w.field_site.has_method("interaction_at") else true,"Tresen ansprechbar")
	await shot("aussen",store.to_global(Vector3(5,5,22)),store.to_global(Vector3(0,2,0)))
	await shot("innen",store.to_global(Vector3(0.6,2.3,5.6)),store.to_global(Vector3(0,1.1,-4)))
	await shot("puppen",store.to_global(Vector3(-1.5,1.8,0.3)),store.to_global(Vector3(-5.0,1.0,4.6)))
	await shot("schuhe",store.to_global(Vector3(2.6,1.9,0.0)),store.to_global(Vector3(7.4,1.2,-1.5)))
	# Kaufen
	w.market.accounts[1] = {"money":90000,"xp":0}
	w.open_clothing(); await frames(3)
	check(w.field_menu.visible and w.field_menu.boutique,"Ladenmenü offen")
	var before: int = w.market.account(1).money
	w.market.buy_clothing(&"leather_jacket",true); await frames(3)
	check(p.gear.outfit[&"shirt"]==&"leather_jacket" and w.market.account(1).money==before-420,"gekauft und gleich angezogen")
	w.market.buy_clothing(&"white_sneakers"); await frames(3)
	check(p.gear.inventory.count(&"white_sneakers")==1,"nur gekauft liegt im Inventar")
	for id in [&"dark_jeans",&"cowboy_hat",&"aviators"]: w.market.buy_clothing(id,true)
	await frames(3)
	check(p.gear.outfit[&"pants"]==&"dark_jeans" and p.model._pants_material.albedo_color.is_equal_approx(Color("#232c3b")),"Hose sitzt")
	before = w.market.account(1).money
	w.market.buy_clothing(&"county_blazer"); await frames(3)
	check(w.market.account(1).money==before,"Verdientes bleibt gesperrt")
	var panel: Node = w.field_menu.find_children("*","HBoxContainer",true,false).filter(func(n): return n.get_script()==Panel_)[0]
	await shot("menue")
	panel.chosen = &"gold_suit"; panel._show(); await shot("anprobe")
	Panel_.tab = "Gestalten"; Panel_.chosen = &"leather_jacket"; w.field_menu._populate(); await frames(2)
	await shot("faerben")
	w.market.style_clothing(&"leather_jacket","d02027",{}); await frames(3)
	check(p.gear.dyes.get(&"leather_jacket")=="d02027" and p.model._shirt_material.albedo_color.is_equal_approx(Color("#d02027")),"Jacke rot gefärbt")
	check(w.market.account(1).money==before-25,"Färben kostet 25")
	w._show_panel(null)
	# Uhr
	p.gear.receive_stack(&"watch_rolax",1,{}); p.gear.wear(&"watch_rolax")
	check(is_instance_valid(p.model._watch_root) and is_instance_valid(p.gear.rig._wrist_watch),"Uhr am Handgelenk, auch in der Ich-Ansicht")
	p.gear.dye(&"watch_rolax","2563d9")
	await frames(20); await shot("ich")
	var saved: Dictionary = p.gear.dyes.duplicate()
	check(saved.size()==2,"Farben gemerkt")
	check(Catalog.item(&"watch_rolax").value==6500 and w.market.loot_value(&"watch_rolax")==6500,"Uhr lässt sich teuer verkaufen")
	# Fundorte
	var found := {}
	var hits := 0
	for kind in ["house","villa","jeweler","bank"]:
		for i in 1500:
			for fixture in ["closet","safe"]:
				var id := Property.reward(fixture,i,kind)
				if Outfits.item(id).get("slot",&"")==&"watch": found[id] = int(found.get(id,0))+1; hits += 1
	print("Uhren: ",hits," von 12000 ",found)
	check(hits>800 and hits<2600 and found.size()>=10 and int(found.get(&"watch_iced",0))<int(found.get(&"watch_omegon",0)),"alle Arten zu finden, teure seltener")
	# Aufstellung
	if "shots" in OS.get_cmdline_user_args():
		var base := store.to_global(Vector3(0,0,24))
		var looks := [{&"shirt":&"track_jacket",&"pants":&"track_pants",&"shoes":&"red_sneakers",&"headwear":&"bucket_hat",&"eyewear":&"round_glasses",&"watch":&"watch_swotch"},
			{&"shirt":&"gold_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"headwear":&"crown",&"eyewear":&"heart_glasses",&"watch":&"watch_iced"},
			{&"shirt":&"denim_jacket",&"pants":&"camo_pants",&"shoes":&"black_boots",&"headwear":&"red_cap",&"mask":&"skull_mask",&"watch":&"watch_diver"},
			{&"shirt":&"grey_hoodie",&"pants":&"light_jeans",&"shoes":&"gold_sneakers",&"headwear":&"beanie",&"watch":&"watch_hublo"},
			{&"shirt":&"flannel_shirt",&"pants":&"cargo_pants",&"shoes":&"work_boots",&"headwear":&"fedora",&"eyewear":&"aviators",&"watch":&"watch_rolax_gold"}]
		for i in looks.size():
			var body := Crew.new(); w.add_child(body); body.build(Color.GRAY,false,"",{})
			body.global_position = base+store.global_basis.x*(i-2)*0.9+Vector3.UP*0.95
			body.rotation.y = store.global_rotation.y+PI
			body.set_outfit(looks[i]); body.set_mask_amount(1.0) if looks[i].has(&"mask") and body.has_method("set_mask_amount") else null
		await shot("uhr",base+store.global_basis.x*2.9+store.global_basis.z*0.6+Vector3.UP*1.2,base+store.global_basis.x*1.8+Vector3.UP*0.85)
		await shot("aufstellung",base+store.global_basis.z*3.4+Vector3.UP*1.3,base+Vector3.UP*0.95)
	print("failures: ",failures)
	quit(failures)
