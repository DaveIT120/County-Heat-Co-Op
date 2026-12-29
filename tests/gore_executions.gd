extends SceneTree
## Blut, abgerissene Teile, Verletzte, Hinrichtungen, Überheilung, Tatort und Wegwischen.
## godot --headless --fixed-fps 60 --path . -s res://tests/gore_executions.gd
const Citizen := preload("res://city_resident.gd")
const Gore := preload("res://county_gore.gd")
const Execution := preload("res://county_execution.gd")
var failures := 0
var w: Node3D
var p: CharacterBody3D
var serial := 50
const SPOT := Vector3(3,0.1,14)


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	failures += int(not ok)


func wait(seconds: float) -> void:
	for i in ceili(seconds*60.0):
		await physics_frame


func npc(model: String, at: Vector3) -> Citizen:
	serial += 1
	w.population._spawn_cheat_npc(serial,model,Transform3D(Basis.IDENTITY,at),100)
	await wait(0.15)
	var actor: Citizen = w.population._cheat_npcs[serial]
	actor.global_position = at
	actor.panic_until = -1.0
	return actor


func shoot(actor: Citizen, height: float, weapon: StringName, quiet := true) -> void:
	var goal := actor.global_position+Vector3.UP*height
	var from := p.global_position+Vector3.UP*0.6
	w.field_site._last_shot.clear()
	w.field_site._resolve_shot(1,from,from.direction_to(goal),weapon,0.0,quiet)
	await wait(0.05)


func arm(id: StringName) -> void:
	p.gear.inventory.slots.clear()
	p.gear.inventory.add(id,1)
	p.gear._weapons[id] = {"parts":p.gear.Catalog.factory_parts(id),"loaded":5}
	p.gear.equip_weapon(id)


func clear_bodies() -> void:
	for id in w.bodies._bodies.keys():
		w.bodies._erase(id)


func corpse() -> Node3D:
	return get_nodes_in_group("county_corpses").back()


func remove(actor: Citizen) -> void:
	if is_instance_valid(actor) and actor.health>0:
		actor.wound = 256
		actor.suffer(9999,actor.global_position,0,0.0)


