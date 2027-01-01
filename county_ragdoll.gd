extends Node3D

const Props := preload("res://prop_mesh.gd")
## Von county_bodies.gd geführt: keine Frist, kann getragen werden.
signal landed(at: Vector3, speed: float)
signal rested(at: Vector3)
var managed := false
var _moving := 0.0
var _fall := 0.0
var _held := false
var _from := {}
var _baked: Node3D
var _bake_run := 0
var _merged: Array[GeometryInstance3D] = []
const Gore := preload("res://county_gore.gd")
const BODY := preload("res://crew_body.gdshader")
const UNIFORM := preload("res://facility/uniform.gdshader")
const SEVERED_LIFE := 6.5
## Leichenteile stoßen aneinander, auch an die anderer Leichen. Gelenke bewegen sich nur so weit wie echte.
const FLESH_LAYER := 1<<12
const STUMP := "#c4060a"
var _parts: Array[RigidBody3D] = []
var _severed: Array[RigidBody3D] = []
## Abgerissene Teile (county_gore.gd): Der Kopf fehlt ganz, Arme und Beine fliegen einzeln davon.
var wound := 0
var _bloody := {}
var skin_color := Color("#c98e69")
var hair_color := Color("#2c211b")


## Leiche bauen. Ist source eine Crew-Figur (crew_model.gd), übernimmt die Leiche deren Körperteile
## mit allen Farben, Frisur, Gesicht, Uniform und Kostüm in der letzten Pose. Sonst Einheitspuppe.
func build(at: Vector3, yaw: float, jacket: Color, push: Vector3, point := Vector3.INF, source: Node3D = null, parts := 0) -> void:
	wound = parts
	if is_instance_valid(source) and source.get("_torso") is Node3D and not source.get("_arms").is_empty():
		_build_from(source, push, point)
		return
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
	_join(torso,head,to_global(Vector3(0,1.38,0)))
	for side in [-1,1]:
		var arm := _part("Arm",Vector3(side*0.297,1.08,0),Vector3(0.14,0.48,0.14),skin,0.63)
		Props.box(arm,Vector3(0.151,0.17,0.151),Vector3(0,0.14,0),top)
		var leg := _part("Leg",Vector3(side*0.105,0.55,0),Vector3(0.17,0.60,0.18),jeans,0.88)
		Props.box(leg,Vector3(0.17,0.12,0.24),Vector3(0,-0.29,-0.035),soles)
		_join(torso,arm,to_global(Vector3(side*0.23,1.28,0)))
		_join(torso,leg,to_global(Vector3(side*0.105,0.82,0)))
	_launch(torso, head, push, point)
	_settle()


