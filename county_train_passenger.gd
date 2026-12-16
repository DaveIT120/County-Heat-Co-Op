extends Node3D

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")

var _body: Node3D
var _prop: Node3D
var _time := 0.0
var _activity := 0


func setup(index: int, seat: Vector3) -> void:
	position = seat
	_activity = index%4
	_time = randf_range(0.0,7.0)
	_body = Crew.new()
	_body.npc_render = true
	add_child(_body)
	var looks := preload("res://county_profiles.gd").appearance(hash(["passenger", index, seat]))
	looks["detail_seed"] = absi(hash(["passenger_face", index, seat]))
	_body.build([Color("#50728a"),Color("#9a6851"),Color("#62775d"),Color("#806287")][index%4],false,"",looks)
	_prop = Node3D.new()
	add_child(_prop)
	match _activity:
		0:
			Props.cylinder(_prop,0.038,0.147,Vector3.UP*0.06,Props.material("#79b9cd"))
			Props.cylinder(_prop,0.025,0.028,Vector3.UP*0.148,Props.material("#e8f3ed"))
			Props.cylinder(_prop,0.039,0.041,Vector3.UP*0.06,Props.material("#e5e9d8"))
		1:
			Props.box(_prop,Vector3(0.113,0.024,0.044),Vector3.ZERO,Props.material("#a16f41"))
			Props.box(_prop,Vector3(0.069,0.026,0.047),Vector3(-0.027,0,0),Props.material("#d7a643"))
		3:
			Crew.build_phone_prop(_prop)
		2:
			Props.box(_prop,Vector3(0.22,0.025,0.17),Vector3.ZERO,Props.material("#4b6180"))
			Props.box(_prop,Vector3(0.205,0.03,0.152),Vector3.UP*0.012,Props.material("#ede3c9"))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var cycle := fposmod(_time,6.8+float(_activity)*0.75)
	var lift := smoothstep(0.9,1.68,cycle)*(1.0-smoothstep(2.46,3.35,cycle))
	_body.pose_train_passenger(delta,_activity,lift,_prop)
