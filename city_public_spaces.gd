extends RefCounted

const Props := preload("res://prop_mesh.gd")
var stone := Props.material("#b7ad99")
var wood := Props.material("#936645")
var iron := Props.material("#394c4c",0.5)
var foliage := Props.material("#537b49")
var water := Props.material("#519fac",0.25,0.18)
var spray := Props.material("#b8e4e6")
var court := Props.material("#975d49")
var white := Props.material("#f1e4cb")
var orange := Props.material("#d8562e")

func build(parent: Node3D, centre: Vector2, serial: int) -> void:
	var body := StaticBody3D.new()
	var kind: String = ["FountainSquare","BasketballCourt","PondGarden"][serial%3]
	body.name = "%s_%02d" % [kind,serial]
	body.set_meta("kind","park")
	body.position = Vector3(centre.x,0,centre.y)
	parent.add_child(body)
	match kind:
		"BasketballCourt":
			_basketball(body)
		"FountainSquare":
			Props.box(body,Vector3(27,0.08,19),Vector3.UP*0.04,stone)
			Props.cylinder(body,4.0,0.55,Vector3.UP*0.275,stone)
			Props.cylinder(body,3.7,0.06,Vector3.UP*0.56,water)
			var basin := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 4
			shape.height = 0.55
			basin.shape = shape
			basin.position.y = 0.275
			body.add_child(basin)
			Props.cylinder(body,0.55,1.55,Vector3.UP*1.1,stone)
			Props.taper(body,1.5,0.45,0.55,1,Vector3.UP*1.85,stone)
			Props.ellipsoid(body,Vector3(0.18,0.85,0.18),Vector3.UP*2.7,spray)
			for i in 8:
				var angle := TAU*i/8
				Props.ellipsoid(body,Vector3(0.08,0.78,0.08),Vector3(1.43*cos(angle),1.31,1.43*sin(angle)),spray)
		"PondGarden":
			Props.ellipsoid(body,Vector3(9,0.14,4.8),Vector3.ZERO,stone)
			Props.ellipsoid(body,Vector3(8.6,0.15,4.4),Vector3.ZERO,water)
			for side in [-1,1]:
				Props.box(body,Vector3(30,0.06,1.7),Vector3(0,0.03,side*7),stone)
				Props.box(body,Vector3(1.7,0.06,14),Vector3(side*14,0.03,0),stone)
	for side in [-1,1]:
		var p := Vector3(side*12,0,side*9.5)
		Props.cylinder(body,0.28,3.1,p+Vector3.UP*1.55,wood)
		Props.solid_box(body,Vector3(0.5,3.1,0.5),p+Vector3.UP*1.55)
		Props.ellipsoid(body,Vector3(2.6,2.9,2.3),p+Vector3.UP*4.2,foliage)
		var seat := Vector3(-side*6,0,side*9)
		_seat_marker(body,seat,0.0 if side==1 else PI)
		Props.box(body,Vector3(2.5,0.16,0.62),seat+Vector3.UP*0.52,wood)
		Props.box(body,Vector3(2.5,0.44,0.11),seat+Vector3(0,0.78,side*0.26),wood)
		for leg in [-1,1]:
			Props.box(body,Vector3(0.12,0.48,0.5),seat+Vector3(leg,0.24,0),iron)
		Props.solid_box(body,Vector3(2.5,0.65,0.62),seat+Vector3.UP*0.325)

func bridge_park(parent: Node3D, centre: Vector2) -> void:
	var park := StaticBody3D.new()
	park.name = "ViaductPark"
	park.set_meta("kind","park")
	park.position = Vector3(centre.x,0,centre.y)
	parent.add_child(park)
	var gravel := Props.material("#c5b495")
	Props.box(park,Vector3(38,0.06,2.4),Vector3.UP*0.03,gravel)
	Props.box(park,Vector3(2.4,0.06,34),Vector3.UP*0.031,gravel)
	Props.cylinder(park,4.6,0.09,Vector3.UP*0.045,stone)
	_playground(park)
	_plant_borders(park)
	_park_bench(park,Vector3(6,0,2.4),0)
	_park_bench(park,Vector3(13,0,3.8),0)
	_park_bench(park,Vector3(-6,0,-2.4),PI)
	_park_bench(park,Vector3(-11,0,5),PI/2)
	for side in [-1,1]:
		for z in [-10,10]:
			var p := Vector3(side*(12 if z<0 else 15),0,z)
			Props.cylinder(park,0.32,3.8,p+Vector3.UP*1.9,wood)
			Props.solid_box(park,Vector3(0.56,3.8,0.56),p+Vector3.UP*1.9)
			Props.ellipsoid(park,Vector3(3.1,3.4,2.8),p+Vector3.UP*4.8,foliage)


func _park_bench(park: StaticBody3D, at: Vector3, yaw: float) -> void:
	var bench := StaticBody3D.new()
	park.add_child(bench)
	bench.position = at
	bench.rotation.y = yaw
	_seat_marker(park,at,yaw+PI)
	for slat in 3:
		Props.box(bench,Vector3(2.35,0.09,0.15),Vector3(0,0.5,-0.17+slat*0.17),wood)
	for height in [0.74,0.93]:
		Props.box(bench,Vector3(2.35,0.15,0.09),Vector3(0,height,-0.22),wood)
	for side in [-1,1]:
		Props.box(bench,Vector3(0.10,0.92,0.10),Vector3(side*0.84,0.46,-0.23),iron)
		Props.box(bench,Vector3(0.10,0.48,0.10),Vector3(side*0.84,0.24,0.21),iron)
	Props.solid_box(bench,Vector3(2.35,0.54,0.53),Vector3.UP*0.27)
	Props.solid_box(bench,Vector3(2.35,0.5,0.10),Vector3(0,0.79,-0.22))


