extends SceneTree
## Zwei Spieler in der Anlage: gleicher Grundriss, Türen, Kreaturen, Durchsagen, Tod des einen, Flucht des anderen. "-- host" / "-- guest", CREW_TEST_DIR.
var failures := 0
var network := ENetMultiplayerPeer.new()
var dir := OS.get_environment("CREW_TEST_DIR")
var who := "host" if "host" in OS.get_cmdline_user_args() else "guest"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func until(condition: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		await process_frame
	return false
func meet(step: String) -> void:
	FileAccess.open(dir.path_join("%s_%s" % [step,who]),FileAccess.WRITE).store_line("x")
	if not await until(func(): return FileAccess.file_exists(dir.path_join("%s_%s" % [step,"guest" if who=="host" else "host"])),80.0): check(false,"Treffpunkt %s" % step)
func share(name: String, value: Variant) -> void: FileAccess.open(dir.path_join(name+"_"+who),FileAccess.WRITE).store_string(str(value))
func other(name: String) -> String: return FileAccess.get_file_as_string(dir.path_join(name+"_"+("guest" if who=="host" else "host")))
func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w); current_scene = w
	var mp := root.get_multiplayer()
	mp.connected_to_server.disconnect(w._connected); mp.peer_connected.disconnect(w._configure_link)
	var host := who=="host"
	if host: network.create_server(27991,1); mp.multiplayer_peer = network
	await meet("start")
	if host: await until(func(): return not mp.get_peers().is_empty(),60.0)
	else:
		network.create_client("127.0.0.1",27991); mp.multiplayer_peer = network
		await until(func(): return network.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED)
	var mate: int = mp.get_peers()[0] if host else 1
	w.motion_peer = mate
	for id in [mp.get_unique_id(),mate]: w.players.add_child(w._make_player(id))
	w.in_game = true; w._show_panel(null)
	var p: CharacterBody3D = w.players.get_node(str(mp.get_unique_id())); p.map_movement = true; p.godmode = true; var f: Node3D = w.facility
	await create_timer(1.5).timeout
	w.population.road_traffic.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.fbi._wait = INF
	if host: f.enter(p); await create_timer(1.0).timeout
	await meet("drin1")
	if not host: f.enter(p)
	check(await until(func(): return f.here==1,20.0),"in der Zelle"); await create_timer(2.0).timeout
	share("karte",[f.run.seed,f.plan(1).cells.size(),hash(f.plan(1).cells),f.plan(1).doors.size()]); await meet("plan"); check(other("karte")==str([f.run.seed,f.plan(1).cells.size(),hash(f.plan(1).cells),f.plan(1).doors.size()]),"gleicher Grundriss auf beiden Seiten")
	if host: f.crew.clear(); f._events.clear(); f.open_door(1,f.plan(1).doors[0].id,""); f.crew.object("096",1,f.plan(1).place(f.plan(1)._near_floor(f.plan(1).rooms[0].get_center()))); f.announce("unit",{"pick":20})
	check(await until(func(): return f.is_open(1,f.plan(1).doors[0].id)),"Tür auf beiden Seiten offen"); check(await until(func(): return w.extras.of(&"anlage_objekt").size()==1),"Kreatur auf beiden Seiten"); check(await until(func(): return "Nine-Tailed" in f.horror._call.text or "stumm" in f.run.twists,14.0),"Durchsage auf beiden Seiten")
	await meet("tuer")
	if not host:
		var knob: Dictionary = f.plan(1).doors.filter(func(d): return d.kind=="knopf" and not f.is_open(1,d.id))[0]; f._place(p,1,f.plan(1).place(knob.cell)-Vector3(knob.way.x,0,knob.way.y)*1.5+Vector3.UP*0.95,0.0); await create_timer(1.0).timeout; f.act(p,"knob/%d" % knob.id); check(await until(func(): return f.is_open(1,knob.id),6.0),"Gast drückt den Türknopf"); f.act(p,"knob/%d" % knob.id); check(await until(func(): return not f.is_open(1,knob.id),6.0),"und macht wieder zu")
	await meet("knopf")
	# Wache fesselt den Gast, der reißt sich los
	if host:
		f.crew.clear(); f.run.breach = f.now()-60.0; f.run.twists = []; f._share(); await create_timer(0.5).timeout
		var mate_body: CharacterBody3D = w.players.get_node(str(mate)); var site: Object = f.plan(1); var guard: Dictionary = f.crew.guard(1,site.place(site.somewhere(site.cell_of(mate_body.global_position),1,3)))
		check(await until(func(): return f.rope.holds(mate),35.0),"Gast wird gefesselt"); check(await until(func(): return not f.rope.holds(mate),25.0),"und reißt sich los"); f.crew.clear()
	else:
		check(await until(func(): return f.rope._need>0 and f.rope.holds(mp.get_unique_id()),40.0),"Seil kommt beim Gast an"); await create_timer(1.0).timeout
		for i in 60:
			if f.rope._need<=0: break
			f.rope.press(); await create_timer(0.08).timeout
		check(await until(func(): return f.rope._need<=0,5.0),"Gast ist wieder frei")
	await meet("seil")
	# Neue Kreaturen: Eis, Größe, Fangstrahl, Behälter, Fieber und Traum kommen beim Gast an
	if host:
		f.crew.clear(); var spot: Vector3 = f.plan(1).place(f.plan(1)._near_floor(f.plan(1).rooms[0].get_center())); var core: Dictionary = f.crew.object("009",1,spot); f.crew.breeds.grow(core,1.3); f.perils.infect(mate,"008"); f.perils.tell(&"_crate",[spot,"457","#f4fbff"]); check(await until(func(): return f.perils.ice.size()>=4,20.0),"Eis wächst")
	else:
		check(await until(func(): return f.perils.ice.size()>=4,25.0),"Gast sieht das Eis"); check(f.perils._sizes.values().has(1.3),"Gast kennt die Größe"); check(f.perils._crates.size()==1,"Behälter beim Gast"); check(f.perils._sick=="008","Gast ist gebissen"); p.health = 50; await create_timer(0.3).timeout; p.health = 80; check(await until(func(): return f.perils._sick=="",4.0),"Gast heilt sich")
	await meet("eis")
	if host: check(await until(func(): return not f.perils._ill.has(mate),5.0),"Host weiß von der Heilung"); f.perils.dream(mate,f.plan(1).place(f.plan(1).spots.spawn[1]),1)
	else: check(await until(func(): return f.perils._dream>0.0,6.0),"Gast träumt"); check(await until(func(): return f.perils._dream<=0.0 and not f._busy,20.0),"und wacht auf")
	await meet("traum")
	# Sprengkopf und Blitzwerfer vom Gast aus
	if host:
		check(await until(func(): return f.run.armed,20.0) and f.run.by=="spieler","Gast macht den Sprengkopf scharf"); await create_timer(1.5).timeout; f.set_armed(false,"rat"); await meet("bombe")
		var low: Object = f.plan(2); var big: Dictionary = f.crew.object("682",2,low.place(low.spots.storm+Vector2i(-1,-2))); big.data.frozen = INF; await create_timer(0.5).timeout; var life: int = big.actor.health; await meet("ziel"); check(await until(func(): return big.actor.health<life-500,15.0),"Blitze des Gasts treffen beim Host (%d von %d)" % [big.actor.health,life]); f.crew.clear()
	else:
		var low: Object = f.plan(2); f._place(p,2,low.place(low.spots.storm+Vector2i(0,1))+Vector3.UP*0.95,0.0); p.input_enabled = true
		check(await until(func(): return w.field_site._pickups.values().any(func(x): return is_instance_valid(x) and x.item==&"arc_thrower" and x.global_position.distance_to(low.place(low.spots.storm))<1.5),12.0),"Gast sieht den Blitzwerfer liegen"); f._place(p,2,low.place(low.spots.warhead)+Vector3.UP*0.95,0.0); await create_timer(0.3).timeout; f.act(p,"arm"); check(await until(func(): return f.run.armed and f.run.nuke-f.now()<91.0,6.0),"Zünder läuft beim Gast"); await meet("bombe"); check(await until(func(): return not f.run.armed,6.0),"und ist wieder aus")
		await meet("ziel"); p.gear.receive_stack(&"arc_thrower",1,{"loaded":3,"parts":p.gear.Catalog.factory_parts(&"arc_thrower")}); p.gear.equip_weapon(&"arc_thrower"); f._place(p,2,low.place(low.spots.storm+Vector2i(0,1))+Vector3.UP*0.95,0.0); await create_timer(1.5).timeout
		var to: Vector3 = low.place(low.spots.storm+Vector2i(-1,-2))+Vector3.UP*0.9-p.camera.global_position; p._view_yaw = atan2(-to.x,-to.z); p.camera.rotation.x = atan2(to.y,Vector2(to.x,to.z).length()); await create_timer(0.1).timeout; Input.action_press("fire"); await create_timer(4.0).timeout; Input.action_release("fire"); f._place(p,1,f.plan(1).place(f.plan(1).spots.spawn[1])+Vector3.UP*0.95,0.0)
	await meet("blitz")
	if host: f.perils.tell(&"_melt",[f.perils.ice.keys()])
	if host: f.crew.clear(); f.effect(mate,"kopf",3.0); f.drag_under(mate,f.plan(1).place(f.plan(1).spots.spawn[0]),5)
	else: check(await until(func(): return f.horror._flip>0.0,8.0),"Wirkung trifft den Gast"); await create_timer(3.0).timeout; p.godmode = false; p.health = 5; p.apply_damage(500,p.global_position); await until(func(): return f.again.visible,5.0); var same: int = f.run.id; f.again.choose("nochmal"); check(await until(func(): return p.health>0 and f.here==1 and p.input_enabled,15.0) and f.run.id==same,"Gast: Nochmal bringt ihn zurück in denselben Ausbruch"); await until(func(): return not p.invulnerable(),15.0); p.health = 5; p.apply_damage(500,p.global_position); await until(func(): return f.again.visible,5.0); f.again.choose("heim"); check(await until(func(): return f.here==0 and p.health>0,20.0),"Gast stirbt und wacht draußen auf")
	await meet("tot")
	if host:
		check(await until(func(): return f.inside().size()==1,8.0) and f.run.on,"Durchgang läuft für den anderen weiter"); f._escape(p,"manhole"); check(await until(func(): return f.here==0,10.0),"Host entkommt"); check(await until(func(): return not f.run.on,16.0),"danach ist Schluss")
	else: check(await until(func(): return not f.run.on,30.0),"Ende kommt beim Gast an")
	await meet("ende"); await create_timer(0.5).timeout; print("failures: ",failures); quit(failures)