func run() -> void:
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("GORE")
	w.in_game = true
	w.gangs.set_physics_process(false); w.characters._cast_tick = INF; w.alleys._tick = INF; w.events._wait = INF; w.population.road_traffic.set_physics_process(false)
	w._show_panel(null)
	await wait(1.0)
	p = w.players.get_node("1")
	p.teleport_on_foot(SPOT+Vector3(0,1.0,3.0))
	p._view_yaw = 0.0
	p.rotation.y = 0.0
	w.crime.put_on_mask(1)
	await wait(1.0)
	var gore: Node3D = w.gore
	var execution: Node3D = w.execution
	Citizen.injure_chance = 0.0
	# 1) Kein Teil bricht, solange die Figur lebt
	var officer := await npc("police",SPOT)
	await shoot(officer,1.0,&"rifle" if w.population.Catalog.WEAPONS.has(&"rifle") else &"light_carbine")
	check(officer.health>0 and officer.wound==0,"Treffer vor dem Tod reißt nichts ab (%d Leben)" % officer.health)
	check(gore._bits.visible and gore._splats.multimesh.visible_instance_count>0,"Treffer: Tropfen und Fleck")
	await shoot(officer,1.55,&"pump_shotgun")
	check(officer.health==0 and (officer.wound&Gore.HEAD)!=0,"Schrot in den Kopf ist tödlich und nimmt den Kopf mit")
	var body := corpse()
	check(body.get_node_or_null("Head")==null and body.get_node_or_null("Torso")!=null,"Leiche ohne Kopf")
	check(gore._bits.multimesh.visible_instance_count>=30,"Stücke und Tropfen fliegen (%d)" % gore._bits.multimesh.visible_instance_count)
	w.crime.states.clear()
	w.crime.put_on_mask(1)
	# 2) Bein mit Schrot: getrenntes Teil verschwindet
	var civilian := await npc("civilian",SPOT+Vector3(1.6,0,0))
	await shoot(civilian,0.4,&"pump_shotgun")
	var limb := corpse()
	check(limb._severed.size()==1 and String(limb._severed[0].name).begins_with("Shin"),"Schrot ins Bein: Unterschenkel ab")
	check(not gore._scenes.is_empty(),"Tatort gemerkt")
	await wait(8.0)
	check(limb._severed.is_empty() and is_instance_valid(limb),"abgerissenes Teil ist nach ein paar Sekunden weg, die Leiche bleibt")
	check(not gore._bits.visible,"Stücke sind weg, nichts wird mehr gezeichnet")
	# 3) Wegwischen
	# Unter einer Leiche wischt man erst, wenn sie weg ist; hier zählt die Lache daneben.
	var place: Dictionary = gore._scenes.filter(func(entry): return entry.body=="").back()
	p.teleport_on_foot(place.at+Vector3(0,1.0,1.2))
	await wait(0.5)
	var id: int = gore.reachable(p)
	check(id!=0,"Blut in Reichweite")
	gore.request_clean(id)
	await wait(0.6)
	check(gore.clean_progress(1)>0.0 and p.gear.activity_blocks_movement(),"Spieler wischt und bleibt stehen")
	await wait(Gore.CLEAN_TIME+0.8)
	check(gore.scene(id).is_empty() and gore.clean_progress(1)<0.0,"Tatort ist sauber")
	check(is_instance_valid(limb),"Leiche bleibt liegen, bis sie jemand wegträgt")
	for left in w.bodies._bodies.keys():
		w.bodies._erase(left)
	await wait(0.2)
	for other in gore._scenes.duplicate():
		gore._drop_scene(other.id,true)
	# 4) Zeuge findet Blut
	var dead := await npc("civilian",SPOT+Vector3(-1.0,0,0))
	await shoot(dead,1.55,&"pistol")
	p.teleport_on_foot(SPOT+Vector3(0,1.0,22.0))
	var witness := await npc("civilian",SPOT+Vector3(-1.0,0,4.0))
	witness.rotation.y = 0.0
	await wait(1.0)
	check(witness.call_progress>=0.0,"Zivilist sieht das Blut und ruft an")
	check(w.crime.wanted(1)==0,"noch keine Sterne während des Anrufs")
	await wait(3.6)
	check(w.crime.wanted(1)==1,"nach dem Anruf ein Stern")
	remove(witness)
	clear_bodies()
	for other in gore._scenes.duplicate():
		gore._drop_scene(other.id,true)
	# 5) Verletzte und Hinrichtungen in jeder Art
	p.gear.give_full_kit()
	await wait(0.4)
	for round in 6:
		w.crime.reset_session()
		w.crime.put_on_mask(1)
		for unit in w.population._dispatches.duplicate():
			w.population._free_unit(unit)
			w.population._dispatches.erase(unit)
		w.population._pending_units.clear()
		clear_bodies()
		var at := SPOT+Vector3(float(round)*0.2-0.5,0,-1.0)
		p.teleport_on_foot(at+Vector3(0,0.95,1.7))
		p._view_yaw = 0.0
		p.health = 60 if round==0 else 100
		Citizen.injure_chance = 1.0
		var victim := await npc("police" if round%2 else "civilian",at)
		victim.health = 20
		await shoot(victim,1.0,&"pistol")
		Citizen.injure_chance = 0.0
		if round==0:
			check(victim.is_injured() and w.security.is_subdued(victim),"Körpertreffer mit der Pistole lässt verletzt zurück")
		var label: String = ["Pistole","Gewehr","Fäuste","Messer","leere Waffe","Schrotflinte, Außenansicht"][round]
		p._set_third_person(round==5)
		p.gear.set_equipped(false)
		p.gear._set_carried_item(&"")
		match round:
			0: arm(&"pistol")
			1,4: arm(&"light_carbine")
			3:
				p.gear.inventory.add(&"knife",1)
				p.gear.hold_item(&"knife")
			5: arm(&"pump_shotgun")
		await wait(0.5)
		if round in [0,1,4,5]:
			p.gear.loaded = 0 if round==4 else 5
		check(execution.target(p)==victim,"%s: Verletzter ist Ziel" % label)
		execution.request(p)
		await wait(0.3)
		var expected: int = [Execution.PISTOL,Execution.LONG,Execution.FISTS,Execution.KNIFE,Execution.BUTT,Execution.LONG][round]
		check(execution.active(1) and int(execution._active[1].style)==expected,"%s: richtiger Ablauf" % label)
		p.apply_damage(40,at)
		check(p.health==(60 if round==0 else 100),"%s: währenddessen kein Schaden" % label)
		if round==5:
			check(execution._cam.current and execution._bars.visible,"Außenansicht: Kinokamera an")
		await wait(2.1)
		for i in 90:
			if not execution.active(1): break
			await physics_frame
		check(not execution.active(1) and victim.health==0,"%s: Opfer tot, Ablauf vorbei" % label)
		if round==0:
			p.apply_damage(30,at)
		check(p.health==(110 if round==0 else 150),"%s: Leben %d" % [label,p.health])
		check((corpse().get_node_or_null("Head")==null)==(round!=3),"%s: Kopf %s" % [label,"bleibt dran" if round==3 else "zerspringt"])
		if round in [0,1,4,5]:
			check(p.gear.loaded==(0 if round==4 else 4),"%s: Schuss verbraucht" % label)
	check(p.third_person_camera.current and not execution._bars.visible,"Kamera danach wieder normal")
	# 6) Überheilung schwindet
	w.crime.reset_session()
	w.crime.put_on_mask(1)
	w.population._pending_units.clear()
	for unit in w.population._dispatches.duplicate():
		w.population._remove_unit(unit.serial)
	await wait(14.0)
	check(p.health<150 and p.health>=100,"Überheilung schwindet (%d)" % p.health)
	# 7) Verbluten
	Citizen.injure_chance = 1.0
	var bleeding := await npc("civilian",SPOT+Vector3(0,0,-2.0))
	await shoot(bleeding,1.0,&"pistol")
	check(bleeding.is_injured(),"zweites Opfer verletzt")
	await wait(9.0)
	check(bleeding.is_injured(),"lebt nach 9 Sekunden noch")
	await wait(1.6)
	check(bleeding.health==0 and execution._injured.is_empty(),"verblutet ohne Hilfe")
	# 8) Lautlos von hinten
	Citizen.injure_chance = 0.0
	w.crime.reset_session()
	w.crime.put_on_mask(1)
	for other in gore._scenes.duplicate():
		gore._drop_scene(other.id,true)
	var guard := await npc("police",SPOT+Vector3(0,0,-1.0))
	guard.rotation.y = 0.0
	p.teleport_on_foot(SPOT+Vector3(0,0.95,0.1))
	p._view_yaw = 0.0
	p.health = 80
	await wait(0.2)
	check(execution.stealth_target(p)==null,"stehend kein lautloser Angriff")
	p._wants_crouch = true
	await wait(0.6)
	check(execution.stealth_target(p)==guard and p.gear._finisher==&"choke","geduckt dahinter: würgen möglich")
	guard.rotation.y = PI
	guard.force_update_transform()
	check(not execution._can_choke(p,guard,0.0),"von vorn nicht")
	guard.rotation.y = 0.0
	guard.force_update_transform()
	execution.request(p)
	await wait(0.4)
	check(execution.active(1) and int(execution._active[1].style)==Execution.CHOKE and w.security.is_subdued(guard),"Würgen läuft, das Opfer kann nichts tun")
	await wait(3.2)
	check(guard.health==0 and w.crime.wanted(1)==0,"Opfer tot, keine Sterne")
	check(gore._scenes.all(func(s): return s.body!=""),"kein Blut, nur die Leiche selbst verrät etwas")
	check(corpse().get_node_or_null("Head")!=null and p.health==105,"Körper ganz, Leben %d" % p.health)
	# Tragen, ablegen, wieder aufheben, werfen, übers Geländer
	p._wants_crouch = false
	var bodies: Node3D = w.bodies
	var held: String = bodies.carried_by(1)
	check(held!="" and p.gear.dragging() and not p.gear.equipped,"die Leiche liegt gleich in den Armen")
	var hung: Node3D = bodies._bodies[held].corpse
	await wait(0.6)
	check(hung.resting_place().y>p.global_position.y-0.5,"sie hängt, statt am Boden zu liegen")
	var start := p.global_position
	for i in 90:
		p._move_local(1.0/60.0,Vector2(0,-1),false)
		await physics_frame
	var walked := p.global_position.distance_to(start)
	check(walked>1.5 and walked<9.0 and hung.resting_place().distance_to(p.global_position)<1.3,"sie kommt mit, langsamer als normal (%.1f m)" % walked)
	var press := func(action: StringName) -> void:
		var event := InputEventAction.new(); event.action = action; event.pressed = true
		p.input_enabled = true
		p.gear.handle_input(event)
	press.call(&"inspect_weapon"); await wait(0.2)
	check(p.gear.dragging(),"F legt die Leiche nicht ab")
	press.call(&"interact")
	await wait(4.0)
	check(not p.gear.dragging() and hung.resting_place().y<0.6 and is_instance_valid(hung._baked),"abgelegt, liegt still und ist zusammengefasst")
	p.teleport_on_foot(hung.resting_place()+Vector3(0,0.9,0.9))
	await wait(0.4)
	check(p.gear._finisher==&"grab_body","Taste bietet Tragen an")
	p.gear._focus = &""
	press.call(&"interact")
	await wait(0.7)
	check(p.gear.dragging() and hung._baked==null,"E: wieder aufgehoben")
	bodies.request_release(true)
	await wait(0.15)
	check(hung._parts[0].linear_velocity.length()>0.8,"geworfen")
	await wait(3.0)
	# Geländer: 1 m hohe Wand, dahinter 9 m Tiefe
	var deck := Vector3(40,60,40)
	for box in [[Vector3(6,0.2,3),Vector3(0,-0.1,0)],[Vector3(6,1.0,0.1),Vector3(0,0.5,-1.45)],[Vector3(12,0.4,14),Vector3(0,-9.0,-7)]]:
		var slab := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[0]
		slab.add_child(shape)
		w.add_child(slab)
		slab.global_position = deck+box[1]
	hung.pick_up()
	hung.let_go(deck+Vector3(0,0.6,0.3)-hung.resting_place(),Vector3.ZERO)
	p.teleport_on_foot(deck+Vector3(0,0.95,-0.5))
	p._view_yaw = 0.0
	p.rotation.y = 0.0
	await wait(1.0)
	bodies.request_grab(held)
	await wait(0.6)
	check(bodies.railing(p)>0.5,"Geländer erkannt (%.2f m)" % bodies.railing(p))
	gore.reset_session()
	bodies.request_release(true)
	await wait(4.5)
	check(hung.resting_place().y<deck.y-7.5,"über das Geländer geworfen (%.1f m tief)" % (deck.y-hung.resting_place().y))
	check(gore._bits_end>0.0,"Aufschlag hinterlässt Blut")
	p.set_physics_process(false)
	p.global_position = hung.resting_place()+Vector3(0,2,150)
	await wait(1.5)
	check(is_instance_valid(hung),"nach 150 m liegt sie noch da")
	p.global_position = hung.resting_place()+Vector3(0,2,215)
	await wait(1.5)
	check(not is_instance_valid(hung),"nach über 200 m ist sie weg")
	p.set_physics_process(true)
	p.teleport_on_foot(SPOT+Vector3(0,1,0))
	await wait(0.5)
	# 9) Sterne brauchen länger
	w.crime.reset_session()
	w.crime.put_on_mask(1)
	w.crime._confirm(1,p.global_position)
	for i in 4:
		w.crime.killed(1,false,p.global_position)
	check(w.crime.wanted(1)==1,"vier Zivilisten: weiter ein Stern")
	for i in 6:
		w.crime.killed(1,true,p.global_position)
	check(w.crime.wanted(1)==1,"kein zweiter Stern kurz nach dem ersten")
	w.crime._state(1).star_at -= 30.0
	w.crime.killed(1,false,p.global_position)
	check(w.crime.wanted(1)==2,"nach der Wartezeit der zweite Stern")
	# 10) Kopf im Zimmer: rundum Blut
	gore.reset_session()
	for site in w.city.get_children():
		if site.get_meta("kind","") in ["house","apartment"] and w.lighting.has_rooms(site):
			var rooms: Array = w.lighting._floor_rooms(site,0).filter(func(r): return r.rect.get_area()>14.0)
			if rooms.is_empty():
				continue
			var middle: Vector2 = rooms[0].rect.get_center()
			p.teleport_on_foot(site.to_global(Vector3(middle.x,1.0,middle.y)))
			break
	await wait(2.5)
	gore.death(p.global_position+Vector3.UP*0.7,p.global_basis.x*2.0,Gore.HEAD|3<<8)
	await wait(0.5)
	var walls := 0
	for i in gore._splats.multimesh.visible_instance_count:
		walls += int(gore._splat_look[i].g>0.5 and gore._splat_at[i].y>p.global_position.y-0.6)
	check(walls>=30 and gore._flying.is_empty(),"Kopfschuss im Zimmer: %d Flecken an Wänden und Decke" % walls)
	# 11) Eigener Tod: Leichen, Blut und Anrufe sind weg, fremde Taten bleiben
	w.crime.states.clear()
	var caller := await npc("civilian",p.global_position-Vector3.UP*0.95+p.global_basis.z*1.5)
	var victim := await npc("civilian",p.global_position-Vector3.UP*0.95-p.global_basis.z*1.5)
	victim.wound = 256; victim.suffer(9999,p.global_position,1,0.5)
	await wait(0.5)
	gore.add_scene(p.global_position+Vector3(40,0,0),77)
	w.crime._start_call(1,p.global_position,caller,true)
	check(bodies._bodies.values().any(func(b): return b.killer==1) and gore._scenes.any(func(s): return s.peer==1),"vor dem Tod: Leiche und Tatort da")
	p.godmode = false; p.health = 5
	p.apply_damage(400,p.global_position+Vector3(3,0,0))
	check(p.health==0 and not w.crime._calls.has(1) and caller.call_progress<0.0,"Tod bricht den laufenden Anruf ab")
	await wait(7.4)
	check(p.health==100 and not bodies._bodies.values().any(func(b): return b.killer==1) and not gore._scenes.any(func(s): return s.peer==1),"nach dem Tod: eigene Leichen und Tatorte sind weg")
	check(gore._scenes.any(func(s): return s.peer==77) and w.crime.wanted(1)==0,"fremder Tatort bleibt, keine Sterne")
	# 12) Anzeige über Zeugen verschwindet im selben Moment, in dem sie sterben
	w.crime.states.clear(); w.crime.put_on_mask(1); await wait(1.2)
	var onlooker := await npc("civilian",p.global_position-Vector3.UP*0.95-p.global_basis.z*2.0)
	w.security._suspicion[1] = {onlooker.get_instance_id():{"value":0.6,"at":onlooker.global_position,"seen":true,"hold_until":w.clock.seconds()+3.4}}
	w.security._send_awareness(1,[] as Array[NodePath])
	var shown: int = p.hud.witness_cues.size()
	remove(onlooker)
	check(shown>=1 and p.hud.witness_cues.size()==shown-1,"Zeuge tot: Anzeige sofort weg (%d -> %d)" % [shown,p.hud.witness_cues.size()])
	await wait(0.5)
	check(not w.security._suspicion.get(1,{}).has(onlooker.get_instance_id()),"und sie kommt nicht wieder")
	# 13) Jede Waffe: Schrot verletzt nur (alle Kugeln eines Schusses), danach Hinrichtung
	Citizen.injure_chance = 1.0
	w.crime.states.clear(); w.crime.put_on_mask(1)
	p.teleport_on_foot(SPOT+Vector3(0,1.0,1.7)); p._view_yaw = 0.0; p.rotation.y = 0.0; await wait(1.0)
	var styles := {}
	for tool: StringName in [&"pump_shotgun",&"knife",&"brass_knuckles",&"flashlight",&""]:
		p.gear._set_carried_item(&""); p.gear.set_equipped(false)
		var prey := await npc("civilian",SPOT+Vector3(0,0,0.1))
		if tool==&"pump_shotgun":
			p.gear.inventory.slots.clear(); p.gear.inventory.add(tool,1)
			p.gear._weapons[tool] = {"parts":p.gear.Catalog.factory_parts(tool),"loaded":5}; p.gear.equip_weapon(tool)
			for pellet in 8:
				prey.wound_power = 3; prey.wound_point = prey.global_position+Vector3.UP*1.0
				prey.receive_shot(31,p.global_position,1,1.3,prey.wound_point)
		else:
			if tool!=&"": p.gear.inventory.add(tool,1); p.gear.hold_item(tool)
			prey.receive_strike(80,p.global_position,1,2.0,true)
		await wait(0.5)
		check((prey.is_injured() or prey.ko==1) and w.execution.target(p)==prey and p.gear.can_execute(),"%s: Opfer kniet, Hinrichtung möglich" % (tool if tool!=&"" else &"Fäuste"))
		w.execution.request(p); await wait(0.2)
		styles[tool] = int(w.execution._active.get(1,{}).get("style",-1))
		await wait(3.2)
		check(not is_instance_valid(prey) or prey.health==0,"und danach ist es tot")
	check(styles=={&"pump_shotgun":1,&"knife":19,&"brass_knuckles":13,&"flashlight":19,&"":19},"passende Hinrichtung je Waffe %s" % styles)
	print("failures: ",failures)
	quit(failures)
