extends RefCounted
## Was in den Gassen herumsteht (tools/city/make_alleys.py legt fest, was wo). Alles sind farbige Würfel, die in die
## vorhandenen Kachel-Aufrufe von city_infill.gd wandern: kein Knoten und kein zusätzlicher Aufruf je Ding.
## x läuft an der Wand entlang, z von der Wand weg.

const FILE := "res://assets/alleys.json"
const ART := "res://assets/alley_art.png"
enum { SACK, DUMPSTER, BINS, PALLETS, CRATES, SOFA, MATTRESS, SHELTER, CART, BIKE, POTS, BARREL, LITTER, FRIDGE, BENCH, TIRES, SITE, BOXES, VENDING, LADDER, CAT, POWER, TABLE, PLANKS, STAIRS }
## Große Dinge halten auf: Mitte, Größe
const SOLID := {DUMPSTER:[Vector3(0,0.62,0.62),Vector3(1.9,1.24,1.1)],PALLETS:[Vector3(0,0.35,0.62),Vector3(1.2,0.7,1.0)],SOFA:[Vector3(0,0.4,0.52),Vector3(1.9,0.8,0.85)],
	FRIDGE:[Vector3(0,0.8,0.42),Vector3(0.72,1.6,0.7)],VENDING:[Vector3(0,0.95,0.45),Vector3(1.0,1.9,0.8)],SITE:[Vector3(0,0.45,0.7),Vector3(1.5,0.9,0.8)],BENCH:[Vector3(0,0.24,0.42),Vector3(1.6,0.48,0.42)],
	CRATES:[Vector3(0,0.2,0.4),Vector3(0.9,0.4,0.5)],TABLE:[Vector3(0,0.36,0.75),Vector3(0.8,0.72,0.8)]}
const BAG := ["#23262a","#2c3a2f","#31353c","#3b4b5e"]
const PLASTIC := ["#3f6b4a","#2f5d86","#a33a32","#c39a2f","#565c60"]
const CARTON := ["#a98256","#b8915f","#8f6c45","#c2a071"]
const WOOD := ["#8a6b45","#9c7b50","#765a3a","#a98a5e"]
const POT := ["#a2593c","#8b4a33","#c07a4e","#6d7477","#3f5f6b"]
const LEAF := ["#4d7a44","#5f8f4a","#3f6a3c","#7a9a4f"]
const BLOOM := ["#d9566b","#e8c14a","#b46cc4","#e07f3e","#f0ece0"]
const FABRIC := ["#7a4a3c","#4c5a6b","#6b6b4a","#8a4f5a","#5a4a6a"]
const JUNK := ["#c9473b","#3f8fc0","#e0c04a","#e8e4d8","#5a9a5a"]


