extends SceneTree
const C := preload("res://underground_bar_config.gd")
func _initialize():
	run.call_deferred()
func run() -> void:
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Dominik")
	world.in_game = true
	world._show_panel(null)
	for w in root.find_children("*", "AcceptDialog", true, false):
		w.hide()
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var cast: Node3D = world.bar.cast
	cast.wander = false
	await physics_frame
	var vesper: Node3D = cast.member("vesper")
	player.teleport_on_foot(vesper.stand_point()+Vector3.UP*C.RIDER_CENTER)
	for i in 10:
		await process_frame
	world.market._publish(1, {"money":1000,"xp":0})
	cast.open(vesper.action, player)
	cast.request(&"drink", "vesper", 0)
	var shots := [2.3, 2.9, 4.4]
	var t := 0.0
	var n := 0
	while n<shots.size():
		await process_frame
		t = cast.drinks._elapsed
		if t>=shots[n]:
			for w in root.find_children("*", "Window", true, false):
				w.hide()
			var main: Node3D = world.bar.rooms.rooms["A Bar-Hauptraum"]
			print("shot ", n, " player ", main.to_local(player.global_position), " vis ", player.model.visible, " vesper ", main.to_local(vesper.global_position), " cam ", main.to_local(cast.drinks._camera.global_position), " cur ", root.get_camera_3d()==cast.drinks._camera)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/drink_%d.png" % n)
			n += 1
	for i in 120:
		await process_frame
	cast.drinks.level = 0.8
	for i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/drink_3.png")
	quit(0)
