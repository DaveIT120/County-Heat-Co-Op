extends SceneTree
var failures := 0
var shots := false
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label, "" if w==null or w.crime.wanted(1)==0 else "   [gesucht: %d]" % w.crime.wanted(1))
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call(): return true
		await physics_frame
	return cond.call()
func shot(title: String, from: Vector3, at: Vector3) -> void:
	if not shots: return
	var before := root.get_camera_3d(); var cam := Camera3D.new(); w.add_child(cam); cam.look_at_from_position(from,at); cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); before.make_current()
func run() -> void:
	shots = true
	RenderingServer.render_loop_enabled = false
	seed(21)
	var t0 := Time.get_ticks_msec()
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	print("DBG laden ",Time.get_ticks_msec()-t0)
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); w.clock.set_period("day")
	p = w.players.get_node("1"); p.godmode = true; p.set_physics_process(false)
	await frames(40)
	for x in root.find_children("*","CanvasLayer",true,false)+root.find_children("*","Window",true,false): x.hide()
	var done := {}
	for spot in w.city.infill.spots:
		if done.has(spot[4]) or float(spot[3])<3.0: continue
		var at := Vector3(spot[0],0,spot[1]); var out := Vector3(sin(spot[2]),0,cos(spot[2])); var along := Vector3(out.z,0,-out.x)
		var inf: Node3D = w.city.infill
		var a := Vector2(at.x,at.z)+Vector2(out.x,out.z)*1.6
		var far := 0
		for side in [1,-1]:
			if inf.clear(a,a+Vector2(along.x,along.z)*side*9.0) and inf.clear(a,a-Vector2(along.x,along.z)*side*3.0) and not inf.clear(a,a+Vector2(out.x,out.z)*7.0): far = side
		if far==0: continue
		done[spot[4]] = true
		p.global_position = at+out*1.5+Vector3.UP*0.95
		await frames(20)
		var from: Vector3 = at+out*1.7+along*far*8.0+Vector3.UP*1.65
		await shot(spot[4],from,at+out*0.9+Vector3.UP*0.9)
		if done.size()==1: print("DBG draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if done.size()>=12: break
	quit(0)
