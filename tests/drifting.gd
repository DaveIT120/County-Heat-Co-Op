extends SceneTree
## Driften: Handbremse stellt den Wagen quer, Gas hält ihn dort, Gegenlenken fängt ihn. Dazu Rauch und Spuren.
var failures := 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Drift"); w.in_game = true; w._show_panel(null)
	for i in 40: await physics_frame
	for box: Window in root.find_children("*","Window",true,false): box.hide()
	var p: CharacterBody3D = w.players.get_node("1")
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new(); shape.shape = BoxShape3D.new(); shape.shape.size = Vector3(300,1,300)
	floor.add_child(shape)
	var top := MeshInstance3D.new(); top.mesh = BoxMesh.new(); top.mesh.size = Vector3(300,1,300)
	top.material_override = StandardMaterial3D.new(); top.material_override.albedo_color = Color("#6f7174"); floor.add_child(top)
	w.add_child(floor); floor.global_position = Vector3(0,300,0)
	var car: Node3D = w.field_site.car
	car.global_position = Vector3(0,300.6,100); car._initial_transform = car.global_transform; car._heading = 0.0
	p.teleport_on_foot(car.door_position()+Vector3.UP*0.3)
	for i in 5: await physics_frame
	car.take_driver_seat(1); car.engine_on = true
	for i in 90: await physics_frame
	p.set_physics_process(false)
	var steer := func(v: Vector3, frames: int):
		for i in frames:
			car._control_age = 0.0; car._controls = v
			await physics_frame
	await steer.call(Vector3(0,1,0),170)
	var pace: float = car.speed
	check(pace>12.0 and absf(car.slip)<0.02,"Geradeaus rutscht nichts (%.1f m/s)" % pace)
	await steer.call(Vector3(0.8,1,1),28)
	var angle: float = car.slip
	check(absf(angle)>0.25,"Handbremse und Lenken: Heck bricht aus (%.2f rad)" % angle)
	var most := 0.0; var least := 9.0
	for i in 60:
		await steer.call(Vector3(0.45,1,0),1)
		most = maxf(most,absf(car.slip)); least = minf(least,absf(car.slip))
	check(least>0.12 and most<1.25,"Gas hält den Drift ohne Dreher (%.2f bis %.2f)" % [least,most])
	check(Vector2(car.speed,car._side_speed).length()>pace*0.6,"Der Schwung bleibt (%.1f m/s)" % Vector2(car.speed,car._side_speed).length())
	var marks: Node = w.get_node("TireMarks")
	check(marks._live>10 and marks._smoke.visible,"Spuren und Rauch (%d Stücke)" % marks._live)
	check(marks._voices[0].playing,"Reifen quietschen")
	if shots:
		var camera := Camera3D.new(); w.add_child(camera); camera.make_current()
		camera.global_position = car.global_position+car.global_basis*Vector3(4.5,3.6,8)+Vector3.UP; camera.look_at(car.global_position)
		for i in 3: await process_frame
		root.get_texture().get_image().save_png("/tmp/perf/x_drift.png")
	await steer.call(Vector3(-0.5,1,0),25)
	await steer.call(Vector3(0,1,0),70)
	check(absf(car.slip)<0.05 and not car._drifting,"Gegenlenken fängt ihn (%.2f)" % car.slip)
	await steer.call(Vector3(0,0,1),90)
	check(car.speed<3.0,"Handbremse geradeaus hält an")
	var Pop := load("res://county_population.gd")
	var path := [{"at":Vector2(0,-6)},{"at":Vector2(0,-9)},{"at":Vector2(3,-12)},{"at":Vector2(9,-12)}]
	var lean: float = Pop._drift_lean(path,0,Vector2(0,-1),6.0,17.0)
	check(lean< -0.4,"Streifen werfen sich in die Kurve (%.2f)" % lean)
	print("failures: ",failures)
	quit(failures)
