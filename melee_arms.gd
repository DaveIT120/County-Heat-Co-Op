extends RefCounted
## Was eine Nahkampfwaffe im Faustkampf ausmacht. Sie steckt in der rechten Hand, nur der Schlagring sitzt an beiden.
## power: Faktor je Schlag (Gerade, Haken, Körper, von oben), shove: Faktor auf die Balance des Gegners,
## cost: Ausdauer, pace: Dauer des Schlags, reach: Meter mehr, blade: Klinge (sticht und tötet, statt bewusstlos zu schlagen).

const ARMS := {
	&"knife":{"power":[2.0,1.7,2.3,1.9],"shove":0.55,"cost":0.95,"pace":0.95,"reach":0.0,"blade":true},
	&"brass_knuckles":{"power":[1.5,1.55,1.5,1.5],"shove":1.35,"cost":1.0,"pace":1.0,"reach":0.0,"both":true},
	&"flashlight":{"power":[1.25,1.35,1.2,1.5],"shove":1.2,"cost":1.0,"pace":1.0,"reach":0.05},
	&"baton":{"power":[1.4,1.6,1.4,1.75],"shove":1.55,"cost":1.0,"pace":0.95,"reach":0.12},
	&"bat":{"power":[1.4,2.2,1.6,2.4],"shove":2.2,"cost":1.45,"pace":1.22,"reach":0.28},
	&"crowbar":{"power":[1.5,1.9,1.6,2.1],"shove":1.7,"cost":1.25,"pace":1.12,"reach":0.15},
	&"hammer":{"power":[1.4,1.8,1.6,2.4],"shove":1.5,"cost":1.15,"pace":1.08,"reach":0.02},
	&"hatchet":{"power":[1.5,2.2,1.8,2.7],"shove":1.1,"cost":1.25,"pace":1.12,"reach":0.08,"blade":true},
	&"machete":{"power":[1.8,2.4,2.2,2.5],"shove":0.9,"cost":1.15,"pace":1.05,"reach":0.18,"blade":true},
	&"katana":{"power":[2.3,2.8,2.6,3.0],"shove":0.9,"cost":1.20,"pace":1.0,"reach":0.30,"blade":true},
}


static func has(item: StringName) -> bool:
	return ARMS.has(item)


## Waffe, mit der diese Hand zuschlägt (0 links, 1 rechts), leer = nackte Faust.
static func in_hand(item: StringName, hand: int) -> Dictionary:
	var arm: Dictionary = ARMS.get(item,{})
	return arm if hand==1 or arm.get("both",false) else {}


static func boost(item: StringName, hand: int, type: int) -> float:
	var arm := in_hand(item,hand)
	return float(arm.power[type]) if not arm.is_empty() else 1.0


static func value(item: StringName, hand: int, key: String, plain := 1.0) -> float:
	return float(in_hand(item,hand).get(key,plain))


static func blade(item: StringName, hand := 1) -> bool:
	return in_hand(item,hand).get("blade",false)


## Womit sich eine Figur wehrt: Polizei mit dem Schlagstock, Gangs manchmal mit dem, was gerade da ist.
static func of_actor(actor: Node3D) -> StringName:
	if actor.has_meta("ghost") or actor.uniform and actor.response_uniform!="mafia":
		return &"baton"
	if actor.has_meta("boxer") or actor.has_meta("boss"):
		return &""
	if actor.has_meta("gang") or actor.response_uniform=="mafia":
		var pick := absi(hash(str(actor.name)+"/schlag"))%7
		return [&"",&"",&"",&"bat",&"crowbar",&"brass_knuckles",&"baton"][pick]
	return &""


