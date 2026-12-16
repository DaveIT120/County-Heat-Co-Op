extends Node3D

const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Props := preload("res://heist_central/central_props.gd")
const Clutter := preload("res://heist_central/central_clutter.gd")
const Models := preload("res://heist_central/blender_models.gd")
const F := "heist_interior"
var mat: Materials
var props: Props
var fans: Array[Node3D] = []
var body := StaticBody3D.new()


func build(materials: Materials) -> void:
	mat = materials
	props = Props.new(mat)
	add_child(body)
	_hall()
	_reception()
	_reading_area()
	_admin_ground()
	_gallery()
	_director()


func _room(room_name: String) -> Node3D:
	var room := P.pivot(self,Vector3.ZERO)
	room.name = room_name
	return room


func _hall() -> void:
	var room := _room("Schreibtischsaal")
	Materials.carpet(room,Vector3(16.5,-0.582,14),Vector2(15,10),Color("#876943"),Color("#67452a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["Uhrwerk","Schreibtischsaal"])
	for i in L.DESKS.size():
		var at: Vector2 = L.DESKS[i]
		var y := 0.0 if i%4 in [0,1] else PI
		var desk := props.desk(room,Vector3(at.x,-0.6,at.y),y+rng.randf_range(-0.0698,0.0698),i)
		var collider := P.solid_box(body,Vector3(1.5,0.78,0.75),desk.position+Vector3.UP*0.39)
		collider.rotation.y = desk.rotation.y
	for x in [8.44,24.85]:
		props.cabinet(room,Vector3(x,-0.60,12.05),PI*0.5 if x<12 else -PI*0.5)
		props.sorter(room,Vector3(x,-0.60,16.3),PI*0.5 if x<12 else -PI*0.5)
	Clutter.papers(room,Rect2(9.4,9.3,14.4,9.3),-0.569,"saal",props.paper,[Rect2(14.55,7,3.8,14)])
	for z in [10.0,13.85,17.7]:
		for x in [11.4,21.3]:
			_fan(room,Vector3(x,2.88,z))
	for x in [16.5]:
		for z in [7.6,17.2,24.2]:
			_chandelier(room,Vector3(x,7.36,z))
	Materials.compact(room,90.0)


func _fan(room: Node3D,at: Vector3) -> void:
	Materials.beam(room,at+Vector3.UP*0.06,Vector3(at.x,10.05,at.z),0.047,0.047,mat.iron)
	var rotor := P.pivot(self,at)
	fans.append(rotor)
	var model := Models.part(F,"Ventilator")
	if model:
		rotor.add_child(model)
		return
	P.cylinder(rotor,0.126,0.15,Vector3.ZERO,mat.bronze)
	for i in 4:
		var angle := i*PI*0.5
		P.box(rotor,Vector3(0.70,0.046,0.157),Vector3.RIGHT.rotated(Vector3.UP,angle)*0.46,mat.oak).rotation.y = angle
	P.ellipsoid(rotor,Vector3(0.113,0.071,0.112),Vector3.DOWN*0.09,props.paper[0])


func _chandelier(room: Node3D,at: Vector3) -> void:
	Materials.beam(room,at,Vector3(at.x,10.15,at.z),0.035,0.035,mat.iron)
	Materials.light(room,at-Vector3.UP*0.26,Color("#ffc78f"),1.85,10.0)
	if Models.slot(room,F,"Kronleuchter",Transform3D(Basis(),at)):
		return
	P.cylinder(room,0.29,0.093,at,mat.bronze)
	for i in 6:
		var angle := i*TAU/6
		var tip := at+Vector3(sin(angle)*0.77,-0.04,cos(angle)*0.77)
		Materials.beam(room,at,tip-Vector3.UP*0.13,0.049,0.053,mat.bronze)
		P.cylinder(room,0.063,0.133,tip,mat.bronze)
		P.ellipsoid(room,Vector3(0.08,0.145,0.08),tip+Vector3.UP*0.11,props.paper[0])


func _reception() -> void:
	var room := _room("Empfang")
	for i in 8:
		var angle := PI*0.5+(i+0.5)*PI/8
		var at := Vector3(6+cos(angle)*3.0,0.52,23+sin(angle)*3.0)
		var yaw := -angle-PI*0.5
		if Models.slot(room,F,"Theke_Segment",Transform3D(Basis(Vector3.UP,yaw),Vector3(at.x,0,at.z))):
			if i in [1,3,6]:
				props.banker_lamp(room,at+Vector3.UP*0.59)
				props.files(room,at+Vector3.UP*0.60+Vector3.BACK*0.12,i)
			if i==4:
				P.cylinder(room,0.057,0.044,at+Vector3.UP*0.615,mat.bronze)
			P.solid_box(body,Vector3(1.06,1.06,0.43),at).rotation.y = yaw
			continue
		P.box(room,Vector3(1.16,0.97,0.39),at,mat.lambris).rotation.y = yaw
		P.box(room,Vector3(1.24,0.105,0.59),at+Vector3.UP*0.54,mat.rail).rotation.y = yaw
		var face := Vector3(cos(angle),0,sin(angle))
		P.box(room,Vector3(0.43,0.55,0.043),at+face*0.212,mat.oak).rotation.y = yaw
		P.box(room,Vector3(1.17,0.028,0.047),at+face*0.296+Vector3.UP*0.574,mat.bronze).rotation.y = yaw
		var stool_side := at-face*0.25
		P.box(room,Vector3(1.17,0.062,0.38),Vector3(stool_side.x,0.78,stool_side.z),mat.oak).rotation.y = yaw
		if i in [1,3,6]:
			props.banker_lamp(room,at+Vector3.UP*0.59)
			props.files(room,at+Vector3.UP*0.60+Vector3.BACK*0.12,i)
		if i==4:
			P.cylinder(room,0.057,0.044,at+Vector3.UP*0.615,mat.bronze)
		P.solid_box(body,Vector3(1.06,1.06,0.43),at).rotation.y = yaw
	for i in 5:
		props.archive(room,Vector3(0.53,0,17.5+i*2.15),PI*0.5)
	_reception_fixtures(room)
	props.chair(room,Vector3(5,0,23),-PI*0.5)
	props.chair(room,Vector3(7.7,0,26.8),PI)
	props.chair(room,Vector3(9.0,0,26.8),PI)
	props.chair(room,Vector3(10.3,0,26.8),PI)
	Materials.compact(room,90.0)


func _reception_fixtures(room: Node3D) -> void:
	props.ladder_visual(room,Vector3(0.86,0,22.2),PI*0.5,3.23)
	Materials.beam(room,Vector3(0.78,3.28,16.3),Vector3(0.78,3.28,27),0.05,0.057,mat.bronze)
	var at := Vector3(10.5,0,21.8)
	if Models.slot(room,F,"Bueste",Transform3D(Basis(),at)):
		return
	P.box(room,Vector3(0.58,0.99,0.58),at+Vector3.UP*0.495,mat.trim)
	P.box(room,Vector3(0.72,0.10,0.69),at+Vector3.UP*1.03,mat.rail)
	P.ellipsoid(room,Vector3(0.25,0.26,0.16),at+Vector3.UP*1.27,mat.bronze)
	P.ellipsoid(room,Vector3(0.137,0.214,0.132),at+Vector3.UP*1.55,mat.bronze)


func _reading_area() -> void:
	var room := _room("Lesebereich")
	var at := Vector3(17.5,0,24.8)
	P.box(room,Vector3(7.0,0.067,1.3),at+Vector3.UP*0.758,mat.oak)
	P.box(room,Vector3(6.88,0.09,1.17),at+Vector3.UP*0.687,mat.rail)
	P.solid_box(body,Vector3(7,0.79,1.3),at+Vector3.UP*0.395)
	for x in [-2.9,-1.0,1.0,2.9]:
		for z in [-0.5,0.5]:
			P.box(room,Vector3(0.081,0.71,0.081),at+Vector3(x,0.36,z),mat.oak)
	for i in 4:
		var x := (i-1.5)*1.62
		props.chair(room,at+Vector3(x,0,-0.98))
		props.chair(room,at+Vector3(x,0,0.98),PI)
		props.open_book(room,at+Vector3(x,0.804,-0.30))
		props.files(room,at+Vector3(x,0.805,0.24),i+10)
	for x in [-2.4,0.0,2.4]:
		props.banker_lamp(room,at+Vector3(x,0.796,0.0))
	props.desk(room,Vector3(24.4,0,24.9),PI*0.5,5)
	props.cabinet(room,Vector3(25.1,0,27.05),PI)
	props.waste_basket(room,Vector3(12.7,0,26.42))
	Clutter.papers(room,Rect2(12,21.35,12.9,5.9),0.0,"lesebereich",props.paper,[Rect2(16.4,20.9,2.4,7.1)])
	Materials.compact(room,90.0)


func _admin_ground() -> void:
	var records := _room("Kartei")
	for z in [8.6,11.3,14.0,27.0]:
		props.cabinet(records,Vector3(1.55,0,z),PI*0.5)
	for z in [10.0,13.9,17.5,21.3,26.4]:
		props.archive(records,Vector3(34.85,0,z),-PI*0.5)
	for x in [6.8,10.0,13.2,16.4,19.5]:
		props.cabinet(records,Vector3(x,0,0.72))
	for z in [4.1,7.25,13.9]:
		props.portrait(records,Vector3(0.242,2.08,z),PI*0.5,int(z))
	for i in 6:
		P.box(records,Vector3(0.25,0.231,0.22),Vector3(19.2+i%3*0.27,0.13+i/3*0.23,1.6),props.paper[i%3])
	Materials.compact(records,90.0)
	var surveillance := _room("Sicherheitsraum")
	surveillance.position.z = 5.0
	var security_body := StaticBody3D.new()
	surveillance.add_child(security_body)
	for z in [3.05,7.98]:
		Materials.solid(surveillance,security_body,Vector3(4.33,2.93,0.14),Vector3(2.40,1.465,z),mat.putz)
	for z in [3.80,7.19]:
		P.box(surveillance,Vector3(0.10,2.78,1.56),Vector3(4.56,1.39,z),mat.glass)
		Materials.solid(surveillance,security_body,Vector3(0.13,0.93,1.56),Vector3(4.56,0.465,z),mat.lambris)
	for z in [3.05,4.58,6.42,7.98]:
		P.box(surveillance,Vector3(0.135,2.92,0.13),Vector3(4.56,1.46,z),mat.rail)
	props.desk(surveillance,Vector3(1.0,0,5.42),PI*0.5,5)
	for i in 6:
		var at := Vector3(0.56,1.15+i/3*0.31,4.89+i%3*0.38)
		P.box(surveillance,Vector3(0.37,0.31,0.34),at,mat.iron)
		P.box(surveillance,Vector3(0.016,0.215,0.245),at+Vector3.RIGHT*0.19,P.material("#516b70"))
	Materials.compact(surveillance,90.0)


func _gallery() -> void:
	var west := _room("Westgalerie")
	for z in [8.6,13.8,19.2]:
		props.bench(west,Vector3(6.36,L.GALLERY,z),PI*0.5)
	for i in 5:
		props.portrait(west,Vector3(0.243,5.51,6.3+i*2.94),PI*0.5,i)
	props.display_case(west,Vector3(5.15,L.GALLERY,5.0),PI)
	Materials.compact(west,90.0)
	var north := _room("Nordgalerie")
	Materials.carpet(north,Vector3(16.5,3.613,3.5),Vector2(6.0,3.6),Color("#a8322a"),Color("#6b2823"))
	for x in [8.7,11.1,20.9,23.4]:
		props.display_case(north,Vector3(x,3.6,0.86))
	for x in [7.4,13.6,18.9,25.9]:
		props.portrait(north,Vector3(x,5.4,0.24),0.0,int(x))
	for z in [1.0,3.0,5.0,7.0]:
		P.box(north,Vector3(0.09,2.95,1.84),Vector3(26.99,5.14,z),mat.glass)
		P.box(north,Vector3(0.12,3.1,0.11),Vector3(26.98,5.15,z-0.91),mat.rail)
	Materials.compact(north,90.0)
	var east := _room("Kanzlei")
	for i in 4:
		var z := 15.5+i*3.4
		props.desk(east,Vector3(32.4,3.6,z),-PI*0.5,i+16)
		P.box(east,Vector3(2.35,0.88,0.10),Vector3(32.4,4.06,z-1.29),mat.lambris)
		P.box(east,Vector3(2.35,1.25,0.054),Vector3(32.4,5.10,z-1.29),mat.glass)
		for x in [31.24,32.4,33.56]:
			P.box(east,Vector3(0.09,2.2,0.11),Vector3(x,4.70,z-1.29),mat.rail)
		for y in [4.5,5.72]:
			P.box(east,Vector3(2.46,0.087,0.12),Vector3(32.4,y,z-1.29),mat.rail)
	_polygon_case(east,Vector3(28.7,3.6,12.0))
	props.archive(east,Vector3(35.62,3.6,12.6),-PI*0.5,2.8)
	for z in [16.0,20.0,24.0]:
		props.portrait(east,Vector3(35.75,5.39,z),-PI*0.5,int(z))
	Materials.compact(east,90.0)


func _polygon_case(parent: Node3D,at: Vector3) -> void:
	for i in 6:
		var direction := Vector3.BACK.rotated(Vector3.UP,(i+0.5)*TAU/6.0)
		var face := at+direction*1.385
		var yaw := (i+0.5)*TAU/6.0
		P.box(parent,Vector3(1.60,0.90,0.16),face+Vector3.UP*0.45,mat.lambris).rotation.y = yaw
		P.box(parent,Vector3(1.59,1.45,0.061),face+Vector3.UP*1.64,mat.glass).rotation.y = yaw
		for x in [-0.76,0.76]:
			P.box(parent,Vector3(0.08,2.46,0.10),face+Vector3.UP*1.22+Vector3.RIGHT.rotated(Vector3.UP,yaw)*x,mat.rail).rotation.y = yaw
		P.box(parent,Vector3(1.66,0.093,0.16),face+Vector3.UP*2.4,mat.oak).rotation.y = yaw
	P.cylinder(parent,0.72,0.12,at+Vector3.UP*0.92,mat.rail)
	P.box(parent,Vector3(0.38,0.16,0.26),at+Vector3.UP*1.046,mat.oak)
	P.box(parent,Vector3(0.071,0.038,0.013),at+Vector3(0,1.052,0.135),mat.bronze)


func _director() -> void:
	var room := _room("Direktion")
	Materials.carpet(room,Vector3(6.6,7.22,5),Vector2(9,6.8),Color("#4a2a2a"),Color("#2a1817"))
	for i in 3:
		props.archive(room,Vector3(0.50,L.DIRECTOR,3.2+i*2.05),PI*0.5,3.12)
	props.ladder_visual(room,Vector3(0.80,7.2,5.3),PI*0.5,2.93)
	P.box(room,Vector3(4.5,0.20,2.78),Vector3(6.6,7.307,4.49),mat.oak)
	props.desk(room,Vector3(6.6,7.4,4.55),PI,22,2.2,1.0)
	props.chair(room,Vector3(5.87,7.2,6.29),0.0)
	props.chair(room,Vector3(7.37,7.2,6.37),0.0)
	props.desk(room,Vector3(16.0,7.2,2.65),0.0,23)
	props.cabinet(room,Vector3(18.9,7.2,0.69))
	props.display_case(room,Vector3(11.62,7.2,2.35),-PI*0.5)
	for x in [3.72,5.48,8.51,10.20]:
		for i in 10:
			P.box(room,Vector3(0.07,2.71,0.12),Vector3(x+(i-4.5)*0.066,8.96,0.38+sin(i*1.27)*0.043),mat.fabric)
	props.portrait(room,Vector3(11.63,9.0,0.235),0.0,4)
	var calendar := Label3D.new()
	calendar.text = "17.04."
	calendar.font_size = 34
	calendar.pixel_size = 0.0045
	calendar.modulate = Color("#241710")
	calendar.outline_size = 0
	room.add_child(calendar)
	calendar.position = Vector3(11.09,8.78,0.33)
	P.box(room,Vector3(0.47,0.36,0.034),calendar.position-Vector3.BACK*0.028,props.paper[0])
	props.bench(room,Vector3(0.93,7.2,10.49),PI*0.5)
	Materials.light(room,Vector3(7.2,9.6,5.1),Color("#f8c393"),0.82,5.7)
	Materials.compact(room,90.0)


func _process(delta: float) -> void:
	for rotor in fans:
		rotor.rotate_y(delta*TAU*0.7)