## Teile als [Ort, Größe, Farbe, Drehung]
static func parts(kind: int, seed_value: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value*97+kind
	var out := []
	var put := func(at: Vector3, size: Vector3, tint: Variant, turn := Vector3.ZERO) -> void:
		out.append([at,size,(tint if tint is Color else Color(tint)).srgb_to_linear(),turn])
	var any := func(list: Array) -> Color:
		return Color(list[r.randi()%list.size()]).darkened(r.randf()*0.14)
	match kind:
		SACK:
			for i in r.randi_range(2,5):
				var s := r.randf_range(0.34,0.52)
				var at := Vector3(r.randf_range(-0.7,0.7),s*0.42,r.randf_range(0.28,0.72))
				var tint: Color = any.call(BAG)
				var turn := Vector3(r.randf_range(-0.12,0.12),r.randf()*TAU,r.randf_range(-0.15,0.15))
				put.call(at,Vector3(s,s*0.84,s*0.9),tint,turn)
				put.call(at+Vector3.UP*s*0.52,Vector3(s*0.36,s*0.24,s*0.34),tint.lightened(0.07),turn)
		DUMPSTER:
			var tint: Color = any.call(PLASTIC)
			put.call(Vector3(0,0.60,0.62),Vector3(1.86,0.96,1.04),tint)
			put.call(Vector3(0,1.14,0.62),Vector3(1.96,0.10,1.14),tint.darkened(0.35),Vector3(-0.05 if r.randf()<0.5 else 0.16,0,0))
			for x in [-0.95,0.95]:
				put.call(Vector3(x,0.72,0.62),Vector3(0.10,0.10,0.9),tint.darkened(0.45))
				for z in [0.26,0.98]:
					put.call(Vector3(x*0.82,0.07,z),Vector3(0.09,0.14,0.14),"#1b1c1e")
			put.call(Vector3(0.3,0.66,1.15),Vector3(0.5,0.3,0.01),"#d8d2c0")
			if r.randf()<0.6:
				put.call(Vector3(r.randf_range(-1.3,1.3),0.18,1.35),Vector3(0.44,0.36,0.4),any.call(BAG),Vector3(0,r.randf()*3.0,0))
		BINS:
			var count := r.randi_range(2,3)
			for i in count:
				var tint: Color = any.call(["#3a3f42","#2f5d86","#3f6b4a","#b8963a"])
				var x := (i-(count-1)*0.5)*0.66+r.randf_range(-0.03,0.03)
				var turn := Vector3(0,r.randf_range(-0.16,0.16),0)
				put.call(Vector3(x,0.52,0.42),Vector3(0.52,0.92,0.56),tint,turn)
				put.call(Vector3(x,1.01,0.44),Vector3(0.58,0.08,0.64),tint.darkened(0.25),turn+Vector3(r.randf_range(-0.05,0.10),0,0))
				put.call(Vector3(x,0.10,0.16),Vector3(0.50,0.19,0.10),"#1b1c1e",turn)
		PALLETS:
			var turn := 0.0
			for i in r.randi_range(2,5):
				turn = r.randf_range(-0.08,0.08)
				var tint: Color = any.call(WOOD)
				put.call(Vector3(0,0.125+i*0.145,0.62),Vector3(1.18,0.03,0.96),tint,Vector3(0,turn,0))
				for z in [0.22,0.62,1.02]:
					put.call(Vector3(0,0.065+i*0.145,z),Vector3(1.16,0.09,0.09),tint.darkened(0.25),Vector3(0,turn,0))
			if r.randf()<0.5:
				put.call(Vector3(0.75,0.55,0.14),Vector3(1.1,1.1,0.12),any.call(WOOD),Vector3(-0.16,0.1,0))
		CRATES:
			# Getränkekisten: oben drauf wird gern gesessen.
			var tint: Color = any.call(PLASTIC)
			for i in r.randi_range(2,4):
				var x := -0.24+float(i%2)*0.48
				var y := 0.17+float(i/2)*0.34
				put.call(Vector3(x,y,0.40),Vector3(0.44,0.32,0.34),tint if r.randf()<0.7 else any.call(PLASTIC),Vector3(0,r.randf_range(-0.10,0.10),0))
				put.call(Vector3(x,y+0.02,0.575),Vector3(0.18,0.07,0.012),"#e4ddc8")
			for i in r.randi_range(0,3):
				put.call(Vector3(r.randf_range(0.55,0.8),0.12,r.randf_range(0.2,0.7)),Vector3(0.075,0.24,0.075),any.call(["#3e6b3a","#6b4423"]))
		SOFA:
			var tint: Color = any.call(FABRIC)
			put.call(Vector3(0,0.24,0.55),Vector3(1.84,0.30,0.78),tint)
			put.call(Vector3(0,0.58,0.22),Vector3(1.84,0.56,0.20),tint.darkened(0.12),Vector3(-0.10,0,0))
			for x in [-0.86,0.86]:
				put.call(Vector3(x,0.42,0.54),Vector3(0.18,0.42,0.80),tint.darkened(0.2))
			put.call(Vector3(-0.38,0.43,0.58),Vector3(0.72,0.12,0.66),tint.lightened(0.10),Vector3(0,0.03,0.02))
			put.call(Vector3(0.42,0.41,0.62),Vector3(0.70,0.12,0.66),tint.lightened(0.05),Vector3(0.05,-0.12,-0.05))
			put.call(Vector3(0.55,0.49,0.45),Vector3(0.22,0.02,0.16),"#d9c89a",Vector3(0,0.5,0))
		MATTRESS:
			var tint: Color = any.call(["#cfc6b0","#b9b3a4","#a8b2b8"])
			if r.randf()<0.5:
				put.call(Vector3(0,0.88,0.20),Vector3(0.92,1.76,0.17),tint,Vector3(-0.12,0,0.03))
				for y in [0.4,0.9,1.4]:
					put.call(Vector3(0,y,0.30-y*0.06),Vector3(0.93,0.02,0.02),tint.darkened(0.2),Vector3(-0.12,0,0.03))
			else:
				put.call(Vector3(0,0.09,0.62),Vector3(1.84,0.17,0.88),tint,Vector3(0,r.randf_range(-0.1,0.1),0))
				put.call(Vector3(0.35,0.20,0.62),Vector3(1.0,0.06,0.90),any.call(FABRIC),Vector3(0,0.12,0.04))
				put.call(Vector3(-0.68,0.23,0.60),Vector3(0.34,0.11,0.52),"#d8d2c4",Vector3(0,0.2,0))
		SHELTER:
			# Lager aus Pappe und Plane
			var tarp: Color = any.call(["#2f5d86","#4d6a44","#8a4f3a","#55585c"])
			put.call(Vector3(0,0.035,0.72),Vector3(2.0,0.05,1.1),any.call(CARTON))
			put.call(Vector3(0,1.02,0.66),Vector3(2.1,0.03,1.34),tarp,Vector3(0.52,0,0))
			put.call(Vector3(-1.02,0.42,0.62),Vector3(0.04,0.84,1.0),any.call(CARTON),Vector3(0,0,0.05))
			for x in [-0.98,0.98]:
				put.call(Vector3(x,0.36,1.22),Vector3(0.05,0.72,0.05),any.call(WOOD))
			put.call(Vector3(-0.25,0.12,0.60),Vector3(1.3,0.13,0.58),any.call(FABRIC),Vector3(0,0.06,0))
			put.call(Vector3(-0.80,0.16,0.60),Vector3(0.30,0.14,0.44),"#b8b2a2",Vector3(0,0.3,0))
			put.call(Vector3(0.80,0.17,0.95),Vector3(0.32,0.32,0.30),any.call(CARTON),Vector3(0,0.4,0))
			put.call(Vector3(1.25,0.05,1.25),Vector3(0.12,0.10,0.12),"#d8d2c0")
		CART:
			var steel := Color("#9aa3a8")
			var turn := Vector3(0,r.randf_range(-0.6,0.6),0)
			var basis := Basis.from_euler(turn)
			for part in [[Vector3(0,0.60,0),Vector3(0.86,0.03,0.50)],[Vector3(0,0.78,0.24),Vector3(0.88,0.36,0.02)],[Vector3(0,0.78,-0.24),Vector3(0.88,0.36,0.02)],[Vector3(0.43,0.78,0),Vector3(0.02,0.36,0.48)],[Vector3(-0.43,0.80,0),Vector3(0.02,0.40,0.48)],[Vector3(-0.52,1.02,0),Vector3(0.04,0.04,0.52)],[Vector3(0,0.16,0),Vector3(0.70,0.03,0.40)],[Vector3(-0.36,0.38,0.2),Vector3(0.03,0.46,0.03)],[Vector3(-0.36,0.38,-0.2),Vector3(0.03,0.46,0.03)]]:
				put.call(Vector3(0,0,0.62)+basis*part[0],part[1],steel,turn)
			for x in [-0.32,0.32]:
				for z in [-0.18,0.18]:
					put.call(Vector3(0,0,0.62)+basis*Vector3(x,0.06,z),Vector3(0.10,0.12,0.04),"#1b1c1e",turn)
			for i in r.randi_range(1,4):
				put.call(Vector3(0,0,0.62)+basis*Vector3(r.randf_range(-0.28,0.28),0.76,r.randf_range(-0.10,0.10)),Vector3(0.30,0.28,0.28),any.call(BAG+FABRIC),turn+Vector3(0,r.randf(),0.1))
		BIKE:
			for i in r.randi_range(1,2):
				var tint: Color = any.call(["#a33a32","#2f5d86","#3f6b4a","#24282b","#c39a2f","#d8d2c4"])
				var z := 0.20+i*0.34
				var x := r.randf_range(-0.12,0.12)
				var tilt := Vector3(-0.16,0,0)
				for side in [-0.52,0.52]:
					for turn in 4:
						# Reifen: vier gekreuzte Balken geben ein Achteck
						var a := PI*0.25*turn
						for end in [-1,1]:
							put.call(Vector3(x+side+cos(a)*0.29*end,0.33+sin(a)*0.29*end,z),Vector3(0.035,0.25,0.035),"#1b1c1e",tilt+Vector3(0,0,a))
				for bar in [[Vector3(0,0.62,0),Vector3(0.58,0.035,0.035),0.06],[Vector3(-0.10,0.46,0),Vector3(0.035,0.46,0.035),0.28],[Vector3(0.18,0.46,0),Vector3(0.62,0.035,0.035),0.75],[Vector3(0.44,0.56,0),Vector3(0.035,0.56,0.035),0.25],[Vector3(-0.34,0.36,0),Vector3(0.40,0.028,0.028),0.0]]:
					put.call(Vector3(x,0,z)+bar[0],bar[1],tint,tilt+Vector3(0,0,bar[2]))
				put.call(Vector3(x-0.20,0.76,z),Vector3(0.24,0.06,0.13),"#1b1c1e",tilt)
				put.call(Vector3(x+0.37,0.88,z),Vector3(0.04,0.04,0.46),"#3a3f42",tilt)
		POTS:
			for i in r.randi_range(2,5):
				var s := r.randf_range(0.18,0.42)
				var at := Vector3(-0.72+i*0.36+r.randf_range(-0.05,0.05),0,r.randf_range(0.24,0.42))
				put.call(at+Vector3.UP*s*0.4,Vector3(s,s*0.8,s),any.call(POT),Vector3(0,r.randf()*0.4,0))
				var green: Color = any.call(LEAF)
				var tall := s*r.randf_range(0.8,2.3)
				put.call(at+Vector3.UP*(s*0.8+tall*0.45),Vector3(s*0.8,tall,s*0.8),green,Vector3(0,r.randf()*1.5,0))
				put.call(at+Vector3.UP*(s*0.8+tall*0.6),Vector3(s*1.12,tall*0.5,s*1.0),green.lightened(0.09),Vector3(0.1,r.randf()*1.5,0.1))
				if r.randf()<0.55:
					for k in 3:
						put.call(at+Vector3(r.randf_range(-0.12,0.12),s*0.8+tall*r.randf_range(0.7,1.0),r.randf_range(0.0,0.14)),Vector3.ONE*0.07,any.call(BLOOM))
		BARREL:
			# Eckige Tonne: Asche oder Glut
			put.call(Vector3(0,0.44,0.72),Vector3(0.56,0.86,0.56),any.call(["#6b4a34","#4a5358","#7a3f2c"]))
			for y in [0.24,0.64]:
				put.call(Vector3(0,y,0.72),Vector3(0.59,0.045,0.59),"#3a2f28")
			put.call(Vector3(0,0.875,0.72),Vector3(0.48,0.02,0.48),"#17130f")
			for i in 3:
				put.call(Vector3(r.randf_range(-0.12,0.12),0.95,0.72+r.randf_range(-0.12,0.12)),Vector3(0.05,0.34,0.05),"#3b2a1c",Vector3(r.randf_range(-0.6,0.6),0,r.randf_range(-0.6,0.6)))
		LITTER:
			for i in r.randi_range(5,11):
				var at := Vector3(r.randf_range(-1.1,1.1),0.02,r.randf_range(0.1,1.5))
				match r.randi()%4:
					0: put.call(at+Vector3.UP*0.03,Vector3(0.24,0.07,0.07),any.call(["#3e6b3a","#6b4423","#9fb8b0"]),Vector3(0,r.randf()*TAU,0))
					1: put.call(at,Vector3(0.21,0.012,0.29),"#d8d4c8",Vector3(0,r.randf()*TAU,0.04))
					2: put.call(at+Vector3.UP*0.035,Vector3(0.07,0.12,0.07),any.call(JUNK),Vector3(1.57,r.randf()*TAU,0))
					3: put.call(at+Vector3.UP*0.03,Vector3(0.13,0.09,0.12),any.call(CARTON),Vector3(0.2,r.randf()*TAU,0.1))
		FRIDGE:
			var tint: Color = any.call(["#d8d6cc","#b9c4c2","#c9b89a"])
			put.call(Vector3(0,0.80,0.42),Vector3(0.68,1.58,0.62),tint)
			put.call(Vector3(-0.44,0.80,0.92),Vector3(0.50,1.52,0.06),tint.darkened(0.08),Vector3(0,-0.9,0))
			for y in [0.4,0.8,1.2]:
				put.call(Vector3(0,y,0.72),Vector3(0.58,0.02,0.03),"#8d9698")
			put.call(Vector3(0,0.82,0.735),Vector3(0.56,1.40,0.01),"#3f474a")
			if r.randf()<0.5:
				put.call(Vector3(0.78,0.24,0.44),Vector3(0.58,0.46,0.46),"#33302e",Vector3(0,0.3,0))
				put.call(Vector3(0.72,0.26,0.68),Vector3(0.40,0.32,0.02),"#5d6f78",Vector3(0,0.3,0))
		BENCH:
			var tint: Color = any.call(WOOD)
			put.call(Vector3(0,0.45,0.42),Vector3(1.6,0.06,0.40),tint)
			put.call(Vector3(0,0.78,0.18),Vector3(1.6,0.32,0.05),tint,Vector3(-0.12,0,0))
			for x in [-0.62,0.62]:
				put.call(Vector3(x,0.22,0.42),Vector3(0.07,0.44,0.36),"#33383b")
		TIRES:
			for i in r.randi_range(3,7):
				var pile := i/4
				var at := Vector3(-0.35+pile*0.80,0.11+(i%4)*0.21,0.42)
				var turn := Vector3(0,r.randf()*0.5,0)
				var dark := Color("#1d1e20").lightened(r.randf()*0.06)
				put.call(at,Vector3(0.66,0.19,0.66),dark,turn)
				put.call(at+Vector3.UP*0.098,Vector3(0.34,0.006,0.34),"#0d0d0e",turn)
			if r.randf()<0.6:
				put.call(Vector3(0.98,0.32,0.14),Vector3(0.64,0.64,0.18),"#1d1e20",Vector3(-0.2,0,0.3))
		SITE:
			for i in 3:
				put.call(Vector3(-0.35,0.10+i*0.17,0.72),Vector3(0.62,0.16,0.42),"#c8c2b2",Vector3(0,r.randf_range(-0.1,0.1),0))
			put.call(Vector3(0.45,0.26,0.75),Vector3(0.60,0.10,0.86),"#7d8486",Vector3(0.25,0.2,0))
			put.call(Vector3(0.45,0.42,0.75),Vector3(0.44,0.18,0.5),"#a89a80",Vector3(0.2,0.2,0.1))
			for x in [-1.05,1.05]:
				put.call(Vector3(x,0.45,1.15),Vector3(0.07,0.90,0.07),"#d8d2c4")
			for i in 5:
				put.call(Vector3(-0.84+i*0.42,0.78,1.15),Vector3(0.42,0.18,0.03),"#c9473b" if i%2==0 else "#efe9dc")
		BOXES:
			for i in r.randi_range(3,7):
				var s := Vector3(r.randf_range(0.34,0.58),r.randf_range(0.26,0.44),r.randf_range(0.32,0.5))
				var level := i/3
				var tint: Color = any.call(CARTON)
				var at := Vector3(-0.55+(i%3)*0.52,s.y*0.5+level*0.40,0.38+r.randf_range(-0.05,0.08))
				var turn := Vector3(0,r.randf_range(-0.25,0.25),0)
				put.call(at,s,tint,turn)
				put.call(at+Vector3.UP*(s.y*0.5+0.003),Vector3(s.x*0.14,0.008,s.z*1.01),tint.lightened(0.22),turn)
		VENDING:
			var tint: Color = any.call(["#a33a32","#2f5d86","#c39a2f"])
			put.call(Vector3(0,0.95,0.45),Vector3(0.98,1.88,0.76),tint)
			put.call(Vector3(-0.12,1.14,0.84),Vector3(0.62,1.14,0.02),"#1c2a33")
			for y in 4:
				for x in 3:
					put.call(Vector3(-0.32+x*0.20,0.72+y*0.27,0.856),Vector3(0.09,0.17,0.02),any.call(JUNK))
			put.call(Vector3(0.36,1.22,0.84),Vector3(0.14,0.34,0.03),"#d8d2c4")
			put.call(Vector3(-0.10,0.36,0.84),Vector3(0.58,0.18,0.03),"#17191a")
		LADDER:
			var tint: Color = any.call(["#b0b6b8","#9c7b50"])
			var lean := Vector3(-0.20,0,0)
			for x in [-0.20,0.20]:
				put.call(Vector3(x,1.42,0.34),Vector3(0.05,2.9,0.05),tint,lean)
			for i in 8:
				put.call(Vector3(0,0.26+i*0.34,0.34-(0.26+i*0.34-1.42)*0.20),Vector3(0.40,0.035,0.035),tint)
			put.call(Vector3(0.62,0.15,0.4),Vector3(0.26,0.30,0.26),any.call(JUNK))
		CAT:
			var fur: Color = any.call(["#24211f","#c98a4a","#8d8a84","#efe9dc"])
			var x := r.randf_range(-0.4,0.4)
			put.call(Vector3(x,0.14,0.55),Vector3(0.17,0.20,0.36),fur)
			put.call(Vector3(x,0.32,0.72),Vector3(0.17,0.16,0.16),fur.lightened(0.03))
			for side in [-0.055,0.055]:
				put.call(Vector3(x+side,0.42,0.72),Vector3(0.045,0.07,0.03),fur.darkened(0.15))
				put.call(Vector3(x+side*0.8,0.335,0.803),Vector3(0.026,0.026,0.006),"#b8d44a")
			put.call(Vector3(x+0.13,0.05,0.36),Vector3(0.24,0.05,0.05),fur,Vector3(0,0.6,0))
			put.call(Vector3(x-0.38,0.03,0.62),Vector3(0.20,0.06,0.20),"#3f8fc0")
			put.call(Vector3(x-0.38,0.055,0.62),Vector3(0.15,0.03,0.15),"#8a5a3a")
		POWER:
			put.call(Vector3(0,1.15,0.13),Vector3(0.70,1.0,0.24),"#8d989b")
			put.call(Vector3(0.24,1.15,0.262),Vector3(0.05,0.14,0.02),"#33383b")
			put.call(Vector3(-0.10,1.36,0.258),Vector3(0.16,0.15,0.01),"#e0b63a")
			for x in [-0.22,0.0,0.22]:
				put.call(Vector3(x,2.6,0.07),Vector3(0.05,1.9,0.05),"#4a5053")
			put.call(Vector3(0,0.33,0.07),Vector3(0.05,0.66,0.05),"#4a5053")
		TABLE:
			var tint: Color = any.call(["#efe9dc","#8a6b45","#3f6b4a"])
			put.call(Vector3(0,0.71,0.75),Vector3(0.78,0.04,0.78),tint)
			put.call(Vector3(0,0.36,0.75),Vector3(0.08,0.70,0.08),tint.darkened(0.3))
			put.call(Vector3(0,0.03,0.75),Vector3(0.44,0.05,0.44),tint.darkened(0.3))
			for side in [-1,1]:
				put.call(Vector3(side*0.78,0.43,0.75),Vector3(0.40,0.05,0.40),tint)
				put.call(Vector3(side*0.97,0.70,0.75),Vector3(0.04,0.50,0.40),tint)
				for z in [0.58,0.92]:
					put.call(Vector3(side*0.78,0.21,z),Vector3(0.34,0.42,0.035),tint.darkened(0.2))
			for i in 2:
				put.call(Vector3(-0.15+i*0.3,0.78,0.72),Vector3(0.07,0.10,0.07),any.call(JUNK))
		PLANKS:
			for i in r.randi_range(4,7):
				put.call(Vector3(-0.5+i*0.17,0.90,0.18+r.randf()*0.06),Vector3(0.14,r.randf_range(1.5,2.0),0.03),any.call(WOOD),Vector3(-0.13,0,r.randf_range(-0.09,0.09)))
			for i in r.randi_range(1,3):
				put.call(Vector3(r.randf_range(-0.4,0.6),0.03+i*0.03,0.72+r.randf_range(-0.1,0.1)),Vector3(1.4,0.03,0.14),any.call(WOOD),Vector3(0,r.randf_range(-0.2,0.2),0))
		STAIRS:
			# Kellerabgang mit Geländer
			put.call(Vector3(0,0.01,0.62),Vector3(1.3,0.02,1.0),"#2b2a28")
			for i in 4:
				put.call(Vector3(-0.42+i*0.27,0.03-i*0.004,0.62),Vector3(0.05,0.03,0.94),"#8b877c")
			for x in [-0.66,0.0,0.66]:
				put.call(Vector3(x,0.48,1.14),Vector3(0.045,0.96,0.045),"#24282b")
			for y in [0.50,0.94]:
				put.call(Vector3(0,y,1.14),Vector3(1.36,0.04,0.04),"#24282b")
	return out
