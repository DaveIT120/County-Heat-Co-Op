extends SceneTree
## Sturm nach dem Bossschlüssel: Van am Eingang, offene Tore, SWAT-Varianten, Dach-Munition.
## Mit Grafik starten. Die PNGs landen unter user://.

const Layout := preload("res://heist_central/central_layout.gd")


func _initialize() -> void:
	run.call_deferred()


func _save(name: String) -> void:
	for dialog in root.find_children("*","Window",true,false):
		dialog.hide()
	for panel in root.find_children("*","PanelContainer",true,false):
		panel.hide()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var file := "user://assault_%s.png" % name
	print("SHOT ", ProjectSettings.globalize_path(file), " ", error_string(root.get_texture().get_image().save_png(file)))


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Sturm Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	heist.quest.boss_awake = true
	heist.quest.boss_down = true
	heist._begin_assault()
	heist.quest.scene = ""
	for i in 4000:
		if not heist._moving:
			break
		heist._move_van(0.05)
	print("VAN ", heist.van.global_position, " moving=", heist._moving)
	heist._update_objects()
	player.set_physics_process(false)
	player.global_position = heist.building.to_global(Vector3(18,0.2,30))
	world.clock.minutes = 760.0
	world.clock._render_sky()
	world.clock.set_process(false)
	var security: Node3D = heist.security
	var b: Node3D = heist.building
	var lineup := ["swat","swat_shield","swat_medic","swat_shield","swat"]
	for i in lineup.size():
		security._spawn("show_%d" % i,Vector3(12.0+i*1.3,0.0,34.0),lineup[i],1,PI)
	heist._tick_roof_ammo(9999.0)
	heist._next_roof_ammo = 0.0
	heist._tick_roof_ammo(10000.0)
	print("AMMO ",heist._roof_ammo," ",heist._roof_ammo.map(func(a): return world.field_site._pickups[a].global_position))
	for data in security.units.values():
		if data.role=="swat_shield":
			data.actor.get_node("RiotShield").hide()
			break
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	security.set_physics_process(false)
	for i in 3:
		await process_frame
	for data in security.units.values():
		data.actor.pose(0.1,Vector3.ZERO,"Wache",false)
	var views := {
		"top":[b.to_global(Vector3(30,70,60)),b.to_global(Vector3(30,0,40)),60.0],
		"van":[b.to_global(Vector3(10,4.5,44)),heist.van.global_position+Vector3.UP,55.0],
		"squad_front":[b.to_global(Vector3(14.6,1.7,38.6)),b.to_global(Vector3(14.6,1.1,34)),44.0],
		"squad_back":[b.to_global(Vector3(14.6,1.9,29.8)),b.to_global(Vector3(14.6,1.1,34)),44.0],
		"roof_ammo":[b.to_global(Layout.ROOF_ARENA.position.x*Vector3.RIGHT+Vector3(6.5,Layout.ROOF+2.4,20.0)),b.to_global(heist.ROOF_AMMO),55.0],
	}
	for key in views:
		camera.global_position = views[key][0]
		camera.look_at(views[key][1])
		camera.fov = views[key][2]
		for f in 3:
			for data in security.units.values():
				data.actor.pose(0.1,Vector3.ZERO,"Wache",false)
			await process_frame
		await _save(key)
	print("AMMO2 ",heist._roof_ammo.map(func(a): return world.field_site._pickups[a].global_position))
	quit()
