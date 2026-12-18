extends Node3D
const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Interior := preload("res://heist_central/central_interior.gd")
const Models := preload("res://heist_central/blender_models.gd")
const GEARS := ["Zahnrad_A","Zahnrad_B","Zahnrad_C","Zahnrad_D"]

const STAIR_GUARD := 2.6
var mat: Materials
var hall: Interior
var body: StaticBody3D
var west_wall := Node3D.new()
var clockwork := Node3D.new()
var timepieces: Array[Node3D] = []
var wheels: Array[Node3D] = []
var pendulum: Node3D
var clapper: Node3D
var entrance: StaticBody3D
## Klappbare Zifferblätter je Seite (Seite 2 = Norden, dort endet die Seilrutsche).
var flaps := {}
var limestone := P.material("#e6dccb")
var sandstone := P.material("#b9a88d")
var face := P.material("#f2efe6")
var age := 0.0


func build(materials: Materials,geometry: Interior,collision: StaticBody3D) -> void:
	mat = materials
	hall = geometry
	body = collision
	add_child(west_wall)
	add_child(clockwork)
	_build_shell()
	_stair_frame()
	_clock_chamber()
	_belfry()
	_enclose()
	Materials.compact(west_wall,1400)


## Uhrenkammer und Glockenstube waren nur Optik – unsichtbare Wände verhindern das Herausfallen.
func _enclose() -> void:
	for side in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP,side*PI*0.5)
		var along := normal.cross(Vector3.UP).abs()
		var size := along*9.4+normal.abs()*0.5+Vector3.UP*7.2
		P.solid_box(body,size,Vector3(31.5,25.6,4.5)+normal*4.55)
		var parapet := along*9.4+normal.abs()*0.5+Vector3.UP*4.2
		P.solid_box(body,parapet,Vector3(31.5,31.1,4.5)+normal*4.5)
	# Deckel über der Glockenstube.
	P.solid_box(body,Vector3(9.6,0.3,9.6),Vector3(31.5,33.3,4.5))


