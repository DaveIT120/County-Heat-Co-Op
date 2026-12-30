extends SceneTree
## Kurogane und die Vororte: Umriss, Straßennetz, Häuser, Erreichbarkeit, alte Häuser, Karte, Taxi, Zug, Leistung.

var failures := 0


func check(good: bool, text: String) -> void:
	print("%s: %s" % ["PASS" if good else "FAIL",text])
	failures += int(not good)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	var world: Node3D = load("res://world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world._start_solo("Test")
	world.in_game = true
	world._show_panel(null)
	var me: CharacterBody3D = world.players.get_node("1")
	me.godmode = true
	world.kuro._raid = 1e9
	var roads: Node3D = world.get_node("Landscape").roads
	var land: Node3D = world.get_node("Landscape")
	var area := [0,0]
	var box := [Rect2(),Rect2()]
	for x in range(-1400,1000,8):
		for z in range(-800,1800,8):
			var town: int = roads.town_at(Vector2(x,z)) if roads.town_gap(Vector2(x,z))<0.0 else -1
			if town>=0:
				area[town] += 64
				box[town] = Rect2(x,z,0,0) if area[town]==64 else box[town].expand(Vector2(x,z))
	for town in 2:
		var fill: float = area[town]/box[town].get_area()
		print("   ",["County Heat","Kurogane"][town]," ",area[town]/1e6," km², füllt ",roundi(fill*100)," % seines Rechtecks")
		check(fill<0.80,"%s ist kein Rechteck mehr" % ["County Heat","Kurogane"][town])
	check(float(area[1])/area[0]>0.65 and float(area[1])/area[0]<0.85,"Kurogane ist rund drei Viertel so groß (%d %%)" % roundi(100.0*area[1]/area[0]))
	# Straßennetz hängt zusammen
	var travel = roads.travel
	var start := Vector2(0,34)
	var lost := 0
	for street in roads._new_streets:
		var goal: Vector2 = street.curve.sample_baked(street.curve.get_baked_length()*0.5)
		if travel.navigation_route(start,goal).is_empty():
			lost += 1
			print("   kein Weg: ",goal)
	check(lost==0,"%d neue Straßen sind mit dem Auto erreichbar" % roads._new_streets.size())
	var cut := 0
	for street in roads._new_streets:
		if travel.foot_route(start,street.curve.sample_baked(street.curve.get_baked_length()*0.5)).is_empty():
			cut += 1
			print("   kein Fußweg: ",street.curve.sample_baked(street.curve.get_baked_length()*0.5)," Stadt ",street.city)
	check(cut==0,"und zu Fuß")
	# Boden eben, nichts auf der Fahrbahn
	var bumps := 0
	var walls := 0
	var space := world.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4,1.5,2.4)
	probe.shape = shape
	probe.collision_mask = 1
	for i in 30:
		await physics_frame
	for street in roads._new_streets:
		var points: PackedVector2Array = street.curve.get_baked_points()
		for i in range(0,points.size(),6):
			bumps += int(absf(land._ground_y(points[i].x,points[i].y))>0.02)
			probe.transform.origin = Vector3(points[i].x,1.5,points[i].y)
			for hit in space.intersect_shape(probe,3):
				if hit.collider is StaticBody3D:
					walls += 1
					print("   im Weg: ",points[i]," ",hit.collider.get_path())
					break
	check(bumps==0,"Neue Straßen liegen eben")
	check(walls==0,"Auf neuen Straßen steht kein Haus im Weg (%d)" % walls)
	# Häuser
	var infill: Node3D = world.city.infill
	check(infill.houses.size()>6500 and infill._slots.size()==infill.houses.size(),"%d kleine Häuser, alle begehbar" % infill.houses.size())
	var on_road := 0
	for house in infill.houses:
		on_road += int(roads.paved_at(Vector2(float(house[0]),float(house[1]))))
	check(on_road==0,"keins steht auf der Straße (%d)" % on_road)
	for name in ["cafe_0000","apartment_0103","villa_4_004","stash_0100"]:
		check(world.city.has_node(name),"altes Haus noch da: %s" % name)
	var stash: Node3D = world.city.get_node("stash_0100")
	check(absf(stash.position.y-land._ground_y(stash.position.x,stash.position.z))<4.0,"Lagerhaus im Südwesten steht am Boden")
	# In Betrieb: hingehen, ein paar Sekunden laufen lassen
	for spot: Vector2 in [Vector2(-364,1190),Vector2(-868,-40),Vector2(300,-630),Vector2(840,380),Vector2(300,1420)]:
		me.teleport_on_foot(world.population._ground(spot)+Vector3.UP*1.1)
		for i in 900:
			await physics_frame
		check(me.global_position.y>0.0 and me.global_position.y<3.0,"Spieler steht auf dem Boden bei %s" % spot)
		check(world.population.road_traffic.rides.size()>3,"Verkehr fährt (%d Autos)" % world.population.road_traffic.rides.size())
	var gangs: Node3D = world.gangs
	check(gangs._centers.size()==14,"14 Bandenviertel")
	var there := 0
	for i in range(9,14):
		there += int(roads.town_at(gangs._centers[i])==1)
	check(there==5,"fünf davon in Kurogane")
	for line in world.transit.lines:
		if line.code=="RE 2":
			var stop: Dictionary = line.stops[-1]
			check(roads.town_at(stop.at,60.0)==1,"RE 2 hält in Kurogane %s" % stop.at)
	print("failures=",failures)
	quit(failures)
