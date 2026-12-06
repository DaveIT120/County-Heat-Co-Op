extends Node3D

const Props := preload("res://prop_mesh.gd")
const SHIRTS := ["#667a71","#9b5b51","#637d99","#a4895e","#545968","#986f93"]
var body: Node3D
var limbs: Array[Node3D] = []
var nameplate: Label3D
var stride := 0.0
var profile: Dictionary


func build(identity: Dictionary, police := false) -> void:
	profile = identity
	body = Props.pivot(self,Vector3.ZERO)
	var skin := Props.material("#ca8d64" if int(identity.seed)%3 else "#89583c")
	var fabric := Props.material("#364777" if police else SHIRTS[int(identity.seed)%SHIRTS.size()])
	var jeans := Props.material("#333f53")
	var hair := Props.material("#40382f")
	Props.box(body,Vector3(0.43,0.55,0.26),Vector3.UP*1.14,fabric)
	Props.box(body,Vector3(0.26,0.27,0.24),Vector3.UP*1.55,skin)
	Props.box(body,Vector3(0.272,0.10,0.249),Vector3.UP*1.70,hair)
	for side in [-1,1]:
		var leg := Props.pivot(body,Vector3(side*0.107,0.90,0))
		Props.box(leg,Vector3(0.19,0.75,0.20),Vector3.DOWN*0.38,jeans)
		Props.box(leg,Vector3(0.20,0.12,0.29),Vector3(0,-0.79,-0.045),hair)
		limbs.append(leg)
		var arm := Props.pivot(body,Vector3(side*0.275,1.34,0))
		Props.box(arm,Vector3(0.135,0.25,0.16),Vector3.DOWN*0.11,fabric)
		Props.box(arm,Vector3(0.115,0.32,0.14),Vector3.DOWN*0.36,skin)
		limbs.append(arm)
		Props.box(body,Vector3(0.046,0.033,0.01),Vector3(side*0.055,1.58,-0.124),hair)
	nameplate = Label3D.new()
	nameplate.position.y = 1.99
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.font_size = 27
	nameplate.pixel_size = 0.004
	nameplate.visibility_range_end = 9.0
	nameplate.outline_size = 5
	add_child(nameplate)


func pose(delta: float, movement: Vector3, activity: String, resting: bool) -> void:
	var walking := movement.length_squared() > 0.00005
	if walking:
		var heading := atan2(-movement.x,-movement.z)
		rotation.y = lerp_angle(rotation.y,heading,1.0-exp(-10.0*delta))
		stride += delta*9.5
	for index in limbs.size():
		var sign_value := 1.0 if index in [0,3] else -1.0
		var step := sin(stride)*0.43*sign_value if walking else 0.0
		limbs[index].rotation.x = lerpf(limbs[index].rotation.x,step,1.0-exp(-14.0*delta))
	body.rotation.x = lerpf(body.rotation.x,-PI/2.0 if resting else 0.0,1.0-exp(-7.0*delta))
	body.position.y = 0.08 if resting else 0.0
	var caption := "%s\n%s · %s" % [profile.owner,profile.description,activity]
	if nameplate.text != caption:
		nameplate.text = caption
