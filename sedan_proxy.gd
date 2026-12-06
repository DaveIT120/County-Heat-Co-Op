extends MeshInstance3D

const PAINT := ["#58747c", "#875956", "#a4a59b", "#58654a", "#514f64", "#997953"]
static var meshes := {}
static var material: StandardMaterial3D


func build(serial: int) -> void:
	var index := posmod(serial,PAINT.size())
	if not meshes.has(index):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var paint := Color(PAINT[index])
		_box(surface,Vector3(1.75,0.45,3.98),Vector3(0,0.47,0),paint)
		_box(surface,Vector3(1.66,0.18,1.31),Vector3(0,0.78,-1.23),paint.lightened(0.09))
		_box(surface,Vector3(1.59,0.37,1.62),Vector3(0,1.01,0.22),Color("#354b50"))
		_box(surface,Vector3(1.61,0.095,1.65),Vector3(0,1.24,0.22),paint)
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
