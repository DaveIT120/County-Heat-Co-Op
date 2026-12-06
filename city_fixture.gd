extends StaticBody3D

const Props := preload("res://prop_mesh.gd")
const Valuables := preload("res://city_valuables.gd")
var kind: String
var action: StringName
var door: Node3D
var reward: StringName
var opened := false

func build(type: String, seed_value: int) -> void:
	kind = type
	var cell := Vector3i((global_position*10).round())
	action = StringName("interior_%s_%d_%d_%d" % [kind,cell.x,cell.y,cell.z])
	set_meta("interaction",action)
	add_to_group(action)
	var timber := Props.material("#866249")
	var steel := Props.material("#566165",0.45)
	match kind:
		"painting":
			reward = &"painting"
			Valuables.model(self,reward)
			Props.solid_box(self,Vector3(0.88,0.60,0.085),Vector3.ZERO)
		"vase":
			reward = &"gold_watch" if seed_value%2 else &"cash_bundle"
			var glaze := Props.material("#5e919c",0.22,0.22)
			Props.ellipsoid(self,Vector3(0.24,0.36,0.24),Vector3.UP*0.34,glaze)
			Props.taper(self,0.15,0.095,0.19,1,Vector3.UP*0.68,glaze)
			Props.solid_box(self,Vector3(0.44,0.75,0.44),Vector3.UP*0.37)
		"closet","safe":
			var safe := kind == "safe"
			reward = (&"briefcase" if seed_value%2 else &"antique_clock") if safe else &"safe_key"
			var mat := steel if safe else timber
			var h := 1.0 if safe else 1.95
			for side in [-1,1]:
				Props.box(self,Vector3(0.075,h,0.7),Vector3(side*0.50,h/2,0),mat)
			for y in [0.05,h-0.05,h*0.48]:
				Props.box(self,Vector3(1,0.085,0.7),Vector3(0,y,0),mat)
			Props.box(self,Vector3(1,h,0.06),Vector3(0,h/2,-0.33),mat)
			door = Props.pivot(self,Vector3(-0.5,0,0.37))
			Props.box(door,Vector3(1,h,0.08),Vector3(0.5,h/2,0),mat)
			Props.box(door,Vector3(0.09,0.18,0.09),Vector3(0.83,h*0.52,0.075),Props.material("#ccae72"))
			Props.solid_box(self,Vector3(1.05,h,0.73),Vector3.UP*h/2)
	var state = get_tree().get_first_node_in_group("city_loot_state")
	if state and state.states.has(action):
		apply(state.states[action])

func apply(value: int) -> void:
	opened = value == 1
	if door:
		door.rotation.y = -1.65 if opened else 0.0
	else:
		visible = not opened
		collision_layer = 0 if opened else 1

func prompt() -> String:
	match kind:
		"painting": return "Unhook painting"
		"vase": return "Break vase"
		"safe": return "Close safe" if opened else "Open safe"
	return "Close closet" if opened else "Search closet"
