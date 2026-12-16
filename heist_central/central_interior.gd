extends Node3D

const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Materials := preload("res://heist_central/central_materials.gd")
const Models := preload("res://heist_central/blender_models.gd")
const F := "heist_interior"

var mat: Materials
var body: StaticBody3D
var binders := Node3D.new()


func build(materials: Materials, collisions: StaticBody3D) -> void:
	mat = materials
	body = collisions
	var hall := P.pivot(self,Vector3.ZERO)
	for slab in [Rect2(0,0,1.1,28),Rect2(3.9,0,3.1,28),Rect2(1.1,0,2.8,0.7),
			Rect2(1.1,6.6,2.8,21.4),Rect2(7,0,19,7),Rect2(7,21,19,7),Rect2(26,0,10,22.30),Rect2(26,22.30,5.25,3.40),Rect2(26,25.70,10,2.30)]:
		deck(hall,slab,0.0,mat.wood_floor,0.25)
	hall_edge(hall)
	deck(hall,L.PIT,-0.6,mat.wood_floor,0.27)
	for step in 3:
		var y := -0.6+float(step+1)*0.20
		var m := 0.26+step*0.26
		deck(hall,Rect2(7+0.78-m,20.22+step*0.26,19-2*(0.78-m),0.26),y,mat.tread,0.22)
		deck(hall,Rect2(7+m-0.26,7,0.26,13.2),-float(step)*0.20,mat.tread,0.22)
		deck(hall,Rect2(26-m,7,0.26,13.2),-float(step)*0.20,mat.tread,0.22)
	for zone in [0,1,2]:
		var gallery := P.pivot(self,Vector3.ZERO)
		var bays := [Rect2(0,3,7,18),Rect2(0,0,27,3),Rect2(7,3,20,4),Rect2(27,9,9,19)]
		var deck_rect: Rect2 = bays[0] if zone==0 else bays[3] if zone==2 else bays[1]
		# Galerieböden: Eichendielen mit rotem Läufer statt grauem Linoleum.
		deck(gallery,deck_rect,L.GALLERY,mat.wood_floor,0.45)
		if zone==1:
			deck(gallery,bays[2],L.GALLERY,mat.wood_floor,0.45)
		var runner: Rect2 = [Rect2(2.6,4.0,2.2,16.0),Rect2(1.0,0.75,24.5,1.5),Rect2(30.4,10.0,2.2,17.0)][zone]
		Materials.carpet(gallery,Vector3(runner.get_center().x,L.GALLERY+0.012,runner.get_center().y),runner.size,Color("#6e1f1b"),Color("#c9a24b"))
		if zone==1:
			Materials.carpet(gallery,Vector3(12.0,L.GALLERY+0.012,5.0),Vector2(8.0,1.6),Color("#6e1f1b"),Color("#c9a24b"))
		var a := [Vector3(7,3.6,7),Vector3(7,3.6,7),Vector3(27,3.6,9)][zone] as Vector3
		var b := [Vector3(7,3.6,21),Vector3(27,3.6,7),Vector3(27,3.6,28)][zone] as Vector3
		_gallery_trim(gallery,a,b)
		if zone==1:
			railing(gallery,a,Vector3(15.45,L.GALLERY,7))
			railing(gallery,Vector3(17.55,L.GALLERY,7),b)
			deck(gallery,Rect2(25.5,7,1.5,2.0),L.GALLERY,mat.wood_floor,0.45)
			railing(gallery,Vector3(25.5,3.6,7),Vector3(25.5,3.6,9))
		else:
			railing(gallery,a,b)
		if zone==0:
			railing(gallery,Vector3(0,L.GALLERY,21),b)
		Materials.compact(gallery,1400.0)
	stair(hall,Vector3(16.5,-0.6,13.5),Vector3(16.5,3.6,7.0),2.0,25)
	for at in [Vector2(7,7),Vector2(26,7),Vector2(7,21),Vector2(26,21),Vector2(27,1),Vector2(27,8)]:
		paired_column(hall,at,0.0,L.ROOF)
	_upper()
	add_child(binders)
	_ceiling(binders)
	Materials.compact(binders,1400.0)
	Materials.compact(hall,1400.0)


func hall_edge(parent: Node3D) -> void:
	railing(parent,Vector3(31.25,0,22.3),Vector3(36,0,22.3))
	railing(parent,Vector3(31.25,0,25.7),Vector3(36,0,25.7))
	railing(parent,Vector3(31.25,0,22.3),Vector3(31.25,0,25.7))


