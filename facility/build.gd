extends RefCounted
## Baut ein Stück der Anlage (CHUNK × CHUNK Felder): ein Mesh für alles Feste, dazu Kollision und Türen (door.gd).

const Plan := preload("res://facility/plan.gd")
const Door := preload("res://facility/door.gd")
const CHUNK := 8
const W := Plan.WIDE
const LOOK := {
	Plan.Zone.LIGHT:{"wall":"#b9b8b0","band":"#c9763a","floor":"#8f9290","roof":"#75777a","lamp":"#e8f1ff"},
	Plan.Zone.CHECK:{"wall":"#8a625a","band":"#8a1a14","floor":"#7a6660","roof":"#3a302e","lamp":"#ff3a22"},
	Plan.Zone.HEAVY:{"wall":"#8a8274","band":"#3a3733","floor":"#7a7468","roof":"#5a564e","lamp":"#ffc98a"},
	Plan.Zone.SILO:{"wall":"#76726e","band":"#7a1a12","floor":"#7a756c","roof":"#2c2a29","lamp":"#ff4a30"},
	Plan.Zone.YARD:{"wall":"#98a2a8","band":"#5e6468","floor":"#7c8482","roof":"#000000","lamp":"#bcd4ff"},
	Plan.Zone.HOLE:{"wall":"#4a443c","band":"#4a443c","floor":"#4a443a","roof":"#3a352e","lamp":"#ffffff"},
}

var plan: Plan
var paint: ShaderMaterial
var root: StaticBody3D
var lamps: Array = []
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color) -> void:
	_v.append_array([a,b,c,a,c,d])
	for i in 6:
		_n.append(normal)
		_c.append(tint)


