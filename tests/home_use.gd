extends SceneTree
## Möbel aufbauen (Minispiel), lagern, ablegen, Waffen ausstellen, Fernseher, Herd. Mit -- shots: Bilder.
const Game := preload("res://assembly_game.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var f: Node3D
var use: Node3D
var key := ""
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
func aim(at: Vector3) -> void:
	var way: Vector3 = (at-p.camera.global_position).normalized()
	p._view_yaw = atan2(-way.x,-way.z)
	p.camera.rotation.x = asin(way.y)
	p._sync_cameras()
	await frames(14)
func put_down(item: String, at: Vector3, yaw := 0.0, raw := false) -> Dictionary:
	var entry := {"item":item,"at":at,"yaw":yaw,"built":-9.0,"id":randi()}
	if raw: entry.raw = true
	var owner: Dictionary = w.property_owners[key]
	var list: Array = owner.get("furniture",[]); list.append(entry); owner.furniture = list
	f._sync(); f._stream_objects(); use.refresh()
	return entry
func clear() -> void:
	w.property_owners[key].furniture = []; f._sync(); f._stream_objects(); use.refresh()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	p.appearance["id"] = "probe"
	f = w.furniture; use = w.home_use
	for name_of in w.city.estate_listings:
		var house: Node3D = w.city.get_node(NodePath(name_of))
		if house.get_meta("kind","") in ["house","villa"] and not house.has_meta("stash_tier"): key = name_of; break
	var site: Node3D = w.city.get_node(NodePath(key))
	w._receive_property_owners({key:{"id":"probe","name":"Test","color":Color.RED}})
	p.teleport_on_foot(site.front_door.to_global(Vector3(0,1,3))); await frames(60)
	var spot := Vector3.INF
	for x in range(-4,5):
		for z in range(-4,5):
			var at: Vector3 = site.to_global(Vector3(x*0.8,0.10,z*0.8))
			if spot==Vector3.INF and f._clear(p,key,"sofa",at,0.0) and f._clear(p,key,"sofa",at-site.global_basis.z*1.5,0.0) and f._clear(p,key,"sofa",at-site.global_basis.z*0.8,0.0): spot = at
	check(spot.is_finite(),"Platz gefunden")
	var stand: Vector3 = spot-site.global_basis.z*1.45+Vector3.UP*0.95
	p.teleport_on_foot(stand); await frames(20)
	# Jedes Möbel lässt sich aufbauen
	var stuck := []
	for item in f.STOCK:
		if not Game.needs(item): continue
		var game := Game.new(); root.add_child(game); game.setup(f,item); game.open(w)
		var guard := 0
		while not game.done and guard<40: game.skip_step(); guard += 1
		if not game.done or game._pieces.is_empty() or game._pieces.size()>7 or not Game.technical(item) and game._pieces.size()>5: stuck.append(item)
		game.free()
	check(stuck.is_empty(),"Aufbau klappt bei allen Möbeln %s" % [stuck])
	# Karton -> Minispiel -> fertig
	w.property_owners[key].stock = {"chair":1}
	f._install(1,key,"chair",spot,0.0); await frames(20)
	var entry: Dictionary = w.property_owners[key].furniture[0]
	check(entry.get("raw",false),"neuer Stuhl liegt als Bausatz da")
	await aim(spot+Vector3.UP*0.3)
	check(use._aim.get("act")=="build","Aufbauen wird angeboten (%s)" % use._aim.get("text","-"))
	await shot("bausatz")
	use.use(p); await frames(3)
	check(is_instance_valid(use._game) and not p.input_enabled,"Minispiel offen")
	await frames(20); await shot("spiel_stuhl")
	# Ein Teil richtig mit der Maus einsetzen
	var game: Control = use._game
	var goal: Vector2 = game._spot(game._pieces[0].home)
	game._hold = true; game._grab = goal+Vector2(3,2); game._try_seat()
	check(game._at==1 or game._phase=="bolt","Teil rastet am Umriss ein")
	if game._phase=="place": game.skip_step()
	await frames(4); await shot("spiel_schraube")
	while not game.done: game.skip_step()
	await create_timer(1.3).timeout; await frames(4)
	check(not w.property_owners[key].furniture[0].has("raw") and p.input_enabled,"Stuhl steht")
	f._pack(1,key,entry.id); w.property_owners[key].stock = {"chair":1}; f._stream_objects(); await frames(5)
	f._install(1,key,"chair",spot,0.0)
	check(not w.property_owners[key].furniture[0].has("raw"),"eingepackt und wieder aufgestellt: kein neuer Aufbau")
	clear()
	if shots:
		for item in ["shower","washing_machine"]:
			var show := Game.new(); root.add_child(show); show.setup(f,item); show.open(w); show.position = Vector2(100,20)
			await frames(10); await shot("spiel_"+item)
			while not show._phase in ["Wasser","Strom","end"]: show.skip_step()
			show._grab = Vector2(380,200); show._link = 0; await frames(4); await shot(item+"_anschluss")
			if item=="shower": show._start_leaks(); await create_timer(2.0).timeout; await shot("leck")
			else: show._linked["Wasser"] = true; show._connect_up(); await frames(3); await shot("strom")
			show.free()
	# Schrank
	var chest := put_down("dresser",spot); await frames(20)
	p.gear.receive_stack(&"white_tee",1,{}); p.gear.receive_stack(&"watch_rolax",1,{})
	await aim(spot+Vector3.UP*0.6)
	check(use._aim.get("act")=="store","Kommode öffnen")
	use.use(p); await frames(4)
	check(w.field_menu.visible and w.field_menu._title.text=="Kommode","Lagermenü")
	w.field_menu.trunk.deposit(p.gear,p.gear.inventory.slots.size()-1); await frames(4)
	check(p.gear.inventory.count(&"watch_rolax")==0 and chest.get("slots",[]).size()==1,"Uhr liegt in der Kommode und im Spielstand")
	await shot("lager")
	f._pack(1,key,chest.id)
	check(w.property_owners[key].furniture.size()==1,"voll lässt sie sich nicht einpacken")
	w.field_menu.trunk.unload(chest.slots[0].cell,w.field_menu.trunk.revision); await frames(4)
	check(p.gear.inventory.count(&"watch_rolax")==1 and chest.slots.is_empty(),"wieder herausgenommen")
	w._show_panel(null); clear()
	# Waffenständer
	var rack := put_down("weapon_rack",spot); await frames(20)
	var guns := [&"heavy_mg",&"pistol",&"kranich_revolvers" if preload("res://weapon_catalog.gd").WEAPONS.has(&"kranich_revolvers") else preload("res://weapon_catalog.gd").COLLECTORS.keys()[0],preload("res://weapon_catalog.gd").WEAPONS.keys().filter(func(g): return g not in [&"heavy_mg",&"pistol"])[2]]
	for gun in guns:
		if not preload("res://weapon_catalog.gd").WEAPONS.has(gun): continue
		p.gear.receive_stack(gun,1,{}); p.gear.equip(gun) if p.gear.has_method("equip") else null
		p.gear.weapon_id = gun; p.gear.equipped = true
		await aim(spot+Vector3.UP*1.0)
		if use._aim.get("act")!="put": print("  ",gun," ",use._aim)
		use.use(p); await frames(20)
	check(rack.get("goods",[]).size()==4,"%d Waffen ausgestellt" % rack.get("goods",[]).size())
	p.gear.equipped = false
	await aim(spot+Vector3.UP*1.05); await shot("staender")
	var before: int = rack.goods.size()
	check(use._aim.get("act")=="take","Waffe wieder nehmen (%s)" % use._aim.get("text","-"))
	use.use(p); await frames(10)
	check(rack.goods.size()==before-1,"genommen")
	clear()
	# Tisch
	var table := put_down("table",spot); await frames(20)
	for item in [&"watch_iced",&"cash_bundle",&"crown"]:
		p.gear.receive_stack(item,1,{}); p.gear.equipped = false; p.gear._set_carried_item(item)
		await aim(spot+Vector3((table.get("goods",[]).size()-1)*0.32,0.78,0))
		use.use(p); await frames(12)
	check(table.get("goods",[]).size()==3,"drei Sachen auf dem Tisch")
	await aim(spot+Vector3.UP*0.78); await shot("tisch")
	clear()
	# Fernseher und Herd
	var tv := put_down("tv",spot); await frames(20)
	await aim(spot+Vector3.UP*0.35); use.use(p); await frames(4)
	check(w._active_panel==w.tv_panel,"Fernbedienung geht auf"); w.tv_panel._order("normal"); w._show_panel(null); await frames(24)
	check(tv.get("on",false) and use.get_tree().get_nodes_in_group("home_furniture").any(func(n): return n.has_node("Screen")),"Fernseher läuft")
	await shot("tv"); clear()
	put_down("oven",spot); await frames(20)
	p.godmode = false; p.health = 40; p.hud.health = 40
	await aim(spot+Vector3.UP*0.5); use.use(p); await frames(8); await create_timer(7.5).timeout; await frames(10)
	check(p.health>=80,"Kochen heilt (%d)" % p.health)
	print("failures ",failures)
	quit(failures)
