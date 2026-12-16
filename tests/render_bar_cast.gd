extends SceneTree
## Rendert die Figuren der Bar nach user://cast_*.png. Mit Grafik starten, nicht headless:
## godot --path . --script res://tests/render_bar_cast.gd
const Member := preload("res://bar_cast/cast_member.gd")

func _initialize():
	run.call_deferred()

func shot(camera: Camera3D, room: Node3D, from: Vector3, to: Vector3, file: String, figures: Array) -> void:
	camera.global_position = room.to_global(from)
	camera.look_at(room.to_global(to))
	for frame in 10:
		for figure in figures:
			figure.wander = false
			figure.tick(1.0/30.0, [], 0.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("user://%s.png" % file)
	print("SHOT ", file)

func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("RENDER")
	world.in_game = true
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var bar: Node3D = world.bar
	var cast: Node3D = bar.cast
	var main: Node3D = bar.rooms.rooms["A Bar-Hauptraum"]
	player.teleport_on_foot(main.to_global(Vector3(0,0.9,3.6)))
	await physics_frame
	player.set_physics_process(false)
	player.visible = false
	player.gear.rig.visible = false
	var camera := Camera3D.new()
	camera.environment = bar._environment
	camera.fov = 50.0
	camera.near = 0.05
	root.add_child(camera)
	camera.make_current()
	for frame in 20:
		await process_frame
	for layer in root.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	for popup in root.find_children("*","Window",true,false):
		popup.hide()
	# Aufstellung aller sechs Figuren in der Raummitte.
	var lineup := []
	var order := ["vesper","valerie","mila","ronja","rosalie","margot"]
	for i in order.size():
		var figure := Member.new()
		figure.setup(cast.characters[order[i]], ["A Bar-Hauptraum", Vector3(-2.75+i*1.1,0,1.3), PI, false, 0.84], bar.rooms)
		lineup.append(figure)
	for member in cast.members.values():
		member.visible = false
	camera.fov = 68.0
	await shot(camera, main, Vector3(0,1.45,4.1), Vector3(0,0.95,1.3), "cast_lineup", lineup)
	camera.fov = 45.0
	for i in order.size():
		var at := Vector3(-2.75+i*1.1,0,1.3)
		await shot(camera, main, at+Vector3(0.25,1.15,2.45), at+Vector3(0,0.98,0), "cast_%s" % order[i], lineup)
		await shot(camera, main, at+Vector3(-0.25,1.25,-2.3), at+Vector3(0,0.98,0), "cast_%s_back" % order[i], lineup)
		await shot(camera, main, at+Vector3(1.9,1.2,0.9), at+Vector3(0,0.98,0), "cast_%s_side" % order[i], lineup)
		var head: Vector3 = lineup[i].body._head.global_position
		camera.global_position = head+Vector3(0.0,0.10,0.75)
		camera.look_at(head+Vector3(0,0.12,0))
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("user://cast_%s_face.png" % order[i])
	for figure in lineup:
		figure.get_parent().remove_child(figure)
		figure.queue_free()
	for member in cast.members.values():
		member.visible = true
	var live: Array = cast.members.values()
	camera.fov = 60.0
	await shot(camera, main, Vector3(0.2,1.7,1.4), Vector3(-0.6,1.0,-2.9), "cast_counter", live)
	var lounge: Node3D = bar.rooms.rooms["E Lounge"]
	player.teleport_on_foot(lounge.to_global(Vector3(0,0.9,0)))
	for frame in 5:
		await physics_frame
	player.visible = false
	await shot(camera, lounge, Vector3(-0.3,1.5,0.7), Vector3(-2.2,0.9,0.3), "cast_lounge", live)
	player.teleport_on_foot(main.to_global(Vector3(0,0.9,3.6)))
	for frame in 5:
		await physics_frame
	player.visible = false
	await shot(camera, main, Vector3(2.4,1.6,2.6), Vector3(4.55,1.0,1.25), "cast_gallery", live)
	print("ROSTER ", cast.roster())
	# Dialog von Vesper für Dowompi.
	player.appearance = {"name":"Dowompi"}
	cast.darlings = cast._scan_darlings()
	world.get_node("Interface").visible = true
	for child in world.get_node("Interface").get_children():
		if child is CanvasItem:
			child.visible = false
	cast._speaker = cast.owner_id
	cast._line = cast._greeting(cast.owner_id)
	cast.dialog.visible = true
	cast._refresh()
	await shot(camera, main, Vector3(0.2,1.7,1.4), Vector3(-0.6,1.0,-2.9), "cast_dialog_darling", live)
	quit()
