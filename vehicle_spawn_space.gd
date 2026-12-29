extends RefCounted

static var bounds := BoxShape3D.new()


## Platz für ein geparktes Zweirad, auch dicht an der Wand.
static func slim_at(context: Node3D, pose: Transform3D, players: Node3D) -> bool:
	bounds.size = Vector3(0.36,0.90,1.70)
	var box := PhysicsShapeQueryParameters3D.new()
	box.shape = bounds
	box.transform = pose.translated_local(Vector3.UP*0.72)
	box.collision_mask = 1 | 16
	if not context.get_world_3d().direct_space_state.intersect_shape(box,1).is_empty():
		return false
	for group: Node in [players]+context.get_tree().get_nodes_in_group("county_vehicle"):
		for body in (group.get_children() if group==players else [group]):
			if body is Node3D and body.global_position.distance_to(pose.origin)<(1.2 if group==players else 1.7):
				return false
	return true


static func clear_at(context: Node3D, pose: Transform3D, players: Node3D, ignored: PhysicsBody3D = null, large := false, aircraft := false, fighter := false, tank := false) -> bool:
	bounds.size = Vector3(2.48,2.50,5.60) if large else Vector3(2.28,1.60,4.36)
	var center := Vector3(0,1.33,0.39) if large else Vector3.UP*0.88
	if aircraft:
		bounds.size = Vector3(2.62,2.73,8.05)
		center = Vector3(0,1.45,1.47)
	if tank:
		bounds.size = Vector3(3.7,2.5,7.2)
		center = Vector3.UP*1.42
	if fighter:
		bounds.size = Vector3(8.0,2.4,11.9)
		center = Vector3.UP*1.35
	var box := PhysicsShapeQueryParameters3D.new()
	box.shape = bounds
	box.transform = pose.translated_local(center)
	box.collision_mask = 1 | 16
	if ignored:
		box.exclude = [ignored.get_rid()]
	if not context.get_world_3d().direct_space_state.intersect_shape(box,1).is_empty():
		return false
	for player in players.get_children():
		var local: Vector3 = pose.affine_inverse() * player.global_position
		if absf(local.x)<(1.76 if aircraft else 1.70 if large else 1.55) and absf(local.z-center.z)<(4.46 if aircraft else 3.20 if large else 2.61) and absf(local.y)<(2.65 if large or aircraft else 2.35):
			return false
	for vehicle in context.get_tree().get_nodes_in_group("county_vehicle"):
		if vehicle == ignored:
			continue
		var offset: Vector3 = pose.affine_inverse() * vehicle.global_position
		if absf(offset.x)<(2.40 if aircraft else 2.35 if large else 2.18) and absf(offset.z-center.z)<(5.98 if aircraft else 4.75 if large else 4.12) and absf(offset.y)<1.95:
			return false
	# Ferne Busse und Bahnen haben keine Kollision, stehen aber trotzdem im Weg.
	for coach in context.get_tree().get_nodes_in_group("transit_vehicle"):
		if not coach.solid and coach.is_visible_in_tree() and coach.gap_to(pose.origin+Vector3.UP)<(6.0 if fighter else 4.2 if aircraft else 2.6):
			return false
	return true
