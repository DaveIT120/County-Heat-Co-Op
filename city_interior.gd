extends RefCounted

const WOOD := ["#8a5940","#ae8055","#73523e","#b18c64"]
const FABRIC := ["#51736e","#a2604e","#637695","#a58545","#77596c"]
const INK := "#343c40"
const LINEN := "#eee3cb"
var room
var wood: String
var cloth: String
var seed_value: int


func furnish(building, kind: String, w: float, d: float, h: float, seed_number: int) -> void:
	room = building
	seed_value = seed_number
	wood = WOOD[seed_number % WOOD.size()]
	cloth = FABRIC[(seed_number / 3) % FABRIC.size()]
	var mirror := -1 if seed_number % 2 else 1
	var x := w * 0.26 * mirror
	var z := d * 0.22 * (-1 if seed_number % 4 < 2 else 1)
	box(Vector3(0,0.088,0), Vector3(w-0.32,0.012,d-0.32), wood)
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
	room.add_child(ceiling_light)
	box(Vector3(x,2.1,-d/2+0.18), Vector3(1.66,1.04,0.10), INK)
	box(Vector3(x,2.1,-d/2+0.24), Vector3(1.49,0.87,0.03), cloth)
	box(Vector3(x+0.24,2.22,-d/2+0.27), Vector3(0.52,0.23,0.03), LINEN)
	if kind in ["house","villa","terrace","apartment"]:
		# Staggered board joints give the floors a readable scale from first person.
		for plank in range(1, ceili(w / 0.5)):
			var px := -w/2 + plank*0.5
			box(Vector3(px,0.096,0),Vector3(0.012,0.004,d-0.34),"#674f41")
			var joint := fposmod(plank*1.7 + seed_number,3.8) - 1.9
			box(Vector3(px-0.24,0.096,joint),Vector3(0.47,0.004,0.014),"#674f41")
		for side in [-1,1]:
			var wx: float = side*(w/2-0.18)
			box(Vector3(wx,1.9,0),Vector3(0.08,1.44,d*0.45),LINEN)
			box(Vector3(wx-side*0.05,1.9,0),Vector3(0.04,1.31,d*0.42),"#94b7bb")
			box(Vector3(wx-side*0.09,1.9,0),Vector3(0.08,1.36,0.09),wood)
			box(Vector3(wx-side*0.12,1.15,0),Vector3(0.27,0.10,d*0.46),wood)
			for end in [-1,1]:
				box(Vector3(wx-side*0.14,1.9,end*d*0.20),Vector3(0.13,1.68,d*0.07),cloth)
		bedroom(Vector3(x,0,-z), w)
		kitchen(Vector3(-x,0,-z))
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
			"market", "fuel":
				bookcase(Vector3(-w*0.29,0,d*0.23))
				box(Vector3(w*0.32,0.63,-d*0.33),Vector3(1.9,1.05,0.82),cloth,true)
				box(Vector3(w*0.32,1.64,-d*0.33),Vector3(1.9,1.04,0.82),LINEN,true)
				box(Vector3(w*0.32,1.66,-d*0.33+0.43),Vector3(1.55,0.81,0.06),"#72949c")
			"jeweler":
				for side in [-1,1]:
					for i in 3:
						box(Vector3(side*3.6+(i-1)*0.63,1.34,0),Vector3(0.35,0.09,0.29),INK)
						box(Vector3(side*3.6+(i-1)*0.63,1.44,0),Vector3(0.15,0.13,0.15),"#edcb79")


func box(p: Vector3, dims: Vector3, color: String, solid := false) -> void:
	room._box(p,dims,color,solid)


func bedroom(p: Vector3, width: float) -> void:
	box(p+Vector3.UP*0.33,Vector3(1.72,0.47,2.45),wood,true)
	box(p+Vector3.UP*0.65,Vector3(1.69,0.23,2.38),LINEN)
	box(p+Vector3(0,0.79,0.34),Vector3(1.71,0.09,1.55),cloth)
	for s in [-1,1]:
		box(p+Vector3(s*0.41,0.83,-0.79),Vector3(0.70,0.16,0.48),LINEN)
	# Partial divider shelters the bed while leaving the central aisle open.
	box(p+Vector3(0,1.32,-1.45),Vector3(minf(width*0.34,4.2),2.48,0.15),"#c9b99b",true)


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
		box(p+Vector3(s*0.52,0.84,-0.69),Vector3(0.49,0.26,0.24),LINEN)
	box(p+Vector3(0,0.33,0.78),Vector3(1.22,0.42,0.58),wood,true)
	box(p+Vector3(0.24,0.56,0.8),Vector3(0.28,0.05,0.21),LINEN)


func study(p: Vector3) -> void:
	box(p+Vector3.UP*0.51,Vector3(1.7,0.8,0.75),wood,true)
	box(p+Vector3(0,1.13,-0.16),Vector3(0.14,0.46,0.12),INK)
	box(p+Vector3(0,1.40,-0.16),Vector3(0.98,0.55,0.09),INK)
	box(p+Vector3(0,1.4,-0.10),Vector3(0.86,0.43,0.025),"#72949c")
	box(p+Vector3(0,0.43,0.98),Vector3(0.62,0.6,0.62),cloth,true)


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
