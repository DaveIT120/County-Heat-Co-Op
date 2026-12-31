extends RefCounted
## Was eine Nahkampfwaffe im Faustkampf ausmacht. Sie steckt in der rechten Hand, nur der Schlagring sitzt an beiden.
## power: Faktor je Schlag (Gerade, Haken, Körper, von oben), shove: Faktor auf die Balance des Gegners,
## cost: Ausdauer, pace: Dauer des Schlags, reach: Meter mehr, blade: Klinge (sticht und tötet, statt bewusstlos zu schlagen).

const ARMS := {
	&"knife":{"power":[2.0,1.7,2.3,1.9],"shove":0.55,"cost":0.95,"pace":0.95,"reach":0.0,"blade":true},
	&"brass_knuckles":{"power":[1.5,1.55,1.5,1.5],"shove":1.35,"cost":1.0,"pace":1.0,"reach":0.0,"both":true},
	&"flashlight":{"power":[1.25,1.35,1.2,1.5],"shove":1.2,"cost":1.0,"pace":1.0,"reach":0.05},
	&"baton":{"power":[1.4,1.6,1.4,1.75],"shove":1.55,"cost":1.0,"pace":0.95,"reach":0.12},
	&"bat":{"power":[1.4,2.2,1.6,2.4],"shove":2.2,"cost":1.45,"pace":1.22,"reach":0.28,"two":true},
	&"crowbar":{"power":[1.5,1.9,1.6,2.1],"shove":1.7,"cost":1.25,"pace":1.12,"reach":0.15},
	&"hammer":{"power":[1.4,1.8,1.6,2.4],"shove":1.5,"cost":1.15,"pace":1.08,"reach":0.02},
	&"hatchet":{"power":[1.5,2.2,1.8,2.7],"shove":1.1,"cost":1.25,"pace":1.12,"reach":0.08,"blade":true},
	&"machete":{"power":[1.8,2.4,2.2,2.5],"shove":0.9,"cost":1.15,"pace":1.05,"reach":0.18,"blade":true},
	&"katana":{"power":[2.3,2.8,2.6,3.0],"shove":0.9,"cost":1.20,"pace":1.08,"reach":0.30,"blade":true,"two":true},
	&"katanas":{"power":[2.2,2.7,2.5,3.3],"shove":0.8,"cost":1.30,"pace":0.94,"reach":0.26,"blade":true,"both":true,"bleed":true},
	&"combat_knife":{"power":[2.3,2.1,2.6,2.2],"shove":0.6,"cost":0.85,"pace":0.86,"reach":0.02,"blade":true,"bleed":true},
	# crush: durch die Deckung kommt die Hälfte. bleed: Treffer bluten nach. gong: eigener Block kostet nichts und
	# bringt ihn ins Wanken. shock: Strom geht durch die Deckung, der Gegner zuckt (county_brawl.gd _land, _incoming).
	&"sledge":{"power":[1.5,2.5,1.8,3.0],"shove":2.8,"cost":1.75,"pace":1.42,"reach":0.26,"crush":true,"two":true},
	&"cleaver":{"power":[1.6,2.1,1.7,2.4],"shove":0.8,"cost":1.0,"pace":0.95,"reach":0.04,"blade":true,"bleed":true},
	&"pan":{"power":[1.35,1.8,1.6,1.9],"shove":1.8,"cost":0.95,"pace":1.0,"reach":0.06,"gong":true},
	&"prod":{"power":[1.6,1.3,1.4,1.3],"shove":0.9,"cost":0.9,"pace":1.0,"reach":0.26,"shock":true},
	&"pitchfork":{"power":[2.5,1.7,1.7,2.0],"shove":1.2,"cost":1.15,"pace":1.12,"reach":0.42,"blade":true,"two":true},
	# Laseruhr am linken Handgelenk: Linke Treffer brennen, auch durch die Deckung (county_brawl.gd _land).
	&"spy_watch":{"power":[1.5,1.7,1.6,1.7],"shove":0.8,"cost":0.9,"pace":0.95,"reach":0.0,"left":true,"burn":true},
}


static func has(item: StringName) -> bool:
	return ARMS.has(item)


## Waffe, mit der diese Hand zuschlägt (0 links, 1 rechts), leer = nackte Faust.
static func in_hand(item: StringName, hand: int) -> Dictionary:
	var arm: Dictionary = ARMS.get(item,{})
	if arm.get("left",false):
		return arm if hand==0 else {}
	return arm if hand==1 or arm.get("both",false) or arm.get("two",false) else {}


