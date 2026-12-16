extends RefCounted

const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Models := preload("res://heist_central/blender_models.gd")
## Blender-Möbel (art/blender/heist_interior.blend). Fehlt die Datei, werden die Box-Varianten gebaut.
const F := "heist_interior"
var mat: Materials
var paper := [P.material("#ecdfbc"),P.material("#cfba94"),P.material("#f2e7ca")]
var folders := [P.material("#7a2f2a"),P.material("#3d5a6e"),P.material("#8a7a3a"),P.material("#4a5e3a"),P.material("#5a4a6a")]
var leather := P.material("#3e5a3a")
var ink := P.material("#252624")
var green := P.material("#31593a")


func _init(materials: Materials) -> void:
	mat = materials
	green.emission_enabled = true
	green.emission = Color("#6fbf7a")
	green.emission_energy_multiplier = 0.6


func desk(root: Node3D,at: Vector3,heading: float,index: int,length := 1.5,depth := 0.75) -> Node3D:
	var desk_node := P.pivot(root,at)
	desk_node.rotation.y = heading
	if not Models.slot(desk_node,F,"Schreibtisch",Transform3D(Basis.from_scale(Vector3(length/1.5,1.0,depth/0.75)),Vector3.ZERO)):
		_desk_boxes(desk_node,length,depth,index)
	for i in 1+index%3:
		files(desk_node,Vector3(0.38,0.79+0.052*i,0.19),index+i)
	open_book(desk_node,Vector3(-0.12,0.792,-0.076))
	banker_lamp(desk_node,Vector3(-0.51,0.783,0.18))
	P.cylinder(desk_node,0.043,0.059,Vector3(-0.46,0.823,-0.15),ink)
	Materials.beam(desk_node,Vector3(-0.46,0.84,-0.15),Vector3(-0.34,1.02,-0.18),0.015,0.015,paper[0])
	P.cylinder(desk_node,0.034,0.069,Vector3(0.39,0.827,-0.11),mat.rail)
	P.box(desk_node,Vector3(0.07,0.023,0.064),Vector3(0.39,0.797,-0.11),mat.bronze)
	if index%2==0:
		calculator(desk_node,Vector3(0.21,0.785,0.15))
	chair(desk_node,Vector3(0,0,-0.78),(0.06 if index%2==0 else -0.14))
	var basket := Vector3(-0.76,0,-0.31)
	waste_basket(desk_node,basket)
	return desk_node


func _desk_boxes(desk_node: Node3D,length: float,depth: float,index: int) -> void:
	P.box(desk_node,Vector3(length,0.044,depth),Vector3.UP*0.758,mat.oak)
	P.box(desk_node,Vector3(length-0.055,0.085,depth-0.048),Vector3.UP*0.69,mat.rail)
	for x in [-1,1]:
		for z in [-1,1]:
			var foot := Vector3((length*0.5-0.095)*x,0.34,(depth*0.5-0.075)*z)
			P.taper(desk_node,0.043,0.031,0.68,1.0,foot,mat.oak)
	var drawer_x := length*0.5-0.28
	P.box(desk_node,Vector3(0.35,0.56,0.64),Vector3(drawer_x,0.36,0),mat.oak)
	for i in 3:
		var y := 0.215+i*0.158
		var forward := -0.365 if i==0 and index%5==0 else -0.328
		P.box(desk_node,Vector3(0.328,0.14,0.055),Vector3(drawer_x,y,forward),mat.rail)
		P.box(desk_node,Vector3(0.081,0.023,0.023),Vector3(drawer_x,y,forward-0.034),mat.bronze)
	P.box(desk_node,Vector3(0.90,0.009,0.49),Vector3(-0.02,0.784,0.006),leather)


