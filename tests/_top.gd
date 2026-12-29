extends SceneTree
func _init(): call_deferred("run")
func run():
	var w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("FILM"); w.in_game = true; w._show_panel(null)
	RenderingServer.render_loop_enabled = false
	for i in 200: await process_frame
	for box in root.find_children("*","Window",true,false): box.hide()
	var p = w.players.get_node("1"); p.hud.hide(); p.gear.rig._surface.hide(); p.model.hide()
	var eye := Camera3D.new(); root.add_child(eye); eye.far = 500; eye.fov = 60
	var c := Vector3(-46,0,2)
	print("DBG ",w.chat.search(["/schießstand"],"schie"), w.city.buildings.filter(func(b): return b.get_meta("kind","")=="hospital").size()," Personal ",w.security._staff.keys().filter(func(k): return "hospital" in k))
	var shots = {"a_front":[c+Vector3(-14,9,32),c+Vector3(0,4,3)],"b_eingang":[c+Vector3(6,3,22),c+Vector3(3,2.2,8)],"c_innen":[c+Vector3(1,2.6,6.6),c+Vector3(-4,1,-3)],"d_betten":[c+Vector3(-1,2.8,2),c+Vector3(8,0.8,-1)],"e_hinten":[c+Vector3(-26,16,-30),c+Vector3(0,4,-3)],"f_empfang":[c+Vector3(-3,1.7,2),c+Vector3(-5.6,1.1,-2)]}
	for id in shots:
		eye.make_current(); eye.global_position = shots[id][0]; eye.look_at(shots[id][1])
		for i in 20: await process_frame
		RenderingServer.force_draw(); await process_frame; RenderingServer.force_draw(); root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % id)
	var fleet = w.population.fleet
	for car in fleet.get_node("Vehicles").get_children():
		if car.get("emergency")=="medical":
			print("DBG RTW ",car.name,car.global_position)
	var mine = null
	for car in fleet.get_node("Vehicles").get_children():
		if car.get("emergency")=="medical": mine = car
	if mine:
		mine.siren_on = true
		for lamp in mine.roof_lights: lamp.show()
		for shot in [["g_rtw_seite",Vector3(-5.5,2.2,-4.0)],["h_rtw_heck",Vector3(3.6,2.4,6.4)]]:
			eye.global_position = mine.to_global(shot[1]); eye.look_at(mine.to_global(Vector3(0,1.3,0.4)))
			RenderingServer.force_draw(); await process_frame; RenderingServer.force_draw(); root.get_texture().get_image().save_png("/tmp/perf/x_%s.png" % shot[0])
	quit()