func box(at: Vector3, size: Vector3, tint: Color, turn := Basis.IDENTITY) -> void:
	for axis in 3:
		for side: float in [-1.0,1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var u := Vector3.ZERO
			u[(axis+1)%3] = 1.0
			var w := out.cross(u)
			var middle := at+turn*(out*size*0.5)
			var x := turn*(u*size*0.5)
			var y := turn*(w*size*0.5)
			quad(middle-x-y,middle-x+y,middle+x+y,middle+x-y,turn*out,tint)


func solid(at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	shape.position = at
	root.add_child(shape)


static func tone(code: Variant, kind: float) -> Color:
	return Color(Color(code),kind)


## Senkrechte Fläche mit Blick nach -out
func wall(foot: Vector3, out: Vector3, width: float, low: float, top: float, tint: Color) -> void:
	var along := Vector3(-out.z,0,out.x)*width*0.5
	quad(foot-along+Vector3.UP*low,foot-along+Vector3.UP*top,foot+along+Vector3.UP*top,foot+along+Vector3.UP*low,-out,tint)


func make(source: Plan, surface: ShaderMaterial, spot: Vector2i, facility: Node3D) -> StaticBody3D:
	plan = source
	paint = surface
	root = StaticBody3D.new()
	root.collision_mask = 0
	root.name = "Stueck_%d_%d_%d" % [plan.depth,spot.x,spot.y]
	var origin := spot*CHUNK
	root.position = plan.base+Vector3(origin.x*W,0,origin.y*W)
	var used := false
	for z in CHUNK:
		var ground := -1
		var rock := -1
		var last := 0.0
		for x in CHUNK+1:
			var cell := origin+Vector2i(x,z)
			var kind := plan.at(cell) if x<CHUNK else -1
			var filled := x<CHUNK and kind==Plan.ROCK and _edge(cell)
			if filled and rock<0:
				rock = x
			elif not filled and rock>=0:
				solid(Vector3((rock+x)*0.5*W,5.0,(z+0.5)*W),Vector3((x-rock)*W,14.0,W))
				rock = -1
			var walkable := x<CHUNK and kind!=Plan.ROCK and kind!=Plan.VOID
			if walkable and ground<0:
				ground = x
			elif not walkable and ground>=0:
				solid(Vector3((ground+x)*0.5*W,-0.25,(z+0.5)*W),Vector3((x-ground)*W,0.5,W))
				ground = -1
			if x<CHUNK and kind!=Plan.ROCK:
				used = true
				var high := plan.high(cell)
				if high>0.0:
					solid(Vector3((x+0.5)*W,high+0.25,(z+0.5)*W),Vector3(W,0.5,W))
				_cell(cell,Vector3((x+0.5)*W,0,(z+0.5)*W),kind,high)
	if not used and root.get_child_count()==0:
		return root
	for door in plan.doors:
		if Rect2i(origin,Vector2i.ONE*CHUNK).has_point(door.cell):
			_frame(door,plan.place(door.cell)-root.position)
			var leaf := Door.new()
			leaf.setup(facility,plan,door)
			leaf.position = plan.place(door.cell)-root.position
			root.add_child(leaf)
	_signs(origin)
	if _v.is_empty():
		return root
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.visibility_range_end = 78.0
	root.add_child(node)
	root.set_meta("lamps",lamps.map(func(entry): return [entry[0]+root.position,entry[1],entry[2]]))
	return root


func _edge(cell: Vector2i) -> bool:
	for y in range(-1,2):
		for x in range(-1,2):
			if plan.at(cell+Vector2i(x,y))!=Plan.ROCK:
				return true
	return false


func _cell(cell: Vector2i, m: Vector3, kind: int, high: float) -> void:
	var zone := plan.zone_at(cell)
	var look: Dictionary = LOOK[zone]
	var room := plan.room_at(cell)
	var art: String = plan.kinds[room].kind if room>=0 else "gang"
	var h := W*0.5
	var hashed := absi(hash(Vector3i(cell.x,cell.y,plan.seed_value%9973)))
	var floor_kind := 0.25 if zone==Plan.Zone.LIGHT else 0.5 if zone in [Plan.Zone.HOLE,Plan.Zone.YARD] else 0.75
	if art in ["klinik","op","dusche","labor"]:
		floor_kind = 0.25
	var ground := tone(look.floor,floor_kind)
	if art in ["klinik","op","dusche"]:
		ground = tone("#a8aeac",0.25)
	elif art=="rat":
		ground = tone("#4a1f22",0.5)
	if kind==Plan.VOID:
		# Schacht nach unten, dunkel, mit einem Glimmen am Grund
		var deep := -26.0
		for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if plan.at(cell+way)!=Plan.VOID:
				var out := Vector3(way.x,0,way.y)
				wall(m+out*h,out,W,deep,0.0,tone(Color(look.wall).darkened(0.45),0.5))
		quad(m+Vector3(-h,deep,-h),m+Vector3(h,deep,-h),m+Vector3(h,deep,h),m+Vector3(-h,deep,h),Vector3.UP,tone("#5a0c06" if zone==Plan.Zone.SILO else "#06090c",1.0))
	else:
		quad(m+Vector3(-h,0,-h),m+Vector3(h,0,-h),m+Vector3(h,0,h),m+Vector3(-h,0,h),Vector3.UP,ground)
		for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if plan.at(cell+way)==Plan.VOID:
				_rail(m+Vector3(way.x,0,way.y)*(h-0.08),way)
	if high>0.0:
		quad(m+Vector3(-h,high,h),m+Vector3(h,high,h),m+Vector3(h,high,-h),m+Vector3(-h,high,-h),Vector3.DOWN,tone(look.roof,0.25 if art in ["buero","kantine","klinik","op","schlaf"] else 0.5))
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		var out := Vector3(way.x,0,way.y)
		var there := plan.at(cell+way)
		if there!=Plan.ROCK:
			var other := plan.high(cell+way)
			if other<high-0.05 and high>0.0:
				wall(m+out*h,out,W,other,high,tone(look.wall,0.5))
			continue
		_wall(cell,way,m,out,h,high if high>0.0 else 7.0,zone,look,art,hashed)
	if zone==Plan.Zone.HEAVY and room<0 or zone==Plan.Zone.CHECK and room<0:
		_ribs(cell,m,h,high,look)
	if room<0 and zone!=Plan.Zone.HOLE and (cell.x+cell.y*3)%3==0 and high>0.0:
		_ceiling_lamp(m,high,look,hashed)
	elif room>=0 and high>0.0 and posmod(cell.x-plan.rooms[room].position.x,3)==1 and posmod(cell.y-plan.rooms[room].position.y,3)==1:
		_ceiling_lamp(m,high,look,hashed)
	if zone==Plan.Zone.HOLE:
		_rubble(cell,m,h,hashed)
	if plan.scenes.has(cell):
		_prop(plan.scenes[cell],cell,m,hashed,high)
	if room>=0 and plan.kinds[room].kind=="zellen" and cell in plan.spots.get("spawn",[]):
		_bunk(cell,m)
	for gate in plan.teslas:
		if gate[0]==cell:
			_tesla(m,gate[1],high)
	if plan.spots.get("gore",[]).any(func(spot): return maxi(absi(spot.x-cell.x),absi(spot.y-cell.y))<=1) or room<0 and hashed%23==0 and zone!=Plan.Zone.YARD:
		_blood(m,hashed)


func _wall(cell: Vector2i, way: Vector2i, m: Vector3, out: Vector3, h: float, high: float, zone: int, look: Dictionary, art: String, hashed: int) -> void:
	var foot := m+out*h
	var along := Vector3(absf(out.z),0,absf(out.x))
	var tint := tone(look.wall,0.5)
	if art in ["dusche","op","klinik"]:
		tint = tone("#b4bcb8",0.25)
	elif art=="rat":
		tint = tone("#4a3428",0.0)
	elif art in ["blut","blut_b"]:
		tint = tone(Color(look.wall).darkened(0.18),0.5)
	if zone==Plan.Zone.LIGHT and art not in ["dusche"]:
		wall(foot,out,W,0.0,1.05,tone(Color(look.wall).darkened(0.10),0.5))
		wall(foot,out,W,1.05,1.22,tone(look.band,0.0))
		wall(foot,out,W,1.22,high,tint)
		box(foot-out*0.03+Vector3.UP*0.09,along*W+out.abs()*0.06+Vector3.UP*0.18,tone("#2c2d2f",0.0))
	elif zone==Plan.Zone.HEAVY and art=="gang":
		# Achteckiger Tunnel: unten und oben schräg
		wall(foot,out,W,0.75,high-0.85,tint)
		var side := Vector3(-out.z,0,out.x)*h
		var lean := (-out+Vector3.UP).normalized()
		quad(foot-side-out*0.55,foot-side+Vector3.UP*0.75,foot+side+Vector3.UP*0.75,foot+side-out*0.55,lean,tone(Color(look.wall).darkened(0.15),0.5))
		lean = (-out+Vector3.DOWN).normalized()
		quad(foot-side+Vector3.UP*(high-0.85),foot-side-out*0.75+Vector3.UP*high,foot+side-out*0.75+Vector3.UP*high,foot+side+Vector3.UP*(high-0.85),lean,tone(Color(look.wall).darkened(0.25),0.5))
		if hashed%3!=0:
			for i in 2:
				box(foot-out*0.16+Vector3.UP*(1.55+i*0.32),along*W+out.abs()*0.13+Vector3.UP*0.13,tone(["#5a2a1e","#6b6356","#3d4a4c"][(cell.x+cell.y+i)%3],0.0))
	else:
		wall(foot,out,W,0.0,high,tint)
		if zone==Plan.Zone.CHECK:
			box(foot-out*0.25+Vector3.UP*high*0.5,along*1.1+out.abs()*0.5+Vector3.UP*high,tone(Color(look.wall).darkened(0.2),0.5))
			box(foot-out*0.55+Vector3.UP*2.4,along*0.5+out.abs()*0.10+Vector3.UP*0.12,tone("#ff2a18",1.0))
			lamps.append([foot-out*0.9+Vector3.UP*2.4,Color("#ff2a18"),hashed])
		elif zone==Plan.Zone.YARD:
			box(foot-out*0.15+Vector3.UP*7.0,along*W+out.abs()*0.5+Vector3.UP*0.3,tone("#3d4246",0.5))
			for i in 3:
				box(foot+Vector3.UP*(7.3+i*0.22),along*W+Vector3.UP*0.03+out.abs()*0.03,tone("#8a8f92",0.0))
			if (cell.x+cell.y)%5==0:
				box(foot-out*0.2+Vector3.UP*4.6,along*0.7+out.abs()*0.3+Vector3.UP*0.2,tone("#dfe9ff",1.0))
				lamps.append([foot-out*1.0+Vector3.UP*4.3,Color("#bcd4ff"),1])
	if zone in [Plan.Zone.LIGHT,Plan.Zone.HEAVY] and hashed%11==0 and art=="gang":
		# Kabelkasten
		box(foot-out*0.14+Vector3.UP*1.75,along*0.55+out.abs()*0.24+Vector3.UP*0.75,tone("#3c4144",0.0))
		box(foot-out*0.27+Vector3.UP*1.95,along*0.06+out.abs()*0.02+Vector3.UP*0.06,tone("#ff3020" if hashed%2 else "#30ff60",1.0))
	if hashed%17==3 and art!="gang":
		box(foot-out*0.10+Vector3.UP*(high-0.55),along*0.9+out.abs()*0.16+Vector3.UP*0.5,tone("#1d1f21",0.0))
		for i in 4:
			box(foot-out*0.19+Vector3.UP*(high-0.72+i*0.11),along*0.8+out.abs()*0.03+Vector3.UP*0.03,tone("#4c5154",0.0))


func _ribs(cell: Vector2i, m: Vector3, h: float, high: float, look: Dictionary) -> void:
	if (cell.x+cell.y)%2!=0:
		return
	var dark := tone(Color(look.wall).darkened(0.45),0.0)
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT]:
		if plan.at(cell+way)==Plan.ROCK and plan.at(cell-way)==Plan.ROCK:
			var out := Vector3(way.x,0,way.y)
			var along := Vector3(absf(out.z),0,absf(out.x))
			for side: float in [-1.0,1.0]:
				box(m+out*side*(h-0.18)+Vector3.UP*high*0.5,along*0.34+out.abs()*0.36+Vector3.UP*high,dark)
			box(m+Vector3.UP*(high-0.14),along*0.34+out.abs()*W+Vector3.UP*0.28,dark)


func _ceiling_lamp(m: Vector3, high: float, look: Dictionary, hashed: int) -> void:
	var broken := hashed%5==0
	if high>4.6:
		# In hohen Räumen hängen die Lampen an Stangen herunter
		box(m+Vector3.UP*(high+4.2)*0.5,Vector3(0.05,high-4.2,0.05),tone("#26282a",0.0))
		high = 4.2
	box(m+Vector3.UP*(high-0.05),Vector3(1.3,0.10,0.42),tone("#26282a",0.0))
	box(m+Vector3.UP*(high-0.11),Vector3(1.15,0.04,0.28),tone(Color(look.lamp).darkened(0.86) if broken else look.lamp,0.0 if broken else 1.0))
	if not broken:
		lamps.append([m+Vector3.UP*(high-0.55),Color(look.lamp),hashed])


func _rail(at: Vector3, way: Vector2i) -> void:
	var out := Vector3(way.x,0,way.y)
	var along := Vector3(absf(out.z),0,absf(out.x))
	var steel := tone("#a86a28",0.0)
	for y in [0.55,1.05]:
		box(at+Vector3.UP*y,along*W+out.abs()*0.05+Vector3.UP*0.05,steel)
	for i in 3:
		box(at+along*(i-1)*W*0.48+Vector3.UP*0.52,Vector3(0.06,1.05,0.06),steel)
	solid(at+Vector3.UP*0.55,along*W+out.abs()*0.10+Vector3.UP*1.1)


func _rubble(cell: Vector2i, m: Vector3, h: float, hashed: int) -> void:
	var way: Vector2i = plan.holes.get(cell,Vector2i.RIGHT)
	var out := Vector3(absf(way.x),0,absf(way.y))
	var side := Vector3(out.z,0,out.x)
	for i in 9:
		var bits := hashed>>i
		var tall := 0.25+0.22*(bits%5)
		var edge := -1.0 if i%2==0 else 1.0
		box(m+side*edge*(h-0.30-0.05*(bits%4))+out*(i-4)*0.36+Vector3.UP*tall*0.5,Vector3(0.7,tall,0.6),tone(["#4a453d","#5b554a","#37332d"][bits%3],0.5),Basis(Vector3.UP,bits*0.7)*Basis(Vector3.RIGHT,0.3*(bits%3-1)))
	for i in 3:
		box(m+side*(1.0 if i%2 else -1.0)*0.9+out*(i-1)*0.8+Vector3.UP*1.4,Vector3(0.05,1.9,0.05),tone("#7a4a30",0.0),Basis(Vector3(1,0,1).normalized(),0.4*(i-1)))


func _blood(m: Vector3, hashed: int) -> void:
	for i in 5:
		var bits := hashed>>(i*2)
		var at: Vector3 = m+Vector3((bits%9-4)*0.27,0.006+i*0.001,((bits>>3)%9-4)*0.27)
		var wide := 0.18+0.12*(bits%5)
		var turn := Basis(Vector3.UP,bits*0.9)
		var x := turn*Vector3(wide,0,0)
		var z := turn*Vector3(0,0,wide*0.62)
		var tint := tone("#3a0504" if i%2 else "#520907",0.0)
		# Achteck statt Rechteck, sonst sieht es wie ein Teppich aus
		for k in 8:
			var a := TAU*k/8.0
			var b := TAU*(k+1)/8.0
			_v.append_array([at,at+x*cos(a)+z*sin(a),at+x*cos(b)+z*sin(b)])
			for n in 3:
				_n.append(Vector3.UP)
				_c.append(tint)


func _tesla(m: Vector3, way: Vector2i, high: float) -> void:
	var out := Vector3(absf(way.x),0,absf(way.y))
	var side := Vector3(out.z,0,out.x)
	for s: float in [-1.0,1.0]:
		box(m+side*s*1.36+Vector3.UP*high*0.5,side*0.42+out*0.9+Vector3.UP*high,tone("#2a2e33",0.0))
		for y in 4:
			box(m+side*s*1.12+Vector3.UP*(0.5+y*0.75),side*0.10+out*0.5+Vector3.UP*0.16,tone("#b8c4cc",0.0))
	box(m+Vector3.UP*(high-0.18),side*W+out*0.9+Vector3.UP*0.36,tone("#2a2e33",0.0))
	box(m+Vector3.UP*0.012,side*2.3+out*0.9+Vector3.UP*0.02,tone("#c8a01c",0.0))


func _frame(door: Dictionary, m: Vector3) -> void:
	var out := Vector3(absf(door.way.x),0,absf(door.way.y))
	var side := Vector3(out.z,0,out.x)
	var spot: Vector2i = door.cell
	var high := maxf(plan.high(spot),0.1)
	if door.kind=="halt":
		high = plan.high(spot)
	var dark := tone("#25272a" if door.kind!="zelle" else "#3c3f42",0.0)
	var wide := 1.7 if not door.get("heavy",false) else 2.4
	var rest := (W-wide)*0.5
	for s: float in [-1.0,1.0]:
		var at: Vector3 = m+side*s*(wide*0.5+rest*0.5)+Vector3.UP*high*0.5
		var size := side*rest+out*0.36+Vector3.UP*high
		box(at,size,dark)
		solid(at,size)
	var top := m+Vector3.UP*(2.45+(high-2.45)*0.5)
	if high>2.5:
		box(top,side*W+out*0.36+Vector3.UP*(high-2.45),dark)
		solid(top,side*W+out*0.36+Vector3.UP*(high-2.45))
	if int(door.card)>0:
		for s: float in [-1.0,1.0]:
			box(m+side*(wide*0.5+0.28)+out*s*0.22+Vector3.UP*1.25,side*0.20+out*0.08+Vector3.UP*0.32,tone("#0e1012",0.0))
			box(m+side*(wide*0.5+0.28)+out*s*0.27+Vector3.UP*1.32,side*0.13+out*0.02+Vector3.UP*0.09,tone(["#ffffff","#ffffff","#3aa0ff","#ffd23a","#ff7a2a","#d02aff"][door.card],1.0))


# ---------------------------------------------------------------- Einrichtung

## Zelle: Pritsche an der Seitenwand, Klo in der Ecke gegenüber. Die Mitte bleibt frei.
func _bunk(cell: Vector2i, m: Vector3) -> void:
	var front := Vector3.BACK
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if plan.door_at.has(cell+way):
			front = Vector3(way.x,0,way.y)
	var turn := Basis(Vector3(front.z,0,-front.x),Vector3.UP,front)
	var steel := tone("#5d6367",0.0)
	for part: Array in [[Vector3(-1.10,0.40,-0.50),Vector3(0.86,0.06,2.02),steel],[Vector3(-1.10,0.50,-0.50),Vector3(0.80,0.15,1.94),tone("#b9bcb6",0.0)],
			[Vector3(-1.10,0.61,-1.24),Vector3(0.58,0.11,0.36),tone("#dfe2e0",0.0)],[Vector3(-1.10,0.585,-0.10),Vector3(0.84,0.05,1.10),tone("#c8641e",0.0)],
			[Vector3(-0.72,0.19,-1.42),Vector3(0.06,0.38,0.06),steel],[Vector3(-0.72,0.19,0.42),Vector3(0.06,0.38,0.06),steel],
			[Vector3(1.22,0.21,-1.20),Vector3(0.40,0.42,0.46),tone("#aeb4b6",0.0)],[Vector3(1.22,0.44,-1.20),Vector3(0.44,0.05,0.50),tone("#8f9699",0.0)],[Vector3(1.22,0.62,-1.49),Vector3(0.44,0.44,0.14),tone("#aeb4b6",0.0)]]:
		box(m+turn*(part[0] as Vector3),part[1],part[2],turn)
	var across := turn.x.abs()
	var along := front.abs()
	solid(m+turn*Vector3(-1.10,0.30,-0.50),across*0.86+along*2.02+Vector3.UP*0.60)
	solid(m+turn*Vector3(1.22,0.40,-1.26),across*0.44+along*0.60+Vector3.UP*0.80)


func _prop(kind: String, cell: Vector2i, m: Vector3, bits: int, high: float) -> void:
	var steel := tone("#6a7074",0.0)
	var dark := tone("#25282b",0.0)
	var wood := tone("#6b5a44",0.0)
	var white := tone("#c4c8c6",0.0)
	# Rücken zur Wand
	var back := Vector3(0,0,-1)
	for way: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
		if plan.at(cell+way)==Plan.ROCK:
			back = Vector3(way.x,0,way.y)
			break
	var side := Vector3(-back.z,0,back.x)
	var turn := Basis(side.abs() if false else side,Vector3.UP,-back)
	var put := func(at: Vector3, size: Vector3, tint: Color) -> void: box(m+turn*at,size,tint,turn)
	match kind:
		"wand":
			box(m+Vector3.UP*high*0.5,Vector3(W,high,W),tone("#9a9a94",0.5))
			solid(m+Vector3.UP*high*0.5,Vector3(W,high,W))
		"fenster","tor_x":
			# Quer zur Zelle dahinter: Reihe gleicher Felder
			var long := Vector3(1,0,0) if plan.scenes.get(cell+Vector2i.RIGHT,"")==kind or plan.scenes.get(cell+Vector2i.LEFT,"")==kind or plan.door_at.has(cell+Vector2i.RIGHT) and plan.doors[plan.door_at[cell+Vector2i.RIGHT]].kind=="halt" or plan.door_at.has(cell+Vector2i.LEFT) and plan.doors[plan.door_at[cell+Vector2i.LEFT]].kind=="halt" else Vector3(0,0,1)
			var thin := Vector3(long.z,0,long.x)
			if kind=="tor_x":
				box(m+Vector3.UP*high*0.5,long*W+thin*0.7+Vector3.UP*high,tone("#5a1c16",0.5))
				for s: float in [-1.0,1.0]:
					box(m+thin*s*0.38+Vector3.UP*1.7,long*0.25+thin*0.08+Vector3.UP*3.4,dark,Basis(thin,0.75))
					box(m+thin*s*0.38+Vector3.UP*1.7,long*0.25+thin*0.08+Vector3.UP*3.4,dark,Basis(thin,-0.75))
			else:
				box(m+Vector3.UP*0.45,long*W+thin*0.4+Vector3.UP*0.9,tone("#8b8d8a",0.5))
				box(m+Vector3.UP*(2.6+(high-2.6)*0.5),long*W+thin*0.4+Vector3.UP*(high-2.6),tone("#8b8d8a",0.5))
				for i in 3:
					box(m+long*(i-1)*(W*0.5-0.05)+Vector3.UP*1.75,long*0.10+thin*0.22+Vector3.UP*1.7,dark)
				_glass(m+Vector3.UP*1.75,long*W+thin*0.06+Vector3.UP*1.7)
			solid(m+Vector3.UP*high*0.5,long*W+thin*0.5+Vector3.UP*high)
		"schreibtisch":
			box(m+Vector3.UP*0.74,Vector3(2.0,0.05,0.9),wood)
			for s: float in [-1.0,1.0]:
				box(m+Vector3(s*0.92,0.37,0),Vector3(0.08,0.72,0.84),dark)
			box(m+Vector3(-0.2,1.02,-0.2),Vector3(0.58,0.38,0.05),dark)
			box(m+Vector3(-0.2,1.02,-0.17),Vector3(0.52,0.32,0.01),tone("#2a6a8a" if bits%3 else "#8a1a10",1.0 if bits%2 else 0.0))
			box(m+Vector3(-0.2,0.80,0.12),Vector3(0.46,0.03,0.16),dark)
			box(m+Vector3(0.55,0.79,0.05+0.1*(bits%3)),Vector3(0.30,0.04,0.42),white,Basis(Vector3.UP,0.3*(bits%5)))
			var chair := Basis(Vector3.UP,0.6*(bits%7))
			box(m+Vector3(-0.15,0.46,0.85),Vector3(0.48,0.08,0.48),dark,chair)
			box(m+Vector3(-0.15,0.80,0.85)+chair*Vector3(0,0,0.24),Vector3(0.46,0.6,0.06),dark,chair)
			box(m+Vector3(-0.15,0.22,0.85),Vector3(0.07,0.42,0.07),steel)
			box(m+Vector3(0,0.95,-0.49),Vector3(2.0,1.1,0.05),tone("#5d6468",0.0))
			solid(m+Vector3(0,0.5,0),Vector3(2.0,1.0,1.0))
		"tisch":
			box(m+Vector3.UP*0.74,Vector3(1.9,0.06,0.9),white)
			box(m+Vector3.UP*0.37,Vector3(0.12,0.74,0.5),steel)
			for s: float in [-1.0,1.0]:
				if bits%4!=int(s+1):
					box(m+Vector3(0,0.44,s*0.80),Vector3(1.8,0.06,0.30),white)
				else:
					box(m+Vector3(0.3,0.18,s*0.95),Vector3(1.8,0.06,0.30),white,Basis(Vector3.RIGHT,1.3))
			box(m+Vector3(0.3*(bits%5-2),0.80,0.1),Vector3(0.36,0.03,0.26),tone("#b0602a",0.0),Basis(Vector3.UP,bits*0.3))
			solid(m+Vector3.UP*0.4,Vector3(1.9,0.8,1.0))
		"server":
			box(m+Vector3.UP*1.1,Vector3(2.2,2.2,0.9),dark)
			for i in 12:
				for k in 5:
					if (bits>>(i%8))%(k+2)==0:
						box(m+Vector3(-0.9+k*0.42,0.3+i*0.15,0.46),Vector3(0.05,0.04,0.02),tone(["#30ff70","#ff4020","#40b0ff"][(i+k)%3],1.0))
			solid(m+Vector3.UP*1.1,Vector3(2.2,2.2,0.9))
		"beet":
			box(m+Vector3.UP*0.32,Vector3(W,0.64,W-0.7),tone("#4c5152",0.5))
			box(m+Vector3.UP*0.65,Vector3(W-0.2,0.04,W-0.9),tone("#2a2018",0.0))
			for i in 8:
				var b := bits>>i
				var at: Vector3 = m+Vector3(-1.3+i*0.36,0.66,(b%7-3)*0.28)
				var tall := 0.45+0.22*(b%4)
				box(at+Vector3.UP*tall*0.5,Vector3(0.05,tall,0.05),tone("#2f4a22",0.0),Basis(Vector3.RIGHT,0.2*(b%3-1)))
				for k in 3:
					box(at+Vector3.UP*tall*(0.5+0.22*k),Vector3(0.5-0.1*k,0.03,0.14),tone(["#2f6a2a","#3f7a30","#5a1f2a"][(b+k)%3],0.0),Basis(Vector3.UP,b*0.8+k*2.1)*Basis(Vector3.FORWARD,0.4))
			solid(m+Vector3.UP*0.5,Vector3(W,1.0,W-0.7))
		"kisten":
			for i in 1+bits%3:
				var size := 0.95-0.12*i
				box(m+Vector3((bits>>i)%3*0.2-0.2,0.48+0.9*i if i<2 else 0.4,(bits>>(i+2))%3*0.2-0.2+(0.95 if i==2 else 0.0)),Vector3(size,size,size),tone(["#5d6a52","#6e5a3e","#585e63"][(bits>>i)%3],0.0),Basis(Vector3.UP,0.4*((bits>>i)%5)))
			solid(m+Vector3.UP*0.7,Vector3(1.2,1.4,1.2))
		"regal","waffenschrank","schrank":
			put.call(Vector3(0,1.1,-1.15),Vector3(2.6,2.2,0.55),tone("#4a4f53" if kind!="regal" else "#5c5346",0.0))
			for i in 4:
				put.call(Vector3(0,0.35+0.5*i,-0.86),Vector3(2.4,0.04,0.12),dark)
				for k in 5:
					var b := bits>>(i+k)
					if kind=="waffenschrank":
						put.call(Vector3(-1.0+k*0.5,0.55+0.5*i,-0.86),Vector3(0.40,0.09,0.07),tone("#17191b",0.0))
					elif b%4!=0:
						put.call(Vector3(-1.0+k*0.48,0.50+0.5*i,-0.84),Vector3(0.16+0.06*(b%3),0.26,0.10),tone(["#8a3a30","#c0b8a0","#3a5a7a","#7a7f84"][b%4],0.0))
			solid(m+turn*Vector3(0,1.1,-1.15),(side.abs()*2.6+back.abs()*0.6)+Vector3.UP*2.2)
		"bett":
			put.call(Vector3(0,0.48,-0.6),Vector3(0.95,0.14,2.0),white)
			put.call(Vector3(0,0.60,-1.3),Vector3(0.7,0.12,0.4),tone("#dfe2e0",0.0))
			for s: float in [-1.0,1.0]:
				put.call(Vector3(s*0.44,0.24,-0.6),Vector3(0.05,0.48,1.9),steel)
			if bits%3==0:
				put.call(Vector3(0.05,0.56,-0.4),Vector3(0.6,0.02,0.8),tone("#4a0806",0.0))
			solid(m+turn*Vector3(0,0.35,-0.6),(side.abs()*0.95+back.abs()*2.0)+Vector3.UP*0.7)
		"labortisch":
			box(m+Vector3.UP*0.46,Vector3(W,0.92,1.1),tone("#767d80",0.0))
			box(m+Vector3.UP*0.94,Vector3(W,0.05,1.2),tone("#b8bdbd",0.0))
			for i in 4:
				var b := bits>>i
				box(m+Vector3(-1.1+i*0.7,1.08,0.3*(b%3-1)),Vector3(0.10,0.24,0.10),tone(["#2a8a5a","#8a2a2a","#3a6a9a","#a0a0a0"][b%4],1.0 if b%3==0 else 0.0))
			solid(m+Vector3.UP*0.5,Vector3(W,1.0,1.2))
		"automat":
			put.call(Vector3(0,1.0,-1.1),Vector3(1.1,2.0,0.8),tone("#7a1f1c" if bits%2 else "#1f3f6a",0.0))
			put.call(Vector3(-0.12,1.25,-0.69),Vector3(0.7,1.1,0.02),tone("#c8d8e0",1.0 if bits%3 else 0.0))
			solid(m+turn*Vector3(0,1.0,-1.1),(side.abs()*1.1+back.abs()*0.8)+Vector3.UP*2.0)
		"rohr":
			for i in 3:
				put.call(Vector3(-0.8+i*0.8,high*0.5,-1.2),Vector3(0.3,high,0.3),tone(["#7a4a34","#5e6468","#8a7a3a"][i],0.0))
			put.call(Vector3(0.4,1.2,-0.95),Vector3(0.5,0.5,0.08),tone("#a02018",0.0))
			solid(m+turn*Vector3(0,1.5,-1.2),(side.abs()*2.0+back.abs()*0.4)+Vector3.UP*3.0)
		"generator":
			box(m+Vector3.UP*0.8,Vector3(2.4,1.6,1.4),tone("#4a5a3c",0.0))
			box(m+Vector3(0.4,1.75,0),Vector3(0.9,0.3,0.9),dark)
			for i in 6:
				box(m+Vector3(-1.0+i*0.3,0.8,0.71),Vector3(0.06,1.1,0.03),dark)
			solid(m+Vector3.UP*0.9,Vector3(2.4,1.8,1.4))
		"hebel":
			put.call(Vector3(0,1.35,-1.42),Vector3(0.7,1.1,0.24),tone("#c0a020",0.0))
			put.call(Vector3(0,1.35,-1.29),Vector3(0.5,0.85,0.04),dark)
			put.call(Vector3(0,1.55,-1.18),Vector3(0.09,0.5,0.09),tone("#d02a1c",0.0))
		"aufzug":
			for x in [-1.0,1.0]:
				for z in [-1.0,1.0]:
					box(m+Vector3(x*1.35,1.5,z*1.35),Vector3(0.2,3.0,0.2),dark)
			box(m+Vector3.UP*3.0,Vector3(2.9,0.2,2.9),dark)
			box(m+Vector3.UP*2.88,Vector3(1.4,0.04,1.4),tone("#f0f4ff",1.0))
			box(m+Vector3.UP*0.03,Vector3(2.7,0.06,2.7),tone("#7a8084",0.75))
			lamps.append([m+Vector3.UP*2.4,Color("#e8f0ff"),1])
		"rechner":
			box(m+Vector3.UP*0.42,Vector3(1.9,0.84,0.95),tone("#4a4c4e",0.0))
			box(m+Vector3(0,1.12,-0.08),Vector3(0.78,0.58,0.62),tone("#8c8468",0.0))
			box(m+Vector3(0,1.14,0.235),Vector3(0.60,0.42,0.02),tone("#06140a",0.0))
			for i in 5:
				box(m+Vector3(-0.12+0.03*((bits>>i)%4),1.28-i*0.066,0.25),Vector3(0.30-0.05*((bits>>i)%3),0.022,0.01),tone("#58ff7a",1.0))
			box(m+Vector3(0,0.88,0.34),Vector3(0.66,0.05,0.24),tone("#6e684f",0.0))
			for x in [-1.0,1.0]:
				box(m+Vector3(x*1.18,1.2,-0.3),Vector3(0.42,2.4,0.7),dark)
				for i in 9:
					box(m+Vector3(x*1.18+(-0.1 if (bits>>i)%2 else 0.08),0.4+i*0.2,0.06),Vector3(0.05,0.03,0.02),tone(["#ff4020","#58ff7a"][(bits>>(i+2))%2],1.0))
				for i in 4:
					box(m+Vector3(x*(0.55+0.12*i),0.05,0.75+0.1*i),Vector3(0.05,0.05,1.0),tone("#141516",0.0),Basis(Vector3.UP,x*(0.3+0.2*i)))
			solid(m+Vector3(0,0.9,-0.1),Vector3(2.8,1.8,1.0))
			lamps.append([m+Vector3(0,1.6,1.1),Color("#58ff7a"),7])
		"uhrwerk":
			var brass := tone("#8c6a34",0.0)
			var iron := tone("#4a4038",0.0)
			for x in [-1.0,1.0]:
				# Zwei Kabinen: links hinein, rechts heraus
				box(m+Vector3(x*1.9,1.25,-0.35),Vector3(1.1,2.5,1.1),iron)
				box(m+Vector3(x*1.9,1.10,0.22),Vector3(0.74,1.7,0.04),tone("#0c0a08",0.0))
				box(m+Vector3(x*1.9,2.12,0.24),Vector3(0.7,0.16,0.03),tone("#ffb040" if x<0 else "#58ff7a",1.0))
				solid(m+Vector3(x*1.9,1.25,-0.35),Vector3(1.1,2.5,1.1))
			box(m+Vector3(0,1.6,-0.5),Vector3(2.8,3.2,0.7),iron)
			solid(m+Vector3(0,1.6,-0.5),Vector3(2.8,3.2,0.7))
			for i in 9:
				var r := 0.24+0.10*((bits>>i)%5)
				var hub := m+Vector3(-1.05+(i%5)*0.52,0.75+(i/5)*1.15+0.2*((bits>>(i+3))%3),-0.10+0.03*(i%3))
				for k in 8:
					box(hub,Vector3(r*2.0,0.07,0.06),brass if i%2 else tone("#6e5a40",0.0),Basis(Vector3.BACK,PI*k/8.0+i))
				box(hub+Vector3(0,0,0.05),Vector3(0.12,0.12,0.08),iron)
			box(m+Vector3(0,1.25,0.10),Vector3(0.62,0.62,0.10),tone("#b08a48",0.0))
			for k in 5:
				box(m+Vector3(cos(PI-k*PI/4.0)*0.24,1.25+sin(k*PI/4.0)*0.24,0.165),Vector3(0.07,0.07,0.02),tone("#e8d8a0",1.0 if k==2 else 0.0))
			box(m+Vector3(0,1.33,0.18),Vector3(0.05,0.24,0.04),dark)
			lamps.append([m+Vector3(0,2.6,1.3),Color("#ffc070"),1])
		"luke":
			box(m+Vector3.UP*0.02,Vector3(1.9,0.04,2.3),tone("#030303",0.0))
			for x in [-1.0,1.0]:
				box(m+Vector3(x*1.0,0.5,0),Vector3(0.08,1.0,2.4),steel)
				solid(m+Vector3(x*1.0,0.5,0),Vector3(0.1,1.0,2.4))
			box(m+Vector3(0,0.5,-1.2),Vector3(2.1,1.0,0.08),steel)
			solid(m+Vector3(0,0.5,-1.2),Vector3(2.1,1.0,0.1))
			for i in 4:
				box(m+Vector3(0,0.05,0.95-i*0.3),Vector3(1.8,0.03,0.26),tone(Color("#5a5650").darkened(0.22*i),0.0))
		"gully":
			box(m+Vector3.UP*0.03,Vector3(1.5,0.06,1.5),tone("#3a3d3f",0.75))
			box(m+Vector3.UP*0.065,Vector3(1.05,0.02,1.05),tone("#050607",0.0))
			for x in [-1.0,1.0]:
				box(m+Vector3(x*0.28,0.6,-0.5),Vector3(0.06,1.2,0.06),steel)
			for i in 4:
				box(m+Vector3(0,0.2+i*0.3,-0.5),Vector3(0.56,0.05,0.05),steel)
		"ofen":
			box(m+Vector3.UP*1.4,Vector3(2.4,2.8,2.2),tone("#4a3a32",0.5))
			box(m+Vector3(0,1.1,1.11),Vector3(1.2,1.1,0.05),tone("#ff6a1a",1.0))
			for i in 5:
				box(m+Vector3(-0.5+i*0.25,1.1,1.16),Vector3(0.05,1.1,0.04),dark)
			lamps.append([m+Vector3(0,1.2,1.9),Color("#ff7a2a"),7])
			solid(m+Vector3.UP*1.4,Vector3(2.4,2.8,2.2))
		"thron":
			box(m+Vector3.UP*0.45,Vector3(2.6,0.9,1.0),tone("#3a2418",0.0))
			box(m+Vector3(0,1.3,-1.0),Vector3(1.1,1.8,0.3),tone("#5a1418",0.0))
			box(m+Vector3(0,3.0,-1.3),Vector3(2.0,1.2,0.06),tone("#1a0a0c",0.0))
			for i in 13:
				box(m+Vector3(-0.84+i*0.14,2.9+0.12*sin(i*0.5),-1.26),Vector3(0.06,0.06,0.02),tone("#d8b050",1.0))
			solid(m+Vector3.UP*0.5,Vector3(2.6,1.0,1.0))
		"gleis_x","gleis_z":
			var long := Vector3(1,0,0) if kind=="gleis_x" else Vector3(0,0,1)
			var thin := Vector3(long.z,0,long.x)
			for s: float in [-1.0,1.0]:
				box(m+thin*s*0.7+Vector3.UP*0.12,long*W+thin*0.09+Vector3.UP*0.16,steel)
			for i in 3:
				box(m+long*(i-1)*1.1+Vector3.UP*0.04,long*0.3+thin*2.2+Vector3.UP*0.08,wood)
			solid(m+Vector3.UP*0.1,long*W+thin*1.6+Vector3.UP*0.2)
		"rakete":
			for i in 12:
				var a := TAU*i/12.0
				box(m+Vector3(cos(a)*1.0,4.2,sin(a)*1.0),Vector3(0.56,7.4,0.16),tone("#a8adaa" if i%3 else "#8a1a14",0.0),Basis(Vector3.UP,PI*0.5-a))
				box(m+Vector3(cos(a)*0.55,8.6,sin(a)*0.55),Vector3(0.46,1.8,0.12),tone("#6a1410",0.0),Basis(Vector3.UP,PI*0.5-a)*Basis(Vector3.RIGHT,-0.52))
			for i in 4:
				var a := TAU*i/4.0+0.4
				box(m+Vector3(cos(a)*1.5,1.2,sin(a)*1.5),Vector3(1.1,1.8,0.10),dark,Basis(Vector3.UP,-a))
			lamps.append([m+Vector3(0,1.0,2.4),Color("#ff3018"),3])
			solid(m+Vector3.UP*4.5,Vector3(2.4,9.0,2.4))
		"blitzstand":
			# Ständer mit Glasrand, auf dem der Blitzwerfer liegt
			box(m+Vector3.UP*0.40,Vector3(1.5,0.80,0.8),tone("#2a3036",0.0))
			box(m+Vector3.UP*0.83,Vector3(1.6,0.06,0.9),tone("#8a9298",0.0))
			for s: float in [-1.0,1.0]:
				box(m+Vector3(s*0.70,0.42,0),Vector3(0.10,0.70,0.86),tone("#d8a81c",0.0))
				box(m+Vector3(s*0.78,1.30,-0.38),Vector3(0.08,1.0,0.08),tone("#b8703c",0.0))
			box(m+Vector3(0,1.80,-0.38),Vector3(1.64,0.08,0.08),tone("#b8703c",0.0))
			lamps.append([m+Vector3(0,1.9,0.1),Color("#5aa8ff"),3])
			solid(m+Vector3.UP*0.43,Vector3(1.6,0.86,0.9))
		"container":
			var tint: String = ["#5a3a2a","#2f4a5a","#4a5a34","#6a6a5a"][bits%4]
			box(m+Vector3.UP*1.25,Vector3(W,2.5,2.4),tone(tint,0.0))
			for i in 9:
				for s: float in [-1.0,1.0]:
					box(m+Vector3(-1.4+i*0.35,1.25,s*1.21),Vector3(0.10,2.3,0.05),tone(Color(tint).darkened(0.25),0.0))
			solid(m+Vector3.UP*1.25,Vector3(W,2.5,2.4))
		"mauer":
			box(m+Vector3.UP*0.55,Vector3(W-0.4,1.1,0.6),tone("#777a78",0.5))
			solid(m+Vector3.UP*0.55,Vector3(W-0.4,1.1,0.6))
		"lkw":
			box(m+Vector3(0.4,1.5,0),Vector3(2.4,1.9,2.0),tone("#3c4634",0.0))
			box(m+Vector3(-1.2,1.1,0),Vector3(0.9,1.4,1.9),tone("#4a5540",0.0))
			for x in [-1.1,0.2,1.2]:
				for z in [-1.0,1.0]:
					box(m+Vector3(x,0.4,z*0.95),Vector3(0.7,0.7,0.25),dark)
			solid(m+Vector3(0,1.2,0),Vector3(3.1,2.4,2.0))
		"turm":
			box(m+Vector3.UP*4.5,Vector3(2.6,9.0,2.6),tone("#5a6064",0.5))
			box(m+Vector3.UP*9.4,Vector3(3.8,0.3,3.8),dark)
			box(m+Vector3.UP*11.2,Vector3(3.8,0.3,3.8),dark)
			for x in [-1.0,1.0]:
				for z in [-1.0,1.0]:
					box(m+Vector3(x*1.7,10.3,z*1.7),Vector3(0.2,1.8,0.2),dark)
			box(m+Vector3.UP*10.0,Vector3(1.0,0.6,1.0),tone("#e8f2ff",1.0))
			solid(m+Vector3.UP*5.6,Vector3(2.8,11.2,2.8))
		"ausgang":
			for z in [-1.0,1.0]:
				box(m+Vector3(0,2.2,z*1.45),Vector3(1.2,4.4,0.3),tone("#6b7074",0.5))
			box(m+Vector3.UP*4.3,Vector3(1.2,0.5,W),tone("#6b7074",0.5))
			box(m+Vector3(-0.62,4.3,0),Vector3(0.04,0.3,2.4),tone("#30ff70",1.0))
			lamps.append([m+Vector3(-1.2,3.4,0),Color("#40ff80"),1])


func _glass(at: Vector3, size: Vector3) -> void:
	var pane := MeshInstance3D.new()
	var form := BoxMesh.new()
	form.size = size
	pane.mesh = form
	pane.material_override = _pane()
	pane.position = at
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.visibility_range_end = 34.0
	root.add_child(pane)


static var _glass_paint: StandardMaterial3D


static func _pane() -> StandardMaterial3D:
	if not _glass_paint:
		_glass_paint = StandardMaterial3D.new()
		_glass_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_paint.albedo_color = Color(0.55,0.70,0.72,0.16)
		_glass_paint.roughness = 0.1
		_glass_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _glass_paint


# ---------------------------------------------------------------- Schrift

func word(text: String, at: Vector3, out: Vector3, tint: Color, size := 0.0042, far := 22.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = size
	label.outline_size = 0
	label.modulate = tint
	label.shaded = false
	label.position = at
	label.rotation.y = atan2(-out.x,-out.z)
	label.visibility_range_end = far
	root.add_child(label)


func _signs(origin: Vector2i) -> void:
	var here := Rect2i(origin,Vector2i.ONE*CHUNK)
	for door in plan.doors:
		if not here.has_point(door.cell) or door.kind=="zelle":
			continue
		var m := plan.place(door.cell)-root.position
		var out := Vector3(door.way.x,0,door.way.y)
		if int(door.room)>=0 and door.kind!="halt":
			var name_of: String = plan.kinds[door.room].name
			word(name_of.to_upper(),m+out*0.20+Vector3.UP*2.72,-out,Color("#e8e6df"),0.0034)
			word("AUSGANG" if plan.kinds[door.room].kind in Plan.EXITS else "RAUM %03d" % (100+door.room*7),m-out*0.20+Vector3.UP*2.72,out,Color("#9aa09c"),0.0030)
	for chamber in plan.chambers:
		var door: Dictionary = plan.doors[chamber.door]
		if not here.has_point(door.cell):
			continue
		var m := plan.place(door.cell)-root.position
		var out := Vector3(door.way.x,0,door.way.y)
		var side := Vector3(-out.z,0,out.x)
		var at := m-out*0.24+side*1.22+Vector3.UP*1.75
		box(at+out*0.02,side.abs()*0.62+out.abs()*0.03+Vector3.UP*0.78,tone("#e0c41c",0.0))
		box(at+out*0.004+Vector3.DOWN*0.16,side.abs()*0.50+out.abs()*0.03+Vector3.UP*0.34,tone("#14150f",0.0))
		word("OBJEKT %d" % chamber.number,at-out*0.02+Vector3.UP*0.27,out,Color("#14150f"),0.0021,14.0)
		word(str(chamber.get("class","KETER" if chamber.heavy else "EUCLID")),at-out*0.02+Vector3.UP*0.10,out,Color("#7a1208"),0.0026,14.0)
		word("NICHT ÖFFNEN",at-out*0.02+Vector3.DOWN*0.16,out,Color("#e0c41c"),0.0021,14.0)


static func light(color: String, power := 2.0) -> StandardMaterial3D:
	var paint := preload("res://prop_mesh.gd").material(color).duplicate() as StandardMaterial3D
	paint.emission_enabled = true
	paint.emission = Color(color)
	paint.emission_energy_multiplier = power
	return paint


## Ein Stück Einrichtung für sich allein (Enzyklopädie)
static func exhibit(parent: Node3D, kind: String) -> Node3D:
	var kit: RefCounted = load("res://facility/build.gd").new()
	kit.root = StaticBody3D.new()
	kit.plan = Plan.new()
	kit.plan._start(1,Vector2i(3,3))
	kit._prop(kind,Vector2i.ZERO,Vector3.ZERO,0x5b3a7,4.0)
	kit.root.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = kit._v
	arrays[Mesh.ARRAY_NORMAL] = kit._n
	arrays[Mesh.ARRAY_COLOR] = kit._c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://facility/wall.gdshader")
	node.material_override = skin
	node.rotation.y = PI
	parent.add_child(node)
	return node
