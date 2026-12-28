extends SceneTree
## Zielpersonen stehen frei im Raum oder auf der Straße, nie in Wand oder Schacht, und sind nicht hinrichtbar.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	seed(9); var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); for i in 40: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; w.characters._cast_tick = INF
	w.city.set_physics_process(false)
	var bad := 0; var moved := 0; var total := 0; var q: Node3D = w.quests
	for i in 60:
		var quest: Dictionary = q._hit("ruth")
		if quest.is_empty(): continue
		var home: Node3D = w.city.get_node(quest.id); p.teleport_on_foot(home.front_door.to_global(Vector3(0,1,3))); for f in 3: await physics_frame
		q._place_target("ruth",quest,w.population._ground(Vector2(quest.x,quest.z))); await physics_frame
		for record in w.extras.live().filter(func(r): return r.data.get("giver","")=="ruth"):
			total += 1; var actor: Node3D = record.actor; var at: Vector3 = actor.global_position
			var probe := PhysicsShapeQueryParameters3D.new(); var shape := CapsuleShape3D.new(); shape.radius = 0.3; shape.height = 1.4; probe.shape = shape; probe.collision_mask = 1; probe.transform.origin = at+Vector3.UP*1.05
			var hit: Array = root.world_3d.direct_space_state.intersect_shape(probe,1)
			if not hit.is_empty(): bad += 1; print("  steckt: ",quest.title," ",home.name," ",home.get_meta("kind","")," Etage ",quest.floor," ",home.to_local(at)," in ",hit[0].collider)
			if not load("res://county_execution.gd").spared(actor): bad += 1; print("  hinrichtbar")
		q._clear_target("ruth"); await physics_frame
	check(bad==0 and total>90,"%d Zielpersonen stehen frei" % total)
	print("failures: %d" % failures); quit(failures)
