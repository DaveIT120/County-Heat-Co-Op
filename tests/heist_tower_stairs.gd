extends SceneTree
## Turmtreppe: begehbar von unten bis zur Uhrenkammer, seitlich kein Absturz (auch nicht springend).
const L := preload("res://heist_central/central_layout.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func walker(parent: Node3D) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3.UP*0.9
	body.add_child(shape)
	body.floor_snap_length = 0.5
	body.floor_max_angle = deg_to_rad(50)
	parent.add_child(body)
	return body

func walk(body: CharacterBody3D, building: Node3D, target_local: Vector3, seconds := 6.0) -> void:
	var frames := int(seconds*60)
	for f in frames:
		var target := building.to_global(target_local)
		var flat := (target-body.global_position).slide(Vector3.UP)
		if flat.length()<0.25:
			return
		var v := flat.normalized()*2.6
		body.velocity = Vector3(v.x, body.velocity.y-9.8/60.0 if not body.is_on_floor() else -0.5, v.z)
		body.move_and_slide()
		await physics_frame

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	world._start_solo("Stairs QA")
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	var player := world.players.get_node("1") as CharacterBody3D
	player.set_physics_process(false)
	var heist: Node3D = world.heist
	heist.debug(PackedStringArray(["inside"]),player)
	for i in 6:
		await physics_frame
	var building: Node3D = heist.building
	var body := walker(building)
	body.global_position = building.to_global(Vector3(27.6,L.DIRECTOR+0.05,2.0))
	await physics_frame
	for k in 10:
		body.velocity = Vector3.DOWN
		body.move_and_slide()
		await physics_frame
	var lowest := INF
	for i in 6:
		var h1 := lerpf(L.DIRECTOR,L.CHAMBER,float(i+1)/6.0)
		var z := 1.95+i*1.19
		var east := i%2==0
		var start_x := 28.30 if east else 34.68
		var end_x := 34.68 if east else 28.30
		await walk(body,building,Vector3(start_x+(0.3 if east else -0.3),0,z))
		await walk(body,building,Vector3(end_x+(0.5 if east else -0.5),0,z))
		if i<5:
			await walk(body,building,Vector3(end_x+(0.5 if east else -0.5),0,z+1.19))
	var top := building.to_local(body.global_position).y
	print("  erreicht y=%.2f (Kammer %.1f)" % [top,L.CHAMBER])
	check(top>L.CHAMBER-0.6,"Turmtreppe bis zur Uhrenkammer begehbar")
	for probe in [Vector3(29.6,0,0.8),Vector3(29.0,0,2.9)]:
		body.global_position = building.to_global(Vector3(probe.x,L.DIRECTOR+0.05,probe.z))
		body.velocity = Vector3.ZERO
		await walk(body,building,probe+(Vector3(6,0,0) if probe.z<1 else Vector3(0,0,6)),3.0)
		var y := building.to_local(body.global_position).y
		check(y>L.DIRECTOR-0.5,"vom Eingangspodest fällt man nicht in den Schacht (%.1f)" % y)
	for probe in [Vector3(27.8,0,5.0),Vector3(31.5,0,2.0)]:
		body.global_position = building.to_global(Vector3(probe.x,L.CHAMBER+0.05,probe.z))
		body.velocity = Vector3.ZERO
		await walk(body,building,Vector3(29.2,0,5.0),3.0)
		var y := building.to_local(body.global_position).y
		check(y>L.CHAMBER-0.5,"oben nicht in die Treppenöffnung (%.1f)" % y)
	# Seitlich vom dritten Lauf springen: darf nicht nach unten fallen.
	var z3 := 1.95+2*1.19
	var y3 := lerpf(L.DIRECTOR,L.CHAMBER,2.5/6.0)
	for side in [-1.0,1.0]:
		body.global_position = building.to_global(Vector3(31.5,y3+0.1,z3))
		body.velocity = Vector3.ZERO
		for i in 20:
			body.velocity.y = -1.0
			body.move_and_slide()
			await physics_frame
		var before := building.to_local(body.global_position).y
		for f in 90:
			var vy: float = 6.0 if f==0 else body.velocity.y-9.8/60.0
			body.velocity = building.global_basis*Vector3(0,0,side*4.0)+Vector3.UP*vy
			body.move_and_slide()
			await physics_frame
		var after := building.to_local(body.global_position)
		print("  Sprung seitlich %+.0f: y %.2f -> %.2f, z %.2f" % [side,before,after.y,after.z])
		check(after.y>before-0.8 and absf(after.z-z3)<0.9,"kein Absturz beim Sprung zur Seite (%+.0f)" % side)
	print("failures: ",failures)
	quit(1 if failures>0 else 0)
