extends MeshInstance3D

static var _beam_mesh: CylinderMesh
static var _materials := {}


func build(tint: Color) -> void:
	if not _beam_mesh:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = 0.054
		_beam_mesh.bottom_radius = 0.032
		_beam_mesh.height = 0.66
		_beam_mesh.radial_segments = 8
		_beam_mesh.rings = 0
	if not _materials.has(tint):
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://loot_beam.gdshader")
		surface.set_shader_parameter("tint",tint)
		_materials[tint] = surface
	name = "LootBeam"
	mesh = _beam_mesh
	material_override = _materials[tint]
	custom_aabb = AABB(Vector3.ONE * -0.75,Vector3.ONE * 1.5)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 42.0
