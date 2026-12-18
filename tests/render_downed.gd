extends SceneTree
## Standbilder: am Boden kriechen, Kamerad mit Spritze. /tmp/downed_<n>.png
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Downed Render")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.clock.set_period("day")
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	for i in 10:
		await process_frame
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	var made: Node = world._make_player(2)
	if made.get_parent()==null:
		world.players.add_child(made)
	var mate: CharacterBody3D = made
	heist.quest.crew.append(2)
	var spot: Vector3 = heist.building.to_global(Vector3(16.5,0.95,22.0))
	player.global_position = spot
	player.rotation.y = 0.0
	mate.global_position = spot+Vector3(0.9,0,0.4)
	mate._remote_position = mate.global_position
	mate.rotation.y = PI*0.5
	mate._remote_yaw = PI*0.5
	player._set_third_person(true)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = spot+Vector3(-2.6,0.9,1.8)
	cam.look_at(spot+Vector3(0.2,-0.6,0))
	cam.make_current()
	player.apply_damage(500,spot+Vector3.FORWARD*3,&"",&"head")
	for i in 30:
		player.velocity = -player.global_basis.z*0.6
		await physics_frame
	_hide_ui(world)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/downed_0.png")
	heist.quest.revive[2] = {"target":1,"start":world.clock.seconds()-1.0}
	for i in 20:
		cam.make_current()
		await physics_frame
	_hide_ui(world)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/downed_1.png")
	cam.global_position = spot+Vector3(0.2,0.7,2.2)
	cam.look_at(spot+Vector3(0.5,-0.4,0.1))
	for i in 6:
		await physics_frame
	_hide_ui(world)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/downed_2.png")
	quit(0)


func _hide_ui(world: Node) -> void:
	for d in root.find_children("*","Window",true,false):
		d.hide()
	var ui := world.get_node_or_null("Interface")
	if ui:
		ui.hide()
	for p in world.players.get_children():
		if p.get("hud"):
			p.hud.hide()
