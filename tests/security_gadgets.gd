extends SceneTree
## Dreizehn Sicherheitsgeräte: Verteilung, Auslöser, Gegenmittel, Schaden; dazu die neuen Regeln der Lüftung.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var g: Node3D
var s: Node3D
var site: Node3D
const Plan := preload("res://vent_plan.gd")
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok and site: print("   ",p.health," Sterne ",w.crime.wanted(1)," maskiert ",w.crime.masked(1)," ",g.alerts," Ort ",site.to_local(p.global_position)," ",s._suspicion," geräte ",g._near(p).map(func(d): return [d.kind,g.active(d),d.node.to_local(p.global_position)]))
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if test.call(): return true
		await physics_frame
	return test.call()
func calm() -> void:
	w.crime._state(1).stars = 0; w.crime._state(1).next_dispatch = 1e9; w.crime.put_on_mask(1); s._suspicion.clear(); s._alarms.clear(); g.alerts.clear(); g._next.clear(); p.health = 100
	for key in s._disabled.keys():
		if not (s._devices.has(key) and s._devices[key].kind in ["camera","laser"]): s._disabled.erase(key)
	for list in g._floors():
		for data in list:
			if data.has("shot_target"): data.shot_target.collision_layer = 16
func alarm() -> void:
	w.crime.alarm(1,p.global_position); w.crime._state(1).next_dispatch = 1e9; w.population._pending_units.clear()
func wanted() -> bool: return w.crime.wanted(1)>0
## Nur dieses Gerät aufbauen; das erste Haus mit Platz dafür. Der Spieler steht noch weit weg.
func bring(kind: StringName) -> Dictionary:
	g.only = [kind]
	for old in s._installed.keys(): s._remove_security(old)
	calm()
	for candidate in w.city.buildings:
		if not candidate.has_method("uses_generated_rooms") or not candidate.uses_generated_rooms() or candidate.profile.difficulty<6.0 or not w.crime.viable(candidate) or candidate.has_meta("stash_tier"): continue
		if g.choose(candidate,0,candidate.generated_floor(0)).is_empty(): continue
		site = candidate; break
	if not site: return {}
	p.teleport_on_foot(site.to_global(Vector3(0,1.0,site.footprint.y*0.5+4.0)))
	await until(func(): return s._installed.has(site) and s._installed[site].has(0),4.0)
	for actor in s._staff.values(): actor.global_position.y -= 200.0; actor.set_process(false); actor.set_physics_process(false)
	for camera in s._installed[site][0].cameras: s._disabled[camera.get_meta("action")] = INF
	if s._installed[site][0].laser: s._disabled[s._installed[site][0].laser.get_meta("action")] = INF
	var list: Array = s._installed[site][0].gadgets
	return {} if list.is_empty() else list[0]
func at(data: Dictionary, x: float, z: float, high := 0.95) -> void:
	p.teleport_on_foot(data.node.to_global(Vector3(x,high,z)))