## Teile der Figur in Weltlage nachbauen: Rumpf (mit Hüfte), Kopf, je Arm Ober- und Unterarm, je Bein
## Ober- und Unterschenkel. Gelenke sitzen an den Pivots der Figur.
func _build_from(source: Node3D, push: Vector3, point: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, source.global_position)
	var face: Node3D = source.get("face")
	if is_instance_valid(face) and face.visible and face.has_method("set_mood"):
		face.set_mood(&"dead")
	var hips: Node3D = source.get("_hips")
	var torso_pivot: Node3D = source.get("_torso")
	var head_pivot: Node3D = source.get("_head")
	var arms: Array = source.get("_arms")
	var forearms: Array = source.get("_forearms")
	var thighs: Array = source.get("_thighs")
	var shins: Array = source.get("_shins")
	var stop := [head_pivot]+arms+forearms+thighs+shins
	# Schrot in die Brust: Der Oberkörper ist weg. Übrig bleiben Hüfte und Beine, Kopf und Arme fliegen einzeln.
	var blown := (wound&Gore.TORSO)!=0 and ((wound>>8)&7)>=3
	var torso := _copy_part("Torso", torso_pivot, [hips], stop+[torso_pivot] if blown else stop, 1.3 if blown else 2.1)
	if blown:
		_stump(torso,torso_pivot,Vector3(0.24,0.10,0.17))
	torso.set_meta("slot","torso")
	for kind in ["skin","hair"]:
		var surface := source.get("_%s_material" % kind) as StandardMaterial3D
		if surface:
			set(kind+"_color",surface.albedo_color)
	var head: RigidBody3D = null
	if (wound&Gore.HEAD)==0:
		head = _copy_part("Head", head_pivot, [head_pivot], [], 0.72)
		head.set_meta("slot","head")
		if blown:
			_tear(head,null,head_pivot)
		else:
			_link(torso, head, head_pivot, "neck")
	elif not blown:
		_stump(torso,head_pivot,Vector3(0.10,0.05,0.10))
	for side in 2:
		var upper := _copy_part("Arm", arms[side], [arms[side]], [forearms[side]], 0.34)
		var lower := _copy_part("Forearm", forearms[side], [forearms[side]], [], 0.29)
		if blown and arms[side].visible:
			_tear(upper,lower,arms[side])
		elif blown:
			_severed.append_array([upper,lower])
		elif (wound&Gore.ARM[side])==0:
			_link(torso, upper, arms[side], "shoulder", -1.0 if side==0 else 1.0)
		else:
			Gore.shoulder(torso,torso_pivot,arms[side].position,torso.global_transform.affine_inverse()*torso_pivot.global_transform)
			if arms[side].visible:
				_tear(upper,lower,arms[side])
			else:
				# Der liegt schon irgendwo anders.
				_severed.append_array([upper,lower])
				for gone in [upper,lower]:
					gone.hide()
		_link(upper, lower, forearms[side], "elbow")
		upper.set_meta("slot","arm%d" % side)
		lower.set_meta("slot","forearm%d" % side)
		var thigh := _copy_part("Thigh", thighs[side], [thighs[side]], [shins[side]], 0.5)
		var shin := _copy_part("Shin", shins[side], [shins[side]], [], 0.38)
		thigh.set_meta("slot","thigh%d" % side)
		shin.set_meta("slot","shin%d" % side)
		_link(torso, thigh, thighs[side], "hip", -1.0 if side==0 else 1.0)
		if (wound&Gore.LEG[side])==0:
			_link(thigh, shin, shins[side], "knee")
		else:
			_stump(thigh,shins[side],Vector3(0.11,0.05,0.13))
			_tear(shin,null,shins[side])
	_launch(torso, head, push, point)
	_settle()


## Ein Teil: RigidBody an der Weltlage des Pivots, darin Kopien aller sichtbaren Meshes unter roots,
## ohne in stop-Pivots hinabzusteigen. Kollision als Box um die kopierten Meshes.
func _copy_part(label: String, pivot: Node3D, roots: Array, stop: Array, weight: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = label
	body.mass = weight
	body.collision_layer = 0
	body.collision_mask = 1
	body.linear_damp = 1.1
	body.angular_damp = 1.6
	add_child(body, true)
	var frame := pivot.global_transform.orthonormalized()
	body.global_transform = frame
	var bounds := AABB()
	var first := true
	for root in roots:
		for mesh in _meshes(root, stop):
			if mesh.layers==0:
				# Verdeckte Spielfigur unter einer Uniform (facility/kits.gd): gibt nur die Trefferform vor.
				var hull: AABB = frame.affine_inverse()*mesh.global_transform*mesh.get_aabb()
				bounds = hull if first else bounds.merge(hull)
				first = false
				continue
			var copy: GeometryInstance3D
			if mesh is MultiMeshInstance3D:
				# Zusammengefasste NPC-Körper (character_skin.gd / prop_mesh.gd): das MultiMesh mitnehmen.
				var batch := MultiMeshInstance3D.new()
				batch.multimesh = (mesh as MultiMeshInstance3D).multimesh
				copy = batch
			else:
				var single := MeshInstance3D.new()
				single.mesh = mesh.mesh
				copy = single
			copy.material_override = _stained(mesh.material_override)
			if mesh.has_meta("char_source"):
				copy.set_meta("char_source", mesh.get_meta("char_source"))
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			copy.layers = mesh.layers
			body.add_child(copy)
			copy.transform = frame.affine_inverse()*mesh.global_transform
			if mesh.has_meta("kit"):
				continue
			var box: AABB = copy.transform*mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
	if first:
		bounds = AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1, 0.1, 0.1))
	var shape := BoxShape3D.new()
	shape.size = (bounds.size*(Vector3(0.90,0.92,0.92) if label in ["Torso","Head"] else Vector3(0.80,0.92,0.84))).max(Vector3(0.06, 0.06, 0.06))
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = bounds.get_center()
	body.add_child(collider)
	body.collision_layer = FLESH_LAYER
	body.collision_mask = 1|FLESH_LAYER
	_parts.append(body)
	return body


