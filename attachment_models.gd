extends RefCounted
## Anbauteile außer Visieren: Mündungen, Magazine, Waffenlampe. Dieselben Modelle an der Waffe (weapon_models.gd), am Boden
## und im Inventar (item_models.gd). Achsen wie bei den Waffen: vorn ist -Z, oben +Y.
## Jedes Teil besteht aus wenigen fertigen Netzen, die nur einmal gebaut werden. Die Zahl der Netze ohne "detail" darf sich
## nicht ändern: An ihrer Nummer hängt die Lackierung (paint_kit.gd).

const Props := preload("res://prop_mesh.gd")
const Side := preload("res://sidearm_models.gd")
static var _made := {}


static func surfaces() -> Dictionary:
	return {"dark":Props.material("#202629",0.27),"steel":Props.material("#525d63",0.64,0.42),"black":Props.material("#14171a",0.3,0.6),
		"brass":Props.material("#b48a4a",0.7,0.35),"tan":Props.material("#ab7951",0.25)}


# ---------------------------------------------------------------- Mündungen, Ursprung = Laufende

## Kompensator: drei offene Kammern zwischen Prallscheiben, oben und unten Stege.
static func brake(parent: Node3D, at: Vector3, mat: Dictionary) -> MeshInstance3D:
	var body := _piece(parent,"brake",at,mat.dark,func(s: Shape):
		s.lathe([[0.012,0.0],[0.012,0.0165],[0.009,0.0190],[-0.006,0.0190],[-0.008,0.0125],[-0.068,0.0125],[-0.068,0.0075],[-0.050,0.0075],[-0.050,0.0]],8)
		for z: float in [-0.012,-0.029,-0.046,-0.063]:
			s.lathe([[z+0.0035,0.0],[z+0.0035,0.0215],[z+0.0015,0.0240],[z-0.0025,0.0240],[z-0.0045,0.0215],[z-0.0045,0.0125]],8)
		s.block(Vector3(0.013,0.0055,0.056),Vector3(0,0.0205,-0.038))
		s.block(Vector3(0.020,0.0070,0.056),Vector3(0,-0.0195,-0.038)))
	_detail(body,"brake_ports",mat.black,func(s: Shape):
		for z: float in [-0.0205,-0.0375,-0.0545]:
			s.block(Vector3(0.0270,0.0120,0.0085),Vector3(0,0,z))
			s.block(Vector3(0.0060,0.0020,0.0080),Vector3(0,0.0228,z)))
	return body


## Würgebohrung: Rändelring, schlankes Rohr mit Langlöchern und gezackter Krone.
static func choke(parent: Node3D, at: Vector3, mat: Dictionary) -> MeshInstance3D:
	var body := _piece(parent,"choke",at,mat.steel,func(s: Shape):
		s.lathe([[0.010,0.0],[0.010,0.0205],[-0.010,0.0205]],28,0.0012)
		s.lathe([[-0.010,0.0205],[-0.014,0.0178],[-0.046,0.0178],[-0.048,0.0168],[-0.048,0.0118],[-0.020,0.0118],[-0.020,0.0]],12)
		for k in 6:
			s.block(Vector3(0.0078,0.0052,0.011),Vector3(0,0.0148,-0.0525),Basis(Vector3.BACK,TAU*k/6)))
	_detail(body,"choke_slots",mat.black,func(s: Shape):
		for k in 6:
			s.block(Vector3(0.0048,0.0020,0.020),Vector3(0,0.0170,-0.031),Basis(Vector3.BACK,TAU*(k+0.5)/6))
		s.lathe([[-0.040,0.0],[-0.040,0.0117],[-0.041,0.0117],[-0.041,0.0]],12))
	return body


