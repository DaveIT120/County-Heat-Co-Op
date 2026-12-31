extends SceneTree
## Geheimer Raum, Laseruhr, Schlösser, Hinrichtungen mit Nahkampfwaffen, Blut nach lautlosen Morden. Mit „-- shots“ Bilder.
const Citizen := preload("res://city_resident.gd")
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
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func snap(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current(); p.gear.rig.hide()
	await snap(title); cam.queue_free(); before.make_current(); p.gear.rig.show()
func look(at: Vector3) -> void:
	var way: Vector3 = at-p.camera.global_position
	p._view_yaw = atan2(-way.x,-way.z); p.rotation.y = p._view_yaw; p.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length()); p._sync_cameras()
func click(action: StringName, on: bool) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = on
	Input.parse_input_event(e); Input.flush_buffered_events()
	if on: Input.action_press(action)
	else: Input.action_release(action)
	p.gear.handle_input(e)
func person(at: Vector3, yaw := 0.0) -> Citizen:
	for actor in get_nodes_in_group("county_actor"):
		if actor is Citizen and actor.visible and actor.health>0 and actor.ko==0 and not actor.uniform and not is_instance_valid(actor.seated_car) and actor.get_parent()==w.population and not actor.has_meta("ours") and not actor.has_meta("cashier") and not actor.has_meta("boss") and not w.execution.spared(actor) and not actor.has_meta("casino_owner") and not actor.has_meta("security_guard"):
			actor.set_meta("ours",true); actor.global_position = at; actor.rotation.y = yaw; actor.set_physics_process(false); actor.panic_until = -1.0; actor.resting = false; actor.seated_at = Vector3.INF
			return actor
	return null
func hold(item: StringName) -> void:
	p.gear._seen[item] = true
	if p.gear.inventory.count(item)==0: p.gear.inventory.add(item,1)
	p.gear.equipped = false; p.gear.rig.set_equipped(false); p.gear._set_carried_item(item); p.gear._refresh()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(3)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.population.road_traffic.set_physics_process(false)
	var part := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("nur="): part = arg.trim_prefix("nur=")
	if part in ["","raum"]: await room()
	if part in ["","waffen"]: await weapons()
	if part in ["","schloss"]: await locks()
	print("FERTIG ",failures); quit(failures)

