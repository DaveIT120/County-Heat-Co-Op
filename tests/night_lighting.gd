extends SceneTree
## Nacht: Mond, dunkle Räume, Lampen, wer wen im Dunkeln sieht, Waffenlampe, Taschenlampe, Zahl der Lichter.
var failures := 0
var w: Node3D
var player: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(count: int) -> void:
	for f in count: await process_frame
func real_lights() -> int:
	return (w.lighting.find_children("*","OmniLight3D",true,false)+w.lighting.find_children("*","SpotLight3D",true,false)).filter(func(l): return l.is_visible_in_tree()).size()
func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Nacht"); w.in_game = true; w._show_panel(null)
	await frames(60)
	player = w.players.get_node("1"); player.godmode = true
	var light: Node3D = w.lighting
	var start := player.global_position
	check(light.night_weight<0.1 and not light.dark_at(start) and real_lights()==0,"am Tag: keine Nachtlichter")
	w.clock.set_period("night")
	await frames(60)
	check(w.clock.moonlit and w.clock.sunlight.light_energy>0.25 and w.clock.sunlight.shadow_enabled,"Mond scheint mit Schatten")
	check(not light.dark_at(start),"draußen ist man im Mondlicht nicht versteckt")
	# Räume
	var dark := {}
	var bright := {}
	for site in w.city.get_children():
		if site.get_meta("kind","") not in ["house","office","apartment"] or light.house_at(site.to_global(Vector3(0,1,0)))!=site: continue
		for room in light._floor_rooms(site,0):
			if room.use=="stairs" or room.rect.get_area()<20: continue
			if not room.lit and dark.is_empty(): dark = {"site":site,"room":room}
			if room.lit and bright.is_empty(): bright = {"site":site,"room":room}
	var spot := func(entry: Dictionary) -> Vector3:
		var c: Vector2 = entry.room.rect.get_center()
		return entry.site.to_global(Vector3(c.x,1.05,c.y))
	player.set_physics_process(false)
	player.global_position = spot.call(bright); player._sync_cameras()
	await frames(90)
	check(not light.hidden(1) and light._lamps.any(func(l): return l.level>0.9),"beleuchteter Raum: Lampe an, nicht versteckt")
	player.global_position = spot.call(dark); player._sync_cameras()
	await frames(90)
	check(light.hidden(1) and w.clock.atmosphere.ambient_light_energy<0.02 and w.clock.sunlight.light_energy<0.01 and not w.clock.sunlight.shadow_enabled,"dunkler Raum: wirklich dunkel, versteckt, keine Schattenkosten")
	# Polizist mit und ohne Lampe
	var with_lamp: Node3D
	var without: Node3D
	for i in 60:
		var cop: Node3D = preload("res://city_resident.gd").new()
		cop.name = "Test_Crew%d" % i
		w.population.add_child(cop)
		if light.officer_forgets(cop)==(without==null) and (without==null or with_lamp==null):
			cop.build({"seed":3,"owner":"T","description":"","uniform":"police"},true)
			if light.officer_forgets(cop): without = cop
			else: with_lamp = cop
		else: cop.free()
		if without and with_lamp: break
	var forgets := 0
	for i in 400:
		var probe := Node3D.new(); probe.name = "Response%d_Crew%d" % [i,i%4]
		forgets += int(light.officer_forgets(probe)); probe.free()
	check(forgets>20 and forgets<80,"%d von 400 Polizisten vergessen ihre Lampe" % forgets)
	var direction := Vector3.ZERO
	for angle in 24:
		var way := Vector3.FORWARD.rotated(Vector3.UP,angle*TAU/24)
		if w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.global_position,player.global_position+way*4.0,1)).is_empty(): direction = way; break
	var place := func(cop: Node3D, distance: float) -> void:
		cop.global_position = player.global_position+direction*distance-Vector3.UP*0.95
		cop.rotation.y = atan2(direction.x,direction.z)
	place.call(without,3.6)
	check(not w.population._suspect_sight(without,player).is_finite(),"ohne Lampe: aus 3,6 m im Dunkeln nicht zu sehen")
	place.call(without,1.8)
	check(w.population._suspect_sight(without,player).is_finite(),"direkt davor: entdeckt")
	check(light.cone_reach(without,26.0)<3.0 and light.cone_reach(with_lamp,26.0)==26.0,"Kegel im Dunkeln: ohne Lampe winzig, mit Lampe voll")
	without.global_position += Vector3(500,0,0)
	place.call(with_lamp,3.6)
	check(w.population._suspect_sight(with_lamp,player).is_finite(),"mit Lampe: entdeckt")
	await frames(20)
	check(light._torches.any(func(t): return t.visible),"Lampe des Polizisten leuchtet")
	# eigene Lampen
	var gear: Node = player.gear
	gear.toggle_lamp()
	check(not player.lamp_lit(),"ohne Lampe passiert nichts")
	gear.inventory.add(&"flashlight",1); gear.hold_item(&"flashlight"); gear.toggle_lamp()
	await frames(20)
	check(player.lamp_lit() and light._own.visible and not light.hidden(1),"Taschenlampe an: leuchtet, aber man ist sichtbar")
	gear.toggle_lamp()
	gear._set_carried_item(&"")
	gear.inventory.add(&"light_carbine",1); gear.inventory.add(&"weapon_light",1)
	gear._weapons[&"light_carbine"] = {"loaded":30,"parts":preload("res://weapon_catalog.gd").factory_parts(&"light_carbine")}
	gear.equip_weapon(&"light_carbine")
	check(not gear.has_lamp(),"Waffe ohne Aufsatz hat keine Lampe")
	gear.customizing = true; gear.change_part(&"light",&"weapon_light"); gear.customizing = false
	gear.toggle_lamp()
	check(gear.has_lamp() and player.lamp_lit() and gear.rig._parts.lamp.visible,"Waffenlampe angebaut und an")
	var kit: int = preload("res://weapon_catalog.gd").encode_parts(gear.attachments)
	check(preload("res://weapon_catalog.gd").decode_parts(kit)==gear.attachments,"Aufsatz übersteht die Übertragung")
	# viel los: feste Zahl echter Lichter
	player.global_position = start
	for i in 14: w.population._spawn_cheat_npc(700+i,"police",Transform3D(Basis(Vector3.UP,i),start+Vector3(-9+i*1.4,-0.85,-6)),100)
	for i in 12:
		var car := preload("res://citizen_car.gd").new(); w.population.add_child(car); car.build(60+i); car.global_position = start+Vector3(-30+i*5,0.1,25); car.headlights_on = true; car._refresh_dashboard()
	await frames(60)
	check(real_lights()<=light.HEADLIGHTS+light.TORCHES+light.LAMPS+1,"12 Autos und 14 Polizisten: nur %d echte Lichter" % real_lights())
	check(light._glows.multimesh.visible_instance_count>=12 and light._beams.multimesh.visible_instance_count>=9,"alle anderen leuchten im Sammelbild (%d/%d)" % [light._glows.multimesh.visible_instance_count,light._beams.multimesh.visible_instance_count])
	# Scheinwerfer beim Losfahren
	var own: Node3D = w.field_site.car
	own.take_driver_seat(1); own.needs_hotwire = false; own._door_time = 0.0
	own._use_control(1,&"car_ignition")
	check(own.engine_on and own.headlights_on,"eigenes Auto: Licht geht nachts mit dem Motor an")
	own._use_control(1,&"car_lights")
	check(not own.headlights_on,"und lässt sich ausschalten")
	print("failures: ",failures)
	quit(failures)
