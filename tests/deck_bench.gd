extends Node
## Leistungsmessung auf dem echten Gerät, als Szene startbar (godot --path . res://tests/deck_bench.tscn). Speichert nichts.
## Misst an festen Orten: Bildzeit, Zeichnen (CPU/GPU), Logik, und was jeder Teil der Welt davon kostet.
var w: Node3D
var p: CharacterBody3D
var root: Window
func _ready() -> void: go.call_deferred()
var log_file: FileAccess
func out(t: String) -> void:
	print(t)
	if not log_file: log_file = FileAccess.open("res://deck_report.txt",FileAccess.WRITE)
	if log_file: log_file.store_line(t); log_file.flush()
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func gauge(label: String, count := 90) -> Dictionary:
	await frames(6)
	var view := root.get_viewport_rid(); var cpu := 0.0; var gpu := 0.0; var draws := 0; var worst := 0.0; var list := PackedFloat32Array(); var phys := 0.0; var proc := 0.0
	var last := Time.get_ticks_usec(); var start := last
	for i in count:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); list.append((now-last)/1000.0); last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu(); gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); proc += Performance.get_monitor(Performance.TIME_PROCESS)*1000.0; phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0
	var ms := (last-start)/1000.0/count; list.sort()
	if label!="": out("%-30s %5.1f FPS  Bild %5.1f  schlecht(95%%) %5.1f  max %5.1f | Zeichnen CPU %5.1f GPU %5.1f | Prozess %5.1f Physik %5.1f | Draws %5d Prim %5dk" % [label,1000.0/ms,ms,list[int(count*0.95)],list[count-1],cpu/count,gpu/count,proc/count,phys/count,draws/count,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000.0])
	return {"ms":ms,"cpu":cpu/count,"gpu":gpu/count}
func at(place: Vector3, yaw: float) -> void:
	p.teleport_on_foot(place); p._view_yaw = yaw; p.rotation.y = yaw; p._sync_cameras(); await frames(150)
func go() -> void:
	root = get_tree().root; RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	w = load("res://world.tscn").instantiate(); root.add_child(w); get_tree().current_scene = w
	w._start_solo("Messung"); w.in_game = true; w._show_panel(null); p = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	await frames(200); for x in root.find_children("*","Window",true,false): x.hide()
	out("GERÄT %s | %s | %s | Fenster %s | Skalierung %.2f | MSAA %d | VSync %d" % [RenderingServer.get_video_adapter_name(),RenderingServer.get_video_adapter_api_version(),OS.get_processor_name(),root.size,root.scaling_3d_scale,root.msaa_3d,DisplayServer.window_get_vsync_mode()])
	await gauge("wie eingestellt")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	var spots := {"Start":[p.global_position,p._view_yaw],"Altstadt":[Vector3(120,0.95,60),0.6],"Gasse":[Vector3(147,0.95,87),2.0],"Hauptstraße":[Vector3(-12,0.95,-40),0.0]}
	for key in spots: await at(spots[key][0],spots[key][1]); await gauge(key)
	await at(spots.Hauptstraße[0],0.0)
	var base: Dictionary = await gauge("Grundwert",180)
	var scale := root.scaling_3d_scale; root.scaling_3d_scale = 0.5; await gauge("halbe Auflösung"); root.scaling_3d_scale = scale
	var msaa := root.msaa_3d; root.msaa_3d = Viewport.MSAA_DISABLED; await gauge("ohne MSAA"); root.msaa_3d = msaa
	for sun: Light3D in w.find_children("*","DirectionalLight3D",true,false):
		if sun.shadow_enabled: sun.shadow_enabled = false; await gauge("ohne Schatten %s" % sun.name); sun.shadow_enabled = true
	var layers := []
	for l in root.find_children("*","CanvasLayer",true,false):
		if l.visible: layers.append(l); l.visible = false
	await gauge("ohne Oberfläche"); for l in layers: l.visible = true
	RenderingServer.render_loop_enabled = false; var dry: Dictionary = await gauge("nur Logik (ohne Zeichnen)",180)
	# Was kostet jeder Teil an Logik und an Zeichnen?
	var costs := []
	for child in w.get_children():
		if child is CanvasLayer and child.name=="Interface" or child.name=="Players" or child.name=="SimulationLOD": continue
		var mode: int = child.process_mode; child.process_mode = Node.PROCESS_MODE_DISABLED
		var r: Dictionary = await gauge("",50); child.process_mode = mode; costs.append([dry.ms-r.ms,child.name])
	var players: Node = w.players; players.process_mode = Node.PROCESS_MODE_DISABLED; var q: Dictionary = await gauge("",50); players.process_mode = Node.PROCESS_MODE_INHERIT; costs.append([dry.ms-q.ms,"Players"])
	RenderingServer.render_loop_enabled = true
	costs.sort_custom(func(a,b): return a[0]>b[0]); out("LOGIK "+", ".join(costs.slice(0,16).map(func(c): return "%s %.2f" % [c[1],c[0]])))
	costs = []
	for child in w.get_children():
		if not child is Node3D or not child.visible or child.name=="Players": continue
		child.visible = false; var r: Dictionary = await gauge("",30); child.visible = true; costs.append([base.ms-r.ms,child.name,base.cpu-r.cpu,base.gpu-r.gpu])
	costs.sort_custom(func(a,b): return a[0]>b[0]); out("BILD "+", ".join(costs.slice(0,16).map(func(c): return "%s %.2f (cpu %.2f gpu %.2f)" % [c[1],c[0],c[2],c[3]])))
	w.clock.set_period("night"); await frames(120); await gauge("Nacht")
	w.clock.set_period("day"); await frames(30)
	p.global_position = Vector3(-12,0.95,-40); w.crime._state(1).stars = 5; w.crime._state(1).position = p.global_position
	for i in 5: await frames(240); await gauge("5 Sterne %d" % i,120)
	out("ENDE"); get_tree().quit()
