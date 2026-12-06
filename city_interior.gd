extends RefCounted

const WOOD := ["#8a5940","#ae8055","#73523e","#b18c64"]
const FABRIC := ["#51736e","#a2604e","#637695","#a58545","#77596c"]
const INK := "#343c40"
const LINEN := "#eee3cb"
var room
var wood: String
var cloth: String
var seed_value: int
static var floor_finishes := {}
static var fabrics := {}
static var soft_mesh: SphereMesh


func furnish_upper(building, kind: String, left: float, partition: float, stair_edge: float,
		spans: Array[Vector2], height: float, seed_number: int) -> Array[Node3D]:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number % WOOD.size()]
	cloth = FABRIC[int(seed_number / 3) % FABRIC.size()]
	var doors: Array[Node3D] = []
	var wall := "#dbd8cb"
	var hall := (partition+stair_edge)/2
	var first := spans.front().x as float
	var last := spans.back().y as float
	box(Vector3(hall,0.015,(first+last)/2),Vector3(stair_edge-partition,0.025,last-first-0.18),"#79898a")
	var light := OmniLight3D.new()
	light.position = Vector3(hall,height-0.38,0)
	light.light_color = Color("#ffedcf")
	light.light_energy = 1.1
	light.omni_range = 9.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 14.0
	light.add_to_group("county_night_light")
	light.hide()
	room.add_child(light)
	for index in spans.size():
		var span := spans[index]
		var center := (span.x+span.y)/2
		var opening := 1.64
		var segment := (span.y-span.x-opening)/2
		box(Vector3((left+partition)/2,0.013,center),Vector3(partition-left-0.1,0.021,span.y-span.x-0.10),wood)
		for side in [-1,1]:
			box(Vector3(partition,height/2,center+side*(opening+segment)/2),
				Vector3(0.13,height,segment),wall,true)
		box(Vector3(partition,(height+2.25)/2,center),Vector3(0.13,height-2.25,opening),wall,true)
		doors.append(room.add_door(room,Vector3(partition,0.03,center),-PI/2,opening-0.025,2.24,room.get_meta("layout_epoch",0)))
		if index>0:
			box(Vector3((left+partition)/2,height/2,span.x),Vector3(partition-left,height,0.13),wall,true)
		box(Vector3(hall,height-0.15,center),Vector3(0.46,0.09,1.3),"#fff0c1")
		var furniture := Vector3(left+1.65,0,center-0.45)
		if kind == "office":
			if (seed_number+index)%3 == 0:
				dining(furniture)
			else:
				study(furniture)
		elif index == 0:
			bedroom(furniture,partition-left)
		else:
			lounge(furniture)
		if partition-left>5.5:
			_fixture(["closet","vase","safe"][posmod(seed_number+index,3)],Vector3(left+0.65,0.06,span.y-0.65),PI/2)
	return doors


