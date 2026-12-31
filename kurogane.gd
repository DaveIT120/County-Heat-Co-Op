extends Node3D
## Kurogane, die zweite Stadt im Süden (drei Viertel so groß wie County Heat). Straßen liegen in county_roads.gd, die
## großen Häuser in county_city.gd (KURO_PLAN), die kleinen in city_infill.gd. Hier stehen Neonschilder, Laternen,
## Strommasten, Kirschbäume, Bahnübergänge, der Schrein, die Pagode und die Stadttore. Orte der Schilder und Masten:
## assets/kurogane_dress.json (tools/city/make_kurogane.py). Alles Gleiche ist je Kachel ein Zeichenaufruf.

const Props := preload("res://prop_mesh.gd")
const DATA := "res://assets/kurogane_dress.json"
const FONT := "res://assets/kurogane_font.otf"
const TILE := 128.0
const NEAR := 230.0
## Schrein, Pagodengarten, Drachenkäfig (kuro_life.gd)
const PLACES := [Rect2(-723,1034,48,88),Rect2(-588,1520,56,122),Rect2(-446,1290,30,30)]
const GATES := [Vector2(-387,664),Vector2(-1040,1345),Vector2(385,1398),Vector2(350,1662)]

var _tints := []
var _signs := ShaderMaterial.new()
## Farbiger Schein auf dem Pflaster unter den Schildern: flache Flecken statt echter Lampen
var _shine := ShaderMaterial.new()
var _glow := StandardMaterial3D.new()
var _plain := StandardMaterial3D.new()
var _bells: Array = []
var _bell_on: StandardMaterial3D
var _bell_off: StandardMaterial3D
var _tick := 0.0


func build(_city: Node3D, roads: Node3D) -> void:
	_signs.shader = preload("res://kurogane_sign.gdshader")
	_signs.set_shader_parameter("sheet",load("res://assets/kurogane_signs.png"))
	_shine.shader = preload("res://kurogane_shine.gdshader")
	_glow.vertex_color_use_as_albedo = true
	_glow.emission = Color("#ff6a3a")
	_glow.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	_plain.vertex_color_use_as_albedo = true
	_plain.vertex_color_is_srgb = true
	_plain.roughness = 0.88
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var tiles := {}
	var at_tile := func(x: float, z: float) -> Dictionary:
		var key := Vector2i(floori(x/TILE),floori(z/TILE))
		if not tiles.has(key):
			tiles[key] = {"signs":[],"boxes":[],"lamps":[],"shine":[],"trees":[],"solid":[]}
		return tiles[key]
	_tints = data.tints
	# An den Tankstellen sind Häuser gewichen: Ihre Schilder, Laternen und Bäume auch.
	var infill: Node3D = _city.infill
	data.signs = data.signs.filter(func(sign): return not infill.vacated(Vector2(sign[2],sign[4]),1.4))
	data.lanterns = data.lanterns.filter(func(lamp): return not infill.vacated(Vector2(lamp[0],lamp[1]),1.4))
	data.trees = data.trees.filter(func(tree): return not infill.vacated(Vector2(tree[0],tree[1]),7.0))
	for sign in data.signs:
		_sign(at_tile.call(float(sign[2]),float(sign[4])),sign)
	for lamp in data.lanterns:
		_lantern(at_tile.call(float(lamp[0]),float(lamp[1])),lamp)
	for pole in data.poles:
		_pole(at_tile.call(float(pole[0]),float(pole[1])),pole)
	for wire in data.wires:
		_wire(at_tile.call(float(data.poles[int(wire[0])][0]),float(data.poles[int(wire[0])][1])),data.poles[int(wire[0])],data.poles[int(wire[1])])
	for tree in data.trees:
		_tree(at_tile.call(float(tree[0]),float(tree[1])),float(tree[0]),float(tree[1]),float(tree[2]),int(tree[3]))
	_shrine(at_tile)
	_garden(at_tile)
	for gate: Vector2 in GATES:
		_gate(roads,gate)
	_level_crossings(roads)
	var quad := QuadMesh.new()
	var floor_quad := PlaneMesh.new()
	floor_quad.size = Vector2.ONE
	var cube := BoxMesh.new()
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.5
	lamp_mesh.height = 1.0
	lamp_mesh.radial_segments = 8
	lamp_mesh.rings = 5
	var tree_mesh := _tree_mesh()
	for key: Vector2i in tiles:
		var tile: Dictionary = tiles[key]
		var body := StaticBody3D.new()
		body.name = "Kachel_%d_%d" % [key.x,key.y]
		body.collision_mask = 0
		body.position = Vector3((key.x+0.5)*TILE,0,(key.y+0.5)*TILE)
		add_child(body)
		for entry in tile.solid:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = entry[1]
			shape.shape = box
			shape.position = entry[0]-body.position
			body.add_child(shape)
		_batch(body,quad,_signs,tile.signs,NEAR)
		_batch(body,floor_quad,_shine,tile.shine,150.0)
		_batch(body,cube,_plain,tile.boxes,150.0)
		_batch(body,lamp_mesh,_glow,tile.lamps,150.0)
		_batch(body,tree_mesh,_plain,tile.trees,300.0)


