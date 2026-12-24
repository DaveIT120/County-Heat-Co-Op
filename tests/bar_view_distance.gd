extends SceneTree
## In der Bar kurze Sichtweite, draußen wieder die normale – auch nach mehrfachem Rein und Raus und
## in den Tür-Sequenzen (eigene Kamera der Bar).
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func settle(w: Node3D) -> void:
	var limit := Time.get_ticks_msec()+60000
	for f in 5: await process_frame
	while w.bar.transitioning() and Time.get_ticks_msec()<limit:
		_seen[w.bar._camera.far if w.bar._camera.current else -1.0] = true
		await process_frame
	for f in 5: await process_frame
var _seen := {}
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Bar"); w.in_game = true; w._show_panel(null)
	for f in 60: await process_frame
	var p: CharacterBody3D = w.players.get_node("1")
	var normal := Vector2(p.camera.far,p.third_person_camera.far)
	var short: float = w.bar.C.FAR
	for round_number in 2:
		p.teleport_on_foot(w.bar.outside)
		for f in 5: await process_frame
		w.bar.use(p,true)
		check(w.bar.transitioning(),"Eingang startet")
		await settle(w)
		check(w.bar.contains(p.global_position) and p.camera.far==short and p.third_person_camera.far==short,"drinnen kurze Sichtweite")
		w.bar.use(p,false)
		check(w.bar.transitioning(),"Ausgang startet")
		await settle(w)
		check(not w.bar.contains(p.global_position) and Vector2(p.camera.far,p.third_person_camera.far)==normal,"draußen normale Sichtweite %s" % p.camera.far)
	check(_seen.has(short) and _seen.has(normal.x),"Sequenzkamera nutzt beide Sichtweiten")
	print("failures: ",failures)
	quit(failures)