func _seat_marker(park: Node3D, at: Vector3, yaw: float) -> void:
	var seat := Marker3D.new()
	park.add_child(seat)
	seat.position = at
	seat.rotation.y = yaw
	seat.add_to_group("park_seat")


func _plant_borders(park: StaticBody3D) -> void:
	var leaf := Props.material("#678752")
	var bloom := Props.material("#ce9da5")
	for centre: Vector3 in [Vector3(-10,0,-13),Vector3(9,0,-12),Vector3(-10,0,12)]:
		for i in 5:
			var p := centre + Vector3((i-2)*1.8,0,0.7*sin(i*1.7))
			var h := 0.62+0.12*(i%3)
			Props.ellipsoid(park,Vector3(1.35,h,1.05),p+Vector3.UP*h,foliage if i%2 else leaf)
			for k in 3:
				Props.ellipsoid(park,Vector3(0.13,0.10,0.13),p+Vector3((k-1)*0.43,h*1.82,0.14*cos(k+i)),bloom)


func _playground(park: StaticBody3D) -> void:
	var play := StaticBody3D.new()
	play.name = "Playground"
	park.add_child(play)
	play.position = Vector3(8,0,9)
	var rubber := Props.material("#ab8065")
	var teal := Props.material("#478a87")
	var chute := Props.material("#e6b053",0.24)
	Props.box(play,Vector3(9,0.08,11),Vector3.UP*0.04,rubber)
	Props.box(play,Vector3(1.8,0.16,1.6),Vector3.UP*1.49,wood)
	Props.solid_box(play,Vector3(1.8,0.16,1.6),Vector3.UP*1.49)
	for side in [-1,1]:
		for z in [-0.69,0.69]:
			Props.box(play,Vector3(0.12,2.42,0.12),Vector3(side*0.82,1.21,z),teal)
		Props.box(play,Vector3(0.12,0.64,1.52),Vector3(side*0.82,2.10,0),teal)
	# The inclined bed and both lips share the same pitch, from the deck to the mat.
	var end_z := 4.5
	var run := end_z-0.8
	var rise := 1.43
	var pitch := atan2(rise,run)
	var length := Vector2(run,rise).length()
	var mid := Vector3(0,0.79,(0.8+end_z)/2)
	var bed := Props.box(play,Vector3(1.12,0.12,length),mid,chute)
	bed.rotation.x = pitch
	Props.solid_box(play,bed.mesh.size,mid).rotation.x = pitch
	for side in [-1,1]:
		var edge := Props.box(play,Vector3(0.09,0.20,length),mid+Vector3(side*0.56,0.10,0),chute)
		edge.rotation.x = pitch
	# Shallow steps make the slide reachable with the normal player controller.
	for i in 9:
		var top := 0.08+(i+1)*1.49/9
		var size := Vector3(1.18,top,0.33)
		var pos := Vector3(0,top/2,-0.8-(8.5-i)*0.33)
		Props.box(play,size,pos,wood)
	var stair_run := 9*0.33
	var stair_pitch := -atan2(1.49,stair_run)
	var stair_mid := Vector3(0,0.825,-0.8-stair_run/2)
	Props.solid_box(play,Vector3(1.18,0.10,Vector2(stair_run,1.49).length()),stair_mid-Basis(Vector3.RIGHT,stair_pitch).y*0.05).rotation.x = stair_pitch


func _ring(body: Node3D, p: Vector3, radius: float, thickness: float, mat: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius-thickness
	ring.outer_radius = radius+thickness
	ring.rings = 32
	ring.ring_segments = 6
	Props.piece(body,ring,p,mat)

func _basketball(body: Node3D) -> void:
	body.add_to_group("basketball_court")
	Props.box(body,Vector3(29,0.06,16),Vector3.UP*0.03,court)
	Props.solid_box(body,Vector3(29,0.06,16),Vector3.UP*0.03)
	Props.box(body,Vector3(0.1,0.02,15),Vector3.UP*0.07,white)
	_ring(body,Vector3.UP*0.08,1.8,0.055,white)
	for side in [-1,1]:
		Props.box(body,Vector3(28,0.02,0.1),Vector3(0,0.07,side*7.5),white)
		Props.box(body,Vector3(0.1,0.02,15),Vector3(side*14,0.07,0),white)
		Props.box(body,Vector3(0.1,0.02,4.9),Vector3(side*8.2,0.07,0),white)
		for edge in [-1,1]:
			Props.box(body,Vector3(5.8,0.02,0.1),Vector3(side*11.1,0.07,edge*2.45),white)
		var pole := Vector3(side*14.9,1.65,0)
		Props.box(body,Vector3(0.18,3.3,0.18),pole,iron)
		Props.solid_box(body,Vector3(0.18,3.3,0.18),pole)
		Props.box(body,Vector3(1.8,0.13,0.15),Vector3(side*14.1,3.3,0),iron)
		Props.box(body,Vector3(0.13,1.05,1.8),Vector3(side*13.2,3.48,0),white)
		Props.solid_box(body,Vector3(0.13,1.05,1.8),Vector3(side*13.2,3.48,0))
		_ring(body,Vector3(side*12.88,3.05,0),0.24,0.035,orange)
