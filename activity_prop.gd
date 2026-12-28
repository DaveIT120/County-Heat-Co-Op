extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Items := preload("res://item_models.gd")


static func build(root: Node3D, item: StringName) -> void:
	if String(item).begins_with("lounge_"):
		const Drinks := preload("res://casino_drinks.gd")
		var index := int(String(item).get_slice("_",1))
		var remaining := int(String(item).get_slice("_",2))
		if index>=0 and index<Drinks.MENU.size():
			root.set_meta("drink",index)
			Drinks.build(root,index,clampi(remaining,1,Drinks.MENU[index].sips))
		return
	match item:
		&"blunt",&"vip_cigar":
			_build_smoking_props(root,item==&"vip_cigar")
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
		&"beer_bottle":
			Props.box(root,Vector3(0.066,0.17,0.066),Vector3(0,-0.02,0),Props.material("#5b3a1c",0.1,0.25))
			Props.box(root,Vector3(0.030,0.10,0.030),Vector3(0,0.11,0),Props.material("#5b3a1c",0.1,0.25))
			Props.box(root,Vector3(0.070,0.06,0.070),Vector3(0,-0.02,0),Props.material("#e2d3a0"))
		&"spray_can":
			Props.box(root,Vector3(0.062,0.17,0.062),Vector3.ZERO,Props.material("#d9566b",0.3,0.4))
			Props.box(root,Vector3(0.040,0.035,0.040),Vector3(0,0.10,0),Props.material("#e8e4d8"))
		&"coffee_cup":
			Props.box(root,Vector3(0.075,0.11,0.075),Vector3.ZERO,Props.material("#e8e2d2"))
			Props.box(root,Vector3(0.082,0.02,0.082),Vector3(0,0.06,0),Props.material("#3a2a20"))
		&"park_book":
			Props.box(root,Vector3(0.18,0.23,0.032),Vector3.ZERO,Props.material("#8c5154"))
			Props.box(root,Vector3(0.16,0.20,0.036),Vector3(0.01,0,0),Props.material("#e6d9bb"))
		_ when preload("res://outfit_catalog.gd").item(item).get("slot")==&"mask":
			# Die Maske, die man wirklich trägt, um die Mitte zwischen den Händen.
			Items.build(Props.pivot(root,Vector3(0,-0.06,0.03)),item,true)
		_:
			# Gläser aus dem optionalen Bar-Figurenpaket (fehlt der Ordner, gibt es sie einfach nicht).
			if String(item).begins_with("bar_drink_"):
				if ResourceLoader.exists("res://bar_cast/bar_drinks.gd"):
					load("res://bar_cast/bar_drinks.gd").build_glass(root,item)
					root.scale *= 1.45
				return
			Items.build(root,item,true)


static func _build_smoking_props(root: Node3D, cigar: bool) -> void:
	var roll := Props.pivot(root,Vector3.ZERO)
	roll.name = "Roll"
	if cigar:
		Props.cylinder(roll,0.015,0.14,Vector3.ZERO,Props.material("#713822")).rotation.x = PI/2
		Props.cylinder(roll,0.016,0.021,Vector3.BACK*0.036,Props.material("#f7bc4c",0.6)).rotation.x = PI/2
		Props.cylinder(roll,0.015,0.012,Vector3.FORWARD*0.065,Props.material("#8c8580")).rotation.x = PI/2
	else:
		preload("res://city_valuables.gd").model(roll,&"blunt")
	var ember := Props.material("#fc791d")
	ember.emission_enabled = true
	ember.emission = ember.albedo_color
	var radius := 0.014 if cigar else 0.010
	Props.ellipsoid(roll,Vector3(radius,radius,0.007),Vector3.FORWARD*(0.071 if cigar else 0.066),ember).name = "Ember"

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
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.82,0.84,0.85,0.45),Color(0.77,0.80,0.82,0.19),Color(0.77,0.80,0.82,0.0)])
	gradient.offsets = PackedFloat32Array([0.0,0.38,1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1.0,0.5)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for i in 6:
		var mist := StandardMaterial3D.new()
		mist.albedo_texture = texture
		mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var puff := Props.piece(haze,quad,Vector3.ZERO,mist)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func pose_smoking(root: Node3D, basis: Basis, roll_at: Vector3, lighter_at: Vector3, phase: float, idle: bool, exhale_at := Vector3.INF) -> void:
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
		smoke.global_transform = Transform3D(basis,exhale_at if exhale_at.is_finite() else roll_at)
		for index in smoke.get_child_count():
			var puff := smoke.get_child(index) as MeshInstance3D
			var age := (exhale-index*0.071)/0.64
			puff.visible = age>0.0 and age<1.0
			if not puff.visible:
				continue
			puff.position = Vector3(sin(age*3.4+index*1.72)*age*0.10,age*age*0.24,-0.035-age*0.44)
			var radius := lerpf(0.048,0.22,age)
			puff.scale = Vector3(radius,radius*0.77,1.0)
			var tint := puff.material_override as StandardMaterial3D
			tint.albedo_color.a = 0.72*sin(age*PI)