func room() -> void:
	var s: Node3D = w.secret; var turn := Basis(Vector3.UP,s.door_yaw)
	check(s.door.is_finite() and s.clues.size()==4 and s.code.length()==4,"Tür bei %s, vier Ziffern" % s.door)
	for i in 4:
		var c: Array = s.clues[i]; var b := Basis(Vector3.UP,c[1])
		p.teleport_on_foot(c[0]+b*Vector3(0,0.95,1.6)); await frames(30); look(c[0]+Vector3.UP*1.5); await frames(5)
		check(s.offers(p).size()==1 and str(s.offers(p)[0].text).ends_with(s.code[i]),"Ziffer %s: %s bei %s" % [s.WAY[i],s.code[i],c[0]])
		check(p.global_position.distance_to(c[0]+b*Vector3(0,0.95,1.6))<1.0,"  frei zugänglich")
		await snap("ziffer%d" % i)
	p.teleport_on_foot(s.door+turn*Vector3(0,0.95,1.8)); await frames(40); look(s.door+Vector3.UP*1.4); await frames(5); await snap("tuer")
	check(s.offers(p).map(func(r): return r.id)==["keys"],"Codetafel an der Tür")
	s.act(p,"keys"); await frames(2); check(w._active_panel==w.keypad,"Codetafel offen"); await snap("tafel")
	w.keypad.entry.text = "0000"; w.keypad.submit(); await frames(3); check(not s._moving and w._active_panel==w.keypad,"falscher Code: Tür bleibt zu")
	w.keypad.entry.text = s.code; w.keypad.submit(); check(await until(func(): return s.here() and not s._moving,240),"richtiger Code: drin"); await frames(30)
	check(p.is_on_floor() and p.camera.environment==s._environment and s.phase=="sit","Raum gebaut, Agent sitzt")
	look(s.CELL+Vector3(0,1.4,-8)); await frames(3); await snap("raum1"); await shot("raum2",s.CELL+Vector3(-6.5,2.8,9.5),s.CELL+Vector3(3,1,-6)); await shot("raum3",s.CELL+Vector3(2.0,1.9,-1.4),s.CELL+Vector3(7.4,0.9,-4.6)); await shot("raum4",s.CELL+Vector3(1.8,1.9,1.0),s.CELL+Vector3(7.8,1.6,4.6))
	await shot("agent_sitzt",s.CELL+Vector3(1.4,1.6,-4.4),s.CELL+Vector3(0,1.0,-7.6))
	p.teleport_on_foot(s.CELL+Vector3(0,0.95,0.5)); await frames(20); check(s.phase=="rise","steht auf"); await frames(75); await shot("agent_auf",s.agent.global_position+Vector3(1.4,1.6,2.2),s.agent.global_position+Vector3.UP*1.1)
	check(await until(func(): return s.phase=="fight",600),"Kampf beginnt"); p.godmode = false; p.health = 100
	await until(func(): return s._tell>0.0,400); await frames(12); look(s.agent.global_position+Vector3.UP*1.1); await shot("agent_zielt",s.agent.global_position+s.agent.global_basis*Vector3(1.3,1.6,-1.9),s.agent.global_position+Vector3.UP*1.1)
	var hurt := await until(func(): return p.health<100,1200); check(hurt,"seine Schüsse treffen, wenn man stehen bleibt (Leben %d)" % p.health); p.godmode = true
	hold(&""); p.gear.inventory.add(&"pistol",1); p.gear._weapons[&"pistol"] = {"loaded":12,"parts":{}}; p.gear._seen[&"pistol"] = true
	await until(func(): return s.phase=="fight" and s._tell<=0.0 and s._burst==0 and s._kick<0.0,300); s._dodges = 3.0; var full: float = s.health
	var aim := func() -> Array: var from: Vector3 = p.tracer_eye_origin(); return [from,from.direction_to(s.agent.global_position+Vector3.UP*1.1)]
	var line: Array = aim.call(); p.teleport_on_foot(s.agent.global_position+(p.global_position-s.agent.global_position).slide(Vector3.UP).normalized()*3.0+Vector3.UP*0.95); await frames(2); line = aim.call(); s.shot(line[0],line[1],&"pistol")
	check(s.phase=="dodge" and s.health==full,"weicht der Kugel aus"); await frames(13); await shot("ausweichen",s.agent.global_position+s.agent.global_basis*Vector3(1.6,1.4,-2.2),s.agent.global_position+Vector3.UP*0.9)
	var count := 0
	while s.phase not in ["kneel","dead"] and count<900:
		count += 1; line = aim.call(); s.shot(line[0],line[1],&"pistol"); await frames(9)
		if s._rage and not s.has_meta("bild"): s.set_meta("bild",true); check(count>8,"zweite Hälfte nach %d Schüssen" % count); await frames(40); await shot("zorn",s.CELL+Vector3(-6.5,2.6,9.0),s.agent.global_position+Vector3.UP)
	check(s.phase=="kneel" and count>18,"besiegt nach %d Schüssen (%s, %d Leben)" % [count,s.phase,s.health]); await frames(50); await shot("kniet",s.agent.global_position+s.agent.global_basis*Vector3(1.2,1.4,-1.9),s.agent.global_position+Vector3.UP*0.7)
	check(await until(func(): return s.phase=="dead",300),"fällt um"); await frames(60); await shot("liegt",s.agent.global_position+s.agent.global_basis*Vector3(-1.5,1.7,-1.6),s.agent.global_position+s.agent.global_basis*Vector3(0,0.1,0.5))
	p.teleport_on_foot(s.agent.global_position+s.agent.global_basis*Vector3(-0.9,0.95,-0.6)); look(s.agent.global_position); await frames(20)
	check(s.offers(p).map(func(r): return r.id)==["watch"],"Uhr liegt bereit"); p.gear.equipped = false; p.gear.rig.set_equipped(false); s.act(p,"watch"); await until(func(): return p.gear.inventory.count(&"spy_watch")>0,90); await frames(2)
	check(p.gear.inventory.count(&"spy_watch")==1 and preload("res://encyclopedia.gd").found(&"spy_watch"),"Laseruhr genommen und freigeschaltet")
	check(p.gear.rig.action==&"pickup" and p.gear.held_item==&"spy_watch","erstes Aufheben zeigt sie"); await frames(40); await snap("uhr_zeigen1"); await frames(60); await snap("uhr_zeigen2"); await until(func(): return p.gear.rig.action==&"",300)
	p.teleport_on_foot(s.CELL+Vector3(0,0.95,s.HALF.y-0.8)); await frames(10); s.act(p,"out"); check(await until(func(): return not s.here() and not s._moving,240),"wieder draußen"); await frames(20)
	check(s.phase=="off" and p.global_position.distance_to(s.door)<3.0 and p.camera.environment==null,"Gasse, normales Licht")

func clean() -> void:
	for entry in w.bodies._bodies.values():
		for key in entry:
			if typeof(entry[key])==TYPE_OBJECT and is_instance_valid(entry[key]) and entry[key] is Node3D: entry[key].queue_free(); break
	w.bodies.reset_session(); w.gore.reset_session(); w.population.clear_corpses() if w.population.has_method("clear_corpses") else null

