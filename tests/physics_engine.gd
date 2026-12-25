extends SceneTree
## Physik-Verhalten, das von der Engine abhängt (Godot Physics oder Jolt): Boss-Trefferzone, Fahren,
## Wand, Ragdoll, Fensterscheiben, Treppe/Bordstein, Zahl der Körper.
var failures := 0
var w: Node3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func ray(a: Vector3, b: Vector3, mask := 0xFFFFFFFF, skip: Array[RID] = []) -> Dictionary:
	return w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask,skip))
func run() -> void:
	print("Engine: ",ProjectSettings.get_setting("physics/3d/physics_engine"))
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Physik"); w.in_game = true; w._show_panel(null)
	for f in 90: await physics_frame
	var player: CharacterBody3D = w.players.get_node("1")
	check(player.is_on_floor(),"Spieler steht auf dem Boden (y %.2f)" % player.global_position.y)
	# Boss: Trefferzone von den Schuhen bis zum Scheitel.
	w.heist.debug(PackedStringArray(["start","a"]),player)
	w.heist._start_boss(false)
	w.heist.quest.scene = ""
	w.heist.process_mode = Node.PROCESS_MODE_DISABLED
	var boss: CharacterBody3D = w.heist.boss
	boss.process_mode = Node.PROCESS_MODE_ALWAYS
	for f in 4: await physics_frame
	# Die Zwischensequenz hält das Spiel an.
	paused = false
	await physics_frame
	await physics_frame
	var top := 0.0
	var foot := 9.0
	for i in 60:
		var y := i*0.04
		var at := boss.global_position+Vector3.UP*y
		var hit := ray(at+Vector3(0,0,1.2),at-Vector3(0,0,1.2),boss.collision_layer)
		if not hit.is_empty() and hit.collider==boss:
			top = maxf(top,y); foot = minf(foot,y)
	check(top>1.84 and top<1.98 and foot<0.09,"Boss ist von %.2f bis %.2f m treffbar" % [foot,top])
	# Fahren: gerade Strecke, dann Wand.
	var car: CharacterBody3D = w.field_site.car
	player.teleport_on_foot(Vector3(0,1.2,14))
	var from := car.global_position
	car.driver_id = 1
	car.engine_on = true
	car.needs_hotwire = false
	var peak := 0.0
	var sunk := 0.0
	var y0 := car.global_position.y
	for f in 150:
		car.speed = move_toward(car.speed,14.0,0.15)
		car.velocity = -car.global_basis.z*car.speed
		car.move_and_slide()
		await physics_frame
		peak = maxf(peak,car.global_position.distance_to(from))
		sunk = minf(sunk,car.global_position.y-y0)
	print("  Auto: %.1f m weit, Höhe %.2f, Ausschlag nach unten %.2f" % [peak,car.global_position.y,sunk])
	check(peak>1.0 and sunk>-1.0 and car.global_position.y>-1.0,"Auto fährt und fällt nicht durch den Boden")
	car.driver_id = 0
	# Fenster: getroffene Scheibe hat die richtige Nummer.
	var panes := 0
	var wrong := 0
	for window in get_nodes_in_group("county_window"):
		if panes>=25 or not window is StaticBody3D or window.get_shape_owners().is_empty(): continue
		for pane in mini(3,window.get_shape_owners().size()):
			var center: Vector3 = window.pane_position(pane)
			var normal: Vector3 = window.global_basis.z
			for direction in [normal,window.global_basis.x]:
				var hit := ray(center+direction*0.6,center-direction*0.6,window.collision_layer)
				if hit.is_empty() or hit.collider!=window: continue
				panes += 1
				if window.index_from_shape(hit.shape)!=pane: wrong += 1
	check(panes>5 and wrong==0,"%d Scheiben getroffen, %d falsch zugeordnet" % [panes,wrong])
	# Ragdoll: fällt um und bleibt liegen.
	var officer: Node3D = preload("res://city_resident.gd").new()
	w.population.add_child(officer)
	officer.build({"seed":3,"owner":"Test","description":"","uniform":"police"},true)
	officer.global_position = Vector3(4,0.25,16)
	for f in 20: officer.pose(0.016,Vector3.ZERO,"",false); await physics_frame
	var bodies_before := get_nodes_in_group("county_corpses").size()
	officer.suffer(1000,officer.global_position+Vector3(2,1,0),1,2.0)
	for f in 260: await physics_frame
	var corpses := get_nodes_in_group("county_corpses")
	print("  Leichen ",bodies_before," -> ",corpses.size())
	for corpse in corpses:
		var parts := corpse.find_children("*","RigidBody3D",true,false)
		if corpse is RigidBody3D: parts.append(corpse)
		for part in parts:
			check(part.global_position.y>-0.6 and part.global_position.y<2.0 and part.linear_velocity.length()<1.2,"Körperteil liegt ruhig (y %.2f, v %.2f)" % [part.global_position.y,part.linear_velocity.length()])
	var bodies := root.find_children("*","CollisionObject3D",true,false).size()
	var limit := int(ProjectSettings.get_setting("physics/jolt_physics_3d/limits/max_bodies",10240))
	check(limit>bodies*3,"Platz für %d Körper, gebraucht werden %d" % [limit,bodies])
	print("failures: ",failures)
	quit(failures)
