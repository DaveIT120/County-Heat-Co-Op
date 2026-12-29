extends SceneTree
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func fr(n: int) -> void:
	for i in n: await process_frame
func info() -> Array:
	var c := 0.0; var g := 0.0
	await fr(3)
	for i in 6:
		await process_frame; c += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()); g += RenderingServer.get_frame_setup_time_cpu()
	return [RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000,snappedf(c/6,0.1)]
func parts(node: Node, base: Array, depth: int, pad := "  ") -> void:
	var rows := []
	for child in node.get_children():
		if child is Node3D and child.visible and not child is Camera3D:
			child.visible = false; var r: Array = await info(); child.visible = true
			var d: int = base[0]-r[0]; var s: int = base[1]-r[1]
			if d+s>=8: rows.append([d+s,d,s,child])
	rows.sort_custom(func(a,b): return a[0]>b[0])
	for row in rows.slice(0,14):
		print(pad,"%-34s sicht %4d schatten %4d" % [str(row[3].name)+" "+(row[3].get_script().resource_path.get_file() if row[3].get_script() else ""),row[1],row[2]])
		if depth>0 and row[0]>60: await parts(row[3],base,depth-1,pad+"    ")
func run() -> void:
	RenderingServer.render_loop_enabled = false; seed(2)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); p = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.clock.set_period("day")
	await fr(200); for x in root.find_children("*","Window",true,false): x.hide()
	print("MSAA ",root.msaa_3d," Skala ",root.scaling_3d_scale," Fern ",p.camera.far)
	for l: Light3D in w.find_children("*","Light3D",true,false):
		if l.shadow_enabled: print("SCHATTENLICHT ",l.get_path()," ",l.get("directional_shadow_mode")," ",l.get("directional_shadow_max_distance"))
	var spots := {"Haupt":[Vector3(-12,0.95,-40),0.0],"Altstadt":[Vector3(120,0.95,60),0.6],"Gasse":[Vector3(147,0.95,87),2.0]}
	for key in spots:
		p.teleport_on_foot(spots[key][0]); p._view_yaw = spots[key][1]; p.rotation.y = p._view_yaw; p._sync_cameras(); await fr(240)
		w.process_mode = Node.PROCESS_MODE_DISABLED; RenderingServer.render_loop_enabled = true
		var base: Array = await info(); print("ORT ",key," [sicht,schatten,2D,gesamt,kDreiecke,cpu] ",base)
		if key!="Gasse": await parts(w,base,2)
		RenderingServer.render_loop_enabled = false; w.process_mode = Node.PROCESS_MODE_INHERIT; await fr(5)
	quit()
