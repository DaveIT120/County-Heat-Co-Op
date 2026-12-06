extends RigidBody3D

const Catalog := preload("res://weapon_catalog.gd")
const Items := preload("res://item_models.gd")
const Models := preload("res://weapon_models.gd")
const Props := preload("res://prop_mesh.gd")
const PHYSICS_LAYER := 4

var item: StringName
var quantity: int
var weapon_state: Dictionary
var target_pose := Transform3D.IDENTITY
var pose_revision := 0


func build(action: StringName, id: StringName, amount: int, state: Dictionary, shared_replica: bool) -> void:
	item = id
	quantity = amount
	weapon_state = state
	collision_layer = 0 if shared_replica else PHYSICS_LAYER
	collision_mask = 0 if shared_replica else 1 | PHYSICS_LAYER
	freeze = shared_replica
	continuous_cd = true
	linear_damp = 0.21
	angular_damp = 0.42
	var surface := PhysicsMaterial.new()
	surface.friction = 0.74
	surface.bounce = 0.18
	physics_material_override = surface
	set_physics_process(shared_replica)

	var model := Props.pivot(self, Vector3.ZERO)
	if Catalog.WEAPONS.has(item):
		var meshes := Models.build(model, item)
		Models.show_parts(meshes, weapon_state.get("parts", Catalog.factory_parts(item)))
	else:
		Items.build(model, item)
	var bounds := _visual_bounds(model, model.transform)
	if not bounds.has_volume():
		bounds = AABB(-Vector3.ONE * 0.08, Vector3.ONE * 0.16)
	var collider_size := bounds.size.max(Vector3.ONE * 0.035)
	model.position -= bounds.get_center()
	Props.solid_box(self, collider_size, Vector3.ZERO)
	Props.area(self, collider_size + Vector3.ONE * 0.12, Vector3.ZERO, action)
	mass = clampf(collider_size.length() * 1.8, 0.12, 4.0)


func _physics_process(delta: float) -> void:
	global_transform = global_transform.interpolate_with(target_pose, 1.0 - exp(-22.0 * delta))


func _visual_bounds(node: Node3D, root_pose: Transform3D) -> AABB:
	var bounds := AABB()
	if node is MeshInstance3D and node.mesh != null:
		bounds = root_pose * node.get_aabb()
	for child in node.get_children():
		if child is Node3D and child.visible:
			var other := _visual_bounds(child, root_pose * child.transform)
			if other.has_volume():
				bounds = bounds.merge(other) if bounds.has_volume() else other
	return bounds