func furnish(building, kind: String, w: float, d: float, h: float, seed_number: int) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number % WOOD.size()]
	cloth = FABRIC[(seed_number / 3) % FABRIC.size()]
	var mirror := -1 if seed_number % 2 else 1
	var x := w * 0.26 * mirror
	var z := d * (0.18 if seed_number % 4 < 2 else 0.26)
	if not floor_finishes.has(wood):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://interior_floor.gdshader")
		finish.set_shader_parameter("timber",Color(wood))
		floor_finishes[wood] = finish
	var flooring := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(w-0.32,d-0.32)
	flooring.mesh = floor_mesh
	flooring.material_override = floor_finishes[wood]
	flooring.position.y = 0.092
	room.add_child(flooring)
	# Flush ceiling fixture and a framed print on the inside of the rear wall.
	box(Vector3(0,h-0.12,0), Vector3(1.35,0.18,0.8), INK)
	box(Vector3(0,h-0.22,0), Vector3(1.17,0.04,0.65), "#ffebad")
	var ceiling_light := OmniLight3D.new()
	ceiling_light.position = Vector3(0,h-0.40,0)
	ceiling_light.light_color = Color("#ffedcf")
	ceiling_light.light_energy = 1.15
	ceiling_light.omni_range = minf(10.0, minf(w,d)*0.63)
	ceiling_light.distance_fade_enabled = true
	ceiling_light.distance_fade_begin = 14
	ceiling_light.distance_fade_length = 8
	ceiling_light.add_to_group("county_night_light")
	ceiling_light.visible = false
	room.add_child(ceiling_light)
	# Hang artwork on the solid left wall, clear of the street-facing glass.
	_fixture("painting",Vector3(-w/2+0.23,1.93,z),PI/2)
	var fixture_type: String = ["closet","vase","safe"][seed_number%3]
	if kind == "bank":
		fixture_type = "safe"
	_fixture(fixture_type,Vector3(w/2-0.68,0.10,d*0.34),-PI/2)
	if kind in ["house","villa","terrace","apartment","hotel"]:
		for side in [-1,1]:
			box(Vector3(side*(w/2-0.16),0.17,0),Vector3(0.08,0.16,d-0.28),LINEN)
		box(Vector3(0,0.17,-d/2+0.16),Vector3(w-0.3,0.16,0.08),LINEN)
		var bed := Vector3(x,0,-d/2+1.65)
		var bath := Vector3(-mirror*minf(2.35,w*0.25),0,-d/2+1.55)
		bedroom(bed, w)
		_bedroom_entry(bed, mirror)
		_washroom(bath)
		var kitchen_x := -mirror*(w/2-0.60)
		_kitchen_side(Vector3(kitchen_x,0,-0.36), mirror)
		room.set_meta("bed_waypoint", bed+Vector3(0,0.76,0))
		room.set_meta("bath_waypoint", bath+Vector3(-0.58,0.02,-0.16))
		room.set_meta("bed_entry", bed+Vector3(0,0.02,1.74))
		room.set_meta("bath_entry", bath+Vector3(-0.53,0.02,1.47))
		if kind != "hotel":
			_fixture("closet",Vector3(mirror*(w/2-0.60),0.10,-d*0.23),-mirror*PI/2)
			var extra := preload("res://property_profile.gd").extra_fixture(room.profile.difficulty)
			_fixture(extra,Vector3(mirror*(w/2-0.68),0.10,d*0.12),-mirror*PI/2)
		lounge(Vector3(-x,0,z))
		var pot := Vector3(-mirror*(w/2-0.70),0,d/2-0.7)
		box(pot+Vector3.UP*0.36,Vector3(0.52,0.52,0.52),wood,true)
		box(pot+Vector3.UP*0.86,Vector3(0.12,0.65,0.12),wood)
		box(pot+Vector3.UP*1.25,Vector3(0.64,0.72,0.54),"#537955")
		box(pot+Vector3(0.18,1.56,0),Vector3(0.41,0.45,0.39),"#74965b")
		match seed_number % 3:
			0: study(Vector3(x,0,z))
			1: dining(Vector3(x,0,z))
			2: bookcase(Vector3(x,0,z))
		if kind == "villa":
			box(Vector3(w/2-0.48,1.05,0),Vector3(0.6,2.0,2.8),"#48505a",true)
			box(Vector3(w/2-0.81,0.65,0),Vector3(0.08,0.65,1.5),"#bd6947")
	else:
		match kind:
			"office", "police", "bank":
				study(Vector3(w*0.28,0,0))
				lounge(Vector3(-w*0.27,0,d*0.27))
				bookcase(Vector3(w*0.26,0,-d*0.34))
				if kind == "office":
					for aisle in [-1,1]:
						study(Vector3(aisle*w*0.22,0,-d*0.20))
					dining(Vector3(-w*0.31,0,-d*0.37))
					box(Vector3(-w*0.18,1.12,-d*0.37),Vector3(0.10,2.1,3.8),"#adbcb9",true)
			"cafe":
				dining(Vector3(-w*0.27,0,d*0.17))
				dining(Vector3(w*0.27,0,d*0.17))
				kitchen(Vector3(w*0.26,0,-d*0.34))
				box(Vector3(-w*0.22,1.52,-d*0.23),Vector3(1.1,0.70,0.56),"#818b88")
				box(Vector3(-w*0.22,1.49,-d*0.23+0.29),Vector3(0.83,0.39,0.06),INK)
			"garage":
				var bench := Vector3(w*0.32,0,-d*0.33)
				box(bench+Vector3.UP*0.64,Vector3(2.5,1.08,0.85),"#9c493b",true)
				for drawer in 4:
					box(bench+Vector3(0,0.35+0.22*drawer,0.44),Vector3(2.0,0.045,0.05),LINEN)
				box(bench+Vector3(0,1.68,-0.41),Vector3(2.5,1.2,0.12),wood)
				for tool in 5:
					box(bench+Vector3(tool*0.32-0.7,1.78,-0.30),Vector3(0.10,0.4+0.04*tool,0.08),INK)
			"market":
				_grocery(w,d)
			"fuel":
				bookcase(Vector3(-w*0.29,0,d*0.23))
				box(Vector3(w*0.32,0.63,-d*0.33),Vector3(1.9,1.05,0.82),cloth,true)
				box(Vector3(w*0.32,1.64,-d*0.33),Vector3(1.9,1.04,0.82),LINEN,true)
				box(Vector3(w*0.32,1.66,-d*0.33+0.43),Vector3(1.55,0.81,0.06),"#72949c")
			"jeweler":
				for side in [-1,1]:
					for i in 3:
						box(Vector3(side*3.6+(i-1)*0.63,1.34,0),Vector3(0.35,0.09,0.29),INK)
						box(Vector3(side*3.6+(i-1)*0.63,1.44,0),Vector3(0.15,0.13,0.15),"#edcb79")


