extends StaticBody3D

const WALLS := ["#ead8b6", "#b96e54", "#c5cfbd", "#99b3ae", "#dad0c1"]
const ROOFS := ["#734a3e", "#47515b", "#586754"]
const GLASS := "#507982"
const DARK := "#363d40"
const TRIM := "#e9e3cf"
const SIGNS := {"bank":"COUNTY TRUST", "police":"COUNTY POLICE", "jeweler":"OPAL & ORE",
	"fuel":"MILEPOST FUEL", "cafe":"COPPER CUP", "market":"GREENWAY MARKET", "garage":"COUNTY MOTOR WORKS"}
const ACCENTS := {"bank":"#555d4e", "police":"#344d73", "jeweler":"#22645b", "fuel":"#d45739",
	"cafe":"#a44337", "market":"#527549", "garage":"#445e66"}
var pieces: Array[Transform3D] = []
var colors: Array[Color] = []
static var cube: BoxMesh
static var paint: StandardMaterial3D


func _box(p: Vector3, size: Vector3, tint: String, solid := false) -> void:
	pieces.append(Transform3D(Basis.IDENTITY.scaled(size), p))
	colors.append(Color(tint))
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var id := create_shape_owner(self)
		shape_owner_set_transform(id, Transform3D(Basis.IDENTITY, p))
		shape_owner_add_shape(id, shape)


func build(kind: String, footprint: Vector2, variation: int, apron: float) -> void:
	set_meta("kind",kind)
	var w := footprint.x
	var d := footprint.y
	var front := d * 0.5
	var urban := kind in ["office","apartment","terrace"]
	var home := kind in ["house","villa"] or urban
	var h := 3.5 if kind == "house" else 4.8
	var wall: String = WALLS[variation % WALLS.size()] if home else "#dfd4bd"
	var accent: String = ROOFS[variation % ROOFS.size()] if home else ACCENTS[kind]
	# All buildings share an unobstructed central doorway opening onto a shallow apron.
	_box(Vector3(0,0.015,apron/2), Vector3(w+0.8,0.13,d+apron), "#a7a49a", true)
	_box(Vector3(0,h/2,-front), Vector3(w, h, 0.26), wall, true)
	for side in [-1,1]:
		_box(Vector3(side*w/2,h/2,0), Vector3(0.26,h,d), wall,true)
		var wing := w/2 - 1.2
		var mid: float = side * (1.2 + wing/2)
		_box(Vector3(mid,h/2,front),Vector3(wing,h,0.26),wall,true)
		_box(Vector3(mid,1.9,front+0.15),Vector3(wing*0.78,1.55,0.08),DARK)
		_box(Vector3(mid,1.9,front+0.21),Vector3(wing*0.75,1.41,0.06),GLASS)
		_box(Vector3(mid,1.9,front+0.26),Vector3(0.10,1.45,0.06),TRIM)
		_box(Vector3(side*(w/2+0.14),1.9,0),Vector3(0.1,1.4,d*0.45),GLASS)
	_box(Vector3(0,(h+2.7)/2,front),Vector3(2.4,h-2.7,0.26),wall,true)
	_box(Vector3(0,h+0.12,0),Vector3(w+0.6,0.24,d+0.7),accent,true)
	if urban:
		_upper_storeys(kind,w,d,h,variation,wall,accent)
	elif kind == "house":
		var roof := CSGPolygon3D.new()
		roof.polygon = PackedVector2Array([Vector2(-w/2-0.6,0),Vector2(w/2+0.6,0),Vector2(0,2.4)])
		roof.depth = d+1.0
		roof.position = Vector3(0,h+0.23,front+0.5)
		var roof_material := StandardMaterial3D.new()
		roof_material.albedo_color = Color(accent)
		roof.material = roof_material
		add_child(roof)
		_box(Vector3(w*0.23,h+1.6,-d*0.2),Vector3(0.8,2.9,0.85),"#936957")
	elif kind == "villa":
		_box(Vector3(-2,h+1.55,-1),Vector3(w*0.60,3.0,d*0.65),TRIM,true)
		_box(Vector3(-2,h+1.75,-1+d*0.33),Vector3(w*0.44,1.4,0.12),GLASS)
		_box(Vector3(-2,h+3.1,-1),Vector3(w*0.64,0.25,d*0.7),DARK)
	else:
		_box(Vector3(0,h-0.55,front+0.24),Vector3(w-0.3,1.0,0.38),accent)
		var sign_label := Label3D.new()
		sign_label.text = SIGNS[kind]
		sign_label.font_size = 60
		sign_label.pixel_size = 0.012
		sign_label.outline_size = 2
		sign_label.position = Vector3(0,h-0.55,front+0.45)
		sign_label.visibility_range_end = 210
		add_child(sign_label)
		_furnish(kind,w,d,front,accent)
	_batch()
	preload("res://city_interior.gd").new().furnish(self,kind,w,d,h,variation)
	_batch(85.0)


