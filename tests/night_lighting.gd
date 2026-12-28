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
	return (w.lighting.find_children("*","OmniLight3D",true,false)+w.lighting.find_children("*","SpotLight3D",true,false)).filter(func(l): return l.is_visible_in_tree() and l.get_parent()!=w.lighting._shop_lights).size()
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
	check(not light.hidden(1) and light._volumes._house.visible and light._volumes._detail_rooms[light._volumes.detail_room(player.global_position)].lit,"beleuchteter Raum: Lampe an, nicht versteckt")
	player.global_position = spot.call(dark); player._sync_cameras()
	await frames(90)
	check(light.hidden(1) and not light._volumes._detail_rooms[light._volumes.detail_room(player.global_position)].lit and w.clock.sunlight.light_energy<0.01 and not w.clock.sunlight.shadow_enabled,"dunkler Raum: wirklich dunkel, versteckt, keine Schattenkosten")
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
	check(forgets>140 and forgets<220,"%d von 400 Polizisten vergessen ihre Lampe" % forgets)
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
	check(light._volumes.cone_count()>0,"Lampe des Polizisten leuchtet")
	# eigene Lampen
	var gear: Node = player.gear
	gear.toggle_lamp()
	await frames(20)
	check(player.phone_lit() and not light.hidden(1) and light._phones_on and real_lights()==0,"ohne Lampe leuchtet das Handy: Kreis um den Spieler, man ist sichtbar")
	gear.toggle_lamp()
	await frames(20)
	check(not player.phone_lit() and light.hidden(1) and player not in light._phone_users,"Handylicht aus: wieder versteckt")
	gear.toggle_lamp()
	gear.inventory.add(&"flashlight",1); gear.hold_item(&"flashlight"); gear.toggle_lamp()
	await frames(20)
	check(not player.phone_lit(),"Taschenlampe löst das Handylicht ab")
	check(player.lamp_lit() and light._volumes.cone_count()>0 and not light.hidden(1),"Taschenlampe an: leuchtet, aber man ist sichtbar")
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
	check(real_lights()<=1,"12 Autos und 14 Polizisten: nur %d echte Lichter" % real_lights())
	check(light._volumes.cone_count()>=12 and light._beams.multimesh.visible_instance_count>=5,"alle anderen leuchten im Sammelbild (%d/%d)" % [light._volumes.cone_count(),light._beams.multimesh.visible_instance_count])
	# Scheinwerfer beim Losfahren
	var own: Node3D = w.field_site.car
	own.take_driver_seat(1); own.needs_hotwire = false; own._door_time = 0.0
	own._use_control(1,&"car_ignition")
	check(own.engine_on and own.headlights_on,"eigenes Auto: Licht geht nachts mit dem Motor an")
	own._use_control(1,&"car_lights")
	check(not own.headlights_on,"und lässt sich ausschalten")
	own._set_driver(0)
	# Zimmer von außen
	player.set_physics_process(true)
	await frames(60)
	var rooms: MultiMesh = light._volumes._rooms.multimesh
	check(light._volumes._rooms.visible and rooms.visible_instance_count>20 and light._volumes.lit_rooms>0 and light._volumes.lit_rooms<rooms.visible_instance_count,"%d Zimmer in der Nähe von außen abgedunkelt, %d davon mit Licht" % [rooms.visible_instance_count,light._volumes.lit_rooms])
	# Licht durch offene Türen
	var tried := 0
	var shown := false
	for site in w.city.get_children():
		if not light.has_rooms(site) or site.storeys>3 or tried>=12: continue
		tried += 1
		player.set_physics_process(false); player.global_position = site.to_global(Vector3(0,1.0,0)); player._sync_cameras()
		await frames(130)
		var leaves: Array = light._volumes._doors.filter(func(door): return door.node!=null)
		if leaves.is_empty(): continue
		var arches: int = light._volumes._doors.size()-leaves.size()
		for door in leaves: door.node.apply(0)
		await frames(40)
		var closed: int = light._volumes.open_light_doors()
		leaves[0].node.apply(1)
		await frames(40)
		shown = closed==arches and light._volumes.open_light_doors()==arches+1
		leaves[0].node.apply(0)
		break
	check(shown,"Licht fällt erst durch die Tür, wenn sie offen ist")
	player.set_physics_process(true); player.teleport_on_foot(start); await frames(60)
	# Waffe aus altem Spielstand: Lampe lässt sich anbauen, Menü läuft durch
	gear.held_item = &""; gear.inventory.add(&"pistol",1); gear.inventory.add(&"weapon_light",1)
	gear._weapons[&"pistol"] = {"loaded":12,"parts":{&"sight":&"",&"magazine":&"",&"barrel":&""}}
	gear.equip_weapon(&"pistol"); await frames(200)
	check(gear.open_customization(),"Anpassen geöffnet")
	w.field_menu.open(gear,true); await frames(3)
	var buttons: Array = w.field_menu.find_children("*","Button",true,false).filter(func(b): return b.text.contains("Waffenlampe"))
	check(buttons.size()==1 and not buttons[0].disabled,"Waffenlampe steht im Menü")
	if not buttons.is_empty(): buttons[0].pressed.emit()
	await frames(3)
	check(gear.attachments[&"light"]==&"weapon_light" and gear.rig._parts.lamp.visible,"Waffenlampe angebaut (alter Spielstand)")
	w.field_menu.close(); gear.close_customization()
	# Leuchtspur beginnt an der Mündung im Bild
	for id: StringName in [&"pistol",&"light_carbine"]:
		gear.equip_weapon(id); await frames(60)
		var eye: Camera3D = player.camera
		var barrel: Vector3 = w.field_site._visible_barrel(1,player.tracer_eye_origin(),id,false)
		var on_screen: Vector3 = eye.global_transform.affine_inverse()*barrel
		var gun: Vector3 = gear.rig._geometry.global_transform*preload("res://weapon_models.gd").muzzle_offset(gear.rig._parts,false)
		var error := (Vector2(on_screen.x,on_screen.y)/-on_screen.z/tan(deg_to_rad(eye.fov*0.5))-Vector2(gun.x,gun.y)/-gun.z/tan(deg_to_rad(gear.rig.VIEWMODEL_FOV*0.5))).length()
		check(error<0.01 and barrel.distance_to(eye.global_position)>0.3,"%s: Leuchtspur beginnt an der Mündung" % id)
	# Jede Stelle im Haus gehört zu einem Raum, Treppenhäuser sind überall gleich hell
	var holes := 0
	var uneven := 0
	for site in w.city.get_children():
		if not light.has_rooms(site): continue
		var half: Vector2 = site.footprint*0.5
		var shaft := {}
		for level in range(0,maxi(0,site.storeys)+1):
			var list: Array = light._floor_rooms(site,level)
			for i in 100:
				var at := Vector2(lerpf(-half.x+0.05,half.x-0.05,(i%10)/9.0),lerpf(-half.y+0.05,half.y-0.05,(i/10)/9.0))
				var hole: bool = not list.any(func(r): return r.rect.grow(0.01).has_point(at)); holes += int(hole)
				if hole and holes%40==1: print("  Loch ",site.name," ",site.footprint," Etage ",level," ",at)
			for room in list:
				if room.has("side"):
					uneven += int(shaft.get(room.side,room.lit)!=room.lit)
					if shaft.get(room.side,room.lit)!=room.lit: print("  ungleich ",site.name," ",level)
					shaft[room.side] = room.lit
	check(holes==0 and uneven==0,"keine Lücken im Grundriss, Treppenhäuser durchgehend gleich hell")
	# Handylicht fällt durch offene Türen, nicht durch geschlossene
	var gate = null
	var houses := 0
	for house in w.city.get_children():
		if gate or houses>=8: break
		if not light.has_rooms(house) or not house.has_method("uses_generated_rooms"): continue
		houses += 1
		player.teleport_on_foot(house.to_global(Vector3.UP)); await frames(130)
		for entry in light._volumes._gates:
			if is_instance_valid(entry.node) and entry.node.kind=="door" and entry.front>=0 and entry.back>=0 and not entry.node.opened and light._volumes._detail_rooms[entry.front].bottom<1.0: gate = entry
	check(gate!=null,"Türen zwischen zwei Zimmern sind bekannt (%d Durchgänge)" % light._volumes._gates.size())
	if gate:
		var plan: ShaderMaterial = light._volumes._plan
		var at_door := func() -> bool:
			var list = plan.get_shader_parameter("gate_at")
			for i in int(plan.get_shader_parameter("gate_count")):
				if Vector3(list[i].x,list[i].y,list[i].z).distance_to(gate.at)<0.05: return true
			return false
		player.teleport_on_foot(light._volumes.detail.to_global(gate.at-gate.way*1.2+Vector3.UP)); gear.phone_switch = true; await frames(30)
		check(player.phone_lit() and not at_door.call(),"Tür zu: das Handylicht bleibt im Zimmer")
		gate.node.apply(1); await frames(60)
		check(at_door.call(),"Tür auf: das Handylicht fällt ins Nebenzimmer")
		gate.node.apply(0); await frames(60)
		check(not at_door.call(),"Tür wieder zu: Nebenzimmer dunkel")
		gear.phone_switch = false; await frames(10)
	# Handylicht
	var users := 0
	var asked := 0
	var night_room: Vector3 = spot.call(dark)-Vector3.UP*0.95
	for i in 40:
		var citizen: Node3D = preload("res://city_resident.gd").new(); citizen.name = "Resident%d" % (900+i)
		w.population.add_child(citizen); citizen.build({"seed":i,"owner":"T","description":""}); citizen.global_position = night_room
		asked += 1; users += int(light.phone_light(citizen)); citizen.global_position = start
		if light.phone_light(citizen): users = -999
		citizen.free()
	check(users>8 and users<32,"%d von %d Bewohnern nehmen im dunklen Zimmer das Handylicht, draußen keiner" % [users,asked])
	w.clock.set_period("day"); await frames(60)
	check(not light._volumes._rooms.visible,"am Tag sind die dunklen Zimmer aus")
	print("failures: ",failures)
	quit(failures)