## Schalldämpfer: Überwurfmutter, geriffeltes Mittelstück, Ringnuten und Endkappe mit Bohrung.
static func suppressor(parent: Node3D, at: Vector3, mat: Dictionary) -> MeshInstance3D:
	var body := _piece(parent,"suppressor",at,mat.dark,func(s: Shape):
		s.lathe([[0.010,0.0],[0.010,0.0200],[-0.008,0.0200],[-0.010,0.0225]],8)
		s.lathe([[-0.009,0.0],[-0.009,0.0225],[-0.022,0.0290],[-0.050,0.0290],[-0.052,0.0262],[-0.056,0.0262],[-0.058,0.0290],[-0.064,0.0290],[-0.064,0.0]],16)
		s.lathe([[-0.063,0.0],[-0.063,0.0288],[-0.129,0.0288],[-0.129,0.0]],32,0.0028)
		s.lathe([[-0.128,0.0],[-0.128,0.0290],[-0.134,0.0290],[-0.136,0.0262],[-0.140,0.0262],[-0.142,0.0290],[-0.178,0.0290],[-0.187,0.0240],[-0.190,0.0240],[-0.190,0.0170],[-0.186,0.0170],[-0.186,0.0085],[-0.160,0.0085],[-0.160,0.0]],16))
	_detail(body,"suppressor_rings",mat.steel,func(s: Shape):
		for z: float in [-0.054,-0.138]:
			s.lathe([[z+0.0016,0.0262],[z+0.0016,0.0272],[z-0.0016,0.0272],[z-0.0016,0.0262]],16)
		s.lathe([[-0.180,0.0],[-0.180,0.0084],[-0.181,0.0084],[-0.181,0.0]],12))
	return body


## Verstärkte Mündung: Sechskant, achteckiger Stahlblock mit Kühlschlitzen, Messingring, Gewinde für den nächsten Aufsatz.
static func piercer(parent: Node3D, at: Vector3, mat: Dictionary) -> MeshInstance3D:
	var body := _piece(parent,"piercer",at,mat.steel,func(s: Shape):
		s.lathe([[0.008,0.0],[0.008,0.0225],[0.005,0.0245],[-0.009,0.0245],[-0.012,0.0220]],6)
		s.lathe([[-0.0115,0.0],[-0.0115,0.0210],[-0.016,0.0210],[-0.021,0.0275],[-0.047,0.0275],[-0.053,0.0225],[-0.060,0.0190],[-0.074,0.0190],[-0.077,0.0165],[-0.077,0.0090],[-0.050,0.0090],[-0.050,0.0]],8,0.0,PI/8.0))
	_piece(body,"piercer_neck",Vector3.ZERO,mat.black,func(s: Shape):
		s.lathe([[-0.0125,0.0],[-0.0125,0.0225],[-0.0155,0.0225],[-0.0155,0.0]],16))
	_piece(body,"piercer_ring",Vector3.ZERO,mat.brass,func(s: Shape):
		s.lathe([[-0.050,0.0],[-0.050,0.0262],[-0.052,0.0268],[-0.055,0.0268],[-0.057,0.0252],[-0.057,0.0]],16))
	_piece(body,"piercer_thread",Vector3.ZERO,mat.black,func(s: Shape):
		for k in 4:
			var z := -0.0605-k*0.0032
			s.lathe([[z,0.0188],[z-0.0008,0.0208],[z-0.0018,0.0208],[z-0.0026,0.0188]],12))
	_detail(body,"piercer_slots",mat.black,func(s: Shape):
		for k in 8:
			s.block(Vector3(0.0060,0.0016,0.018),Vector3(0,0.0254,-0.034),Basis(Vector3.BACK,TAU*k/8))
		s.lathe([[-0.070,0.0],[-0.070,0.0089],[-0.071,0.0089],[-0.071,0.0]],12))
	return body


# ---------------------------------------------------------------- Waffenlampe

static func lamp(parent: Node3D, mat: Dictionary, glass: Material) -> void:
	_piece(parent,"lamp_mount",Vector3.ZERO,mat.dark,func(s: Shape):
		s.plate([Vector2(0.042,0.014),Vector2(0.036,-0.002),Vector2(-0.010,-0.002),Vector2(-0.018,0.014)],0.025,0.003)
		s.block(Vector3(0.030,0.006,0.010),Vector3(0,0.006,0.018)))
	var body := _piece(parent,"lamp_body",Vector3(0,-0.012,0),mat.black,func(s: Shape):
		s.lathe([[0.041,0.0],[0.041,0.0095],[0.039,0.0118],[0.031,0.0118],[0.030,0.0105]],12)
		s.lathe([[0.030,0.0126],[0.006,0.0126]],24,0.0010)
		s.lathe([[0.006,0.0126],[-0.008,0.0126],[-0.018,0.0168],[-0.036,0.0168]],12)
		s.lathe([[-0.036,0.0168],[-0.0365,0.0144],[-0.030,0.0144],[-0.030,0.0]],12)
		for k in 6:
			s.block(Vector3(0.0072,0.0026,0.004),Vector3(0,0.0152,-0.0378),Basis(Vector3.BACK,TAU*k/6)))
	_detail(body,"lamp_trim",mat.steel,func(s: Shape):
		s.lathe([[0.043,0.0],[0.043,0.0060],[0.041,0.0060]],8)
		s.lathe([[-0.0205,0.0166],[-0.0210,0.0176],[-0.0245,0.0176],[-0.0250,0.0166]],12))
	_piece(parent,"lamp_glass",Vector3(0,-0.012,0),glass,func(s: Shape):
		s.lathe([[-0.030,0.0],[-0.030,0.0142],[-0.034,0.0142],[-0.0355,0.0]],12))


