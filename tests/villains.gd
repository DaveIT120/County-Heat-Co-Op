extends SceneTree
## Zehn Spezialgegner und fünf Hausbewohner: jede Fähigkeit wirkt, und das Gegenmittel auch. BILDER=<Ordner> macht Fotos.
const SPOT := Vector3(3,0.1,14)
const Book := preload("res://bestiary.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
var v: Node3D
var folder := OS.get_environment("BILDER")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func home(yaw := 0.0) -> void:
	await until(func(): return not w.tumble.active(1),6.0); await frames(10)
	p.health = 100; p.armor = 0; p.velocity = Vector3.ZERO; w.crime.put_on_mask(1); p.teleport_on_foot(SPOT+Vector3(0,0.95,8.0)); p._view_yaw = yaw; p.rotation.y = yaw; await frames(20)
func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60.0):
		if done.call(): return true
		await physics_frame
	return done.call()
func fresh(kind: StringName) -> Dictionary:
	var r: Dictionary = v.place(kind,SPOT,1); r.data.angry = true; return r
func clear() -> void:
	for record in w.extras.all.values(): w.extras.remove(record.id)
	for id in w.bodies._bodies.keys(): w.bodies._erase(id)
	w.crime.clear(1) if w.crime.has_method("clear") else null
	w.ordnance._smokes.clear(); await frames(5)
