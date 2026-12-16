extends RefCounted

static func sample(keys: Array,at: float) -> float:
	if keys.is_empty():
		return 0.0
	for i in range(1,keys.size()):
		if at<=keys[i][0]:
			var left: Array = keys[i-1]
			var right: Array = keys[i]
			return lerpf(left[1],right[1],smoothstep(float(left[0]),float(right[0]),at))
	return keys.back()[1]


static func expression(figure: Node3D,aim: Vector3,look: float,lean: float,blink: float,mood: StringName = &"") -> void:
	if not is_instance_valid(figure) or not is_instance_valid(figure._head):
		return
	var local := figure.to_local(aim)
	var yaw: float = figure._head.rotation.y
	# Nur drehen, wenn das Ziel nicht im eigenen Kopf liegt; sanft nachführen statt springen.
	if Vector2(local.x,local.z).length()>0.6:
		yaw = clampf(atan2(-local.x,-local.z),-0.64,0.64)*look
	var blend := 0.35
	figure._head.rotation.y = lerp_angle(figure._head.rotation.y,yaw,blend)
	figure._head.rotation.x = lerpf(figure._head.rotation.x,lean,blend)
	# Mimik über das Gesicht der Crew-Figur (crew_face.gd).
	if not mood.is_empty() and "expression" in figure:
		figure.expression = mood
	var face: Node = figure.get("face")
	if blink>0.5 and is_instance_valid(face) and face.has_method("blink_now"):
		face.blink_now()


static func hands(figure: Node3D,right: Vector3,left: Vector3,amount: float) -> void:
	if not is_instance_valid(figure) or figure._arms.size()<2:
		return
	figure._reach_hand(1,figure._torso.to_local(right),amount)
	figure._reach_hand(0,figure._torso.to_local(left),amount)
