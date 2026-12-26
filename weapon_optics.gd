extends RefCounted

const Props := preload("res://prop_mesh.gd")
const TUBES := {
	&"compact_scope": Vector3(0.152, 0.035, 0.030),
	&"scope_4x": Vector3(0.218, 0.043, 0.036),
	&"scope": Vector3(0.300, 0.055, 0.046),
	&"scope_16x": Vector3(0.370, 0.064, 0.052),
}


static func build(root: Node3D, top: float, muzzle: float, sidearm: bool, dark: Material, trim: Material) -> Dictionary:
	var mounts := {}
	var eyes := {}
	var radii := {}
	var iron := Props.pivot(root, Vector3.ZERO)
	var iron_rear := Vector3(0, top + 0.021, 0.005 if sidearm else 0.05)
	for side in [-1, 1]:
		Props.box(iron, Vector3(0.010, 0.021, 0.018), iron_rear + Vector3(side * 0.017, -0.003, 0), dark)
	Props.box(iron, Vector3(0.046, 0.007, 0.019), iron_rear + Vector3.DOWN * 0.016, dark)
	var blade := Vector3(0, iron_rear.y - 0.012, muzzle + 0.049)
	Props.box(iron, Vector3(0.010, 0.023, 0.018), blade, trim)
	Props.box(iron, Vector3(0.005, 0.004, 0.003), blade + Vector3(0, 0.008, 0.011), Props.material("#e6bc76"))
	mounts[&"iron"] = iron
	eyes[&"iron"] = iron_rear

	for sight in [&"dot", &"holo"]:
		var holo: bool = sight == &"holo"
		var window := Props.pivot(root, Vector3(0, top + (0.048 if holo else 0.036), -0.064))
		_open_sight(window, holo, dark, trim)
		mounts[sight] = window
		eyes[sight] = window.position

	for id in TUBES:
		var dimensions: Vector3 = TUBES[id]
		var rear := Vector3(0, top + dimensions.z + 0.015, 0.109 if sidearm else 0.145)
		var tube := Props.pivot(root, rear)
		_scope_tube(tube, dimensions, dark, trim)
		mounts[id] = tube
		eyes[id] = rear
		radii[id] = dimensions.z * 0.92
	return {"mounts": mounts, "eyes": eyes, "radii": radii}


static func build_loot(root: Node3D, id: StringName) -> void:
	var dark := Props.material("#202629", 0.27)
	var trim := Props.material("#526065", 0.64)
	if TUBES.has(id):
		var dimensions: Vector3 = TUBES[id]
		_scope_tube(Props.pivot(root, Vector3(0, 0.015, dimensions.x * 0.5)), dimensions, dark, trim)
	else:
		_open_sight(root, id == &"holo", dark, trim)


static func _open_sight(parent: Node3D, holo: bool, dark: Material, trim: Material) -> void:
	var width := 0.081 if holo else 0.058
	var height := 0.066 if holo else 0.048
	var depth := 0.048 if holo else 0.030
	Props.box(parent, Vector3(width + 0.012, 0.023, depth + 0.022), Vector3(0, -height * 0.5 - 0.011, -0.005), dark)
	Props.box(parent, Vector3(width, 0.010, depth), Vector3(0, height * 0.5, 0), trim)
	for side in [-1, 1]:
		Props.box(parent, Vector3(0.011, height, depth), Vector3(side * width * 0.5, 0, 0), dark)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.30, 0.70, 0.78, 0.13)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Props.box(parent, Vector3(width, height, 0.002), Vector3(0, 0, -0.01), glass)
	var light := Props.material("#ff594b")
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dot := Props.cylinder(parent, 0.00155, 0.0007, Vector3(0, 0, -0.006), light)
	dot.rotation.x = PI * 0.5
	if holo:
		_ring(parent, 0.0145, 0.00066, Vector3(0, 0, -0.006), light)
		for side in [-1, 1]:
			Props.box(parent, Vector3(0.004, 0.0010, 0.001), Vector3(side * 0.017, 0, -0.006), light)
			Props.box(parent, Vector3(0.0010, 0.004, 0.001), Vector3(0, side * 0.017, -0.006), light)


static func _scope_tube(parent: Node3D, dimensions: Vector3, dark: Material, trim: Material) -> void:
	var length := dimensions.x
	var front_radius := dimensions.y
	var back_radius := dimensions.z
	var shell := CylinderMesh.new()
	shell.top_radius = front_radius + 0.005
	shell.bottom_radius = back_radius + 0.005
	shell.height = length
	shell.radial_segments = 24
	shell.cap_bottom = false
	shell.cap_top = false
	var housing := Props.piece(parent, shell, Vector3(0, 0, -length * 0.5), dark)
	housing.rotation.x = -PI * 0.5
	# Auch von innen zeichnen, sonst sieht man schräg von hinten durch die Rohrwand.
	var wall: StandardMaterial3D = dark.duplicate()
	wall.cull_mode = BaseMaterial3D.CULL_DISABLED
	housing.material_override = wall
	_ring(parent, front_radius + 0.003, 0.011, Vector3(0, 0, -length), trim)
	_ring(parent, back_radius + 0.003, 0.011, Vector3.ZERO, trim)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.17, 0.24, 0.72)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.12
	glass.metallic_specular = 0.9
	for lens in [Vector2(front_radius, -length + 0.008), Vector2(back_radius, -0.008)]:
		var pane := Props.cylinder(parent, lens.x + 0.003, 0.002, Vector3(0, 0, lens.y), glass)
		(pane.mesh as CylinderMesh).radial_segments = 24
		pane.rotation.x = PI * 0.5
	Props.cylinder(parent, 0.015, 0.022, Vector3(0, back_radius + 0.004, -length * 0.48), trim)
	Props.box(parent, Vector3(0.055, 0.031, length * 0.60), Vector3(0, -back_radius - 0.007, -length * 0.48), dark)


static func _ring(parent: Node3D, radius: float, thickness: float, at: Vector3, material: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness * 0.5
	mesh.outer_radius = radius + thickness * 0.5
	mesh.rings = 28
	mesh.ring_segments = 8
	var ring := Props.piece(parent, mesh, at, material)
	ring.rotation.x = PI * 0.5
