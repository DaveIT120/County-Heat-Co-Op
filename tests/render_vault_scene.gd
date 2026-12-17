extends SceneTree
## Tresorszene c7: Bilder nach user://vault_<t>.png.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Vault Render")
	world._show_panel(null)
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["start","a"]),player)
	heist.quest.scene = ""
	for id in heist.PART_NAMES:
		heist.quest.drill_parts.append(id)
	heist.quest.drill_progress = 100.0
	heist.quest.boss_awake = true
	heist.quest.boss_down = true
	heist.quest.key_peer = 1
	heist.quest.key_inserted = true
	heist.quest.phase = heist.Quest.Phase.DRILLING
	player.global_position = heist._markers.vault.global_position
	heist._update_vault()
	print("SCENE ", heist.quest.scene, " cinema ", heist.cinema.id)
	var start: float = heist.quest.scene_start
	for t in [0.5,1.8,3.0,5.0,7.0,8.8,10.0,12.0,13.5,15.0,16.5,17.8]:
		world.clock._elapsed = start+t
		for f in 3:
			for dialog in root.find_children("*","Window",true,false):
				dialog.hide()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://vault_%04.1f.png" % t)
		print("SHOT ",t," cam ",heist.cinema.camera.global_position," door ",heist.building.vault.door.global_position)
	quit()