func _batch(body: Node3D, mesh: Mesh, paint: Material, list: Array, reach: float) -> void:
	if list.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = list[0].size()>2
	batch.mesh = mesh
	batch.instance_count = list.size()
	for i in list.size():
		var pose: Transform3D = list[i][0]
		pose.origin -= body.position
		batch.set_instance_transform(i,pose)
		batch.set_instance_color(i,list[i][1])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i,list[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if reach>250.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach+TILE*0.5
	body.add_child(node)


# ---------------------------------------------------------------- Schilder, Laternen, Masten

func _sign(tile: Dictionary, sign: Array) -> void:
	var at := Vector3(float(sign[2]),float(sign[3]),float(sign[4]))
	var turn := Basis(Vector3.UP,float(sign[5]))
	var wide := float(sign[6])
	var pool := 3.2 if int(sign[0])==1 else 4.2
	tile.shine.append([Transform3D(Basis.from_scale(Vector3(pool*2.0,1,pool*2.0)),Vector3(at.x,0.265,at.z)+turn*Vector3(0,0,0.8)),Color(_tints[int(sign[0])][int(sign[1])])])
	var mark := Color(float(sign[0]),float(sign[1]),float(absi(hash(sign))%997)/997.0,0)
	if int(sign[0])==1:
		var size := Vector3(wide,wide*0.25,1)
		tile.signs.append([Transform3D(turn*Basis.from_scale(size),at+turn*Vector3(0,0,0.09)),Color.WHITE,mark])
		tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(wide+0.08,wide*0.25+0.08,0.16)),at),Color("#17131a")])
		return
	var tall := wide*4.0
	for side in [-1,1]:
		var way := turn*Basis(Vector3.UP,side*PI*0.5)
		tile.signs.append([Transform3D(way*Basis.from_scale(Vector3(wide,tall,1)),at+way*Vector3(0,0,0.09)),Color.WHITE,mark])
	tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.16,tall+0.08,wide+0.08)),at),Color("#17131a")])
	for y in [-0.36,0.36]:
		tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.06,0.06,0.5)),at+turn*Vector3(0,tall*y,-wide*0.5-0.1)),Color("#2a2a2e")])


func _lantern(tile: Dictionary, lamp: Array) -> void:
	var at := Vector3(float(lamp[0]),2.12,float(lamp[1]))
	var tint := Color("#d8301f") if int(lamp[3])==0 else Color("#f2e4c0")
	tile.lamps.append([Transform3D(Basis.from_scale(Vector3(0.34,0.50,0.34)),at),tint])
	for y in [-0.25,0.25]:
		tile.boxes.append([Transform3D(Basis.from_scale(Vector3(0.18,0.05,0.18)),at+Vector3.UP*y),Color("#1a1512")])
	tile.boxes.append([Transform3D(Basis.from_scale(Vector3(0.02,0.36,0.02)),at+Vector3.UP*0.44),Color("#1a1512")])


func _pole(tile: Dictionary, pole: Array) -> void:
	var at := Vector3(float(pole[0]),0,float(pole[1]))
	var turn := Basis(Vector3.UP,float(pole[2]))
	var grey := Color("#8d8a82")
	tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.26,8.6,0.26)),at+Vector3.UP*4.3),grey])
	for y in [7.4,8.1]:
		tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.10,0.10,1.9)),at+Vector3.UP*y),Color("#5a5f61")])
	if int(pole[3])%3==0:
		# Trafo
		tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.52,0.85,0.52)),at+turn*Vector3(0,6.4,0.42)),Color("#6d7679")])
	if int(pole[3])%4==1:
		tile.boxes.append([Transform3D(turn*Basis.from_scale(Vector3(0.36,1.3,0.03)),at+turn*Vector3(0,2.0,0.15)),Color("#d9b23a")])
	tile.solid.append([at+Vector3.UP*2.0,Vector3(0.28,4.0,0.28)])


