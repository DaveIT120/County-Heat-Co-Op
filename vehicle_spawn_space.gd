extends RefCounted

static var bounds := BoxShape3D.new()


static func clear_at(context: Node3D, pose: Transform3D, players: Node3D, ignored: PhysicsBody3D = null) -> bool:
	bounds.size = Vector3(2.28,1.60,4.36)
	var box := PhysicsShapeQueryParameters3D.new()
	box.shape = bounds
	box.transform = pose.translated_local(Vector3.UP*0.88)
	box.collision_mask = 1 | 16
	if ignored:
		box.exclude = [ignored.get_rid()]
	if not context.get_world_3d().direct_space_state.intersect_shape(box,1).is_empty():
		return false
	for player in players.get_children():
		var local: Vector3 = pose.affine_inverse() * player.global_position
		if absf(local.x) < 1.55 and absf(local.z) < 2.61 and absf(local.y) < 2.35:
			return false
	for vehicle in context.get_tree().get_nodes_in_group("county_vehicle"):
		if vehicle == ignored:
			continue
		var offset: Vector3 = pose.affine_inverse() * vehicle.global_position
		if absf(offset.x) < 2.18 and absf(offset.z) < 4.12 and absf(offset.y) < 1.95:
			return false
	return true