func _upper_storeys(kind: String, w: float, d: float, base: float, variation: int, wall: String, accent: String) -> void:
	var levels := 1 + variation % 2
	if kind == "apartment":
		levels = 3 + variation % 4
	elif kind == "office":
		levels = 6 + variation % 9
		wall = ["#6d7f85","#515e68","#958e80"][variation % 3]
	var height := levels * 3.1
	_box(Vector3(0,base+height/2+0.25,0),Vector3(w,height,d),wall,true)
	for floor_index in levels:
		var y := base + floor_index*3.1 + 1.8
		for side in [-1,1]:
			if kind == "office":
				_box(Vector3(0,y,side*(d/2+0.05)),Vector3(w-0.8,1.95,0.12),GLASS)
				_box(Vector3(side*(w/2+0.05),y,0),Vector3(0.12,1.95,d-0.8),GLASS)
			else:
				for bay in 4:
					var x := w*((bay+0.5)/4.0-0.5)
					var glass := "#afaa87" if (variation+bay+floor_index)%7==0 else GLASS
					_box(Vector3(x,y,side*(d/2+0.05)),Vector3(w*0.15,1.6,0.14),glass)
				_box(Vector3(side*(w/2+0.05),y,0),Vector3(0.13,1.5,d*0.55),GLASS)
		if kind == "apartment" and floor_index%2==0:
			_box(Vector3(-w*0.24,y-0.84,d/2+0.55),Vector3(w*0.42,0.24,1.15),TRIM)
	var top := base+height+0.32
	_box(Vector3(0,top,0),Vector3(w+0.55,0.30,d+0.55),accent)
	if kind == "office":
		for bay in 5:
			var x := w*(bay/4.0-0.5)
			_box(Vector3(x,base+height/2,d/2+0.15),Vector3(0.23,height,0.22),TRIM)
		_box(Vector3(0,top+1.55,-d*0.13),Vector3(w*0.64,3.1,d*0.48),wall,true)
	else:
		_box(Vector3(w*0.28,top+0.6,-d*0.2),Vector3(2.4,1.2,1.8),DARK)
	# Building-mounted canopy and pavement fixtures make entrances legible from the street.
	_box(Vector3(0,3.15,d/2+0.85),Vector3(4.0,0.20,1.9),accent)
	if variation%4==0:
		_box(Vector3(-w*0.39,2.4,d/2+2.25),Vector3(0.13,4.8,0.13),DARK,true)
		_box(Vector3(-w*0.39,4.85,d/2+2.25),Vector3(0.75,0.22,0.60),"#ffe6b5")


func _furnish(kind: String, w: float, d: float, front: float, accent: String) -> void:
	# Keep the middle aisle open from curb to counter.
	_box(Vector3(-w*0.22,0.58,-d*0.23),Vector3(w*0.34,1.16,1.05),accent,true)
	match kind:
		"bank", "police":
			_box(Vector3(0,3.28,front+1.5),Vector3(w+0.6,0.34,3.4),TRIM,true)
			for side in [-1,1]:
				_box(Vector3(side*(w/2-0.9),1.58,front+2.65),Vector3(0.55,3.16,0.55),TRIM,true)
			if kind == "bank":
				_box(Vector3(w*0.24,1.5,-front+0.3),Vector3(3.2,3.0,0.4),DARK,true)
			else:
				add_to_group("police_stations")
				_box(Vector3(w*0.3,6.1,-2),Vector3(0.15,3.3,0.15),DARK)
		"jeweler":
			for side in [-1,1]:
				_box(Vector3(side*3.6,0.45,0),Vector3(2.7,0.9,1.2),DARK,true)
				_box(Vector3(side*3.6,1.1,0),Vector3(2.5,0.4,1.05),"#9ed0c8",true)
		"cafe":
			for stripe in 12:
				_box(Vector3((stripe-5.5)*w/12,3.12,front+0.94),Vector3(w/12,0.21,2.0),accent if stripe%2==0 else TRIM)
			for side in [-1,1]:
				_box(Vector3(side*4,0.45,front+2.0),Vector3(0.24,0.9,0.24),DARK,true)
				_box(Vector3(side*4,0.94,front+2.0),Vector3(1.5,0.1,1.1),"#b68458",true)
		"fuel":
			_box(Vector3(0,4.0,front+7),Vector3(w+2,0.55,8),accent,true)
			for side in [-1,1]:
				_box(Vector3(side*4,2,front+7),Vector3(0.35,4,0.35),DARK,true)
				_box(Vector3(side*4,1.0,front+6.2),Vector3(1.3,2,0.8),TRIM,true)
				_box(Vector3(side*4,1.35,front+6.65),Vector3(0.90,0.45,0.12),DARK)
		"garage", "market":
			for n in 3:
				_box(Vector3(w*0.27,0.8,n*2.0-2),Vector3(w*0.22,1.6,0.8),accent,true)


func _batch(draw_distance := 0.0) -> void:
	if cube == null:
		cube = BoxMesh.new()
		paint = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		cube.material = paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = cube
	batch.instance_count = pieces.size()
	for i in pieces.size():
		batch.set_instance_transform(i,pieces[i])
		batch.set_instance_color(i,colors[i])
	var exterior := MultiMeshInstance3D.new()
	exterior.multimesh = batch
	exterior.visibility_range_end = draw_distance
	add_child(exterior)
	pieces.clear()
	colors.clear()
