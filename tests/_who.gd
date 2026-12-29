extends "res://tests/_count.gd"
func tally(label: String) -> void:
	var cam: Camera3D = p.camera; var planes := cam.get_frustum(); var eye := cam.global_position; var rows := {}
	for g: GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		if not g.is_visible_in_tree() or (g.layers & cam.cull_mask)==0 or g.get_viewport()!=root: continue
		var box: AABB = g.global_transform*g.get_aabb(); var d := box.get_center().distance_to(eye)
		if g.visibility_range_end>0.0 and d>g.visibility_range_end+g.visibility_range_end_margin or d<g.visibility_range_begin: continue
		var see := inside(planes,box); var casts := g.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d-box.size.length()*0.5<45.0
		if not see and not casts: continue
		var unit: Node = g.get_parent(); while unit and unit!=w and not unit.get_script(): unit = unit.get_parent()
		var kind := ""
		if unit.get("kind")!=null: kind = str(unit.get("kind"))
		var mat: Material = g.get("material_override") if g is GeometryInstance3D else null
		var key := "%s:%s|%s" % [unit.get_script().resource_path.get_file() if unit.get_script() else "?",kind,g.get_class().left(9)]
		if not rows.has(key): rows[key] = {"n":0,"s":0,"units":{},"mats":{},"far":0.0,"big":0.0,"name":""}
		var r: Dictionary = rows[key]; r.n += int(see); r.s += int(casts); r.units[unit] = true; r.far = maxf(r.far,d); r.big = maxf(r.big,box.size.length()); r.name = g.name
		if mat: r.mats[mat] = true
	var ks: Array = rows.keys(); ks.sort_custom(func(a,b): return rows[a].n+rows[a].s>rows[b].n+rows[b].s)
	print("ORT ",label)
	for k in ks.slice(0,24): var r: Dictionary = rows[k]; print("   %-58s sicht %3d schatten %3d Einheiten %3d Materialien %3d bis %.0f m" % [k,r.n,r.s,r.units.size(),r.mats.size(),r.far])
