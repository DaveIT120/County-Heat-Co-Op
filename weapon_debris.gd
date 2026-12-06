extends RigidBody3D

const Props := preload("res://prop_mesh.gd")


static func casing(parent: Node, pose: Transform3D, wide: bool) -> void:
	var visual := Node3D.new()
	var metal := Props.material("#ba9250" if not wide else "#ad573c", 0.63)
	var length := 0.045 if wide else 0.032
	var radius := 0.010 if wide else 0.0065
	Props.cylinder(visual, radius, length, Vector3.ZERO, metal)
	Props.cylinder(visual, radius * 1.12, length * 0.17, Vector3.DOWN * length * 0.45, Props.material("#dac481", 0.67))
	spawn(parent, visual, pose, pose.basis.x * 2.45 + Vector3.UP * 1.25, Vector3(8, 7, 11),
		Vector3(radius * 2, length, radius * 2), 2.2, "EjectedCase")


static func spawn(parent: Node, visual: Node3D, pose: Transform3D, push: Vector3, spin: Vector3,
		dimensions: Vector3, lifetime: float, title: String) -> void:
	var body := RigidBody3D.new()
	body.name = title
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.12
	body.continuous_cd = true
	var surface := PhysicsMaterial.new()
	surface.friction = 0.73
	surface.bounce = 0.29
	body.physics_material_override = surface
	parent.add_child(body, true)
	body.global_transform = pose.orthonormalized()
	body.add_child(visual)
	visual.transform = Transform3D(Basis.from_scale(pose.basis.get_scale()), Vector3.ZERO)
	Props.solid_box(body, dimensions, Vector3.ZERO)
	body.linear_velocity = push
	body.angular_velocity = spin
	var timer := Timer.new()
	timer.one_shot = true
	body.add_child(timer)
	timer.timeout.connect(body.queue_free)
	timer.start(lifetime)
