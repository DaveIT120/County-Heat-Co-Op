extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Items := preload("res://item_models.gd")


static func build(root: Node3D, item: StringName) -> void:
	match item:
		&"blunt":
			_build_smoking_props(root)
		&"county_phone":
			var rim := Props.material("#3d5d65",0.56,0.34)
			var screen := Props.material("#151e26",0.16,0.19)
			Props.box(root,Vector3(0.101,0.202,0.018),Vector3.ZERO,rim)
			Props.box(root,Vector3(0.091,0.183,0.004),Vector3(0,0,0.01),screen)
			Props.box(root,Vector3(0.036,0.004,0.005),Vector3(0,-0.087,0.012),Props.material("#d9e8e8"))
			Props.ellipsoid(root,Vector3(0.017,0.017,0.008),Vector3(0.025,0.068,-0.012),screen)
		&"face_mask":
			var fabric := Props.material("#292d2f")
			Props.box(root,Vector3(0.25,0.12,0.035),Vector3.ZERO,fabric)
			for side in [-1,1]:
				Props.box(root,Vector3(0.13,0.02,0.025),Vector3(side*0.16,0.038,0),fabric)
		&"wire_cutters":
			var steel := Props.material("#b2b8be",0.7)
			var grip := Props.material("#bb5948")
			for side in [-1,1]:
				var handle := Props.box(root,Vector3(0.028,0.12,0.026),Vector3(side*0.022,-0.045,0),grip)
				handle.rotation.z = side*0.20
				var jaw := Props.box(root,Vector3(0.018,0.044,0.026),Vector3(side*0.012,0.028,0),steel)
				jaw.rotation.z = -side*0.48
		&"water_bottle":
			Props.cylinder(root,0.04,0.17,Vector3.ZERO,Props.material("#74b5cb"))
			Props.cylinder(root,0.023,0.035,Vector3.UP*0.10,Props.material("#344b5a"))
		&"park_book":
			Props.box(root,Vector3(0.18,0.23,0.032),Vector3.ZERO,Props.material("#8c5154"))
			Props.box(root,Vector3(0.16,0.20,0.036),Vector3(0.01,0,0),Props.material("#e6d9bb"))
		_:
			Items.build(root,item,true)


static func _build_smoking_props(root: Node3D) -> void:
	var roll := Props.pivot(root,Vector3.ZERO)
	roll.name = "Roll"
	preload("res://city_valuables.gd").model(roll,&"blunt")
	var ember := Props.material("#fc791d")
	ember.emission_enabled = true
	ember.emission = ember.albedo_color
	Props.ellipsoid(roll,Vector3(0.010,0.010,0.007),Vector3.FORWARD*0.066,ember).name = "Ember"

	var lighter := Props.pivot(root,Vector3.ZERO)
	lighter.name = "Lighter"
	var chrome := Props.material("#aab5bc",0.76,0.26)
	var black := Props.material("#39434a")
	Props.box(lighter,Vector3(0.063,0.060,0.023),Vector3.ZERO,chrome)
	var lid := Props.pivot(lighter,Vector3(-0.031,0.031,0))
	lid.name = "Lid"
	Props.box(lid,Vector3(0.063,0.025,0.023),Vector3(0.031,0.013,0),chrome)
	Props.box(lighter,Vector3(0.024,0.018,0.018),Vector3(0.012,0.036,0),black)
	Props.ellipsoid(lighter,Vector3(0.014,0.029,0.010),Vector3(0.012,0.068,0),ember).name = "Flame"

	var haze := Props.pivot(root,Vector3.ZERO)
	haze.name = "Smoke"
	var mist := Props.material("#b7c1c3")
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_color.a = 0.26
	for i in 3:
		Props.ellipsoid(haze,Vector3.ONE*(0.024+i*0.01),Vector3.ZERO,mist)


static func pose_smoking(root: Node3D, basis: Basis, roll_at: Vector3, lighter_at: Vector3, phase: float, idle: bool) -> void:
	var roll := root.get_node("Roll") as Node3D
	var lighter := root.get_node("Lighter") as Node3D
	var smoke := root.get_node("Smoke") as Node3D
	roll.global_transform = Transform3D(basis,roll_at)
	roll.get_node("Ember").visible = idle or phase>=0.48
	lighter.visible = not idle and phase>=0.20 and phase<0.73
	if lighter.visible:
		lighter.global_transform = Transform3D(basis,lighter_at)
		lighter.get_node("Lid").rotation.z = smoothstep(0.26,0.37,phase)*2.12
		lighter.get_node("Flame").visible = phase>=0.40 and phase<0.57
	var exhale := inverse_lerp(0.47 if idle else 0.67,0.76 if idle else 0.97,phase)
	smoke.visible = exhale>0.0 and exhale<1.0
	if smoke.visible:
		smoke.global_transform = Transform3D(basis,roll_at)
		for index in smoke.get_child_count():
			var puff := smoke.get_child(index) as Node3D
			var rise := exhale*(0.55+index*0.14)
			puff.position = Vector3(sin(rise*8.0+index)*0.07,rise*0.40,-0.17-rise*0.22)
