extends RefCounted
## Langwaffen und MPs, jede mit eigenem Umriss aus gefasten Profilen (sidearm_models.gd plate()). Laufachse, Griff,
## Abzug, Magazinplatz und bewegliche Gruppen (slide, front, magazine, lever, bipod) liegen, wo die Animationen in
## first_person_rig.gd und crew_model.gd sie erwarten. tests/gun_models.gd prüft, dass kein Teil in der Luft hängt.

const Props := preload("res://prop_mesh.gd")
const Side := preload("res://sidearm_models.gd")
const More := preload("res://more_guns.gd")
const BORE := 0.064
const O := Vector3.ZERO

## Länge in Metern; die Mündung liegt bei 0,10 minus Länge.
const LENGTHS := {&"police_smg":0.52,&"quiet_smg":0.52,&"machine_pistol":0.38,&"bullpup_smg":0.54,&"bolt_rifle":1.05,&"heavy_mg":1.05}


static func build(root: Node3D, id: StringName, style: StringName) -> Dictionary:
	# Eigener Knoten im Nullpunkt: Die Helfer rechnen mit der Lage des Gelenks, der Träger darf überall stehen.
	root = Props.pivot(root,Vector3.ZERO)
	var length: float = LENGTHS.get(id,More.LENGTHS.get(id,0.88))
	var gun := {"root":root,"id":id,"length":length,"muzzle":0.10-length,"top":0.108,"sight":true}
	gun.front = Props.pivot(root,Vector3(0,0,-length*0.25 if style!=&"break" else -0.13))
	gun.slide = Props.pivot(root,Vector3(0.026,0.072,-0.10))
	gun.magazine = Props.pivot(root,Vector3(0,-0.038,-0.20))
	gun.feed = Props.pivot(gun.magazine,Vector3.ZERO)
	match id:
		&"light_carbine": _carbine(gun)
		&"full_rifle": _assault(gun)
		&"battle_rifle": _battle(gun)
		&"marksman_rifle": _marksman(gun)
		&"bullpup_rifle": _bullpup(gun)
		&"bullpup_smg": _futurist(gun)
		&"police_smg",&"quiet_smg": _police(gun,id==&"quiet_smg")
		&"machine_pistol": _stamped(gun)
		&"pump_shotgun": _pump(gun)
		&"auto_shotgun": _auto(gun)
		&"double_shotgun": _double(gun)
		&"lever_rifle": _lever(gun)
		&"bolt_rifle": _bolt(gun)
		&"light_mg": _belt(gun)
		&"heavy_mg": _heavy(gun)
		_: More.build(gun,load("res://long_gun_models.gd"))
	if gun.sight:
		_p(root,[0.024,0.080,0.016,gun.top+0.0005,-0.008,gun.top+0.0005,-0.018,0.080],0.030,0.003,gun.get("post",_m("#1d2125",0.4,0.5)))
		# Korn steht auf einem Fuß, der bis auf den Lauf reicht.
		var skin: Material = gun.get("post",_m("#1d2125",0.4,0.5))
		var z: float = gun.muzzle+0.030
		Side.plate(gun.get("barrel_in",gun.front),_shift([Vector2(z+0.016,BORE-0.008),Vector2(z+0.007,gun.top+0.001),Vector2(z-0.007,gun.top+0.001),Vector2(z-0.013,BORE-0.008)],gun.get("barrel_in",gun.front)),0.016,0.002,skin)
	var parts := {"slide":gun.slide,"front":gun.front,"magazine":gun.magazine,"stock_feed":gun.feed}
	for extra in ["lever","bipod","barrel_in","extended","lamp_at","cover","rounds","grab"]:
		if gun.has(extra):
			parts[extra] = gun[extra]
	Props.tidy(root,str(id),parts.values(),gun.get("rounds",[]))
	return {"parts":parts,"length":length,"muzzle":gun.muzzle,"top":gun.top}


static func _m(color: String, metal := 0.0, rough := 0.75) -> StandardMaterial3D:
	return Props.material(color,metal,rough)


## Umriss in den Raum eines Gelenks verschieben, das selbst schon vorn sitzt.
static func _shift(outline: Array, joint: Node3D) -> Array:
	return outline.map(func(p: Vector2): return p-Vector2(joint.position.z,joint.position.y))


static func _p(joint: Node3D, points: Array, width: float, bevel: float, skin: Material, x := 0.0) -> MeshInstance3D:
	var outline := []
	for i in range(0,points.size(),2):
		outline.append(Vector2(points[i],points[i+1]))
	return Side.plate(joint,_shift(outline,joint) if joint.position!=Vector3.ZERO and not joint.has_meta("local") else outline,width,bevel,skin,x-joint.position.x if joint.position.x!=0.0 and not joint.has_meta("local") else x)


static func _tube(joint: Node3D, radius: float, from: float, to: float, y: float, skin: Material, x := 0.0) -> MeshInstance3D:
	var pipe := Props.cylinder(joint,radius,absf(from-to),Vector3(x,y,(from+to)*0.5)-joint.position,skin)
	pipe.rotation.x = PI*0.5
	return pipe


static func _b(joint: Node3D, size: Vector3, at: Vector3, skin: Material) -> MeshInstance3D:
	return Props.box(joint,size,at-joint.position,skin)


static func _grip(root: Node3D, skin: Material, metal: Material, width := 0.040) -> void:
	_p(root,[0.034,0.006,0.032,-0.030,0.052,-0.090,0.050,-0.101,-0.002,-0.105,-0.012,-0.062,-0.020,-0.004,-0.020,0.006],width,0.007,skin)
	Side._trigger(root,metal,skin,-0.014,-0.090,-0.044)


## Schiene mit Zähnen, oben auf y.
static func _rail(joint: Node3D, from: float, to: float, y: float, skin: Material, teeth: Material) -> void:
	_p(joint,[from,y-0.010,from,y-0.003,to,y-0.003,to,y-0.010],0.022,0.001,skin)
	for i in floori(absf(from-to)/0.020):
		_b(joint,Vector3(0.026,0.005,0.010),Vector3(0,y-0.0025,from-0.010-i*0.020),teeth)


## Schrotpatrone: rote Hülse, Messingboden hinten.
static func _shell(joint: Node3D, at: Vector3) -> Node3D:
	var shell := Props.pivot(joint,at)
	var tube := Props.cylinder(shell,0.0125,0.046,Vector3(0,0,-0.004),_m("#b3322a",0.0,0.55))
	tube.rotation.x = PI*0.5
	var base := Props.cylinder(shell,0.0140,0.014,Vector3(0,0,0.0205),_m("#c79a45",0.7,0.3))
	base.rotation.x = PI*0.5
	return shell


static func _cartridge(joint: Node3D, radius: float, length: float, at: Vector3) -> void:
	var brass := Props.cylinder(joint,radius,length*0.66,at+Vector3(0,0,length*0.17),_m("#c79a45",0.7,0.3))
	brass.rotation.x = PI*0.5
	var tip := Props.taper(joint,0.0012,radius*0.86,length*0.34,1.0,at-Vector3(0,0,length*0.33),_m("#a8643a",0.6,0.35))
	tip.rotation.x = -PI*0.5


static func _loose_round(gun: Dictionary, at: Vector3) -> void:
	var shell := _shell(gun.root,at)
	shell.hide()
	gun.rounds = [shell]


static func _bolt_knob(gun: Dictionary, skin: Material) -> void:
	# Spannhebel rechts, läuft beim Schuss mit.
	Props.box(gun.slide,Vector3(0.016,0.012,0.046),Vector3(-0.004,0,0),skin)
	Props.box(gun.slide,Vector3(0.022,0.009,0.012),Vector3(0.010,0,0.014),skin)


