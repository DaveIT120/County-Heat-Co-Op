extends "res://tests/_count.gd"
func tally(label: String) -> void:
	if label not in ["Altstadt","Gasse","Süd"]: return
	var cam: Camera3D = p.camera; var planes := cam.get_frustum(); var eye := cam.global_position; var rows := {}
	for g: GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		if not g.is_visible_in_tree() or (g.layers & cam.cull_mask)==0 or g.get_viewport()!=root: continue
		var box: AABB = g.global_transform*g.get_aabb(); var d := box.get_center().distance_to(eye)
		if g.visibility_range_end>0.0 and d>g.visibility_range_end+g.visibility_range_end_margin or d<g.visibility_range_begin: continue
		var see := inside(planes,box); var casts := g.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d-box.size.length()*0.5<45.0
		if not see and not casts: continue
		var unit: Node = g.get_parent(); while unit and unit!=w and not unit.get_script(): unit = unit.get_parent()
		var f: String = unit.get_script().resource_path.get_file() if unit.get_script() else "?"
		if f not in ["county_building.gd","county_station.gd","city_fixture.gd","crew_model.gd","citizen_car.gd","county_road_traffic.gd","county_landscape.gd","field_bike.gd"]: continue
		var m: Material = g.material_override if g.material_override else (g.mesh.surface_get_material(0) if g is MeshInstance3D and g.mesh and g.mesh.get_surface_count()>0 else null)
		var col: String = m.albedo_color.to_html() if m is StandardMaterial3D else (m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader else "-")
		var key := "%-22s %-24s %-12s ab%3d ende%4d" % [f,str(g.name).left(24).rstrip("0123456789"),col,int(d/50)*50,int(g.visibility_range_end)]
		if not rows.has(key): rows[key] = [0,0,0.0]
		rows[key][0] += int(see); rows[key][1] += int(casts); rows[key][2] = maxf(rows[key][2],box.size.length())
	var ks: Array = rows.keys(); ks.sort(); print("ORT ",label)
	for k in ks:
		if rows[k][0]+rows[k][1]>=3: print("  ",k," sicht ",rows[k][0]," schatten ",rows[k][1]," groß %.1f" % rows[k][2])
