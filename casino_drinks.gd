extends RefCounted

const Props := preload("res://prop_mesh.gd")
const MENU := [
	{"name":"Bier","price":8,"sips":5,"color":"#dd8b1d","glass":"mug","height":0.19,"radius":0.064,"stem":0.0,"duration":1.55,"tilt":0.94},
	{"name":"Piña Colada","price":23,"sips":4,"color":"#ffe6ac","glass":"hurricane","height":0.23,"radius":0.056,"stem":0.05,"duration":1.85,"tilt":0.12},
	{"name":"Mai Tai","price":26,"sips":4,"color":"#d75a24","glass":"tiki","height":0.16,"radius":0.063,"stem":0.0,"duration":1.38,"tilt":0.29},
	{"name":"Caipirinha","price":19,"sips":3,"color":"#cfdf79","glass":"rocks","height":0.122,"radius":0.061,"stem":0.0,"duration":1.18,"tilt":0.72},
	{"name":"Sex on the Beach","price":24,"sips":4,"color":"#ff933c","glass":"highball","height":0.207,"radius":0.043,"stem":0.0,"duration":1.64,"tilt":0.18},
	{"name":"Champagner","price":450,"sips":4,"color":"#f6d681","glass":"flute","height":0.257,"radius":0.032,"stem":0.106,"duration":2.05,"tilt":0.66},
	{"name":"Rotwein","price":38,"sips":4,"color":"#841935","glass":"wine","height":0.213,"radius":0.054,"stem":0.091,"duration":1.92,"tilt":0.78},
	{"name":"Dirty Martini","price":32,"sips":3,"color":"#c3d6c3","glass":"martini","height":0.172,"radius":0.078,"stem":0.095,"duration":1.72,"tilt":0.53},
	{"name":"Tequila","price":16,"sips":1,"color":"#f7bd55","glass":"shot","height":0.079,"radius":0.031,"stem":0.0,"duration":0.97,"tilt":1.58}
]


static func build(root: Node3D, index: int, remaining: int) -> void:
	var d: Dictionary = MENU[index]
	var h: float = d.height
	var r: float = d.radius
	var stem: float = d.stem
	var crystal := Props.material("#d2ebf5",0.15,0.12)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal.albedo_color.a = 0.26
	var rim := Props.material("#efdfbf",0.55,0.24)
	var base := r*0.86
	if stem>0:
		Props.cylinder(root,0.044,0.006,Vector3.UP*0.003,rim)
		Props.cylinder(root,0.006,stem,Vector3.UP*stem/2,rim)
		base = 0.007 if d.glass=="martini" else r*0.58
	var depth := h-stem
	var fill: float = float(remaining)/d.sips
	var liquid := (depth-0.015)*fill
	Props.taper(root,r,base,depth,1,Vector3.UP*(stem+depth/2),crystal)
	Props.cylinder(root,base,0.008,Vector3.UP*(stem+0.004),rim)
	var top := lerpf(base,r,fill)
	Props.taper(root,top*0.94,base*0.94,liquid,1,Vector3.UP*(stem+0.009+liquid/2),Props.material(d.color))
	var level := stem+0.009+liquid
	var lime := Props.material("#87bb42")
	match d.glass:
		"mug":
			Props.cylinder(root,top,0.022,Vector3.UP*level,Props.material("#fff5d5"))
			for y in [0.048,0.15]:
				Props.box(root,Vector3(0.055,0.016,0.021),Vector3(r+0.018,y,0),rim)
			Props.box(root,Vector3(0.016,0.112,0.021),Vector3(r+0.043,0.098,0),rim)
		"hurricane","tiki","highball":
			var straw := Props.cylinder(root,0.004,h*0.78,Vector3(-r*0.36,h*0.92,0),Props.material("#df4663"))
			straw.rotation.z = 0.21
			root.set_meta("straw_tip",straw.transform * (Vector3.UP * h * 0.39))
			if d.glass=="hurricane":
				Props.ellipsoid(root,Vector3(top,0.019,top),Vector3.UP*level,Props.material("#fff8de"))
				Props.taper(root,0.004,0.061,0.035,1,Vector3(r,h+0.048,0),Props.material("#ea5364"))
				Props.cylinder(root,0.003,0.09,Vector3(r,h,0),rim)
			elif d.glass=="tiki":
				for side in [-1,1]:
					Props.ellipsoid(root,Vector3(0.014,0.035,0.006),Vector3(side*0.014,h,0),lime).rotation.z = -side*0.55
				Props.ellipsoid(root,Vector3.ONE*0.018,Vector3(r,h,0),Props.material("#a41628"))
			else:
				Props.cylinder(root,base*0.97,liquid*0.32,Vector3.UP*(0.01+liquid*0.16),Props.material("#be2545"))
				Props.cylinder(root,0.037,0.009,Vector3(r,h,0),Props.material("#ffb332")).rotation.x = PI/2
		"rocks":
			for i in 3:
				Props.box(root,Vector3.ONE*0.031,Vector3(0.028*cos(i*2),level,0.028*sin(i*2)),Props.material("#e1edcc")).rotation.y = i
			Props.cylinder(root,0.032,0.012,Vector3(r,h,0),lime).rotation.x = PI/2
		"martini":
			Props.cylinder(root,0.002,0.17,Vector3(0,h,0),rim).rotation.z = 1.24
			Props.ellipsoid(root,Vector3.ONE*0.014,Vector3(0.026,h-0.009,0),lime)
		"wine":
			Props.ellipsoid(root,Vector3(r*1.1,depth*0.46,r*1.1),Vector3.UP*(stem+depth*0.46),crystal)
		"flute":
			for i in 7:
				Props.ellipsoid(root,Vector3.ONE*0.003,Vector3(0.012*sin(i*3),stem+0.01+liquid*i/7,0.01*cos(i)),rim)


static func sip(index: int, phase: float) -> Vector3:
	var d: Dictionary = MENU[index]
	var lift := smoothstep(0.0,0.36,phase)*(1.0-smoothstep(0.69,1.0,phase))
	var tilt := smoothstep(0.24,0.50,phase)*(1.0-smoothstep(0.64,0.86,phase))
	var sway := sin(phase*TAU)*lift
	match d.glass:
		"mug": tilt += 0.08*sin(phase*PI*10)*tilt
		"hurricane": sway *= -0.55
		"tiki": sway *= 1.35
		"rocks": tilt += 0.13*sin(phase*TAU*3)*lift
		"highball": sway *= 0.35
		"flute": sway *= 0.15
		"wine": sway += sin(phase*TAU*2)*(1.0-lift)*0.7
		"martini": sway *= -1.2
		"shot": tilt = smoothstep(0.32,0.44,phase)*(1.0-smoothstep(0.59,0.78,phase))
	return Vector3(lift,tilt*d.tilt,sway)


# Rotate around the straw tip during the sip, keeping it on the lips.
static func straw_pose(glass: Node3D, motion: Vector3, rest: Vector3, lips: Vector3) -> Transform3D:
	var tip: Vector3 = glass.get_meta("straw_tip")
	var angle := motion.x*0.18 + motion.y*0.25
	var basis := Basis(Vector3.RIGHT,angle)
	var bottom := rest.lerp(lips - basis*tip,motion.x)
	bottom.x += motion.z*0.045*(1.0-motion.x)
	bottom.z -= sin(motion.x*PI)*0.055
	return Transform3D(basis,bottom)
