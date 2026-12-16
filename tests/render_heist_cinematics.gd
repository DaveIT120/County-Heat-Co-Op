extends SceneTree
## Standbilder aus den Uhrwerk-Cinematics (je 3 Zeitpunkte) nach /tmp/cine_<id>_<n>.png
const Cinema := preload("res://heist_central/heist_cinematic.gd")
var ids := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	ids = args if not args.is_empty() else ["c1","c2","c5","c7","c8","c9","c10"]
	run.call_deferred()


func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Uhrwerk Cinematic Render")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	world.clock.set_process(false)
	for i in 20:
		await process_frame
	for id in ids:
		heist.debug(PackedStringArray(["cine", id]), player)
		var cinema: CanvasLayer = heist.cinema
		var length: float = Cinema.DURATIONS[id]
		var t0: float = world.clock.seconds()
		var marks: Array = Cinema.SHOTS.get(id, [])
		var n := 0
		for k in marks.size():
			var a: float = marks[k][0]
			var b: float = marks[k+1][0] if k+1<marks.size() else length
			world.clock._elapsed = t0+(a+b)*0.5
			for f in 3:
				for d in root.find_children("*", "ConfirmationDialog", true, false):
					d.hide()
				cinema._process(0.016)
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/cine_%s_%d.png" % [id, n])
			n += 1
		cinema.stop()
		world.clock._elapsed = t0+length+1.0
		await process_frame
	quit(0)