# ---------------------------------------------------------------- Magazine, Ursprung = Sockel an der Waffe

## Umriss eines gebogenen Stangenmagazins zwischen zwei Höhen: (z, y).
static func _curve(high: float, low: float, depth: float, bend: float, wider := 0.0) -> Array:
	var back := []
	var front := []
	for k in 6:
		var t := k/5.0
		var y := lerpf(high,low,t)
		var middle := -bend*t*t
		back.append(Vector2(middle+depth*0.5+wider,y+t*bend*0.35))
		front.push_front(Vector2(middle-depth*0.5-wider,y-t*bend*0.35))
	return back+front


static func _bands(s: Shape, high: float, low: float, depth: float, bend: float, width: float, rows: Array) -> void:
	for t: float in rows:
		var y := lerpf(high,low,t)
		s.block(Vector3(width+0.0056,0.0075,depth*0.80),Vector3(0,y,-bend*t*t),Basis(Vector3.RIGHT,-t*bend*7.0))


## Erweitertes Magazin für Waffen ohne eigenes: lang, gebogen, mit Sicken und Bodenplatte.
static func extended(parent: Node3D, at: Vector3, mat: Dictionary) -> MeshInstance3D:
	var body := _piece(parent,"extended",at,mat.steel,func(s: Shape):
		s.plate(_curve(0.082,-0.082,0.064,0.024),0.038,0.004)
		_bands(s,0.082,-0.082,0.064,0.024,0.038,[0.50,0.62,0.74,0.86]))
	_detail(body,"extended_floor",mat.black,func(s: Shape):
		s.plate([Vector2(0.014,-0.071),Vector2(0.017,-0.086),Vector2(-0.058,-0.099),Vector2(-0.060,-0.085)],0.045,0.003)
		for k in 5:
			s.block(Vector3(0.0394,0.0050,0.0050),Vector3(0,0.056-k*0.013,0.014)))
	return body


