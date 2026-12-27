extends MeshInstance3D

const CivilianBody := preload("res://civilian_car_body.gd")
const PAINT := ["#58747c", "#875956", "#a4a59b", "#58654a", "#514f64", "#997953"]
static var meshes := {}
static var material: StandardMaterial3D


func build(serial: int, variant := "", color := Color.TRANSPARENT, job := {}) -> void:
	var paint := color if color.a>0 else Color(PAINT[posmod(serial,PAINT.size())])
	var index := "%s%s%s" % [variant,paint.to_html(),job]
	if meshes.size()>220:
		meshes.clear()
	if variant in ["sport","offroad","van","pickup","supercar","bigvan","hatchback","wagon","muscle"]:
		meshes[index] = CivilianBody.mesh_for(variant,paint,true,job)
	elif not meshes.has(index):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(surface,Vector3(1.75,0.45,3.98),Vector3(0,0.47,0),job.get(CivilianBody.Kit.Zone.SIDE_LEFT,paint))
		_box(surface,Vector3(1.66,0.18,1.31),Vector3(0,0.78,-1.23),job.get(CivilianBody.Kit.Zone.HOOD,paint.lightened(0.09)))
		var cabin := Vector3(1.93,1.25,2.95) if variant=="swat" else Vector3(1.78,0.67,2.5) if variant=="military" else Vector3(1.59,0.37,1.62)
		var center := 0.36
		if variant.is_empty():
			cabin.y = 0.73
		_box(surface,cabin,Vector3(0,0.82+cabin.y/2,center),Color("#354b50"))
		_box(surface,Vector3(cabin.x+0.03,0.095,cabin.z+0.035),Vector3(0,0.82+cabin.y,center),job.get(CivilianBody.Kit.Zone.ROOF,paint))
		for side in [-1,1]:
			for end in [-1,1]:
				_box(surface,Vector3(0.24,0.54,0.57),Vector3(side*0.88,0.31,end*1.23),Color("#24272a"))
			_box(surface,Vector3(0.34,0.12,0.08),Vector3(side*0.61,0.59,-2.0),Color("#ddd5ab"))
			_box(surface,Vector3(0.31,0.12,0.08),Vector3(side*0.61,0.58,2.0),Color("#853f35"))
		meshes[index] = surface.commit()
	mesh = meshes[index]
	if material == null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.72
	material_override = material
	visibility_range_end = 145.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _box(surface: SurfaceTool, dimensions: Vector3, at: Vector3, shade: Color) -> void:
	var cube := BoxMesh.new()
	cube.size = dimensions
	var arrays := cube.get_mesh_arrays()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		surface.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
		surface.set_color(shade)
		surface.add_vertex(at+arrays[Mesh.ARRAY_VERTEX][index])