func chair(parent: Node3D,at: Vector3,heading := 0.0) -> void:
	var seat := P.pivot(parent,at)
	seat.rotation.y = heading
	if Models.slot(seat,F,"Stuhl",Transform3D.IDENTITY):
		return
	P.box(seat,Vector3(0.45,0.065,0.45),Vector3.UP*0.45,mat.oak)
	P.box(seat,Vector3(0.415,0.085,0.42),Vector3.UP*0.508,mat.fabric)
	for x in [-0.18,0.18]:
		for z in [-0.175,0.175]:
			var height := 0.47 if z>0 else 0.92
			P.box(seat,Vector3(0.047,height,0.045),Vector3(x,height*0.5,z),mat.rail)
		P.box(seat,Vector3(0.035,0.05,0.36),Vector3(x,0.21,0),mat.rail)
	P.box(seat,Vector3(0.43,0.084,0.06),Vector3(0,0.901,-0.176),mat.oak)
	for x in [-0.1,0.0,0.1]:
		P.box(seat,Vector3(0.028,0.31,0.036),Vector3(x,0.71,-0.176),mat.rail)
	P.box(seat,Vector3(0.34,0.167,0.069),Vector3(0,0.774,-0.155),mat.fabric)
	for x in [-0.13,0.13]:
		P.ellipsoid(seat,Vector3.ONE*0.015,Vector3(x,0.775,-0.193),mat.bronze)


func banker_lamp(parent: Node3D,at: Vector3) -> void:
	var base := P.pivot(parent,at)
	if Models.slot(base,F,"Bankerlampe",Transform3D.IDENTITY):
		Materials.light(base,Vector3(0,0.35,-0.16),Color("#ffe0a2"),0.43,2.4)
		return
	P.cylinder(base,0.06,0.028,Vector3.UP*0.014,mat.bronze)
	P.cylinder(base,0.023,0.24,Vector3(0,0.14,0.052),mat.bronze)
	Materials.beam(base,Vector3(0,0.25,0.052),Vector3(0,0.32,-0.025),0.022,0.022,mat.bronze)
	P.ellipsoid(base,Vector3(0.151,0.069,0.077),Vector3(0,0.302,-0.027),green)
	P.box(base,Vector3(0.282,0.018,0.097),Vector3(0,0.277,-0.025),mat.bronze)
	Materials.beam(base,Vector3(0.117,0.28,-0.010),Vector3(0.117,0.178,-0.010),0.008,0.008,mat.bronze)
	P.ellipsoid(base,Vector3.ONE*0.016,Vector3(0.117,0.177,-0.010),mat.bronze)
	Materials.light(base,Vector3(0,0.35,-0.16),Color("#ffe0a2"),0.43,2.4)


func files(parent: Node3D,at: Vector3,seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["files",seed_value])
	for row in rng.randi_range(3,8):
		var sheet := P.box(parent,Vector3(0.29,0.009,0.211),at+Vector3(rng.randf_range(-0.015,0.015),row*0.009,rng.randf_range(-0.009,0.009)),paper[row%3])
		sheet.rotation.y = rng.randf_range(-0.14,0.14)
	P.box(parent,Vector3(0.009,0.06,0.214),at+Vector3.UP*0.032,mat.rail)


func open_book(parent: Node3D,at: Vector3) -> void:
	if Models.slot(parent,F,"Buch",Transform3D(Basis(),at-Vector3.UP*0.0115)):
		return
	P.box(parent,Vector3(0.29,0.023,0.193),at,mat.rail)
	for side in [-1,1]:
		var page := P.box(parent,Vector3(0.135,0.024,0.185),at+Vector3(side*0.067,0.016,0),paper[0])
		page.rotation.z = side*-0.08
		for row in 5:
			P.box(parent,Vector3(0.093-row%2*0.022,0.002,0.002),at+Vector3(side*0.067,0.032,-0.061+row*0.025),ink)


func calculator(parent: Node3D,at: Vector3) -> void:
	if Models.slot(parent,F,"Rechenmaschine",Transform3D(Basis(),at)):
		return
	P.box(parent,Vector3(0.32,0.11,0.30),at+Vector3.UP*0.055,ink)
	P.box(parent,Vector3(0.295,0.08,0.09),at+Vector3(0,0.14,0.094),mat.iron)
	for x in 9:
		P.box(parent,Vector3(0.021,0.024,0.052),at+Vector3((x-4)*0.028,0.183,0.094),paper[x%3])
		for z in 3:
			P.box(parent,Vector3(0.018,0.021,0.022),at+Vector3((x-4)*0.028,0.121,-0.107+z*0.044),mat.bronze)
	Materials.beam(parent,at+Vector3(0.15,0.07,0.06),at+Vector3(0.216,0.148,0.06),0.02,0.02,mat.bronze)
	P.box(parent,Vector3(0.12,0.037,0.034),at+Vector3(0.241,0.15,0.06),mat.rail)


