extends SceneTree
## Standbilder von Vespers Van: außen von vier Seiten, offen, innen. Nach /tmp/van_<n>.png
const Van := preload("res://heist_central/vesper_van.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Van Render")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.in_game = true
	world._show_panel(null)
	for d in root.find_children("*","ConfirmationDialog",true,false):
		d.hide()
	var player := world.players.get_node("1") as CharacterBody3D
	for i in 10:
		await process_frame
	var van := Van.new()
	world.add_child(van)
	van.build()
	var ground: Vector3 = player.global_position-Vector3.UP*0.9
	van.global_position = ground+Vector3(0,0,-8)
	player.global_position += Vector3(30,0,0)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	camera.fov = 50
	var shots := [[Vector3(-4.6,1.7,-5.2),Vector3(0,1.0,0),false],[Vector3(4.8,1.9,5.0),Vector3(0,1.1,0),false],
		[Vector3(6.5,1.3,0),Vector3(0,1.1,0),false],[Vector3(4.6,1.6,4.6),Vector3(0,1.1,0.5),true],
		[Vector3(0,1.7,5.6),Vector3(0,1.2,0),true],[Vector3(0.0,1.75,2.4),Vector3(-0.4,1.2,-2.0),true],
		[Vector3(3.6,1.5,0.3),Vector3(0,1.1,0.3),true],[Vector3(0,7,-1),Vector3(0,0.5,0),false]]
	for n in shots.size():
		var shot: Array = shots[n]
		van.opened = shot[2]
		for f in 60:
			await process_frame
		for d in root.find_children("*","ConfirmationDialog",true,false):
			d.hide()
		camera.global_position = van.to_global(shot[0])
		camera.look_at(van.to_global(shot[1]))
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/van_%d.png" % n)
	# Fahrt: Räder müssen sich drehen.
	var spin: Node3D = van.wheels[0].get_node("Spin")
	var before := spin.rotation.x
	for f in 30:
		van.global_position += -van.global_basis.z*0.2
		await process_frame
	print("WHEEL SPIN %.2f" % (spin.rotation.x-before))
	quit(0)