## Schnellwechselmagazin: zwei Magazine mit Klammer, das zweite steckt griffbereit daneben, unten eine Zugschlaufe.
## Bei Pistolen sitzt nur ein längerer Boden mit Schlaufe unter dem Griff.
static func quick(parent: Node3D, mat: Dictionary, pistol: bool) -> void:
	if pistol:
		var foot := _piece(parent,"quick_pistol",Vector3.ZERO,mat.dark,func(s: Shape):
			s.plate([Vector2(0.030,-0.004),Vector2(0.040,-0.044),Vector2(-0.021,-0.049),Vector2(-0.030,-0.006)],0.036,0.003)
			# Kern im Griff, damit auch bei kurzen Griffen keine Lücke bleibt.
			s.block(Vector3(0.026,0.050,0.036),Vector3(0,0.012,0.004))
			for k in 3:
				s.block(Vector3(0.0392,0.0040,0.044),Vector3(0,-0.015-k*0.010,0.002+k*0.0025),Basis(Vector3.RIGHT,-0.08)))
		_piece(parent,"quick_pistol_loop",Vector3.ZERO,mat.tan,func(s: Shape): _loop(s,Vector3(0,-0.049,0.009),0.050,0.030))
		_piece(foot,"quick_pistol_plate",Vector3.ZERO,mat.steel,func(s: Shape):
			s.plate([Vector2(0.043,-0.042),Vector2(0.044,-0.051),Vector2(-0.024,-0.056),Vector2(-0.024,-0.047)],0.042,0.002))
		return
	var main := _piece(parent,"quick_main",Vector3.ZERO,mat.dark,func(s: Shape):
		s.plate(_curve(0.053,-0.104,0.064,0.020),0.036,0.004)
		_bands(s,0.053,-0.104,0.064,0.020,0.036,[0.44,0.90]))
	_piece(parent,"quick_grip",Vector3.ZERO,mat.tan,func(s: Shape):
		# Klammer um beide Magazine, darunter die Schlaufe.
		for y: float in [-0.036,-0.070]:
			s.block(Vector3(0.0855,0.0130,0.0700),Vector3(-0.0205,y,-0.020*pow((0.053-y)/0.157,2.0)-0.001))
		s.block(Vector3(0.0100,0.0480,0.0720),Vector3(-0.0205,-0.053,-0.009))
		_loop(s,Vector3(0,-0.106,-0.021),0.050,0.030))
	_piece(parent,"quick_spare",Vector3(-0.041,-0.018,0.002),mat.steel,func(s: Shape):
		s.plate(_curve(0.030,-0.104,0.062,0.020),0.034,0.004)
		_bands(s,0.030,-0.104,0.062,0.020,0.034,[0.86])
		s.plate([Vector2(0.014,-0.096),Vector2(0.016,-0.108),Vector2(-0.056,-0.118),Vector2(-0.058,-0.108)],0.039,0.002))
	_detail(main,"quick_rounds",mat.brass,func(s: Shape):
		# Oben im zweiten Magazin liegen die nächsten Patronen offen.
		for k in 2:
			s.lathe([[0.026,0.0],[0.026,0.0060],[-0.012,0.0060],[-0.018,0.0036],[-0.029,0.0004]],8,0.0,0.0,Vector3(-0.046+k*0.010,0.0135+k*0.004,0.002)))


## Zugschlaufe aus Gurtband: zwei Schenkel und ein Steg, schräg nach vorn.
static func _loop(s: Shape, at: Vector3, wide: float, deep: float) -> void:
	for side in [-1,1]:
		s.block(Vector3(0.022,deep,0.0045),at+Vector3(0,-deep*0.45,side*wide*0.40),Basis(Vector3.RIGHT,side*0.30))
	s.block(Vector3(0.022,0.0045,wide*0.62),at+Vector3(0,-deep*0.90,0))


## Trommelmagazin: kantige Trommel mit Rippen auf beiden Deckeln, Aufziehkreuz und Zuführschacht.
static func drum(parent: Node3D, mat: Dictionary) -> void:
	var body := _piece(parent,"drum",Vector3.ZERO,mat.dark,func(s: Shape):
		s.lathe([[0.0335,0.0],[0.0335,0.0740],[0.0270,0.0840],[0.0090,0.0840],[0.0075,0.0815],[-0.0075,0.0815],[-0.0090,0.0840],[-0.0270,0.0840],[-0.0335,0.0740],[-0.0335,0.0]],16))
	_piece(parent,"drum_ribs",Vector3.ZERO,mat.steel,func(s: Shape):
		for side in [-1,1]:
			for k in 8:
				s.block(Vector3(0.0060,0.0390,0.0050),Vector3(0,0.0465,side*0.0345),Basis(Vector3.BACK,TAU*k/8)*(Basis.IDENTITY))
		s.lathe([[0.0380,0.0],[0.0380,0.0200],[0.0360,0.0225],[-0.0360,0.0225],[-0.0380,0.0200],[-0.0380,0.0]],12))
	_piece(parent,"drum_key",Vector3.ZERO,mat.dark,func(s: Shape):
		s.lathe([[0.0405,0.0],[0.0405,0.0080],[-0.0425,0.0080],[-0.0425,0.0]],8)
		s.block(Vector3(0.0360,0.0080,0.0060),Vector3(0,0,-0.0425),Basis(Vector3.BACK,0.6)))
	_piece(parent,"drum_tower",Vector3.ZERO,mat.steel,func(s: Shape):
		s.plate([Vector2(0.013,0.114),Vector2(0.013,0.066),Vector2(-0.050,0.066),Vector2(-0.050,0.114)],0.044,0.004)
		s.block(Vector3(0.0520,0.0110,0.0680),Vector3(0,0.076,-0.0195)))
	_detail(body,"drum_window",mat.brass,func(s: Shape):
		for k in 5:
			s.lathe([[0.0345,0.0],[0.0345,0.0042],[0.0330,0.0042]],6,0.0,0.0,Vector3(sin(0.95+k*0.17),cos(0.95+k*0.17),0)*0.0655))


