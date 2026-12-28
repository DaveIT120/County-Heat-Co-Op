extends SceneTree
## Kasten mit Möglichkeiten, Mausrad, Hinrichten an der Kasse:
## godot --headless --fixed-fps 60 --path . -s res://tests/action_options.gd

const Box := preload("res://action_box.gd")
var failures := 0
var w
var p
var used := []


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	failures += int(not passed)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func ids() -> Array:
	return p.gear._options.map(func(row): return row.id)


func wheel(direction: int) -> void:
	p.gear.step_option(direction)
	await frames(2)


func cashier() -> Node3D:
	for site in w.city.get_children():
		if not site.has_meta("cashier_station") or site.get_meta("kind","")=="bank" or site in used:
			continue
		used.append(site)
		var at: Vector3 = site.to_global(site.get_meta("cashier_station"))
		p.teleport_on_foot(at+Vector3(0,0.95,0)+site.global_basis.x*1.6)
		await frames(120)
		var actor = w.population.get_node_or_null("Staff_%s_00_00" % site.name)
		for entry in get_nodes_in_group("county_actor"):
			if entry.has_meta("cashier") and entry.health>0 and entry.global_position.distance_to(at)<4.0:
				actor = entry
		if actor:
			return actor
	return null


func behind(actor: Node3D, distance: float) -> void:
	p.teleport_on_foot(actor.global_position+actor.global_basis.z*distance+Vector3.UP*0.95)
	p._view_yaw = actor.global_rotation.y


func run() -> void:
	check(Box.parse("[E] Tür öffnen     [F] Einschüchtern").size()==2,"Text wird in Zeilen zerlegt")
	check(Box.parse("Fahrzeug ausgebrannt.")[0].key=="","Hinweis ohne Taste")
	for pair in [["Tür öffnen","door"],["Schloss öffnen","key"],["Autotür knacken","key"],["Knife nehmen","hand"],["Tresorcode eingeben","key"],["Kofferraum öffnen","box"],["Mit Händler sprechen","talk"],["Hinsetzen","seat"],["Einsteigen","wheel"]]:
		check(Box.sign_for(pair[0])==pair[1],"Zeichen für %s: %s" % [pair[0],Box.sign_for(pair[0])])
	w = load("res://world.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	w._start_solo("KASTEN")
	w.in_game = true
	w._show_panel(null)
	await frames(90)
	p = w.players.get_node("1")
	p.godmode = true
	w.population._event_at = INF
	for silent in [false,true]:
		var actor: Node3D = await cashier()
		check(actor!=null,"jemand an der Kasse")
		if not actor:
			break
		# Auftraggeber darf man nicht hinrichten: hier steht ein gewöhnlicher Kassierer.
		actor.profile = actor.profile.duplicate(); actor.profile.erase("merchant")
		p.gear.set_equipped(false)
		p.gear._set_carried_item(&"")
		if p.gear.inventory.count(&"knife")==0:
			p.gear.inventory.add(&"knife",1)
		p.gear.hold_item(&"knife")
		p._wants_crouch = silent
		behind(actor,0.95)
		await frames(25)
		behind(actor,0.95)
		p._wants_crouch = silent
		await frames(16)
		print("  Auswahl: ",p.gear._options.map(func(row): return row.text))
		check(&"execute" in ids(),"Hinrichten an der Kasse")
		if silent:
			check(&"choke" in ids(),"lautlos an der Kasse")
		var goal := &"choke" if silent else &"execute"
		for i in 6:
			if p.gear._finisher==goal:
				break
			await wheel(1)
		check(p.gear._finisher==goal,"mit dem Mausrad gewählt: %s" % goal)
		p.gear._take_pressed = true
		await frames(4)
		check(w.execution.active(1) and (int(w.execution._active[1].style) in [7,11])==silent,"richtige Art")
		await frames(200)
		check(not is_instance_valid(actor) or actor.health<=0,"tot")
		await frames(20)
		if w.bodies.carrying(1):
			w.bodies.request_release(false)
		w.crime.reset_session()
		w.population._actor_states.clear()
		await frames(30)
	# Zwei Leichen-Aktionen und Beute nebeneinander
	const S := Vector3(3,0.1,14)
	w.population.road_traffic.set_physics_process(false)
	w.population.road_traffic.reset()
	p._wants_crouch = false
	p.teleport_on_foot(S+Vector3.UP*0.95)
	p._view_yaw = 0.0
	w.population._spawn_cheat_npc(77,"civilian",Transform3D(Basis.IDENTITY,S+Vector3(0.2,0,-0.8)),100)
	await frames(5)
	w.population._cheat_npcs[77].suffer(9999,S,1,0.0)
	await frames(60)
	w.field_site.spawn_collectible(&"gold_watch",1,{},S+Vector3(0,0.3,-1.1))
	p.camera.rotation.x = -0.9
	await frames(40)
	print("  Auswahl: ",p.gear._options.map(func(row): return row.text))
	check(&"focus" in ids() and &"grab_body" in ids() and &"clean" in ids(),"Uhr, Leiche und Blut zur Wahl")
	check(p.gear._finisher==&"","zuerst die Beute")
	for i in 5:
		if p.gear._finisher==&"grab_body":
			break
		await wheel(1)
	p.gear._take_pressed = true
	await frames(4)
	check(w.bodies.carrying(1),"mit dem Mausrad: Leiche tragen")
	print("DONE ",failures)
	quit(failures)
