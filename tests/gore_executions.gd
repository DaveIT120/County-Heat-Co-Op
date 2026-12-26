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
	var place: Dictionary = gore._scenes.back()
	p.teleport_on_foot(place.at+Vector3(0,1.0,1.2))
	await wait(0.5)
	var id: int = gore.reachable(p)
	check(id!=0,"Blut in Reichweite")
	gore.request_clean(id)
	await wait(0.6)
	check(gore.clean_progress(1)>0.0 and p.gear.activity_blocks_movement(),"Spieler wischt und bleibt stehen")
	await wait(Gore.CLEAN_TIME+0.8)
	check(gore.scene(id).is_empty() and gore.clean_progress(1)<0.0,"Tatort ist sauber")
	check(not is_instance_valid(limb),"Leiche ist mit weggeräumt")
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
		await wait(3.0)
		check(not execution.active(1) and victim.health==0,"%s: Opfer tot, Ablauf vorbei" % label)
		check(p.health==(110 if round==0 else 150),"%s: Leben %d" % [label,p.health])
		check((corpse().get_node_or_null("Head")==null)==(round!=3),"%s: Kopf %s" % [label,"bleibt dran" if round==3 else "zerspringt"])
		if round in [0,1,4,5]:
			check(p.gear.loaded==(0 if round==4 else 4),"%s: Schuss verbraucht" % label)
	check(p.third_person_camera.current and not execution._bars.visible,"Kamera danach wieder normal")
	# 6) Überheilung schwindet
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
	check(execution.stealth_target(p)==guard and p.gear._focus==&"choke","geduckt dahinter: würgen möglich")
	guard.rotation.y = PI
	await wait(0.2)
	check(execution.stealth_target(p)!=guard,"von vorn nicht")
	guard.rotation.y = 0.0
	await wait(0.2)
	execution.request(p)
	await wait(0.4)
	check(execution.active(1) and int(execution._active[1].style)==Execution.CHOKE and w.security.is_subdued(guard),"Würgen läuft, das Opfer kann nichts tun")
	await wait(3.2)
	check(guard.health==0 and w.crime.wanted(1)==0,"Opfer tot, keine Sterne")
	check(gore._scenes.is_empty(),"kein Blut, kein Tatort")
	check(corpse().get_node_or_null("Head")!=null and p.health==105,"Körper ganz, Leben %d" % p.health)
	print("failures: ",failures)
	quit(failures)