## Magazin im Raum des Magazingelenks, mit Bodenplatte; die große Ausführung hängt unten dran.
static func _mag(gun: Dictionary, points: Array, width: float, skin: Material, base: Material = null) -> void:
	var outline := []
	for i in range(0,points.size(),2):
		outline.append(Vector2(points[i],points[i+1]))
	Side.plate(gun.feed,outline,width,0.003,skin)
	var low: Array = outline.duplicate()
	low.sort_custom(func(a: Vector2,b: Vector2): return a.y<b.y)
	var one: Vector2 = low[0]
	var two: Vector2 = low[1]
	if one.x<two.x:
		one = low[1]
		two = low[0]
	if base:
		Side.plate(gun.feed,[one+Vector2(0.004,0.004),one+Vector2(0.004,-0.006),two+Vector2(-0.004,-0.006),two+Vector2(-0.004,0.004)],width+0.005,0.002,base)
	if gun.id not in [&"pump_shotgun",&"auto_shotgun",&"double_shotgun",&"lever_rifle",&"bolt_rifle",&"sawed_shotgun",&"anti_rifle",&"crossbow"]:
		_large(gun,one,two,width,skin)


static func _large(gun: Dictionary, one: Vector2, two: Vector2, width: float, skin: Material) -> void:
	var along := (one-two).normalized()
	var down := Vector2(along.y,-along.x)
	if down.y>0.0:
		down = -down
	gun.extended = Side.plate(gun.magazine,[one-down*0.006,one+down*0.048,two+down*0.048,two-down*0.006],width+0.009,0.003,skin)


# ---------------------------------------------------------------- Gewehre

