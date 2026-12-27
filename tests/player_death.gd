extends SceneTree
## Tod des Spielers, Blut, Taser und Waffen der Polizei:
## godot --headless --fixed-fps 60 --path . -s res://tests/player_death.gd

const Gore := preload("res://county_gore.gd")
const Wounds := preload("res://county_wounds.gd")
var failures := 0
var w
var p


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func until(test: Callable, seconds: float) -> bool:
	for i in int(seconds*60.0):
		if test.call():
			return true
		await physics_frame
	return false


func corpse_overlap(corpse: Node3D) -> float:
	# Liter, die Rumpf und Kopf mit den übrigen Teilen teilen.
	var boxes := {}
	for body in corpse._parts:
		var shape: CollisionShape3D = body.get_children().filter(func(child): return child is CollisionShape3D)[0]
		boxes[body] = AABB(shape.position-shape.shape.size*0.5,shape.shape.size)
	var total := 0.0
	for a in corpse._parts:
		for b in corpse._parts:
			if a==b:
				continue
			var into: Transform3D = b.global_transform.affine_inverse()*a.global_transform
			var hits := 0
			for i in 125:
				var at: Vector3 = boxes[a].position+boxes[a].size*Vector3((i%5+0.5)/5.0,(i/5%5+0.5)/5.0,(i/25+0.5)/5.0)
				hits += int(boxes[b].grow(-0.01).has_point(into*at))
			total += hits/125.0*boxes[a].get_volume()*500.0
	return total


