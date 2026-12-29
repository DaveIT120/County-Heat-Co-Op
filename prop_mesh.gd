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


static var _fused := {}
static var _fused_skin: StandardMaterial3D


## Alles Sichtbare unter root wird ein einziges Mesh mit Eckenfarben (ein Zeichenaufruf). Gleicher Schlüssel = gleiches Mesh.
static func fuse(root: Node3D, key: String) -> void:
	var tool: SurfaceTool = null if _fused.has(key) else SurfaceTool.new()
	if tool:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inverse := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		var skin := part.material_override as StandardMaterial3D
		var pose := Transform3D.IDENTITY
		var up: Node3D = part
		var shown := true
		while up and up!=root:
			shown = shown and up.visible
			pose = up.transform*pose
			up = up.get_parent() as Node3D
		if not shown or not skin or not part.mesh or skin.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if tool:
			var faces := part.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = faces[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = faces[Mesh.ARRAY_NORMAL]
			var order: PackedInt32Array = faces[Mesh.ARRAY_INDEX] if faces[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(points.size()))
			var turn := pose.basis.inverse().transposed()
			tool.set_color(skin.albedo_color)
			for i in order:
				tool.set_normal((turn*normals[i]).normalized())
				tool.add_vertex(pose*points[i])
		part.set_meta("fused",true)
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.has_meta("fused"):
			part.hide()
	if tool:
		_fused[key] = tool.commit()
	if not _fused_skin:
		_fused_skin = material("#ffffff",0.25,0.5)
		_fused_skin.vertex_color_use_as_albedo = true
		_fused_skin.vertex_color_is_srgb = true
	var whole := piece(root,_fused[key],Vector3.ZERO,_fused_skin)
	whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Kleinkram (Rippen, Schrauben, Seitenplatten) einer Baugruppe in derselben Farbe wird je ein Mesh. keep: Knoten, die einzeln bleiben.
static func tidy(root: Node3D, key: String, keep: Array, apart := []) -> void:
	var joints: Array[Node] = [root]
	joints.append_array(root.find_children("*","Node3D",true,false).filter(func(n: Node): return n is not MeshInstance3D))
	var number := 0
	for joint: Node3D in joints:
		if joint in apart:
			continue
		var groups := {}
		for child in joint.get_children():
			var part := child as MeshInstance3D
			if not part or part in keep or part.get_child_count()>0 or not part.visible or not part.material_override:
				continue
			var box := part.transform*part.get_aabb()
			if box.get_longest_axis_size()<=0.055 or absf(box.get_center().x)>0.012:
				groups.get_or_add(part.material_override,[]).append(part)
		for skin: Material in groups:
			var list: Array = groups[skin]
			if list.size()<2:
				continue
			number += 1
			var name := "%s/%d" % [key,number]
			if not _fused.has(name):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				for part: MeshInstance3D in list:
					var faces := part.mesh.surface_get_arrays(0)
					var points: PackedVector3Array = faces[Mesh.ARRAY_VERTEX]
					var normals: PackedVector3Array = faces[Mesh.ARRAY_NORMAL]
					var order: PackedInt32Array = faces[Mesh.ARRAY_INDEX] if faces[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(points.size()))
					var turn := part.basis.inverse().transposed()
					for i in order:
						tool.set_normal((turn*normals[i]).normalized())
						tool.add_vertex(part.transform*points[i])
				_fused[name] = tool.commit()
			for part: MeshInstance3D in list:
				joint.remove_child(part)
				part.free()
			piece(joint,_fused[name],Vector3.ZERO,skin)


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
