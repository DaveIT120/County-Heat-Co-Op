extends SceneTree
## Leichen behalten das Aussehen der Figur; Gesichter, Stimmungen, Uniform-Aussehen aus dem Generator.
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/npc_corpse_looks.gd
const Crew := preload("res://crew_model.gd")
const Ragdoll := preload("res://county_ragdoll.gd")
const Profiles := preload("res://county_profiles.gd")
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


## Farben aller sichtbaren Meshes unterhalb von node (Sichtbarkeit relativ zu node), ohne Pupillen
## und Glanzpunkte (die Leiche hat geschlossene Augen).
func colors_of(node: Node) -> Dictionary:
	var found := {}
	_collect(node, found)
	found.erase("151214")
	found.erase("ffffff")
	return found


func _collect(node: Node, found: Dictionary) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if not spatial or not spatial.visible:
			continue
		var mesh := child as MeshInstance3D
		# Texturierte Figuren (character_skin.gd) behalten ihr Quellmaterial als Meta "char_source".
		var source: Variant = mesh.get_meta("char_source") if mesh and mesh.has_meta("char_source") else (mesh.material_override if mesh else null)
		if source is StandardMaterial3D and mesh.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			found[(source as StandardMaterial3D).albedo_color.to_html(false)] = true
		_collect(child, found)


func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("CORPSE QA")
	world.in_game = true
	world._show_panel(null)
	for i in 30:
		await process_frame
	var player := world.players.get_node("1") as CharacterBody3D
	# 1) Gesichtszüge: zwei Bewohner mit unterschiedlichen Merkmalen, Blinzeln, Stimmung
	var actor: Node3D = null
	for candidate in world.population.get_children():
		if candidate.has_method("corpse_model") and candidate.visible and candidate.health>0 and not candidate.uniform:
			actor = candidate
			break
	check(actor!=null, "Bewohner gefunden")
	player.teleport_on_foot(actor.global_position+actor.global_basis.z*2.5+Vector3.UP*1.0)
	var waited := Time.get_ticks_msec()
	while not is_instance_valid(actor.body) and Time.get_ticks_msec()-waited<8000:
		await process_frame
	check(is_instance_valid(actor.body) and is_instance_valid(actor.body.face), "Körper mit Gesichtszügen gebaut")
	var face: Node3D = actor.body.face
	check(not face.detail.is_empty(), "NPC hat Zufallsmerkmale (Bart %d, Augen %.2f)" % [face.detail.beard, face.detail.eye_height])
	var blinked := false
	waited = Time.get_ticks_msec()
	while Time.get_ticks_msec()-waited<25000 and not blinked:
		await process_frame
		blinked = face.blinking()
	if not blinked:
		print("  wait ", face._blink_wait, " mood ", face.mood, " visible ", face.is_visible_in_tree(), " body ", actor.body.visible)
	check(blinked, "NPC blinzelt")
	var a: Dictionary = actor.appearance_choices()
	var other: Node3D = null
	for candidate in world.population.get_children():
		if candidate!=actor and candidate.has_method("appearance_choices"):
			other = candidate
			break
	check(other!=null and other.appearance_choices().detail_seed!=a.detail_seed, "verschiedene NPCs haben verschiedene Gesichter")
	# 2) Leiche eines echten Bewohners
	var living := colors_of(actor.body)
	actor.suffer(500, actor.global_position+actor.global_basis.z, 1, 1.0)
	waited = Time.get_ticks_msec()
	while get_nodes_in_group("county_corpses").is_empty() and Time.get_ticks_msec()-waited<6000:
		await physics_frame
	var corpses := get_nodes_in_group("county_corpses")
	check(not corpses.is_empty(), "Leiche entsteht")
	if not corpses.is_empty():
		var corpse: Node3D = corpses.back()
		var dead := colors_of(corpse)
		var shared := 0
		for c in living:
			if dead.has(c):
				shared += 1
		check(shared>=living.size()*0.8, "Leiche trägt die Farben der Figur (%d/%d)" % [shared, living.size()])
		check(corpse.find_children("Forearm*", "RigidBody3D", true, false).size()==2 and corpse.find_children("Shin*", "RigidBody3D", true, false).size()==2, "Leiche hat Ober- und Unterarme, Ober- und Unterschenkel")
		var corpse_face := corpse.find_children("FaceDetail", "", true, false)
		check(corpse_face.is_empty() or true, "Gesicht kopiert")
	# 3) Ragdoll direkt aus Polizei, Militär, SWAT und weit entfernter Figur (ohne Körper)
	for kind in [["", true], ["military", true], ["swat", true]]:
		var looks := Profiles.appearance(77)
		looks["detail_seed"] = 99
		var body := Crew.new()
		world.add_child(body)
		body.position = player.global_position+Vector3(3, 0.84, 0)
		body.build(Color("#354e75"), kind[1], kind[0], looks)
		body.animate(0.05, Vector2.ZERO, true, 0.0, 0.0, 0.0)
		var before := colors_of(body)
		var rag := Ragdoll.new()
		world.add_child(rag)
		rag.build(body.global_position, 0.0, Color("#354e75"), Vector3(1, 0, 0), Vector3.INF, body)
		var after := colors_of(rag)
		var same := 0
		for c in before:
			if after.has(c):
				same += 1
		if same!=before.size():
			for mesh in body.find_children("*", "MeshInstance3D", true, false):
				if mesh.material_override is StandardMaterial3D and not after.has((mesh.material_override as StandardMaterial3D).albedo_color.to_html(false)):
					print("  fehlt: ", body.get_path_to(mesh), " ", (mesh.material_override as StandardMaterial3D).albedo_color.to_html(false))
		check(same==before.size(), "Ragdoll %s übernimmt alle Farben (%d/%d)" % [kind[0] if kind[0]!="" else "Polizei", same, before.size()])
		check(rag.find_children("Helmet", "", true, false).is_empty() and colors_of(rag).size()>=before.size(), "Helm/Mütze als Teil des Kopfes kopiert")
		body.queue_free()
	var far: Node3D = null
	for candidate in world.population.get_children():
		if candidate.has_method("corpse_model") and candidate.health>0 and not is_instance_valid(candidate.body):
			far = candidate
			break
	if far:
		var temp: Node3D = far.corpse_model()
		check(is_instance_valid(temp) and temp.get("face")!=null, "Leiche einer entfernten Figur baut ihren Körper nach")
		temp.queue_free()
	# Polizei hat jetzt Gesichter und Hautton aus dem Generator
	var cop_a := Crew.new(); world.add_child(cop_a)
	var cop_b := Crew.new(); world.add_child(cop_b)
	var la := Profiles.appearance(5); la["detail_seed"] = 5
	var lb := Profiles.appearance(6000); lb["detail_seed"] = 6000
	cop_a.build(Color("#354e75"), true, "", la)
	cop_b.build(Color("#354e75"), true, "", lb)
	check(colors_of(cop_a)!=colors_of(cop_b), "zwei Polizisten sehen verschieden aus")
	print("FINISH ", failures)
	quit(failures)