func run() -> void:
	seed(12)
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("TOD")
	w.in_game = true
	w._show_panel(null)
	await frames(90)
	p = w.players.get_node("1")
	w.population.road_traffic.set_physics_process(false)
	w.population.road_traffic.reset()
	w.population._event_at = INF
	w.population._patrol_at = INF
	const S := Vector3(3,0.1,14)
	# Leichen
	var worst := 0.0
	for i in 6:
		var at := S+Vector3(i*1.6-4.0,0,-3)
		w.population._spawn_cheat_npc(80+i,"civilian",Transform3D(Basis(Vector3.UP,i*1.1),at),100)
		await frames(4)
		var victim = w.population._cheat_npcs[80+i]
		victim.wound = Gore.DRY
		victim.suffer(9999,at+Vector3(1,0,0.4).rotated(Vector3.UP,i*0.9)*2.0,1,1.0)
	await frames(330)
	for id in w.bodies._bodies:
		var corpse = w.bodies._bodies[id].corpse
		worst = maxf(worst,corpse_overlap(corpse))
		if corpse._baked:
			var bounds: Array = corpse._baked.get_children().filter(func(node): return node is MeshInstance3D and node.mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_INDEX)
			var used := 0
			for node in bounds:
				used += node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()
			var wanted := 0
			for part in corpse._merged:
				if part is MeshInstance3D:
					var data: Array = part.mesh.surface_get_arrays(0)
					wanted += data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX]!=null and not data[Mesh.ARRAY_INDEX].is_empty() else data[Mesh.ARRAY_VERTEX].size()
			check(used==wanted,"liegende Leiche behält alle Teile (%d von %d)" % [used,wanted])
	check(worst<9.0,"Körperteile stecken nicht ineinander (höchstens %.1f l)" % worst)
	for id in w.bodies._bodies.keys():
		w.bodies._erase(id)
	# Blut
	p.teleport_on_foot(S+Vector3.UP*0.95)
	await frames(10)
	w.wounds.touched(p.global_position+Vector3(0.1,0.2,0.1),1)
	await frames(5)
	check(w.wounds._drips.has(1) and p.model.get_meta("crew_body").get_shader_parameter("blood")>0.1,"getroffen: Blut am Körper und eine Spur")
	# Tod
	var torn := 0
	for i in 60:
		torn += int((Wounds.fatal(3,Vector3(0,1.15,0),2.5)&(Gore.HEAD|Gore.TORSO))!=0)
	check(torn==60,"Schrot aus der Nähe zerreißt Kopf oder Rumpf")
	check((Wounds.fatal(1,Vector3(0,1.15,0),2.5)&(Gore.HEAD|Gore.TORSO))==0,"eine Pistolenkugel in die Brust nicht")
	p.take_bullet(3,p.global_position+Vector3(0,0.68,-0.1),p.global_position+Vector3(0,0.6,-2.5))
	p.apply_damage(500,p.global_position+Vector3(0,0,-2.5))
	await frames(6)
	check(p.health==0 and w.wounds._cam.current and not p.hud.visible,"Kamera zeigt den eigenen Tod")
	await frames(60)
	check(is_instance_valid(w.wounds._corpse) and w.wounds._cam.global_position.distance_to(w.wounds._corpse.resting_place())<5.0,"sie bleibt bei der Leiche")
	check(w.wounds._corpse.wound&Gore.HEAD,"Kopfschuss mit der Flinte")
	await frames(230)
	check(w.wounds._title.text=="K. I. A" and w.wounds._title.modulate.a>0.8 and w.wounds._shade.color.a>0.95,"schwarz, K. I. A")
	check(await until(func(): return p.health==100,4.0),"aufgewacht")
	await frames(90)
	check(not w.wounds._cam.current and p.hud.visible and not w.wounds._shade.visible,"Ansicht wieder normal")
	check(p.model.get_meta("crew_body").get_shader_parameter("blood")==0.0,"wieder sauber")
	# Taser
	var stops = w.traffic_stops
	var officer: Node3D
	w.population._spawn_cheat_npc(95,"police",Transform3D(Basis.IDENTITY,p.global_position+Vector3(0,-0.8,-3)),100)
	await frames(10)
	officer = w.population._cheat_npcs[95]
	var needs := []
	stops._tased.clear()
	for round in 8:
		var unit := {"aim":5.0,"recharge":0.0}
		stops._immune.clear()
		await until(func():
			unit.recharge = 0.0
			unit.aim = 5.0
			stops.tase(1,unit,officer,p,null,20.0,w.clock.seconds(),0.1)
			return stops.phase(1)>=0,5.0)
		if stops.phase(1)!=stops.STUN:
			check(false,"Treffer %d nimmt nie von allein fest" % (round+1))
			break
		needs.append(stops._need)
		# Zehnmal in der Sekunde: so schnell drückt kaum jemand.
		for press in 60:
			if stops.phase(1)!=stops.STUN:
				break
			stops.press_free()
			await frames(6)
		if stops.phase(1)<0:
			check(p.input_enabled,"Treffer %d: losgerissen (%d)" % [round+1,needs.back()])
		else:
			break
		await frames(5)
	check(needs.size()>=4 and needs.size()<=7,"irgendwann nicht mehr zu schaffen: %s" % [needs])
	check(needs[0]<needs[1] and needs[1]<needs[2],"wird jedes Mal schwerer")
	check(await until(func(): return w.wounds._title.text=="Arrested",8.0),"Arrested")
	await frames(300)
	check(stops.phase(1)<0 and p.input_enabled,"auf der Wache, frei")
	# Wer nicht drückt, wird festgenommen
	officer.global_position = p.global_position+Vector3(0,-0.8,-2)
	stops._tased.clear()
	stops._immune.clear()
	await until(func():
		stops.tase(1,{"aim":5.0,"recharge":0.0},officer,p,null,20.0,w.clock.seconds(),0.1)
		return stops.phase(1)>=0,5.0)
	check(stops.phase(1)==stops.STUN and await until(func(): return stops.phase(1)==stops.ARREST,7.0),"nicht gewehrt: festgenommen")
	# Arm ab
	await frames(420)
	w.crime.reset_session()
	p.godmode = true
	p.teleport_on_foot(S+Vector3(0,0.95,8))
	# Ein Arm weg: Der Polizist lässt die Flinte fallen und schießt mit der anderen Hand und Pistole weiter.
	for side in 2:
		w.population._spawn_cheat_npc(105+side,"police",Transform3D(Basis(Vector3.UP,PI),S+Vector3(side*2.0,0,2)),100)
		await frames(8)
		var cop = w.population._cheat_npcs[105+side]
		cop.duty_weapon = &"pump_shotgun"
		cop.armed = true
		var lying: int = w.field_site._pickups.size()
		cop.wound_power = 3
		cop.wound_point = cop.to_global(Vector3(-0.27 if side==0 else 0.27,1.2,0))
		cop.receive_shot(200,p.global_position,1,1.0,cop.wound_point)
		cop.armed = true
		check(cop.lost_arms==Gore.ARM[side] and cop.armed and not cop.maimed() and cop.duty_weapon==&"pistol","Arm %d ab: kämpft mit der Pistole weiter" % side)
		check(w.field_site._pickups.size()==lying+1,"die Flinte liegt am Boden")
		cop.response_look = p.global_position
		cop.pose(0.016,Vector3.ZERO,"Im Einsatz",false)
		check(cop.body._held_pistol.get_parent()==cop.body._forearms[1-side],"Pistole in der anderen Hand")
		check(cop.take_death_items().all(func(item): return item.id!=&"pistol"),"die Pistole lässt er beim Tod nicht fallen")
		cop.wound_power = 3
		cop.wound_point = cop.to_global(Vector3(0.27 if side==0 else -0.27,1.2,0))
		await frames(25)
		cop.receive_shot(200,p.global_position,1,1.0,cop.wound_point)
		cop.armed = true
		check(cop.lost_arms==6 and not cop.armed and cop.maimed(),"beide Arme ab: rennt weg")
	for model in ["civilian"]:
		var serial := 111
		w.population._spawn_cheat_npc(serial,model,Transform3D(Basis(Vector3.UP,PI),S+Vector3(0,0,2)),100)
		await frames(8)
		var target = w.population._cheat_npcs[serial]
		target.armed = true
		var begin: Vector3 = target.global_position
		target.wound_power = 3
		target.wound_point = target.to_global(Vector3(0.27,1.2,0))
		target.receive_shot(200,p.global_position,1,1.0,target.wound_point)
		check(target.health>0 and target.lost_arms==Gore.ARM[1] and not target.armed,"%s: Arm ab, lebt, ohne Waffe" % model)
		check(not target.body._arms[1].visible and target.body._arms[0].visible,"der andere Arm ist noch dran")
		target.armed = true
		check(not target.armed,"kann nicht mehr schießen")
		await frames(200)
		check(is_instance_valid(target) and target.health>0 and target.global_position.distance_to(begin)>4.0,"rennt weg (%.1f m)" % target.global_position.distance_to(begin))
		check(await until(func(): return not is_instance_valid(target) or target.health<=0,8.0),"verblutet")
		await frames(5)
		var left: Node3D = w.bodies._bodies[w.bodies.latest()].corpse
		check((left.wound&Gore.ARM[1])!=0 and (left.wound&Gore.ARM[0])==0,"der Leiche fehlt genau dieser Arm")
	# Rumpf weg
	w.population._spawn_cheat_npc(112,"civilian",Transform3D(Basis(Vector3.UP,PI),S+Vector3(0,0,4)),100)
	await frames(8)
	var burst = w.population._cheat_npcs[112]
	load("res://city_resident.gd").injure_chance = 0.0
	burst.wound_power = 3
	burst.wound_point = burst.to_global(Vector3(0,1.15,-0.2))
	burst.receive_shot(200,p.global_position,1,1.0,burst.wound_point)
	await frames(8)
	var rest: Node3D = w.bodies._bodies[w.bodies.latest()].corpse
	check(rest._severed.size()==5,"Schrot in die Brust: Kopf und Arme fliegen einzeln (%d Teile)" % rest._severed.size())
	await frames(460)
	check(rest._parts.size()==5 and rest.resting_place().is_finite(),"liegen bleiben Hüfte und Beine")
	# Einstellung: lautlos mit Waffe oder zusätzlich mit den Händen
	const Play := preload("res://county_play_settings.gd")
	for both in [false,true]:
		Play.both_stealth = both
		w.crime.reset_session()
		w.population._spawn_cheat_npc(120+int(both),"civilian",Transform3D(Basis.IDENTITY,S+Vector3(6,0,0)),100)
		await frames(6)
		var prey = w.population._cheat_npcs[120+int(both)]
		if p.gear.inventory.count(&"knife")==0:
			p.gear.inventory.add(&"knife",1)
		p.gear.hold_item(&"knife")
		p.teleport_on_foot(prey.global_position+Vector3(0,0.95,0.95))
		prey.rotation.y = 0.0
		p._wants_crouch = true
		await frames(16)
		prey.rotation.y = 0.0
		await frames(2)
		var offered: Array = p.gear._options.map(func(row): return row.id)
		check(&"choke" in offered and (&"strangle" in offered)==both,"Einstellung %s: %s" % ["beides" if both else "nur Waffe",offered])
		if both:
			p.gear.step_option(1)
			await frames(2)
			p.gear._take_pressed = true
			await frames(4)
			check(w.execution.active(1) and int(w.execution._active[1].style)==5,"mit den Händen gewürgt, obwohl das Messer in der Hand ist")
	Play.both_stealth = false
	# Waffen der Polizei
	var arms := {}
	for serial in 40:
		for index in 2:
			arms[w.population._issue_weapon("patrol_police",serial*3+index)] = true
	check(arms.size()==3,"Pistole, Maschinenpistole und Flinte: %s" % [arms.keys()])
	for cue in [&"shotgun",&"pump_rack"]:
		check(preload("res://field_audio.gd").track(cue)!=null,"Klang %s" % cue)
	print("DONE ",failures)
	quit(failures)
