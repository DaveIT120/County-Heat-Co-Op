extends StaticBody3D

const WALLS := ["#ead8b6", "#b96e54", "#c5cfbd", "#99b3ae", "#dad0c1"]
const ROOFS := ["#734a3e", "#47515b", "#586754"]
const GLASS := "#507982"
const DARK := "#363d40"
const TRIM := "#e9e3cf"
const SIGNS := {"bank":"COUNTY TRUST", "police":"COUNTY POLICE", "jeweler":"OPAL & ORE",
	"fuel":"MILEPOST FUEL", "cafe":"COPPER CUP", "market":"GREENWAY GROCERIES", "garage":"COUNTY MOTOR WORKS"}
const ACCENTS := {"bank":"#555d4e", "police":"#344d73", "jeweler":"#22645b", "fuel":"#d45739",
	"cafe":"#a44337", "market":"#527549", "garage":"#445e66"}
var pieces: Array[Transform3D] = []
var colors: Array[Color] = []
static var cube: BoxMesh
static var paint: StandardMaterial3D
static var glazing: StandardMaterial3D
var panes: Array[Transform3D] = []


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
		_box(Vector3(mid,0.5,front),Vector3(wing,1.0,0.26),wall,true)
		_box(Vector3(mid,(h+2.6)/2,front),Vector3(wing,h-2.6,0.26),wall,true)
		for end in [-1,1]:
			_box(Vector3(mid+end*wing*0.445,1.8,front),Vector3(wing*0.11,1.6,0.26),wall,true)
		var pane_size := Vector3(wing*0.78,1.6,0.08)
		var pane_pos := Vector3(mid,1.8,front)
		_solid(Transform3D(Basis.IDENTITY,pane_pos),pane_size)
		panes.append(Transform3D(Basis.IDENTITY.scaled(pane_size),pane_pos))
		_box(pane_pos,Vector3(0.09,1.6,0.15),TRIM)
		_box(Vector3(side*(w/2+0.14),1.9,0),Vector3(0.1,1.4,d*0.45),GLASS)
	_box(Vector3(0,(h+2.7)/2,front),Vector3(2.4,h-2.7,0.26),wall,true)
	if garage_side != 0:
		_home_garage(w,front,apron,wall,accent)
	var multilevel := urban or kind == "villa"
	if not multilevel:
		_box(Vector3(0,h+0.12,0),Vector3(w+0.6,0.24,d+0.7),accent,true)
	if multilevel:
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
		_street_sign(kind,w,front,h,accent)
	_batch()
	if not panes.is_empty():
		if glazing == null:
			glazing = StandardMaterial3D.new()
			glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glazing.albedo_color = Color(0.52,0.70,0.75,0.19)
			glazing.roughness = 0.18
		var glass := MultiMesh.new()
		glass.transform_format = MultiMesh.TRANSFORM_3D
		glass.mesh = cube
		glass.instance_count = panes.size()
		for i in panes.size():
			glass.set_instance_transform(i,panes[i])
		var windows := MultiMeshInstance3D.new()
		windows.multimesh = glass
		windows.material_override = glazing
		windows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(windows)
		panes.clear()
	var ground_room = self
	var room_width := w
	if multilevel:
		ground_room = _room_shell(-STAIR_WIDTH/2,0)
		room_width -= STAIR_WIDTH
	preload("res://city_interior.gd").new().furnish(ground_room,kind,room_width,d,h,variation)
	ground_room._batch(85.0)


const STAIR_WIDTH := 2.15
const RUN := 7.0
const STOREY := 3.35
var storeys := 0
var garage_side := 0
var tower_levels := 0
var base_height := 0.0
var room_size := Vector2.ZERO
var interior_seed := 0
var loaded_rooms := {}


func _home_garage(w: float,front: float,apron: float,wall: String,roof: String) -> void:
	var x := garage_side*(w/2+2.55)
	var depth := 6.6
	var middle := front-depth/2
	_box(Vector3(x,0.05,middle+apron/2),Vector3(5.1,0.1,depth+apron),"#a39c8b",true)
	_box(Vector3(x,1.48,front-depth),Vector3(5.1,2.96,0.2),wall,true)
	_box(Vector3(x+garage_side*2.44,1.48,middle),Vector3(0.22,2.96,depth),wall,true)
	_box(Vector3(x,3.05,middle),Vector3(5.18,0.22,depth+0.25),roof,true)
	_box(Vector3(x,2.77,front),Vector3(5.1,0.40,0.25),wall,true)
	# Retracted roll-up door leaves the full parking bay accessible.
	for slat in 6:
		_box(Vector3(x,2.73,front-0.25-slat*0.19),Vector3(4.65,0.1,0.16),"#85918f")