# ---------------------------------------------------------------- Offene Visiere

## Rahmen für Rotpunkt und Holovisier: Sockel mit Schienenklemme, schräge Wangen, abgesetztes Dach. Vier Netze wie früher.
static func sight_frame(parent: Node3D, holo: bool, dark: Material, trim: Material) -> void:
	var wide := 0.081 if holo else 0.058
	var high := 0.066 if holo else 0.048
	var deep := 0.048 if holo else 0.030
	var key := "holo" if holo else "dot"
	var low := -high*0.5
	var base := _piece(parent,key+"_base",Vector3.ZERO,dark,func(s: Shape):
		s.plate([Vector2(deep*0.5+0.010,low),Vector2(deep*0.5+0.014,low-0.006),Vector2(deep*0.5+0.014,low-0.013),Vector2(-deep*0.5-0.022,low-0.013),Vector2(-deep*0.5-0.022,low-0.004),Vector2(-deep*0.5-0.012,low+0.003)],wide+0.010,0.003)
		for z: float in [-deep*0.5-0.010,deep*0.5]:
			s.block(Vector3(wide*0.62,0.010,0.010),Vector3(0,low-0.017,z)))
	_piece(parent,key+"_roof",Vector3.ZERO,trim,func(s: Shape):
		s.plate([Vector2(deep*0.42,-low-0.004),Vector2(deep*0.34,-low+0.005),Vector2(-deep*0.46,-low+0.005),Vector2(-deep*0.60,-low-0.004)],wide+0.004,0.003))
	for side in [-1,1]:
		_piece(parent,key+"_cheek",Vector3(side*wide*0.5,0,0),dark,func(s: Shape):
			s.plate([Vector2(deep*0.5+0.006,low-0.002),Vector2(deep*0.30,-low),Vector2(-deep*0.56,-low),Vector2(-deep*0.5-0.010,low+0.012),Vector2(-deep*0.5-0.010,low-0.002)],0.011,0.003))
	_detail(base,key+"_knobs",trim,func(s: Shape):
		# Klemmschraube und Stellrädchen
		s.block(Vector3(0.006,0.011,0.011),Vector3(wide*0.5+0.007,low-0.014,0))
		s.block(Vector3(0.004,0.008,0.012),Vector3(wide*0.5+0.0065,low+0.016,-0.002),Basis(Vector3.RIGHT,0.5))
		for k in 2 if holo else 1:
			s.block(Vector3(0.010,0.004,0.004),Vector3((k-0.5)*0.022 if holo else 0.0,low-0.004,deep*0.5+0.0125)))


# ---------------------------------------------------------------- Einzeln: am Boden, im Laden, im Inventar

static func loot(root: Node3D, id: StringName) -> void:
	var mat := surfaces()
	var stand := Props.pivot(root,Vector3.ZERO)
	stand.rotation.y = PI*0.5
	match id:
		&"brake",&"suppressor",&"choke",&"piercer":
			var big: float = {&"brake":1.75,&"suppressor":1.05,&"choke":1.9,&"piercer":1.7}[id]
			var middle: float = {&"brake":0.028,&"suppressor":0.090,&"choke":0.024,&"piercer":0.034}[id]
			stand.scale = Vector3.ONE*big
			match id:
				&"brake": brake(stand,Vector3(0,0,middle),mat)
				&"suppressor": suppressor(stand,Vector3(0,0,middle),mat)
				&"choke": choke(stand,Vector3(0,0,middle),mat)
				_: piercer(stand,Vector3(0,0,middle),mat)
		&"weapon_light":
			stand.scale = Vector3.ONE*1.7
			stand.position.y = 0.016
			lamp(stand,mat,Props.material("#eaf2ff"))
		&"drum":
			stand.scale = Vector3.ONE*0.92
			stand.position.y = -0.018
			drum(stand,mat)
		&"quick_mag":
			stand.position.y = 0.036
			quick(stand,mat,false)
		_:
			extended(stand,Vector3(0,0,0.012),mat)