func _wire(tile: Dictionary, a: Array, b: Array) -> void:
	for lane in [-0.8,0.0,0.8]:
		var from := Vector3(float(a[0]),8.18,float(a[1]))+Basis(Vector3.UP,float(a[2]))*Vector3(0,0,lane)
		var to := Vector3(float(b[0]),8.18,float(b[1]))+Basis(Vector3.UP,float(b[2]))*Vector3(0,0,lane)
		var last := from
		for i in range(1,5):
			var share := i/4.0
			var next := from.lerp(to,share)-Vector3.UP*4.0*share*(1.0-share)*0.9
			var way := next-last
			if way.length()>0.1:
				tile.boxes.append([Transform3D(Basis.looking_at(way,Vector3.UP)*Basis.from_scale(Vector3(0.035,0.035,way.length())),(last+next)*0.5),Color("#1c1d20")])
			last = next


func _tree(tile: Dictionary, x: float, z: float, scale_by: float, number: int) -> void:
	tile.trees.append([Transform3D(Basis(Vector3.UP,number*0.37).scaled(Vector3.ONE*scale_by),Vector3(x,0.1,z)),Color.WHITE.darkened(float(number%5)*0.03)])
	tile.solid.append([Vector3(x,1.2,z),Vector3(0.34,2.4,0.34)])


