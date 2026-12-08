extends MeshInstance3D

const Shapes := preload("res://sedan_proxy.gd")
static var models := {}
static var surface_material: StandardMaterial3D
var _arms: Array[MeshInstance3D] = []
var _phase := 0.0
var _hands_ready := false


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


func pose(delta: float, pace: float, aiming: bool, seated: bool, surrender := false) -> void:
	if not _hands_ready:
		_hands_ready = true
		const Props := preload("res://prop_mesh.gd")
		for side in [-1,1]:
			var arm := Props.box(self,Vector3(0.13,0.44,0.15),Vector3(side*0.26,1.10,0),Props.material("#64727a"))
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_arms.append(arm)
	_phase = fposmod(_phase+delta*(4.0+pace*1.65),TAU)
	for index in _arms.size():
		var side := -1.0 if index==0 else 1.0
		_arms[index].position.x = side*(0.32 if surrender else 0.26)
		_arms[index].position.y = 1.52 if surrender else 1.10
		_arms[index].rotation.z = -side*0.35 if surrender else 0.0
		var phase := sin(_phase+PI*index)*minf(pace/5.0,1.0)*0.68
		_arms[index].rotation.x = -1.32 if aiming else -0.75 if seated else phase
		_arms[index].position.z = -0.24 if aiming else -0.13 if seated else sin(phase)*0.12