# Blade signs face traffic in both directions along the street.
func _street_sign(kind: String, w: float, front: float, h: float, accent: String) -> void:
	var titles := {"police":"POLICE","bank":"BANK","jeweler":"JEWELRY","fuel":"GAS","cafe":"CAFE","market":"GROCERY","garage":"SERVICE"}
	var at := Vector3(w*0.36,h+0.9,front+0.8)
	_box(at-Vector3.UP*0.95,Vector3(0.16,2.4,0.16),DARK)
	_box(at,Vector3(0.28,1.35,3.8),accent)
	for side in [-1,1]:
		var label := Label3D.new()
		label.text = titles[kind]
		label.font_size = 60
		label.pixel_size = 0.012
		label.position = at+Vector3.RIGHT*side*0.16
		label.rotation.y = side*PI/2
		label.visibility_range_end = 200
		add_child(label)
	if kind == "police":
		for side in [-1,1]:
			_box(Vector3(side*w*0.36,h*0.5,front+0.22),Vector3(0.55,h,0.36),accent)
		_box(Vector3(0,h+0.85,front),Vector3(6,1.7,0.6),accent)
		_police_badge(Vector3(-w*0.23,h+3.45,front-0.6))

	elif kind == "bank":
		for tier in 5:
			_box(Vector3(0,h+0.35+tier*0.31,front),Vector3(w*(1.0-tier*0.19),0.34,2.2),TRIM)
		for side in [-1,1]:
			_box(Vector3(side*w*0.22,1.56,front+2.6),Vector3(0.66,3.12,0.66),TRIM,true)


func _police_badge(at: Vector3) -> void:
	_box(at-Vector3.UP*1.9,Vector3(0.35,3.8,0.4),DARK)
	var shield := CSGPolygon3D.new()
	shield.name = "PoliceBadge"
	shield.position = at
	shield.rotation.y = PI*0.28
	shield.polygon = PackedVector2Array([Vector2(-2.2,1.65),Vector2(-1,1.55),Vector2(0,2.1),
		Vector2(1,1.55),Vector2(2.2,1.65),Vector2(2.0,-0.45),Vector2(1.25,-1.45),Vector2(0,-2.25),
		Vector2(-1.25,-1.45),Vector2(-2.0,-0.45)])
	shield.depth = 0.28
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#e6bc62")
	shield.material = gold
	add_child(shield)
	for side in [-1,1]:
		var face := Node3D.new()
		var inset := CSGPolygon3D.new()
		inset.polygon = shield.polygon
		inset.scale = Vector3(0.9,0.9,1)
		inset.depth = 0.025
		var navy := StandardMaterial3D.new()
		navy.albedo_color = Color("#173555")
		inset.material = navy
		face.rotation.y = 0 if side == 1 else PI
		face.position.z = 0.04 if side == 1 else -shield.depth-0.04
		shield.add_child(face)
		face.add_child(inset)
		var lettering := Label3D.new()
		lettering.text = "★\nPOLICE"
		lettering.font_size = 92
		lettering.pixel_size = 0.0105
		lettering.modulate = gold.albedo_color
		lettering.position = Vector3(0,0.24,0.025)
		face.add_child(lettering)


func _room_shell(x: float, y: float):
	var room = get_script().new()
	room.position = Vector3(x,y,0)
	add_child(room)
	return room


