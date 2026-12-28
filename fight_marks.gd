extends RefCounted
## Spuren einer Schlägerei: Blut aus Nase, Lippe und Braue, blaues Auge, blutige Knöchel. Alles kleine Quader in
## einem MultiMesh je Figur (ein Draw Call), neu gesetzt nur, wenn ein Treffer dazukommt.

const WET := Color("#7d0708")
const DARK := Color("#4a0506")
const FRESH := Color("#8e0b0c")
const BRUISE := Color("#573142")

static var _cube: BoxMesh
static var _face: Array = []


static func _mesh() -> BoxMesh:
	if not _cube:
		_cube = BoxMesh.new()
		var surface := StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo = true
		surface.vertex_color_is_srgb = true
		surface.roughness = 0.24
		surface.metallic_specular = 0.75
		_cube.material = surface
	return _cube


## Rinnsal nach unten: lauter kurze, leicht versetzte Stücke.
static func _run(random: RandomNumberGenerator, from: float, to: float, at: Vector3, end: Vector3, wide: float) -> void:
	var pieces := maxi(3,roundi((at.y-end.y)/0.0075))
	var drift := 0.0
	for i in pieces:
		var share := (i+0.5)/pieces
		drift = clampf(drift+random.randf_range(-0.0022,0.0022),-0.005,0.005)
		var spot := at.lerp(end,share)+Vector3(drift,0,0)
		var width := wide*random.randf_range(0.75,1.25)*(1.0-0.35*share)
		_face.append([lerpf(from,to,share),spot,Vector3(width,0.0100,0.0030),WET.lerp(DARK,random.randf()*0.7),random.randf_range(-0.12,0.12)])
	_face.append([to,end+Vector3(drift,-0.003,-0.0006),Vector3(wide*1.05,0.0085,0.0042),FRESH,0.0])


static func _flecks(random: RandomNumberGenerator, from: float, to: float, middle: Vector3, spread: Vector2, count: int) -> void:
	for i in count:
		var spot := middle+Vector3(random.randf_range(-1,1)*spread.x,random.randf_range(-1,1)*spread.y,0)
		var size := random.randf_range(0.0025,0.0075)
		_face.append([random.randf_range(from,to),spot,Vector3(size,size*random.randf_range(0.6,1.5),0.0018),WET.lerp(DARK,random.randf()),random.randf()*3.0])


## Liste [ab Stärke, Ort, Größe, Farbe, Drehung] am Kopf der Figur; Ort wie in crew_model._build_face.
static func _plan() -> Array:
	if not _face.is_empty():
		return _face
	var random := RandomNumberGenerator.new()
	random.seed = 11
	# Nase
	for side in [-1.0,1.0]:
		var start := 0.05 if side<0.0 else 0.42
		_face.append([start,Vector3(side*0.0095,0.1225,-0.1395),Vector3(0.0095,0.0075,0.0080),DARK,0.0])
		_run(random,start+0.02,start+0.14,Vector3(side*0.0105,0.122,-0.1122),Vector3(side*0.0125,0.0965,-0.1125),0.0100)
		_run(random,start+0.16,start+0.34,Vector3(side*0.0130,0.0960,-0.1185),Vector3(side*0.0155,0.0840,-0.1180),0.0105)
		_run(random,start+0.24,start+0.52,Vector3(side*0.0150,0.0850,-0.1138),Vector3(side*0.0190,0.0290,-0.1138),0.0095)
	_face.append([0.30,Vector3(-0.004,0.1100,-0.1120),Vector3(0.030,0.0110,0.0026),WET,0.06])
	_face.append([0.55,Vector3(0.003,0.1030,-0.1121),Vector3(0.044,0.0085,0.0026),DARK,-0.05])
	# Aufgeplatzte Lippe
	_face.append([0.26,Vector3(0.0215,0.0890,-0.1186),Vector3(0.0125,0.0110,0.0045),FRESH,0.2])
	_run(random,0.30,0.62,Vector3(0.0240,0.0850,-0.1139),Vector3(0.0290,0.0360,-0.1139),0.0080)
	# Platzwunde über der Braue, läuft außen am Auge vorbei
	_face.append([0.34,Vector3(-0.0640,0.2130,-0.1120),Vector3(0.0310,0.0050,0.0040),FRESH,0.35])
	_face.append([0.34,Vector3(-0.0600,0.2170,-0.1112),Vector3(0.0360,0.0110,0.0022),WET,0.30])
	_run(random,0.38,0.60,Vector3(-0.0790,0.2110,-0.1112),Vector3(-0.0840,0.1520,-0.1112),0.0110)
	_run(random,0.60,0.86,Vector3(-0.0830,0.1540,-0.1112),Vector3(-0.0700,0.0560,-0.1140),0.0100)
	_run(random,0.52,0.74,Vector3(-0.0710,0.2070,-0.1160),Vector3(-0.0660,0.1640,-0.1165),0.0060)
	# Verwischtes auf Wange, Kinn und Stirn
	for i in 7:
		var share := i/6.0
		_face.append([0.58+0.03*i,Vector3(0.036+0.046*share,0.128+0.013*sin(i*1.9),-0.1112),Vector3(0.0150,0.0050+0.004*float(i%3),0.0020),WET.lerp(DARK,0.3+0.1*i),0.35])
	for i in 5:
		_face.append([0.72+0.03*i,Vector3(0.030+0.013*i,0.060-0.004*(i%3),-0.1136),Vector3(0.0140,0.0060,0.0020),DARK,-0.25])
	_run(random,0.70,0.95,Vector3(0.0480,0.2240,-0.1112),Vector3(0.0300,0.2060,-0.1112),0.0080)
	_flecks(random,0.12,0.75,Vector3(0.0,0.128,-0.1108),Vector2(0.092,0.020),18)
	_flecks(random,0.35,0.95,Vector3(0.0,0.052,-0.1132),Vector2(0.075,0.022),14)
	_flecks(random,0.45,1.00,Vector3(0.0,0.215,-0.1108),Vector2(0.090,0.012),9)
	return _face