func _grocery(w: float,d: float) -> void:
	var packages := ["#b84d39","#f1b859","#58865c","#7c9aa4","#dbcfaa"]
	for aisle in [-1,1]:
		var x := float(aisle)*w*0.24
		var length := d*0.46
		box(Vector3(x,0.88,0),Vector3(0.14,1.70,length),INK,true)
		for tier in 3:
			var y := 0.30+tier*0.51
			box(Vector3(x,y,0),Vector3(1.05,0.09,length),LINEN,true)
			for side in [-1,1]:
				for n in 9:
					var z := (n-4)*length/10
					box(Vector3(x+side*0.29,y+0.20,z),Vector3(0.33,0.31,length/14),packages[posmod(n/2+tier+aisle,5)])
	var checkout := Vector3(w*0.30,0,d*0.34)
	box(checkout+Vector3.UP*0.56,Vector3(2.4,1.12,0.82),wood,true)
	box(checkout+Vector3.UP*1.14,Vector3(2.5,0.10,0.90),INK)
	box(checkout+Vector3(0.7,1.41,0),Vector3(0.50,0.44,0.15),"#536e71")


func box(p: Vector3, dims: Vector3, color: String, solid := false) -> void:
	room._box(p,dims,color,solid)


func cushion(p: Vector3, dims: Vector3, tint: String) -> void:
	if soft_mesh == null:
		soft_mesh = SphereMesh.new()
		soft_mesh.radial_segments = 12
		soft_mesh.rings = 6
	if not fabrics.has(tint):
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = Color(tint)
		fabric.roughness = 0.94
		fabrics[tint] = fabric
	var piece := MeshInstance3D.new()
	piece.mesh = soft_mesh
	piece.material_override = fabrics[tint]
	piece.position = p
	piece.scale = dims
	piece.visibility_range_end = 32
	room.add_child(piece)