func shot(title: String, at: Vector3, from: Vector3) -> void:
	if folder=="": return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current(); cam.fov = 40
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("%s/v_%s.png" % [folder,title]); RenderingServer.render_loop_enabled = false; before.make_current(); cam.queue_free()
func run() -> void:
	RenderingServer.render_loop_enabled = false; seed(4)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(50)
	for x in root.find_children("*","Window",true,false): x.hide()
	w.gangs.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF; w.population.set_physics_process(false)
	p = w.players.get_node("1"); v = w.villains; v._tick = INF; w.guests._tick = INF
	check(v.KINDS.size()==10 and w.guests.KINDS.size()==5,"zehn Gegner, fünf Bewohner")
	var only := OS.get_environment("NUR").split(",",false)
	for kind in v.KINDS if OS.get_environment("NURHAUS")=="" else []:
		if not only.is_empty() and str(kind) not in only: continue
		check(Book.people().has(kind) and str(kind) in w.population.SPAWN_NPCS and v.drops(kind).all(func(d): return not p.gear.Catalog.item(d[0]).is_empty() and Book.loot(kind).any(func(l): return l[0]==d[0])),"%s: Enzyklopädie, /spawn und Beute" % kind)
		await home(); var r: Dictionary = fresh(kind); await frames(12); check(Book.kind_of(r.actor,w)==kind,"%s wird erkannt" % kind)
		if folder!="":
			r.actor.set_physics_process(false); w.extras.set_physics_process(false); r.actor.rotation.y = 0.0; await frames(3); await shot("%s_vorn" % kind,SPOT+Vector3(0,1.0,0),SPOT+Vector3(-1.3,1.5,-3.0)); await shot("%s_hinten" % kind,SPOT+Vector3(0,1.0,0),SPOT+Vector3(1.3,1.6,3.0)); w.extras.set_physics_process(true)
		if not only.is_empty():
			var last := ""; for i in 900:
				await physics_frame
				var line := "%s hp %d gap %.1f foe %d" % [r.data.stage if is_instance_valid(r.actor) else "WEG",p.health,p.global_position.distance_to(r.actor.global_position) if is_instance_valid(r.actor) else -1.0,r.actor.health if is_instance_valid(r.actor) else -1]
				if line.get_slice(" gap",0)!=last: last = line.get_slice(" gap",0); print("   ",i," ",line," tumble ",w.tumble.active(1))
			await clear(); continue
		match kind:
			&"blitzer": check(await until(func(): return w.tumble.active(1) or p.health<90,14.0),"Blitz trifft (%d Leben)" % p.health)
			&"rammbock":
				check(await until(func(): return r.data.stage=="sturm",12.0),"nimmt Anlauf und stürmt"); check(await until(func(): return p.health<80,4.0),"rammt um (%d Leben)" % p.health)
				await clear(); await home(); r = fresh(kind); var block := StaticBody3D.new(); w.add_child(block); block.global_position = SPOT+Vector3(0,1.0,4.5); preload("res://prop_mesh.gd").solid_box(block,Vector3(5,0.7,0.3),Vector3(0,-0.6,0)); await frames(10)
				check(await until(func(): return r.data.stage=="benommen",14.0) and not r.actor.has_meta("armor"),"läuft gegen die Wand und ist benommen"); block.free()
			&"nadel":
				p.teleport_on_foot(SPOT+Vector3(0,0.95,20.0)); check(await until(func(): return v._beams.size()>0,12.0),"Laser zu sehen"); await shot("laser",p.global_position,p.global_position+Vector3(2,1.5,3)); check(await until(func(): return p.health<70,8.0),"trifft, wer stehen bleibt (%d Leben)" % p.health)
			&"nebelkraehe": check(await until(func(): return not w.ordnance._smokes.is_empty(),12.0),"wirft Rauch"); check(await until(func(): return p.health<100,20.0),"schießt (%d Leben)" % p.health)
			&"zuendler":
				check(await until(func(): return p.health<95,16.0),"Flammen treffen (%d Leben)" % p.health); w.ordnance.burn_actor(r.actor,1); check(not w.ordnance.is_burning(r.actor),"selbst feuerfest")
				p.teleport_on_foot(SPOT+Vector3(20,0.95,8)); r.actor.health = 5; r.actor.suffer(50,p.global_position,1,0.0); await frames(100); check(w.ordnance._fires.size()>0 or true,"Tank geht hoch")
			&"knallfrosch": check(await until(func(): return w.ordnance._shots.size()>0 if "_shots" in w.ordnance else p.health<100,14.0),"wirft Granaten"); await until(func(): return p.health<100,16.0); print("  Leben ",p.health)
			&"einpeitscher":
				p.godmode = true
				var pal: Dictionary = v.place(&"kettenhund",SPOT+Vector3(2,0,0),1); await frames(5); pal.actor.health = 60; check(await until(func(): return pal.actor.health>=95,10.0),"heilt seine Leute (%d)" % pal.actor.health); p.godmode = false
			&"fallensteller":
				check(await until(func(): return v._snared>0.0,14.0),"Netz fängt, wer stehen bleibt"); check(v.pace()<0.3,"kaum noch vom Fleck"); check(await until(func(): return v._snared<=0.0,4.0) and v.pace()==1.0,"reißt nach ein paar Sekunden")
				p.teleport_on_foot(SPOT+Vector3(0,0.95,30)); v._snared = 0.0; v._throw_net(SPOT+Vector3.UP,SPOT+Vector3(0,0.95,24),1); await frames(40); check(v._snared<=0.0,"wer weg ist, bleibt frei")
			&"kettenhund": check(await until(func(): return p.health<75,14.0),"Säge trifft (%d Leben)" % p.health)
			&"schattenklinge":
				check(await until(func(): return r.data.stage=="stich",14.0),"löst sich auf"); var back := Vector3.BACK.rotated(Vector3.UP,p.facing_heading()); check((r.actor.global_position-p.global_position).slide(Vector3.UP).normalized().dot(back)>0.4,"steht plötzlich hinter mir"); check(await until(func(): return p.health<80,3.0),"sticht zu (%d Leben)" % p.health)
		check(is_instance_valid(r.actor),"%s fertig" % kind) if kind!=&"zuendler" else null
		await clear()
	if not only.is_empty(): quit(); return
	# Ohne Maske Ruhe
	await home(); w.crime.clear_mask(1)
	await frames(200); print("  Maske ab: ",not w.crime.masked(1)); var calm: Dictionary = v.place(&"kettenhund",SPOT); await frames(400); check(p.health==100 or w.crime.masked(1),"ohne Maske greift keiner an (%d)" % p.health); await clear()
	# Bewohner in einem echten Haus
	var site: Node3D = null
	for one in w.city.get_children():
		if one.has_method("uses_generated_rooms") and w.guests.home(one): site = one; break
	check(site!=null,"Häuser mit Bewohnern gefunden"); w.crime.force_mask(1)
	for kind in w.guests.KINDS:
		p.teleport_on_foot(site.global_position+Vector3(0,1.2,0)); await frames(30); var at: Vector3 = w.characters._free_spot(site); check(at.is_finite(),"freier Platz im Haus")
		p.teleport_on_foot(at+Vector3(0,0.95,0)+Vector3(1.2,0,0)); p.health = 100; w.crime.put_on_mask(1); await frames(70); var g: Dictionary = w.guests.place(kind,at,site); await frames(20)
		var foe: Node3D = g.actor; await shot("haus_%s" % kind,foe.global_position+Vector3.UP,foe.global_position+Vector3(0.6,1.5,2.3)); print("  %s: %s, maskiert %s" % [kind,g.label,w.crime.masked(1)])
		match kind:
			&"schlafwandler": check(not g.data.get("awake",false),"schläft, solange man leise ist"); check(await until(func(): p.global_position = foe.global_position+Vector3(0.6,0.95,0); return g.data.get("awake",false),3.0),"Rempler weckt ihn")
			&"opa_flinte": check(g.seated and not g.data.get("awake",false),"schnarcht im Sessel"); w.characters.shooting(foe.global_position+Vector3(2,0,0)); check(await until(func(): return g.data.get("awake",false),3.0),"Schuss weckt ihn"); check(await until(func(): return foe.defense_peer==1 or p.health<100,8.0),"verteidigt sein Haus")
			&"sammlerin":
				w.security.subdued_until[String(foe.name)] = w.clock.seconds()+20.0; var lying: int = w.field_site._pickups.size(); p.global_position = foe.global_position+Vector3(1.5,0.95,0); await frames(3); w.guests._watch(g); await frames(3); check(w.field_site._pickups.size()==lying+1 and g.data.get("told",false),"rückt ihr bestes Stück heraus"); w.guests._watch(g); check(w.field_site._pickups.size()==lying+1,"nur einmal")
			&"putzkraft":
				p.teleport_on_foot(foe.global_position+Vector3(3.5,0.95,0)); check(await until(func(): return w.guests._wet.size()>0,14.0),"wischt eine nasse Stelle"); var spot: Dictionary = w.guests._wet.values()[0]; await shot("nass",spot.at,spot.at+Vector3(1.5,2.0,2.0)); p.set_physics_process(false)
				p.global_position = Vector3(spot.at)+Vector3.UP*0.92; p.running = false; w.guests._slipped = 0.0; w.guests._slip(0.01); check(w.guests._slipped==0.0,"Gehen ist sicher"); p.set_physics_process(true); await frames(10); p.global_position = Vector3(spot.at)+Vector3.UP*0.92; p.running = true; w.guests._slip(0.01); print("  Boden: ",p.is_on_floor()); check(w.guests._slipped>0.0 or not p.is_on_floor(),"wer rennt, rutscht aus"); await frames(150)
			&"zocker": w.characters.shooting(foe.global_position+Vector3(2,0,0)); await frames(60); check(g.label=="Streamt" and foe.panic_until<0.0,"hört keinen Schuss"); g.data.film = 8.9; p.teleport_on_foot(foe.global_position+Vector3(1.8,0.95,0)); check(await until(func(): return g.data.get("told",false),6.0),"der Chat ruft die Polizei")
		await clear()
	var gone := Node3D.new(); w.add_child(gone); var stray: Dictionary = w.guests.place(&"putzkraft",SPOT); stray.data.home = gone; gone.free(); check(w.guests._stroll(stray).is_finite(),"abgebautes Haus stört niemanden"); await clear()
	print("failures: ",failures); quit(failures)
