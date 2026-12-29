extends RefCounted
## Neun weitere Langwaffen und MPs (gleiche Regeln wie long_gun_models.gd, das sie in build() aufruft).

const Props := preload("res://prop_mesh.gd")
const Side := preload("res://sidearm_models.gd")
const BORE := 0.064
const O := Vector3.ZERO
const IDS := [&"pdw",&"vector_smg",&"sawed_shotgun",&"drum_shotgun",&"silent_rifle",&"anti_rifle",&"burst_carbine",&"minigun",&"crossbow"]
const LENGTHS := {&"pdw":0.50,&"vector_smg":0.48,&"sawed_shotgun":0.52,&"drum_shotgun":0.80,&"silent_rifle":0.92,&"anti_rifle":1.30,&"minigun":0.92,&"crossbow":0.66}


static func build(gun: Dictionary, base: GDScript) -> void:
	match gun.id:
		&"pdw": _pdw(gun,base)
		&"vector_smg": _sewing(gun,base)
		&"sawed_shotgun": _sawed(gun,base)
		&"drum_shotgun": _drum(gun,base)
		&"silent_rifle": _whisper(gun,base)
		&"anti_rifle": _thunder(gun,base)
		&"burst_carbine": _burst(gun,base)
		&"minigun": _mini(gun,base)
		&"crossbow": _cross(gun,base)