## Von der Hand bis zur Spitze, für den Schweif.
static func length(item: StringName) -> float:
	return {&"katana":0.73,&"katanas":0.70,&"bat":0.68,&"sledge":0.59,&"pitchfork":0.90,&"machete":0.46,&"prod":0.57,&"baton":0.46,&"crowbar":0.43,&"combat_knife":0.27}.get(item,0.30)


## Geräusch beim Ausholen und beim Treffer, je Hand.
static func swing_sound(item: StringName, hand: int) -> StringName:
	return &"blade_swing" if blade(item,hand) else &"heavy_swing" if not in_hand(item,hand).is_empty() and item!=&"brass_knuckles" else &"swish"


static func hit_sound(item: StringName, hand: int) -> StringName:
	return &"blade_hit" if blade(item,hand) else &"club_hit" if not in_hand(item,hand).is_empty() and item!=&"brass_knuckles" else &"fist_hit"


## Waffen aus Metall klirren aufeinander.
static func metal(item: StringName) -> bool:
	return has(item) and item not in [&"bat",&"prod",&"spy_watch"]


static func boost(item: StringName, hand: int, type: int) -> float:
	var arm := in_hand(item,hand)
	return float(arm.power[type]) if not arm.is_empty() else 1.0


## Schaden an der Kraft des Gegners. Die Waffe macht einen Unterschied, aber mit keiner ist der Kampf nach drei Schlägen vorbei.
static func harm(item: StringName, hand: int, type: int) -> float:
	return 1.0+(boost(item,hand,type)-1.0)*0.45


static func value(item: StringName, hand: int, key: String, plain := 1.0) -> float:
	return float(in_hand(item,hand).get(key,plain))


static func blade(item: StringName, hand := 1) -> bool:
	return in_hand(item,hand).get("blade",false)


## Besonderheit der Waffe in dieser Hand (crush, bleed, gong, shock, burn).
static func trait_of(item: StringName, hand: int, what: String) -> bool:
	return in_hand(item,hand).get(what,false)


## Womit sich eine Figur wehrt: Polizei mit dem Schlagstock, Gangs manchmal mit dem, was gerade da ist.
static func of_actor(actor: Node3D) -> StringName:
	if actor.has_meta("ghost") or actor.uniform and actor.response_uniform!="mafia":
		return &"baton"
	if actor.has_meta("boxer") or actor.has_meta("boss"):
		return &""
	if actor.has_meta("gang") or actor.response_uniform=="mafia":
		var pick := absi(hash(str(actor.name)+"/schlag"))%12
		return [&"",&"",&"",&"bat",&"crowbar",&"brass_knuckles",&"baton",&"cleaver",&"sledge",&"combat_knife",&"machete",&"katana"][pick]
	return &""