func _upper_storeys(kind: String, w: float, d: float, base: float, variation: int, wall: String, accent: String) -> void:
	storeys = 1 + variation % 2
	if kind == "apartment":
		storeys = maxi(tower_levels,3 + variation % 4)
	elif kind == "office":
		storeys = 6 + variation % 9
		storeys = maxi(storeys,tower_levels)
		wall = ["#6d7f85","#515e68","#958e80"][variation % 3]
	elif kind == "villa":
		storeys = 1
	base_height = base
	room_size = Vector2(w,d)
	interior_seed = variation
	var lane := (w-STAIR_WIDTH)/2
	for level in storeys:
		var y := base + level*STOREY
		var lower := 0.08 if level == 0 else y-STOREY
		_stairs(lane,lower,y)
		# Two landings and an uninterrupted return aisle flank the stair opening.
		_box(Vector3(-STAIR_WIDTH/2,y-0.09,0),Vector3(w-STAIR_WIDTH,0.18,d),TRIM,true)
		var landing := (d-RUN)/2
		for side in [-1,1]:
			_box(Vector3(lane,y-0.09,side*(RUN+landing)/2),Vector3(STAIR_WIDTH,0.18,landing),TRIM,true)
			_box(Vector3(side*w/2,y+STOREY/2,0),Vector3(0.20,STOREY,d),wall,true)
			_window_wall(w,side*d/2,y,wall)
		_box(Vector3(w/2-STAIR_WIDTH,y+0.48,0),Vector3(0.11,0.96,RUN),accent,true)
	var top := base+storeys*STOREY
	if storeys >= 30:
		_box(Vector3(0,top+0.85,0),Vector3(w*0.78,1.7,d*0.76),wall,true)
		_box(Vector3(0,top+1.85,0),Vector3(w*0.58,0.65,d*0.55),accent,true)
	_box(Vector3(0,top,0),Vector3(w+0.55,0.24,d+0.55),accent,true)
	_box(Vector3(w*0.24,top+0.7,-d*0.2),Vector3(2.4,1.3,1.8),DARK,true)

	# Building-mounted canopy and pavement fixtures make entrances legible from the street.
	_box(Vector3(0,3.15,d/2+0.85),Vector3(4.0,0.20,1.9),accent)
	if variation%4==0:
		_box(Vector3(-w*0.39,2.4,d/2+2.25),Vector3(0.13,4.8,0.13),DARK,true)
		_box(Vector3(-w*0.39,4.85,d/2+2.25),Vector3(0.75,0.22,0.60),"#ffe6b5")


func _window_wall(w: float, z: float, y: float, wall: String) -> void:
	_box(Vector3(0,y+0.47,z),Vector3(w,0.94,0.22),wall,true)
	_box(Vector3(0,y+2.94,z),Vector3(w,0.82,0.22),wall,true)
	var window_size := Vector3(w,1.59,0.09)
	var pose := Transform3D(Basis.IDENTITY, Vector3(0,y+1.735,z))
	_solid(pose,window_size)
	panes.append(Transform3D(Basis.IDENTITY.scaled(window_size),pose.origin))
	for n in 6:
		_box(Vector3((n/5.0-0.5)*w,y+1.735,z),Vector3(0.17,1.59,0.27),DARK)


func _solid(pose: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var owner_id := create_shape_owner(self)
	shape_owner_set_transform(owner_id,pose)
	shape_owner_add_shape(owner_id,shape)


func _stairs(x: float, bottom: float, top: float) -> void:
	var rise := top-bottom
	var steps := ceili(rise/0.18)
	for i in steps:
		var step_top := bottom+(i+1)*rise/steps
		_box(Vector3(x,step_top-0.085,RUN*(0.5-(i+0.5)/steps)),Vector3(STAIR_WIDTH,0.17,RUN/steps+0.015),"#aa9279")
	# A continuous walking surface avoids snagging a capsule on individual risers.
	var slope := Basis(Vector3.RIGHT,atan2(rise,RUN))
	var middle := Vector3(x,(bottom+top)/2,0)
	_solid(Transform3D(slope,middle-slope.y*0.08),Vector3(STAIR_WIDTH,0.16,Vector2(RUN,rise).length()))
	var rail := Vector3(x+STAIR_WIDTH*0.43,(bottom+top)/2+0.87,0)
	pieces.append(Transform3D(slope * Basis.IDENTITY.scaled(Vector3(0.075,0.085,Vector2(RUN,rise).length())),rail))
	colors.append(Color(DARK))
	for i in 5:
		var t := i/4.0
		_box(Vector3(rail.x,lerpf(bottom,top,t)+0.43,RUN*(0.5-t)),Vector3(0.05,0.86,0.05),DARK)


func update_rooms(visitors: PackedVector3Array) -> void:
	var wanted := {}
	for visitor in visitors:
		var p := to_local(visitor)
		if absf(p.x)>room_size.x/2+12 or absf(p.z)>room_size.y/2+12:
			continue
		var nearest := clampi(floori((p.y-base_height)/STOREY),0,storeys-1)
		for index in range(maxi(0,nearest-1),mini(storeys,nearest+2)):
			wanted[index] = true
			if loaded_rooms.has(index):
				continue
			var room = _room_shell(-STAIR_WIDTH/2,base_height+index*STOREY)
			var kind: String = get_meta("kind")
			preload("res://city_interior.gd").new().furnish(room,kind,room_size.x-STAIR_WIDTH,room_size.y,STOREY,interior_seed+37*(index+1))
			room._batch()
			loaded_rooms[index] = room
	for index in loaded_rooms.keys():
		if not wanted.has(index):
			loaded_rooms[index].queue_free()
			loaded_rooms.erase(index)


func _furnish(kind: String, w: float, d: float, front: float, accent: String) -> void:
	# Keep the middle aisle open from curb to counter.
	if kind != "market":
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
		"garage":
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