static func _carbine(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var black := _m("#22262a",0.35,0.5)
	var gray := _m("#474f56",0.5,0.4)
	var poly := _m("#17191c",0.05,0.85)
	_p(root,[0.030,0.044,0.030,0.088,0.018,0.100,-0.244,0.100,-0.244,0.044],0.046,0.006,gray)
	_p(root,[0.044,0.050,0.046,0.026,0.034,-0.004,-0.118,-0.008,-0.150,-0.036,-0.246,-0.036,-0.242,0.050],0.042,0.004,black)
	_b(root,Vector3(0.0475,0.018,0.062),Vector3(0,0.074,-0.110),poly)
	_b(root,Vector3(0.050,0.010,0.012),Vector3(0,0.030,-0.004),gray)
	_grip(root,poly,gray)
	_tube(root,0.0155,0.030,0.150,0.066,poly)
	_p(root,[0.062,0.040,0.062,0.084,0.226,0.090,0.236,0.080,0.236,-0.022,0.220,-0.030,0.176,0.022,0.120,0.036],0.034,0.006,black)
	_p(root,[0.232,0.092,0.246,0.088,0.246,-0.026,0.232,-0.032],0.038,0.004,poly)
	var front: Node3D = gun.front
	_p(front,[-0.236,0.038,-0.236,0.090,-0.246,0.100,-0.500,0.100,-0.516,0.088,-0.516,0.046,-0.504,0.034,-0.246,0.034],0.050,0.010,black)
	for i in 6:
		for side in [-1,1]:
			_p(front,[-0.266-i*0.040,0.058,-0.274-i*0.040,0.074,-0.296-i*0.040,0.074,-0.288-i*0.040,0.058],0.003,0.0005,poly,side*0.025)
	_rail(root,0.024,-0.244,0.110,poly,gray)
	_rail(front,-0.244,-0.510,0.110,poly,gray)
	_tube(front,0.0125,-0.500,gun.muzzle+0.02,BORE,gray)
	_tube(front,0.0165,gun.muzzle+0.055,gun.muzzle-0.006,BORE,poly)
	gun.top = 0.110
	_mag(gun,[0.036,0.040,-0.034,0.040,-0.040,-0.036,-0.060,-0.106,0.012,-0.120,0.030,-0.050],0.026,black,gray)
	_bolt_knob(gun,poly)


static func _assault(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var steel := _m("#3a4046",0.6,0.42)
	var dark := _m("#22262a",0.5,0.45)
	var wood := _m("#9a5224",0.03,0.42)
	var deep := _m("#6e3515",0.03,0.5)
	_p(root,[0.044,0.062,0.040,0.004,0.028,-0.006,-0.150,-0.008,-0.250,0.002,-0.262,0.030,-0.262,0.066],0.044,0.003,dark)
	# Deckel mit Rippen
	_p(root,[0.036,0.060,0.034,0.080,0.018,0.098,-0.170,0.100,-0.186,0.086,-0.186,0.060],0.042,0.012,steel)
	for i in 6:
		_b(root,Vector3(0.036,0.0045,0.007),Vector3(0,0.0995,-0.010-i*0.026),dark)
	_grip(root,deep,steel)
	_p(root,[0.036,0.010,0.036,0.062,0.090,0.058,0.270,0.046,0.278,0.036,0.264,-0.062,0.250,-0.066,0.100,0.002],0.036,0.008,wood)
	_p(root,[0.270,0.048,0.284,0.044,0.268,-0.064,0.254,-0.068],0.038,0.003,steel)
	var front: Node3D = gun.front
	_p(root,[-0.176,0.062,-0.176,0.106,-0.226,0.106,-0.236,0.088,-0.236,0.062],0.030,0.004,dark)
	_p(front,[-0.250,0.024,-0.250,0.062,-0.470,0.062,-0.470,0.036,-0.440,0.026,-0.360,0.016],0.050,0.010,wood)
	_p(front,[-0.236,0.072,-0.236,0.104,-0.460,0.102,-0.460,0.072],0.036,0.010,wood)
	for i in 3:
		_b(front,Vector3(0.0515,0.007,0.040),Vector3(0,0.046,-0.300-i*0.056),deep)
	_p(front,[-0.462,0.020,-0.462,0.106,-0.484,0.106,-0.484,0.020],0.044,0.003,steel)
	_tube(front,0.0125,-0.240,gun.muzzle+0.02,BORE,steel)
	_tube(front,0.0095,-0.470,-0.600,0.088,steel)
	_p(front,[-0.584,0.050,-0.584,0.100,-0.606,0.100,-0.616,0.050],0.026,0.003,dark)
	_p(front,[gun.muzzle+0.050,0.046,gun.muzzle+0.050,0.082,gun.muzzle+0.010,0.082,gun.muzzle-0.014,0.046],0.034,0.005,dark)
	gun.top = 0.106
	_mag(gun,[0.038,0.044,-0.030,0.044,-0.048,-0.030,-0.082,-0.094,-0.122,-0.140,-0.066,-0.176,-0.016,-0.120,0.018,-0.050],0.028,dark,steel)
	gun.magazine.position.z = -0.185
	_bolt_knob(gun,steel)


static func _battle(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var park := _m("#4b504c",0.45,0.55)
	var dark := _m("#24282a",0.4,0.5)
	var olive := _m("#4f5a35",0.02,0.85)
	_p(root,[0.040,0.046,0.034,0.090,0.012,0.102,-0.250,0.102,-0.262,0.092,-0.262,0.046],0.042,0.008,park)
	_p(root,[0.048,0.052,0.044,0.010,0.030,-0.006,-0.140,-0.006,-0.156,-0.026,-0.246,-0.026,-0.250,0.052],0.040,0.003,dark)
	_b(root,Vector3(0.0435,0.020,0.070),Vector3(0,0.078,-0.130),dark)
	_grip(root,olive,park)
	_p(root,[0.040,0.020,0.040,0.082,0.080,0.084,0.262,0.078,0.262,-0.050,0.238,-0.054,0.160,0.006,0.084,0.016],0.038,0.007,olive)
	_p(root,[0.258,0.082,0.276,0.078,0.276,-0.052,0.258,-0.056],0.042,0.004,dark)
	var front: Node3D = gun.front
	_p(front,[-0.256,0.026,-0.256,0.092,-0.290,0.098,-0.500,0.090,-0.512,0.080,-0.512,0.042,-0.500,0.032,-0.300,0.022],0.046,0.009,olive)
	for i in 5:
		_b(front,Vector3(0.0475,0.032,0.006),Vector3(0,0.060,-0.310-i*0.036),dark)
	_tube(front,0.0130,-0.500,gun.muzzle+0.02,BORE,park)
	_tube(front,0.0085,-0.500,-0.640,0.090,park)
	_p(front,[-0.626,0.052,-0.626,0.102,-0.646,0.102,-0.650,0.052],0.024,0.003,dark)
	_tube(front,0.0170,gun.muzzle+0.070,gun.muzzle-0.006,BORE,dark)
	# Tragegriff, umgeklappt
	_p(root,[-0.170,0.100,-0.170,0.108,-0.250,0.108,-0.250,0.100],0.030,0.002,dark)
	gun.top = 0.106
	_mag(gun,[0.036,0.040,-0.038,0.040,-0.042,-0.110,0.032,-0.118],0.027,park,dark)
	_bolt_knob(gun,dark)


static func _marksman(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var sand := _m("#b39a6c",0.02,0.82)
	var black := _m("#1e2225",0.35,0.5)
	var gray := _m("#59626a",0.55,0.38)
	_p(root,[0.034,0.042,0.034,0.092,0.024,0.102,-0.262,0.102,-0.262,0.042],0.046,0.005,black)
	_p(root,[0.060,0.052,0.052,0.018,0.034,-0.006,-0.120,-0.008,-0.150,-0.030,-0.250,-0.030,-0.270,0.004,-0.270,0.052],0.050,0.006,sand)
	_b(root,Vector3(0.0475,0.018,0.064),Vector3(0,0.080,-0.120),gray)
	_grip(root,sand,black,0.044)
	# Skelettschaft mit verstellbarer Wange
	_p(root,[0.050,0.044,0.056,0.076,0.246,0.076,0.246,0.052,0.110,0.048],0.040,0.006,sand)
	_p(root,[0.062,0.022,0.060,0.046,0.110,0.050,0.196,-0.010,0.246,-0.010,0.246,-0.046,0.190,-0.044,0.110,0.010],0.036,0.006,sand)
	_p(root,[0.110,0.074,0.116,0.096,0.216,0.096,0.222,0.074],0.036,0.006,black)
	_p(root,[0.242,0.088,0.266,0.084,0.266,-0.050,0.242,-0.056],0.042,0.005,black)
	var front: Node3D = gun.front
	_p(front,[-0.262,0.030,-0.262,0.092,-0.276,0.102,-0.556,0.102,-0.574,0.090,-0.574,0.044,-0.560,0.030],0.052,0.012,sand)
	for i in 7:
		for side in [-1,1]:
			_p(front,[-0.292-i*0.038,0.056,-0.292-i*0.038,0.078,-0.316-i*0.038,0.078,-0.316-i*0.038,0.056],0.003,0.0008,black,side*0.026)
	_rail(root,0.030,-0.262,0.112,black,gray)
	_rail(front,-0.262,-0.566,0.112,black,gray)
	_tube(front,0.0150,-0.560,gun.muzzle+0.02,BORE,gray)
	_p(front,[gun.muzzle+0.056,0.044,gun.muzzle+0.056,0.084,gun.muzzle-0.008,0.084,gun.muzzle-0.008,0.044],0.044,0.008,black)
	for i in 2:
		_b(front,Vector3(0.046,0.018,0.010),Vector3(0,BORE,gun.muzzle+0.036-i*0.022),gray)
	gun.top = 0.112
	_mag(gun,[0.036,0.040,-0.036,0.040,-0.040,-0.076,0.034,-0.082],0.028,black,gray)
	_bolt_knob(gun,gray)


static func _bullpup(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var green := _m("#4c5f43",0.0,0.82)
	var dark := _m("#23282a",0.35,0.5)
	var steel := _m("#646e75",0.6,0.36)
	# Ein Stück vom Schaft bis zum Vordergriff
	_p(root,[0.284,0.096,0.290,0.082,0.290,-0.034,0.276,-0.042,0.150,-0.040,0.120,-0.022,0.030,-0.010,-0.110,-0.008,-0.200,0.006,-0.250,0.018,-0.270,0.040,-0.270,0.078,-0.236,0.092,0.080,0.096],0.054,0.012,green)
	_p(root,[0.284,0.098,0.300,0.092,0.300,-0.036,0.284,-0.046],0.052,0.006,dark)
	for side in [-1,1]:
		_p(root,[0.220,0.060,0.210,0.076,0.040,0.076,0.054,0.060],0.004,0.001,dark,side*0.0270)
	_grip(root,green,dark,0.044)
	# Großer Bügel bis zum Handschutz
	_p(root,[-0.086,-0.006,-0.086,-0.044,-0.100,-0.044,-0.180,-0.018,-0.200,0.006,-0.186,0.008,-0.170,-0.006,-0.098,-0.028,-0.096,-0.006],0.018,0.002,green)
	_p(root,[0.070,0.094,0.060,0.114,-0.220,0.114,-0.240,0.090],0.026,0.004,dark)
	_rail(root,0.060,-0.220,0.122,dark,steel)
	var front: Node3D = gun.front
	_tube(front,0.0215,-0.262,-0.350,BORE,dark)
	_tube(front,0.0130,-0.340,gun.muzzle+0.02,BORE,steel)
	_p(front,[-0.330,0.000,-0.324,0.070,-0.352,0.070,-0.360,0.000,-0.366,-0.070,-0.336,-0.072],0.026,0.007,green)
	_p(front,[-0.440,0.052,-0.440,0.084,-0.476,0.084,-0.476,0.052],0.032,0.005,dark)
	for i in 3:
		_tube(front,0.0170,gun.muzzle+0.060-i*0.022,gun.muzzle+0.046-i*0.022,BORE,dark)
	gun.top = 0.122
	gun.magazine.position.z = 0.175
	_mag(gun,[0.038,0.040,-0.034,0.040,-0.040,-0.060,-0.050,-0.110,0.022,-0.120,0.034,-0.060],0.028,_m("#6f7f6a",0.0,0.5),dark)
	gun.slide.position = Vector3(0.030,0.082,-0.140)
	_bolt_knob(gun,dark)


# ---------------------------------------------------------------- Maschinenpistolen

static func _futurist(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var shell := _m("#2b3036",0.1,0.6)
	var edge := _m("#111417",0.05,0.9)
	var teal := _m("#2f7f86",0.2,0.45)
	_p(root,[0.206,0.090,0.216,0.076,0.216,-0.056,0.200,-0.066,0.120,-0.064,0.086,-0.034,0.060,-0.012,0.020,-0.008,-0.100,-0.008,-0.190,0.004,-0.226,0.030,-0.226,0.076,-0.206,0.090],0.056,0.014,shell)
	# Daumenloch als dunkle Mulde und vorderer Griffbogen
	for side in [-1,1]:
		_p(root,[0.080,-0.012,0.110,0.010,0.110,0.026,0.040,0.026,0.040,0.004],0.003,0.0008,edge,side*0.0280)
		_p(root,[0.196,0.052,0.186,0.066,-0.180,0.066,-0.196,0.052],0.003,0.0008,teal,side*0.0280)
	_grip(root,shell,edge,0.046)
	_p(root,[-0.084,-0.004,-0.084,-0.036,-0.110,-0.072,-0.140,-0.076,-0.156,-0.052,-0.150,-0.004,-0.136,-0.004,-0.138,-0.046,-0.118,-0.052,-0.098,-0.030,-0.096,-0.004],0.036,0.005,shell)
	_p(root,[0.206,0.088,0.226,0.080,0.226,-0.060,0.206,-0.070],0.054,0.007,edge)
	var front: Node3D = gun.front
	_tube(front,0.0220,-0.220,-0.290,BORE,edge)
	_tube(front,0.0115,-0.280,gun.muzzle+0.01,BORE,_m("#6d777e",0.6,0.36))
	_tube(front,0.0160,gun.muzzle+0.050,gun.muzzle-0.006,BORE,edge)
	# Magazin liegt oben quer über dem Gehäuse, halb durchsichtig, darauf die Schiene
	gun.magazine.position = Vector3(0,-0.038,0.075)
	gun.grab = Vector3(-0.012,0.158,-0.050)
	var clear := _m("#8a9a72",0.0,0.25)
	Side.plate(gun.feed,[Vector2(0.095,0.124),Vector2(0.095,0.142),Vector2(0.081,0.148),Vector2(-0.255,0.148),Vector2(-0.265,0.138),Vector2(-0.265,0.124)],0.050,0.004,clear)
	for i in 12:
		Props.box(gun.feed,Vector3(0.0515,0.006,0.010),Vector3(0,0.136,0.065-i*0.026),_m("#b48a4a",0.7,0.35))
	_large(gun,Vector2(0.040,-0.024),Vector2(-0.040,-0.024),0.040,shell)
	_p(root,[-0.180,0.086,-0.180,0.118,-0.206,0.118,-0.216,0.086],0.030,0.004,shell)
	_p(root,[0.040,0.108,0.040,0.119,-0.206,0.119,-0.206,0.108],0.024,0.002,edge)
	_rail(root,0.060,-0.204,0.127,edge,teal)
	gun.top = 0.127
	gun.lamp_at = Vector3(0,0.041,gun.muzzle+0.100)
	gun.slide.position = Vector3(0.030,0.056,-0.160)
	_bolt_knob(gun,edge)


static func _police(gun: Dictionary, quiet: bool) -> void:
	var root: Node3D = gun.root
	var blued := _m("#262c33",0.5,0.40)
	var poly := _m("#17191c",0.05,0.85)
	var steel := _m("#5d676e",0.6,0.38)
	var trim := _m("#1d3a66" if not quiet else "#3c4038",0.1,0.6)
	# Rundes Blechgehäuse mit Sicke
	_p(root,[0.036,0.036,0.036,0.088,0.022,0.100,-0.196,0.100,-0.206,0.090,-0.206,0.036],0.042,0.013,blued)
	_b(root,Vector3(0.0435,0.006,0.200),Vector3(0,0.060,-0.086),steel)
	_b(root,Vector3(0.0435,0.016,0.052),Vector3(0,0.080,-0.096),poly)
	_p(root,[0.040,0.044,0.040,0.004,0.028,-0.006,-0.100,-0.006,-0.112,-0.020,-0.176,-0.020,-0.180,0.044],0.038,0.004,trim)
	_grip(root,trim if not quiet else poly,steel)
	var front: Node3D = gun.front
	if quiet:
		gun.lamp_at = Vector3(0,0.026,gun.muzzle+0.100)
		# Dicker, fest eingebauter Schalldämpfer
		_tube(front,0.0270,-0.200,gun.muzzle+0.004,BORE,poly)
		for i in 5:
			_tube(front,0.0285,-0.236-i*0.030,-0.246-i*0.030,BORE,blued)
		_p(front,[-0.196,0.022,-0.196,0.050,-0.306,0.050,-0.316,0.040,-0.300,0.022],0.044,0.007,trim)
	else:
		_p(front,[-0.200,0.026,-0.200,0.094,-0.300,0.090,-0.312,0.078,-0.312,0.040,-0.296,0.022],0.048,0.012,trim)
		_tube(front,0.0110,-0.300,gun.muzzle+0.01,BORE,steel)
		_tube(front,0.0150,gun.muzzle+0.034,gun.muzzle-0.006,BORE,blued)
	# Ausziehschaft: zwei Stangen an der Endkappe
	_p(root,[0.034,0.028,0.034,0.094,0.052,0.090,0.052,0.028],0.046,0.004,poly)
	for side in [-1,1]:
		_b(root,Vector3(0.007,0.012,0.150),Vector3(side*0.018,0.070,0.120),steel)
	_p(root,[0.184,0.088,0.200,0.092,0.204,0.080,0.204,-0.016,0.192,-0.022,0.184,0.030],0.044,0.004,poly)
	gun.top = 0.102
	gun.magazine.position.z = -0.146
	_mag(gun,[0.026,0.040,-0.026,0.040,-0.034,-0.040,-0.056,-0.112,-0.002,-0.124,0.018,-0.048],0.024,poly,steel)
	gun.slide.position = Vector3(0.024,0.086,-0.150)
	_bolt_knob(gun,steel)


static func _stamped(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var gray := _m("#4c5359",0.5,0.5)
	var dark := _m("#1f2326",0.4,0.5)
	var red := _m("#8e1d1d",0.1,0.6)
	# Kantiges Blechgehäuse, Magazin im Griff
	_p(root,[0.042,-0.002,0.042,0.096,0.036,0.102,-0.206,0.102,-0.212,0.096,-0.212,0.004,-0.196,-0.010,0.034,-0.010],0.048,0.003,gray)
	_b(root,Vector3(0.0495,0.026,0.070),Vector3(0,0.074,-0.100),dark)
	for side in [-1,1]:
		_b(root,Vector3(0.003,0.006,0.200),Vector3(side*0.0245,0.036,-0.086),dark)
	_p(root,[0.036,0.010,0.036,-0.100,-0.024,-0.100,-0.024,0.010],0.042,0.004,dark)
	Side._trigger(root,red,dark,-0.018,-0.092,-0.044,true)
	# Klappschaft aus Draht
	for side in [-1,1]:
		_b(root,Vector3(0.007,0.007,0.090),Vector3(side*0.019,0.060,0.082),gray)
	_p(root,[0.122,0.070,0.130,0.070,0.130,0.006,0.122,0.006],0.046,0.002,gray)
	var front: Node3D = gun.front
	_tube(front,0.0135,-0.208,gun.muzzle+0.004,BORE,dark)
	_tube(front,0.0175,-0.208,-0.226,BORE,gray)
	_p(root,[-0.180,0.006,-0.186,-0.050,-0.196,-0.052,-0.206,0.006],0.022,0.002,red)
	gun.top = 0.106
	gun.magazine.position = Vector3(0,-0.040,0.006)
	Side.plate(gun.feed,[Vector2(0.024,0.030),Vector2(0.024,-0.170),Vector2(-0.024,-0.170),Vector2(-0.024,0.030)],0.030,0.002,dark)
	Side.plate(gun.feed,[Vector2(0.027,-0.166),Vector2(0.027,-0.178),Vector2(-0.027,-0.178),Vector2(-0.027,-0.166)],0.034,0.002,gray)
	_large(gun,Vector2(0.024,-0.174),Vector2(-0.024,-0.174),0.030,dark)
	gun.lamp_at = Vector3(0,0.012,-0.200)
	# Spannknopf oben
	gun.slide.position = Vector3(0,0.106,-0.100)
	Props.box(gun.slide,Vector3(0.012,0.012,0.014),Vector3.ZERO,dark)
	Props.cylinder(gun.slide,0.009,0.007,Vector3(0,0.008,0),red)


# ---------------------------------------------------------------- Flinten

static func _pump(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var blued := _m("#2a3038",0.6,0.34)
	var steel := _m("#6c767d",0.65,0.34)
	var wood := _m("#8a4d26",0.03,0.42)
	var deep := _m("#5f3217",0.03,0.5)
	gun.barrel_in = root
	gun.lamp_at = Vector3(0,0.002,gun.muzzle+0.200)
	_p(root,[0.034,0.016,0.040,0.060,0.022,0.092,-0.010,0.098,-0.250,0.098,-0.250,0.002,-0.100,-0.006,0.010,-0.006],0.044,0.008,blued)
	_b(root,Vector3(0.0455,0.022,0.080),Vector3(0,0.070,-0.130),steel)
	for i in 5:
		# Patronen im Seitenhalter
		_tube(root,0.0085,-0.060-i*0.024,-0.042-i*0.024,0.026,_m("#b3382c",0.0,0.6),-0.027)
	Side._trigger(root,steel,blued,-0.012,-0.092,-0.044)
	_p(root,[0.026,0.084,0.034,0.004,0.040,-0.030,0.072,-0.046,0.110,-0.006,0.268,-0.050,0.284,-0.044,0.290,0.060,0.276,0.066,0.110,0.052],0.040,0.010,wood)
	_p(root,[0.280,0.068,0.300,0.064,0.294,-0.050,0.274,-0.056],0.042,0.005,_m("#17191c",0.0,0.9))
	_tube(root,0.0185,-0.246,gun.muzzle,BORE+0.006,steel)
	_tube(root,0.0160,-0.246,gun.muzzle+0.110,0.030,blued)
	_p(root,[gun.muzzle+0.140,0.018,gun.muzzle+0.140,0.078,gun.muzzle+0.120,0.078,gun.muzzle+0.120,0.018],0.030,0.004,blued)
	# Vorderschaft auf dem Röhrenmagazin
	var front: Node3D = gun.front
	_p(front,[-0.300,0.008,-0.292,0.020,-0.292,0.046,-0.300,0.054,-0.476,0.054,-0.486,0.044,-0.486,0.018,-0.476,0.008],0.056,0.012,wood)
	for i in 7:
		_b(front,Vector3(0.058,0.030,0.006),Vector3(0,0.031,-0.318-i*0.022),deep)
	gun.top = 0.100
	_mag(gun,[0.040,0.040,-0.040,0.040,-0.036,0.030,0.036,0.030],0.026,blued)
	gun.slide.position = Vector3(0.020,0.070,-0.130)
	_loose_round(gun,Vector3(0,0.006,-0.150))
	Props.box(gun.slide,Vector3(0.010,0.014,0.044),Vector3.ZERO,blued)


static func _auto(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var black := _m("#202428",0.35,0.48)
	var poly := _m("#15171a",0.0,0.88)
	var red := _m("#a8242a",0.15,0.45)
	var steel := _m("#737d84",0.65,0.34)
	_p(root,[0.040,0.022,0.044,0.074,0.020,0.098,-0.240,0.100,-0.262,0.090,-0.262,0.010,-0.110,-0.006,0.020,-0.006],0.046,0.006,red)
	_b(root,Vector3(0.0475,0.024,0.090),Vector3(0,0.072,-0.120),black)
	_grip(root,poly,steel)
	_p(root,[0.040,0.020,0.044,0.070,0.120,0.066,0.262,0.070,0.262,-0.040,0.240,-0.046,0.170,0.000,0.090,0.014],0.036,0.007,black)
	_p(root,[0.258,0.074,0.280,0.070,0.280,-0.040,0.258,-0.050],0.042,0.005,poly)
	var front: Node3D = gun.front
	_p(front,[-0.256,0.012,-0.256,0.088,-0.280,0.096,-0.470,0.084,-0.488,0.070,-0.488,0.030,-0.460,0.012],0.052,0.012,black)
	for i in 5:
		for side in [-1,1]:
			_p(front,[-0.290-i*0.036,0.036,-0.300-i*0.036,0.062,-0.314-i*0.036,0.062,-0.304-i*0.036,0.036],0.003,0.0006,red,side*0.026)
	_tube(front,0.0185,-0.470,gun.muzzle,BORE,steel)
	_tube(front,0.0160,-0.470,gun.muzzle+0.080,0.030,black)
	_p(front,[gun.muzzle+0.104,0.018,gun.muzzle+0.104,0.078,gun.muzzle+0.086,0.078,gun.muzzle+0.086,0.018],0.030,0.004,red)
	gun.lamp_at = Vector3(0,0.002,gun.muzzle+0.170)
	_loose_round(gun,Vector3(0,0.006,-0.150))
	# Lüftungsschiene
	_b(front,Vector3(0.011,0.005,0.300),Vector3(0,0.0985,-0.620),black)
	for i in 7:
		_b(front,Vector3(0.007,0.022,0.008),Vector3(0,0.088,-0.490-i*0.042),black)
	gun.top = 0.101
	_mag(gun,[0.040,0.044,-0.040,0.044,-0.036,0.034,0.036,0.034],0.026,black)
	_bolt_knob(gun,steel)


static func _double(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var steel := _m("#66707a",0.65,0.32)
	var brass := _m("#b98d3e",0.7,0.32)
	var wood := _m("#6d3319",0.03,0.38)
	var deep := _m("#4a200f",0.03,0.45)
	_p(root,[0.026,0.010,0.034,0.056,0.022,0.084,-0.020,0.092,-0.130,0.092,-0.130,0.004,-0.110,-0.008,0.000,-0.008],0.052,0.008,brass)
	for side in [-1,1]:
		# Gravierte Seitenplatten und zwei Hähne
		_p(root,[0.012,0.024,0.012,0.058,-0.096,0.070,-0.110,0.050,-0.096,0.022],0.004,0.001,steel,side*0.0265)
		_p(root,[-0.010,0.074,0.014,0.080,0.032,0.106,0.024,0.110,0.006,0.096,-0.012,0.090],0.009,0.002,steel,side*0.015)
	Side._trigger(root,steel,brass,-0.010,-0.094,-0.042)
	_p(root,[-0.066,-0.006,-0.074,-0.006,-0.076,-0.020,-0.070,-0.030,-0.066,-0.028,-0.070,-0.018],0.008,0.001,steel)
	_p(root,[0.020,0.082,0.026,0.000,0.040,-0.034,0.074,-0.048,0.108,-0.010,0.266,-0.056,0.282,-0.050,0.290,0.052,0.274,0.060,0.110,0.046],0.040,0.011,wood)
	_p(root,[0.284,0.060,0.294,0.056,0.286,-0.054,0.274,-0.060],0.040,0.003,brass)
	var front: Node3D = gun.front
	for side in [-1,1]:
		_tube(front,0.0190,-0.124,gun.muzzle,BORE+0.002,steel,side*0.0185)
		_tube(front,0.0140,gun.muzzle+0.010,gun.muzzle-0.001,BORE+0.002,_m("#050607"),side*0.0185)
	_b(front,Vector3(0.010,0.012,0.640),Vector3(0,0.084,-0.448),steel)
	_p(front,[-0.126,0.006,-0.126,0.054,-0.330,0.054,-0.356,0.046,-0.340,0.026,-0.250,0.008],0.054,0.013,wood)
	_p(front,[-0.200,0.020,-0.210,0.036,-0.290,0.038,-0.280,0.024],0.0555,0.001,deep)
	_b(front,Vector3(0.060,0.008,0.012),Vector3(0,0.052,-0.420),brass)
	gun.top = 0.090
	_mag(gun,[0.030,0.048,-0.030,0.048,-0.026,0.040,0.026,0.040],0.024,brass)
	gun.magazine.position.z = -0.070
	# Zwei Patronen in den Kammern, sichtbar beim Aufklappen
	gun.rounds = []
	for side in [-1,1]:
		_tube(front,0.0150,-0.1235,-0.1300,BORE+0.002,_m("#050607"),side*0.0185)
		gun.rounds.append(_shell(front,Vector3(side*0.0185,BORE+0.002,-0.148)-front.position))
	# Verschlusshebel oben
	gun.slide.position = Vector3(0,0.092,0.000)
	Props.box(gun.slide,Vector3(0.012,0.006,0.044),Vector3(0,0.002,0),steel)


# ---------------------------------------------------------------- Repetierer

static func _lever(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var brass := _m("#c79a45",0.7,0.30)
	var blued := _m("#2a313b",0.6,0.34)
	var steel := _m("#77818a",0.65,0.32)
	var wood := _m("#94501f",0.03,0.40)
	_p(root,[0.024,0.012,0.030,0.062,0.014,0.090,-0.030,0.100,-0.250,0.098,-0.250,0.012,-0.230,-0.004,-0.010,-0.006],0.040,0.006,brass)
	_b(root,Vector3(0.0415,0.020,0.050),Vector3(0,0.068,-0.150),blued)
	_p(root,[0.010,0.084,0.034,0.092,0.046,0.114,0.036,0.116,0.020,0.102,0.002,0.100],0.010,0.002,steel)
	_p(root,[-0.030,-0.004,-0.038,-0.004,-0.040,-0.020,-0.034,-0.030,-0.030,-0.026,-0.034,-0.018],0.009,0.001,steel)
	_p(root,[0.018,0.080,0.020,0.004,0.060,-0.018,0.110,-0.008,0.274,-0.062,0.286,-0.056,0.290,0.044,0.276,0.052,0.110,0.044],0.038,0.010,wood)
	_p(root,[0.284,0.052,0.296,0.048,0.292,-0.060,0.278,-0.066],0.038,0.003,brass)
	var lever := Props.pivot(root,Vector3(0,-0.025,-0.045))
	lever.set_meta("local",true)
	_p(lever,[-0.030,0.022,-0.030,-0.004,-0.016,-0.030,0.010,-0.040,0.080,-0.044,0.104,-0.030,0.106,-0.010,0.098,-0.006,0.096,-0.024,0.076,-0.034,0.014,-0.030,-0.008,-0.022,-0.020,-0.002,-0.020,0.022],0.012,0.002,steel)
	gun.lever = lever
	var front: Node3D = gun.front
	_p(front,[-0.244,0.010,-0.244,0.064,-0.440,0.064,-0.450,0.056,-0.440,0.014],0.042,0.012,wood)
	_p(front,[-0.440,0.006,-0.440,0.080,-0.454,0.080,-0.454,0.006],0.044,0.003,brass)
	gun.lamp_at = Vector3(0,0.007,gun.muzzle+0.170)
	# Achtkantlauf
	var pipe := _tube(front,0.0165,-0.244,gun.muzzle,BORE+0.004,blued)
	(pipe.mesh as CylinderMesh).radial_segments = 8
	_tube(front,0.0130,-0.244,gun.muzzle+0.060,0.032,blued)
	_p(front,[gun.muzzle+0.084,0.020,gun.muzzle+0.084,0.080,gun.muzzle+0.070,0.080,gun.muzzle+0.070,0.020],0.026,0.003,brass)
	gun.top = 0.100
	_mag(gun,[0.030,0.040,-0.030,0.040,-0.026,0.032,0.026,0.032],0.022,brass)
	gun.slide.position = Vector3(0,0.098,-0.060)
	# Ladeklappe links, dazu eine einzelne Patrone
	_p(root,[-0.066,0.034,-0.070,0.054,-0.116,0.054,-0.112,0.034],0.003,0.001,blued,-0.020)
	var bullet := Props.pivot(root,Vector3(-0.012,0.044,-0.100))
	_cartridge(bullet,0.0058,0.052,O)
	bullet.hide()
	gun.rounds = [bullet]
	Props.box(gun.slide,Vector3(0.016,0.008,0.060),Vector3.ZERO,steel)


static func _bolt(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var wood := _m("#7a4a2a",0.03,0.40)
	var deep := _m("#4b2a16",0.03,0.5)
	var blued := _m("#252b33",0.6,0.32)
	var steel := _m("#8b959c",0.7,0.28)
	# Durchgehender Schaft mit Backe
	_p(root,[0.300,0.052,0.302,-0.058,0.280,-0.064,0.120,-0.012,0.076,-0.050,0.040,-0.038,0.024,-0.006,-0.110,-0.008,-0.250,0.004,-0.520,0.026,-0.540,0.040,-0.530,0.056,0.030,0.056,0.090,0.040,0.130,0.062,0.240,0.064],0.044,0.011,wood)
	_p(root,[0.296,0.056,0.312,0.052,0.312,-0.058,0.296,-0.066],0.044,0.005,_m("#17191c",0.0,0.9))
	_p(root,[-0.500,0.024,-0.510,0.056,-0.540,0.054,-0.548,0.040,-0.536,0.026],0.0455,0.010,deep)
	Side._trigger(root,steel,blued,-0.014,-0.090,-0.040)
	_tube(root,0.0215,0.040,-0.280,0.070,blued)
	_tube(root,0.0175,0.074,0.030,0.070,steel)
	_b(root,Vector3(0.030,0.010,0.090),Vector3(0.008,0.078,-0.100),steel)
	var front: Node3D = gun.front
	var barrel := Props.taper(front,0.0120,0.0195,absf(gun.muzzle+0.270),1.0,Vector3(0,0.066,(gun.muzzle-0.270)*0.5)-front.position,blued)
	barrel.rotation.x = -PI*0.5
	_tube(front,0.0145,gun.muzzle+0.018,gun.muzzle-0.002,0.066,blued)
	gun.top = 0.100
	# Hintere und vordere Basis fürs Glas
	_p(root,[0.036,0.080,0.032,0.101,-0.204,0.101,-0.212,0.080],0.022,0.003,blued)
	_mag(gun,[0.040,0.050,-0.040,0.050,-0.036,0.022,0.036,0.022],0.030,blued)
	gun.slide.position = Vector3(0.018,0.070,0.030)
	# Ladestreifen mit fünf Patronen
	var clip := Props.pivot(root,Vector3(0,0.048,-0.100))
	for i in 5:
		_cartridge(clip,0.0056,0.062,Vector3(0,i*0.0118-0.012,0))
	Props.box(clip,Vector3(0.015,0.066,0.005),Vector3(0,0.012,0.032),steel)
	clip.hide()
	gun.rounds = [clip]
	gun.slide.set_meta("local",true)
	Props.box(gun.slide,Vector3(0.036,0.010,0.012),Vector3(0.012,-0.006,0),steel).rotation.z = -0.5
	Props.ellipsoid(gun.slide,Vector3(0.012,0.012,0.012),Vector3(0.032,-0.018,0),steel)


# ---------------------------------------------------------------- Maschinengewehre

static func _belt(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var black := _m("#24282c",0.4,0.5)
	var green := _m("#56603f",0.05,0.8)
	var steel := _m("#626c73",0.6,0.38)
	var brass := _m("#b48a4a",0.7,0.35)
	_p(root,[0.044,0.004,0.048,0.078,0.036,0.092,-0.300,0.092,-0.312,0.080,-0.312,0.004,-0.290,-0.008,0.030,-0.008],0.066,0.006,black)
	# Zuführdeckel
	var cover := Props.pivot(root,Vector3(0,0.090,-0.230))
	gun.cover = cover
	_p(cover,[0.010,0.088,-0.004,0.110,-0.220,0.110,-0.236,0.088],0.058,0.007,green)
	_tray(root,-0.012,-0.214,0.0945,0.044,black,brass)
	_grip(root,black,steel)
	_p(root,[0.040,0.016,0.044,0.082,0.080,0.084,0.262,0.080,0.262,-0.044,0.236,-0.050,0.160,0.004,0.086,0.012],0.040,0.007,green)
	_p(root,[0.258,0.084,0.280,0.080,0.280,-0.046,0.258,-0.054],0.046,0.005,black)
	var front: Node3D = gun.front
	_p(front,[-0.306,0.018,-0.306,0.084,-0.318,0.094,-0.500,0.094,-0.516,0.082,-0.516,0.036,-0.496,0.018],0.060,0.012,green)
	for i in 5:
		for side in [-1,1]:
			_p(front,[-0.334-i*0.034,0.044,-0.334-i*0.034,0.070,-0.352-i*0.034,0.070,-0.352-i*0.034,0.044],0.003,0.0008,black,side*0.030)
	_tube(front,0.0190,-0.500,gun.muzzle+0.02,BORE,steel)
	_tube(front,0.0095,-0.500,-0.640,0.034,steel)
	_p(front,[-0.622,0.024,-0.622,0.084,-0.646,0.084,-0.646,0.024],0.034,0.004,black)
	_p(front,[gun.muzzle+0.056,0.042,gun.muzzle+0.056,0.086,gun.muzzle+0.010,0.080,gun.muzzle-0.008,0.080,gun.muzzle-0.008,0.048,gun.muzzle+0.010,0.048],0.042,0.006,black)
	# Zweibein, angelegt
	for side in [-1,1]:
		_p(front,[-0.632,0.010,-0.632,0.032,-0.440,0.022,-0.420,0.012,-0.424,0.004,-0.446,0.006],0.010,0.002,steel,side*0.020)
	# Tragegriff
	_p(root,[-0.170,0.040,-0.166,0.084,-0.190,0.094,-0.290,0.094,-0.290,0.082,-0.192,0.080,-0.184,0.040],0.018,0.003,steel,-0.040)
	gun.top = 0.112
	_rail(cover,-0.020,-0.200,0.114,black,steel)
	gun.top = 0.114
	gun.magazine.position = Vector3(0,-0.038,-0.170)
	gun.grab = Vector3(-0.056,-0.035,0.030)
	Side.plate(gun.feed,[Vector2(0.080,0.032),Vector2(0.080,-0.092),Vector2(-0.080,-0.092),Vector2(-0.080,0.032)],0.090,0.006,green)
	Side.plate(gun.feed,[Vector2(0.066,-0.010),Vector2(0.066,-0.070),Vector2(-0.066,-0.070),Vector2(-0.066,-0.010)],0.0935,0.002,black)
	_large(gun,Vector2(0.070,-0.090),Vector2(-0.070,-0.090),0.082,green)
	_belts(gun,brass)
	gun.slide.position = Vector3(0.034,0.052,-0.090)
	_bolt_knob(gun,steel)


## Unter dem Deckel: Rinne mit dem Gurt darin.
static func _tray(root: Node3D, from: float, to: float, y: float, width: float, skin: Material, brass: Material) -> void:
	_p(root,[from,y-0.012,from,y-0.004,to,y-0.004,to,y-0.012],width,0.001,skin)
	for i in 3:
		_tube(root,0.0062,-0.140,-0.196,y-0.0005,brass,-0.016+i*0.015)


static func _belts(gun: Dictionary, brass: Material) -> void:
	# Gurt vom Kasten hoch in den Zuführer, Patrone an Patrone
	for i in 8:
		var turn := i/7.0
		var at := Vector3(-0.046-0.012*sin(turn*PI),0.020+turn*0.104,0.0)
		var shell := Props.cylinder(gun.feed,0.0068,0.058,at,brass)
		shell.rotation.x = PI*0.5
	Props.box(gun.feed,Vector3(0.026,0.010,0.050),Vector3(-0.034,0.128,0),brass)


static func _heavy(gun: Dictionary) -> void:
	var root: Node3D = gun.root
	var iron := _m("#3a4149",0.6,0.42)
	var dark := _m("#1e2226",0.45,0.5)
	var steel := _m("#737e86",0.65,0.36)
	var brass := _m("#b48a4a",0.7,0.35)
	var hazard := _m("#d9b23c",0.1,0.6)
	_p(root,[0.060,0.000,0.060,0.096,0.050,0.106,-0.350,0.106,-0.364,0.094,-0.364,0.000,-0.350,-0.010,0.050,-0.010],0.082,0.007,iron)
	var cover := Props.pivot(root,Vector3(0,0.104,-0.250))
	gun.cover = cover
	_p(cover,[0.020,0.102,0.010,0.122,-0.240,0.122,-0.256,0.102],0.066,0.006,dark)
	_tray(root,-0.004,-0.234,0.1085,0.050,iron,brass)
	for side in [-1,1]:
		_p(root,[0.030,0.024,0.030,0.066,-0.300,0.066,-0.316,0.046,-0.300,0.024],0.004,0.001,dark,side*0.041)
		for i in 3:
			_tube(root,0.006,-0.340,-0.326,0.020+i*0.034,steel,side*0.040)
	_grip(root,dark,steel,0.044)
	_p(root,[0.056,0.010,0.056,0.090,0.100,0.090,0.264,0.082,0.264,-0.050,0.236,-0.056,0.150,0.004],0.050,0.008,dark)
	_p(root,[0.260,0.088,0.286,0.084,0.286,-0.052,0.260,-0.060],0.056,0.006,_m("#111315",0.0,0.9))
	var front: Node3D = gun.front
	# Durchlöcherter Kühlmantel
	_tube(front,0.0360,-0.356,-0.640,BORE,iron)
	for ring in 7:
		for k in 6:
			var angle := k*TAU/6.0+(ring%2)*PI/6.0
			var hole := Props.box(front,Vector3(0.012,0.006,0.020),Vector3(sin(angle)*0.0345,BORE+cos(angle)*0.0345,-0.386-ring*0.038)-front.position,dark)
			hole.rotation.z = -angle
	_tube(front,0.0400,-0.636,-0.656,BORE,dark)
	_tube(front,0.0200,-0.640,gun.muzzle+0.02,BORE,steel)
	_p(front,[gun.muzzle+0.080,0.030,gun.muzzle+0.080,0.098,gun.muzzle+0.050,0.106,gun.muzzle-0.010,0.098,gun.muzzle-0.010,0.030,gun.muzzle+0.050,0.022],0.064,0.010,dark)
	for i in 2:
		_b(front,Vector3(0.066,0.030,0.014),Vector3(0,BORE,gun.muzzle+0.050-i*0.030),steel)
	_p(root,[-0.180,0.040,-0.176,0.096,-0.196,0.106,-0.300,0.106,-0.316,0.094,-0.316,0.030,-0.302,0.030,-0.302,0.090,-0.194,0.092,-0.194,0.040],0.018,0.003,steel,-0.048)
	gun.top = 0.124
	gun.magazine.position = Vector3(0,-0.038,-0.200)
	gun.grab = Vector3(-0.062,-0.035,0.030)
	Side.plate(gun.feed,[Vector2(0.092,0.030),Vector2(0.092,-0.100),Vector2(-0.092,-0.100),Vector2(-0.092,0.030)],0.104,0.007,dark)
	Side.plate(gun.feed,[Vector2(0.076,-0.030),Vector2(0.076,-0.050),Vector2(-0.076,-0.050),Vector2(-0.076,-0.030)],0.1075,0.001,hazard)
	_large(gun,Vector2(0.080,-0.098),Vector2(-0.080,-0.098),0.094,dark)
	gun.lamp_at = Vector3(0,0.031,-0.800)
	_belts(gun,brass)
	gun.slide.position = Vector3(0.042,0.080,-0.110)
	_bolt_knob(gun,steel)
	var bipod := Props.pivot(root,Vector3(0,-0.025,-0.440))
	_p(root,[-0.420,-0.034,-0.420,0.030,-0.460,0.030,-0.460,-0.034],0.040,0.004,dark)
	for side in [-1,1]:
		var foot := Props.box(bipod,Vector3(0.026,0.42,0.034),Vector3(side*0.090,-0.190,0),iron)
		foot.rotation.z = side*0.41
		Props.box(bipod,Vector3(0.060,0.016,0.060),Vector3(side*0.172,-0.384,0),dark)
	gun.bipod = bipod


# ---------------------------------------------------------------- Raketen- und Flammenwerfer

static func launcher(root: Node3D, style: StringName) -> Dictionary:
	root = Props.pivot(root,Vector3.ZERO)
	var rocket := style==&"launcher"
	var gun := {"root":root,"id":style}
	gun.front = Props.pivot(root,Vector3(0,0,-0.25))
	gun.slide = Props.pivot(root,Vector3(0.035,0.065,-0.10))
	gun.magazine = Props.pivot(root,Vector3(0,-0.030,-0.22))
	gun.feed = Props.pivot(gun.magazine,Vector3.ZERO)
	var dark := _m("#22272a",0.4,0.5)
	var poly := _m("#17191c",0.05,0.88)
	var steel := _m("#69737a",0.6,0.38)
	var muzzle := -0.72 if rocket else -0.66
	var front: Node3D = gun.front
	if rocket:
		var green := _m("#566441",0.08,0.75)
		var wood := _m("#8a4d26",0.03,0.45)
		_tube(root,0.0520,0.380,-0.640,0.070,green)
		_tube(root,0.0590,-0.590,-0.645,0.070,dark)
		for z: float in [0.050,-0.330]:
			_tube(root,0.0560,z+0.012,z-0.012,0.070,dark)
		var cone := Props.taper(root,0.0520,0.0920,0.130,1.0,Vector3(0,0.070,0.430),dark)
		cone.rotation.x = -PI*0.5
		_p(root,[0.260,0.010,0.270,0.060,0.250,0.110,0.110,0.110,0.090,0.060,0.100,0.010],0.112,0.012,wood)
		_p(root,[0.050,-0.004,0.050,0.026,-0.140,0.026,-0.150,0.010,-0.120,-0.008],0.044,0.005,dark)
		_grip(root,poly,steel,0.042)
		_p(front,[-0.290,0.022,-0.286,-0.060,-0.296,-0.068,-0.326,-0.068,-0.336,-0.056,-0.332,0.022],0.036,0.008,wood)
		# Visiersteg über dem Rohr: Die Blickachse bleibt frei.
		for z: float in [0.010,-0.420]:
			_p(root,[z+0.020,0.116,z+0.010,0.186,z-0.010,0.186,z-0.020,0.116],0.014,0.002,dark)
		_p(root,[0.060,0.182,0.056,0.193,-0.680,0.193,-0.694,0.182],0.020,0.003,dark)
		_p(root,[-0.670,0.184,-0.676,0.193,-0.700,0.193,-0.700,0.184],0.016,0.002,dark)
		Props.box(gun.slide,Vector3(0.022,0.030,0.060),Vector3(0.018,0.0,0.0),poly)
		# Die Rakete steckt vorn im Rohr.
		var red := _m("#9a2f24",0.15,0.5)
		var shaft := Props.cylinder(gun.feed,0.040,0.110,Vector3(0,0.100,-0.440),steel)
		shaft.rotation.x = PI*0.5
		var belly := Props.taper(gun.feed,0.0640,0.0400,0.070,1.0,Vector3(0,0.100,-0.500),red)
		belly.rotation.x = -PI*0.5
		var nose := Props.taper(gun.feed,0.0640,0.0070,0.170,1.0,Vector3(0,0.100,-0.620),red)
		nose.rotation.x = PI*0.5
		Props.tidy(root,"launcher",[gun.feed])
		return {"parts":{"slide":gun.slide,"front":front,"magazine":gun.magazine,"stock_feed":gun.feed,"grab":Vector3(-0.050,0.080,-0.470),"lamp_at":Vector3(0,0.008,-0.560)},"length":0.72,"muzzle":muzzle,"top":0.193}
	var orange := _m("#d8692a",0.2,0.5)
	var brass := _m("#b98d3e",0.7,0.32)
	_p(root,[0.050,0.010,0.050,0.086,0.030,0.098,-0.250,0.098,-0.276,0.080,-0.276,0.024,-0.250,0.004,-0.100,-0.006,0.030,-0.006],0.056,0.009,orange)
	for side in [-1,1]:
		_p(root,[0.026,0.034,0.026,0.066,-0.224,0.066,-0.240,0.050,-0.224,0.034],0.004,0.001,dark,side*0.028)
	_grip(root,poly,steel,0.042)
	_p(root,[0.046,0.016,0.048,0.080,0.200,0.076,0.210,0.066,0.210,-0.020,0.190,-0.026,0.120,0.012],0.044,0.007,poly)
	_tube(root,0.0220,-0.270,-0.620,0.066,steel)
	for i in 5:
		_tube(root,0.0270,-0.310-i*0.050,-0.326-i*0.050,0.066,dark)
	_tube(root,0.0350,-0.590,-0.680,0.066,dark)
	_tube(root,0.0240,-0.670,-0.684,0.066,_m("#3a1a10",0.3,0.7))
	_tube(root,0.0080,-0.250,-0.640,0.034,brass)
	_p(root,[-0.596,0.026,-0.596,0.056,-0.636,0.056,-0.636,0.026],0.020,0.003,brass)
	_p(front,[-0.290,0.014,-0.290,0.056,-0.420,0.056,-0.430,0.044,-0.420,0.016],0.056,0.010,poly)
	Props.box(gun.slide,Vector3(0.016,0.016,0.050),Vector3(-0.002,0.0,0.0),brass)
	# Gaskartusche, so groß wie eine Pistole
	Props.cylinder(gun.feed,0.0400,0.135,Vector3(0,-0.052,0),_m("#c8452e",0.35,0.42))
	Props.cylinder(gun.feed,0.0412,0.030,Vector3(0,-0.066,0),_m("#efe6cf"))
	Props.taper(gun.feed,0.0180,0.0400,0.026,1.0,Vector3(0,0.028,0),_m("#c8452e",0.35,0.42))
	Props.cylinder(gun.feed,0.0160,0.040,Vector3(0,0.046,0),brass)
	var pilot := _m("#ffb347")
	pilot.emission_enabled = true
	pilot.emission = Color("#ff8a2a")
	pilot.emission_energy_multiplier = 1.6
	Props.taper(root,0.002,0.010,0.050,1.0,Vector3(0,0.034,-0.660),pilot).rotation.x = -PI*0.5
	_p(root,[muzzle+0.044,0.090,muzzle+0.036,0.100,muzzle+0.022,0.100,muzzle+0.012,0.090],0.014,0.002,dark)
	Props.tidy(root,"flamethrower",[gun.feed])
	return {"parts":{"slide":gun.slide,"front":front,"magazine":gun.magazine,"stock_feed":gun.feed,"grab":Vector3(-0.046,-0.055,0.012),"lamp_at":Vector3(0,0.016,-0.630)},"length":0.72,"muzzle":muzzle,"top":0.099}