## PDW „Hornisse“: kurzes gelb-schwarzes Gehäuse, Magazin im Griff, runder Handschutz, Drahtschaft.
static func _pdw(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var yellow: Material = L._m("#d6a21e",0.1,0.55)
	var black: Material = L._m("#17191c",0.1,0.8)
	var steel: Material = L._m("#5d676e",0.6,0.38)
	L._p(root,[0.060,0.010,0.064,0.080,0.050,0.100,-0.200,0.100,-0.214,0.086,-0.214,0.020,-0.196,0.000,0.040,-0.006],0.050,0.008,black)
	for side in [-1,1]:
		for i in 3:
			L._p(root,[0.040-i*0.080,0.030,0.020-i*0.080,0.080,-0.004-i*0.080,0.080,0.016-i*0.080,0.030],0.003,0.0008,yellow,side*0.0255)
	L._p(root,[0.034,0.006,0.040,-0.100,-0.022,-0.104,-0.026,0.006],0.040,0.006,black)
	Side._trigger(root,steel,black,-0.018,-0.092,-0.044,true)
	for side in [-1,1]:
		L._b(root,Vector3(0.007,0.007,0.150),Vector3(side*0.020,0.066,0.130),steel)
	L._p(root,[0.198,0.076,0.208,0.076,0.208,-0.010,0.198,-0.010],0.048,0.003,black)
	var front: Node3D = gun.front
	L._p(front,[-0.206,0.014,-0.206,0.092,-0.300,0.088,-0.312,0.070,-0.312,0.034,-0.296,0.014],0.052,0.014,yellow)
	L._p(front,[-0.262,0.018,-0.268,-0.040,-0.292,-0.044,-0.298,0.018],0.030,0.006,black)
	L._tube(front,0.0110,-0.300,gun.muzzle+0.006,BORE,steel)
	L._tube(front,0.0160,gun.muzzle+0.040,gun.muzzle-0.006,BORE,black)
	L._rail(root,0.040,-0.200,0.108,black,steel)
	gun.top = 0.108
	gun.magazine.position = Vector3(0,-0.040,0.010)
	L._mag(gun,[0.022,0.030,-0.024,0.030,-0.026,-0.150,0.024,-0.154],0.028,steel,black)
	gun.lamp_at = Vector3(0,0.004,-0.236)
	gun.slide.position = Vector3(0.028,0.076,-0.120)
	L._bolt_knob(gun,steel)


## „Nähmaschine“: hoher, nach unten abgeknickter Kasten, Lauf ganz tief. Tackert.
static func _sewing(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var shell: Material = L._m("#6b7279",0.35,0.45)
	var dark: Material = L._m("#1a1d20",0.2,0.6)
	var red: Material = L._m("#b0302c",0.1,0.5)
	L._p(root,[0.040,0.020,0.050,0.090,0.034,0.106,-0.170,0.106,-0.206,0.090,-0.210,0.030,-0.190,-0.050,-0.156,-0.058,-0.116,-0.050,-0.104,-0.004,0.020,-0.004],0.048,0.007,shell)
	for side in [-1,1]:
		L._p(root,[-0.120,-0.040,-0.112,0.040,-0.180,0.060,-0.184,-0.036],0.004,0.001,dark,side*0.0245)
		L._b(root,Vector3(0.003,0.008,0.120),Vector3(side*0.0245,0.084,-0.050),red)
	L._grip(root,dark,red,0.042)
	L._p(root,[0.044,0.030,0.046,0.090,0.074,0.090,0.200,0.086,0.200,0.004,0.182,0.000,0.150,0.050,0.070,0.044],0.034,0.005,dark)
	var front: Node3D = gun.front
	L._p(front,[-0.200,0.034,-0.200,0.094,-0.262,0.090,-0.270,0.080,-0.270,0.044,-0.258,0.034],0.044,0.008,dark)
	L._tube(front,0.0120,-0.262,gun.muzzle+0.006,BORE,shell)
	L._tube(front,0.0170,gun.muzzle+0.034,gun.muzzle-0.006,BORE,dark)
	L._rail(root,0.030,-0.180,0.114,dark,shell)
	gun.top = 0.114
	gun.magazine.position.z = -0.140
	L._mag(gun,[0.024,0.040,-0.026,0.040,-0.030,-0.130,0.020,-0.134],0.030,dark,red)
	gun.slide.position = Vector3(0.026,0.090,-0.110)
	L._bolt_knob(gun,red)


## Abgesägte Flinte: zwei kurze Läufe, Pistolengriff mit Klebeband.
static func _sawed(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var steel: Material = L._m("#4d555c",0.6,0.4)
	var rust: Material = L._m("#7a4a30",0.35,0.7)
	var wood: Material = L._m("#7d4524",0.03,0.5)
	var tape: Material = L._m("#c9c2ae",0.0,0.95)
	L._p(root,[0.030,0.010,0.038,0.056,0.024,0.086,-0.020,0.092,-0.130,0.092,-0.130,0.004,-0.110,-0.008,0.000,-0.008],0.052,0.007,rust)
	Side._trigger(root,steel,rust,-0.010,-0.094,-0.042)
	L._p(root,[0.026,0.080,0.030,0.004,0.040,-0.040,0.062,-0.096,0.110,-0.092,0.104,-0.050,0.086,0.004,0.070,0.060],0.042,0.010,wood)
	for i in 4:
		L._p(root,[0.050+i*0.012,-0.020-i*0.018,0.046+i*0.012,-0.008-i*0.018,0.092+i*0.003,-0.002-i*0.018,0.094+i*0.003,-0.014-i*0.018],0.046,0.002,tape)
	var front: Node3D = gun.front
	for side in [-1,1]:
		L._tube(front,0.0200,-0.124,gun.muzzle,BORE+0.002,steel,side*0.0190)
		L._tube(front,0.0150,gun.muzzle+0.010,gun.muzzle-0.001,BORE+0.002,L._m("#050607"),side*0.0190)
	L._b(front,Vector3(0.010,0.010,0.280),Vector3(0,0.084,-0.266),steel)
	L._p(front,[-0.126,0.006,-0.126,0.054,-0.280,0.054,-0.300,0.044,-0.284,0.018],0.056,0.012,wood)
	for i in 2:
		L._b(front,Vector3(0.060,0.050,0.016),Vector3(0,0.034,-0.180-i*0.050),tape)
	gun.top = 0.089
	L._mag(gun,[0.030,0.048,-0.030,0.048,-0.026,0.040,0.026,0.040],0.024,rust)
	gun.magazine.position.z = -0.070
	gun.rounds = []
	for side in [-1,1]:
		L._tube(front,0.0150,-0.1235,-0.1300,BORE+0.002,L._m("#050607"),side*0.0190)
		gun.rounds.append(L._shell(front,Vector3(side*0.0190,BORE+0.002,-0.148)-front.position))
	gun.slide.position = Vector3(0,0.092,0.000)
	Props.box(gun.slide,Vector3(0.012,0.006,0.044),Vector3(0,0.002,0),steel)


## „Rummelplatz“: automatische Flinte mit riesiger bunter Trommel.
static func _drum(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var black: Material = L._m("#1f2327",0.35,0.5)
	var poly: Material = L._m("#15171a",0.0,0.88)
	var red: Material = L._m("#c0342b",0.1,0.5)
	var cream: Material = L._m("#efe4c8",0.0,0.6)
	var steel: Material = L._m("#737d84",0.65,0.34)
	L._p(root,[0.040,0.022,0.044,0.080,0.024,0.100,-0.270,0.100,-0.284,0.088,-0.284,0.010,-0.110,-0.006,0.020,-0.006],0.054,0.006,black)
	L._grip(root,poly,steel,0.042)
	L._p(root,[0.040,0.020,0.044,0.080,0.250,0.078,0.250,-0.036,0.226,-0.042,0.160,0.010,0.090,0.014],0.038,0.007,black)
	L._p(root,[0.246,0.082,0.268,0.078,0.268,-0.038,0.246,-0.046],0.044,0.005,poly)
	var front: Node3D = gun.front
	L._p(front,[-0.276,0.022,-0.276,0.090,-0.430,0.086,-0.446,0.074,-0.446,0.038,-0.424,0.022],0.054,0.012,red)
	for i in 4:
		L._b(front,Vector3(0.056,0.040,0.010),Vector3(0,0.056,-0.306-i*0.036),cream)
	L._tube(front,0.0200,-0.430,gun.muzzle,BORE,steel)
	L._tube(front,0.0260,gun.muzzle+0.060,gun.muzzle-0.004,BORE,black)
	# Trommel wie ein Karussell, rot-weiß
	gun.magazine.position = Vector3(0,-0.038,-0.200)
	var wheel := Props.cylinder(gun.feed,0.086,0.070,Vector3(0,-0.050,0),red)
	wheel.rotation.x = PI*0.5
	for i in 6:
		var turn := TAU*i/6.0
		var spoke := Props.box(gun.feed,Vector3(0.020,0.060,0.0735),Vector3(sin(turn)*0.050,-0.050+cos(turn)*0.050,0),cream)
		spoke.rotation.z = -turn
	var hub := Props.cylinder(gun.feed,0.022,0.078,Vector3(0,-0.050,0),steel)
	hub.rotation.x = PI*0.5
	Props.box(gun.feed,Vector3(0.040,0.060,0.060),Vector3(0,0.030,0),black)
	L._large(gun,Vector2(0.040,-0.120),Vector2(-0.040,-0.120),0.060,black)
	gun.grab = Vector3(-0.060,-0.050,0.020)
	L._loose_round(gun,Vector3(0,0.006,-0.150))
	gun.top = 0.102
	gun.lamp_at = Vector3(0,0.012,-0.410)
	L._bolt_knob(gun,steel)


## „Flüstern“: schlankes Scharfschützengewehr, der ganze Lauf steckt im Dämpfer.
static func _whisper(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var night: Material = L._m("#22303a",0.1,0.7)
	var black: Material = L._m("#121518",0.2,0.8)
	var steel: Material = L._m("#56616a",0.6,0.38)
	L._p(root,[0.034,0.040,0.034,0.092,0.024,0.102,-0.250,0.102,-0.250,0.040],0.044,0.006,black)
	L._p(root,[0.060,0.050,0.050,0.016,0.034,-0.006,-0.120,-0.008,-0.150,-0.026,-0.240,-0.026,-0.256,0.004,-0.256,0.050],0.048,0.006,night)
	L._grip(root,night,steel,0.042)
	L._p(root,[0.050,0.040,0.056,0.078,0.236,0.082,0.236,-0.040,0.216,-0.044,0.196,0.020,0.110,0.036],0.036,0.008,night)
	L._p(root,[0.110,0.078,0.118,0.098,0.206,0.098,0.214,0.078],0.034,0.005,black)
	L._p(root,[0.232,0.086,0.250,0.082,0.250,-0.042,0.232,-0.050],0.042,0.005,black)
	var front: Node3D = gun.front
	L._p(front,[-0.250,0.026,-0.250,0.060,-0.430,0.060,-0.444,0.050,-0.430,0.030],0.046,0.010,night)
	L._tube(front,0.0270,-0.246,gun.muzzle+0.010,BORE+0.006,black)
	for i in 8:
		L._tube(front,0.0285,-0.470-i*0.038,-0.478-i*0.038,BORE+0.006,steel)
	L._tube(front,0.0200,gun.muzzle+0.020,gun.muzzle,BORE+0.006,steel)
	L._rail(root,0.030,-0.250,0.112,black,steel)
	gun.top = 0.112
	L._mag(gun,[0.034,0.040,-0.034,0.040,-0.038,-0.070,0.032,-0.076],0.027,black,steel)
	gun.lamp_at = Vector3(0,0.012,-0.390)
	L._bolt_knob(gun,steel)


## „Donnerkeil“: Panzerbüchse, länger als mancher Schütze.
static func _thunder(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var olive: Material = L._m("#5a6040",0.1,0.75)
	var iron: Material = L._m("#2a2f34",0.55,0.42)
	var steel: Material = L._m("#8b959c",0.7,0.28)
	var rubber: Material = L._m("#141517",0.0,0.92)
	L._p(root,[0.050,0.030,0.054,0.092,0.036,0.104,-0.330,0.104,-0.344,0.090,-0.344,0.026,-0.320,0.010,0.030,0.006],0.060,0.007,olive)
	L._grip(root,rubber,steel,0.044)
	L._tube(root,0.0200,0.040,0.250,0.066,iron)
	L._p(root,[0.120,0.050,0.120,0.106,0.226,0.106,0.226,0.050],0.044,0.008,rubber)
	L._p(root,[0.232,0.110,0.290,0.104,0.296,-0.046,0.270,-0.056,0.232,-0.040],0.052,0.008,rubber)
	L._p(root,[0.150,0.052,0.160,-0.020,0.176,-0.022,0.186,0.052],0.024,0.004,iron)
	var front: Node3D = gun.front
	L._tube(front,0.0260,-0.340,-0.620,BORE+0.002,iron)
	L._tube(front,0.0190,-0.610,gun.muzzle+0.06,BORE+0.002,iron)
	L._p(front,[-0.336,0.022,-0.336,0.060,-0.520,0.060,-0.534,0.048,-0.520,0.026],0.056,0.010,olive)
	# Klobige Mündungsbremse
	L._p(front,[gun.muzzle+0.120,0.034,gun.muzzle+0.120,0.098,gun.muzzle-0.006,0.106,gun.muzzle-0.006,0.026],0.082,0.010,iron)
	for i in 3:
		L._b(front,Vector3(0.086,0.034,0.014),Vector3(0,BORE+0.002,gun.muzzle+0.092-i*0.032),rubber)
	for side in [-1,1]:
		L._p(front,[-0.560,0.030,-0.556,0.052,-0.400,0.030,-0.396,0.018,-0.410,0.014],0.012,0.002,steel,side*0.030)
	L._b(front,Vector3(0.074,0.020,0.020),Vector3(0,0.042,-0.556),iron)
	gun.top = 0.112
	L._p(root,[0.040,0.100,0.036,0.113,-0.250,0.113,-0.258,0.100],0.024,0.003,iron)
	L._mag(gun,[0.050,0.046,-0.050,0.046,-0.052,-0.066,0.048,-0.070],0.040,iron)
	gun.slide.position = Vector3(0.028,0.070,0.020)
	var clip := Props.pivot(root,Vector3(0,0.048,-0.100))
	for i in 3:
		L._cartridge(clip,0.0100,0.110,Vector3(0,i*0.021-0.012,0))
	Props.box(clip,Vector3(0.020,0.070,0.005),Vector3(0,0.010,0.052),steel)
	clip.hide()
	gun.rounds = [clip]
	gun.slide.set_meta("local",true)
	Props.box(gun.slide,Vector3(0.046,0.014,0.016),Vector3(0.014,-0.006,0),steel).rotation.z = -0.5
	Props.ellipsoid(gun.slide,Vector3(0.016,0.016,0.016),Vector3(0.038,-0.020,0),steel)
	gun.lamp_at = Vector3(0,0.010,-0.470)


## „Dreiklang“: drei Schuss je Abzug, drei Läufe im Dreieck.
static func _burst(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var white: Material = L._m("#c9cdd0",0.1,0.55)
	var black: Material = L._m("#1c2024",0.3,0.5)
	var blue: Material = L._m("#2c6fb0",0.15,0.45)
	var steel: Material = L._m("#626c73",0.6,0.38)
	L._p(root,[0.036,0.040,0.036,0.092,0.022,0.104,-0.250,0.104,-0.250,0.040],0.048,0.007,white)
	L._p(root,[0.050,0.050,0.046,0.022,0.034,-0.004,-0.118,-0.008,-0.150,-0.034,-0.246,-0.034,-0.246,0.050],0.044,0.005,black)
	for side in [-1,1]:
		for i in 3:
			L._b(root,Vector3(0.003,0.014,0.014),Vector3(side*0.0245,0.076,-0.030-i*0.030),blue)
	L._grip(root,black,steel)
	L._p(root,[0.040,0.036,0.044,0.090,0.120,0.094,0.236,0.090,0.236,-0.030,0.214,-0.036,0.170,0.030],0.038,0.008,white)
	L._p(root,[0.232,0.094,0.250,0.090,0.250,-0.034,0.232,-0.042],0.042,0.005,black)
	var front: Node3D = gun.front
	L._p(front,[-0.246,0.026,-0.246,0.094,-0.460,0.094,-0.480,0.080,-0.480,0.040,-0.462,0.026],0.054,0.012,white)
	for i in 4:
		L._b(front,Vector3(0.056,0.012,0.026),Vector3(0,0.060,-0.290-i*0.044),black)
	for spot: Vector2 in [Vector2(0,0.080),Vector2(-0.013,0.057),Vector2(0.013,0.057)]:
		L._tube(front,0.0100,-0.470,gun.muzzle+0.004,spot.y,steel,spot.x)
	for z: float in [-0.600,gun.muzzle+0.030]:
		L._p(front,[z+0.012,0.042,z+0.012,0.094,z-0.012,0.094,z-0.012,0.042],0.050,0.010,blue)
	L._rail(root,0.024,-0.244,0.114,black,steel)
	gun.top = 0.114
	L._mag(gun,[0.036,0.040,-0.034,0.040,-0.044,-0.110,0.030,-0.118],0.028,black,blue)
	L._bolt_knob(gun,steel)


## „Rasenmäher“: Minigun mit sechs Läufen; front dreht sich (first_person_rig.gd).
static func _mini(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var iron: Material = L._m("#343a40",0.55,0.42)
	var green: Material = L._m("#3f7a3a",0.1,0.55)
	var steel: Material = L._m("#7c868d",0.65,0.32)
	var black: Material = L._m("#15171a",0.05,0.85)
	var brass: Material = L._m("#b48a4a",0.7,0.35)
	L._p(root,[0.050,0.000,0.054,0.090,0.040,0.104,-0.210,0.104,-0.224,0.090,-0.224,0.004,-0.200,-0.010,0.030,-0.010],0.090,0.010,green)
	var cover := Props.pivot(root,Vector3(0,0.100,-0.170))
	gun.cover = cover
	L._p(cover,[0.010,0.098,0.000,0.116,-0.160,0.116,-0.172,0.098],0.062,0.006,iron)
	L._tray(root,0.000,-0.160,0.1035,0.046,black,brass)
	L._grip(root,black,steel,0.044)
	# Motor hinten, Bügelgriff oben
	L._tube(root,0.0420,0.050,0.160,0.050,iron)
	L._tube(root,0.0300,0.156,0.200,0.050,black)
	L._p(root,[-0.030,0.020,-0.026,0.098,-0.040,0.112,-0.180,0.112,-0.196,0.098,-0.196,0.020,-0.182,0.020,-0.182,0.092,-0.172,0.098,-0.050,0.098,-0.044,0.090,-0.044,0.020],0.018,0.004,black,-0.054)
	L._tube(root,0.0440,-0.222,-0.262,BORE,iron)
	gun.front.position = Vector3(0,BORE,-0.26)
	var front: Node3D = gun.front
	for k in 6:
		var turn := TAU*k/6.0
		L._tube(front,0.0095,-0.250,gun.muzzle,BORE+cos(turn)*0.026,steel,sin(turn)*0.026)
	L._tube(front,0.0140,-0.250,gun.muzzle+0.060,BORE,iron)
	for z: float in [-0.400,-0.580,gun.muzzle+0.040]:
		L._tube(front,0.0400,z+0.010,z-0.010,BORE,iron)
	gun.barrel_in = root
	gun.top = 0.120
	gun.magazine.position = Vector3(0,-0.038,-0.130)
	gun.grab = Vector3(-0.062,-0.035,0.030)
	Side.plate(gun.feed,[Vector2(0.078,0.032),Vector2(0.078,-0.120),Vector2(-0.078,-0.120),Vector2(-0.078,0.032)],0.110,0.008,iron)
	Side.plate(gun.feed,[Vector2(0.060,-0.030),Vector2(0.060,-0.060),Vector2(-0.060,-0.060),Vector2(-0.060,-0.030)],0.1135,0.001,green)
	L._large(gun,Vector2(0.066,-0.118),Vector2(-0.066,-0.118),0.100,iron)
	L._belts(gun,brass)
	gun.lamp_at = Vector3(0,-0.006,-0.212)
	gun.slide.position = Vector3(0.048,0.060,-0.080)
	L._bolt_knob(gun,steel)


## Armbrust „Amor“: Holzschaft, weiter Bogen, Sehne, ein Bolzen in der Rinne.
static func _cross(gun: Dictionary, L: GDScript) -> void:
	var root: Node3D = gun.root
	var wood: Material = L._m("#6f4326",0.03,0.5)
	var dark: Material = L._m("#23272b",0.35,0.5)
	var steel: Material = L._m("#8b959c",0.65,0.3)
	var pink: Material = L._m("#c84a72",0.0,0.6)
	var cord: Material = L._m("#e6dfcc",0.0,0.9)
	L._p(root,[0.050,0.010,0.050,0.052,0.030,0.062,-0.480,0.062,-0.500,0.052,-0.500,0.034,-0.470,0.014,-0.110,-0.008,0.020,-0.008],0.042,0.007,wood)
	L._p(root,[0.040,0.052,0.052,0.000,0.080,-0.034,0.120,-0.004,0.262,-0.044,0.276,-0.036,0.276,0.056,0.250,0.062],0.040,0.010,wood)
	L._p(root,[0.270,0.060,0.288,0.056,0.288,-0.040,0.270,-0.048],0.042,0.004,dark)
	Side._trigger(root,steel,dark,-0.012,-0.092,-0.044)
	# Rinne mit Schloss
	L._p(root,[-0.030,0.058,-0.030,0.066,-0.496,0.066,-0.496,0.058],0.016,0.001,dark)
	L._p(root,[-0.010,0.056,-0.016,0.084,-0.060,0.084,-0.070,0.056],0.030,0.004,dark)
	var front: Node3D = gun.front
	L._p(front,[-0.462,0.026,-0.462,0.074,-0.500,0.074,-0.500,0.026],0.060,0.006,dark)
	for side in [-1,1]:
		# Wurfarme in drei Stücken nach hinten gebogen
		var from := Vector3(side*0.026,0.050,-0.482)
		for to: Vector3 in [Vector3(side*0.120,0.050,-0.470),Vector3(side*0.200,0.050,-0.430),Vector3(side*0.255,0.050,-0.365)]:
			var limb := Props.box(front,Vector3(from.distance_to(to)+0.012,0.030,0.013),(from+to)*0.5-front.position,pink if to.z>-0.44 and to.z< -0.40 else dark)
			limb.rotation.y = -atan2(to.z-from.z,to.x-from.x)
			from = to
		var back := Vector3(side*0.006,0.069,-0.060)
		var line := Props.box(front,Vector3(from.distance_to(back),0.004,0.004),(from+Vector3(0,0.012,0)+back)*0.5-front.position,cord)
		line.basis = Basis(Vector3.RIGHT.cross((back-from).normalized()).normalized(),Vector3.RIGHT.angle_to((back-from).normalized())) if absf(Vector3.RIGHT.dot((back-from).normalized()))<0.999 else Basis.IDENTITY
	# Steigbügel vorn
	L._p(front,[-0.496,0.020,-0.496,0.032,-0.548,0.032,-0.548,0.020],0.090,0.004,steel)
	L._p(front,[-0.500,0.020,-0.500,0.066,-0.536,0.066,-0.536,0.020],0.018,0.002,dark)
	gun.muzzle = -0.556
	gun.top = 0.104
	L._p(root,[-0.020,0.080,-0.024,0.105,-0.200,0.105,-0.210,0.094,-0.080,0.090,-0.070,0.080],0.022,0.003,dark)
	L._mag(gun,[0.030,0.052,-0.030,0.052,-0.026,0.044,0.026,0.044],0.024,dark)
	gun.magazine.position.z = -0.120
	gun.slide.position = Vector3(0,0.088,-0.030)
	gun.slide.set_meta("local",true)
	Props.box(gun.slide,Vector3(0.030,0.010,0.014),O,steel)
	var arrow := Props.pivot(root,Vector3(0,0.072,-0.270))
	bolt(arrow)
	gun.rounds = [arrow]
	gun.lamp_at = Vector3(0,0.012,-0.420)


## Der Bolzen, Spitze nach vorn (auch als Beute und in der Wand).
static func bolt(root: Node3D) -> void:
	Props.cylinder(root,0.0048,0.360,O,Props.material("#d8c9a4",0.0,0.6)).rotation.x = PI*0.5
	Props.taper(root,0.0010,0.0085,0.034,1.0,Vector3(0,0,-0.192),Props.material("#8b959c",0.65,0.3)).rotation.x = -PI*0.5
	for k in 3:
		var fin := Props.box(root,Vector3(0.002,0.016,0.050),Vector3(0,0.009,0.150).rotated(Vector3.BACK,TAU*k/3.0),Props.material("#c84a72",0.0,0.6))
		fin.rotation.z = TAU*k/3.0