func waste_basket(parent: Node3D,at: Vector3) -> void:
	if Models.slot(parent,F,"Papierkorb",Transform3D(Basis(),at)):
		return
	P.taper(parent,0.15,0.105,0.30,1.0,at+Vector3.UP*0.15,mat.iron)
	P.cylinder(parent,0.156,0.02,at+Vector3.UP*0.30,mat.bronze)
	for i in 3:
		var at_paper := at+Vector3((i-1)*0.071,0.325,0.019*(i-1))
		P.ellipsoid(parent,Vector3(0.056,0.052,0.055),at_paper,paper[i])


func archive(parent: Node3D,at: Vector3,heading: float,height := 3.4) -> void:
	var shelf := P.pivot(parent,at)
	shelf.rotation.y = heading
	if Models.slot(shelf,F,"Archivregal",Transform3D(Basis.from_scale(Vector3(1,height/3.4,1)),Vector3.ZERO)):
		return
	P.box(shelf,Vector3(2,height,0.085),Vector3(0,height*0.5,-0.205),mat.rail)
	for side in [-1,1]:
		P.box(shelf,Vector3(0.09,height,0.45),Vector3(side*0.966,height*0.5,0),mat.oak)
	P.box(shelf,Vector3(2.07,0.13,0.48),Vector3(0,height-0.04,0),mat.rail)
	for row in 6:
		var y := 0.14+row*(height-0.26)/6
		P.box(shelf,Vector3(2.0,0.07,0.45),Vector3(0,y,0),mat.oak)
		P.box(shelf,Vector3(1.95,0.029,0.044),Vector3(0,y+0.013,0.222),mat.bronze)
		for index in 28:
			if (index*3+row*7)%17==0:
				continue
			var h := minf(0.32+(index%4)*0.027,(height-0.4)/6)
			var pos := Vector3((index-13.5)*0.066,y+h*0.5+0.04,0.033)
			P.box(shelf,Vector3(0.062,h,0.267),pos,folders[(index+row*3)%folders.size()])
			P.box(shelf,Vector3(0.044,0.064,0.008),pos+Vector3(0,h*0.22,0.138),paper[(index+row)%3])


func cabinet(parent: Node3D,at: Vector3,heading := 0.0) -> void:
	var cabinet_node := P.pivot(parent,at)
	cabinet_node.rotation.y = heading
	if Models.slot(cabinet_node,F,"Karteischrank",Transform3D.IDENTITY):
		return
	P.box(cabinet_node,Vector3(1.2,1.4,0.60),Vector3.UP*0.70,mat.rail)
	P.box(cabinet_node,Vector3(1.25,0.055,0.638),Vector3.UP*1.41,mat.oak)
	for x in 6:
		for y in 8:
			var front := Vector3((x-2.5)*0.183,0.23+y*0.145,0.316)
			P.box(cabinet_node,Vector3(0.175,0.137,0.065),front,mat.oak)
			P.box(cabinet_node,Vector3(0.077,0.038,0.012),front+Vector3(0,0.029,0.037),mat.bronze)
			P.box(cabinet_node,Vector3(0.054,0.023,0.013),front+Vector3(0,0.029,0.045),paper[y%3])
			P.box(cabinet_node,Vector3(0.055,0.015,0.024),front+Vector3(0,-0.035,0.044),mat.bronze)


func sorter(parent: Node3D,at: Vector3,heading := 0.0) -> void:
	var node := P.pivot(parent,at)
	node.rotation.y = heading
	if Models.slot(node,F,"Sortierer",Transform3D.IDENTITY):
		return
	P.box(node,Vector3(1.2,1.3,0.60),Vector3.UP*0.65,mat.iron)
	P.box(node,Vector3(1.25,0.059,0.63),Vector3.UP*1.31,mat.oak)
	for row in 2:
		for i in (7-row):
			var cell := Vector3(-0.48+i*0.153,0.84+row*0.23,0.31)
			P.box(node,Vector3(0.13,0.076,0.03),cell,ink)
			P.box(node,Vector3(0.132,0.016,0.095),cell+Vector3(0,-0.03,0.034),mat.bronze)
			if (i+row)%3==0:
				P.box(node,Vector3(0.105,0.018,0.084),cell+Vector3(0,-0.011,0.055),paper[i%3])
	P.cylinder(node,0.10,0.06,Vector3(0.62,0.95,0),mat.bronze).rotation.z = PI*0.5
	P.ellipsoid(node,Vector3.ONE*0.037,Vector3(-0.51,1.34,0.10),green)