func _build_shell() -> void:
	for side in [Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
		var at := Vector3(31.5+side.x*4.5,11.0,4.5+side.y*4.5)
		var size := Vector3(0.48,22,9.0) if side.x!=0 else Vector3(9.0,22,0.48)
		Materials.solid(self,body,size,at,limestone)
	for split in [[0,3.8],[6.75,7.2],[9.55,22.0]]:
		var span: float = split[1]-split[0]
		Materials.solid(west_wall,body,Vector3(0.43,span,9.0),Vector3(27,(split[0]+split[1])*0.5,4.5),limestone)
	for span in [[0.0,1.15],[2.95,9.0]]:
		Materials.solid(west_wall,body,Vector3(0.43,2.35,span[1]-span[0]),Vector3(27,8.375,(span[0]+span[1])*0.5),limestone)
	P.box(west_wall,Vector3(0.10,2.95,9.0),Vector3(27,5.275,4.5),mat.glass)
	P.solid_box(body,Vector3(0.10,2.95,9.0),Vector3(27,5.275,4.5))
	for z in range(10):
		P.box(west_wall,Vector3(0.22,2.95,0.088),Vector3(27,5.275,z),mat.rail)
	entrance = StaticBody3D.new()
	entrance.set_meta("keep_live",true)
	add_child(entrance)
	entrance.position = Vector3(27,8.37,2.05)
	Materials.solid(entrance,entrance,Vector3(0.17,2.34,1.79),Vector3.ZERO,mat.iron)
	P.box(entrance,Vector3(0.12,0.24,0.12),Vector3(-0.15,0.03,0.57),mat.bronze)
	for x in [27.15,35.85]:
		for z in [0.16,8.84]:
			P.box(self,Vector3(0.59,21.65,0.58),Vector3(x,10.8,z),sandstone)
	for y in [21.54,22.0,29.0,33.05]:
		for side in [-1,1]:
			P.box(self,Vector3(0.79,0.28,9.86),Vector3(31.5+side*4.51,y,4.5),mat.trim)
			P.box(self,Vector3(9.86,0.28,0.73),Vector3(31.5,y,4.5+side*4.51),mat.trim)


func _stair_frame() -> void:
	var stair_room := P.pivot(self,Vector3.ZERO)
	hall.deck(stair_room,Rect2(27.15,0.34,3.6,2.72),L.DIRECTOR,mat.lino,0.29)
	for x in [28.13,34.83]:
		for z in [0.66,8.22]:
			P.box(stair_room,Vector3(0.15,14.4,0.15),Vector3(x,14.45,z),mat.iron)
		for y in [10.0,13.8,17.6,21.9]:
			Materials.beam(stair_room,Vector3(x,y,0.66),Vector3(x,y,8.22),0.17,0.18,mat.iron)
	for i in 6:
		var h0 := lerpf(L.DIRECTOR,L.CHAMBER,float(i)/6.0)
		var h1 := lerpf(L.DIRECTOR,L.CHAMBER,float(i+1)/6.0)
		var z := 1.95+i*1.19
		var east := i%2==0
		var from := Vector3(28.30 if east else 34.68,h0,z)
		var to := Vector3(34.68 if east else 28.30,h1,z)
		hall.stair(stair_room,from,to,1.05,15)
		_stair_guard(from,to,1.05)
		if i<5:
			hall.deck(stair_room,Rect2(34.68 if east else 27.29,z-0.60,1.01,2.54),h1,mat.lino,0.24)
		else:
			hall.deck(stair_room,Rect2(27.27,7.23,1.03,1.24),h1,mat.lino,0.24)
	for patch in [Rect2(27.27,0.3,1.02,6.94),Rect2(28.29,0.3,7.45,3.0),
			Rect2(30.1,3.3,5.64,3.68),Rect2(34.82,6.98,0.92,1.72),Rect2(27.27,8.47,7.55,0.23)]:
		hall.deck(stair_room,patch,L.CHAMBER,mat.lino,0.28)
	_shaft_edges(stair_room)
	Materials.compact(stair_room,1400.0)


## Offene Kanten am Treppenschacht schließen: Eingangspodest (Direktion) und die Treppenöffnung
## in der Uhrenkammer. Sichtbares Geländer oben, darüber und am Podest unsichtbar hochgezogen.
func _shaft_edges(stair_room: Node3D) -> void:
	var low := L.DIRECTOR
	# Podest-Ostkante (x 30.75): südlich und nördlich des ersten Laufs ganz zu, darunter nur bis
	# unter die Stufen.
	P.solid_box(body,Vector3(0.12,STAIR_GUARD+0.2,1.08),Vector3(30.78,low-0.2+(STAIR_GUARD+0.2)*0.5,0.88))
	P.solid_box(body,Vector3(0.12,STAIR_GUARD+0.2,0.58),Vector3(30.78,low-0.2+(STAIR_GUARD+0.2)*0.5,2.77))
	P.solid_box(body,Vector3(0.12,0.8,1.12),Vector3(30.78,low+0.2,1.95))
	# Podest-Nordkante (z 3.06): dahinter liegt der offene Schacht.
	P.solid_box(body,Vector3(3.62,STAIR_GUARD+0.2,0.12),Vector3(28.96,low-0.2+(STAIR_GUARD+0.2)*0.5,3.10))
	hall.railing(stair_room,Vector3(30.72,low,0.34),Vector3(30.72,low,1.38))
	hall.railing(stair_room,Vector3(27.27,low,3.04),Vector3(30.72,low,3.04))
	# Treppenöffnung in der Uhrenkammer.
	var top := L.CHAMBER
	for edge in [[Vector3(28.31,top,3.3),Vector3(28.31,top,7.22)],[Vector3(28.31,top,3.32),Vector3(30.08,top,3.32)],
			[Vector3(30.08,top,3.32),Vector3(30.08,top,6.96)],[Vector3(30.08,top,6.96),Vector3(34.80,top,6.96)]]:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		hall.railing(stair_room,a,b)
		var size := Vector3(absf(a.x-b.x)+0.1,1.7,absf(a.z-b.z)+0.1)
		P.solid_box(body,size,(a+b)*0.5+Vector3.UP*0.85)


## Unsichtbare Wände (2,6 m) entlang beider Seiten jedes Treppenlaufs: Die Geländer sind nur
## 1 m hoch, man konnte darüber springen und in den Schacht stürzen. Jetzt kommt man nur noch
## die Treppe hinauf und hinunter.
func _stair_guard(low: Vector3,high: Vector3,width: float) -> void:
	var along := Vector3(high.x-low.x,0,high.z-low.z).normalized()
	var across := Vector3.UP.cross(along)
	for side in [-1.0,1.0]:
		var edge: Vector3 = across*(width*0.5+0.02)*side
		var points := PackedVector3Array()
		for endpoint in [low,high]:
			for thick in [0.0,0.10*side]:
				var base: Vector3 = endpoint+edge+across*thick
				points.append(base-Vector3.UP*0.2)
				points.append(base+Vector3.UP*STAIR_GUARD)
		var wall := ConvexPolygonShape3D.new()
		wall.points = points
		var shape := CollisionShape3D.new()
		shape.shape = wall
		body.add_child(shape)


func _clock_chamber() -> void:
	for side in [0,1,2,3]:
		var bearing: float = side*PI*0.5
		var normal := Vector3.BACK.rotated(Vector3.UP,bearing)
		var node := P.pivot(self,Vector3(31.5,25.5,4.5)+normal*4.5)
		node.rotation.y = bearing
		for x in [-3.45,3.45]:
			P.box(node,Vector3(2.1,7.0,0.44),Vector3(x,0,0),limestone)
		for y in [-2.89,2.89]:
			P.box(node,Vector3(4.80,1.22,0.44),Vector3(0,y,0),limestone)
		if side==3:
			P.box(node,Vector3(4.80,4.57,0.10),Vector3.ZERO,mat.glass)
			for x in [-2.20,-1.1,0,1.1,2.2]:
				P.box(node,Vector3(0.10,4.56,0.16),Vector3(x,0,0),mat.rail)
			continue
		# Das Zifferblatt hängt an einem Scharnier am Rahmen und kann aufklappen.
		var flap := P.pivot(node,Vector3(2.39,0,0))
		flaps[side] = flap
		var dial := P.pivot(flap,Vector3(-2.39,0,0))
		var face_model := Models.part("heist_exterior","Zifferblatt")
		if face_model:
			dial.add_child(face_model)
		else:
			_dial_boxes(dial)
		for length in [1.40,2.10]:
			var hand := P.pivot(dial,Vector3(0,0,0.25))
			timepieces.append(hand)
			P.box(hand,Vector3(0.088,length,0.055),Vector3.UP*length*0.44,mat.iron)
		Materials.light(clockwork,Vector3(31.5,25.3,4.5)+normal*3.41,Color("#ffe0a2"),1.15,6.0)
	_chamber_rest()


## Box-Variante des Zifferblatts (falls heist_exterior.glb fehlt).
func _dial_boxes(dial: Node3D) -> void:
	var disk := P.cylinder(dial,2.39,0.29,Vector3.ZERO,mat.iron)
	disk.rotation.x = PI*0.5
	P.cylinder(dial,2.16,0.155,Vector3(0,0,0.112),face).rotation.x = PI*0.5
	P.cylinder(dial,2.16,0.135,Vector3(0,0,-0.139),face).rotation.x = PI*0.5
	var numerals := ["XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI"]
	for number in 12:
		var angle := number*TAU/12
		var label := Label3D.new()
		label.text = numerals[number]
		label.font_size = 56
		label.pixel_size = 0.0084
		label.modulate = Color("#241f1b")
		label.outline_size = 0
		dial.add_child(label)
		label.position = Vector3(sin(angle)*1.78,cos(angle)*1.78,0.20)


func _chamber_rest() -> void:
	for rect in [Rect2(27.28,0.28,8.43,1.45),Rect2(27.28,7.28,8.43,1.44),Rect2(27.28,1.73,1.15,5.55),Rect2(34.58,1.73,1.13,5.55)]:
		hall.deck(clockwork,rect,25.5,mat.lino,0.24)
	for y in [22.0,25.5]:
		hall.railing(clockwork,Vector3(34.60,y,1.72),Vector3(34.60,y,6.62))
	for i in 12:
		var x := 29.10+(i%3)*1.85
		var y := 23.55+(i/3%2)*2.65
		var z := 3.42+(i/6)*2.16
		var wheel := P.pivot(clockwork,Vector3(x,y,z))
		# Blender-Zahnrad (gleiche Größe wie die Box-Variante); fehlt das Modell, wird gebaut.
		var model := Models.part("heist_clockwork",GEARS[i%4])
		if model:
			wheel.add_child(model)
			model.rotation.z = i*0.37
		else:
			_gear(wheel,clampf(1.31-(i%4)*0.20,0.48,1.31),i)
		wheels.append(wheel)
	for batch in Models.flush_slots(clockwork):
		batch.visibility_range_end = 70.0
	pendulum = P.pivot(clockwork,Vector3(31.06,26.8,5.68))
	var bob := Models.part("heist_clockwork","Pendel")
	if bob:
		pendulum.add_child(bob)
	else:
		P.box(pendulum,Vector3(0.081,5.99,0.085),Vector3.DOWN*2.99,mat.bronze)
		P.ellipsoid(pendulum,Vector3(0.40,0.40,0.27),Vector3.DOWN*5.96,mat.bronze)


func _gear(parent: Node3D,radius: float,index: int) -> void:
	P.cylinder(parent,radius*0.29,0.24,Vector3.ZERO,mat.iron).rotation.x = PI*0.5
	var teeth := maxi(13,int(radius*24))
	for i in teeth:
		var angle := i*TAU/teeth
		var at := Vector3(sin(angle),cos(angle),0)*radius
		P.box(parent,Vector3(radius*0.23,radius*0.17,0.18),at*0.92,mat.bronze).rotation.z = -angle
		if i%4==0:
			Materials.beam(parent,at*0.19,at*0.97,0.12+radius*0.051,0.12,mat.bronze)
	P.cylinder(parent,0.13,0.44,Vector3.ZERO,mat.bronze).rotation.x = PI*0.5
	P.box(parent,Vector3(0.095,0.13,0.11),Vector3(0.07,0.15,0.14),mat.rail).rotation.z = index*0.13
	Materials.compact(parent,92.0)


func _belfry() -> void:
	for i in 4:
		var yaw := i*PI*0.5
		var normal := Vector3.BACK.rotated(Vector3.UP,yaw)
		var panel := P.pivot(self,Vector3(31.5,29.0,4.5)+normal*4.45)
		panel.rotation.y = yaw
		for x in [-3.37,3.37]:
			P.box(panel,Vector3(2.34,3.96,0.48),Vector3(x,1.98,0),limestone)
		for j in 17:
			var angle := j*PI/16.0
			P.box(panel,Vector3(0.32,0.33,0.56),Vector3(cos(angle)*2.14,1.49+sin(angle)*2.14,0),mat.trim).rotation.z = angle-PI/2
		P.box(panel,Vector3(9.3,0.31,0.58),Vector3(0,3.94,0),limestone)
	var bell := Vector3(31.5,31.0,4.5)
	P.taper(self,0.28,0.69,1.13,1.0,bell,mat.bronze)
	P.cylinder(self,0.74,0.16,bell-Vector3.UP*0.55,mat.bronze)
	clapper = P.pivot(self,bell+Vector3.UP*0.5)
	P.cylinder(clapper,0.054,1.24,Vector3.DOWN*0.62,mat.iron)
	P.ellipsoid(clapper,Vector3.ONE*0.15,Vector3.DOWN*1.23,mat.iron)
	var peak := CylinderMesh.new()
	peak.radial_segments = 4
	peak.top_radius = 0.08
	peak.bottom_radius = 6.93
	peak.height = 5.0
	P.piece(self,peak,Vector3(31.5,35.5,4.5),mat.zinc).rotation.y = PI*0.25
	for x in [-4.85,4.85]:
		for z in [-4.85,4.85]:
			Materials.beam(self,Vector3(31.5,38.04,4.5),Vector3(31.5+x,33.05,4.5+z),0.105,0.092,mat.iron)
	P.cylinder(self,0.045,0.98,Vector3(31.5,38.43,4.5),mat.iron)


func show_time(minutes: float) -> void:
	for i in timepieces.size():
		var cycle := 720.0 if i%2==0 else 60.0
		timepieces[i].rotation.z = -fposmod(minutes,cycle)*TAU/cycle


func open_entrance(opened: bool) -> void:
	entrance.position.y = 11.0 if opened else 8.37


func _process(delta: float) -> void:
	age += delta
	for i in wheels.size():
		wheels[i].rotate_z(delta*(0.39+i*0.08)*(1 if i%2==0 else -1))
	pendulum.rotation.z = sin(age*TAU/4.0)*0.21
	clapper.rotation.z = sin(age*2.0)*0.16*maxf(0.0,1.0-fposmod(age,60.0)*0.2)
