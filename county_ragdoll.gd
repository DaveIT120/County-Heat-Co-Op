extends Node3D

const Props := preload("res://prop_mesh.gd")
var _parts: Array[RigidBody3D] = []


func build(at: Vector3, yaw: float, jacket: Color, push: Vector3, point := Vector3.INF) -> void:
	global_position = at
	rotation.y = yaw
	var top := Props.material(jacket.to_html())
	var jeans := Props.material("#374c64")
	var skin := Props.material("#c98e69")
	var soles := Props.material("#292d31")
	var torso := _part("Torso",Vector3(0,1.12,0),Vector3(0.43,0.51,0.25),top,2.1)
	var head := _part("Head",Vector3(0,1.49,0),Vector3(0.25,0.25,0.23),skin,0.72)
	Props.box(head,Vector3(0.256,0.045,0.24),Vector3(0,0.11,0),soles)
	for x in [-0.059,0.059]:
		for angle in [-0.77,0.77]:
			var cross := Props.box(head,Vector3(0.049,0.011,0.007),Vector3(x,0.022,-0.119),soles)
			cross.rotation.z = angle
	_join(torso,head,Vector3(0,1.38,0))
	for side in [-1,1]:
		var arm := _part("Arm",Vector3(side*0.297,1.08,0),Vector3(0.14,0.48,0.14),skin,0.63)
		Props.box(arm,Vector3(0.151,0.17,0.151),Vector3(0,0.14,0),top)
		var leg := _part("Leg",Vector3(side*0.105,0.55,0),Vector3(0.17,0.60,0.18),jeans,0.88)
		Props.box(leg,Vector3(0.17,0.12,0.24),Vector3(0,-0.29,-0.035),soles)
		_join(torso,arm,Vector3(side*0.23,1.28,0))
		_join(torso,leg,Vector3(side*0.105,0.82,0))
	var impact := point if point.is_finite() else torso.global_position
	var nearest := torso
	for body in _parts:
		body.linear_velocity = push*0.66+Vector3.UP*0.15
		if body.global_position.distance_squared_to(impact)<nearest.global_position.distance_squared_to(impact):
			nearest = body
	var lever := (impact-nearest.global_position).limit_length(0.27)
	nearest.apply_impulse(push*nearest.mass*0.62,lever)
	var spin := Vector3.UP.cross(push)*clampf((impact.y-torso.global_position.y)*1.8,-1.5,1.5)
	torso.angular_velocity = spin
	head.angular_velocity = spin*1.23
	_settle()


func _part(label: String, at: Vector3, dims: Vector3, material: Material, weight: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = label
	body.position = at
	body.mass = weight
	body.collision_layer = 0
	body.collision_mask = 1
	body.linear_damp = 1.1
	body.angular_damp = 1.6
	add_child(body,true)
	Props.box(body,dims,Vector3.ZERO,material)
	Props.solid_box(body,dims,Vector3.ZERO)
	_parts.append(body)
	return body


func _join(first: RigidBody3D, second: RigidBody3D, at: Vector3) -> void:
	var joint := PinJoint3D.new()
	joint.position = at
	add_child(joint)
	joint.node_a = joint.get_path_to(first)
	joint.node_b = joint.get_path_to(second)


func _settle() -> void:
	await get_tree().create_timer(4.0).timeout
	for body in _parts:
		body.freeze = true
	await get_tree().create_timer(86.0).timeout
	queue_free()
