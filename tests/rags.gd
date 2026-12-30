extends SceneTree
## Start als Penner, nackte Figur mit Boxershorts, und die Leiche trägt alles, was man anhatte.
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
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.fov = 45; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func doll(at: Vector3, outfit: Dictionary, boxers := 0, skin := 0) -> Node3D:
	const Profiles := preload("res://county_profiles.gd")
	var look := {"skin":skin,"hair":1,"eyes":1,"face":0,"cut":0,"build":0,"shirt":0,"pants":0,"shoes":0,"style":0,"boxers":boxers}
	var body: Node3D = load("res://crew_model.gd").new(); w.add_child(body); body.global_position = at
	body.build(Profiles.color(look,"skin"),false,"",look); body.set_outfit(outfit); body.rotation.y = PI
	for i in 6: body.animate(0.1,Vector2.ZERO,true,0.0,0.0,0.0)
	return body
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	const Outfits := preload("res://outfit_catalog.gd")
	const Profiles := preload("res://county_profiles.gd")
	w.profiles.entries = {"0123456789abcdef0123456789abcdef":Profiles.sanitize({"id":"0123456789abcdef0123456789abcdef","name":"Test","skin":1,"shirt":3,"style":2,"boxers":1})}
	w.profiles.active_id = "0123456789abcdef0123456789abcdef"
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.population._patrol_at = INF
	check(p.appearance.style==0 and p.appearance.shirt==0 and p.appearance.boxers==1,"Kleidung im Profil zählt nicht mehr, Boxershorts schon")
	check(p.gear.outfit[&"shirt"]==&"rag_sweater" and p.gear.outfit[&"pants"]==&"rag_jeans" and p.gear.outfit[&"headwear"]==&"rag_beanie" and p.gear.outfit[&"shoes"]==&"","Start als Penner ohne Schuhe")
	check(Outfits.decode(Outfits.encode(p.gear.outfit))==p.gear.outfit,"Lumpen kommen beim Mitspieler an")
	check(p.model._shins[0].get_node("Fuss").visible and not p.model._boxers[0].visible,"nackte Füße, Boxershorts unter der Jeans")
	w.home._editor.open("Test","T",{}); check(not w.home._editor._tabs.get_children().any(func(b): return b.text=="Kleidung"),"Charaktereditor ohne Kleidung"); w.home._editor.hide()
	var f: Dictionary = w.get_node("Landscape").roads.frontages.filter(func(q): return q.urban)[40]
	var at: Vector3 = w.population._ground(f.point)+Vector3.UP*0.92
	p.teleport_on_foot(at+Vector3(0,0.05,6)); await frames(10)
	if shots:
		var dolls := [doll(at+Vector3(-1.5,0,0),Outfits.RAGS),doll(at+Vector3(-0.5,0,0),{},1),doll(at+Vector3(0.5,0,0),{&"shirt":&"white_tee",&"shoes":&"red_sneakers"},2,4),doll(at+Vector3(1.5,0,0),{&"pants":&"camo_pants"},4,1)]
		var way := Vector3(0,0,1)
		await shot("vorn",at+Vector3(0,0.3,4.2),at+Vector3(0,0,0))
		await shot("nah",at+Vector3(-1.2,0.5,1.7),at+Vector3(-1.1,0.1,0))
		await shot("fuss",at+Vector3(-0.8,-0.2,1.3),at+Vector3(-0.6,-0.7,0))
		for d in dolls: d.rotation.y = 0.0
		await shot("hinten",at+Vector3(0,0.3,4.2),at+Vector3(0,0,0))
		for d in dolls: d.queue_free()
	# Sterben mit Weste, Maske und Jacke
	for id in [&"heavy_vest",&"leather_jacket",&"skull_mask",&"white_sneakers",&"cargo_pants",&"black_cap"]:
		p.gear.inventory.add(id,1); p.gear.wear(id)
	w.crime.put_on_mask(1); await frames(5)
	check(p.model._mask.visible,"Maske sitzt")
	var worn: Dictionary = p.gear.outfit.duplicate(); var fell: Vector3 = p.global_position
	var loose := func(id: StringName) -> int: return w.field_site._pickups.values().filter(func(b): return is_instance_valid(b) and b.get("item")==id).size()
	p.apply_damage(999,p.global_position+Vector3(2,0,0),&"",&"head"); await frames(5)
	check(p.health==0 and p.gear.outfit==worn,"tot: alles noch angezogen")
	var corpse: Node3D = null
	for c in get_nodes_in_group("county_corpses"): corpse = c
	check(corpse!=null,"Leiche liegt da")
	var source_parts: int = p.model.find_children("*","MeshInstance3D",true,false).filter(func(m): return m.visible).size()
	print("  Teile Figur ",source_parts,"  Leiche ",corpse.find_children("*","MeshInstance3D",true,false).size())
	for i in 60: await physics_frame
	if shots:
		var m: Vector3 = corpse.resting_place()
		await shot("leiche",m+Vector3(0.6,2.2,1.2),m); await shot("leiche2",m+Vector3(-1.5,1.0,-0.8),m)
	for i in 900:
		await physics_frame
		p.wake_clock(1.0/60.0) if p._respawn_after>0.0 else null
		if p.health>0: break
	await frames(5)
	check(p.health==100 and p.gear.outfit[&"vest"]==&"" and p.gear.outfit.values().all(func(v): return v==&"") and p.gear.outfit[&"shoes"]==&"","aufgewacht nur in Boxershorts")
	check(p.global_position.distance_to(fell)>5.0,"woanders aufgewacht")
	var lying: Array = w.field_site._pickups.values().filter(func(b): return is_instance_valid(b) and b.global_position.distance_to(fell)<6.0)
	check(lying.size()>=6,"die Sachen liegen bei der Leiche (%d)" % lying.size())
	print("ERGEBNIS ",failures); quit(failures)
