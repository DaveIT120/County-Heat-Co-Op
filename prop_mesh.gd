extends RefCounted

static var _batched_cube: BoxMesh


# For identical parts that always move as one, with no individual interaction.
static func repeated_boxes(parent: Node3D, size: Vector3, surface: Material, count: int) -> MultiMesh:
	var cube := BoxMesh.new()
	cube.size = size
	cube.material = surface
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = cube
	batch.instance_count = count
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	parent.add_child(visual)
	return batch


static func compact_boxes(root: Node3D, flatten := false) -> void:
	var instances := []
	_collect_boxes(root,Transform3D.IDENTITY,instances,flatten)
	if instances.size()<2:
		return
	if not _batched_cube:
		_batched_cube = BoxMesh.new()
		var surface := StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo = true
		surface.roughness = 0.79
		_batched_cube.material = surface
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _batched_cube
	multi.instance_count = instances.size()
	for index in instances.size():
		var entry: Array = instances[index]
		multi.set_instance_transform(index,entry[0])
		multi.set_instance_color(index,entry[1])
		entry[2].hide()
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multi
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)


static func _collect_boxes(root: Node3D, pose: Transform3D, result: Array, flatten: bool) -> void:
	for node in root.get_children():
		var child := node as Node3D
		if not child or not child.visible or child.has_meta("keep_live"):
			continue
		var at := pose*child.transform
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box_mesh := child.mesh as BoxMesh
			var color := child.material_override as StandardMaterial3D
			if box_mesh and color and not color.albedo_texture and color.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
				result.append([at*Transform3D(Basis.from_scale(box_mesh.size),Vector3.ZERO),color.albedo_color,child])
		elif flatten:
			_collect_boxes(child,at,result,true)
		else:
			compact_boxes(child)


static func material(color: String, metal := 0.0, roughness := 0.75) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color(color)
	surface.metallic = metal
	surface.roughness = roughness
	return surface


static func box(parent: Node3D, size: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return piece(parent, mesh, at, surface)


static func cylinder(parent: Node3D, radius: float, length: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 0
	return piece(parent, mesh, at, surface)


static func ellipsoid(parent: Node3D, radii: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	var result := piece(parent, mesh, at, surface)
	result.scale = radii
	return result


static func taper(parent: Node3D, top: float, bottom: float, height: float, depth: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 0
	var result := piece(parent, mesh, at, surface)
	result.scale.z = depth
	return result


static func piece(parent: Node3D, mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.material_override = surface
	parent.add_child(result)
	result.position = at
	return result


static func pivot(parent: Node, at: Vector3) -> Node3D:
	var result := Node3D.new()
	parent.add_child(result)
	result.position = at
	return result


static func area(parent: Node3D, size: Vector3, at: Vector3, action: StringName) -> Area3D:
	var result := Area3D.new()
	result.collision_layer = 2
	result.collision_mask = 0
	result.monitoring = false
	result.monitorable = false
	result.set_meta("interaction", action)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	result.add_child(collider)
	parent.add_child(result)
	result.position = at
	return result


static func solid_box(body: CollisionObject3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	collider.position = at
	return collider