func weapons() -> void:
	var base := Vector3(-12,0.95,-40); p.teleport_on_foot(base); await frames(40); base = p.global_position-Vector3.UP*0.8; p.godmode = true; w.crime._state(1).stars = 0
	for item: StringName in [&"knife",&"brass_knuckles",&"flashlight",&"baton",&"bat",&"crowbar",&"hammer",&"hatchet",&"machete",&"katana",&"spy_watch"]:
		p.gear._seen.erase(item); p.gear.inventory.remove(item,9); p.gear.hold_item(&"")
		for old in p.gear.Catalog.Valuables.MELEE: p.gear.inventory.remove(old,9)
		p.gear.take_loot(item,1); check(p.gear.rig.action==&"pickup" and p.gear.held_item==item,"%s: Aufheben gezeigt" % item)
		if item in [&"knife",&"brass_knuckles",&"bat",&"katana",&"hatchet"]: await frames(62); await snap("hebt_%s_1" % item); await frames(52); await snap("hebt_%s_2" % item)
		check(await until(func(): return p.gear.rig.action==&"",300) and not p.third_person,"  vorbei")
		# Einstellung: mit leeren Händen kommt die Waffe von selbst
		for quiet in [true,false]:
			p.gear.hold_item(&""); p.teleport_on_foot(base+Vector3.UP*0.8); await frames(3)
			var foe := person(base+Vector3(0,0,-1.0),0.0 if quiet else PI)
			if not foe: check(false,"  niemand da"); continue
			if quiet: p._crouched = true; foe.armed = false
			else: foe.suffer(foe.health-1,p.global_position,1,0.0) if false else null; foe.injured_until = w.clock.seconds()+60.0; w.execution.watch(foe)
			look(foe.global_position+Vector3.UP*1.2); w.execution._behind_tick = 0; w.crime._state(1).stars = 0
			var scenes: int = w.population.get("_incidents").size() if w.population.get("_incidents")!=null else 0
			w.execution.request(p,&"choke" if quiet else &"execute"); await frames(2)
			var on: bool = w.execution.active(1); var style: int = w.execution._active[1].style if on else -1
			check(on and p.gear.held_item==item and ((style in w.execution.SILENT)==quiet) and style not in [w.execution.CHOKE,w.execution.FISTS if item!=&"brass_knuckles" else -9],"  %s: Art %d, Waffe %s" % ["lautlos" if quiet else "normal",style,p.gear.held_item])
			if on:
				await until(func(): return w.execution._elapsed(w.execution._active[1])>=w.execution.STYLES[style][1]-0.12,240)
				if item in [&"spy_watch",&"katana",&"bat",&"hatchet",&"flashlight"]: await snap("%s_%s" % [item,"leise" if quiet else "laut"]); p._set_third_person(true); await frames(2); await shot("%s_%s_aussen" % [item,"leise" if quiet else "laut"],base+Vector3(2.0,1.5,-0.5),base+Vector3(0,1.0,-0.5))
				p._set_third_person(false)
				check(await until(func(): return not w.execution.active(1),300) and (not is_instance_valid(foe) or foe.health<=0),"  tot")
				if quiet and item==&"knife":
					var g: Node3D = w.gore; await frames(30)
					check(g._brief.size()>0 and float(g._brief[-1][1])<=g.now+5.0,"  Blut hält höchstens fünf Sekunden")
			p._crouched = false
			if w.bodies.carrying(1): w.bodies.request_release(false)
			await frames(12); clean()
	# Faustkampf: kein schneller Tod
	base += Vector3(0,0,-7)
	for item: StringName in [&"katana",&"spy_watch",&""]:
		if item==&"": p.gear.hold_item(&"")
		else: hold(item)
		base += Vector3(0,0,-3); p.teleport_on_foot(base+Vector3.UP*0.8); var foe := person(base+Vector3(0,0,-1.2),PI)
		if not foe: check(false,"niemand für den Kampf"); continue
		await frames(4)
		w.field_site.melee._next_strike.clear(); w.field_site.melee.strike(Vector3.FORWARD,true); await frames(2); check(w.brawl.mine() and foe.health>0,"%s: erster Schlag eröffnet den Kampf" % item)
		var blows := 0
		while w.brawl.mine() and blows<60: blows += 1; w.brawl.fights[1].beat.kind = "stagger"; w.brawl._land(1,3,0 if item==&"spy_watch" else 1,1.3)
		check(blows>=6,"  %s: %d beste Treffer bis zum Ende" % [item,blows]); await frames(5)
		clean(); await frames(4)
		if is_instance_valid(foe): foe.global_position += Vector3(30,0,0)
	# Laser
	hold(&"spy_watch"); p.teleport_on_foot(base+Vector3.UP*0.8); await frames(10); look(base+Vector3(0,0.0,-2.2)); await frames(3); await snap("uhr_ruhe")
	click(&"aim_weapon",true); await frames(20); check(p.gear.fists.laser_aim and p.camera.fov<48.0,"zielt und zoomt (%.0f)" % p.camera.fov); await snap("uhr_zielt")
	click(&"fire",true); await frames(40); check(w.laser.battery<0.8 and w.laser._beams[1].beam.visible,"Laser brennt, Batterie %.2f" % w.laser.battery); await snap("uhr_laser")
	p._set_third_person(true); await frames(12); await snap("uhr_laser_aussen"); await shot("uhr_laser_seite",base+Vector3(1.8,1.6,-1.6),base+Vector3(0,1.1,-0.4)); p._set_third_person(false)
	await frames(180); check(w.laser.empty or w.laser.battery<0.1,"Batterie leer"); click(&"fire",false); click(&"aim_weapon",false); await frames(20); check(not p.gear.fists.laser_aim and p.camera.fov>60.0,"wieder normal")