func _washroom(p: Vector3) -> void:
	# Front opening has a full metre of clearance between the jamb and vanity.
	box(p+Vector3.UP*0.112,Vector3(2.35,0.025,2.65),"#a7b3ae")
	box(p+Vector3(0,1.27,-1.30),Vector3(2.35,2.38,0.11),"#d8d8ca",true)
	for side in [-1,1]:
		box(p+Vector3(side*1.16,1.27,0),Vector3(0.11,2.38,2.7),"#d8d8ca",true)
	box(p+Vector3(0.77,1.27,1.30),Vector3(0.86,2.38,0.11),"#d8d8ca",true)
	room.add_door(room, p+Vector3(-0.52,0.10,1.30), 0.0, 1.09, 2.12, room.get_meta("layout_epoch",0))
	box(p+Vector3(-0.59,0.45,-0.73),Vector3(0.60,0.65,0.81),LINEN,true)
	box(p+Vector3(-0.59,0.82,-1.03),Vector3(0.62,0.45,0.26),LINEN)
	box(p+Vector3(0.62,0.56,-0.74),Vector3(0.8,0.88,0.62),wood,true)
	box(p+Vector3(0.62,1.04,-0.74),Vector3(0.87,0.12,0.67),LINEN)
	box(p+Vector3(0.62,1.11,-0.74),Vector3(0.50,0.025,0.36),"#909d99")
	box(p+Vector3(0.62,1.65,-1.18),Vector3(0.74,0.8,0.05),"#b8cacf")


func bedroom(p: Vector3, width: float) -> void:
	box(p+Vector3.UP*0.33,Vector3(1.72,0.47,2.45),wood,true)
	box(p+Vector3.UP*0.65,Vector3(1.69,0.23,2.38),LINEN)
	box(p+Vector3(0,0.79,0.34),Vector3(1.71,0.09,1.55),cloth)
	for s in [-1,1]:
		cushion(p+Vector3(s*0.41,0.84,-0.79),Vector3(0.73,0.20,0.53),LINEN)
	# Padded headboard against the rear wall, with a bedside light and a side partition.
	var nightstand := p+Vector3(1.25,0,0)
	box(nightstand+Vector3(0,0.41,-0.75),Vector3(0.56,0.64,0.48),wood,true)
	box(nightstand+Vector3(0,0.89,-0.75),Vector3(0.07,0.36,0.07),INK)
	box(nightstand+Vector3(0,1.13,-0.75),Vector3(0.34,0.29,0.31),LINEN)
	var side := signf(p.x)
	box(p+Vector3(-side*1.36,1.21,-0.42),Vector3(0.12,2.25,2.5), "#d8ccba",true)
	box(p+Vector3(0,0.81,-1.28),Vector3(minf(width*0.34,2.0),1.38,0.15),"#c9b99b",true)


func _bedroom_entry(p: Vector3, mirror: int) -> void:
	box(p+Vector3(-mirror*1.36,1.23,1.02),Vector3(0.12,2.25,1.08),"#d8ccba",true)
	box(p+Vector3(mirror*0.87,1.23,1.50),Vector3(0.86,2.25,0.11),"#d8ccba",true)
	room.add_door(room, p+Vector3(-mirror*0.14,0.10,1.50), 0.0, 1.13, 2.12, room.get_meta("layout_epoch",0))


func _kitchen_side(p: Vector3, mirror: int) -> void:
	box(p+Vector3.UP*0.57,Vector3(0.79,0.96,2.2),wood,true)
	box(p+Vector3.UP*1.10,Vector3(0.89,0.10,2.2),LINEN)
	box(p+Vector3(0,1.16,-0.51),Vector3(0.53,0.028,0.66),INK)
	box(p+Vector3(0,1.16,0.45),Vector3(0.53,0.028,0.59),"#788f97")
	box(p+Vector3(-mirror*0.31,1.25,0.58),Vector3(0.08,0.31,0.08),INK)


