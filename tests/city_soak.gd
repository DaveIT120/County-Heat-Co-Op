extends SceneTree
## Dauerlauf: quer durch die Altstadt, Häuser werden auf- und abgebaut, während Leute, Banden und Polizei darin unterwegs sind.
## Ein Aufruf auf ein abgebautes Haus stürzt ohne Debugger ab, darum zählt hier schon das Durchkommen.
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	seed(11); w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day"); await frames(60)
	p = w.players.get_node("1"); p.godmode = true
	var town: Node3D = w.city.infill; var opened := {}; var minutes: float = float(OS.get_environment("SOAK")) if OS.get_environment("SOAK")!="" else 3.0
	var stops := []; for i in range(0,town.houses.size(),town.houses.size()/24): stops.append(Vector3(town.houses[i][0],0,town.houses[i][1]))
	# Genau der Absturz vom 28. Dezember: Die Figur steht vor einer Zimmertür, da wird das Haus abgebaut.
	w.population._spawn_cheat_npc(70,"civilian",Transform3D(Basis.IDENTITY,Vector3(3,0.1,12)),100); await frames(5); var walker: Node3D = w.population._cheat_npcs[70]
	for i in 40:
		var row: Node3D = town.open(w.city,1200+i,w.clock.layout_epoch()); walker.global_position = row.to_global(Vector3(0,0.1,0)); walker.navigation.clear()
		walker.navigation.append({"p":walker.global_position+Vector3(0.6,0,0),"door":null,"tower":row,"floor":0,"key":0}); walker.nav_target = walker.global_position; town.close(w.city,1200+i); await frames(3)
		w.population._follow_building_route(walker,walker.global_position,2.0,1.0/60.0,0.0)
	w.population._remove_cheat_npc(70); print("PASS abgebautes Haus unter den Füßen")
	var begun := Time.get_ticks_msec(); var at := 0
	for f in int(minutes*60*60):
		if f%450==0:
			at += 1; var there: Vector3 = stops[(at*7)%stops.size()]; var spot: Dictionary = w.characters.sidewalk(Vector2(there.x,there.z)); p.teleport_on_foot((spot.at if not spot.is_empty() else there)+Vector3.UP*0.95)
			if at%3==0: w.crime._confirm(1,p.global_position); w.crime._state(1).stars = 2+at%3; w.crime._publish(1)
			elif at%3==1: w.crime._state(1).stars = 0; w.crime._publish(1)
		if f%60==0:
			for index in town.rows: opened[index] = true
			# Bewohner und Banden laufen dabei auch in Häuser hinein.
			for record in w.extras.all.values():
				if is_instance_valid(record.actor) and randf()<0.3 and not town.rows.is_empty():
					var row: Node3D = town.rows.values().pick_random()
					w.population._follow_building_route(record.actor,row.to_global(Vector3(0,row.floor_height(mini(1,row.storeys))+0.1,0)),2.0,1.0/60.0,w.clock.seconds()+f)
		await physics_frame
	print("PASS %d Häuser auf- und abgebaut, %d Sekunden Rechenzeit" % [opened.size(),(Time.get_ticks_msec()-begun)/1000]); quit(0)
