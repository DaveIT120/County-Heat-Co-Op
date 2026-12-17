extends SceneTree
## Vespers Hutübergabe in c10: user://hat_<t>.png, eigene Kamera frontal auf Vesper.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Hat")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	world.clock.set_process(false)
	for i in 20:
		await process_frame
	heist.debug(PackedStringArray(["cine","c10"]),player)
	var cinema: CanvasLayer = heist.cinema
	var t0: float = world.clock.seconds()
	var vesper: Node3D = world.bar.cast.members.get("vesper")
	var cam := Camera3D.new()
	root.add_child(cam)
	for t in [13.0,14.0,15.0,16.0,16.8,17.3,18.0,18.5,19.1,20.6]:
		world.clock._elapsed = t0+t
		for f in 3:
			for d in root.find_children("*","ConfirmationDialog",true,false):
				d.hide()
			cinema._process(0.016)
			await process_frame
		var body: Node3D = vesper.body
		var hat: Node3D = body._head.get_node("Zylinder")
		var hand: Vector3 = body._forearms[1].to_global(Vector3(0,-0.23,0))
		print("T ",t," body ",body.global_position," base ",cinema.base.global_position," hat ",hat.global_position," vis ",hat.visible," hand ",hand)
		var fwd: Vector3 = ((cinema.base.global_position-body.global_position)*Vector3(1,0,1)).normalized()
		cam.global_position = body.global_position+fwd*1.5+Vector3.UP*0.75+fwd.cross(Vector3.UP)*0.7
		cam.look_at(body.global_position+Vector3.UP*0.45+fwd*0.3)
		cam.fov = 50
		cam.make_current()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://hat_%04.1f.png" % t)
	quit(0)
