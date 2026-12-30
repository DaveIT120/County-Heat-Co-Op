extends SceneTree
## Zielfernrohr beim Lehnen, Kartensymbole, Motorradanzeige, Rundkurse, Außenansicht am Autofenster, seltene Gäste, Sprachchat und Tod, Kleidung färben.
const Coat := preload("res://crew_coat.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Kit := preload("res://paint_kit.gd")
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
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func worn(model: Node3D, slot: StringName) -> Array:
	var r := []
	for part in Coat.parts(model,slot):
		var o: ShaderMaterial = part.node.material_overlay
		r.append([part.places,part.node.material_override.albedo_color if part.node.material_override is StandardMaterial3D else Color.BLACK,o.get_shader_parameter("coat") if o else null,o.get_shader_parameter("look") if o else null])
	return r
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(7); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF
	# Kartensymbole
	var Pins: Script = load("res://county_map_pin.gd"); var Map: Script = load("res://county_map.gd")
	check(Map.POIS.keys().all(func(kind): return Pins.SHAPES.has(kind)),"Jedes Gebäude der Legende hat ein Symbol")
	# Zielfernrohr
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	p.teleport_on_foot(w.population._ground(f.point)+Vector3.UP*0.95); await frames(20)
	p.gear.inventory.add(&"light_carbine",1); var kit: Dictionary = p.gear.Catalog.factory_parts(&"light_carbine"); kit[&"sight"] = p.gear.Catalog.SNIPER_OPTICS[0]
	p.gear._weapons[&"light_carbine"] = {"loaded":7,"parts":kit}; p.gear.equip_weapon(&"light_carbine"); await frames(60)
	Input.action_press(&"aim_weapon"); await frames(50); await shot("9scope0")
	var upright: float = p.camera.rotation.z
	Input.action_press(&"lean_right"); await frames(40); await shot("9scope1")
	var cant: float = p.gear.rig._lens_material.get_shader_parameter("cant")
	print("   tilt ",p.tilt," scoped ",p.gear.rig.scoped," cam ",p.camera.rotation," aim ",p.gear.wants_aim()," ads ",p.gear.rig._ads_weight)
	check(p.gear.rig.scoped>0.9 and absf(upright)<0.01 and p.camera.rotation.z< -0.2 and cant< -0.3,"Bild und Fadenkreuz kippen beim Lehnen (%.2f, %.2f)" % [p.camera.rotation.z,cant])
	Input.action_release(&"lean_right"); Input.action_release(&"aim_weapon"); await frames(60)
	check(absf(p.camera.rotation.z)<0.01,"danach wieder gerade")
	# Kleidung: Vorschau = Figur
	w.paint_view.styled.disconnect(w.paint_view.styled.get_connections()[0].callable)
	w.paint_view.styled.connect(func(id,base,job): p.gear.style(id,base,Kit.clean(job,64)))
	var own: Dictionary = p.gear.outfit.duplicate(); var bad := []
	for id: StringName in [&"light_vest",&"heavy_vest",&"black_balaclava",&"red_bandana",&"heist_pig",&"heist_harlequin",&"leather_jacket",&"rag_jeans",&"cowboy_hat"]:
		var slot: StringName = Outfits.ITEMS[id].slot
		for mode in 3:
			for key in p.gear.outfit: p.gear.outfit[key] = &""
			p.gear.dyes = {}; p.gear.outfit[slot] = id; p.gear._outfit_changed(); p.model.set_masked(slot==&"mask")
			var v: Control = w.paint_view; v.open_cloth(id,p,0); v.layer = 0; v.scope = 0 if mode==1 else 1; v.select(v._keys[mini(1,v._keys.size()-1)]); v.choose(Color("#101214"))
			if mode==2: v.layer = 1; v.choose_pattern(3)
			v._recolor(); var want := worn(v._figure,slot); v._finish()
			if want.is_empty() or want!=worn(p.model,slot): bad.append([id,mode])
			v._clear()
	check(bad.is_empty(),"Farben und Muster an der Figur wie in der Vorschau %s" % str(bad))
	check(Coat.clean(p.gear.dyes)==p.gear.dyes,"kommen so auch durch Netz und Spielstand")
	p.gear.dyes = {}; p.gear.outfit = own; p.gear._outfit_changed(); p.model.set_masked(false)
	w.market.accounts[1] = {"money":5000,"xp":0}; p.gear.style(&"light_vest","101214",{0:Color.RED}); load("res://clothing_shop_panel.gd").tab = "Gestalten"; p.gear.receive_stack(&"light_vest",1,{}); w.open_clothing(); load("res://clothing_shop_panel.gd").tab = "Gestalten"; load("res://clothing_shop_panel.gd").chosen = &"light_vest"; w.field_menu._populate(); await frames(3)
	print("   Knöpfe ",w.field_menu.find_children("*","Button",true,false).map(func(b): return b.text))
	check(not w.field_menu.find_children("*","Button",true,false).any(func(b): return "ab Werk" in b.text) and w.field_menu.find_children("*","Button",true,false).any(func(b): return "Gestalten · $" in b.text),"Knopf „Wie ab Werk“ ist weg"); w._show_panel(null); p.gear.dyes = {}
	# Seltene Gäste
	var v2: Node3D = w.villains; v2.rare = {}; var days := []
	var day0: float = w.clock.minutes; var last: float = day0
	for step in 24*200:
		w.clock.minutes = day0+step*60.0
		if v2.rare_due(&"schattenklinge"): days.append((w.clock.minutes-last)/1440.0); last = w.clock.minutes; v2.rare_came(&"schattenklinge")
	w.clock.minutes = day0; print("   Abstände in Tagen ",days)
	check(days.size()>=11 and days.size()<=17 and days.slice(1).all(func(d): return d>11.0),"Schattenklinge kommt etwa alle zwei Wochen (%d mal in 200 Tagen)" % days.size())
	var keep: Dictionary = v2.rare.duplicate(); v2.rare = {}; v2.import_rare(keep); check(v2.rare==keep,"Termin übersteht den Spielstand")
	# Sprachchat
	var voice: Node = w.voice; p.health = 100; check(not voice.silenced(1),"lebend: man hört ihn")
	p.health = 0; var mode_was: int = voice.settings.mode; voice.settings.mode = voice.TALK_OPEN; var tone := PackedFloat32Array(); tone.resize(640); tone.fill(0.3); voice.feed(tone,1.0)
	check(voice.silenced(1) and not voice.talking,"tot: sofort still"); p.health = 100; voice.feed(tone,1.1); check(voice.talking,"wieder da: man hört ihn wieder"); voice.settings.mode = mode_was
	# Motorrad
	var bike: Node3D = null
	bike = load("res://field_bike.gd").new(); bike.name = "TestBike"; w.add_child(bike); bike.global_position = w.population._ground(f.point)+Vector3.UP*0.5; await frames(10)
	check(bike!=null,"Motorrad gefunden")
	p.teleport_on_foot(bike.door_position()+Vector3.UP*0.3); await frames(10); bike.take_driver_seat(1); await frames(80); bike.condition = Vector4(55,20,90,100); await frames(20)
	for i in 3: await process_frame
	check(p.hud._car_status.visible and p.hud._car_status.car==bike,"Motorrad wird gezeichnet"); await shot("9motorrad")
	bike._set_driver(0); await frames(80)
	# Aus dem Wagen, Außenansicht
	var car: Node3D = w.field_site.car; var spot: Vector3 = w.field_site.RANGE_CENTER.x*Vector3.RIGHT+w.field_site.RANGE_CENTER.y*Vector3.BACK; var g: Dictionary = w.ordnance._ray(spot+Vector3.UP*30,spot+Vector3.DOWN*30); spot.y = g.position.y
	w.traffic_stops._place_car(w.get_path_to(car),Transform3D(Basis.IDENTITY,spot+Vector3.UP*0.3)); p.teleport_on_foot(car.door_position()+Vector3.UP*0.3); await frames(10); car.take_driver_seat(1); await frames(100)
	p.gear.receive_stack(&"pistol",1,{}); p._set_third_person(true); await frames(20); Input.action_press(&"aim_weapon"); await frames(40)
	check(p.third_person and p.lean>0.99 and p.gear.wants_aim() and p.model.visible,"lehnt sich in der Außenansicht hinaus")
	var hits := []
	for yaw: float in [0.0,0.6,1.5,-0.7,2.6]:
		p._car_look_yaw = yaw; p._look(Vector2.ZERO); p._seat_pitch = -0.02; await frames(25); await shot("9drau_%d" % roundi(yaw*10))
		var seen: Vector3 = -p.third_person_camera.global_basis.z; var before: int = p.gear.loaded; w.field_site._last_shot.clear()
		var got := []; var grab := func(from: Vector3, way: Vector3, _id): got.append([from,way])
		var press := InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true
		p.godmode = false; p.gear.lean_input(press,true); await frames(12); p.godmode = true; print('   ',yaw,' ',before,' ',p.gear.loaded,' ',p.gear.rig.action,' ',p.gear._message,' ',p.gear._fire_delay,' ',p.gear._third_shot_queued,' ',p.lean,' ',p.gear.equipped,p.input_enabled); hits.append([yaw,before-p.gear.loaded,snappedf(angle_difference(atan2(-seen.x,-seen.z),p._view_yaw),0.01)])
	print("   Schüsse ",hits); check(hits.all(func(h): return h[1]==1 and absf(h[2])<0.05) and car.condition.x>=99.0,"schießt dorthin, wo die Kamera hinschaut, nie in den eigenen Wagen")
	Input.action_release(&"aim_weapon"); await frames(30); check(p.third_person and p.lean==0.0,"setzt sich wieder, Ansicht bleibt")
	car._set_driver(0); await frames(80); p._set_third_person(false)
	# Rundkurse: von vielen Straßen aus
	var travel = w.population.roads.travel; var good := 0; var tried := 0; var laps := []; var slow := 0
	for i in 60:
		var road: Dictionary = travel.street_segments[(i*37+11)%travel.street_segments.size()]; var a: Vector2 = travel.graph.get_point_position(road.a); var b: Vector2 = travel.graph.get_point_position(road.b)
		if not w.population.roads.CITY_BOUNDS.has_point(a) or a.distance_to(b)<40.0: continue
		var dummy := Node3D.new(); w.add_child(dummy); dummy.look_at_from_position(Vector3(a.lerp(b,0.4).x,0,a.lerp(b,0.4).y),Vector3(b.x,0,b.y)); tried += 1
		var t := Time.get_ticks_usec(); var plan: Dictionary = w.races._course({"car":dummy}); slow = maxi(slow,Time.get_ticks_usec()-t); dummy.free()
		if not plan.is_empty(): good += 1; laps.append(roundi(plan.length))
	print("   Runden ",laps," längste Suche ",slow/1000," ms"); check(good>=tried*0.7,"Rundkurs von %d aus %d Straßen" % [good,tried])
	print("failures: ",failures); quit(failures)
