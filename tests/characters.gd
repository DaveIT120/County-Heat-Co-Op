extends SceneTree
## Zivilisten mit Eigenheiten: Held, Taser, Influencer, Reicher, Betrunkener, Oma, Dieb, Nerd. Mit -- shots: Bilder.
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
var c: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if not shots: return
	var cam: Camera3D = null
	var before := root.get_camera_3d()
	if from.is_finite():
		cam = Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	if cam: cam.queue_free(); before.make_current()
func clear() -> void:
	for id in w.extras.all.keys(): w.extras.remove(id)
	await frames(3)
func fresh(at: Vector3) -> void:
	while w.tumble.active(1): await physics_frame
	p.teleport_on_foot(at+Vector3.UP*0.95); p.health = 100; p._reset_body_health(); await frames(20)
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	seed(9)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	w.clock.set_period("day")
	p = w.players.get_node("1"); c = w.characters
	await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	c._cast_tick = INF
	var moods := {}
	for i in 600:
		var n := Node.new(); n.name = "R%d" % i; moods[c.mood_of(n)] = moods.get(c.mood_of(n),0)+1; n.free()
	check(moods.size()==c.MOODS.size(),"alle Launen kommen vor %s" % moods)
	# Freie Fläche
	var S: Vector3 = w.population._ground(Vector2(-960,-420))
	var state: Dictionary = w.crime._state(1)
	# Held
	await fresh(S)
	state.masked = true
	var hero: Dictionary = c.place(&"hero",S+Vector3(0,0,-6),{"taser":false}); hero.actor.rotation.y = PI
	check(await until(func(): return hero.data.phase=="fight",300),"Held greift Maskierten an")
	check(await until(func(): return p.health<100,500),"und schlägt zu (%d)" % p.health)
	await shot("held",hero.actor.global_position+Vector3(2.4,1.7,2.0),hero.actor.global_position+Vector3.UP*1.1)
	p.gear.receive_stack(&"pistol",1,{}); p.gear.equip_weapon(&"pistol")
	check(await until(func(): return hero.data.phase=="scared",200),"mit Waffe in der Hand rennt er weg")
	var gap: float = hero.actor.global_position.distance_to(p.global_position)
	await frames(200)
	check(hero.actor.global_position.distance_to(p.global_position)>gap+5.0,"ist weit weg")
	check(await until(func(): return hero.data.get("called",false),1200) and hero.actor.call_progress>=0.0,"und ruft in Sicherheit die Polizei")
	await clear(); w.crime.drop_calls(1); state.stars = 0; state.masked = true; p.gear.set_equipped(false)
	# Taser
	await fresh(S)
	hero = c.place(&"hero",S+Vector3(0,0,-5),{"taser":true}); hero.actor.rotation.y = PI
	check(await until(func(): return w.tumble.active(1),400),"Taser haut den Spieler um")
	await clear(); state.masked = false
	# Influencer
	await fresh(S)
	var star: Dictionary = c.place(&"influencer",S+Vector3(0,0,-9)); star.actor.rotation.y = PI
	await frames(60); p.teleport_on_foot(S+Vector3(14,0.95,0)); await frames(400)
	check(star.actor.global_position.distance_to(p.global_position)<6.0,"Influencer läuft hinterher (%.1f)" % star.actor.global_position.distance_to(p.global_position))
	await shot("influencer",star.actor.global_position+Vector3(2,1.7,2.2),star.actor.global_position+Vector3.UP*1.3)
	state.masked = true
	check(await until(func(): return w.crime.wanted(1)>0,900),"filmt Maskierte und verrät sie")
	await clear(); state.stars = 0; state.masked = false; w.crime.drop_calls(1)
	# Influencer und Schießerei: erst filmend hin, ganz nah der Schock, dann nichts wie weg
	await fresh(S+Vector3(60,0,0))
	star = c.place(&"influencer",S+Vector3(0,0,-28)); star.actor.rotation.y = PI
	await frames(20)
	var bang := S+Vector3(0,1.2,0)
	var begin: float = star.actor.global_position.distance_to(bang)
	var lines := {}
	var nearest := begin
	var filmed := false
	for i in 900:
		if i%40==0: w.population.gunshot(bang,1)
		await physics_frame
		nearest = minf(nearest,star.actor.global_position.distance_to(bang))
		filmed = filmed or star.label=="Filmt"
		if star.data.has("panic"): break
	check(filmed and star.data.has("panic") and nearest<c.REAL_SHOTS+0.5 and nearest>4.0,"Influencer läuft filmend zur Schießerei und merkt es bei %.1f m (Start %.0f m)" % [nearest,begin])
	check(star.label=="Erstarrt" or float(star.data.shock)>w.clock.seconds(),"kurz erstarrt")
	for i in 420:
		if i%40==0: w.population.gunshot(bang,1)
		await physics_frame
	check(not is_instance_valid(star.actor) or star.actor.global_position.distance_to(bang)>nearest+8.0,"dann rennt er um sein Leben (%.1f m)" % (star.actor.global_position.distance_to(bang) if is_instance_valid(star.actor) else 99.0))
	await clear(); c._shots.clear()
	# Dieb
	await fresh(S); w.market._publish(1,{"money":1000,"xp":0})
	var thief: Dictionary = c.place(&"thief",S+Vector3(0,0,-8)); thief.actor.rotation.y = PI
	check(await until(func(): return int(thief.data.loot)>0,700),"Dieb klaut Geld ($%d)" % w.market.account(1).money)
	thief.actor.suffer(20,p.global_position,1); await frames(5)
	check(w.market.account(1).money==1000,"nach einem Schlag gibt er es zurück")
	await clear()
	# Reicher mit Leibwächter
	await fresh(S)
	var rich: Dictionary = c.place(&"rich",S+Vector3(0,0,-9))
	await frames(40)
	var guards: Array = w.extras.of(&"bodyguard")
	check(guards.size()>=1,"Leibwächter dabei: %d" % guards.size())
	await shot("reich",rich.actor.global_position+Vector3(2.6,1.8,3.2),rich.actor.global_position+Vector3.UP)
	rich.actor.suffer(9999,p.global_position,1)
	check(await until(func(): return guards[0].actor.defense_peer==1,240),"Leibwächter schlägt zurück")
	var cash := 0
	for item in w.field_site._pickups.values(): cash += int(item.item==&"cash_bundle")
	check(cash>0,"lässt Geld fallen")
	await clear()
	# Oma und Betrunkener
	await fresh(S); state.masked = true
	var oma: Dictionary = c.place(&"granny",S+Vector3(0,0,-5)); oma.actor.rotation.y = PI
	check(await until(func(): return p.health<100,700),"Oma haut mit der Handtasche (%d)" % p.health)
	await clear(); state.masked = false; await fresh(S)
	var drunk: Dictionary = c.place(&"drunk",S+Vector3(0,0,-5)); drunk.data.hugged = 0.0
	check(await until(func(): return w.tumble.active(1),900),"Betrunkener umarmt etwas zu fest")
	await clear(); await fresh(S)
	# Nerd
	var site: Node3D = null
	for home in w.city.residences:
		if c._nerd_home(home): site = home; break
	p.teleport_on_foot(site.front_door.to_global(Vector3(0,0.95,-1.5))); await frames(60)
	c._nerd_done.clear(); if not c._nerds.has(str(site.name)): check(c.setup_nerd(site),"Nerd zieht ein")
	var home: Dictionary = c._nerds[str(site.name)]
	await frames(60)
	check(home.on and c.watchers().size()==3,"zwei Kameras und Drohne laufen")
	var from: Vector3 = home.drone.global_position
	await frames(600)
	check(home.drone.global_position.distance_to(from)>0.8 or not home.path.is_empty(),"Drohne fährt herum")
	await shot("nerd",home.root.to_global(Vector3(1.7,1.7,1.5)),home.root.to_global(Vector3(0,0.7,0.2)))
	await shot("nerd2",home.root.to_global(Vector3(-0.9,1.6,-1.6)),home.root.to_global(Vector3(0,0.8,0.4)))
	var nerd: Dictionary = w.extras.all[home.nerd]
	state.masked = true
	var caught := false
	for attempt in 6:
		# Vor die Drohne, aber nicht hinter die nächste Wand.
		var from_drone: Vector3 = home.drone.global_position+Vector3.UP*0.4; var ahead: Vector3 = -home.drone.global_basis.z*2.5
		var wall: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from_drone,from_drone+ahead,1))
		p.teleport_on_foot(home.drone.global_position+(ahead if wall.is_empty() else ahead*maxf(0.2,from_drone.distance_to(wall.position)/2.5-0.25))+Vector3.UP*0.83)
		caught = await until(func(): return w.crime.wanted(1)>0 or nerd.actor.call_progress>=0.0,240)
		if caught: break
	check(caught,"Drohne, Kamera oder Nerd meldet den Einbrecher")
	state.stars = 0; w.crime.drop_calls(1)
	c.break_gadget(home.cameras[0]); check(c.watchers().size()==2,"Kamera kaputt")
	c.break_gadget(home.laptop); await frames(3)
	check(not home.on and c.watchers().is_empty(),"ohne Laptop läuft nichts mehr")
	home.broken.erase("laptop"); await frames(3); check(home.on or nerd.actor.global_position.distance_to(home.at)>1.6,"Laptop da: läuft wieder")
	nerd.actor.suffer(9999,p.global_position,1); await frames(3)
	check(not home.on,"toter Nerd: Drohne aus")
	# Zufällige Besetzung
	await clear(); state.masked = false
	p.teleport_on_foot(w.population._ground(Vector2(257,-206))+Vector3.UP); await frames(200)
	c._cast_tick = 0.0
	for i in 40: c._cast_tick = 0.0; await frames(6)
	var cast := 0
	for r in w.extras.all.values(): cast += int(c.KINDS.has(r.kind))
	check(cast>0 and cast<=c.LIMIT,"besondere Leute auf der Straße: %d" % cast)
	print("failures ",failures)
	quit(failures)
