extends SceneTree
## Durchschlag: eine Wand mit jeder Waffe, zwei mit Deagle und schwerem MG, dahinter viel weniger Schaden.
const Catalog := preload("res://weapon_catalog.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func wall(at: Vector3, thick: float) -> StaticBody3D:
	var body := StaticBody3D.new(); w.add_child(body); body.global_position = at
	preload("res://prop_mesh.gd").solid_box(body,Vector3(3,3,thick),Vector3.ZERO); return body
var slot := 80
func shoot(weapon: StringName, walls: Array, kind := "police", height := 1.0) -> int:
	var foot := p.global_position-Vector3.UP*0.92
	var made := []
	for i in walls.size(): made.append(wall(foot+Vector3(0,1.2,-2.0-i*1.2),walls[i]))
	slot += 1; w.population._spawn_cheat_npc(slot,kind,Transform3D(Basis.IDENTITY,foot+Vector3(0,0.02,-6.0)),100)
	var foe: Node3D = w.population._cheat_npcs[slot]; foe.injure_chance = 0.0; w.population.set_physics_process(false); foe.health = 100
	await frames(3)
	var from := foot+Vector3.UP*1.4
	w.field_site._last_shot.clear()
	w.field_site._resolve_shot(1,from,from.direction_to(foe.global_position+Vector3.UP*height),weapon,0.0)
	var left: int = 100-foe.health
	for body in made: body.queue_free()
	w.population._remove_cheat_npc(slot); await frames(3)
	return left
func run() -> void:
	RenderingServer.render_loop_enabled = false
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(40)
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.population._patrol_at = INF; w.population.reset_physics_interpolation()
	p = w.players.get_node("1"); p.godmode = true; w.crime.force_mask(1); p.teleport_on_foot(Vector3(147,0.95,87)); await frames(150); p.set_physics_process(false)
	for id in Catalog.WEAPONS:
		if Catalog.weapon(id).style in [&"launcher",&"flamethrower"]: check(int(Catalog.weapon(id).pierce)==0,"%s ohne Durchschlag" % id); continue
		if int(Catalog.weapon(id).pierce) not in [1,2]: check(false,"%s hat Durchschlag" % id)
	check(Catalog.WEAPONS.keys().filter(func(id): return Catalog.weapon(id).pierce==2)==[&"heavy_mg",&"deagle"],"zwei Wände nur MG und Deagle")
	for id in [&"pistol",&"deagle",&"light_carbine",&"bolt_rifle"]:
		var free := await shoot(id,[]); var one := await shoot(id,[0.2]); var two := await shoot(id,[0.2,0.2]); var three := await shoot(id,[0.2,0.2,0.2]); var thick := await shoot(id,[1.2])
		print("  %s frei %d, eine Wand %d, zwei %d, drei %d, dick %d" % [id,free,one,two,three,thick])
		check(free>0 and one>0 and one*2<=free,"%s: eine Wand, stark weniger Schaden" % id)
		check((two>0)==(id==&"deagle") and two<one,"%s: zwei Wände" % id)
		check(three==0 and thick==0,"%s: drei Wände oder dicke Mauer hält" % id)
	check(await shoot(&"pistol",[0.2],"police",1.55)<100,"Kopf hinter der Wand ist nicht sofort tot")
	check(await shoot(&"pistol",[0.2],"civilian")<20 and await shoot(&"pistol",[],"civilian")==100,"Zivilist überlebt den Schuss durch die Wand")
	# Laute
	var cries: Node = w.cries; var heard := {}
	for k in 4:
		var kind: String = ["schlag","treffer","tod","feuer"][k]; w.population._spawn_cheat_npc(60+k,"police",Transform3D(Basis.IDENTITY,p.global_position+Vector3(0,-0.9,-4)),100)
		var man: Node3D = w.population._cheat_npcs[60+k]; man.injure_chance = 0.0
		match k:
			0: man.receive_strike(10,p.global_position,1,1.0)
			1: man.wound_power = 1; man.receive_shot(10,p.global_position,1,1.0,man.global_position+Vector3.UP)
			2: man.wound_power = 1; man.receive_shot(200,p.global_position,1,1.0,man.global_position+Vector3.UP)
			3: w.ordnance.burn_actor(man,1); w.ordnance._act_burning(man,man.get_path(),0.016)
		for source in cries._sources:
			if source.playing and source.get_meta("id")==man.get_instance_id(): heard[source.get_meta("kind")] = true
		if k==0: check(heard.has("schlag"),"Schlag ist zu hören")
	print("  ",heard.keys()); check(heard.size()==4,"Schlag, Treffer, Tod und Feuer haben Laute")
	var quiet_before: int = cries._busy.size(); w.population._spawn_cheat_npc(66,"civilian",Transform3D(Basis.IDENTITY,p.global_position+Vector3(0,-0.9,-4)),100); var still: Node3D = w.population._cheat_npcs[66]
	still.wound = 128; still.suffer(500,p.global_position,1,0.0); check(cries._busy.size()==quiet_before,"lautlos Getötete bleiben still")
	await create_timer(3.0).timeout; check(cries._sources.all(func(s): return not s.playing or s.get_meta("kind")=="feuer"),"Laute enden von selbst")
	for k in [60,61,62,63,66]: w.population._remove_cheat_npc(k)
	await frames(3)
	# Echte Hauswand
	var hit := {}
	for i in 60:
		var way := Vector3.FORWARD.rotated(Vector3.UP,i*0.105)
		hit = w.field_site._ray(p.global_position+Vector3.UP*0.4,p.global_position+Vector3.UP*0.4+way*60.0)
		if not hit.is_empty() and absf(hit.normal.y)<0.1 and not w.field_site._out_of_wall(hit.collider,hit,way).is_empty(): break
		hit = {}
	check(not hit.is_empty(),"echte Wände in der Stadt lassen sich durchschießen")
	# Polizei rät
	w.population._spawn_cheat_npc(70,"police",Transform3D(Basis.IDENTITY,p.global_position+Vector3(0,-0.92,-7)),100); var cop: Node3D = w.population._cheat_npcs[70]; cop.process_mode = Node.PROCESS_MODE_DISABLED
	var between := wall(p.global_position+Vector3(0,0.3,-3),0.2); p.godmode = false; await frames(3)
	var hits := 0; var worst := 0
	for i in 400:
		p.health = 100; w.field_site.police_shot(cop,p.global_position+Vector3(randf_range(-0.9,0.9),0.1,randf_range(-0.9,0.9)),p,null,24,Vector3.INF,true)
		if p.health<100: hits += 1; worst = maxi(worst,100-p.health)
	print("  %d von 400 Schüssen durch die Wand treffen, höchstens %d Schaden" % [hits,worst])
	check(hits<60 and hits>0 and worst<=12,"Polizei trifft durch die Wand selten und schwach")
	p.health = 100
	for i in 100: w.field_site.police_shot(cop,p.global_position,p,null,24)
	check(p.health==100,"gezielte Schüsse bleiben an der Wand hängen")
	var tries := 0
	for i in 200:
		cop.remove_meta("guess_at"); w.field_site._police_shots.clear(); w.field_site.guess_shot(cop,p,1.0,float(i)); tries += w.field_site._police_shots.size()
	check(tries>20 and tries<80,"nur manchmal versucht es einer (%d von 200)" % tries)
	w.field_site._police_shots.clear(); cop.remove_meta("guess_at"); for i in 50: w.field_site.guess_shot(cop,p,20.0,float(i)*10.0)
	check(w.field_site._police_shots.is_empty(),"wer längst weg ist, wird nicht beschossen")
	between.queue_free(); print("failures: ",failures); quit(failures)
