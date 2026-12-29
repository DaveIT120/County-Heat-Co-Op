extends RefCounted
## Pistolen mit eigenem Umriss: Jedes Teil ist ein seitliches Profil (z nach hinten, y nach oben), das mit gefasten
## Kanten in die Breite gezogen wird. Griff, Abzug und Magazin sitzen bei allen an derselben Stelle wie in
## pistol_spec.gd, damit Hände und Animationen passen.

const Props := preload("res://prop_mesh.gd")
static var _shapes := {}


## Profil zu einem Körper. outline: Ecken (z,y) ringsum, width: Breite, bevel: Fase an den Kanten.
static func plate(parent: Node3D, outline: Array, width: float, bevel: float, skin: Material, x := 0.0) -> MeshInstance3D:
	var key := str([outline,width,bevel])
	if not _shapes.has(key):
		_shapes[key] = _extrude(PackedVector2Array(outline),width*0.5,bevel)
	return Props.piece(parent,_shapes[key],Vector3(x,0,0),skin)


static func _extrude(line: PackedVector2Array, half: float, bevel: float) -> ArrayMesh:
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var inner := PackedVector2Array()
	for i in line.size():
		var before := (line[i]-line[posmod(i-1,line.size())]).normalized()
		var after := (line[(i+1)%line.size()]-line[i]).normalized()
		var a := Vector2(-before.y,before.x)
		var b := Vector2(-after.y,after.x)
		var miter := (a+b).normalized()
		inner.append(line[i]+miter*bevel/maxf(0.45,miter.dot(a)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := Geometry2D.triangulate_polygon(inner)
	for side: float in [-1.0,1.0]:
		for t in range(0,cap.size(),3):
			_face(tool,[_at(inner[cap[t]],side*half),_at(inner[cap[t+1]],side*half),_at(inner[cap[t+2]],side*half)],Vector3(side,0,0))
	for i in line.size():
		var j := (i+1)%line.size()
		var along := (line[j]-line[i]).normalized()
		var out := Vector3(0,-along.x,along.y)
		_face(tool,[_at(line[i],-half+bevel),_at(line[j],-half+bevel),_at(line[j],half-bevel),_at(line[i],half-bevel)],out)
		for side: float in [-1.0,1.0]:
			_face(tool,[_at(line[i],side*(half-bevel)),_at(line[j],side*(half-bevel)),_at(inner[j],side*half),_at(inner[i],side*half)],(out+Vector3(side,0,0)).normalized())
	return tool.commit()


static func _at(point: Vector2, x: float) -> Vector3:
	return Vector3(x,point.y,point.x)


static func _face(tool: SurfaceTool, points: Array, out: Vector3) -> void:
	var normal: Vector3 = (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	# Godot zeichnet Dreiecke im Uhrzeigersinn.
	var order := [0,2,1,0,3,2] if normal.dot(out)>0.0 else [0,1,2,0,2,3]
	for index in order.slice(0,3 if points.size()==3 else 6):
		tool.set_normal(normal if normal.dot(out)>0.0 else -normal)
		tool.add_vertex(points[index])


static func _bore(parent: Node3D, radius: float, length: float, at: Vector3, skin: Material) -> MeshInstance3D:
	var tube := Props.cylinder(parent,radius,length,at,skin)
	tube.rotation.x = PI*0.5
	return tube


## Rillen hinten am Verschluss.
static func _ribs(parent: Node3D, from: float, count: int, step: float, low: float, high: float, width: float, skin: Material, slant := 0.0) -> void:
	for i in count:
		for side in [-1,1]:
			Props.box(parent,Vector3(0.0016,high-low,0.0026),Vector3(side*width*0.5,(low+high)*0.5,from-i*step),skin).rotation.x = slant


static func _trigger(root: Node3D, skin: Material, guard: Material, from: float, to: float, low: float, square := false) -> void:
	# Bügel als schmaler Rahmen, darin der Abzug.
	var lip := 0.010 if square else 0.007
	var outer := [Vector2(from,-0.004),Vector2(from,low+0.004),Vector2(from-0.006,low),Vector2(to+(0.0 if square else 0.016),low),Vector2(to,low+(0.0 if square else 0.016)),Vector2(to,-0.004),
		Vector2(to+lip,-0.004),Vector2(to+lip,low+lip+(0.0 if square else 0.010)),Vector2(to+lip+(0.0 if square else 0.010),low+lip),Vector2(from-lip,low+lip),Vector2(from-lip,-0.004)]
	if square:
		outer = [Vector2(from,-0.004),Vector2(from,low),Vector2(to,low),Vector2(to,-0.004),Vector2(to+lip,-0.004),Vector2(to+lip,low+lip),Vector2(from-lip,low+lip),Vector2(from-lip,-0.004)]
	plate(root,outer,0.022 if square else 0.016,0.0015,guard)
	plate(root,[Vector2(-0.044,-0.004),Vector2(-0.056,-0.004),Vector2(-0.060,-0.018),Vector2(-0.056,-0.031),Vector2(-0.052,-0.030),Vector2(-0.053,-0.017)],0.010,0.0015,skin)


## Ergebnis wie pistol_spec.gd build(), dazu muzzle, top und muzzle_y.
static func build(root: Node3D, id: StringName) -> Dictionary:
	var slide := Props.pivot(root,Vector3.ZERO)
	var mag := Props.pivot(root,Vector3(0,-0.105,0.015))
	var result := {"slide":slide,"magazine":mag,"grab":Vector3(-0.012,-0.052,0.012)}
	match id:
		&"compact_pistol": _compact(root,slide,mag,result)
		&"heavy_pistol": _classic(root,slide,mag,result)
		&"deagle": _cannon(root,slide,mag,result)
		&"glock_auto": _burst(root,slide,mag,result)
		&"flare_pistol": _flare(root,slide,mag,result)
		_: _service(root,slide,mag,result)
	Props.tidy(root,str(id),result.values().filter(func(v): return v is MeshInstance3D))
	return result


## County Pistol: Dienstwaffe mit offenem Verschluss, in dem der Lauf blank liegt, rundem Bügel und geschwungenem Griff.
static func _service(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var steel := Props.material("#5a666e",0.55,0.38)
	var frame := Props.material("#22282d",0.25,0.55)
	var grip := Props.material("#1a1c1f",0.05,0.9)
	var bright := Props.material("#aeb7bb",0.7,0.3)
	# Hinten hoch, vorn nur noch zwei Schienen neben dem Lauf.
	plate(slide,[Vector2(0.026,0.018),Vector2(0.026,0.056),Vector2(0.018,0.064),Vector2(-0.062,0.064),Vector2(-0.072,0.046),Vector2(-0.176,0.040),Vector2(-0.186,0.056),Vector2(-0.206,0.056),Vector2(-0.214,0.046),Vector2(-0.214,0.018)],0.044,0.004,steel)
	_ribs(slide,0.018,7,0.0055,0.026,0.056,0.0445,frame)
	_bore(root,0.0125,0.190,Vector3(0,0.047,-0.135),bright)
	_bore(root,0.0070,0.004,Vector3(0,0.047,-0.231),Props.material("#050607"))
	plate(root,[Vector2(0.024,-0.004),Vector2(0.034,0.012),Vector2(0.024,0.018),Vector2(-0.196,0.018),Vector2(-0.196,0.004),Vector2(-0.110,-0.006),Vector2(-0.030,-0.010)],0.038,0.003,frame)
	plate(root,[Vector2(0.024,0.002),Vector2(0.027,-0.030),Vector2(0.040,-0.070),Vector2(0.046,-0.106),Vector2(-0.012,-0.110),Vector2(-0.020,-0.076),Vector2(-0.022,-0.040),Vector2(-0.032,-0.006)],0.040,0.006,frame)
	for side in [-1,1]:
		plate(root,[Vector2(0.020,-0.012),Vector2(0.036,-0.070),Vector2(0.040,-0.100),Vector2(-0.008,-0.102),Vector2(-0.016,-0.046),Vector2(-0.020,-0.014)],0.006,0.002,grip,side*0.0205)
		_bore(root,0.004,0.003,Vector3(side*0.0245,-0.056,0.008),bright).rotation = Vector3(0,0,PI*0.5)
	# Sporn des Hahns
	plate(root,[Vector2(0.026,0.024),Vector2(0.036,0.030),Vector2(0.044,0.050),Vector2(0.036,0.054),Vector2(0.030,0.040),Vector2(0.024,0.036)],0.010,0.002,frame)
	_trigger(root,bright,frame,-0.018,-0.100,-0.046)
	result.stock_feed = plate(mag,[Vector2(0.034,0.004),Vector2(0.036,-0.008),Vector2(-0.030,-0.012),Vector2(-0.030,0.0)],0.042,0.002,grip)
	_finish(root,slide,mag,result,-0.229,0.0605,0.047,steel)


## Compact 9: kurz, rundlich, sandfarbener Kunststoff, Griff mit Fingermulden, untere Schiene.
static func _compact(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var black := Props.material("#24272a",0.35,0.45)
	var sand := Props.material("#a08a62",0.0,0.88)
	var dark := Props.material("#6e5d3e",0.0,0.9)
	plate(slide,[Vector2(0.020,0.017),Vector2(0.020,0.050),Vector2(0.010,0.061),Vector2(-0.136,0.061),Vector2(-0.158,0.052),Vector2(-0.166,0.038),Vector2(-0.166,0.017)],0.046,0.007,black)
	_ribs(slide,0.010,4,0.009,0.024,0.052,0.0465,sand,0.35)
	_ribs(slide,-0.126,3,0.009,0.024,0.050,0.0465,sand,0.35)
	Props.box(slide,Vector3(0.0475,0.014,0.036),Vector3(0,0.052,-0.066),Props.material("#8d979b",0.7,0.3))
	_bore(root,0.0100,0.018,Vector3(0,0.040,-0.162),Props.material("#050607"))
	plate(root,[Vector2(0.030,0.006),Vector2(0.022,0.017),Vector2(-0.160,0.017),Vector2(-0.160,-0.004),Vector2(-0.150,-0.012),Vector2(-0.112,-0.012),Vector2(-0.104,-0.004),Vector2(-0.030,-0.008)],0.042,0.004,sand)
	for i in 3:
		Props.box(root,Vector3(0.030,0.006,0.006),Vector3(0,-0.013,-0.118-i*0.013),dark)
	# Fingermulden vorn am Griff
	plate(root,[Vector2(0.028,0.008),Vector2(0.026,-0.024),Vector2(0.036,-0.060),Vector2(0.038,-0.092),Vector2(-0.018,-0.094),Vector2(-0.024,-0.086),Vector2(-0.017,-0.074),Vector2(-0.026,-0.062),Vector2(-0.020,-0.050),Vector2(-0.030,-0.036),Vector2(-0.026,-0.024),Vector2(-0.034,-0.006)],0.046,0.007,sand)
	for side in [-1,1]:
		plate(root,[Vector2(0.018,-0.020),Vector2(0.028,-0.080),Vector2(-0.010,-0.082),Vector2(-0.016,-0.024)],0.004,0.001,dark,side*0.0225)
	_trigger(root,black,sand,-0.022,-0.094,-0.042)
	mag.position.y = -0.094
	result.stock_feed = plate(mag,[Vector2(0.028,0.004),Vector2(0.030,-0.010),Vector2(-0.044,-0.016),Vector2(-0.040,0.0)],0.046,0.003,black)
	_finish(root,slide,mag,result,-0.176,0.061,0.040,black)


## Heavy Service .45: der Klassiker. Lang und gerade, poliert, Holzgriff mit Rautenfeld, Griffsicherung, Hahn.
static func _classic(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var nickel := Props.material("#c3c8c6",0.75,0.24)
	var blued := Props.material("#2a3340",0.6,0.32)
	var wood := Props.material("#8a4a24",0.05,0.45)
	var carve := Props.material("#5e2f16",0.05,0.6)
	plate(slide,[Vector2(0.030,0.019),Vector2(0.030,0.052),Vector2(0.022,0.060),Vector2(-0.222,0.060),Vector2(-0.230,0.054),Vector2(-0.230,0.026),Vector2(-0.176,0.026),Vector2(-0.170,0.019)],0.040,0.009,nickel)
	_ribs(slide,0.022,8,0.0048,0.024,0.054,0.0405,blued)
	Props.box(slide,Vector3(0.0410,0.013,0.040),Vector3(0,0.049,-0.082),blued)
	_bore(slide,0.0155,0.010,Vector3(0,0.042,-0.232),blued)
	_bore(root,0.0085,0.014,Vector3(0,0.042,-0.236),Props.material("#050607"))
	plate(root,[Vector2(0.034,0.010),Vector2(0.050,0.020),Vector2(0.052,0.014),Vector2(0.030,-0.010),Vector2(-0.028,-0.008),Vector2(-0.112,-0.004),Vector2(-0.176,0.006),Vector2(-0.176,0.019),Vector2(0.030,0.019)],0.036,0.003,blued)
	plate(root,[Vector2(0.028,0.0),Vector2(0.026,-0.030),Vector2(0.040,-0.064),Vector2(0.044,-0.106),Vector2(-0.014,-0.106),Vector2(-0.024,-0.040),Vector2(-0.030,-0.006)],0.032,0.004,blued)
	for side in [-1,1]:
		plate(root,[Vector2(0.018,-0.010),Vector2(0.034,-0.066),Vector2(0.036,-0.098),Vector2(-0.008,-0.098),Vector2(-0.018,-0.038),Vector2(-0.020,-0.012)],0.011,0.004,wood,side*0.0185)
		plate(root,[Vector2(0.016,-0.030),Vector2(0.020,-0.056),Vector2(0.004,-0.082),Vector2(-0.008,-0.056)],0.003,0.001,carve,side*0.0240)
	# Ringhahn
	plate(root,[Vector2(0.030,0.022),Vector2(0.042,0.034),Vector2(0.050,0.052),Vector2(0.042,0.060),Vector2(0.034,0.046),Vector2(0.028,0.036)],0.009,0.002,nickel)
	_trigger(root,nickel,blued,-0.022,-0.096,-0.040)
	result.stock_feed = plate(mag,[Vector2(0.032,0.004),Vector2(0.032,-0.006),Vector2(-0.032,-0.006),Vector2(-0.032,0.004)],0.034,0.002,nickel)
	_finish(root,slide,mag,result,-0.246,0.060,0.042,nickel)


## Deagle: Handkanone. Massiger Keilschlitten mit harten Kanten, Laufschiene oben, riesige Mündung, breiter Griff.
static func _cannon(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var satin := Props.material("#a9b0b5",0.62,0.30)
	var silver := Props.material("#8f979d",0.62,0.34)
	var black := Props.material("#17191c",0.35,0.42)
	var rubber := Props.material("#101214",0.0,0.92)
	var hole := Props.material("#030404")
	# Verschluss hinten: hoher Block mit schräger Rückseite
	plate(slide,[Vector2(0.038,0.020),Vector2(0.029,0.084),Vector2(0.018,0.0915),Vector2(-0.056,0.0915),Vector2(-0.082,0.070),Vector2(-0.082,0.020)],0.064,0.005,satin)
	_ribs(slide,0.020,5,0.0095,0.028,0.074,0.0645,silver,0.13)
	# Fester Lauf: oben schmal, unten breit, vorn scharf angeschnitten
	plate(root,[Vector2(-0.080,0.018),Vector2(-0.080,0.066),Vector2(-0.066,0.082),Vector2(-0.262,0.082),Vector2(-0.278,0.066),Vector2(-0.278,0.030),Vector2(-0.262,0.018)],0.060,0.010,satin)
	plate(root,[Vector2(-0.070,0.080),Vector2(-0.070,0.091),Vector2(-0.250,0.091),Vector2(-0.264,0.080)],0.026,0.003,satin)
	for i in 6:
		Props.box(root,Vector3(0.0275,0.004,0.008),Vector3(0,0.0905,-0.090-i*0.026),silver)
	_bore(root,0.0205,0.006,Vector3(0,0.050,-0.2775),silver)
	_bore(root,0.0145,0.008,Vector3(0,0.050,-0.2790),hole)
	for side in [-1,1]:
		# Lange, schräge Fräsung an der Laufseite
		plate(root,[Vector2(-0.100,0.040),Vector2(-0.112,0.056),Vector2(-0.236,0.056),Vector2(-0.224,0.040)],0.003,0.001,silver,side*0.0302)
	# Rahmen mit kantigem Unterzug
	plate(root,[Vector2(0.044,0.010),Vector2(0.036,0.020),Vector2(-0.258,0.020),Vector2(-0.248,-0.002),Vector2(-0.176,-0.014),Vector2(-0.030,-0.014),Vector2(0.030,-0.010)],0.058,0.004,silver)
	plate(root,[Vector2(0.040,0.012),Vector2(0.030,-0.024),Vector2(0.044,-0.070),Vector2(0.052,-0.112),Vector2(-0.018,-0.116),Vector2(-0.028,-0.060),Vector2(-0.036,-0.008)],0.052,0.008,rubber)
	for side in [-1,1]:
		for i in 6:
			Props.box(root,Vector3(0.002,0.004,0.046),Vector3(side*0.0262,-0.030-i*0.013,0.004+i*0.0030),black).rotation.x = 0.10
		_bore(root,0.0065,0.003,Vector3(side*0.0300,0.006,0.006),satin).rotation = Vector3(0,0,PI*0.5)
	plate(root,[Vector2(0.034,0.034),Vector2(0.046,0.044),Vector2(0.054,0.070),Vector2(0.044,0.076),Vector2(0.036,0.058)],0.014,0.002,satin)
	_trigger(root,satin,silver,-0.024,-0.112,-0.052,true)
	result.stock_feed = plate(mag,[Vector2(0.038,-0.002),Vector2(0.040,-0.018),Vector2(-0.036,-0.022),Vector2(-0.034,-0.006)],0.054,0.003,black)
	_finish(root,slide,mag,result,-0.282,0.0925,0.050,satin,1.25)


## Signalpistole: kurzes, dickes Rohr in Warnorange, Haken und Lanyardring. Eine Patrone, die alles anzündet.
static func _flare(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var orange := Props.material("#e8641c",0.05,0.5)
	var dark := Props.material("#22262a",0.3,0.55)
	var brass := Props.material("#b98d3e",0.7,0.32)
	_bore(slide,0.0300,0.190,Vector3(0,0.046,-0.110),orange)
	_bore(slide,0.0330,0.020,Vector3(0,0.046,-0.200),dark)
	_bore(slide,0.0235,0.004,Vector3(0,0.046,-0.2095),Props.material("#050607"))
	_bore(slide,0.0325,0.030,Vector3(0,0.046,-0.006),dark)
	_bore(slide,0.0140,0.006,Vector3(0,0.046,0.011),brass)
	plate(slide,[Vector2(-0.020,0.070),Vector2(-0.024,0.080),Vector2(-0.180,0.080),Vector2(-0.190,0.070)],0.010,0.002,dark)
	plate(root,[Vector2(0.026,-0.004),Vector2(0.032,0.020),Vector2(0.018,0.024),Vector2(-0.120,0.024),Vector2(-0.130,0.010),Vector2(-0.110,-0.008),Vector2(-0.030,-0.010)],0.034,0.004,dark)
	plate(root,[Vector2(0.024,0.002),Vector2(0.026,-0.030),Vector2(0.040,-0.070),Vector2(0.044,-0.104),Vector2(-0.014,-0.108),Vector2(-0.022,-0.050),Vector2(-0.032,-0.006)],0.040,0.008,orange)
	plate(root,[Vector2(0.024,0.018),Vector2(0.040,0.030),Vector2(0.046,0.052),Vector2(0.036,0.056),Vector2(0.024,0.036)],0.012,0.002,dark)
	_trigger(root,brass,dark,-0.020,-0.100,-0.046)
	result.stock_feed = plate(mag,[Vector2(0.034,0.004),Vector2(0.036,-0.008),Vector2(-0.030,-0.012),Vector2(-0.030,0.0)],0.042,0.002,dark)
	_finish(root,slide,mag,result,-0.212,0.0800,0.046,dark,1.2)


## Glock 18: kantiger, schwarzer Schlitten mit Fenstern, Umschalter hinten, langes Magazin.
static func _burst(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary) -> void:
	var black := Props.material("#14171a",0.35,0.42)
	var frame := Props.material("#292d31",0.12,0.7)
	var steel := Props.material("#525d63",0.64,0.36)
	var bright := Props.material("#aab1af",0.65,0.32)
	plate(slide,[Vector2(0.020,0.019),Vector2(0.020,0.062),Vector2(0.016,0.0665),Vector2(-0.216,0.0665),Vector2(-0.226,0.058),Vector2(-0.226,0.030),Vector2(-0.218,0.019)],0.052,0.004,black)
	_ribs(slide,0.012,6,0.0085,0.026,0.058,0.0525,steel)
	for z: float in [-0.128,-0.172]:
		# Fenster im Schlitten, darin der blanke Lauf
		plate(slide,[Vector2(z+0.016,0.045),Vector2(z+0.012,0.059),Vector2(z-0.016,0.059),Vector2(z-0.012,0.045)],0.0532,0.0008,steel)
	_bore(slide,0.0125,0.010,Vector3(0,0.042,-0.226),steel)
	_bore(root,0.0080,0.004,Vector3(0,0.042,-0.2305),Props.material("#050607"))
	_bore(slide,0.0065,0.058,Vector3(0,0.050,0.010),bright).rotation = Vector3(0,0,PI*0.5)
	plate(root,[Vector2(0.034,0.012),Vector2(0.022,0.020),Vector2(-0.204,0.020),Vector2(-0.204,-0.004),Vector2(-0.194,-0.012),Vector2(-0.120,-0.012),Vector2(-0.110,-0.006),Vector2(-0.030,-0.010)],0.046,0.004,frame)
	plate(root,[Vector2(0.032,0.010),Vector2(0.030,-0.026),Vector2(0.046,-0.074),Vector2(0.048,-0.106),Vector2(-0.016,-0.110),Vector2(-0.024,-0.060),Vector2(-0.034,-0.006)],0.048,0.007,frame)
	for side in [-1,1]:
		plate(root,[Vector2(0.020,-0.018),Vector2(0.034,-0.072),Vector2(0.036,-0.096),Vector2(-0.008,-0.098),Vector2(-0.018,-0.022)],0.004,0.001,black,side*0.0235)
	_trigger(root,bright,frame,-0.022,-0.102,-0.044,true)
	result.stock_feed = plate(mag,[Vector2(0.030,0.010),Vector2(0.050,-0.120),Vector2(-0.006,-0.128),Vector2(-0.026,0.006)],0.040,0.003,black)
	plate(result.stock_feed,[Vector2(0.054,-0.116),Vector2(0.056,-0.130),Vector2(-0.008,-0.138),Vector2(-0.010,-0.124)],0.046,0.002,frame)
	_finish(root,slide,mag,result,-0.232,0.066,0.042,black)


## Großes Magazin und Kompensator, wie sie jede Pistole braucht.
static func _finish(root: Node3D, slide: Node3D, mag: Node3D, result: Dictionary, muzzle: float, top: float, high: float, skin: Material, thick := 1.0) -> void:
	var dark := Props.material("#15181c",0.3)
	result.extended = plate(mag,[Vector2(0.030,-0.004),Vector2(0.036,-0.048),Vector2(-0.024,-0.052),Vector2(-0.030,-0.006)],0.038*thick,0.003,skin)
	result.extended.hide()
	var holder: Node3D = slide
	var brake := plate(holder,[Vector2(muzzle+0.004,high-0.024*thick),Vector2(muzzle+0.004,high+0.018*thick),Vector2(muzzle-0.044,high+0.018*thick),Vector2(muzzle-0.052,high+0.008),Vector2(muzzle-0.052,high-0.024*thick)],0.046*thick,0.005,dark)
	for side in [-1,1]:
		for i in 3:
			Props.box(brake,Vector3(0.002,0.018,0.007),Vector3(side*0.0232*thick,high,muzzle-0.012-i*0.013),skin)
	brake.hide()
	result.barrel = brake
	result.muzzle_at = muzzle
	result.top_at = top
	result.muzzle_y = high


## Revolver: Rahmen aus einem Stück, drehbare Trommel (magazine), Lauf im eigenen Gelenk (slide), Hahn und Griffschalen.
static func revolver(root: Node3D, id: StringName) -> Dictionary:
	var golden := id==&"gold_revolvers"
	var frontier := id==&"single_revolver"
	var body := Props.material("#f0c04c",0.42,0.24) if golden else Props.material("#b9b4a8",0.65,0.30) if frontier else Props.material("#20252b",0.5,0.32)
	var trim := Props.material("#b57f1e",0.45,0.30) if golden else Props.material("#9a7a3a",0.6,0.36) if frontier else Props.material("#59636b",0.6,0.34)
	var grip := Props.material("#432525",0.08,0.45) if golden else Props.material("#e8dec4",0.0,0.5) if frontier else Props.material("#15171a",0.0,0.95)
	var inlay := Props.material("#dca737",0.42,0.26) if golden else Props.material("#b8872f",0.6,0.35) if frontier else Props.material("#7d1118",0.1,0.6)
	var hole := Props.material("#050607")
	var long := 0.205 if frontier else 0.235 if golden else 0.095
	var end := -0.092-long
	# Rahmen: umschließt die Trommel mit Steg oben und unten
	plate(root,[Vector2(0.040,-0.002),Vector2(0.034,0.040),Vector2(0.022,0.064),Vector2(0.014,0.0725),Vector2(-0.020,0.0725),Vector2(-0.098,0.0725),Vector2(-0.108,0.060),Vector2(-0.108,0.004),Vector2(-0.096,-0.006),Vector2(-0.030,-0.008)],0.026,0.004,body)
	plate(root,[Vector2(0.038,0.002),Vector2(0.032,0.042),Vector2(0.014,0.060),Vector2(-0.034,0.060),Vector2(-0.034,0.004),Vector2(-0.024,-0.006)],0.044,0.007,body)
	var barrel := Props.pivot(root,Vector3.ZERO)
	_bore(barrel,0.0165,long+0.006,Vector3(0,0.046,-0.092-long*0.5+0.003),body)
	_bore(barrel,0.0088,0.003,Vector3(0,0.046,end-0.001),hole)
	if frontier:
		_bore(barrel,0.0085,long*0.62,Vector3(-0.008,0.026,-0.092-long*0.30),body)
		plate(barrel,[Vector2(-0.092-long*0.56,0.018),Vector2(-0.092-long*0.56,0.046),Vector2(-0.092-long*0.63,0.046),Vector2(-0.092-long*0.63,0.018)],0.014,0.002,trim,-0.006)
	else:
		# Voller Unterlauf und belüftete Schiene
		plate(barrel,[Vector2(-0.092,0.014),Vector2(-0.092,0.044),Vector2(end+0.004,0.044),Vector2(end+0.004,0.030),Vector2(end+0.020,0.014)],0.024,0.004,body)
	plate(barrel,[Vector2(-0.092,0.056),Vector2(-0.092,0.0725),Vector2(end+0.020,0.0705),Vector2(end+0.006,0.056)],0.013,0.002,body)
	plate(root,[Vector2(0.026,0.040),Vector2(0.040,0.050),Vector2(0.052,0.072),Vector2(0.042,0.080),Vector2(0.032,0.066),Vector2(0.022,0.060)],0.011,0.002,trim)
	# Griff
	if frontier:
		plate(root,[Vector2(0.036,0.010),Vector2(0.048,-0.020),Vector2(0.066,-0.070),Vector2(0.086,-0.100),Vector2(0.078,-0.112),Vector2(0.026,-0.110),Vector2(0.012,-0.060),Vector2(-0.012,-0.006)],0.040,0.010,grip)
	elif golden:
		plate(root,[Vector2(0.036,0.010),Vector2(0.040,-0.024),Vector2(0.060,-0.080),Vector2(0.070,-0.112),Vector2(0.008,-0.116),Vector2(-0.002,-0.060),Vector2(-0.018,-0.006)],0.042,0.009,grip)
		plate(root,[Vector2(0.071,-0.106),Vector2(0.073,-0.118),Vector2(0.006,-0.122),Vector2(0.008,-0.110)],0.044,0.004,inlay)
	else:
		plate(root,[Vector2(0.036,0.008),Vector2(0.038,-0.030),Vector2(0.056,-0.078),Vector2(0.056,-0.092),Vector2(0.008,-0.096),Vector2(-0.004,-0.074),Vector2(0.002,-0.054),Vector2(-0.008,-0.040),Vector2(-0.016,-0.006)],0.042,0.009,grip)
	for side in [-1,1]:
		_bore(root,0.0075,0.004,Vector3(side*0.0205,-0.050,0.026),inlay).rotation = Vector3(0,0,PI*0.5)
	_trigger(root,trim,body,-0.014,-0.088,-0.042)
	if golden:
		for side in [-1,1]:
			# Gravierte Bänder an Lauf und Rahmen
			plate(barrel,[Vector2(-0.104,0.022),Vector2(-0.104,0.034),Vector2(end+0.030,0.034),Vector2(end+0.044,0.022)],0.003,0.001,trim,side*0.0122)
			plate(root,[Vector2(0.020,0.014),Vector2(0.012,0.046),Vector2(-0.018,0.050),Vector2(-0.024,0.016)],0.003,0.001,trim,side*0.0220)
	var hinge := Props.pivot(root,Vector3(0,0.037,-0.069))
	var drum := _bore(hinge,0.0335,0.060,Vector3.ZERO,body)
	(drum.mesh as CylinderMesh).radial_segments = 24
	for ring in 6:
		var angle := TAU*ring/6.0
		_bore(hinge,0.0072,0.062,Vector3(cos(angle)*0.022,sin(angle)*0.022,0),hole)
		var flute := Props.box(hinge,Vector3(0.0030,0.010,0.040),Vector3(cos(angle+PI/6.0)*0.0325,sin(angle+PI/6.0)*0.0325,-0.008),trim)
		flute.rotation.z = angle+PI/6.0
	Props.tidy(root,str(id),[])
	# Schnelllader mit sechs Patronen
	var loader := Props.pivot(hinge,Vector3(0,0,0.014))
	for ring in 6:
		var angle := TAU*ring/6.0
		_bore(loader,0.0064,0.044,Vector3(cos(angle)*0.022,sin(angle)*0.022,0),Props.material("#c79a45",0.7,0.3))
	_bore(loader,0.0310,0.007,Vector3(0,0,0.025),Props.material("#1b1f23",0.3,0.5))
	_bore(loader,0.0100,0.022,Vector3(0,0,0.037),trim)
	loader.hide()
	return {"slide":barrel,"magazine":hinge,"rounds":[loader],"lamp_at":Vector3(0,0.006,end+0.050)}
