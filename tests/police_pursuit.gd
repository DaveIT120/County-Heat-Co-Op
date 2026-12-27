extends SceneTree
## Schießstand neben der Straße, Hubschrauber je Stern und Abschuss, Funkmeldung nur vom Hubschrauber,
## festgefahrene Streifen, Flucht-Countdown, verschwindende Zivilisten, Personal nach dem Verlassen.
var failures := 0
var w: Node3D
var player: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(count: int) -> void:
	for f in count: await physics_frame
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x-b.x,a.z-b.z).length()
func set_stars(count: int, at: Vector3) -> void:
	w.crime.put_on_mask(1); w.crime._confirm(1,at); w.crime._state(1).stars = count; w.crime._publish(1)
	w.population.ensure_pursuit(1,count,at)
func clear() -> void:
	w.crime._state(1).stars = 0; w.crime._publish(1)
	for unit in w.population._dispatches.duplicate(): w.population._remove_unit(unit.serial)
	w.population._pending_units.clear()
func pilot(slot: int) -> Node3D: return w.population._air_units.get(Vector2i(1,slot))
func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	await frames(60)
	player = w.players.get_node("1"); player.godmode = true
	var start := player.global_position
	var crime: Node = w.crime
	var population: Node3D = w.population

	# Schießstand
	var field: Node3D = w.field_site
	var on_road := 0
	for x in range(-21,22):
		for z in range(-27,28):
			var surface: Color = population.roads.atlas.get_pixelv(Vector2i(field.RANGE_CENTER)+Vector2i(x,z)+Vector2i.ONE*int(population.roads.HALF))
			on_road += int(surface.r>0.5 or surface.g>0.4)
	check(on_road==0,"Schießstand liegt nicht auf der Straße (%d Felder)" % on_road)
	var blocked := 0
	for site in w.city.get_children():
		if site.get("footprint")!=null and Rect2(field.RANGE_CENTER-field.RANGE_SIZE/2,field.RANGE_SIZE).grow(3).has_point(Vector2(site.global_position.x,site.global_position.z)): blocked += 1
	check(blocked==0,"kein Haus auf dem Schießstand")

	# Zahl der Hubschrauber
	player.set_physics_process(false)
	for pair in [[2,0],[3,1],[4,2],[5,3]]:
		set_stars(pair[0],start)
		await frames(3)
		check(population._air_units.size()==pair[1],"%d Sterne: %d Hubschrauber" % pair)
	# Abschuss mit echten Schüssen
	var target := pilot(1)
	target.global_position = start+Vector3(12,40,-20)
	await frames(2)
	var shots := 0
	while population._air_units.has(Vector2i(1,1)) and shots<60:
		var from := start+Vector3.UP*0.6
		field._last_shot.clear()
		field._resolve_shot(1,from,from.direction_to(target.to_global(Vector3(0,1.2,0))),&"light_carbine",0.0,false)
		shots += 1
		if shots==14: check(target._fx.visible,"brennt nach halber Panzerung")
	check(shots==target.HEALTH and target.downed,"nach %d Treffern abgeschossen" % shots)
	var before: float = target.global_position.y
	await frames(330)
	check(is_instance_valid(target) and target._landed and target.global_position.y<before-25.0,"stürzt ab und liegt am Boden (y %.1f)" % target.global_position.y)
	population.ensure_pursuit(1,5,start)
	check(population._air_units.size()==2,"kein sofortiger Ersatz")
	# Wagen: zwei Beamte, Ersatz erst nach der Wartezeit
	var cars: Array = population._dispatches.filter(func(u): return u.peer==1)
	check(not cars.is_empty() and cars.all(func(u): return u.crew.size()==population.PURSUIT_CREW),"zwei Beamte je Wagen (%d Wagen)" % cars.size())
	population._pending_units = population._pending_units.filter(func(u): return u.peer!=1)
	for unit in population._dispatches.duplicate():
		if unit.peer==1: population._remove_unit(unit.serial)
	population.ensure_pursuit(1,5,start)
	check(population._pending_units.filter(func(u): return u.peer==1).is_empty(),"kein sofortiger neuer Wagen")
	for key in population._pursuit_wait: population._pursuit_wait[key] = 0.0
	population.ensure_pursuit(1,5,start)
	check(not population._pending_units.filter(func(u): return u.peer==1).is_empty(),"nach der Wartezeit kommt Ersatz")
	population._air_ready.clear()
	population.ensure_pursuit(1,5,start)
	check(population._air_units.size()==3,"Ersatz kommt nach der Wartezeit")

	# Autojagd: Streifen und Hubschrauber melden an alle.
	clear()
	await frames(5)
	var car: Node3D = field.car
	car.driver_id = 1; player.vehicle = car
	player.global_position = car.driver_position()
	set_stars(1,Vector3(-300,1,-300))
	population._pending_units.clear()
	var watch := Transform3D(Basis(Vector3.UP,PI*0.5),car.global_position+Vector3(14,0.1,0))
	population.dispatch(9000,watch,player.global_position,"police",1,NodePath(),4)
	await frames(12)
	check(flat(crime.last_position(1),player.global_position)<2.0,"Streife sieht das Auto: alle wissen es")
	clear()
	await frames(3)
	set_stars(3,Vector3(-300,1,-300))
	await frames(2)
	var eye := pilot(0)
	eye.global_position = player.global_position+Vector3(20,50,0); eye.aim = player.global_position; eye.next_sight = 0.0
	await frames(4)
	check(flat(crime.last_position(1),player.global_position)<1.0,"Hubschrauber sieht das Auto: alle wissen es")
	car.driver_id = 0; player.vehicle = null

	# Besatzung tot: Der Wagen bleibt stehen
	clear()
	await frames(5)
	population.dispatch(9100,watch,player.global_position,"police",1,NodePath(),2)
	await frames(12)
	var squad: Dictionary = population._dispatches.back()
	var parked: Node3D = squad.car
	for officer in squad.crew: officer.receive_shot(999,player.global_position,1,0.2)
	await frames(60*40)
	check(is_instance_valid(parked) and not parked.is_queued_for_deletion() and population._deserted.size()==1 and population._dispatches.all(func(u): return u.serial!=9100),"40 s nach dem Tod der Besatzung steht der Wagen noch, zählt aber nicht als Einsatz")
	population._deserted[0].empty_since = -1000.0
	await frames(90)
	check(is_instance_valid(parked),"solange ein Spieler in der Nähe ist, bleibt er")
	parked.global_position += Vector3(400,0,0)
	await frames(90)
	check(not is_instance_valid(parked) and population._deserted.is_empty(),"abgelaufen und keiner da: verschwindet")

	# Festgefahrene Streife
	clear()
	await frames(5)
	player.global_position = start
	set_stars(1,start)
	population._pending_units.clear()
	var road: Dictionary = population.roads.travel.start_edge(Vector2(start.x+150,start.z+40))
	var jam: Vector3 = population._ground(road.at)+Vector3.UP*0.05
	var cage := StaticBody3D.new()
	w.add_child(cage)
	for side in [[Vector3(9,4,1),Vector3(0,1,3.6)],[Vector3(9,4,1),Vector3(0,1,-3.6)],[Vector3(1,4,9),Vector3(3.6,1,0)],[Vector3(1,4,9),Vector3(-3.6,1,0)]]:
		preload("res://prop_mesh.gd").solid_box(cage,side[0],side[1])
	cage.global_position = jam
	population.dispatch(9001,Transform3D(Basis.IDENTITY,jam),start,"police",1,NodePath(),4)
	var gone_after := -1.0
	for step in 60:
		crime.spot(1,start)
		await frames(20)
		if not population._dispatches.any(func(unit): return unit.serial==9001):
			gone_after = step/3.0
			break
	check(gone_after>8.0 and gone_after<16.0,"eingeklemmte Streife verschwindet nach %.0f s" % gone_after)
	var fresh := {}
	for step in 12:
		crime.spot(1,start)
		await frames(20)
		for unit in population._dispatches:
			if unit.peer==1: fresh = unit
		if not fresh.is_empty(): break
	check(not fresh.is_empty() and flat(fresh.car.global_position,jam)>10.0,"und kommt %.0f m weiter neu auf die Straße" % (flat(fresh.car.global_position,jam) if not fresh.is_empty() else 0.0))
	cage.queue_free()

	# Leere Autos auf der Straße: Streife kommt trotzdem an.
	for wall in [false,true]:
		clear()
		await frames(5)
		var far: Vector3 = start+Vector3(170,0,60)
		player.global_position = Vector3(-1500,60,1500)
		set_stars(1,start)
		population._pending_units.clear()
		var route: Array = population.roads.travel.route(Vector2(far.x,far.z),Vector2(start.x,start.z))
		var from: Vector2 = route[0].at
		var next: Vector2 = route[1].at
		var heading := from.direction_to(next)
		var blockers := []
		for at_step in ([3,6] if route.size()>8 else [2]):
			var here: Vector2 = route[at_step].at
			var along: Vector2 = here.direction_to(route[at_step+1].at)
			for lane in ([-2.4,0.0,2.4] if wall else [0.0]):
				var empty := preload("res://citizen_car.gd").new()
				population.add_child(empty); empty.build(40+blockers.size())
				empty.traffic_mode = true
				empty.global_transform = Transform3D(Basis(Vector3.UP,atan2(-along.x,-along.y)),population._ground(here+Vector2(-along.y,along.x)*lane)+Vector3.UP*0.05)
				blockers.append(empty)
		population.dispatch(9050+int(wall),Transform3D(Basis(Vector3.UP,atan2(-heading.x,-heading.y)),population._ground(from)+Vector3.UP*0.05),start,"police",1,NodePath(),2)
		var unit: Dictionary = population._dispatches.back()
		var took := -1.0
		for step in 90:
			crime.spot(1,start)
			await frames(30)
			if not population._dispatches.has(unit): break
			if unit.arrival>=0.0 or flat(unit.car.global_position,start)<45.0:
				took = step*0.5
				break
		check(took>0.0,"Streife kommt %s durch (%.0f s)" % ["an sechs quer verteilten leeren Autos" if wall else "an leeren Autos",took])
		for empty in blockers: empty.free()

	# Flucht-Countdown
	clear()
	player.global_position = Vector3(-1500,60,1500)
	set_stars(2,start)
	for unit in population._dispatches.duplicate(): population._remove_unit(unit.serial)
	await frames(240)
	check(crime.escape_left(1)<0.0,"kein Countdown, bevor eine Streife am gemeldeten Ort war")
	crime.unit_on_scene(1)
	await frames(600)
	check(crime.escape_left(1)<0.0,"10 s Suche vor Ort: noch kein Countdown")
	await frames(900)
	check(crime.escape_left(1)<0.0,"25 s Suche vor Ort: noch keiner")
	await frames(325)
	var left: float = crime.escape_left(1)
	check(left>crime.escape_time(2)-1.0,"ohne Sicht läuft der Countdown (%.0f s)" % left)
	await frames(300)
	check(crime.escape_left(1)<left-4.0 and crime.wanted(1)==2,"er zählt herunter, die Sterne bleiben")
	check(player.hud._escape>0.0,"Anzeige über den Sternen")
	# Rote Kegel während der Flucht (ohne die inzwischen eingetroffenen Einheiten)
	for unit in population._dispatches.duplicate(): population._remove_unit(unit.serial)
	population._pending_units.clear()
	crime._state(1).next_dispatch = 1e9
	player.global_position = start
	var officer: Node3D = preload("res://city_resident.gd").new()
	population.add_child(officer)
	officer.build({"seed":3,"owner":"Test","description":"","uniform":"police"},true)
	officer.global_position = start+Vector3(0,-0.85,20)
	officer.rotation.y = PI
	await frames(3)
	w.security._scan_vision()
	var cone: Dictionary = {}
	for source in w.security.vision_sources:
		if source.body==officer: cone = source
	check(cone.path.size()>3 and cone.reach==26.0,"Polizeikegel sind während der Flucht wieder da")
	check(crime.escape_left(1)>0.0 and not population._tracked_suspect(officer,player).is_finite(),"abgewandter Beamter in 20 m sieht nichts")
	officer.rotation.y = 0.0
	officer.set_meta("suspect_sight",{})
	check(population._tracked_suspect(officer,player).is_finite(),"im Kegel wird man gesehen")
	w.security._scan_vision()
	check(crime.escape_left(1)<0.0 or crime.last_contact(1)>=w.clock.seconds()-0.1,"und die Jagd beginnt neu")
	await frames(2)
	w.security._scan_vision()
	for source in w.security.vision_sources:
		if source.body==officer: cone = source
	check(cone.path.is_empty(),"in der Verfolgung sind die Kegel weg")
	officer.free()
	player.global_position = Vector3(-1500,60,1500)
	crime.spot(1,start)
	await frames(3)
	check(crime.escape_left(1)<0.0 and crime.wanted(1)==2,"gesehen: Countdown weg, Jagd geht weiter")
	await frames(200)
	crime._state(1).escape_until = w.clock.seconds()+0.5
	await frames(60)
	check(crime.wanted(1)==0 and crime.escape_left(1)<0.0,"Countdown abgelaufen: alle Sterne weg")
	clear()

	# Suche im ungefähren Gebiet: Spieler steht versteckt 90 m neben der letzten Meldung.
	var hideout := Vector3(start.x+70,-3.0,start.z+60)
	player.global_position = hideout
	set_stars(3,start)
	population._pending_units.clear()
	for unit in population._air_units.keys(): population._remove_air(unit)
	population._air_ready = {Vector2i(1,0):1e9}
	for i in 4:
		var edge: Dictionary = population.roads.travel.start_edge(Vector2(start.x+i*14-20,start.z+14))
		population.dispatch(9100+i,Transform3D(Basis.IDENTITY,population._ground(edge.at)+Vector3.UP*0.05),start,"police",1,NodePath(),4)
	crime._state(1).engaged = true
	crime._state(1).last_seen = -50.0
	crime._state(1).arrived = 0.01
	await frames(5)
	var area: Vector3 = crime.search_area(1)
	check(area.is_finite() and flat(area,hideout)>5.0 and flat(area,hideout)<20.0,"Gebiet liegt %.0f m neben dem Spieler" % flat(area,hideout))
	var spots := {}
	var walked := 0
	var drove := 0
	for step in 170:
		crime._state(1).escape_until = w.clock.seconds()+40.0
		await frames(20)
		for unit in population._dispatches:
			if unit.peer!=1: continue
			if unit.arrival<0.0:
				if flat(unit.car.global_position,hideout)<75.0: drove += 1; spots[Vector2i((Vector2(unit.car.global_position.x,unit.car.global_position.z)/8.0).floor())] = true
			else:
				for man in unit.crew:
					if is_instance_valid(man) and flat(man.global_position,hideout)<75.0: walked += 1; spots[Vector2i((Vector2(man.global_position.x,man.global_position.z)/8.0).floor())] = true
	check(crime.wanted(1)==3 and crime.escape_left(1)>0.0,"Spieler im Versteck bleibt unentdeckt")
	check(drove>10 and walked>10 and spots.size()>=12,"Polizei sucht im Wagen (%d) und zu Fuß (%d) an %d Stellen" % [drove,walked,spots.size()])
	clear()
	population._air_ready.clear()

	# Zivilist verschwindet außer Sicht
	player.global_position = start
	population._spawn_cheat_npc(501,"civilian",Transform3D(Basis.IDENTITY,start+Vector3(20,-0.85,6)),100)
	await frames(10)
	field._last_shot.clear()
	field._resolve_shot(1,start+Vector3.UP*0.6,Vector3.UP,&"pistol",0.0,false)
	check(population._cheat_npcs[501].panic_until>0.0,"Zivilist flieht")
	for step in 90:
		await frames(20)
		if not population._cheat_npcs.has(501): break
		crime._state(1).stars = 1
	check(not population._cheat_npcs.has(501),"Zivilist ist außer Sicht verschwunden")
	clear()

	# Personal: bleibt nach dem Verlassen, flieht aus dem Haus.
	var shop: Node3D
	for site in w.city.get_children():
		if site.get_meta("kind","")=="office" and site.get("storeys")!=null: shop = site; break
	var door: Vector3 = population._entrance(shop)
	player.global_position = shop.to_global(Vector3(0,1.0,0))
	await frames(80)
	var staff: Array = w.security._staff.keys().filter(func(id): return w.security._staff[id].get_meta("staff_site")==shop)
	check(staff.size()>0,"%d Leute im Büro" % staff.size())
	player.global_position = door+shop.global_basis.z*30.0+Vector3.UP
	await frames(90)
	check(staff.all(func(id): return w.security._staff.has(id)),"30 m vor dem Haus sind alle noch da")
	player.global_position = door+shop.global_basis.z*140.0+Vector3.UP
	await frames(90)
	check(not staff.any(func(id): return w.security._staff.has(id)),"140 m entfernt sind sie weg")
	player.global_position = shop.to_global(Vector3(0,1.0,0))
	await frames(90)
	var runners: Array = w.security._staff.values().filter(func(actor): return actor.get_meta("staff_site")==shop and population._can_panic(actor))
	print("  im Büro können fliehen: ",runners.size())
	var paths: Array[NodePath] = []
	var saw: Array[bool] = []
	for actor in runners: paths.append(population.get_path_to(actor)); saw.append(false)
	var names := runners.map(func(actor): return String(actor.name))
	player.global_position = shop.to_global(Vector3(0,1.0,-shop.footprint.y*0.35))
	population._panic(paths,saw,player.global_position,w.clock.seconds()+population.PANIC_TIME,1)
	var outside := {}
	for step in 120:
		await frames(20)
		for id in names:
			var actor = w.security._staff.get(id)
			if actor and not shop.pursuit_contains(actor.global_position): outside[id] = true
			if not actor: outside[id] = true
	var vanished := names.filter(func(id): return not w.security._staff.has(id))
	check(runners.is_empty() or outside.size()*2>=runners.size(),"%d von %d laufen aus dem Haus, %d sind verschwunden" % [outside.size(),runners.size(),vanished.size()])

	# Fahrzeugmenü mit entferntem Auto
	var wreck := preload("res://citizen_car.gd").new()
	w.add_child(wreck); wreck.build(77)
	var panel := preload("res://car_panel.gd").new()
	panel.gear = w.players.get_node("1").gear
	panel.car = wreck
	var told := []
	panel.notice = func(_text,_again): told.append(1)
	root.add_child(panel)
	wreck.free()
	await create_timer(0.5).timeout
	await process_frame
	check(not told.is_empty(),"Fahrzeugmenü übersteht ein entferntes Auto")
	print("failures: ",failures)
	quit(failures)