## Bild der Waffe, Spitze nach -Z, Griff im Ursprung (für city_valuables.gd).
static func model(root: Node3D, item: StringName) -> void:
	const Props := preload("res://prop_mesh.gd")
	var dark := Props.material("#1b1d20",0.3)
	var steel := Props.material("#c3ccd0",0.75,0.28)
	var iron := Props.material("#4a5054",0.6,0.4)
	var wood := Props.material("#8a5a34")
	match item:
		&"spy_watch":
			watch(root,Vector2(0.070,0.050))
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
		&"sledge":
			Props.box(root,Vector3(0.032,0.036,0.660),Vector3(0,0,-0.200),wood)
			for i in 3:
				Props.box(root,Vector3(0.036,0.040,0.034),Vector3(0,0,0.090-i*0.050),dark)
			Props.box(root,Vector3(0.076,0.200,0.080),Vector3(0,0,-0.545),iron)
			for side in [-1,1]:
				Props.box(root,Vector3(0.084,0.030,0.088),Vector3(0,side*0.100,-0.545),steel)
			Props.box(root,Vector3(0.080,0.050,0.084),Vector3(0,0,-0.545),Props.material("#d6a21e",0.1,0.55))
			Props.box(root,Vector3(0.030,0.030,0.012),Vector3(0,0,-0.591),wood)
		&"cleaver":
			Props.box(root,Vector3(0.026,0.036,0.130),Vector3(0,0,0.010),wood)
			for i in 3:
				Props.box(root,Vector3(0.029,0.010,0.010),Vector3(0,0,-0.030+i*0.040),steel)
			Props.box(root,Vector3(0.030,0.040,0.012),Vector3(0,0,-0.060),iron)
			Props.box(root,Vector3(0.008,0.086,0.200),Vector3(0,-0.028,-0.164),steel)
			Props.box(root,Vector3(0.004,0.018,0.200),Vector3(0,-0.079,-0.164),Props.material("#e6ecee",0.8,0.2))
			Props.box(root,Vector3(0.0092,0.020,0.020),Vector3(0,-0.002,-0.238),dark)
		&"pan":
			Props.box(root,Vector3(0.024,0.030,0.200),Vector3(0,0,-0.010),dark)
			Props.box(root,Vector3(0.018,0.018,0.050),Vector3(0,0,0.105),iron)
			Props.box(root,Vector3(0.018,0.022,0.060),Vector3(0,0,-0.130),iron)
			var plate := Props.cylinder(root,0.118,0.012,Vector3(0,-0.012,-0.268),Props.material("#23262a",0.6,0.45))
			(plate.mesh as CylinderMesh).radial_segments = 16
			for i in 16:
				var turn := TAU*i/16.0
				var rim := Props.box(root,Vector3(0.050,0.036,0.007),Vector3(sin(turn)*0.120,0.004,-0.268+cos(turn)*0.120),Props.material("#2c3034",0.6,0.4))
				rim.rotation.y = turn
		&"prod":
			Props.box(root,Vector3(0.036,0.040,0.170),Vector3(0,0,0.010),Props.material("#d6a21e",0.1,0.55))
			for i in 4:
				Props.box(root,Vector3(0.040,0.044,0.012),Vector3(0,0,-0.045+i*0.036),dark)
			Props.box(root,Vector3(0.012,0.012,0.022),Vector3(0,0.024,-0.055),Props.material("#c8322a"))
			Props.box(root,Vector3(0.022,0.022,0.420),Vector3(0,0,-0.280),dark)
			Props.box(root,Vector3(0.060,0.026,0.040),Vector3(0,0,-0.500),Props.material("#d6a21e",0.1,0.55))
			for side in [-1,1]:
				Props.box(root,Vector3(0.008,0.008,0.056),Vector3(side*0.022,0,-0.546),Props.material("#c98a4a",0.7,0.3))
		&"pitchfork":
			Props.box(root,Vector3(0.026,0.026,0.860),Vector3(0,0,-0.180),wood)
			Props.box(root,Vector3(0.034,0.034,0.070),Vector3(0,0,-0.615),iron)
			Props.box(root,Vector3(0.186,0.016,0.020),Vector3(0,0,-0.655),iron)
			for i in 4:
				var x := -0.084+i*0.056
				Props.box(root,Vector3(0.012,0.012,0.210),Vector3(x,0,-0.762),steel)
				Props.box(root,Vector3(0.006,0.006,0.040),Vector3(x,0,-0.884),steel)
		&"katana":
			sword(root,"#20222b","#b8a05a")
		&"katanas":
			sword(root,"#5a1418","#2b2e33")
		&"combat_knife":
			# Militärmesser: gummierter Griff mit Rillen, Parierstange, geschwärzte Klinge mit blanker Schneide und Sägerücken.
			var rubber := Props.material("#2f3a2c",0.05,0.85)
			var black := Props.material("#2a2d30",0.6,0.38)
			Props.box(root,Vector3(0.024,0.034,0.118),Vector3(0,0,0.012),rubber)
			for i in 5:
				Props.box(root,Vector3(0.028,0.038,0.009),Vector3(0,0,-0.036+i*0.023),dark)
			Props.box(root,Vector3(0.030,0.040,0.016),Vector3(0,0,0.078),iron)
			Props.box(root,Vector3(0.022,0.078,0.010),Vector3(0,0,-0.052),iron)
			Props.box(root,Vector3(0.0075,0.036,0.150),Vector3(0,0.002,-0.132),black)
			Props.box(root,Vector3(0.0035,0.012,0.150),Vector3(0,-0.020,-0.132),steel)
			for i in 6:
				Props.box(root,Vector3(0.0078,0.007,0.007),Vector3(0,0.022,-0.078-i*0.014),black).rotation.x = PI*0.25
			var tip := PrismMesh.new()
			tip.left_to_right = 0.72
			tip.size = Vector3(0.042,0.070,0.006)
			var point := MeshInstance3D.new()
			point.mesh = tip
			point.material_override = steel
			point.transform = Transform3D(Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT),Vector3(0,-0.004,-0.242))
			root.add_child(point)


