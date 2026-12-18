extends SceneTree
## Reproduziert die Minispiel-Bugs mit echter Blickrichtung (Raycast wie im Spiel):
## Kanalgitter, Kühlmittel (zweimal), Sicherheitstechnik nach dem Bohreraufbau.
const Quest := preload("res://heist_central/heist_quest.gd")
var failures := 0
var world: Node3D
var player: CharacterBody3D
var heist: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func frames(n := 3) -> void:
	for i in n:
		await physics_frame

## Stellt den Spieler vor ein Ziel, schaut darauf und drückt E wie im Spiel.
func press_at(area: Area3D, label: String) -> StringName:
	var target := area.global_position
	var away := Vector3(1,0,0.4).normalized()
	for attempt in 12:
		var dir := away.rotated(Vector3.UP, attempt*TAU/8.0) if attempt<8 else Vector3(-1,0,0).rotated(Vector3.UP,(attempt-9)*0.3)
		var stand := target+dir*(1.4 if attempt<8 else 1.2)
		stand.y = target.y-0.6
		player.global_position = stand
		player.velocity = Vector3.ZERO
		await frames(2)
		var cam: Camera3D = player.camera
		cam.make_current()
		cam.look_at(target)
		await frames(2)
		var focus: StringName = player.field_site.looked_at(player)
		if String(focus)==String(area.get_meta("interaction",&"")):
			player.gear._focus = focus
			player.gear._interact()
			await frames(2)
			return focus
	var cam2: Camera3D = player.camera
	var q := PhysicsRayQueryParameters3D.create(cam2.global_position,target,3)
	q.collide_with_areas = true
	q.exclude = [player.get_rid()]
	var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	print("  no line of sight to ",label," layer=",area.collision_layer," hit=",h.get("collider")," at ",h.get("position")," target ",target)
	return &""

func game_open(skill: String) -> bool:
	return is_instance_valid(heist._game) and heist._game_skill==skill

func run() -> void:
	world = load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Minigame QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	player = world.players.get_node("1") as CharacterBody3D
	heist = world.heist
	player.set_physics_process(false)
	player.third_person = false
	await frames(5)
	# Kanal (Route b): Gitter abschrauben, abbrechen, erneut.
	heist.debug(PackedStringArray(["start","b"]),player)
	heist.quest.scene = ""
	heist._begin_infiltration()
	await frames(3)
	var drain: Area3D = heist.entries.markers.drain
	await press_at(drain,"drain")
	check(game_open("drain"),"Kanalgitter-Minispiel öffnet")
	heist.cancel_lock()
	await frames(3)
	check(not is_instance_valid(heist._game),"Abbrechen schließt das Fenster")
	await press_at(drain,"drain")
	check(game_open("drain"),"Kanalgitter-Minispiel öffnet erneut nach Abbruch")
	# Fenster geht beim Spieler verloren (z. B. Fokuswechsel), der Host hält die Aktion noch.
	heist._close_minigame()
	await frames(3)
	check(heist._operations.has(1),"Host hält die laufende Aktion")
	await press_at(drain,"drain")
	check(game_open("drain"),"Kanalgitter-Minispiel öffnet beim nächsten E sofort wieder")
	heist._close_minigame()
	heist._operations.clear()
	# Sturm + Bohrer
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	heist._start_boss(false)
	heist.quest.scene = ""
	heist._begin_roof_fight()
	heist.boss.suffer(5000,player.global_position,1)
	heist.quest.scene = ""
	heist._place_key()
	player.global_position = heist._markers.key.global_position
	heist._handle(1,"key",null)
	heist.van.global_position = heist._path[-1]
	heist._path_index = heist._path.size()
	heist._finish_van_drive()
	for id in heist.PART_NAMES:
		heist._update_objects()
		player.global_position = heist._part_nodes[id].marker.global_position
		heist._handle(1,"part_"+id,null)
		player.global_position = heist._markers.drill.global_position
		heist._handle(1,"drill",null)
	check(heist.quest.drill_parts.size()==3,"Bohrer aufgebaut")
	# c6 abwarten wie im Spiel
	var until := Time.get_ticks_msec()+20000
	while not heist.quest.scene.is_empty() and Time.get_ticks_msec()<until:
		await frames(5)
	check(heist.quest.scene.is_empty(),"c6 endet von selbst")
	print("  input_enabled after c6: ",player.input_enabled)
	heist._update_objects()
	await frames(3)
	await press_at(heist._markers.security_panel,"security_panel")
	check(game_open("security_panel"),"Sicherheitstechnik öffnet nach dem Bohreraufbau")
	heist.cancel_lock()
	await frames(3)
	# Blick knapp daneben (Wand): Nahbereich findet das Schaltpult trotzdem.
	var panel: Area3D = heist._markers.security_panel
	player.camera.make_current()
	var side := panel.global_position+Vector3(0.0,-0.3,0.0)
	var found := false
	for k in 16:
		var dir := Vector3(1,0,0).rotated(Vector3.UP,k*TAU/16.0)
		player.global_position = panel.global_position+dir*0.95-Vector3.UP*0.55
		await frames(2)
		player.camera.look_at(panel.global_position+Vector3.UP*1.4+dir.cross(Vector3.UP)*0.2)
		await frames(1)
		if player.field_site.looked_at(player)==&"" and heist.nearby_focus(player)==&"heist_security_panel":
			found = true
			break
	check(found,"Schaltpult per Nahbereich erreichbar, wenn der Blickstrahl daneben geht")
	# Gesperrte Steuerung ohne offenes Fenster wird freigegeben.
	player.input_enabled = false
	await frames(4)
	var t := Time.get_ticks_msec()+4000
	while not player.input_enabled and Time.get_ticks_msec()<t:
		await process_frame
	check(player.input_enabled,"festhängende Steuerung wird freigegeben")
	# Störung 1
	heist.quest.fault = "Überhitzung"
	heist._publish()
	await frames(3)
	await press_at(heist._markers.drill,"drill")
	check(game_open("fix"),"Kühlmittel-Minispiel öffnet (1. Störung)")
	heist._operations[1].start = world.clock.seconds()-10.0
	heist._handle(1,"minigame_done","fix")
	heist._close_minigame()
	heist.quest.fault = "Bohrkrone blockiert"
	heist._publish()
	await frames(3)
	await press_at(heist._markers.drill,"drill")
	check(game_open("fix"),"Kühlmittel-Minispiel öffnet erneut (2. Störung)")
	print("failures: ",failures)
	quit(1 if failures>0 else 0)