## Gelenk mit Anschlag. Die Grenzen gelten ab der geraden Haltung, nicht ab der, in der er starb: Dafür steht
## das Teil beim Anlegen kurz gerade.
func _link(first: RigidBody3D, second: RigidBody3D, pivot: Node3D, kind: String, side := 0.0) -> void:
	var at := pivot.global_position
	var now := second.global_transform
	var straight := first.global_basis.orthonormalized()
	var joint: Joint3D
	var axis: Basis
	if kind in ["elbow","knee"]:
		var hinge := HingeJoint3D.new()
		# Um die Querachse, und nur in eine Richtung.
		axis = straight*Basis(Vector3.UP,PI*0.5)
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,ELBOW.x if kind=="elbow" else KNEE.x)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,ELBOW.y if kind=="elbow" else KNEE.y)
		joint = hinge
	else:
		var cone := ConeTwistJoint3D.new()
		var way: Vector3 = {"neck":Vector3(0,1,0),"shoulder":Vector3(side*0.85,-0.60,-0.30),"hip":Vector3(side*0.16,-1.0,-0.55)}[kind]
		var limit: Vector2 = {"neck":Vector2(0.50,0.70),"shoulder":Vector2(1.05,0.9),"hip":Vector2(0.72,0.35)}[kind]
		way = way.normalized()
		var other := way.cross(Vector3.BACK if absf(way.z)<0.9 else Vector3.UP).normalized()
		axis = straight*Basis(way,other,way.cross(other))
		# Das Teil zeigt beim Anlegen in die Mitte seines Spielraums.
		straight = straight*Basis(Quaternion(Vector3.UP if kind=="neck" else Vector3.DOWN,way))
		cone.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN,limit.x)
		cone.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN,limit.y)
		joint = cone
	add_child(joint)
	joint.global_transform = Transform3D(axis,at)
	second.global_transform = Transform3D(straight,at)
	joint.node_a = joint.get_path_to(first)
	joint.node_b = joint.get_path_to(second)
	second.global_transform = now


## Die Leiche bekommt eigenes Material mit Blutflecken; der Shader ist derselbe wie bei Lebenden.
func _stained(surface: Material) -> Material:
	if (wound&Gore.CHARRED)!=0:
		return load("res://county_ordnance.gd").charred_skin()
	if (wound&Gore.DRY)!=0 or wound==0 or not surface is ShaderMaterial or not surface.shader in [BODY,UNIFORM]:
		return surface
	if not _bloody.has(surface):
		var own := surface.duplicate() as ShaderMaterial
		own.set_shader_parameter("blood",0.62 if (wound&(Gore.HEAD|Gore.TORSO))!=0 else 0.54)
		_bloody[surface] = own
	return _bloody[surface]


## Ort jedes Punktes im alten Teil merken, damit die Blutflecken beim Verschmelzen bleiben, wo sie sind.
func _keep_place(mesh: Mesh, scale_by: Vector3) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var flat := PackedVector2Array()
	var depth := PackedVector2Array()
	flat.resize(points.size())
	depth.resize(points.size())
	for i in points.size():
		var at := points[i]*scale_by
		flat[i] = Vector2(at.x,at.y)
		depth[i] = Vector2(at.z,1.0)
	data[Mesh.ARRAY_TEX_UV] = flat
	data[Mesh.ARRAY_TEX_UV2] = depth
	_number(data)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result