## Katana, Schneide nach unten (-Y), Griffmitte im Ursprung: gewickelter Griff, Stichblatt, gebogene Klinge mit Härtelinie.
static func sword(root: Node3D, wrap: String, metal_tint: String) -> void:
	const Props := preload("res://prop_mesh.gd")
	var cord := Props.material(wrap,0.1,0.8)
	var pale := Props.material("#e6dfc8",0.1,0.7)
	var fitting := Props.material(metal_tint,0.7,0.35)
	Props.box(root,Vector3(0.022,0.030,0.235),Vector3(0,0,0.045),pale)
	for i in 8:
		var knot := Props.box(root,Vector3(0.0255,0.0335,0.017),Vector3(0,0,-0.058+i*0.029),cord)
		knot.rotation.x = 0.42 if i%2==0 else -0.42
	Props.box(root,Vector3(0.027,0.036,0.018),Vector3(0,0,0.168),fitting)
	Props.box(root,Vector3(0.027,0.036,0.014),Vector3(0,0,-0.070),fitting)
	# Rundes Stichblatt aus zwei gedrehten Platten
	for turn in 3:
		Props.box(root,Vector3(0.078,0.040,0.007),Vector3(0,0,-0.081),fitting).rotation.z = PI*turn/3.0
	Props.box(root,Vector3(0.010,0.031,0.024),Vector3(0,0,-0.096),Props.material("#c9a54a",0.8,0.3))
	# Klinge: ein Streifen aus Querschnitten, damit die Biegung rund ist. Rücken, Flanke, helle Schneide.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for i in 15:
		var t := i/14.0
		var tall := lerpf(0.030,0.022,t) if t<0.93 else 0.022*(1.0-(t-0.93)/0.07)
		var lift := 0.045*t*t
		var z := -0.105-0.625*t
		var back := Vector3(0,lift+0.013,z)
		var edge := Vector3(0,lift+0.013-tall,z)
		rows.append([back+Vector3(0.0032,0,0),back.lerp(edge,0.62)+Vector3(0.0030,0,0),edge,back.lerp(edge,0.62)-Vector3(0.0030,0,0),back-Vector3(0.0032,0,0)])
	for i in 14:
		for k in 5:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][(k+1)%5]
			var c: Vector3 = rows[i+1][k]
			var d: Vector3 = rows[i+1][(k+1)%5]
			var normal := (c-a).cross(b-a).normalized()
			if normal.length()<0.5:
				normal = (d-b).cross(b-a).normalized()
			for point: Vector3 in [a,b,c,b,d,c]:
				tool.set_normal(-normal)
				tool.set_color(Color("#f4f8fa") if k in [1,2] else Color("#a9b4bb"))
				tool.add_vertex(point)
	var blade_mesh := MeshInstance3D.new()
	blade_mesh.mesh = tool.commit()
	var shine := Props.material("#ffffff",0.25,0.25)
	shine.vertex_color_use_as_albedo = true
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade_mesh.material_override = shine
	root.add_child(blade_mesh)


## Laseruhr: Armmitte im Ursprung, Zifferblatt nach oben (+Y), 12 Uhr und Laseraustritt nach vorn (-Z). wide: Maß des Handgelenks.
static func watch(root: Node3D, wide: Vector2) -> void:
	const Props := preload("res://prop_mesh.gd")
	var steel := Props.material("#aeb7bd",0.85,0.22)
	var dark := Props.material("#15181b",0.3,0.4)
	var face := Props.material("#0a1420",0.4,0.15)
	var w := wide.x*0.5+0.005
	var h := wide.y*0.5+0.005
	for side in [-1,1]:
		Props.box(root,Vector3(0.008,h*2.0,0.026),Vector3(side*w,0,0),dark)
		Props.box(root,Vector3(w*2.0,0.008,0.026),Vector3(0,side*h,0),dark)
		for i in 3:
			Props.box(root,Vector3(0.010,0.012,0.028),Vector3(side*w,h*(0.55-i*0.55),0),steel)
	var top := h+0.008
	var ring := Props.cylinder(root,0.032,0.015,Vector3(0,top,0),steel)
	(ring.mesh as CylinderMesh).radial_segments = 8
	Props.cylinder(root,0.0255,0.004,Vector3(0,top+0.008,0),face)
	Props.box(root,Vector3(0.0024,0.002,0.016),Vector3(0,top+0.0105,-0.006),steel)
	Props.box(root,Vector3(0.012,0.002,0.0024),Vector3(0.005,top+0.0105,0.001),steel)
	Props.box(root,Vector3(0.007,0.006,0.008),Vector3(0.035,top,0),steel)
	var hot := Props.material("#ff2a22")
	hot.emission_enabled = true
	hot.emission = Color("#ff1e14")
	hot.emission_energy_multiplier = 2.4
	# Rohr mit roter Linse vorn am Gehäuse.
	Props.box(root,Vector3(0.017,0.013,0.018),Vector3(0,top,-0.037),dark)
	Props.box(root,Vector3(0.009,0.007,0.004),Vector3(0,top,-0.0475),hot)
	for i in 12:
		var turn := TAU*i/12.0
		Props.box(root,Vector3(0.002,0.0016,0.0042),Vector3(sin(turn)*0.0225,top+0.0102,cos(turn)*0.0225),hot if i%6==0 else steel).rotation.y = turn
