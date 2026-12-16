extends SceneTree
## Direktor Kranich (Blender-Modell + Gesicht): Ganzkörper, Rücken, Gesicht mit Stimmungen und Visemen.
## Mit Grafik starten. Die PNGs landen unter user://.

const Layout := preload("res://heist_central/central_layout.gd")


func _initialize() -> void:
	run.call_deferred()


func _save(name: String) -> void:
	for dialog in root.find_children("*","Window",true,false):
		dialog.hide()
	for panel in root.find_children("*","PanelContainer",true,false):
		panel.hide()
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var file := "user://boss_%s.png" % name
	print("SHOT ", ProjectSettings.globalize_path(file), " ", error_string(root.get_texture().get_image().save_png(file)))


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Boss Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","a"]),player)
	heist._start_boss(false)
	heist.quest.scene = ""
	heist._begin_roof_fight()
	heist.quest.scene = ""
	heist.set_physics_process(false)
	heist.set_process(false)
	heist.cinema.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_physics_process(false)
	player.hide()
	world.clock.minutes = 760.0
	world.clock._render_sky()
	world.clock.set_process(false)
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var boss: Node3D = heist.boss
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.global_position = boss.to_global(Vector3(0,1.6,-3))
	for i in 4:
		boss._detail_tick = 0.0
		boss._select_detail(0.05)
		await process_frame
	var body: Node3D = boss.body
	print("BODY ", body, " rig=", body.get_node_or_null("KranichRig"), " face=", body.face)
	boss.nameplate.hide()
	var views := [
		["front",Vector3(0.0,1.35,-2.6),Vector3(0,1.15,0),40.0,&"neutral",0.0,false],
		["three_quarter",Vector3(1.7,1.5,-1.9),Vector3(0,1.2,0),40.0,&"angry",0.0,true],
		["back",Vector3(-0.9,1.6,2.3),Vector3(0,1.25,0),40.0,&"neutral",0.0,false],
		["face_neutral",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"neutral",0.0,false],
		["face_angry",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"angry",0.0,false],
		["face_smile",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"smile",0.0,false],
		["face_pain",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"pain",0.0,false],
		["face_talk_a",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"neutral",1.0,false],
		["face_talk_o",Vector3(0.0,1.46,-0.78),Vector3(0,1.40,0),32.0,&"angry",0.8,false],
		["arm",Vector3(-0.8,1.2,-0.9),Vector3(-0.3,1.05,0),32.0,&"neutral",0.0,false],
	]
	for v in views:
		camera.global_position = boss.to_global(v[1])
		camera.look_at(boss.to_global(v[2]))
		camera.fov = v[3]
		body.expression = v[4]
		boss.response_look = camera.global_position if v[0]!="back" else boss.to_global(Vector3(0,1.6,-5))
		for f in 12:
			if v[5]>0.0:
				body.face.talk = v[5]
				body.face._viseme = &"A" if v[0]=="face_talk_a" else &"O"
				body.face._viseme_hold = 1.0
				body.face._last_level = v[5]
			body.face._blink_wait = 10.0
			boss.pose(1.0/30.0,Vector3.ZERO,"",false)
			body.face.set_mood(v[4])
			body.face.tick(1.0/30.0)
			boss.update_revolvers(v[6])
			boss.follow_back_clock()
			await process_frame
		print(v[0]," lip=",body.face._lower_lip.position.y," cav=",body.face._cavity.visible," mm=",body._head.find_children("*","MultiMeshInstance3D",true,false).size()," faces=",body._head.find_children("*Face*","",false,false)," level=",body.face._level," gap=",body.face._gap," vis=",body.face._viseme," mood=",body.face.mood)
		await _save(v[0])
	quit()
