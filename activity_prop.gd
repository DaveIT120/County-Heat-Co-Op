extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Items := preload("res://item_models.gd")


static func build(root: Node3D, item: StringName) -> void:
	match item:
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
