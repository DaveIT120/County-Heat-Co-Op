extends SceneTree
## Lautlose Morde je Nahkampfwaffe, Maske nach dem Mord, Schaden bremst nicht, Radio von außen:
## godot --headless --fixed-fps 60 --path . -s res://tests/melee_and_damage.gd

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	seed(2)
	var w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("NAHKAMPF")
	w.in_game = true
	w._show_panel(null)
	await frames(60)
	var p = w.players.get_node("1")
	p.godmode = true
	w.population.road_traffic.set_physics_process(false)
	w.population.road_traffic.reset()
	const S := Vector3(3,0.1,14)
	var serial := 60
	for item in [[&"knife",7],[&"brass_knuckles",8],[&"flashlight",9]]:
		for quiet in [true,false]:
			serial += 1
			w.gore.reset_session()
			w.crime.reset_session()
			p.gear.set_equipped(false)
			p.gear._set_carried_item(&"")
			p.gear.inventory.add(item[0],1)
			p.gear.hold_item(item[0])
			w.population._spawn_cheat_npc(serial,"civilian",Transform3D(Basis.IDENTITY,S),100)
			await frames(5)
			var victim = w.population._cheat_npcs[serial]
			p._wants_crouch = quiet
			p.teleport_on_foot(S+Vector3(0,0.95,0.95))
			p._wants_crouch = quiet
			await frames(14)
			victim.global_position = S
			victim.rotation.y = 0.0
			await frames(1)
			if quiet:
				w.execution.request(p)
				check(w.execution._active.has(1) and (int(w.execution._active[1].style)==item[1] or item[0]==&"knife" and int(w.execution._active[1].style)==11),"%s: eigener lautloser Mord" % item[0])
				if not w.execution._active.has(1): print("  Ziel ",w.execution.stealth_target(p)," Sterne ",w.crime.wanted(1)," duckt ",p._crouched," Opfer ",victim.health," ",victim.ko," ",victim.global_position," p ",p.global_position," kampf ",w.brawl.fights.keys()," tumble ",w.tumble.active(1)," alarm ",victim.call_progress," ",victim.panic_until," ",victim.armed)
				await frames(200)
				check(not is_instance_valid(victim) or victim.health<=0,"%s: Opfer tot" % item[0])
			else:
				victim.health = 1
				victim.injure_chance = 0.0
				w.field_site.melee._next_strike.clear()
				victim.health = 100
				w.field_site.melee._resolve(1,(victim.global_position+Vector3.UP*1.2-(p.global_position+Vector3.UP*0.44)).normalized(),true)
				check(w.brawl.fights.has(1) and victim.health==100 and victim.ko==0 and w.brawl.fights[1].hp>w.brawl.fights[1].most*0.8,"%s: erster Schlag eröffnet nur den Kampf" % item[0])
				var blows := 0
				while w.brawl.fights.has(1) and blows<40:
					blows += 1
					w.brawl.fights[1].guard = ""
					w.brawl._land(1,1,1,1.0)
					await frames(4)
				print("  %d Schläge" % blows," ",victim.health," ",victim.ko," inj ",victim.is_injured())
				check(victim.health<=0 if item[0]==&"knife" else victim.ko==1 and victim.health>0,"%s: %s" % [item[0],"erstochen" if item[0]==&"knife" else "k. o."])
				await frames(700)
			if quiet or item[0]==&"knife":
				check(w.crime.masked(1),"%s: Maske auf (%s)" % [item[0],"leise" if quiet else "Schlag"])
			w.brawl._end(1,"")
			w.knockout.fallen.clear(); w.population._remove_cheat_npc(serial)
			if w.bodies.carrying(1):
				w.bodies._let_go(1,false)
			p._wants_crouch = false
			await frames(80)
	# Schaden bremst nicht
	var car = w.field_site.car
	var speeds := []
	for hurt in [false,true]:
		car.global_position = w.population._ground(Vector2(-900,-250))+Vector3.UP*0.4
		car.global_transform = Transform3D(Basis(Vector3.UP,0.8),w.population._ground(Vector2(-900,-248))+Vector3.UP*0.4)
		car._heading = 0.8
		car.speed = 0.0
		car.velocity = Vector3.ZERO
		car.engine_on = true
		car.fuel = 100.0
		car.condition = Vector4(20,15,15,30) if hurt else Vector4(100,100,100,100)
		for wheel in car.wheel_entities:
			wheel.set_health(10.0 if hurt else 100.0)
		car._set_driver(1)
		p.vehicle = car
		await frames(60)
		car.speed = 0.0
		for i in 80:
			car._controls = Vector3(0,1,0)
			car._control_age = 0.0
			await physics_frame
		speeds.append(car.speed)
	check(speeds[0]>5.0 and absf(speeds[0]-speeds[1])<1.0,"kaputt genauso schnell (%.1f / %.1f m/s)" % speeds)
	# Radio
	car.station = 1
	car._refresh_dashboard()
	p._set_third_person(true)
	await frames(5)
	check(car._radio.playing and car._radio.attenuation_model==AudioStreamPlayer3D.ATTENUATION_DISABLED,"Radio läuft in der Außenansicht")
	print("failures: ",failures)
	quit(failures)
