extends StaticBody3D

const Props := preload("res://prop_mesh.gd")
const Valuables := preload("res://city_valuables.gd")
const Property := preload("res://property_profile.gd")
var kind: String
var action: StringName
var door: Node3D
var reward: StringName
var opened := false
var doorway_width := 0.0
var _swing: StaticBody3D
var second_leaf: Node3D
var _door_motion: Tween
var _loose_target: Area3D
var _loot_marker: MeshInstance3D

func build_door(width: float, height: float, season := 0) -> void:
	kind = "door"
	doorway_width = width
	var cell := Vector3i((global_position*10).round())
	action = StringName("interior_door_%d_%d_%d_%d" % [cell.x,cell.y,cell.z,season])
	add_to_group(action)
	add_to_group("room_door")
	set_meta("door_height",height)
	door = Props.pivot(self, Vector3(-width/2, 0, 0))
	_swing = StaticBody3D.new()
	_swing.set_meta("interaction", action)
	door.add_child(_swing)
	Props.solid_box(_swing, Vector3(width, height, 0.095), Vector3(width/2,height/2,0))
	Props.box(door, Vector3(width, height, 0.095), Vector3(width/2,height/2,0), Props.material("#855d48"))
	for side in [-1,1]:
		var handle := Props.box(door, Vector3(0.13,0.055,0.09), Vector3(width-0.18,1.00,side*0.08), Props.material("#c8ad74"))
		handle.visibility_range_end = 48.0
		handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var state = get_tree().get_first_node_in_group("city_loot_state")
	if state and state.states.has(action):
		apply(state.states[action])


func build_vent(width: float, height: float, epoch: int) -> void:
	kind = "vent"
	var cell := Vector3i((global_position*10).round())
	action = StringName("interior_vent_%d_%d_%d_%d" % [cell.x,cell.y,cell.z,epoch])
	set_meta("interaction",action)
	add_to_group(action)
	var metal := Props.material("#414d52")
	Props.solid_box(self,Vector3(width,height,0.12),Vector3.UP*height/2)
	Props.box(self,Vector3(width,height,0.08),Vector3.UP*height/2,metal)
	for slot in 7:
		Props.box(self,Vector3(width*0.78,0.025,0.093),Vector3.UP*height*(slot+1)/8,Props.material("#9daead"))
	var state = get_tree().get_first_node_in_group("city_loot_state")
	if state and state.states.has(action):
		apply(state.states[action])
func build(type: String, seed_value: int, property_kind := "house", fixed_reward := &"") -> void:
	kind = type
	var cell := Vector3i((global_position*10).round())
	action = StringName("interior_%s_%d_%d_%d_%d" % [kind,cell.x,cell.y,cell.z,get_parent().get_meta("layout_epoch",0)])
	set_meta("interaction",action)
	add_to_group(action)
	var timber := Props.material("#866249")
	var steel := Props.material("#566165",0.45)
	reward = fixed_reward if fixed_reward!=&"" else Property.reward(kind,seed_value,property_kind)
	match kind:
		"loose":
			Valuables.model(self,reward)
			var reach := Vector3(0.38,0.23,0.28) if Valuables.ITEMS.has(reward) and Valuables.ITEMS[reward][2].x>1 else Vector3(0.23,0.16,0.20)
			if Valuables.DRINK_CASES.has(reward):
				reach = Vector3(0.68,0.50,0.46)
			_loose_target = Props.area(self,reach,Vector3.ZERO,action)
		"painting":
			Valuables.model(self,reward)
			var frame := Vector3(0.44,0.30,0.045) if reward==&"small_painting" else Vector3(0.88,0.60,0.085)
			Props.solid_box(self,frame,Vector3.ZERO)
		"vase":
			var glaze := Props.material("#5e919c",0.22,0.22)
			Props.ellipsoid(self,Vector3(0.24,0.36,0.24),Vector3.UP*0.34,glaze)
			Props.taper(self,0.15,0.095,0.19,1,Vector3.UP*0.68,glaze)
			Props.solid_box(self,Vector3(0.44,0.75,0.44),Vector3.UP*0.37)
		"closet","safe","cabinet","drawer":
			var safe := kind == "safe"
			var mat := steel if safe else timber
			var h := 1.95 if kind=="closet" else 1.0
			for side in [-1,1]:
				_container_panel(Vector3(0.075,h,0.7),Vector3(side*0.50,h/2,0),mat)
			for y in [0.05,h-0.05,h*0.48]:
				_container_panel(Vector3(1,0.085,0.7),Vector3(0,y,0),mat)
			_container_panel(Vector3(1,h,0.06),Vector3(0,h/2,-0.33),mat)
			door = Props.pivot(self,Vector3(-0.5,0,0.37))
			_swing = StaticBody3D.new()
			_swing.set_meta("interaction",action)
			door.add_child(_swing)
			Props.box(_swing,Vector3(1,h,0.08),Vector3(0.5,h/2,0),mat)
			Props.solid_box(_swing,Vector3(1,h,0.08),Vector3(0.5,h/2,0))
			Props.box(door,Vector3(0.09,0.18,0.09),Vector3(0.83,h*0.52,0.075),Props.material("#ccae72"))
			set_meta("loot_shelf",h*.48+.10)
			if kind=="closet":
				# Unten ist Platz für eine Leiche (county_body_storage.gd).
				add_to_group("body_container")
			show_unsearched_loot(h+.22)
	var state = get_tree().get_first_node_in_group("city_loot_state")
	if state and state.states.has(action):
		apply(state.states[action])