# ---------------------------------------------------------------- Netze

static func _piece(parent: Node3D, key: String, at: Vector3, surface: Material, make: Callable) -> MeshInstance3D:
	if not _made.has(key):
		var shape := Shape.new()
		make.call(shape)
		_made[key] = shape.finish()
	return Props.piece(parent,_made[key],at,surface)


## Kleinkram in anderer Farbe: gehört zum Teil, zählt aber beim Lackieren nicht mit.
static func _detail(parent: Node3D, key: String, surface: Material, make: Callable) -> void:
	_piece(parent,key,Vector3.ZERO,surface,make).set_meta("detail",true)


## Sammelt Drehteile, Blöcke und Platten in einem flach schattierten Netz.
class Shape:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()

	## profile: [[z, Radius], …] von hinten nach vorn. Läuft es innen zurück, entsteht eine echte Bohrung.
	func lathe(profile: Array, sides: int, groove := 0.0, turn := 0.0, at := Vector3.ZERO) -> void:
		for i in profile.size()-1:
			var a := Vector2(profile[i][0],profile[i][1])
			var b := Vector2(profile[i+1][0],profile[i+1][1])
			var out := Vector2(b.y-a.y,a.x-b.x)
			for k in sides:
				var one := turn+TAU*(k-0.5)/sides
				var two := turn+TAU*(k+0.5)/sides
				var low := groove if k%2==1 else 0.0
				var high := groove if (k+1)%2==1 else 0.0
				var middle := Vector3(cos((one+two)*0.5)*out.y,sin((one+two)*0.5)*out.y,out.x)
				face([_on(a,one,low)+at,_on(a,two,high)+at,_on(b,two,high)+at,_on(b,one,low)+at],middle)

	func _on(spot: Vector2, angle: float, groove: float) -> Vector3:
		var radius := maxf(0.0,spot.y-groove)
		return Vector3(cos(angle)*radius,sin(angle)*radius,spot.x)

	func face(corners: Array, out: Vector3) -> void:
		for tri: Array in [[0,1,2],[0,2,3]]:
			var a: Vector3 = corners[tri[0]]
			var b: Vector3 = corners[tri[1]]
			var c: Vector3 = corners[tri[2]]
			var normal := (b-a).cross(c-a)
			if normal.length_squared()<1e-17:
				continue
			normal = normal.normalized()
			if normal.dot(out)<0.0:
				normal = -normal
			# Godot zeichnet Dreiecke im Uhrzeigersinn.
			if (c-a).cross(b-a).dot(normal)<0.0:
				var swap := b
				b = c
				c = swap
			points.append_array(PackedVector3Array([a,b,c]))
			normals.append_array(PackedVector3Array([normal,normal,normal]))

	## Quader mit gebrochenen Längskanten. at wird mitgedreht, damit sich Teile rund um die Achse verteilen lassen.
	func block(size: Vector3, at: Vector3, pose := Basis.IDENTITY) -> void:
		var center := pose*at if pose.z.is_equal_approx(Vector3.BACK) else at
		for axis in 3:
			for side: float in [-1.0,1.0]:
				var out := Vector3.ZERO
				out[axis] = side
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				u[(axis+1)%3] = size[(axis+1)%3]*0.5
				v[(axis+2)%3] = size[(axis+2)%3]*0.5
				var middle := out*size[axis]*0.5
				var corners := [middle-u-v,middle+u-v,middle+u+v,middle-u+v]
				face(corners.map(func(corner): return center+pose*corner),pose*out)

	## Umriss von der Seite (z, y) mit Breite und gebrochener Kante, wie die Waffen selbst.
	func plate(outline: Array, width: float, bevel: float) -> void:
		var data: Array = Side._extrude(PackedVector2Array(outline),width*0.5,bevel).surface_get_arrays(0)
		var index: Variant = data[Mesh.ARRAY_INDEX]
		if index is PackedInt32Array and not index.is_empty():
			for i: int in index:
				points.append(data[Mesh.ARRAY_VERTEX][i])
				normals.append(data[Mesh.ARRAY_NORMAL][i])
		else:
			points.append_array(data[Mesh.ARRAY_VERTEX])
			normals.append_array(data[Mesh.ARRAY_NORMAL])

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh
