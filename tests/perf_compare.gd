extends SceneTree
## Feste Kameras bei angehaltenem Spiel: Zeit pro Bild (Median), Draw Calls und ein Bild je Standort.
## BILDER=ordner speichert PNGs.
var w: Node3D
func _initialize() -> void: run.call_deferred()
func run() -> void:
	seed(7)
	w = load("res://world.tscn").instantiate()
	root.add_child(w); current_scene = w
	w._start_solo("Vergleich"); w.in_game = true; w._show_panel(null)
	for f in 30: await process_frame
	for d in root.find_children("*","Window",true,false): d.hide()
	var shots := OS.get_environment("BILDER")
	var heist: Node3D = w.heist
	heist.building.set_detailed(true)
	w.clock.minutes = 760.0
	w.clock._render_sky()
	w.bar.debug("enter",w.players.get_node("1"))
	for f in 3: await process_frame
	paused = true
	w.population.process_mode = Node.PROCESS_MODE_DISABLED
	if shots:
		for layer in root.find_children("*","CanvasLayer",true,false): layer.hide()
		for actor in get_nodes_in_group("county_actor")+get_nodes_in_group("county_vehicle")+w.players.get_children()+get_nodes_in_group("transit_vehicle"): actor.hide()
		for c in w.transit.get_children(): if c.get_script(): c.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 75.0
	camera.make_current()
	var b := func(p: Vector3) -> Vector3: return heist.building.to_global(p)
	var bar_cell: Vector3 = w.bar.C.CELL
	var views := [
		["stadt_nord",Vector3(0,2.2,10),Vector3(0,2,-60)],["stadt_west",Vector3(-60,2.2,40),Vector3(-300,2,0)],
		["stadt_sued",Vector3(100,2.2,-40),Vector3(-80,3,300)],["park",Vector3(100,5,-20),Vector3(107,0,-1)],
		["land",Vector3(-700,30,300),Vector3(-300,10,0)],["ueber_stadt",Vector3(-200,90,250),Vector3(100,0,-100)],
		["heist_aussen",b.call(Vector3(18,2,60)),b.call(Vector3(18,6,20))],["heist_ost",b.call(Vector3(75,9,30)),b.call(Vector3(18,6,10))],
		["heist_halle",b.call(Vector3(17,1.7,26)),b.call(Vector3(17,2.5,5))],["heist_galerie",b.call(Vector3(3,5.3,20)),b.call(Vector3(22,2,5))],
		["heist_gewoelbe",b.call(Vector3(21,-2.9,12)),b.call(Vector3(30,-3,9.5))],["heist_keller",b.call(Vector3(9,-3,3.5)),b.call(Vector3(21,-3,3.5))],
		["heist_dach",b.call(Vector3(18,13.2,25)),b.call(Vector3(18,12.5,5))],["heist_turm",b.call(Vector3(29,23.6,2)),b.call(Vector3(33,24.5,7))],
		["bar",bar_cell+Vector3(-3,1.7,2.5),bar_cell+Vector3(1.5,1.2,-3)]]
	var in_bar: bool = OS.get_environment("BAR_FAR")!=""
	for view in views:
		camera.far = 140.0 if view[0]=="bar" and in_bar else 4000.0
		camera.global_position = view[1]
		camera.look_at(view[2])
		w.city._last_render_center = Vector2(INF,INF)
		w.city._update_render_distance()
		for f in 4: await process_frame
		if shots:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [shots,view[0]])
			continue
		var times := []
		for f in 80:
			var s := Time.get_ticks_usec(); await process_frame; times.append(Time.get_ticks_usec()-s)
		times.sort()
		print("CMP %-15s %6.2f ms  %5d draws" % [view[0],times[40]/1000.0,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
