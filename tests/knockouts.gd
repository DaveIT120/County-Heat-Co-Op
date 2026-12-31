extends SceneTree
## Bewusstlose sind Ragdolls, lassen sich festnehmen, dann tragen und in einen Container werfen. Türen, Abbrechen.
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
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.fov = 50; cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func person(slot: int, at: Vector3) -> Node3D:
	w.population._spawn_cheat_npc(slot,"civilian",Transform3D(Basis.IDENTITY,at),100); return w.population._cheat_npcs[slot]
func key(code: Key) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = true; return e
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF; w.population._event_at = INF; w.alleys._tick = INF; w.events._wait = INF
	const S := Vector3(3,0.1,14)
	p.teleport_on_foot(S+Vector3(0,0.95,0)); await frames(10)
	var man := person(81,S+Vector3(0,0,-1.5)); await frames(10)
	man.receive_strike(80,p.global_position,1,1.0); await frames(4)
	check(man.ko==1 and w.brawl._dolls.has(man) and not man.body.visible,"Faustschlag: schlaffe Ragdoll")
	await shot("ko1",S+Vector3(3,1.6,1),S+Vector3(0,0.4,-1.5)); await frames(90); await shot("ko2",S+Vector3(3,1.6,1),man.global_position+Vector3.UP*0.2)
	check(man.global_position.distance_to(w.brawl._dolls[man].torso().global_position)<0.7,"Figur bleibt bei der Puppe (%.2f)" % man.global_position.distance_to(w.brawl._dolls[man].torso().global_position))
	check(w.knockout.captive(p)==null and w.bodies.reachable(p)=="","vor dem Festnehmen nicht tragbar")
	p.teleport_on_foot(man.global_position+Vector3(0,0.95,1.1)); p._view_yaw = 0.0; await frames(10)
	check(w.knockout.target(p)==man,"festnehmen angeboten"); w.knockout.request(p); await frames(20)
	check(man.ko==2 and not w.brawl._dolls.has(man) and man.body.visible,"festgenommen: Figur liegt mit Handschellen"); await shot("ko3",man.global_position+Vector3(2.5,1.6,1.5),man.global_position+Vector3.UP*0.2)
	check(w.knockout.captive(p)==man,"tragen angeboten"); var scenes: int = w.gore._scenes.size(); w.knockout.request_carry(p); await frames(50)
	check(w.bodies.carrying(1) and w.bodies.alive(w.bodies.carried_by(1)) and not man.visible,"wird getragen"); await shot("ko4",p.global_position+Vector3(2.2,0.4,-1.2),p.global_position-Vector3.UP*0.2)
	# Ablegen: liegt wieder als Figur da, hinrichtbar, wieder tragbar
	w.bodies.request_release(false); await frames(40)
	var laid: Node3D = w.knockout.captive(p); check(laid!=null and laid.ko==2 and laid.health>0 and laid.body.visible and absf(laid.body.rotation.x+PI/2.0)<0.05 and not w.bodies.carrying(1),"abgelegt: liegt normal da, gefesselt"); await shot("ko5",p.global_position+Vector3(2.4,1.0,1.2),p.global_position+Vector3(0,-0.7,-0.8))
	check(laid.appearance_choices().hash()==man.appearance_choices().hash() and laid.profile.owner==man.profile.owner,"gleiches Aussehen"); check(w.execution.target(p)==laid,"hinrichten angeboten")
	w.knockout.request_carry(p); await frames(50); check(w.bodies.carrying(1),"wieder aufgehoben")
	w.bodies.request_release(true); await frames(320); var thrown: Node3D = null
	for n in w.population._cheat_npcs.values():
		if n.ko==2 and n.health>0 and n.visible: thrown = n
	check(thrown!=null,"geworfen: liegt danach auch normal da"); p.teleport_on_foot(thrown.global_position+Vector3(0,0.95,1.0)); p._view_yaw = 0.0; await frames(20)
	w.knockout.request_carry(p); await frames(50); check(w.bodies.carrying(1),"und lässt sich tragen")
	p.teleport_on_foot(S+Vector3(6,0.95,0)); p._view_yaw = 0.0; var box: Node3D = w.storage.build(w.storage,"dumpster","test_x",S+Vector3(6,0,-1.6),0.0); await frames(20)
	var id: String = w.bodies.carried_by(1); OS.delay_msec(120); w.storage.request_stow(w.storage.near(p,true)); await frames(200)
	check(w.bodies._bodies.has(id) and w.bodies._bodies[id].store=="test_x","im Container verschwunden"); check(w.gore._scenes.size()==scenes and w.crime.wanted(1)==0,"kein Tatort, kein Mord")
	# Hinrichten nach dem Ablegen
	w.storage.request_take(box) if w.storage.has_method("request_take") else null; await frames(200)
	if w.bodies.carrying(1):
		w.bodies.request_release(false); await frames(40); laid = w.execution.target(p); check(laid!=null and laid.ko==2,"aus dem Container geholt und abgelegt: hinrichtbar")
		w.execution.request(p,&"execute"); await frames(420); check(laid==null or not is_instance_valid(laid) or laid.health<=0,"hingerichtet"); w.crime.states.clear()
	else: check(false,"nicht aus dem Container bekommen")
	# Wieder aufwachen
	var other := person(82,S+Vector3(-4,0,-1.5)); await frames(10); p.teleport_on_foot(S+Vector3(-4,0.95,0)); other.receive_strike(80,p.global_position,1,1.0); await frames(60)
	for entry in w.knockout.fallen: entry.until = 0.0
	await frames(60); check(other.ko==0 and not w.brawl._dolls.has(other) and other.body.visible,"wacht wieder auf"); await frames(60); check(other.low<0.1,"und steht auf")
	# Bewusstlosen töten: Leiche übernimmt die Lage
	var third := person(83,S+Vector3(-8,0,-1.5)); await frames(10); p.teleport_on_foot(S+Vector3(-8,0.95,0)); third.receive_strike(80,p.global_position,1,1.0); await frames(90)
	var lies: Vector3 = w.brawl._dolls[third].torso().global_position; third.receive_strike(50,p.global_position,1,1.0); await frames(3)
	var corpse: Node3D = w.bodies._bodies[w.bodies.latest()].corpse
	check(third.health<=0 and corpse.torso().global_position.distance_to(lies)<0.5 and not w.brawl._dolls.has(third),"tot: bleibt liegen, wo er lag (%.2f)" % corpse.torso().global_position.distance_to(lies))
	# Abbrechen mit irgendeiner Taste
	p.gear.inventory.add(&"pistol",1); p.gear._weapons[&"pistol"] = {"loaded":12,"parts":p.gear.Catalog.factory_parts(&"pistol")}; p.gear.equip_weapon(&"pistol"); await frames(80)
	p.gear.inspect(); await frames(10); check(p.gear.rig.action==&"inspect","Waffe ansehen"); check(not p.gear.interrupt(key(KEY_G)) and p.gear.rig.action==&"" and not p.gear.busy(),"beliebige Taste bricht ab")
	var place: int = w.gore.reachable(p); if place==0: w.gore.add_scene(p.global_position-Vector3.UP*0.9,1); await frames(3); place = w.gore.reachable(p)
	w.gore.request_clean(place); await frames(10); check(w.gore.clean_progress(1)>=0.0,"wischt"); p.gear.interrupt(key(KEY_W)); await frames(3); check(w.gore.clean_progress(1)<0.0 and w.gore.reachable(p)==place,"abgebrochen, Blut bleibt")
	# Offene Tür schließen, auch wenn das Türblatt verdeckt ist
	var home: Node3D = w.city.residences.filter(func(s): return s.uses_generated_rooms() and s.ground_height>0.0)[3]; home.ensure_ground_room(); await frames(5)
	var doors: Array = root.get_tree().get_nodes_in_group("room_door").filter(func(d): return home.is_ancestor_of(d) and d.global_position.y<home.global_position.y+1.0)
	var shut := 0; var seen := {}
	for d in doors:
		seen[d.action] = int(seen.get(d.action,0))+1
		d.apply(1); var fine := true
		for side in [1.0,-1.0]:
			p.teleport_on_foot(d.to_global(Vector3(0,0.95,1.3*side))); var look: Vector3 = d.to_global(Vector3(0.0,1.2,0))-p.camera.global_position; p._view_yaw = atan2(-look.x,-look.z); p.camera.rotation.x = 0.0; await frames(45)
			if p.gear.site.looked_at(p)!=d.action: fine = false
		shut += int(fine); d.apply(0)
	check(shut==doors.size() and seen.values().max()==1,"alle offenen Türen lassen sich schließen (%d von %d)" % [shut,doors.size()])
	print("failures: %d" % failures); quit(failures)
