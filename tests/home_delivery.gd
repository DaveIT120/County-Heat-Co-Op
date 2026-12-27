extends SceneTree
## Möbel: Einkaufswagen, Lieferwagen, Paketstapel, Baulager und Baumodus. Mit -- shots: Bilder.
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
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func jump(to: float) -> void:
	w.clock.sync_clock(w.clock.minutes,to)
	await frames(20)
## Blick so drehen, dass der Baumodus auf diesen Punkt zielt.
func aim(at: Vector3) -> void:
	var way: Vector3 = (at-p.camera.global_position).normalized()
	p._view_yaw = atan2(-way.x,-way.z)
	p.camera.rotation.x = asin(way.y)
	p._sync_cameras()
	await frames(4)
	await process_frame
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
	var f: Node3D = w.furniture
	var market: Node3D = w.market
	market.accounts[1] = {"money":3000,"xp":0}
	var key := ""
	for name_of in w.city.estate_listings:
		var house: Node3D = w.city.get_node(NodePath(name_of))
		if house.get_meta("kind","") in ["house","villa"] and not house.has_meta("stash_tier"): key = name_of; break
	var site: Node3D = w.city.get_node(NodePath(key))
	w._receive_property_owners({key:{"id":"probe","name":"Test","color":Color.RED}})
	f.order(key,{"chair":3,"table":1,"nonsense":4,"sofa":-2})
	check(f.orders_of(key).size()==1 and market.account(1).money==3000-3*45-75,"Einkaufswagen: vier Teile in einer Bestellung")
	f.order(key,{"stool":4})
	check(f.orders_of(key).size()==2 and f.parcels_of(key).size()==8,"Zweite Bestellung gleich hinterher")
	var first: Dictionary = f.orders_of(key)[0]
	var second: Dictionary = f.orders_of(key)[1]
	check(second.at>=first.done,"Der zweite Wagen kommt erst, wenn der erste weg ist")
	f.order(key,{"sofa":40})
	check(f.orders_of(key).size()==2,"Ohne Geld keine Lieferung")
	var door: Node3D = site.front_door
	p.teleport_on_foot(door.to_global(Vector3(-3.5,1.0,5.0)))
	await frames(60)
	p.model.hide()
	await jump(first.at-1.0)
	var run: Node3D = null
	for child in f.get_children():
		if child.get("order") is Dictionary: run = child
	check(run!=null and run._van.visible and not run._man.visible,"Lieferwagen fährt vor")
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 60
	var look := func(from: Vector3, to: Vector3) -> void:
		cam.look_at_from_position(from,to); cam.make_current(); w.get_node("Interface").hide(); p.hud.hide(); p.gear.rig._surface.hide()
	await jump(first.at+2.6)
	look.call(door.to_global(Vector3(-5.5,3.6,3.0)),run._man.global_position)
	await shot("bote")
	check(run._man.visible and f.parcels_of(key).filter(func(q): return q.at<=w.clock.seconds()).is_empty(),"Bote geht mit Paketen zur Tür")
	await jump(first.at+1.2+9.0*0.5)
	check(f._objects.keys().filter(func(n): return "/parcel" in n).size()==2,"Erste Pakete liegen da")
	await jump(second.done+1.0)
	var boxes: Array = f._objects.keys().filter(func(n): return "/parcel" in n).map(func(n): return door.to_local(f._objects[n].global_position))
	check(boxes.size()==8,"Alle acht Pakete liegen vor der Tür")
	var stacks := {}
	for at: Vector3 in boxes: stacks[snappedf(at.x,0.01)] = stacks.get(snappedf(at.x,0.01),0)+1
	check(stacks.size()==3 and stacks.values().max()==3,"Drei übereinander, dann daneben")
	look.call(door.to_global(Vector3(3.6,2.3,4.6)),door.to_global(Vector3(1.6,0.4,1.2)))
	await shot("pakete")
	p.camera.make_current(); w.get_node("Interface").show(); p.hud.show(); p.gear.rig._surface.show()
	p.teleport_on_foot(door.to_global(Vector3(2.0,1.0,2.8)))
	await frames(10)
	for i in 9: f.begin(key); await frames(2)
	check(f.stock_of(key)=={"stool":4,"table":1,"chair":3} or f.stock_of(key).size()==3 and f.stock_of(key).stool==4,"Aufgehoben, alles im Baulager")
	check(f.parcels_of(key).is_empty(),"Vor der Tür ist aufgeräumt")
	await frames(30)
	check(f.orders_of(key).size()<=2 and f._objects.keys().filter(func(n): return "/parcel" in n).is_empty(),"Pakete sind weg")
	# Ware aus den Läden
	market.accounts[1] = {"money":3000,"xp":0}
	f.order(key,{"ware:white_sneakers":1,"ware:heavy_mg":1,"ware:county_blazer":1,"ware:"+str(preload("res://weapon_catalog.gd").AMMO.keys()[0]):1})
	check(f.parcels_of(key).size()==2,"Laden-Ware bestellt, Gesperrtes nicht (%d Pakete)" % f.parcels_of(key).size())
	await jump(f.orders_of(key)[-1].done+1.0)
	for i in 2: f.begin(key); await frames(3)
	check(p.gear.inventory.count(&"white_sneakers")==1 and not f.stock_of(key).has("ware:white_sneakers") and f.parcels_of(key).is_empty(),"Ware landet im Inventar")
	w._show_panel(w.phone); w.phone._department = "Kleidung"; w.phone._show_store(); await frames(20); await shot("kleidung")
	w.phone._department = "Möbel"; w._show_panel(null)
	# Handy
	w._show_panel(w.phone); w.phone._show_store()
	w.phone._change_cart("chair",1); w.phone._change_cart("chair",1); w.phone._change_cart("lamp" if f.STOCK.has("lamp") else "stool",1)
	check("3 Teile" in w.phone._purchase.text,"Handy zeigt den Einkaufswagen (%s)" % w.phone._purchase.text)
	await frames(20); await shot("handy")
	w._show_panel(null)
	# Baulager und Baumodus (Aufbau-Minispiel: tests/home_use.gd)
	w.property_owners[key].skill = {"table":2,"stool":2,"chair":2}
	var room := site.to_global(Vector3(0,1.1,0))
	var spot := Vector3.INF
	for x in range(-3,4):
		for z in range(-3,4):
			var at: Vector3 = site.to_global(Vector3(x*0.9,0.10,z*0.9))
			if spot==Vector3.INF and f._clear(p,key,"sofa",at,0.0) and f._clear(p,key,"sofa",at+site.global_basis.z*1.6,0.0): spot = at
	check(spot.is_finite(),"Freier Platz im Haus")
	p.teleport_on_foot(spot+site.global_basis.z*1.6+Vector3.UP*0.95)
	await frames(30)
	w.field_menu.open(p.gear,false); w.field_menu.show_building(); w._show_panel(w.field_menu)
	await frames(10)
	var panel: Node = w.field_menu._content.get_child(0)
	check(panel.inside and panel._stand!=null,"Baulager mit großer Ansicht")
	await shot("lager")
	panel.started.call("table")
	await frames(3)
	check(f.placing() and not w.field_menu.visible,"Baumodus läuft")
	await aim(spot)
	check(f._build_mode.ok,"Tisch passt hin")
	f.rotate_ghost(1)
	var yaw: float = f._build_mode.yaw
	await aim(spot)
	await shot("bauen")
	f.place()
	await frames(30)
	var owner: Dictionary = w.property_owners[key]
	check(owner.furniture.size()==1 and is_equal_approx(owner.furniture[0].yaw,yaw) and not owner.stock.has("table"),"Tisch steht gedreht")
	check(f._build_mode.item!="table","Weiter mit dem nächsten Möbel")
	# Stapeln: Hocker auf den Tisch
	while f._build_mode.item!="stool": f._next_item()
	await aim(spot+Vector3.UP*0.78)
	check(f._build_mode.ok and absf(f._build_mode.at.y-spot.y-0.78)<0.06,"Oben auf dem Tisch ist Platz")
	f.place(); await frames(30)
	check(owner.furniture.size()==2 and owner.furniture[1].at.y>spot.y+0.6,"Hocker steht auf dem Tisch")
	await aim(spot+Vector3.UP*0.40)
	await shot("gestapelt")
	check(not f._install(1,key,"stool",site.to_global(Vector3(40,0.1,0)),0.0) and owner.furniture.size()==2,"Außerhalb vom Haus geht nichts")
	f._build_mode.target = owner.furniture[0].id
	f.pack(); await frames(10)
	check(owner.furniture.is_empty() and owner.stock.table==1 and owner.stock.stool==4,"Einpacken nimmt mit, was oben steht")
	var esc := InputEventMouseButton.new(); esc.button_index = MOUSE_BUTTON_RIGHT; esc.pressed = true
	check(f.handle(esc) and not f.placing(),"Rechtsklick beendet den Baumodus")
	# Alter Spielstand
	owner.delivery = "sofa"; owner.delivery_at = 0.0
	owner.furniture = [{"item":"chair","at":spot,"built":0.0}]
	await frames(30)
	check(not owner.has("delivery") and owner.parcels.size()==1 and owner.furniture[0].has("id"),"Alte Spielstände werden übernommen")
	print("failures ",failures)
	quit(failures)