## Bild der Waffe, Spitze nach -Z, Griff im Ursprung (für city_valuables.gd).
static func model(root: Node3D, item: StringName) -> void:
	const Props := preload("res://prop_mesh.gd")
	var dark := Props.material("#1b1d20",0.3)
	var steel := Props.material("#c3ccd0",0.75,0.28)
	var iron := Props.material("#4a5054",0.6,0.4)
	var wood := Props.material("#8a5a34")
	match item:
		&"baton":
			Props.box(root,Vector3(0.036,0.036,0.150),Vector3(0,0,0.010),Props.material("#26282c"))
			for i in 4:
				Props.box(root,Vector3(0.040,0.040,0.010),Vector3(0,0,-0.045+i*0.034),dark)
			Props.box(root,Vector3(0.046,0.046,0.014),Vector3(0,0,-0.072),dark)
			Props.box(root,Vector3(0.031,0.031,0.360),Vector3(0,0,-0.258),dark)
			Props.box(root,Vector3(0.036,0.036,0.030),Vector3(0,0,-0.448),dark)
		&"bat":
			Props.box(root,Vector3(0.044,0.044,0.020),Vector3(0,0,0.100),wood)
			Props.box(root,Vector3(0.030,0.030,0.210),Vector3(0,0,-0.010),dark)
			Props.box(root,Vector3(0.036,0.036,0.160),Vector3(0,0,-0.190),wood)
			Props.box(root,Vector3(0.050,0.050,0.160),Vector3(0,0,-0.345),wood)
			Props.box(root,Vector3(0.064,0.064,0.240),Vector3(0,0,-0.540),wood)
			Props.box(root,Vector3(0.054,0.054,0.020),Vector3(0,0,-0.668),wood)
			Props.box(root,Vector3(0.066,0.066,0.030),Vector3(0,0,-0.470),Props.material("#a63a2c"))
		&"crowbar":
			var red := Props.material("#a8322a",0.4,0.4)
			Props.box(root,Vector3(0.024,0.024,0.500),Vector3(0,0,-0.165),red)
			Props.box(root,Vector3(0.026,0.010,0.070),Vector3(0,0.004,0.115),iron).rotation.x = 0.35
			Props.box(root,Vector3(0.024,0.050,0.024),Vector3(0,0.018,-0.425),red)
			Props.box(root,Vector3(0.024,0.024,0.050),Vector3(0,0.050,-0.405),red).rotation.x = 0.35
			for side in [-1,1]:
				Props.box(root,Vector3(0.009,0.012,0.042),Vector3(side*0.009,0.040,-0.365),iron).rotation.x = 0.55
		&"hammer":
			Props.box(root,Vector3(0.028,0.034,0.170),Vector3(0,0,0.010),Props.material("#2b5d8a"))
			Props.box(root,Vector3(0.022,0.028,0.170),Vector3(0,0,-0.155),wood)
			Props.box(root,Vector3(0.034,0.050,0.040),Vector3(0,0,-0.255),iron)
			Props.box(root,Vector3(0.040,0.044,0.040),Vector3(0,-0.046,-0.255),steel)
			for side in [-1,1]:
				Props.box(root,Vector3(0.012,0.066,0.018),Vector3(side*0.010,0.054,-0.250),steel).rotation.x = -0.35
		&"hatchet":
			Props.box(root,Vector3(0.026,0.036,0.330),Vector3(0,0,-0.070),wood)
			Props.box(root,Vector3(0.028,0.040,0.100),Vector3(0,0,0.045),dark)
			Props.box(root,Vector3(0.036,0.056,0.060),Vector3(0,0,-0.225),iron)
			Props.box(root,Vector3(0.020,0.060,0.085),Vector3(0,-0.052,-0.225),iron)
			Props.box(root,Vector3(0.006,0.028,0.130),Vector3(0,-0.092,-0.225),steel)
		&"machete":
			Props.box(root,Vector3(0.026,0.040,0.130),Vector3(0,0,0.010),dark)
			for i in 3:
				Props.box(root,Vector3(0.029,0.009,0.009),Vector3(0,0,-0.030+i*0.040),steel)
			Props.box(root,Vector3(0.006,0.052,0.200),Vector3(0,-0.004,-0.155),steel)
			Props.box(root,Vector3(0.006,0.066,0.170),Vector3(0,-0.011,-0.335),steel)
			Props.box(root,Vector3(0.006,0.044,0.040),Vector3(0,-0.020,-0.435),steel)
		&"katana":
			Props.box(root,Vector3(0.024,0.032,0.220),Vector3(0,0,0.050),Props.material("#20222b"))
			for i in 5:
				Props.box(root,Vector3(0.027,0.012,0.012),Vector3(0,0,-0.035+i*0.042),Props.material("#b8a05a",0.6,0.4))
			Props.box(root,Vector3(0.070,0.070,0.010),Vector3(0,0,-0.066),Props.material("#b8a05a",0.6,0.4))
			for i in 4:
				Props.box(root,Vector3(0.005,0.030,0.165),Vector3(0,0.002+0.006*i*i*0.55,-0.150-i*0.158),steel).rotation.x = 0.045*i
			Props.box(root,Vector3(0.005,0.018,0.030),Vector3(0,0.036,-0.715),steel).rotation.x = 0.35