func deck(parent: Node3D,bounds: Rect2,top: float,surface: Material,thickness := 0.45) -> void:
	var center := bounds.get_center()
	Materials.solid(parent,body,Vector3(bounds.size.x,thickness,bounds.size.y),
		Vector3(center.x,top-thickness*0.5,center.y),surface)


func stair(parent: Node3D,low: Vector3,high: Vector3,width: float,steps: int,guard := true) -> void:
	var horizontal := Vector3(high.x-low.x,0.0,high.z-low.z)
	var along := horizontal.normalized()
	var across := Vector3.UP.cross(along)
	var yaw := atan2(along.x,along.z)
	var rise := (high.y-low.y)/steps
	var run := horizontal.length()/steps
	var ramp := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for endpoint in [low,high]:
		for side in [-1,1]:
			var edge: Vector3 = endpoint+across*width*0.5*side
			corners.append(edge)
			corners.append(edge-Vector3.UP*0.22)
	ramp.points = corners
	var shape := CollisionShape3D.new()
	shape.shape = ramp
	body.add_child(shape)
	for i in steps:
		var step := low.lerp(high,float(i+1)/steps)-along*run*0.5
		P.box(parent,Vector3(width,0.043,run+0.018),step-Vector3.UP*0.0215,mat.tread).rotation.y = yaw
		P.box(parent,Vector3(width-0.02,rise,0.048),step-along*(run*0.5-0.023)-Vector3.UP*(rise*0.5+0.027),mat.rail).rotation.y = yaw
	Materials.beam(parent,low-Vector3.UP*0.18,high-Vector3.UP*0.18,width-0.08,0.12,mat.rail)
	for side in [-1,1]:
		var edge: Vector3 = across*(width*0.5-0.045)*side
		Materials.beam(parent,low+edge-Vector3.UP*0.14,high+edge-Vector3.UP*0.14,0.12,0.32,mat.rail)
		if guard:
			railing(parent,low+edge,high+edge,true)


func railing(parent: Node3D,a: Vector3,b: Vector3,stair_rail := false) -> void:
	var run := Vector2(a.x-b.x,a.z-b.z).length()
	var bars := maxi(2,ceili(run/0.12))
	Materials.beam(parent,a+Vector3.UP*1.04,b+Vector3.UP*1.04,0.08,0.065,mat.rail)
	Materials.beam(parent,a+Vector3.UP*0.12,b+Vector3.UP*0.12,0.058,0.065,mat.rail)
	for index in range(bars+1):
		var at := a.lerp(b,float(index)/bars)
		var post := index==0 or index==bars or index%21==0
		var width := 0.085 if post else 0.032
		if Models.slot(parent,F,"Pfosten" if post else "Baluster",Transform3D(Basis(),at)):
			continue
		P.box(parent,Vector3(width,1.04,width),at+Vector3.UP*0.52,mat.rail)
		if post:
			P.ellipsoid(parent,Vector3.ONE*0.047,at+Vector3.UP*1.075,mat.bronze)
		else:
			P.box(parent,Vector3(0.045,0.13,0.045),at+Vector3.UP*0.48,mat.rail)
	if not stair_rail:
		var size := Vector3(absf(a.x-b.x)+0.05,1.04,absf(a.z-b.z)+0.05)
		P.solid_box(body,size,(a+b)*0.5+Vector3.UP*0.52)
	else:
		var direction := Vector3(b.x-a.x,0,b.z-a.z).normalized()
		var lateral := Vector3.UP.cross(direction)*0.035
		var vertices := PackedVector3Array()
		for endpoint in [a,b]:
			for side in [-1,1]:
				vertices.append(endpoint+lateral*side)
				vertices.append(endpoint+lateral*side+Vector3.UP*1.04)
		var side_wall := ConvexPolygonShape3D.new()
		side_wall.points = vertices
		var collider := CollisionShape3D.new()
		collider.shape = side_wall
		body.add_child(collider)


func paired_column(parent: Node3D,point: Vector2,floor: float,ceiling: float) -> void:
	for offset in [-0.45,0.45]:
		var at := Vector3(point.x+offset,floor,point.y)
		var height := ceiling-floor
		P.solid_box(body,Vector3(0.56,height,0.56),at+Vector3.UP*height*0.5)
		if Models.slot(parent,F,"Saeule",Transform3D(Basis.from_scale(Vector3(1,height/11.2,1)),at)):
			continue
		P.box(parent,Vector3(0.77,0.19,0.77),at+Vector3.UP*0.095,mat.rail)
		P.cylinder(parent,0.34,0.22,at+Vector3.UP*0.29,mat.bronze)
		P.taper(parent,0.248,0.275,height-0.68,1.0,at+Vector3.UP*height*0.5,mat.column)
		for y in [L.GALLERY-0.08,ceiling-0.34]:
			P.cylinder(parent,0.299,0.12,Vector3(at.x,y,at.z),mat.bronze)
		P.box(parent,Vector3(0.70,0.18,0.70),at+Vector3.UP*(height-0.12),mat.bronze)