static func _melt(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var arrays: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var pose: Transform3D = part[1]
		var normals := pose.basis.inverse().transposed()
		tool.set_color(part[2])
		for index in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal((normals*(arrays[Mesh.ARRAY_NORMAL][index] as Vector3)).normalized())
			tool.add_vertex(pose*(arrays[Mesh.ARRAY_VERTEX][index] as Vector3))
	tool.index()
	return tool.commit()


func _tree_mesh() -> ArrayMesh:
	var stem := CylinderMesh.new()
	stem.top_radius = 0.13
	stem.bottom_radius = 0.24
	stem.height = 1.0
	stem.radial_segments = 6
	stem.rings = 0
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 8
	puff.rings = 5
	var bark := Color("#4b3530")
	var parts := [[stem,Transform3D(Basis.from_scale(Vector3(1,3.0,1)),Vector3(0,1.5,0)),bark]]
	for arm in [[0.7,0.5],[2.6,0.62],[4.6,0.55]]:
		var way := Vector3(cos(arm[0])*0.85,1.0,sin(arm[0])*0.85).normalized()
		parts.append([stem,Transform3D(Basis(Quaternion(Vector3.UP,way))*Basis.from_scale(Vector3(0.6,2.2,0.6)),Vector3(0,2.5,0)+way*1.1),bark])
	var pinks := [Color("#c98499"),Color("#d39aac"),Color("#bb7089"),Color("#dcaebb")]
	for i in 8:
		var turn := i*2.4
		var out := 0.5+0.95*fposmod(i*0.618,1.0)
		var size := 0.95+0.45*fposmod(i*0.37,1.0)
		parts.append([puff,Transform3D(Basis.from_scale(Vector3(size,size*0.92,size)),Vector3(cos(turn)*out*1.3,4.1+0.75*fposmod(i*0.53,1.0),sin(turn)*out*1.3)),pinks[i%4]])
	return _melt(parts)


# ---------------------------------------------------------------- Schrein, Pagode, Tore

func _solid(body: StaticBody3D, size: Vector3, at: Vector3, tint: String, blocks := true) -> void:
	Props.box(body,size,at,Props.material(tint))
	if blocks:
		Props.solid_box(body,size,at)


func _site(title: String, at: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = Vector3(at.x,0,at.y)
	add_child(body)
	return body


## Viereckiges geschwungenes Dach: zwei Stufen, unten flacher als oben.
func _roof(body: Node3D, at: Vector3, wide: float, deep: float, rise: float, tint: String) -> void:
	for step in [[1.0,0.0,0.42,0.62],[0.62,0.42,1.0,0.05]]:
		var slab := CylinderMesh.new()
		slab.radial_segments = 4
		slab.rings = 0
		slab.bottom_radius = float(step[0])*0.7071
		slab.top_radius = float(step[3])*0.7071
		slab.height = float(step[2])-float(step[1])
		var piece := Props.piece(body,slab,at+Vector3.UP*rise*(float(step[1])+slab.height*0.5),Props.material(tint))
		piece.basis = Basis.from_scale(Vector3(wide,rise,deep))*Basis(Vector3.UP,PI*0.25)


func _torii(body: StaticBody3D, z: float, wide: float, high: float) -> void:
	var red := "#c8321f"
	for side in [-1,1]:
		_solid(body,Vector3(0.42,high,0.42),Vector3(side*wide*0.5,high*0.5,z),red)
		_solid(body,Vector3(0.62,0.5,0.62),Vector3(side*wide*0.5,0.25,z),"#25201d",false)
	_solid(body,Vector3(wide+0.9,0.30,0.30),Vector3(0,high*0.80,z),red,false)
	_solid(body,Vector3(wide+2.0,0.36,0.46),Vector3(0,high+0.10,z),red,false)
	_solid(body,Vector3(wide+2.4,0.20,0.62),Vector3(0,high+0.38,z),"#25201d",false)
	_solid(body,Vector3(0.6,0.8,0.12),Vector3(0,high*0.92,z+0.12),"#d9b23a",false)


func _stone_lantern(body: StaticBody3D, at: Vector3) -> void:
	_solid(body,Vector3(0.6,0.2,0.6),at+Vector3.UP*0.1,"#8f8d84",false)
	_solid(body,Vector3(0.24,1.0,0.24),at+Vector3.UP*0.7,"#9c998f")
	_solid(body,Vector3(0.5,0.42,0.5),at+Vector3.UP*1.40,"#f1d79a",false)
	_roof(body,at+Vector3.UP*1.60,0.95,0.95,0.42,"#8f8d84")


func _shrine(at_tile: Callable) -> void:
	var place: Rect2 = PLACES[0]
	var body := _site("Schrein",place.get_center())
	var south := place.size.y*0.5
	_solid(body,Vector3(place.size.x-3.0,0.10,place.size.y-3.0),Vector3(0,0.05,0),"#7b766a",false)
	_solid(body,Vector3(4.2,0.04,place.size.y-26.0),Vector3(0,0.12,12.0),"#8f8d84",false)
	for i in 7:
		_torii(body,south-4.0-i*5.4,4.6 if i>0 else 7.0,4.2 if i>0 else 5.8)
	for i in 4:
		for side in [-1,1]:
			_stone_lantern(body,Vector3(side*4.6,0.1,south-8.0-i*11.0))
	var hall := Vector3(0,0,-south+14.0)
	_solid(body,Vector3(17.0,1.0,12.0),hall+Vector3(0,0.5,0),"#8f8d84")
	for step in 4:
		_solid(body,Vector3(5.0,0.25*(4-step),0.42),hall+Vector3(0,0.125*(4-step),6.2+step*0.42),"#a5a297")
	_solid(body,Vector3(13.0,3.4,7.0),hall+Vector3(0,2.7,-0.8),"#e9e2d0")
	for i in 6:
		_solid(body,Vector3(0.36,3.6,0.36),hall+Vector3(-7.0+i*2.8,2.8,4.6),"#b63222")
	for i in 5:
		_solid(body,Vector3(2.2,2.6,0.08),hall+Vector3(-5.6+i*2.8,2.4,2.74),"#5a3a28" if i!=2 else "#2a1b14",false)
	_roof(body,hall+Vector3(0,4.5,0.6),20.0,15.0,4.6,"#34414a")
	_solid(body,Vector3(9.0,0.5,0.7),hall+Vector3(0,8.95,0.6),"#28323a",false)
	_solid(body,Vector3(2.2,0.9,1.1),hall+Vector3(0,1.45,4.2),"#7a4a2c")
	for side in [-1,1]:
		_solid(body,Vector3(0.4,1.1,place.size.y-8.0),Vector3(side*(place.size.x*0.5-2.0),0.55,-2.0),"#b63222")
		for i in 6:
			var there := place.get_center()+Vector2(side*15.0,-24.0+i*11.0)
			_tree(at_tile.call(there.x,there.y),there.x,there.y,1.05+0.1*(i%3),i*37+side)
	preload("res://static_merge.gd").plain(body)


func _garden(at_tile: Callable) -> void:
	var place: Rect2 = PLACES[1]
	var body := _site("Pagodengarten",place.get_center())
	_solid(body,Vector3(place.size.x-2.0,0.10,place.size.y-2.0),Vector3(0,0.05,0),"#52663a",false)
	_solid(body,Vector3(4.0,0.04,place.size.y-4.0),Vector3(0,0.12,0),"#8a8474",false)
	var foot := Vector3(0,0,-34.0)
	_solid(body,Vector3(17.0,1.2,17.0),foot+Vector3.UP*0.6,"#8f8d84")
	for step in 4:
		_solid(body,Vector3(4.4,0.3*(4-step),0.42),foot+Vector3(0,0.15*(4-step),8.7+step*0.42),"#a5a297")
	var y := 1.2
	for tier in 5:
		var wide := 10.5-tier*1.35
		_solid(body,Vector3(wide,3.0,wide),foot+Vector3.UP*(y+1.5),"#ece5d4")
		for i in 4:
			for face in [Vector3(1,0,0),Vector3(0,0,1)]:
				for side in [-1,1]:
					var along: Vector3 = face*(-wide*0.5+wide*i/3.0)
					_solid(body,Vector3(0.28,3.0,0.28),foot+Vector3.UP*(y+1.5)+along+Vector3(face.z,0,face.x)*side*wide*0.5,"#b63222",false)
		_solid(body,Vector3(wide+1.6,0.16,wide+1.6),foot+Vector3.UP*(y+0.45),"#b63222",false)
		_roof(body,foot+Vector3.UP*(y+3.0),wide+5.0,wide+5.0,1.9,"#2f3a42")
		y += 3.9
	_solid(body,Vector3(0.22,6.0,0.22),foot+Vector3.UP*(y+3.0),"#c9a23a",false)
	for i in 6:
		_solid(body,Vector3(0.9-i*0.09,0.10,0.9-i*0.09),foot+Vector3.UP*(y+1.6+i*0.6),"#c9a23a",false)
	_solid(body,Vector3(1.8,2.3,0.1),foot+Vector3(0,2.35,5.28),"#3a241a",false)
	# Teich mit roter Bogenbrücke
	var pond := Vector3(0,0,22.0)
	_solid(body,Vector3(34.0,0.05,17.0),pond+Vector3.UP*0.11,"#2f6f7c",false)
	for i in 26:
		var turn := TAU*i/26.0
		_solid(body,Vector3(1.5,0.5,1.2),pond+Vector3(cos(turn)*17.2,0.2,sin(turn)*8.8),"#87857b" if i%3 else "#6f6e66",absf(cos(turn))>0.25)
	for i in 9:
		var share := (i-4)/4.0
		var lift := 1.15*(1.0-share*share)
		_solid(body,Vector3(3.4,0.22,2.55),pond+Vector3(0,0.16+lift,share*9.6),"#a5522f")
		for side in [-1,1]:
			_solid(body,Vector3(0.16,1.0,0.16),pond+Vector3(side*1.6,0.7+lift,share*9.6),"#c8321f",false)
			_solid(body,Vector3(0.14,0.14,2.6),pond+Vector3(side*1.6,1.15+lift,share*9.6),"#c8321f")
	for side in [-1,1]:
		for i in 5:
			_stone_lantern(body,Vector3(side*3.4,0.1,-20.0+i*7.0))
		for i in 10:
			var there := place.get_center()+Vector2(side*(20.0+(i%2)*3.0),-60.0+i*13.0)
			_tree(at_tile.call(there.x,there.y),there.x,there.y,1.0+0.12*(i%3),i*53+side)
	preload("res://static_merge.gd").plain(body)


## Rotes Stadttor über der Landstraße, mit Neonschrift.
func _gate(roads: Node3D, near: Vector2) -> void:
	var edge: Dictionary = roads.travel.start_edge(near)
	if edge.is_empty():
		return
	var way: Vector2 = edge.direction
	var half := float(edge.segment.width)+3.6
	var body := _site("Stadttor",edge.at)
	body.position.y = get_parent().get_parent()._ground_y(edge.at.x,edge.at.y)
	body.rotation.y = atan2(way.x,way.y)
	for side in [-1,1]:
		_solid(body,Vector3(1.2,9.0,1.2),Vector3(side*half,4.0,0),"#b63222")
		_solid(body,Vector3(1.7,1.6,1.7),Vector3(side*half,0.3,0),"#25201d")
	_solid(body,Vector3(half*2.0+3.0,0.7,0.8),Vector3(0,6.4,0),"#b63222",false)
	_solid(body,Vector3(half*2.0+4.4,0.8,1.2),Vector3(0,8.7,0),"#b63222",false)
	_solid(body,Vector3(9.6,1.75,0.7),Vector3(0,7.5,0),"#17131a",false)
	_roof(body,Vector3(0,9.1,0),half*2.0+7.0,4.2,1.7,"#2f3a42")
	preload("res://static_merge.gd").plain(body)
	for side in [0.0,PI]:
		var label := Label3D.new()
		label.text = "黒金  KUROGANE"
		label.font = load(FONT)
		label.font_size = 96
		label.pixel_size = 0.0115
		label.modulate = Color("#ff5a7a")
		label.outline_modulate = Color("#5a0f24")
		label.outline_size = 12
		label.position = Basis(Vector3.UP,side)*Vector3(0,0,0.37)+Vector3.UP*7.5
		label.rotation.y = side
		label.visibility_range_end = 320.0
		body.add_child(label)


# ---------------------------------------------------------------- Bahnübergänge

func _level_crossings(roads: Node3D) -> void:
	_bell_on = Props.material("#ff3a2a").duplicate()
	_bell_on.emission_enabled = true
	_bell_on.emission = Color("#ff2a1a")
	_bell_on.emission_energy_multiplier = 2.4
	_bell_off = Props.material("#4a1512")
	var rail: Array = roads.KURO_RAILS[0]
	for route in roads.paved_routes:
		var points: PackedVector2Array = route.curve.get_baked_points()
		for i in range(0,points.size()-4,4):
			if not roads.in_city(points[i],40.0):
				continue
			var hit: Variant = Geometry2D.segment_intersects_segment(points[i],points[i+4],rail[0],rail[1])
			if hit!=null:
				_barrier(hit,points[i].direction_to(points[i+4]),float(route.radius))


func _barrier(at: Vector2, way: Vector2, radius: float) -> void:
	for side in [-1,1]:
		var foot: Vector2 = at+way*side*7.6-way.orthogonal()*side*(radius+1.3)
		# Mündet dort noch eine Straße ein, rückt der Pfosten weiter an den Rand.
		var out: Vector2 = -way.orthogonal()*float(side)
		for i in 12:
			if get_parent().get_parent().roads.paved_at(foot) or get_parent().get_parent().roads.paved_at(foot+out*1.2):
				foot += out*1.5
		var body := _site("Bahnuebergang",foot)
		body.rotation.y = atan2(way.x*side,way.y*side)
		_solid(body,Vector3(0.18,3.6,0.18),Vector3(0,1.8,0),"#d9b23a")
		for i in 5:
			_solid(body,Vector3(0.20,0.34,0.20),Vector3(0,0.45+i*0.68,0),"#1c1b1a",false)
		for tilt in [-0.7,0.7]:
			var arm := Props.box(body,Vector3(1.5,0.20,0.06),Vector3(0,3.5,0.12),Props.material("#e8c23a"))
			arm.rotation.z = tilt
		_solid(body,Vector3(1.1,0.36,0.14),Vector3(0,2.7,0.08),"#1c1b1a",false)
		preload("res://static_merge.gd").plain(body)
		var lights := []
		for x in [-0.34,0.34]:
			var lens := Props.ellipsoid(body,Vector3(0.14,0.14,0.07),Vector3(x,2.7,0.18),_bell_off)
			lens.visibility_range_end = 160.0
			lights.append(lens)
		_bells.append([Vector3(foot.x,0,foot.y),lights,-1])


func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.4
	var world := get_tree().current_scene
	if not world or not world.get("clock"):
		return
	var dark: float = world.clock.darkness
	_signs.set_shader_parameter("night",dark)
	_shine.set_shader_parameter("night",dark)
	_glow.emission_enabled = dark>0.25
	_glow.emission_energy_multiplier = dark*0.9
	var camera := get_viewport().get_camera_3d()
	if not camera or not world.get("transit"):
		return
	var here := camera.global_position
	if not Rect2(-1260,650,1700,1060).grow(200.0).has_point(Vector2(here.x,here.z)):
		return
	var train: Dictionary = {}
	for line in world.transit.lines:
		if line.code=="RE 2":
			train = line
	var phase := (Time.get_ticks_msec()/400)%2
	for bell in _bells:
		var ring: bool = not train.is_empty() and Vector2(bell[0].x,bell[0].z).distance_squared_to(train.position)<190.0*190.0
		var state := phase if ring else -1
		if state!=bell[2]:
			bell[2] = state
			for i in 2:
				bell[1][i].material_override = _bell_on if state==i else _bell_off