func kitchen(p: Vector3) -> void:
	box(p+Vector3(0,1.22,-0.52),Vector3(2.94,2.25,0.12),"#d9d2b9",true)
	box(p+Vector3.UP*0.58,Vector3(2.8,0.94,0.85),wood,true)
	box(p+Vector3.UP*1.08,Vector3(2.92,0.10,0.95),LINEN)
	box(p+Vector3(-0.74,1.14,0),Vector3(0.72,0.025,0.53),"#788f97")
	box(p+Vector3(-0.74,1.29,-0.28),Vector3(0.08,0.34,0.08),INK)
	box(p+Vector3(0.76,1.14,0),Vector3(0.78,0.035,0.66),INK)
	for i in 3:
		box(p+Vector3(i*0.84-0.85,0.84,0.44),Vector3(0.32,0.06,0.05),INK)
	box(p+Vector3(0.12,1.8,-0.30),Vector3(2.65,0.74,0.4),wood)


func lounge(p: Vector3) -> void:
	box(p+Vector3.UP*0.105,Vector3(2.95,0.018,2.95),cloth)
	for s in [-1,1]:
		box(p+Vector3(s*1.32,0.117,0),Vector3(0.06,0.006,2.70),LINEN)
		box(p+Vector3(0,0.117,s*1.32),Vector3(2.70,0.006,0.06),LINEN)
	box(p+Vector3(0,0.43,-0.5),Vector3(2.36,0.64,0.90),cloth,true)
	box(p+Vector3(0,0.92,-0.92),Vector3(2.36,0.58,0.25),cloth)
	for s in [-1,1]:
		box(p+Vector3(s*1.06,0.78,-0.48),Vector3(0.22,0.39,0.86),cloth)
		cushion(p+Vector3(s*0.52,0.88,-0.69),Vector3(0.58,0.37,0.28),LINEN)
		box(p+Vector3(s*0.47,0.27,0.78),Vector3(0.09,0.35,0.40),INK,true)
	box(p+Vector3(0,0.49,0.78),Vector3(1.22,0.10,0.58),wood,true)
	box(p+Vector3(0.24,0.56,0.8),Vector3(0.28,0.05,0.21),LINEN)


func study(p: Vector3) -> void:
	box(p+Vector3.UP*0.86,Vector3(1.7,0.10,0.75),wood,true)
	for leg in [-1,1]:
		box(p+Vector3(leg*0.70,0.45,0),Vector3(0.09,0.74,0.60),INK,true)
	box(p+Vector3(0,1.13,-0.16),Vector3(0.14,0.46,0.12),INK)
	box(p+Vector3(0,1.40,-0.16),Vector3(0.98,0.55,0.09),INK)
	box(p+Vector3(0,1.4,-0.10),Vector3(0.86,0.43,0.025),"#72949c")
	box(p+Vector3(0,0.32,0.98),Vector3(0.13,0.41,0.13),INK,true)
	box(p+Vector3(0,0.52,0.98),Vector3(0.60,0.12,0.56),cloth,true)
	box(p+Vector3(0,0.83,1.22),Vector3(0.56,0.53,0.09),cloth)


func dining(p: Vector3) -> void:
	box(p+Vector3.UP*0.52,Vector3(0.41,0.85,0.41),INK,true)
	box(p+Vector3.UP*0.99,Vector3(1.6,0.12,0.95),wood,true)
	for s in [-1,1]:
		box(p+Vector3(0,0.46,s*0.86),Vector3(0.69,0.65,0.59),cloth,true)
		box(p+Vector3(0,0.96,s*1.11),Vector3(0.69,0.47,0.12),wood)
		box(p+Vector3(s*0.4,1.07,0),Vector3(0.32,0.03,0.29),LINEN)


func bookcase(p: Vector3) -> void:
	box(p+Vector3.UP*1.09,Vector3(2.0,1.95,0.45),wood,true)
	for row in 3:
		for i in 7:
			var height := 0.23+0.07*((i+row+seed_value)%4)
			box(p+Vector3(-0.78+i*0.25,0.24+row*0.58+height/2,0.24),Vector3(0.19,height,0.10),FABRIC[(seed_value+i+row)%FABRIC.size()])

func _fixture(kind: String, at: Vector3, yaw: float) -> void:
	var prop := preload("res://city_fixture.gd").new()
	prop.position = at
	prop.rotation.y = yaw
	room.add_child(prop)
	prop.build(kind,seed_value)