static func _bruises() -> Array:
	return [
		[0.10,Vector3(0.0520,0.1640,-0.1106),Vector3(0.0560,0.0150,0.0022),BRUISE,0.06],
		[0.30,Vector3(0.0560,0.1540,-0.1104),Vector3(0.0420,0.0100,0.0020),Color("#6d3a48"),0.10],
		[0.45,Vector3(0.0520,0.1865,-0.1150),Vector3(0.0540,0.0125,0.0100),BRUISE.lightened(0.10),-0.10],
		[0.55,Vector3(0.0790,0.1760,-0.1106),Vector3(0.0120,0.0260,0.0024),Color("#5d3350"),0.0],
		[0.60,Vector3(-0.0720,0.1330,-0.1104),Vector3(0.0340,0.0190,0.0020),Color("#74404a"),-0.20],
		[0.70,Vector3(0.0000,0.1560,-0.1260),Vector3(0.0240,0.0100,0.0200),Color("#74404a"),0.0]]


static func _fill(holder: Node3D, title: String, list: Array) -> void:
	var visual := holder.get_node_or_null(title) as MultiMeshInstance3D
	if list.is_empty():
		if visual:
			visual.free()
		return
	if not visual:
		visual = MultiMeshInstance3D.new()
		visual.name = title
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.set_meta("keep_live",true)
		holder.add_child(visual)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _mesh()
	multi.instance_count = list.size()
	for i in list.size():
		var entry: Array = list[i]
		multi.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,float(entry[4]))*Basis.from_scale(entry[2]),entry[1]))
		multi.set_instance_color(i,entry[3])
	visual.multimesh = multi


## blood und bruise 0 bis 1.
static func face(head: Node3D, blood: float, bruise: float) -> void:
	var list := []
	for entry in _bruises():
		if bruise>=float(entry[0]):
			list.append(entry)
	for entry in _plan():
		if blood>=float(entry[0]):
			list.append(entry)
	_fill(head,"Schlagspuren",list)


## Knöchel. at: Mitte der Faust-Vorderseite, size: Breite, Höhe und Tiefe der blutigen Fläche.
static func knuckles(hand: Node3D, blood: float, at: Vector3, size: Vector3, seed_value := 3, layer := 1) -> void:
	var list := []
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	if blood>0.05:
		for i in 26:
			var spot := at+Vector3(random.randf_range(-0.5,0.5)*size.x,random.randf_range(-0.5,0.5)*size.y,random.randf_range(-0.5,0.5)*size.z)
			var chunk := size.x*random.randf_range(0.05,0.20)
			if random.randf()<blood*1.1:
				list.append([0.0,spot,Vector3(chunk,size.y*random.randf_range(0.16,0.4),chunk*random.randf_range(0.7,1.8)),WET.lerp(DARK,random.randf()),random.randf()*0.5])
	_fill(hand,"Knoechelblut",list)
	if not list.is_empty():
		(hand.get_node("Knoechelblut") as VisualInstance3D).layers = layer