func _container_panel(size: Vector3, at: Vector3, material: Material) -> void:
	Props.box(self,size,at,material)
	Props.solid_box(self,size,at)


func show_unsearched_loot(height: float) -> void:
	var found := preload("res://weapon_catalog.gd").item(reward)
	if found.is_empty():
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = .047
	mesh.bottom_radius = .025
	mesh.height = .42
	var material := StandardMaterial3D.new()
	var tint := preload("res://weapon_catalog.gd").rarity_color(int(found.rarity))
	material.albedo_color = Color(tint,.57)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_loot_marker = Props.piece(self,mesh,Vector3(0,height,0.29),material)
	_loot_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loot_marker.visibility_range_end = 24.0

func apply(value: int) -> void:
	opened = value == 1
	if _loot_marker:
		_loot_marker.visible = value==0
	if second_leaf:
		if _door_motion:
			_door_motion.kill()
		_door_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var angle := 1.53 if opened else 0.0
		_door_motion.tween_property(door,"rotation:y",angle,0.65)
		_door_motion.tween_property(second_leaf,"rotation:y",-angle,0.65)
	elif kind=="deposit_locker" and has_meta("drawer"):
		door.position.z = 0.22 if opened else 0.0
	elif door:
		door.rotation.y = -1.65 if opened else 0.0
	else:
		visible = not opened
		collision_layer = 0 if opened else 1
		if _loose_target:
			_loose_target.set_deferred("collision_layer",0 if opened else 2)

func prompt() -> String:
	if kind=="deposit_locker":
		return "Schließfach %02d · %s" % [get_meta("number"),"leer" if opened else "Schloss knacken"]
	var security = get_tree().get_first_node_in_group("county_security")
	if security and security.is_locked(self):
		return "Schloss öffnen"
	match kind:
		"vault": return "Tresor offen" if opened else "Tresorcode eingeben"
		"vent": return "Lüftungsgitter abschrauben"
		"door": return "Tür schließen" if opened else "Tür öffnen"
		"painting": return "Bild abhängen"
		"loose": return "%s nehmen" % preload("res://weapon_catalog.gd").item(reward).name
		"vase": return "Vase zerschlagen"
		"safe": return "Tresor schließen" if opened else "Tresor öffnen"
		"drawer": return "Schublade schließen" if opened else "Schublade öffnen"
		"cabinet": return "Fach schließen" if opened else "Fach öffnen"
	return "Schrank schließen" if opened else "Schrank öffnen"
