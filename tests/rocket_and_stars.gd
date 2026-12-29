extends SceneTree
## Raketenwerfer (Hinrichtung, Zielen, Hubschrauber), Sterne bei Massenmord, brennendes Auto mit Insassen.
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
func shot(title: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
func person(slot: int, at: Vector3, kind := "civilian") -> Node3D:
	w.population._spawn_cheat_npc(slot,kind,Transform3D(Basis.IDENTITY,at),100); return w.population._cheat_npcs[slot]
func arm(id: StringName, ammo: StringName) -> void:
	p.gear.inventory.slots.clear(); p.gear._weapons.clear(); p.gear._assigned = [&"",&""] as Array[StringName]
	p.gear.receive_stack(id,1,{"loaded":40 if id==&"flamethrower" else 1,"parts":p.gear.Catalog.factory_parts(id)}); p.gear.receive_stack(ammo,2,{}); p.gear.equip_weapon(id); await frames(90)
func run() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	if shots: RenderingServer.render_loop_enabled = false
	preload("res://encyclopedia.gd").dry = true
	seed(4)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	for x in root.find_children("*","Window",true,false): x.hide()
	p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	w.characters._cast_tick = INF; w.population.road_traffic.set_physics_process(false); w.population._patrol_at = INF; w.population._event_at = INF; w.alleys._tick = INF; w.events._wait = INF
	const S := Vector3(3,0.1,14)
	p.teleport_on_foot(S+Vector3(0,0.95,0)); p._view_yaw = 0.0; await frames(20); w.crime.force_mask(1); await frames(80)
	# --- Zielen
	await arm(&"rocket_launcher",&"ammo_rocket"); await shot("huefte"); Input.action_press("aim_weapon"); await frames(60); await shot("zielen"); Input.action_release("aim_weapon"); await frames(30)
	await arm(&"flamethrower",&"gas_cartridge"); Input.action_press("aim_weapon"); await frames(60); await shot("zielen_flamme"); Input.action_release("aim_weapon"); await frames(30)
	# --- Brennendes Auto
	p.godmode = false; p.health = 100; p.gear.outfit[&"vest"] = &""; p.armor = 0
	print("  ",w.population.fleet.cheat_spawn(1,"sedan")); await frames(30)
	var car: Node3D = w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return str(c.get_meta("fleet_record","")).begins_with("Cheat"))[0]
	car.take_driver_seat(1); await frames(90); check(car.driver_id==1 and is_instance_valid(p.vehicle),"am Steuer")
	car.condition.x = 9.0; car._update_damage_state(0.0); check(car.burning,"Wagen brennt"); await frames(30); p.health = 100; car.condition.x = 0.1; await frames(30)
	check(car.wrecked and p.health<=0,"sitzen geblieben: tödlich wie eine Granate (%d Leben)" % p.health)
	await frames(700); p.health = 100
	if p.health>0:
		p.teleport_on_foot(S+Vector3(0,0.95,0)); await frames(60); print("  ",w.population.fleet.cheat_spawn(1,"sedan")); await frames(30)
		var other: Node3D = w.population.fleet.get_node("Vehicles").get_children().filter(func(c): return str(c.get_meta("fleet_record","")).begins_with("Cheat") and not c.wrecked).back()
		p.teleport_on_foot(other.global_position+Vector3(4.6,0.9,0)); await frames(20); p.health = 100; other.condition.x = 0.0; other._update_damage_state(0.0); await frames(20)
		check(p.health<100 and p.health>0,"4,6 m daneben: verletzt (%d)" % p.health)
	p.godmode = true; p.health = 100; p.teleport_on_foot(S+Vector3(0,0.95,0)); await frames(60); w.crime.force_mask(1); await frames(60)
	# --- Hinrichten
	for id in [&"rocket_launcher",&"flamethrower"]:
		await arm(id,&"ammo_rocket" if id==&"rocket_launcher" else &"gas_cartridge"); p.teleport_on_foot(S+Vector3(0,0.95,0)); p._view_yaw = 0.0; await frames(10)
		var man := person(60,S+Vector3(0,0,-1.3)); await frames(6); man.injured_until = w.clock.seconds()+60.0; w.execution.watch(man); await frames(20)
		w.execution.request(p,&"execute"); var flew := false; var booms := false; var scars: int = w.ordnance._next_scar
		for i in 260:
			await physics_frame
			if not w.ordnance._flying.is_empty() or w.ordnance._flash.light_energy>4.0: flew = true
			if i==118 or i==150: await shot("%s_%d" % [id,i])
		booms = w.ordnance._next_scar!=scars
		check(not is_instance_valid(man) or man.health<=0,"%s: Hinrichtung tötet" % id)
		check((flew or booms)==(id==&"rocket_launcher"),"%s: %s" % [id,"Rakete explodiert" if flew or booms else "keine Rakete"])
		var corpse: Dictionary = w.bodies._bodies.get(w.bodies.latest(),{}); if id==&"flamethrower": check(not corpse.is_empty() and (corpse.corpse.wound&8192)!=0,"Opfer verkohlt (%s)" % [corpse.corpse.wound if not corpse.is_empty() else "keine Leiche"]); await shot("danach")
		w.population._remove_cheat_npc(60)
	# --- Deagle zerreißt, Glock schießt Dauerfeuer
	const Gore := preload("res://county_gore.gd"); var torn := 0
	for i in 6:
		var man := person(70,S+Vector3(0,0,-9)); await frames(8); w.field_site._last_shot.erase(1)
		var from: Vector3 = p.tracer_eye_origin(); p.teleport_on_foot(S+Vector3(0,0.95,0)); await arm(&"deagle",&"ammo_357") if i==0 else await frames(6)
		from = p.camera.global_position; var chest: Vector3 = man.global_position+Vector3.UP*1.12
		w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,from,from.direction_to(chest),&"deagle",0.0)
		await frames(4); torn += int((not is_instance_valid(man) or man.health<=0) and (int(man.wound)&Gore.TORSO)!=0 and ((int(man.wound)>>8)&7)>=3); w.population._remove_cheat_npc(70)
	check(torn>=5,"Deagle: ein Treffer zerreißt den Körper (%d von 6)" % torn)
	var glock: Dictionary = p.gear.Catalog.weapon(&"glock_auto"); check(glock.automatic and glock.slot==1 and glock.capacity==33,"Glock: Dauerfeuer, Platz 2"); await arm(&"glock_auto",&"rounds"); await shot("glock")
	# --- Hubschrauber: vorbeifliegend, knapp daneben gezielt
	w.crime._confirm(1,p.global_position); w.crime.states[1].stars = 3; w.crime._publish(1); w.population._spawn_air(Vector2i(1,0),S+Vector3(-30,45,-70)); await frames(3)
	var heli: Node3D = w.population._air_units[Vector2i(1,0)]; await frames(10)
	var eye: Vector3 = p.camera.global_position; var way: Vector3 = (heli.global_position+Vector3.UP-eye).normalized().rotated(Vector3.UP,deg_to_rad(5.0))
	w.ordnance.launch(1,&"rocket",eye+way,way); var steps := 0
	while steps<260 and is_instance_valid(heli) and not heli.downed: await physics_frame; steps += 1
	check(not is_instance_valid(heli) or heli.downed,"Hubschrauber mit einer Rakete unten (%d Schritte)" % steps)
	w.population._remove_air(Vector2i(1,0)) if w.population._air_units.has(Vector2i(1,0)) else null
	# --- Sterne: 100 Tote durch Raketen
	w.crime.states[1].stars = 1; w.crime.states[1].victims = 0; w.crime.states[1].nonlethal = false; w.crime.states[1].star_at = w.clock.seconds()-30.0; w.crime._publish(1)
	var most := 1; var dead := 0; var since: float = w.clock.seconds(); var times := {}
	for wave in 17:
		var group := []
		for i in 6: group.append(person(100+wave*6+i,S+Vector3(-4+i*1.5,0,-12)))
		await frames(4); w.ordnance.explode(S+Vector3(0,1.0,-12),7.5,1)
		for man in group: dead += int(not is_instance_valid(man) or man.health<=0)
		for k in 24:
			await frames(12); w.crime.states[1].last_seen = w.clock.seconds()
			var now_at: int = w.crime.wanted(1)
			if now_at>most: most = now_at; times[most] = snappedf(w.clock.seconds()-since,0.1)
		for i in 6: w.population._remove_cheat_npc(100+wave*6+i)
	print("  tot ",dead," Sterne ",times); check(dead>=90 and most==6,"%d Tote: %d Sterne" % [dead,most])
	# --- Drei Morde bleiben ein Stern
	w.crime.states[1].stars = 1; w.crime.states[1].victims = 0; w.crime.states[1].star_at = w.clock.seconds()-60.0
	for i in 3: w.crime.killed(1,false,p.global_position)
	await frames(120); check(w.crime.wanted(1)==1,"drei Tote: weiter ein Stern")
	w.crime.states[1].stars = 0; w.crime._publish(1)
	print("failures: %d" % failures); quit(failures)
