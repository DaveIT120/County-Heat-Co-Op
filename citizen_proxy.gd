extends MeshInstance3D

const Shapes := preload("res://sedan_proxy.gd")
static var models := {}
static var surface_material: StandardMaterial3D


func build(jacket: Color) -> void:
	var key := jacket.to_html()
	if not models.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		Shapes._box(surface,Vector3(0.42,0.52,0.24),Vector3.UP*1.10,jacket)
		Shapes._box(surface,Vector3(0.24,0.27,0.22),Vector3.UP*1.52,Color("#bf8a65"))
		for side in [-1,1]:
			Shapes._box(surface,Vector3(0.15,0.75,0.17),Vector3(side*0.095,0.45,0),Color("#364d69"))
		models[key] = surface.commit()
	mesh = models[key]
	if surface_material == null:
		surface_material = StandardMaterial3D.new()
		surface_material.vertex_color_use_as_albedo = true
		surface_material.roughness = 0.9
	material_override = surface_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 145.0
