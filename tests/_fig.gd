extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null); var p: CharacterBody3D = w.players.get_node("1"); p.godmode = true; p.map_movement = true
	for i in 200: await physics_frame
	p.teleport_on_foot(Vector3(147,0.95,87)); w.crime.force_mask(1); w.crime._state(1).stars = 5; w.crime._state(1).position = p.global_position
	for i in 1500: await physics_frame
	var sum := {}; var n := {}
	for a in get_nodes_in_group("county_actor"):
		if not a.visible or not is_instance_valid(a.get("body")) or not a.body.visible: continue
		var c := 0; var per := {}
		for m: MeshInstance3D in a.body.find_children("*","MeshInstance3D",true,false):
			if m.is_visible_in_tree() and m.mesh and m.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: c += m.mesh.get_surface_count(); var j := str(a.body.get_path_to(m.get_parent())); per[j] = per.get(j,0)+1
		var k := str(a.response_uniform)+("/U" if a.uniform else ""); sum[k] = sum.get(k,0)+c; n[k] = n.get(k,0)+1
		if n[k]==1: print("FIG ",k," ",c," ",per," gd ",a.body.get_child_count())
	for k in sum: print("SUMME ",k," je Figur ",sum[k]/n[k]," Anzahl ",n[k])
	quit()