func picture(data: Dictionary, title: String, from := Vector3(1.2,1.5,-3.0), look := Vector3(0,1.3,0)) -> void:
	if not shots: return
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 75
	cam.look_at_from_position(data.node.to_global(from),data.node.to_global(look)); cam.make_current(); p.hide()
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/g_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); p.show(); p.camera.make_current()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false
	seed(3); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.map_movement = true; s = w.security; g = s.gadgets
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.alleys._tick = INF; w.events._wait = INF; w.vents._flank = INF; w.villains._tick = INF; w.fbi._wait = INF
	w.crime.put_on_mask(1); w.population.set_physics_process(false)
	# Verteilung über die Stadt
	var count := {}; var most := 0; var easy := 0; var same := true; var houses := 0
	for candidate in w.city.buildings:
		if not candidate.has_method("uses_generated_rooms") or not candidate.uses_generated_rooms(): continue
		houses += 1; var layout: Dictionary = candidate.generated_floor(0)
		var list: Array = g.choose(candidate,0,layout); most = maxi(most,list.size())
		if candidate.profile.difficulty<2.8: easy += list.size()
		same = same and str(list)==str(g.choose(candidate,0,layout))
		for data in list: count[data.kind] = int(count.get(data.kind,0))+1
	print("  ",houses," Häuser: ",count," höchstens ",most)
	check(g.KINDS.size()==13 and count.size()==13,"alle 13 Geräte kommen in der Stadt vor"); check(most<=4 and easy==0,"höchstens vier je Etage, leichte Häuser ohne"); check(same,"überall gleich verteilt")
	# Alle aufbauen und einzeln prüfen
	var d := await bring(&"tripwire"); check(not d.is_empty(),"Stolperdraht hängt"); await picture(d,"tripwire")
	at(d,0,-1.6); await frames(20); check(s._device_active(d.node),"noch heil"); at(d,0,-0.5); await frames(6); check(not s._device_active(d.node) and not wanted(),"reißt ohne Alarm")
	calm(); w.power.out[String(site.name)] = 1; check(s._device_active(d.node),"Draht braucht keinen Strom"); w.power.out.clear()
	d = await bring(&"microphone"); check(not d.is_empty(),"Geräuschmelder hängt"); at(d,0,-1.5); await frames(20); await picture(d,"microphone")
	for i in 12: s.hear(p.global_position,2.8,1); await frames(24)
	check(not wanted(),"Gehen ist leise genug"); for i in 5: s.hear(p.global_position,7.0,1); await frames(24)
	check(wanted(),"Rennen löst aus")
	calm(); w.power.out[String(site.name)] = 1; for i in 6: s.hear(p.global_position,7.0,1); await frames(24)
	check(not wanted(),"ohne Strom taub"); w.power.out.clear()
	d = await bring(&"motion"); check(not d.is_empty(),"Bewegungsmelder hängt"); await picture(d,"motion",Vector3(0.6,1.7,-1.6),Vector3(0,1.8,0))
	for speed in [2.8,6.0]:
		calm(); at(d,-0.9,-1.7); await frames(40)
		for i in 150:
			p.global_position = d.node.to_global(Vector3(pingpong(i*speed/60.0,1.8)-0.9,0.95,-1.7)); p.velocity = Vector3.ZERO; await physics_frame
		check(wanted()==(speed>4.0),"Tempo %.1f: %s" % [speed,"Alarm" if speed>4.0 else "unbemerkt"])
	d = await bring(&"plate"); check(not d.is_empty(),"Druckplatte liegt"); await picture(d,"plate",Vector3(1.0,1.6,-2.6),Vector3(0,0.2,-0.4))
	for i in 20: p.global_position = d.node.to_global(Vector3(0,1.25,-0.62)); p.velocity = Vector3.ZERO; await physics_frame
	check(not wanted(),"darüber springen geht"); at(d,0,-0.62); await frames(20); check(wanted(),"drauftreten löst aus")
	d = await bring(&"dome"); check(not d.is_empty(),"Rundumkamera hängt"); at(d,0.6,1.0); await frames(20); await picture(d,"dome",Vector3(1.4,1.6,1.9),Vector3(0,1.4,0)); check(await until(wanted,4.0),"sieht auch hinter sich")
	calm(); check(s.damage_camera(s._devices[d.action].shot_target),"lässt sich abschießen"); await frames(200); check(not wanted() and "zerstört" in s.device_prompt(d.action),"zerschossen sieht sie nichts mehr")
	d = await bring(&"blinker"); check(not d.is_empty(),"Taktlaser hängt"); await until(func(): return g._pulse(d,w.clock.seconds()),4.0); await frames(14); await picture(d,"blinker")
	await until(func(): return not g._pulse(d,w.clock.seconds()),5.0); at(d,0,-0.13); await frames(50); check(not wanted(),"in der Pause kommt man durch"); at(d,0,-1.5)
	await until(func(): return g._pulse(d,w.clock.seconds()),5.0); await frames(20); at(d,0,-0.13); await frames(12); check(wanted(),"sonst Alarm")
	d = await bring(&"shock"); check(not d.is_empty(),"Stromgitter liegt"); await until(func(): return g._pulse(d,w.clock.seconds()),4.0); await frames(14); await picture(d,"shock",Vector3(1.0,1.6,-2.6),Vector3(0,0.2,-0.4)); await until(func(): return not g._pulse(d,w.clock.seconds()),5.0); at(d,0,-0.65); await frames(40); check(p.health==100,"ohne Strom harmlos")
	await until(func(): return g._pulse(d,w.clock.seconds()),5.0); at(d,0,-0.65); await frames(10); check(p.health<100 and not wanted(),"unter Strom tut es weh (%d)" % p.health); await frames(300)
	# Nach dem Alarm
	d = await bring(&"siren"); check(not d.is_empty(),"Sirene hängt"); await picture(d,"siren",Vector3(0.6,1.7,-1.6),Vector3(0,1.8,0)); at(d,0,-1.4); await frames(10); check(g.alerts.is_empty(),"ohne Sterne still"); alarm(); await frames(200); w.crime._state(1).last_seen = 0.0; await frames(150); check(w.crime._state(1).last_seen>1.0,"verrät den Ort")
	s._disable_device(d.action,INF); await frames(10); w.crime._state(1).last_seen = 0.0; await frames(200); check(w.crime._state(1).last_seen<1.0,"abgeschossen schweigt sie")
	d = await bring(&"fogger"); check(not d.is_empty(),"Nebelkanone hängt"); at(d,0.8,0.8); w.ordnance._smokes.clear(); alarm(); check(await until(func(): return w.ordnance._smokes.size()==1,6.0),"nebelt einmal"); await frames(240); await picture(d,"fogger",Vector3(1.4,1.6,2.4)); check(w.ordnance._smokes.size()==1 and w.ordnance.smoked(d.node.global_position+Vector3(-3,1.3,0),d.node.global_position+Vector3(3,1.3,0)),"Nebel nimmt die Sicht")
	d = await bring(&"shutter"); check(not d.is_empty(),"Rollgitter hängt"); at(d,0,-1.9); alarm(); check(await until(func(): return d.shut>=1.0,5.0) and d.wall.collision_layer==1,"schließt nach dem Alarm"); await frames(20); await picture(d,"shutter",Vector3(1.0,1.6,-2.6),Vector3(0,1.2,0)); s._disable_device(d.action,w.clock.seconds()+55.0); check(await until(func(): return d.shut<=0.0,3.0) and d.wall.collision_layer==0,"Kasten öffnet es")
	calm(); await frames(400); at(d,0,-0.17); alarm(); await frames(200); check(d.shut<0.9,"klemmt niemanden ein"); at(d,0,-1.9); check(await until(func(): return d.shut>=1.0,4.0),"schließt danach"); g.alerts[String(site.name)].since = w.clock.seconds()-22.0; check(await until(func(): return d.shut<=0.0,3.0),"geht von selbst wieder auf")
	d = await bring(&"drone"); check(not d.is_empty(),"Drohne fliegt"); var from: Vector3 = d.head.global_position; await frames(120); check(d.head.global_position.distance_to(from)>1.0,"dreht ihre Runde"); await picture(d,"drone",d.head.position+d.head.basis*Vector3(0.5,0.25,-1.1),d.head.position)
	for i in 240:
		p.global_position = d.head.global_position-d.head.global_basis.z*2.2-Vector3.UP*1.1; p.velocity = Vector3.ZERO; await physics_frame
		if wanted(): break
	check(wanted(),"sieht nach vorn"); calm(); s._disable_device(d.action,INF); await frames(60); check(d.head.position.y<0.3,"fällt herunter")
	d = await bring(&"gas"); check(not d.is_empty(),"Gasdüse hängt"); at(d,0.7,0.5); alarm(); await frames(120); check(p.health==100,"erst die Vorwarnung"); await frames(200); await picture(d,"gas",Vector3(1.8,1.7,2.4),Vector3(0,0.8,0)); check(p.health<100,"dann Reizgas (%d)" % p.health)
	d = await bring(&"turret"); check(not d.is_empty(),"Selbstschussanlage hängt"); at(d,0.4,2.0); await frames(120); check(p.health==100,"schießt nicht ohne Alarm"); alarm(); await frames(110); await picture(d,"turret",Vector3(1.4,1.5,1.9),Vector3(0,2.0,0)); check(await until(func(): return p.health<100,8.0),"schießt nach dem Alarm (%d)" % p.health)
	p.health = 100; p.godmode = false; var start: float = w.clock.seconds(); await until(func(): return p.health<=40,20.0); print("  60 Leben in %.1f s" % (w.clock.seconds()-start)); check(w.clock.seconds()-start>3.0,"lässt Zeit für Deckung")
	s._disable_device(d.action,INF); p.health = 100; await frames(240); check(p.health==100,"zerschossen bleibt sie still")
	calm(); p.godmode = true
	# Kasten: anvisierbar und trennbar
	check(s._devices[d.action].cable.get_meta("interaction")==d.action and "lahmlegen" in s.device_prompt(d.action),"Schaltkasten hat eine Aktion"); p.teleport_on_foot(s._devices[d.action].cable.global_position+Vector3.UP*0.1); await frames(3); s.begin_timed(d.action); await frames(70); g._finish_game(d.action,true,1,false); check(await until(func(): return not s._device_active(d.node),4.0),"Kasten trennt"); w._show_panel(null)
	g.only = []
	print("failures: %d" % failures); quit(failures)