func bench(parent: Node3D,at: Vector3,heading: float) -> void:
	var node := P.pivot(parent,at)
	node.rotation.y = heading
	if Models.slot(node,F,"Bank",Transform3D.IDENTITY):
		return
	P.box(node,Vector3(2.4,0.092,0.49),Vector3.UP*0.44,mat.oak)
	P.box(node,Vector3(2.4,0.21,0.085),Vector3(0,0.76,-0.19),mat.oak)
	for x in [-0.95,0.0,0.95]:
		for z in [-0.185,0.185]:
			P.box(node,Vector3(0.075,0.455,0.075),Vector3(x,0.225,z),mat.rail)
		P.box(node,Vector3(0.53,0.075,0.39),Vector3(x*0.73,0.515,0.03),mat.fabric)


func display_case(parent: Node3D,at: Vector3,heading := 0.0) -> void:
	var node := P.pivot(parent,at)
	node.rotation.y = heading
	if Models.slot(node,F,"Vitrine",Transform3D.IDENTITY):
		return
	P.box(node,Vector3(1.4,0.78,0.60),Vector3.UP*0.39,mat.rail)
	P.box(node,Vector3(1.38,0.32,0.56),Vector3.UP*0.94,mat.glass)
	for x in [-0.69,0.69]:
		for z in [-0.28,0.28]:
			P.box(node,Vector3(0.048,0.32,0.048),Vector3(x,0.94,z),mat.bronze)
	P.box(node,Vector3(1.42,0.046,0.62),Vector3.UP*1.115,mat.oak)
	for x in [-0.44,0.0,0.43]:
		P.ellipsoid(node,Vector3(0.11,0.09,0.10),Vector3(x,0.894,0),mat.bronze)


func portrait(parent: Node3D,at: Vector3,heading: float,index: int) -> void:
	var node := P.pivot(parent,at)
	node.rotation.y = heading
	if Models.slot(node,F,"Portraet_A" if index%2==0 else "Portraet_B",Transform3D.IDENTITY):
		return
	P.box(node,Vector3(0.80,1.10,0.09),Vector3.ZERO,mat.rail)
	P.box(node,Vector3(0.72,1.02,0.034),Vector3.BACK*0.055,mat.bronze)
	P.box(node,Vector3(0.64,0.94,0.021),Vector3.BACK*0.077,folders[index%folders.size()])
	P.ellipsoid(node,Vector3(0.24,0.22,0.026),Vector3(0,-0.22,0.095),mat.iron)
	P.ellipsoid(node,Vector3(0.115,0.17,0.018),Vector3(-0.023,0.12,0.103),paper[(index+1)%3])
	P.ellipsoid(node,Vector3(0.136,0.099,0.017),Vector3(-0.032,0.23,0.10),mat.rail)
	P.box(node,Vector3(0.38,0.048,0.085),Vector3(0,0.62,0.095),mat.bronze)


func ladder_visual(parent: Node3D,at: Vector3,heading: float,height: float) -> void:
	var ladder := P.pivot(parent,at)
	ladder.rotation.y = heading
	if Models.slot(ladder,F,"Leiter",Transform3D(Basis.from_scale(Vector3(1,height/3.23,1)),Vector3.ZERO)):
		return
	for x in [-0.24,0.24]:
		Materials.beam(ladder,Vector3(x,0,0.32),Vector3(x,height,0),0.048,0.07,mat.oak)
		P.cylinder(ladder,0.069,0.05,Vector3(x,0.068,0.31),mat.iron).rotation.z = PI*0.5
	for i in 11:
		var t := (i+1)/12.0
		P.box(ladder,Vector3(0.50,0.049,0.063),Vector3(0,t*height,(1.0-t)*0.32),mat.oak)
