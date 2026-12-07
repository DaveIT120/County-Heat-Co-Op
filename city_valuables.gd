extends RefCounted

const Props := preload("res://prop_mesh.gd")
const MELEE := [&"knife", &"brass_knuckles"]
# Display name, stack, trunk footprint, rarity, description.
const ITEMS := {
	&"safe_key":["Safe key",1,Vector2i.ONE,2,"Opens keyed safes around the county."],
	&"cash_bundle":["Gestohlenes Geld",1,Vector2i.ONE,2,"Ein Bündel Banknoten für den Schwarzmarkt."],
	&"gold_watch":["Gold watch",1,Vector2i.ONE,3,"A collectible gold wristwatch."],
	&"lockpick":["Lockpick",8,Vector2i.ONE,2,"A small lockpick."],
	&"knife":["Knife",1,Vector2i.ONE,2,"A melee weapon for slot 4."],
	&"brass_knuckles":["Brass knuckles",1,Vector2i.ONE,2,"A melee weapon for slot 4."],
	&"painting":["Framed painting",1,Vector2i(3,2),3,"Carry with both hands or store in a trunk."],
	&"briefcase":["Cash briefcase",1,Vector2i(2,2),3,"A heavy case of cash. Requires both hands."],
	&"antique_clock":["Mantel clock",1,Vector2i(2,2),3,"A heavy collectible clock. Requires both hands."]
}

static func bulky(id: StringName) -> bool:
	return id in [&"painting",&"briefcase",&"antique_clock"]

static func model(root: Node3D,id: StringName) -> void:
	var brass := Props.material("#cfa65b",0.55)
	var dark := Props.material("#392e2b")
	match id:
		&"lockpick":
			Props.box(root,Vector3(0.125,0.015,0.017),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.08,0.006,0.008),Vector3.RIGHT*0.095,dark)
		&"knife":
			Props.box(root,Vector3(0.038,0.035,0.115),Vector3.ZERO,dark)
			Props.box(root,Vector3(0.027,0.011,0.145),Vector3.FORWARD*0.12,Props.material("#9da9ad",0.7))
		&"brass_knuckles":
			Props.box(root,Vector3(0.117,0.025,0.038),Vector3.ZERO,brass)
			for i in 4:
				Props.box(root,Vector3(0.016,0.027,0.045),Vector3(-0.049+i*0.032,0,-0.025),brass)
		&"painting":
			Props.box(root,Vector3(0.86,0.58,0.055),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.79,0.51,0.065),Vector3.ZERO,Props.material("#82abb2"))
			Props.box(root,Vector3(0.79,0.18,0.07),Vector3.DOWN*0.16,Props.material("#456c63"))
			Props.ellipsoid(root,Vector3(0.076,0.076,0.009),Vector3(0.19,0.12,0.036),Props.material("#f2ce90"))
		&"briefcase":
			Props.box(root,Vector3(0.62,0.32,0.19),Vector3.ZERO,dark)
			Props.box(root,Vector3(0.22,0.035,0.06),Vector3.UP*0.22,brass)
			for side in [-1,1]:
				Props.box(root,Vector3(0.035,0.085,0.06),Vector3(side*0.095,0.18,0),brass)
				Props.box(root,Vector3(0.04,0.31,0.20),Vector3.RIGHT*side*0.2,brass)
		&"antique_clock":
			Props.box(root,Vector3(0.52,0.42,0.22),Vector3.ZERO,dark)
			Props.ellipsoid(root,Vector3(0.16,0.16,0.025),Vector3.BACK*0.11,brass)
			Props.box(root,Vector3(0.02,0.11,0.02),Vector3(0,0.047,0.14),dark)
			Props.box(root,Vector3(0.09,0.018,0.02),Vector3(0.04,0,0.14),dark)
		&"cash_bundle":
			Props.box(root,Vector3(0.16,0.07,0.085),Vector3.ZERO,Props.material("#7d9d75"))
			Props.box(root,Vector3(0.045,0.074,0.089),Vector3.ZERO,Props.material("#ded3b6"))
		&"safe_key":
			Props.box(root,Vector3(0.11,0.018,0.02),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.032,0.018,0.05),Vector3.RIGHT*0.05,brass)
			Props.cylinder(root,0.03,0.019,Vector3.LEFT*0.06,brass)
		&"gold_watch":
			Props.box(root,Vector3(0.055,0.024,0.15),Vector3.ZERO,dark)
			Props.cylinder(root,0.043,0.04,Vector3.UP*0.01,brass)
