extends RigidBody3D

const Catalog := preload("res://weapon_catalog.gd")
const Items := preload("res://item_models.gd")
const Models := preload("res://weapon_models.gd")
const Props := preload("res://prop_mesh.gd")
const PHYSICS_LAYER := 4

signal throw_impact(at: Vector3)

var item: StringName
var quantity: int
var weapon_state: Dictionary
var target_pose := Transform3D.IDENTITY
var pose_revision := 0
var _replica := false
var _last_position := Vector3.ZERO
var _floor_clearance := 0.06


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
	surface.bounce = 0.75 if item==&"basketball" else 0.18
	physics_material_override = surface
	_replica = shared_replica
	_last_position = global_position

	var model := Props.pivot(self, Vector3.ZERO)
	if Catalog.WEAPONS.has(item):
		var meshes := Models.build(model, item)
		Models.show_parts(meshes, weapon_state.get("parts", Catalog.factory_parts(item)))
	else:
		Items.build(model, item)
	var bounds := _visual_bounds(model, model.transform)
	if not bounds.has_volume():
		bounds = AABB(-Vector3.ONE * 0.08, Vector3.ONE * 0.16)
	var collider_size := bounds.size.max(Vector3.ONE * 0.075)
	_floor_clearance = collider_size.y*0.5+0.018
	model.position -= bounds.get_center()
	if String(id).begins_with("vault_note_"):
		model.position.y -= (collider_size.y-bounds.size.y)*0.5
	if id==&"basketball":
		var ball := SphereShape3D.new()
		ball.radius = 0.12
		var collider := CollisionShape3D.new()
		collider.shape = ball
		add_child(collider)
	else:
		Props.solid_box(self,collider_size,Vector3.ZERO)
	if id!=&"dollar_coin":
		Props.area(self, collider_size + Vector3.ONE * 0.12, Vector3.ZERO, action)
	mass = 0.60 if id==&"basketball" else clampf(collider_size.length()*1.8,0.12,4.0)
	if Catalog.Valuables.ITEMS.has(item):
		var beam := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.054
		shape.bottom_radius = 0.032
		shape.height = 0.66
		beam.mesh = shape
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var beam_material := StandardMaterial3D.new()
		var tint := Catalog.rarity_color(int(Catalog.item(item).rarity))
		beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_material.albedo_color = Color(tint,0.57)
		beam.material_override = beam_material
		add_child(beam)
		beam.top_level = true
		beam.global_position = global_position + Vector3.UP*0.36
		beam.visibility_range_end = 42.0
		beam.set_script(preload("res://loot_beam.gd"))


func arm_throw() -> void:
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_throw_contact,CONNECT_ONE_SHOT)


func _throw_contact(_surface: Node) -> void:
	throw_impact.emit(global_position)
	set_deferred("contact_monitor",false)


func _physics_process(delta: float) -> void:
	if _replica:
		global_transform = global_transform.interpolate_with(target_pose, 1.0 - exp(-22.0 * delta))
		return
	var current := global_position
	if not sleeping and current.y < _last_position.y - 0.02 and Catalog.Valuables.ITEMS.has(item):
		var ray := PhysicsRayQueryParameters3D.create(_last_position+Vector3.UP*0.04,current-Vector3.UP*0.04,1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y > 0.55 and current.y < float(hit.position.y)-0.02:
			global_position = hit.position+Vector3.UP*_floor_clearance
			linear_velocity.y = 0.0
	_last_position = global_position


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
