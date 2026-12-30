extends SceneTree
## Außenansicht: Benutzt wird, worauf das Fadenkreuz liegt, nicht wohin die Ich-Ansicht schauen würde.
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	RenderingServer.render_loop_enabled = false
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(20)
	var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; w.market.refund(1,9000000); w.purchase_home("plot_01"); await frames(5)
	var site: Node3D = w.plots.sites["plot_01"]; p.teleport_on_foot(site.to_global(Vector3(0,1.1,0))); await frames(30)
	# Zwei Möbel nebeneinander: Radio links, Kommode rechts. Aus beiden Ansichten muss dasselbe wie unter dem Kreuz gemeint sein.
	var owner: Dictionary = w.property_owners["plot_01"]; owner.furniture = []
	for i in 7: owner.furniture.append({"item":"dresser" if i%2==0 else "fridge","at":site.to_global(Vector3((i-3)*0.9,0.0,-2.4)),"yaw":PI,"built":0.0,"id":100+i})
	w.furniture._sync(); await frames(40)
	var space := w.get_world_3d().direct_space_state
	for third in [false,true]:
		p._set_third_person(third); var good := 0; var all := 0
		for step in 9:
			p._view_yaw = site.global_rotation.y+(step-4)*0.13; p.camera.rotation.x = -0.12; await frames(14)
			var cam := root.get_camera_3d(); var from := cam.global_position; var ahead := -cam.global_basis.z; from += ahead*maxf(0.0,(p.camera.global_position-from).dot(ahead)-0.1)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+ahead*9,1,[p.get_rid()]))
			if hit.is_empty() or not hit.collider.has_meta("furniture_id"): continue
			var eye: Vector3 = p.camera.global_position; var mine := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+p.gaze()*9,1,[p.get_rid()]))
			all += 1; good += int(not mine.is_empty() and mine.collider==hit.collider)
		check(all>=4 and good>=all-1,"%s: %d von %d Blicken treffen das Möbel unter dem Kreuz" % ["außen" if third else "innen",good,all])
	print("failures: ",failures); quit(failures)