## Manche Teile (Ärmel) haben keine Punktliste. Mit anderen verschmolzen, wären sie sonst unsichtbar.
static func _number(data: Array) -> void:
	if data[Mesh.ARRAY_INDEX]!=null and not (data[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return
	data[Mesh.ARRAY_INDEX] = PackedInt32Array(range((data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


static func _with_index(mesh: Mesh) -> Mesh:
	if mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_INDEX:
		return mesh
	var data := mesh.surface_get_arrays(0)
	_number(data)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result


func _stump(body: RigidBody3D, pivot: Node3D, size: Vector3) -> void:
	var piece := Props.box(body,size,Vector3.ZERO,Props.material(STUMP,0.0,0.25))
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.global_transform = pivot.global_transform.orthonormalized()
	var bone := Props.box(piece,size*Vector3(0.34,1.25,0.34) if size.y<size.x else size*Vector3(1.25,0.34,0.34),Vector3.ZERO,Props.material("#d8ccb0"))
	bone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Teil ab: verschwindet nach ein paar Sekunden.
func _tear(first: RigidBody3D, second: RigidBody3D, pivot: Node3D) -> void:
	_stump(first,pivot,Vector3(0.10,0.04,0.10))
	for body in [first,second]:
		if body:
			_severed.append(body)


## Wo der Rumpf liegt.
func resting_place() -> Vector3:
	return _parts[0].global_position if not _parts.is_empty() and is_instance_valid(_parts[0]) else global_position


func torso() -> Node3D:
	return _parts[0] if not _parts.is_empty() else null


func _meshes(root: Node, stop: Array) -> Array:
	var found := []
	for child in root.get_children():
		if child in stop:
			continue
		var node := child as Node3D
		if not node or not node.visible:
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			found.append(node)
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
			found.append(node)
		found.append_array(_meshes(node, stop))
	return found


func _launch(torso: RigidBody3D, head: RigidBody3D, push: Vector3, point: Vector3) -> void:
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
	if head:
		head.angular_velocity = spin*1.23
	for body in _severed:
		body.linear_velocity += Vector3(randf_range(-1.6,1.6),randf_range(1.6,3.2),randf_range(-1.6,1.6))+push*0.25
		body.angular_velocity = Vector3(randf_range(-9,9),randf_range(-9,9),randf_range(-9,9))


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


## Beugung in Bogenmaß.
const ELBOW := Vector2(-2.3,0.05)
const KNEE := Vector2(-0.05,2.1)


func _join(first: RigidBody3D, second: RigidBody3D, at: Vector3) -> void:
	var joint := PinJoint3D.new()
	add_child(joint)
	joint.global_position = at
	joint.node_a = joint.get_path_to(first)
	joint.node_b = joint.get_path_to(second)


# ---------------------------------------------------------------- Tragen und Ruhen (county_bodies.gd)

func pick_up() -> void:
	_unbake()
	_held = true
	_from.clear()
	for body in _parts:
		if body not in _severed:
			body.freeze = true
			_from[body] = body.global_transform


## Versteckten Körper an eine andere Stelle holen, bevor ihn jemand greift.
func move_held(at: Vector3) -> void:
	var offset := at-resting_place()
	for body in _parts:
		if body not in _severed:
			body.global_position += offset


## Alle Teile in die Tragehaltung bringen; share blendet aus der Lage beim Aufheben über.
func hold(frame: Transform3D, frames: Dictionary, share: float) -> void:
	for body: RigidBody3D in _from:
		var goal: Transform3D = frame*(frames[body.get_meta("slot")] as Transform3D)
		body.global_transform = goal if share>=1.0 else (_from[body] as Transform3D).interpolate_with(goal,share)


func let_go(shift: Vector3, speed: Vector3) -> void:
	_held = false
	for body: RigidBody3D in _from:
		body.global_position += shift
		body.freeze = false
		body.linear_velocity = speed
		body.angular_velocity = Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*speed.length()*0.5
	_from.clear()
	_moving = 0.0
	_fall = 0.0
	set_physics_process(true)


func rest_at(at: Vector3) -> void:
	var offset := at-resting_place()
	if _held or offset.length()<0.35:
		return
	# Beim Verschmelzen dürfen sich die Teile nicht bewegen.
	var again := _moving>=100.0 or not is_physics_processing()
	_unbake()
	for body in _parts:
		if body not in _severed:
			body.freeze = true
			body.global_position += offset
	_moving = 100.0
	if again:
		_bake()


func _physics_process(delta: float) -> void:
	if not managed or _held or _parts.is_empty():
		set_physics_process(false)
		return
	_moving += delta
	var body := _parts[0]
	var speed := -body.linear_velocity.y
	if _fall>5.2 and speed<_fall*0.45:
		landed.emit(body.global_position,_fall)
		_fall = 0.0
	else:
		_fall = maxf(speed,_fall*0.965)
	if _moving<2.2 or _moving<16.0 and body.linear_velocity.length()>0.22:
		return
	set_physics_process(false)
	for part in _parts:
		if part not in _severed:
			part.freeze = true
	_bake()
	rested.emit(resting_place())


## Liegt still: alle Teile mit gleichem Material zu einem Mesh verschmelzen, dazu ein MultiMesh für die
## angesetzten Würfel. Statt fast 40 Draw Calls bleiben zwei; Augen und Mund gibt es nur aus der Nähe.
## Ein Teil je Bild, sonst gäbe es einen Ruckler. Wird die Leiche vorher aufgehoben, bricht es ab.
func _bake() -> void:
	if is_instance_valid(_baked):
		return
	_bake_run += 1
	var run := _bake_run
	var whole_body := Node3D.new()
	var done: Array[GeometryInstance3D] = []
	var frame := global_transform.affine_inverse()
	var groups := {}
	var boxes: Array[MultiMeshInstance3D] = []
	for body in _parts:
		if body in _severed:
			continue
		for child in body.get_children():
			var single := child as MeshInstance3D
			var batch := child as MultiMeshInstance3D
			if single and single.material_override and single.mesh is ArrayMesh and single.mesh.get_surface_count()==1:
				if not groups.has(single.material_override):
					groups[single.material_override] = []
				groups[single.material_override].append(single)
			elif single:
				single.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				single.visibility_range_end = 14.0
			elif batch and not batch.material_override and batch.multimesh.use_colors and not batch.multimesh.use_custom_data \
				and (boxes.is_empty() or boxes[0].multimesh.mesh==batch.multimesh.mesh):
				boxes.append(batch)
	for material in groups:
		var tool := SurfaceTool.new()
		for part: MeshInstance3D in groups[material]:
			if not is_instance_valid(part):
				whole_body.free()
				return
			tool.append_from(_keep_place(part.mesh,part.global_basis.get_scale()) if not _bloody.is_empty() and material is ShaderMaterial and material.shader==BODY else _with_index(part.mesh),0,frame*part.global_transform)
			done.append(part)
			await get_tree().process_frame
			if run!=_bake_run or _held:
				whole_body.free()
				return
		var whole := MeshInstance3D.new()
		whole.mesh = tool.commit()
		whole.material_override = material
		_show_baked(whole,whole_body)
	if not boxes.is_empty():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = boxes[0].multimesh.mesh
		for batch in boxes:
			multi.instance_count += batch.multimesh.instance_count
		var index := 0
		for batch in boxes:
			var pose := frame*batch.global_transform
			for i in batch.multimesh.instance_count:
				multi.set_instance_transform(index,pose*batch.multimesh.get_instance_transform(i))
				multi.set_instance_color(index,batch.multimesh.get_instance_color(i))
				index += 1
			done.append(batch)
		var cluster := MultiMeshInstance3D.new()
		cluster.multimesh = multi
		_show_baked(cluster,whole_body)
	_baked = whole_body
	add_child(_baked)
	_merged = done
	for part in _merged:
		part.hide()


func _show_baked(node: GeometryInstance3D, whole: Node3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 110.0
	whole.add_child(node)


func _unbake() -> void:
	_bake_run += 1
	if is_instance_valid(_baked):
		_baked.queue_free()
	_baked = null
	for part in _merged:
		if is_instance_valid(part):
			part.show()
	_merged.clear()


func _settle() -> void:
	await get_tree().create_timer(4.0).timeout
	if has_meta("alive"):
		return
	if managed:
		await get_tree().create_timer(SEVERED_LIFE-4.0).timeout
		for body in _severed:
			body.queue_free()
			_parts.erase(body)
		_severed.clear()
		return
	for body in _parts:
		if body not in _severed:
			body.freeze = true
	await get_tree().create_timer(SEVERED_LIFE-4.0).timeout
	for body in _severed:
		body.queue_free()
		_parts.erase(body)
	_severed.clear()
	await get_tree().create_timer(86.0-SEVERED_LIFE+4.0).timeout
	queue_free()