func locks() -> void:
	var found: Node3D = null; w.crime.force_mask(1); await until(func(): return w.crime.masked(1),400); hold(&"")
	for site in get_nodes_in_group("county_property"):
		if w.crime.viable(site) and str(site.get_meta("kind","")) in preload("res://property_profile.gd").HOMES and site.profile.difficulty>=2.6 and is_instance_valid(site.front_door) and not site.front_door.opened: found = site; break
	check(found!=null,"abgeschlossenes Haus"); if not found: return
	var gate: Node3D = found.front_door; var out: Vector3 = gate.global_basis.z*signf((gate.global_position-found.global_position).dot(gate.global_basis.z))
	p.teleport_on_foot(gate.global_position+out*2.4+Vector3.UP*0.95); await frames(60); look(gate.global_position+gate.global_basis.x*(gate.doorway_width*0.5-0.13)+Vector3.UP*0.9); await frames(6)
	check(w.security.is_locked(gate) and w.locks._locks.has(gate.action),"Schloss hängt an der Haustür"); await snap("schloss")
	var lock: Node3D = w.locks._locks[gate.action]; var at: Vector3 = Vector3.INF
	for body in lock.get_children():
		if at==Vector3.INF or body.global_position.distance_to(p.global_position)<at.distance_to(p.global_position): at = body.global_position
	var foe := person(p.global_position+out*5.0-Vector3.UP*0.9); var from: Vector3 = p.tracer_eye_origin(); foe.heard_until = -1.0
	w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,from,from.direction_to(at),&"pistol",0.0,false); await frames(3)
	check(not w.security.is_locked(gate) and not w.locks._locks.has(gate.action),"aufgeschossen"); check(foe.heard_until>w.clock.seconds() and foe.panic_until<=w.clock.seconds(),"Leute sehen nach, statt wegzulaufen"); await frames(8); await snap("schloss_faellt")
	# leise
	w.security._opened.erase(w.security._lock_key(gate,found)); await frames(60); foe.heard_until = -1.0; foe.search_origin = ""; check(w.locks._locks.has(gate.action),"wieder zu")
	w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,from,from.direction_to(at),&"pistol",0.0,true); await frames(3); check(not w.security.is_locked(gate) and foe.heard_until<w.clock.seconds(),"Schalldämpfer: niemand kommt")
	w.security._opened.erase(w.security._lock_key(gate,found)); await frames(60); hold(&"spy_watch"); w.laser.battery = 1.0; w.laser.empty = false; foe.heard_until = -1.0
	p.teleport_on_foot(at+out*1.3+Vector3.UP*0.05); await frames(20); look(at); click(&"aim_weapon",true); await frames(16); look(at); click(&"fire",true); await frames(30); await snap("schloss_laser")
	check(await until(func(): return not w.security.is_locked(gate),120) and foe.heard_until<w.clock.seconds(),"Laser brennt es lautlos durch"); click(&"fire",false); click(&"aim_weapon",false)
	check(w.market.price(&"suppressor")>=2000,"Schalldämpfer kostet $%d" % w.market.price(&"suppressor"))
	# Schrank
	for fixture in get_nodes_in_group("lockable"):
		if fixture.kind in ["safe","closet"] and w.security.is_locked(fixture) and fixture.is_visible_in_tree():
			p.teleport_on_foot(fixture.global_position+fixture.global_basis.z*1.6+Vector3.UP*0.95); await frames(50); look(fixture.to_global(Vector3(0.3,0.9,0.4))); await frames(4); check(w.locks._locks.has(fixture.action),"Schloss am %s" % fixture.kind); await snap("schrank"); break
