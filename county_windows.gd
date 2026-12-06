extends StaticBody3D

var _panes := PackedVector3Array()
var _transforms: Array[Transform3D] = []
var _owners := PackedInt32Array()
var _owner_to_index := {}
var _mesh: MultiMesh


func build(source: Array[Transform3D], cube: Mesh, surface: Material, draw_distance: float) -> void:
	add_to_group("county_window")
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.mesh = cube
	_mesh.instance_count = source.size()
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = _mesh
	visual.material_override = surface
	visual.visibility_range_end = draw_distance
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	for index in source.size():
		var pose := source[index]
		_mesh.set_instance_transform(index,pose)
		_transforms.append(pose)
		_panes.append(pose.origin)
		var shape := BoxShape3D.new()
		shape.size = pose.basis.get_scale()
		var owner := create_shape_owner(self)
		shape_owner_set_transform(owner,pose.orthonormalized())
		shape_owner_add_shape(owner,shape)
		_owners.append(owner)
		_owner_to_index[owner] = index


func index_from_shape(index: int) -> int:
	return _owner_to_index.get(shape_find_owner(index),-1) if index >= 0 else -1


func set_pane(index: int, broken: bool) -> bool:
	if index < 0 or index >= _owners.size():
		return false
	var pose := _transforms[index]
	if broken:
		pose.basis = Basis.from_scale(Vector3.ZERO)
	_mesh.set_instance_transform(index,pose)
	shape_owner_set_disabled(_owners[index],broken)
	return true


func pane_position(index: int) -> Vector3:
	return to_global(_panes[index])
