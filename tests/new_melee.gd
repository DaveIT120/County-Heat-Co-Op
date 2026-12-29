extends SceneTree
## Fünf neue Nahkampfwaffen: eigene Hinrichtung von vorn, lautlos von hinten, Besonderheit im Faustkampf.
## BILDER=<Ordner> macht Fotos.
const Execution := preload("res://county_execution.gd")
const Arms := preload("res://melee_arms.gd")
const NEW := [&"sledge",&"cleaver",&"pan",&"prod",&"pitchfork"]
const SPOT := Vector3(3,0.1,14)
var failures := 0
var w: Node3D
var p: CharacterBody3D
var serial := 50
var folder := OS.get_environment("BILDER")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func npc(kind: String, at: Vector3) -> Node3D:
	serial += 1; w.population._spawn_cheat_npc(serial,kind,Transform3D(Basis.IDENTITY,at),100); await frames(6)
	var actor: Node3D = w.population._cheat_npcs[serial]; actor.global_position = at; actor.panic_until = -1.0; return actor
func shot(title: String, side := 1.0) -> void:
	if folder=="": return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(SPOT+Vector3(2.5*side,1.6,0.9),SPOT+Vector3(0,0.95,0.45)); cam.make_current(); var third: bool = p.model.visible; p.model.show(); 
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("%s/m_%s.png" % [folder,title]); RenderingServer.render_loop_enabled = false; before.make_current(); cam.queue_free(); p.model.visible = third
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.gangs.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF
	p = w.players.get_node("1"); p.godmode = true; load("res://city_resident.gd").injure_chance = 0.0
	for item in NEW:
		var data: Dictionary = p.gear.Catalog.item(item); check(not data.is_empty() and data.description.length()>30,"%s: %s" % [item,data.name])
		for back in [false,true]:
			w.crime.put_on_mask(1); p.teleport_on_foot(SPOT+Vector3(0,0.95,1.0)); p._view_yaw = 0.0; p.rotation.y = 0.0; p.gear.inventory.slots.clear(); p.gear.inventory.add(item,1); p.gear.held_item = &""; p.gear.hold_item(item); await frames(30); p.gear.rig.cancel_action()
			var foe: Node3D = await npc("civilian",SPOT)
			foe.rotation.y = 0.0 if back else PI; foe.set_physics_process(true)
			if not back: foe.injured_until = w.clock.seconds()+60.0; w.execution._injured.assign([foe])
			await frames(2); foe.global_position = SPOT; foe.rotation.y = 0.0 if back else PI
			var style: int = Execution.OWN[item][int(back)]
			if back: check(w.execution.stealth_style(p,item)==style,"%s: lautlose Art" % item); w.execution._start(1,w.population.get_path_to(foe),style,w.clock.seconds(),&"",true)
			else: w.execution.request(p,&"" if back else &"execute")
			await frames(2); var job: Dictionary = w.execution._active.get(1,{}); check(int(job.get("style",-1)) in ([style] if style!=Execution.SLIT else [Execution.SLIT,Execution.SLASH]),"%s %s: Art %s" % [item,"lautlos" if back else "von vorn",job.get("style",-1)])
			var kill: float = Execution.STYLES[int(job.get("style",style))][1]
			await frames(int((kill-0.18)*60)); await shot("%s_%d_a" % [item,int(back)]); await frames(9); await shot("%s_%d_b" % [item,int(back)]); await frames(100)
			check(not is_instance_valid(foe) or foe.health<=0,"%s %s tötet" % [item,"lautlos" if back else "von vorn"])
			while w.execution._active.has(1): await frames(1)
			for id in w.bodies._bodies.keys(): w.bodies._erase(id)
			w.population._remove_cheat_npc(serial); await frames(30)
	# Faustkampf
	for item in NEW:
		p.teleport_on_foot(SPOT+Vector3(0,0.95,1.4)); p.gear.inventory.slots.clear(); p.gear.inventory.add(item,1); p.gear.held_item = &""; p.gear.hold_item(item); await frames(20); p.gear.rig.cancel_action()
		var foe: Node3D = await npc("civilian",SPOT); w.brawl._begin(1,w.get_path_to(foe)); await frames(5); w.brawl.set_meta("test",true); var e: Dictionary = w.brawl.fights[1]; e.skill = 0.0
		e.most = 300.0; e.hp = 300.0; e.tilt = 0.0; e.beat = {"kind":"rest","type":0,"side":1,"since":w.clock.seconds(),"secs":9.0}; e.guard = w.brawl.sector(1,1).get_slice("_",0)
		w.brawl._land(1,1,1,1.0); var through: float = 300.0-e.hp; e.hp = 300.0; e.guard = ""; e.tilt = 0.0; e.beat = {"kind":"rest","type":0,"side":1,"since":w.clock.seconds(),"secs":9.0}; w.brawl._land(1,1,1,1.0); var open: float = 300.0-e.hp
		print("  %s: durch die Deckung %.1f, offen %.1f" % [item,through,open]); check(open>8.0 and through>0.0 and (through/open>0.3)==(item in [&"sledge",&"prod"]),"%s Deckung" % item)
		if item==&"cleaver": var hp: float = e.hp; await frames(130); check(e.hp<hp-3.0,"Hackebeil lässt nachbluten: %.1f" % (hp-e.hp))
		if item==&"pan": e.tilt = 0.0; w.brawl._ring_out(); check(e.tilt>0.2,"Pfanne bringt ihn ins Wanken")
		if item==&"prod": check(e.beat.kind=="stagger" and e.beat.secs>0.5,"Strom lässt ihn zucken")
		e.hp = 900.0; e.most = 900.0; await shot("%s_kampf" % item,-1.0); w.brawl.throw(1,1,1.0); await frames(9); await shot("%s_schlag" % item,-1.0)
		w.brawl._end(1,""); w.population._remove_cheat_npc(serial); await frames(20)
	print("failures: ",failures); quit(failures)
