extends SceneTree
## Raketenwerfer, Granaten, Rauch, Blendgranaten, Flammenwerfer, Feuer und verkohlte Überreste. Mit -- shots: Bilder.
const Catalog := preload("res://weapon_catalog.gd")
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var o: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); p.camera.make_current()
func spawn(kind: String, at: Vector3) -> Node3D:
	return w.population.spawn_cheat_npc(kind,at) if w.population.has_method("spawn_cheat_npc") else null
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(5)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; o = w.ordnance
	await frames(60)
	for c in root.find_children("*","Window",true,false): c.hide()
	var range_at: Vector2 = w.field_site.RANGE_CENTER
	var base := Vector3(range_at.x,0,range_at.y)
	var g: Dictionary = o._ray(base+Vector3.UP*30,base+Vector3.DOWN*30)
	base.y = g.position.y if not g.is_empty() else 0.0
	print("Platz ",base)
	p.teleport_on_foot(base+Vector3(0,1,9)); p._view_yaw = 0.0; p.rotation.y = 0.0; await frames(30)
	for id in [&"rocket_launcher",&"flamethrower",&"ammo_rocket",&"gas_cartridge",&"smoke_grenade",&"flashbang",&"grenade"]:
		p.gear.receive_stack(id,2 if id==&"ammo_rocket" else 60 if id==&"gas_cartridge" else 1,{})
	check(p.gear.inventory.count(&"flashbang")==1 and Catalog.item(&"ammo_rocket").stack==2,"alles ins Inventar")
	p.gear.equip_weapon(&"rocket_launcher"); await frames(70); await shot("werfer")
	p.third_person = true; p._set_third_person(true); await frames(10); await shot("werfer3")
	p._set_third_person(false)
	# Raketen treffen Figuren
	var victims := []
	for i in 4:
		victims.append(actor_at(base+Vector3((i-1.5)*1.3,0,-9)))
	await frames(10)
	var before := get_nodes_in_group("county_corpses").size()
	o.launch(1,&"rocket",base+Vector3(-0.66,1.4,6),Vector3(0,-0.02,-1))
	check(o._flying.size()==1,"Rakete fliegt")
	await frames(10); await shot("rakete",base+Vector3(5,2,6),base+Vector3(0,1.2,-2))
	for i in 60:
		if o._flying.is_empty(): break
		await physics_frame
	await frames(6); await shot("knall",base+Vector3(9,3,5),base+Vector3(0,1.2,-9))
	await frames(100); await shot("danach",base+Vector3(5,3.4,-3),base+Vector3(0,0.2,-9))
	var dead := victims.filter(func(v): return not is_instance_valid(v) or v.health<=0).size()
	check(dead>=3,"%d von 4 tot" % dead)
	var corpses := get_nodes_in_group("county_corpses").slice(before)
	check(not corpses.is_empty() and corpses.all(func(c): return (c.wound&8192)!=0),"%d Leichen, alle verkohlt" % corpses.size())
	check(o._scars.multimesh.visible_instance_count>0,"schwarzer Boden")
	# Granate mit Bild
	o._fires.clear()
	var lone := actor_at(base+Vector3(6,0,-6)); await frames(5)
	o.throw_item(1,&"grenade",base+Vector3(6,1.5,2),Vector3(0,3,-6))
	await frames(60); check(o._flying.size()==1,"Granate liegt noch"); 
	await frames(140); check(o._flying.is_empty(),"Granate explodiert")
	# Feuer: brennen und wälzen
	o._fires.clear()
	var rolled := 0; var burnt := 0; var group := []
	for i in 24: group.append(actor_at(base+Vector3((i%8-4)*1.6,0,-14-(i/8)*2)))
	await frames(5)
	for v in group: o.burn_actor(v,1)
	for id in o._burning: rolled += int(o._burning[id].rolls)
	await frames(110); await shot("brennen",base+Vector3(4,2.6,-6),base+Vector3(0,0.8,-16))
	await frames(420)
	for v in group: burnt += int(not is_instance_valid(v) or v.health<=0)
	print("wälzen ",rolled," verbrannt ",burnt)
	check(burnt==24-rolled and rolled<=9,"wer sich wälzt, überlebt; der Rest verkohlt")
	await shot("verkohlt",base+Vector3(2,2.2,-9),base+Vector3(0,0.2,-15))
	# Flammenwerfer
	var front := actor_at(base+Vector3(0,0,3)); await frames(3)
	for i in 20:
		o.flame(1,base+Vector3(0,1.3,8),Vector3(0,0,-1)); await frames(5)
	await shot("flammen",base+Vector3(5,2,7),base+Vector3(0,1,3))
	check(front.health<=0 or o.is_burning(front),"Flammenwerfer zündet an")
	# Auto
	var car: Node3D = w.population.fleet.spawn_cheat("sedan",base+Vector3(-9,0.6,-8)) if w.population.fleet.has_method("spawn_cheat") else null
	if car==null:
		var best := INF
		for other in get_nodes_in_group("county_vehicle"):
			if not other.wrecked and o._ray(other.global_position+Vector3.UP*9,other.global_position).get("collider")==other and other.global_position.distance_to(base)<best: best = other.global_position.distance_to(base); car = other
	o.launch(1,&"rocket",car.global_position+Vector3(0,9.0,0),Vector3(0.01,-1,0))
	await frames(40)
	check(car.wrecked or car.despawned,"eine Rakete sprengt ein Auto")
	# Rauch und Blendgranate
	o.throw_item(1,&"smoke_grenade",base+Vector3(0,1.5,0),Vector3(0,1,-2)); await frames(300)
	check(o.smoked(base+Vector3(0,1.4,8),base+Vector3(0,1.4,-14)) and not o.smoked(base+Vector3(20,1.4,8),base+Vector3(20,1.4,-14)),"durch Rauch sieht keiner")
	await shot("rauch",base+Vector3(9,3,8),base+Vector3(0,1,-3))
	o._smokes.clear()
	var guard := actor_at(base+Vector3(2,0,-4)); await frames(5)
	o._dazed = 0.0
	p.teleport_on_foot(base+Vector3(0,1,4)); await frames(20)
	o.throw_item(1,&"flashbang",base+Vector3(0,1.5,1),Vector3(0,1,-3)); await frames(108)
	check(o._stunned.has(guard.get_path()),"Figur ist geblendet")
	check(o._dazed>0.5,"man selbst auch (%.1f s)" % o._dazed)
	# Holz brennt
	w.property_owners = {}
	var fixture: Node3D = null
	for site in w.city.get_children():
		if site.get("ground_room")!=null and site.ground_height>0.0:
			site.ensure_ground_room()
			for c in site.ground_room.get_children():
				if o.burnable(c): fixture = c; break
		if fixture: break
	o._burn_thing(fixture.get_path())
	check(o._scorched.has(fixture.get_path()),"%s brennt" % fixture.kind)
	await frames(560)
	check(not fixture.visible,"und ist weg")
	print("failures ",failures)
	quit(failures)
func actor_at(at: Vector3) -> Node3D:
	var Citizen := preload("res://city_resident.gd")
	var a: Node3D = Citizen.new()
	a.name = "Probe%d" % randi()
	w.population.add_child(a)
	a.build(preload("res://property_profile.gd").make(randi(),"house"))
	a.global_position = at
	a.set_meta("cheat_npc","civilian")
	w.population._cheat_npcs[w.population.get_path_to(a)] = a
	return a
