extends SceneTree

const Layout := preload("res://heist_central/central_layout.gd")
var failures := 0
var world: Node3D
var building: Node3D
var walker: CharacterBody3D


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ",description)
	if not ok:
		failures += 1


func hit(from: Vector3,to: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1))


func walk(at: Vector3) -> bool:
	var target := building.to_global(at+Vector3.UP*0.9)
	var timeout := Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<timeout:
		await physics_frame
		var offset := target-walker.global_position
		var horizontal := Vector3(offset.x,0,offset.z)
		if horizontal.length()<0.20:
			return absf(offset.y)<0.32
		var move := horizontal.normalized()*minf(4.5,horizontal.length()*15.0)
		walker.velocity = Vector3(move.x,walker.velocity.y-9.8/60.0,move.z)
		walker.move_and_slide()
	return false


func run() -> void:
	world = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.population.process_mode = Node.PROCESS_MODE_DISABLED
	world.city.set_process(false)
	var land := world.get_node("Landscape")
	var roads: Node3D = land.roads
	var bounds := Layout.SITE.grow(15)
	var clear := not bounds.intersects(roads.CITY_BOUNDS)
	for lot: Rect2 in world.city.occupied:
		clear = clear and not bounds.intersects(lot)
	for route: Dictionary in roads.paved_routes:
		var curve: Curve2D = route.curve
		var end := curve.sample_baked(curve.get_baked_length())
		if end in [Layout.MAIN_GATE,Layout.SERVICE_GATE]:
			continue
		for point in curve.get_baked_points():
			clear = clear and not bounds.grow(route.radius).has_point(point)
	for service in land.station.services:
		for point: Vector3 in service.path:
			clear = clear and not bounds.grow(8).has_point(Vector2(point.x,point.z))
	check(clear,"GrundstÃ¼ck hat Abstand zu Stadtlosen, Bahn und bestehenden StraÃŸen")
	check(roads.paved_at(Layout.ACCESS[1]) and roads.paved_at(Layout.SERVICE[1]),"beide Zufahrten sind im StraÃŸennetz")
	check(is_equal_approx(land._ground_y(-515,-595),Layout.FLOOR),"Plateau auf 4,5 m")
	var hill: float = land._ground_y(Layout.HILL.x,Layout.HILL.y)
	check(hill>=Layout.FLOOR+12.0,"HÃ¼gel nordÃ¶stlich mindestens 12 m hÃ¶her (%.2f m)" % hill)
	world._start_solo("Uhrwerk QA")
	var player := world.players.get_node("1") as CharacterBody3D
	var heist: Node3D = world.heist
	building = heist.building
	await physics_frame
	var gate_from := Layout.point(Layout.MAIN_GATE+Vector2(0,4),1.2)
	var gate_to := Layout.point(Layout.MAIN_GATE-Vector2(0,6),1.2)
	check(not hit(gate_from,gate_to).is_empty(),"Haupttor ist geschlossen")
	heist.debug(PackedStringArray(["inside"]),player)
	await physics_frame
	await physics_frame
	check(hit(gate_from,gate_to).is_empty(),"Haupttor ist wÃ¤hrend der Besichtigung offen")
	check(is_instance_valid(building.interior),"Einrichtung lÃ¤dt bei Besichtigung")
	check(building.tower.timepieces.size()==6 and absf(building.tower.timepieces[0].rotation.z+fposmod(world.clock.minutes,720.0)*TAU/720.0)<0.01,"drei Zifferblätter mit je zwei Zeigern")
	walker = CharacterBody3D.new()
	walker.collision_layer = 0
	walker.collision_mask = 1
	walker.floor_snap_length = 0.32
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	capsule.shape = shape
	walker.add_child(capsule)
	world.add_child(walker)
	walker.global_position = building.to_global(Vector3(16.5,0.32,14.05))
	check(await walk(Vector3(16.5,Layout.GALLERY,6.65)),"25 Stufen aus der Grube auf die Nordgalerie")
	walker.global_position = building.to_global(Vector3(1.28,4.52,19.52))
	var west_ok := true
	for point in [Vector3(1.28,4.8,14.45),Vector3(3.2,4.8,14.40),Vector3(3.2,6,19.44),
			Vector3(5.12,6,19.46),Vector3(5.12,Layout.DIRECTOR,14.41)]:
		if not await walk(point):
			print("Westtreppe blockiert bei ",building.to_local(walker.global_position)," vor ",point)
			west_ok = false
			break
	check(west_ok,"Westgalerie ist in drei Läufen mit dem Obergeschoss verbunden")
	walker.global_position = building.to_global(Vector3(2.5,0.92,7.05))
	check(await walk(Vector3(2.5,Layout.CELLAR,0.87)),"Kellertreppe abwärts")
	check(await walk(Vector3(2.5,0.0,6.95)),"Kellertreppe aufwärts")
	walker.global_position = building.to_global(Vector3(2.5,Layout.CELLAR+0.92,0.9))
	var vault_path := true
	for point in [Vector3(4.5,Layout.CELLAR,0.91),Vector3(4.5,Layout.CELLAR,3.55),
			Vector3(20.3,Layout.CELLAR,3.55),Vector3(20.3,Layout.CELLAR,9.95),Vector3(28.55,Layout.CELLAR,9.95)]:
		if not await walk(point):
			print("Gewölbeweg blockiert bei ",building.to_local(walker.global_position)," vor ",point)
			vault_path = false
			break
	check(vault_path,"Vorraum, Korridor und Tresorvorhalle sind verbunden")
	walker.global_position = building.to_global(Vector3(25.0,Layout.DIRECTOR+0.92,2.0))
	var tower := await walk(Vector3(27.70,Layout.DIRECTOR,2.05))
	check(tower,"Turm ist aus der Direktion erreichbar")
	for i in 6:
		if not tower:
			break
		var x := 35.1 if i%2==0 else 27.87
		var y := lerpf(Layout.DIRECTOR,Layout.CHAMBER,float(i+1)/6.0)
		var z := 1.95+i*1.19
		if not await walk(Vector3(x,y,z)):
			print("Treppenlauf ",i+1,": ",building.to_local(walker.global_position))
			tower = false
			break
		if i<5 and not await walk(Vector3(x,y,z+1.19)):
			print("Turmpodest ",i+1,": ",building.to_local(walker.global_position))
			tower = false
			break
	check(tower,"sechs Turmtreppenläufe bis zur Uhrwerkkammer")
	heist.reset_session()
	player.teleport_on_foot(player.spawn_transform.origin)
	var timeout := Time.get_ticks_msec()+8000
	while is_instance_valid(building.interior) and Time.get_ticks_msec()<timeout:
		await physics_frame
	check(not is_instance_valid(building.interior),"Einrichtung wird außerhalb der Streaming-Reichweite entladen")
	quit(1 if failures>0 else 0)