func _gallery_trim(parent: Node3D,a: Vector3,b: Vector3) -> void:
	var inward := a.direction_to(b).cross(Vector3.UP)
	if absf(a.x-b.x)<0.01 and a.x<10.0:
		inward = Vector3.LEFT
	elif absf(a.x-b.x)<0.01:
		inward = Vector3.RIGHT
	else:
		inward = Vector3.FORWARD
	Materials.beam(parent,a-Vector3.UP*0.21,b-Vector3.UP*0.21,0.17,0.43,mat.rail)
	Materials.beam(parent,a-Vector3.UP*0.10,b-Vector3.UP*0.10,0.22,0.058,mat.oak)
	var length := a.distance_to(b)
	for i in range(1,ceili(length/0.25)):
		P.box(parent,Vector3(0.105,0.09,0.105),a.lerp(b,i*0.25/length)-Vector3.UP*0.36,mat.oak)
	for i in range(1,ceili(length/1.8)):
		var at := a.lerp(b,i*1.8/length)-Vector3.UP*0.52
		Materials.beam(parent,at,at+inward*2.85,0.19,0.33,mat.rail)
		if i%2==1:
			var support := at+inward*0.37
			P.cylinder(parent,0.16,support.y,support-Vector3.UP*support.y*0.5,mat.rail)
			Materials.beam(parent,support-Vector3.UP*0.74,support+inward*0.68,0.12,0.13,mat.rail)


func _upper() -> void:
	var upper := P.pivot(self,Vector3.ZERO)
	for rect in [Rect2(0,0,13,10),Rect2(13,0,7,5),Rect2(20,0,7,3.5),Rect2(0,10,6.1,4.8),Rect2(0,14.8,0.35,6.2)]:
		deck(upper,rect,L.DIRECTOR,mat.wood_floor)
	railing(upper,Vector3(6.1,7.2,10),Vector3(13,7.2,10))
	railing(upper,Vector3(13,7.2,10),Vector3(13,7.2,5))
	railing(upper,Vector3(13,7.2,5),Vector3(20,7.2,5))
	railing(upper,Vector3(20,7.2,5),Vector3(20,7.2,3.5))
	railing(upper,Vector3(20,7.2,3.5),Vector3(27,7.2,3.5))
	railing(upper,Vector3(6.1,7.2,10),Vector3(6.1,7.2,14.8))
	stair(upper,Vector3(1.28,3.6,19.1),Vector3(1.28,4.8,14.8),1.76,8)
	deck(upper,Rect2(0.4,13.6,3.68,1.2),4.8,mat.lino,0.32)
	railing(upper,Vector3(0.4,4.8,13.6),Vector3(4.08,4.8,13.6))
	stair(upper,Vector3(3.2,4.8,14.8),Vector3(3.2,6.0,19.1),1.76,8)
	deck(upper,Rect2(2.32,19.1,3.68,1.34),6.0,mat.lino,0.32)
	railing(upper,Vector3(2.32,6,20.44),Vector3(6,6,20.44))
	stair(upper,Vector3(5.12,6,19.1),Vector3(5.12,7.2,14.8),1.76,8)
	Materials.compact(upper,1400.0)


func _ceiling(parent: Node3D) -> void:
	for i in 5:
		var z := 6.0+i*3.5
		var a := Vector3(6.8,10.05,z)
		var b := Vector3(26.3,10.05,z)
		var crown := Vector3(16.55,11.38,z)
		Materials.beam(parent,a,b,0.30,0.35,mat.rail)
		Materials.beam(parent,a,crown,0.23,0.24,mat.rail)
		Materials.beam(parent,crown,b,0.23,0.24,mat.rail)
		for side in [-1,1]:
			var from := Vector3(16.55+side*7.0,10.02,z)
			Materials.beam(parent,from,Vector3(16.55+side*3.8,10.86,z),0.15,0.16,mat.oak)
			Materials.beam(parent,from+Vector3(-side*3.7,0,0),crown,0.15,0.16,mat.oak)
