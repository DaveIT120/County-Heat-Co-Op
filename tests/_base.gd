extends SceneTree
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func fr(n: int) -> void:
	for i in n: await physics_frame
func gauge(t: String, n := 240) -> void:
	await fr(5); var a := Time.get_ticks_usec(); await fr(n); print("ZEIT %-40s %.2f ms" % [t,(Time.get_ticks_usec()-a)/1000.0/n])
func run() -> void:
	seed(2)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); p = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.clock.set_period("day")
	await fr(200); p.teleport_on_foot(Vector3(147,0.95,87)); await fr(200)
	await gauge("alles")
	var kinds := {}
	for n in root.find_children("*","",true,false):
		var c := n.get_class(); if not kinds.has(c): kinds[c] = [0,0,0]
		kinds[c][0] += 1; kinds[c][1] += int(n.is_processing() or n.is_physics_processing())
		if n is Area3D: kinds[c][2] += int(n.monitoring)
		if n is CollisionObject3D and n.collision_layer==0 and n.collision_mask==0: kinds[c][2] += 1000000
	var ks: Array = kinds.keys(); ks.sort_custom(func(a,b): return kinds[a][0]>kinds[b][0])
	print("KNOTEN ",", ".join(ks.slice(0,26).map(func(k): return "%s %s" % [k,kinds[k]])))
	print("PHYSIK aktiv ",Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)," paare ",Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)," inseln ",Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var procs := {}
	for n in root.find_children("*","",true,false):
		if n.get_script() and (n.is_processing() or n.is_physics_processing()): procs[n.get_script().resource_path.get_file()] = procs.get(n.get_script().resource_path.get_file(),0)+1
	ks = procs.keys(); ks.sort_custom(func(a,b): return procs[a]>procs[b]); print("SKRIPTE ",", ".join(ks.slice(0,20).map(func(k): return "%s %d" % [k,procs[k]])))
	w.process_mode = Node.PROCESS_MODE_DISABLED; await gauge("Welt steht")
	PhysicsServer3D.set_active(false); await gauge("  dazu Physikserver aus"); PhysicsServer3D.set_active(true)
	w.process_mode = Node.PROCESS_MODE_INHERIT; PhysicsServer3D.set_active(false); await gauge("Welt läuft, Physikserver aus"); PhysicsServer3D.set_active(true)
	for l in w.find_children("*","Label3D",true,false): l.queue_free()
	await gauge("ohne Label3D")
	w.queue_free(); await fr(10); await gauge("leer")
	quit()
