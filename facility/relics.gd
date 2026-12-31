extends RefCounted
## Anomalien: das, wofür man in die Anlage geht. Seltenheit wie in teams.gd (0 häufig … 3 legendär).
## Wurfstücke fliegen in county_ordnance.gd (ANOMAL), die beiden Waffen stehen als Sammlerstücke in weapon_catalog.gd.

const Props := preload("res://prop_mesh.gd")
const ALL := [
	{"id":&"relic_dose","tier":0},{"id":&"relic_wuerfel","tier":0},{"id":&"relic_uhr","tier":0},
	{"id":&"frostglocke","tier":1},{"id":&"relic_auge","tier":1},{"id":&"relic_kiefer","tier":1},
	{"id":&"flummi","tier":2},{"id":&"relic_buch","tier":2},{"id":&"lament","tier":2},
	{"id":&"schlund","tier":3},{"id":&"last_word","tier":3},{"id":&"relic_herz","tier":3},
]


static func has(id: StringName) -> bool:
	return str(id).begins_with("relic_") or str(id).begins_with("card_") or id in [&"flummi",&"schlund",&"frostglocke"]


static func _glow(color: String, power := 2.0) -> StandardMaterial3D:
	return preload("res://facility/build.gd").light(color,power)


static func model(root: Node3D, id: StringName) -> void:
	var brass := Props.material("#a9843f",0.6,0.35)
	var dark := Props.material("#1b1a1c",0.2,0.5)
	match id:
		&"card_2",&"card_3",&"card_4",&"card_5":
			var tint: String = {&"card_2":"#3aa0ff",&"card_3":"#ffd23a",&"card_4":"#ff7a2a",&"card_5":"#d02aff"}[id]
			Props.box(root,Vector3(0.115,0.008,0.074),Vector3.ZERO,Props.material("#e8e8e2"))
			Props.box(root,Vector3(0.116,0.009,0.020),Vector3(0,0,-0.024),_glow(tint,0.9))
			Props.box(root,Vector3(0.026,0.010,0.030),Vector3(-0.036,0,0.012),dark)
			for i in int(str(id).right(1)):
				Props.box(root,Vector3(0.006,0.010,0.012),Vector3(-0.004+i*0.011,0,0.018),Props.material(tint))
		&"relic_dose":
			Props.cylinder(root,0.038,0.105,Vector3.ZERO,Props.material("#a8adb0",0.7,0.3))
			Props.cylinder(root,0.0385,0.06,Vector3.ZERO,Props.material("#7a1a1a"))
			Props.cylinder(root,0.034,0.004,Vector3.UP*0.054,Props.material("#000000"))
		&"relic_wuerfel":
			Props.box(root,Vector3.ONE*0.07,Vector3.ZERO,Props.material("#e6dfcc"))
			for face in 6:
				var turn: Basis = [Basis.IDENTITY,Basis(Vector3.RIGHT,PI*0.5),Basis(Vector3.RIGHT,PI),Basis(Vector3.RIGHT,-PI*0.5),Basis(Vector3.FORWARD,PI*0.5),Basis(Vector3.FORWARD,-PI*0.5)][face]
				for i in 6:
					var pip := Props.ellipsoid(root,Vector3(0.006,0.003,0.006),turn*Vector3(-0.018+0.036*(i%2),0.035,-0.020+0.020*(i/2)),Props.material("#7a0a0a"))
					pip.basis = turn*pip.basis
		&"relic_uhr":
			var face := Props.cylinder(root,0.045,0.016,Vector3.ZERO,brass)
			face.rotation.x = PI*0.5
			var dial := Props.cylinder(root,0.038,0.018,Vector3.ZERO,Props.material("#efe8d4"))
			dial.rotation.x = PI*0.5
			Props.cylinder(root,0.007,0.02,Vector3.UP*0.052,brass)
		&"relic_auge":
			Props.cylinder(root,0.045,0.12,Vector3.ZERO,Props.material("#7fa08f",0.1,0.1))
			Props.cylinder(root,0.047,0.014,Vector3.UP*0.064,dark)
			Props.ellipsoid(root,Vector3.ONE*0.030,Vector3(0,0,-0.026),Props.material("#f0ece0",0.0,0.1))
			Props.ellipsoid(root,Vector3(0.014,0.014,0.006),Vector3(0,0,-0.054),_glow("#d02020",1.4))
		&"relic_kiefer":
			for y in [-1.0,1.0]:
				for i in 9:
					var turn: float = -1.2+i*0.3
					Props.box(root,Vector3(0.012,0.022,0.010),Vector3(sin(turn)*0.045,y*0.014,-cos(turn)*0.045),Props.material("#d8cfae"))
				Props.box(root,Vector3(0.10,0.014,0.05),Vector3(0,y*0.030,-0.012),Props.material("#8a3a34",0.0,0.3))
		&"relic_buch":
			Props.box(root,Vector3(0.17,0.045,0.23),Vector3.ZERO,Props.material("#2a1216"))
			Props.box(root,Vector3(0.160,0.034,0.222),Vector3(0.008,0,0),Props.material("#cdbf9c"))
			Props.box(root,Vector3(0.05,0.048,0.05),Vector3(0.06,0,0),brass)
			Props.ellipsoid(root,Vector3(0.03,0.006,0.018),Vector3(-0.02,0.024,0),_glow("#e8c040",1.2))
		&"relic_herz":
			Props.ellipsoid(root,Vector3(0.055,0.065,0.045),Vector3.ZERO,Props.material("#5a0a10",0.1,0.2))
			Props.ellipsoid(root,Vector3(0.040,0.040,0.036),Vector3(0.025,0.030,0),_glow("#c01020",1.0))
			for i in 3:
				Props.cylinder(root,0.010,0.06,Vector3(-0.02+i*0.02,0.075,0),brass)
		&"flummi":
			Props.ellipsoid(root,Vector3.ONE*0.040,Vector3.ZERO,_glow("#ff2f6a",1.6))
			for i in 3:
				var ring := Props.cylinder(root,0.0412,0.007,Vector3.ZERO,_glow(["#ffe14a","#4affc8","#7a4aff"][i],1.6))
				ring.rotation = Vector3(i*1.05,0,i*0.7)
		&"schlund":
			Props.ellipsoid(root,Vector3.ONE*0.052,Vector3.ZERO,Props.material("#000000",0.0,1.0))
			for i in 3:
				var hoop := Props.cylinder(root,0.064,0.006,Vector3.ZERO,brass)
				hoop.rotation = Vector3(i*1.05,0,i*1.4)
		&"frostglocke":
			Props.taper(root,0.022,0.048,0.085,1.0,Vector3.ZERO,_glow("#a8e4ff",0.9))
			Props.cylinder(root,0.010,0.04,Vector3.UP*0.06,Props.material("#d8f0ff",0.3,0.2))
