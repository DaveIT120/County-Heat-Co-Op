extends SceneTree
## Was wird an einem Ort gezeichnet? Zählt sichtbare Meshes im Blickfeld, gruppiert nach Skript.
var w: Node3D
var p: CharacterBody3D
func _initialize() -> void: run.call_deferred()
func fr(n: int) -> void:
	for i in n: await physics_frame
func inside(planes: Array, box: AABB) -> bool:
	for plane: Plane in planes:
		var c := box.get_center(); var e := box.size*0.5
		if plane.distance_to(c)-(absf(plane.normal.x)*e.x+absf(plane.normal.y)*e.y+absf(plane.normal.z)*e.z)>0.0: return false
	return true
func who(n: Node) -> String:
	var path := ""; var k := n; var steps := 0
	while k and k!=w:
		var s = k.get_script()
		if s and s.resource_path!="": path = s.resource_path.get_file().trim_suffix(".gd")+("<"+path if path!="" else ""); steps += 1
		if steps>=3: break
		k = k.get_parent()
	return path
func tally(label: String) -> void:
	var cam: Camera3D = p.camera; var planes := cam.get_frustum(); var eye := cam.global_position
	var seen := {}; var cast := {}; var total := 0; var ncast := 0; var all := 0; var tris := {}
	for g: GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		all += 1
		if not g.is_visible_in_tree() or (g.layers & cam.cull_mask)==0 or g.get_viewport()!=root: continue
		var box: AABB = g.global_transform*g.get_aabb(); var d := box.get_center().distance_to(eye)
		if g.visibility_range_end>0.0 and d>g.visibility_range_end+g.visibility_range_end_margin or d<g.visibility_range_begin: continue
		var n := 1; var t := 0
		if g is MeshInstance3D: 
			if not g.mesh: continue
			n = g.mesh.get_surface_count()
		elif g is MultiMeshInstance3D and (not g.multimesh or g.multimesh.visible_instance_count==0 or g.multimesh.instance_count==0): continue
		var key := who(g)
		if inside(planes,box): seen[key] = seen.get(key,0)+n; total += n
		if g.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d-box.size.length()*0.5<45.0: cast[key] = cast.get(key,0)+n; ncast += n
	print("ORT ",label," gesamt ",total," Schattenwerfer ",ncast," Meshes in der Welt ",all," Knoten ",get_node_count())
	for set_ in [seen,cast]:
		var keys: Array = set_.keys(); keys.sort_custom(func(a,b): return set_[a]>set_[b])
		print("   ",", ".join(keys.slice(0,26).map(func(k): return "%s %d" % [k,set_[k]])))
func run() -> void:
	seed(2)
	w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); p = w.players.get_node("1"); p.godmode = true; p.map_movement = true; w.clock.set_period("day")
	await fr(200)
	var spots := {"Haupt":[Vector3(-12,0.95,-40),0.0],"Altstadt":[Vector3(120,0.95,60),0.6],"Gasse":[Vector3(147,0.95,87),2.0],"Süd":[Vector3(20,0.95,300),3.0]}
	for key in spots:
		p.teleport_on_foot(spots[key][0]); p._view_yaw = spots[key][1]; p.rotation.y = p._view_yaw; p._sync_cameras(); await fr(300); tally(key)
	w.crime._state(1).stars = 5; w.crime._state(1).position = p.global_position
	await fr(1500); tally("5 Sterne")
	quit()
