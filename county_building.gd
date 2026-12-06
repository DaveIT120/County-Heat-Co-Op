extends StaticBody3D

const WALLS := ["#ead8b6", "#b96e54", "#c5cfbd", "#99b3ae", "#dad0c1"]
const ROOFS := ["#734a3e", "#47515b", "#586754"]
const GLASS := "#507982"
const DARK := "#363d40"
const TRIM := "#e9e3cf"
const PARKING_LEVEL := -4.65
const RAMP_WIDTH := 4.65
const Property := preload("res://property_profile.gd")
const Fixture := preload("res://city_fixture.gd")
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
var profile: Dictionary
var front_door: Fixture
var rear_door: Fixture
var balcony_doors: Dictionary = {}
var footprint: Vector2
var layout_epoch := 0
var ground_room: StaticBody3D
var ground_room_pinned := false
var ground_height := 0.0
var parked_car: Node3D
var garage_bay: Marker3D
var garage_proxy: MeshInstance3D
var parking_ramp := Rect2()
var basement_side := 0
var _refit_pending := false
var _refit_revision := 0


func _box(p: Vector3, size: Vector3, tint: String, solid := false) -> void:
	pieces.append(Transform3D(Basis.IDENTITY.scaled(size), p))
	colors.append(Color(tint))
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var id := create_shape_owner(self)
		shape_owner_set_transform(id, Transform3D(Basis.IDENTITY, p))
		shape_owner_add_shape(id, shape)


func build(kind: String, dimensions: Vector2, variation: int, apron: float) -> void:
	set_meta("kind",kind)
	profile = Property.make(absi(String(name).hash()) + variation, kind)
	footprint = dimensions
	interior_seed = variation
	var w := footprint.x
	var d := footprint.y
	var front := d * 0.5
	var urban := kind in ["office","apartment","terrace","hotel"]
	var home := kind in ["house","villa"] or urban
	var h := 3.5 if kind == "house" else 4.8
	if basement_side != 0:
		var bottom := -front+4.8
		var center_x := float(basement_side)*(w/2+RAMP_WIDTH/2+0.38)
		parking_ramp = Rect2(center_x-RAMP_WIDTH/2,bottom,RAMP_WIDTH,front+2.6-bottom)
	var wall: String = WALLS[variation % WALLS.size()] if home else "#dfd4bd"
	var accent: String = ROOFS[variation % ROOFS.size()] if home else ACCENTS[kind]
	front_door = add_door(self, Vector3(0,0.07,front), 0.0, 2.37, 2.55)
	# All buildings share an unobstructed central doorway opening onto a shallow apron.
	_box(Vector3(0,0.015,apron/2),Vector3(w+0.72,0.13,d+apron),"#a7a49a",true)
	var rear_x := w*0.35 if kind in ["house","villa","terrace"] else 0.0
	var rear_width := 1.65
	rear_door = add_door(self,Vector3(rear_x,0.07,-front),0.0,rear_width,2.4)
	for span in [Vector2(-w/2,rear_x-rear_width/2),Vector2(rear_x+rear_width/2,w/2)]:
		_box(Vector3((span.x+span.y)*0.5,h/2,-front),Vector3(span.y-span.x,h,0.26),wall,true)
	_box(Vector3(rear_x,(h+2.42)/2,-front),Vector3(rear_width,h-2.42,0.26),wall,true)
	for side in [-1,1]:
		if side == garage_side:
			var door_z := front - 3.10
			var back_length := door_z - 0.62 + front
			var front_length := front - door_z - 0.62
			_box(Vector3(side*w/2,h/2,-front+back_length/2), Vector3(0.26,h,back_length),wall,true)
			_box(Vector3(side*w/2,h/2,front-front_length/2), Vector3(0.26,h,front_length),wall,true)
			_box(Vector3(side*w/2,(h+2.25)/2,door_z), Vector3(0.26,h-2.25,1.24),wall,true)
			add_door(self, Vector3(side*w/2,0.08,door_z), PI/2, 1.23, 2.16)
		else:
			var wall_x: float = side*w/2
			var span := d*0.43
			_box(Vector3(wall_x,0.61,0),Vector3(0.26,1.22,d),wall,true)
			_box(Vector3(wall_x,(h+2.52)/2,0),Vector3(0.26,h-2.52,d),wall,true)
			for end in [-1,1]:
				_box(Vector3(wall_x,1.87,end*(d+span)*0.25),Vector3(0.26,1.3,(d-span)/2),wall,true)
			panes.append(Transform3D(Basis(Vector3.UP,PI/2)*Basis.from_scale(Vector3(span,1.3,0.09)),Vector3(wall_x,1.87,0)))
		var wing := w/2 - 1.2
		var mid: float = side * (1.2 + wing/2)
		_box(Vector3(mid,0.5,front),Vector3(wing,1.0,0.26),wall,true)
		_box(Vector3(mid,(h+2.6)/2,front),Vector3(wing,h-2.6,0.26),wall,true)
		for end in [-1,1]:
			_box(Vector3(mid+end*wing*0.445,1.8,front),Vector3(wing*0.11,1.6,0.26),wall,true)
		var pane_size := Vector3(wing*0.78,1.6,0.08)
		var pane_pos := Vector3(mid,1.8,front)
		panes.append(Transform3D(Basis.IDENTITY.scaled(pane_size),pane_pos))
		_box(pane_pos,Vector3(0.09,1.6,0.15),TRIM)
	_box(Vector3(0,(h+2.7)/2,front),Vector3(2.4,h-2.7,0.26),wall,true)
	if garage_side != 0:
		_home_garage(w,front,apron,wall,accent)
	if kind in ["house","villa","terrace"]:
		_garden(w, front, variation)
	var multilevel := urban or kind == "villa"
	if not multilevel:
		_box(Vector3(0,h+0.12,0),Vector3(w+0.6,0.24,d+0.7),accent,true)
	if multilevel:
		_upper_storeys(kind,w,d,h,variation,wall,accent)
		if parking_ramp.has_area():
			_underground_parking(w,d)
		if kind == "hotel":
			var sign_label := Label3D.new()
			sign_label.text = "COUNTY GRAND HOTEL"
			sign_label.font_size = 60
			sign_label.pixel_size = 0.012
			sign_label.position = Vector3(0, 3.55, front+0.29)
			sign_label.visibility_range_end = 210
			add_child(sign_label)
			_neon(sign_label)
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
		_neon(sign_label)
		_furnish(kind,w,d,front,accent)
		_street_sign(kind,w,front,h,accent)
	_batch(440.0 if storeys < 10 else 1040.0)
	if not panes.is_empty():
		if glazing == null:
			glazing = StandardMaterial3D.new()
			glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glazing.albedo_color = Color(0.52,0.70,0.75,0.19)
			glazing.roughness = 0.18
		var windows := preload("res://county_windows.gd").new()
		windows.name = "Windows"
		add_child(windows)
		windows.build(panes,cube,glazing,255.0 if storeys < 10 else 660.0)
		panes.clear()
	ground_height = h


func add_door(parent: Node3D, at: Vector3, yaw: float, width: float, height: float, epoch := 0) -> Fixture:
	var door := Fixture.new()
	door.position = at
	door.rotation.y = yaw
	parent.add_child(door)
	door.build_door(width, height, epoch)
	return door


func _neon(sign_label: Label3D) -> void:
	var glowing := sign_label.duplicate() as Label3D
	glowing.position.z += 0.035
	glowing.modulate = Color("#ffc9fc")
	glowing.no_depth_test = false
	glowing.hide()
	glowing.add_to_group("county_night_light")
	add_child(glowing)
	var light := OmniLight3D.new()
	light.position = sign_label.position + Vector3(0,-0.45,0.52)
	light.light_color = Color("#f0a3ff")
	light.light_energy = 1.1
	light.omni_range = 7.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.visible = false
	light.add_to_group("county_night_light")
	add_child(light)


func layout_seed() -> int:
	var layout := absi(hash([interior_seed, profile.seed, layout_epoch,_refit_revision]))
	return (layout & ~1) | ((int(profile.seed) + layout_epoch + _refit_revision) % 2)


func room_generation() -> int:
	return layout_epoch * 10000 + _refit_revision


func mark_for_refurbishment() -> void:
	_refit_pending = true


func loot_pool() -> String:
	var kind: String = get_meta("kind")
	return Property.loot_list(profile, kind, layout_seed())


func _build_ground_room() -> void:
	var left := -footprint.x/2
	var right := footprint.x/2-(STAIR_WIDTH if storeys>0 else 0.0)
	ground_room = _room_shell((left+right)*0.5, 0)
	ground_room.set_meta("layout_epoch", room_generation())
	ground_room.profile = profile
	preload("res://city_interior.gd").new().furnish(ground_room, get_meta("kind"),
		right-left, footprint.y, ground_height, layout_seed())
	ground_room._batch(85.0)


func ensure_ground_room() -> void:
	if ground_height > 0.0 and not is_instance_valid(ground_room):
		_build_ground_room()


func stream_ground_room(visitors: PackedVector3Array) -> void:
	if ground_height <= 0.0:
		return
	var available := is_instance_valid(ground_room)
	var distance := 72.0 if available else 55.0
	for visitor in visitors:
		if absf(visitor.y-global_position.y) < 14.0 and global_position.distance_squared_to(visitor) < distance*distance:
			ensure_ground_room()
			return
	if available and not ground_room_pinned:
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null


func renew_layout(epoch: int, visitors: PackedVector3Array) -> void:
	if layout_epoch == epoch and not _refit_pending:
		return
	for visitor in visitors:
		var local := to_local(visitor)
		if absf(local.x) < footprint.x/2+1.5 and absf(local.z) < footprint.y/2+1.5 and local.y < ground_height+storeys*STOREY+4:
			return
	layout_epoch = epoch
	if _refit_pending:
		_refit_revision += 1
		_refit_pending = false
		var state = get_tree().get_first_node_in_group("city_loot_state")
		for door in [front_door,rear_door]:
			if is_instance_valid(door):
				door.apply(0)
				if state:
					state.states.erase(door.action)
	var rebuild := is_instance_valid(ground_room)
	if rebuild:
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null
	for room in loaded_rooms.values():
		remove_child(room)
		room.queue_free()
	loaded_rooms.clear()
	if rebuild:
		_build_ground_room()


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
	garage_bay = Marker3D.new()
	garage_bay.name = "SedanBay"
	garage_bay.position = Vector3(x,0.10,front-3.42)
	garage_bay.rotation.y = PI
	add_child(garage_bay)
	garage_proxy = preload("res://sedan_proxy.gd").new()
	garage_proxy.transform = garage_bay.transform
	add_child(garage_proxy)
	garage_proxy.build(int(profile.seed))


func _garden(w: float, front: float, variation: int) -> void:
	_box(Vector3(0,0.05,-front-3.1),Vector3(w-1.0,0.10,6.2),"#829251")
	for side in [-1,1]:
		_box(Vector3(side*(w/2-0.8),0.30,-front-3.10),Vector3(0.55,0.55,5.7),"#567647",true)
		_box(Vector3(side*(w/2-1.25),0.10,-front-3.05),Vector3(0.35,0.08,5.3),"#98664a")
	if variation%3 != 0:
		_pool(Vector3(-0.75,0.10,-front-3.15), Vector2(w*0.48, 4.65))


func _pool(at: Vector3, dims: Vector2) -> void:
	var pool := preload("res://swimming_pool.gd").new()
	pool.position = at
	add_child(pool)
	pool.build(dims)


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
	elif kind in ["office","hotel"]:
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
			var balcony: bool = side == 1 and (kind in ["villa","terrace","apartment"] or kind == "hotel" and level%3 == 0)
			_window_wall(w,side*d/2,y,wall,balcony)
		_box(Vector3(w/2-STAIR_WIDTH,y+0.48,0),Vector3(0.11,0.96,RUN),accent,true)
	var top := base+storeys*STOREY
	if storeys >= 30 and kind != "hotel":
		_box(Vector3(0,top+0.85,0),Vector3(w*0.78,1.7,d*0.76),wall,true)
		_box(Vector3(0,top+1.85,0),Vector3(w*0.58,0.65,d*0.55),accent,true)
	if kind == "hotel":
		_stairs(lane,top-STOREY,top+0.12)
		_box(Vector3(-STAIR_WIDTH/2,top,0),Vector3(w-STAIR_WIDTH,0.24,d),accent,true)
		var landing := (d-RUN)/2
		for side in [-1,1]:
			_box(Vector3(lane,top,side*(RUN+landing)/2),Vector3(STAIR_WIDTH,0.24,landing),accent,true)
			_box(Vector3(side*w/2,top+0.55,0),Vector3(0.18,1.10,d),TRIM,true)
			_box(Vector3(0,top+0.55,side*d/2),Vector3(w,1.10,0.18),TRIM,true)
		_pool(Vector3(-w*0.23,top+0.18,0),Vector2(w*0.34,d*0.47))
		_pool(Vector3(w*0.22,top+0.18,-d*0.25),Vector2(2.5,2.5))
		for i in 4:
			_box(Vector3(w*0.25,top+0.28,1.7+i*1.25),Vector3(2.2,0.22,0.66),TRIM,true)
		_box(Vector3(-w*0.30,top+1.27,-d*0.40),Vector3(3.2,2.25,0.15),"#ac8766",true)
		_box(Vector3(-w*0.30,top+2.35,-d*0.34),Vector3(3.2,0.14,2.7),"#ac8766",true)
		_box(Vector3(-w*0.34,top+0.47,-d*0.39),Vector3(2.05,0.7,0.54),"#bfa788",true)
	else:
		_box(Vector3(0,top,0),Vector3(w+0.55,0.24,d+0.55),accent,true)
		_box(Vector3(w*0.24,top+0.7,-d*0.2),Vector3(2.4,1.3,1.8),DARK,true)

	# Building-mounted canopy and pavement fixtures make entrances legible from the street.
	_box(Vector3(0,3.15,d/2+0.85),Vector3(4.0,0.20,1.9),accent)
	if variation%4==0:
		_box(Vector3(-w*0.39,2.4,d/2+2.25),Vector3(0.13,4.8,0.13),DARK,true)
		_box(Vector3(-w*0.39,4.85,d/2+2.25),Vector3(0.75,0.22,0.60),"#ffe6b5")


func _window_wall(w: float, z: float, y: float, wall: String, balcony := false) -> void:
	var opening := 1.27 if balcony else 0.0
	for side in [-1,1]:
		var width := (w-opening)*0.5
		var x: float = side*(opening+width)*0.5
		_box(Vector3(x,y+0.47,z),Vector3(width,0.94,0.22),wall,true)
		var window_size := Vector3(width,1.59,0.09)
		panes.append(Transform3D(Basis.IDENTITY.scaled(window_size),Vector3(x,y+1.735,z)))
	_box(Vector3(0,y+2.94,z),Vector3(w,0.82,0.22),wall,true)
	for n in 6:
		_box(Vector3((n/5.0-0.5)*w,y+1.735,z),Vector3(0.17,1.59,0.27),DARK)
	if balcony:
		var entry := add_door(self,Vector3(0,y,z),0,1.25,2.24)
		balcony_doors[1+roundi((y-base_height)/STOREY)] = entry
		_box(Vector3(0,y+2.39,z),Vector3(1.27,0.29,0.22),wall,true)
		var length := minf(6.4,w*0.52)
		_box(Vector3(0,y-0.095,z+1.0),Vector3(length,0.19,2.20),TRIM,true)
		_box(Vector3(0,y+0.53,z+2.06),Vector3(length,1.03,0.10),GLASS,true)
		for side in [-1,1]:
			_box(Vector3(side*length/2,y+0.53,z+1.0),Vector3(0.12,1.03,2.10),TRIM,true)


func _slabs(left: float, right: float, back: float, front: float, y: float, thickness: float) -> void:
	if right-left > 0.02 and front-back > 0.02:
		_box(Vector3((left+right)*0.5,y,(back+front)*0.5),Vector3(right-left,thickness,front-back),"#a7a49a",true)


func _underground_parking(w: float, d: float) -> void:
	var slot := parking_ramp
	var center := slot.get_center().x
	var land := get_parent().get_parent()
	land.register_parking_cut(global_transform,slot)
	var left := minf(-w/2,slot.position.x-0.15)
	var right := maxf(w/2,slot.end.x+0.15)
	_box(Vector3((left+right)*0.5,PARKING_LEVEL-0.16,0),Vector3(right-left,0.32,d),"#545b60",true)
	_slabs(-w/2,w/2,-d/2,d/2,-1.30,0.22)
	_slabs(left,right,-d/2,slot.position.y,-1.30,0.22)
	if basement_side > 0:
		_slabs(w/2,slot.position.x,slot.position.y,d/2,-1.30,0.22)
	else:
		_slabs(slot.end.x,-w/2,slot.position.y,d/2,-1.30,0.22)
	var wall_height := -PARKING_LEVEL+0.12
	for edge in [left,right]:
		_box(Vector3(edge,PARKING_LEVEL+wall_height/2,0),Vector3(0.30,wall_height,d+0.28),"#a19e92",true)
	for side in [-1,1]:
		for stall in 5:
			_box(Vector3(side*(w/2-2.7),PARKING_LEVEL+0.026,(stall-2)*3.1),Vector3(4.6,0.025,0.09),"#efe7c3")
	_box(Vector3((left+right)*0.5,PARKING_LEVEL+wall_height/2,-d/2),Vector3(right-left,wall_height,0.30),"#a19e92",true)
	_box(Vector3(0,PARKING_LEVEL+wall_height/2,d/2),Vector3(w,wall_height,0.30),"#a19e92",true)
	# Close the wing below the drive surface, preserving the opening above it.
	var wing_inner := basement_side*w/2
	var wing_outer := right if basement_side>0 else left
	var ramp_at_front := lerpf(PARKING_LEVEL,0.085,(d/2-slot.position.y)/slot.size.y)
	var wing_height := ramp_at_front-PARKING_LEVEL-0.09
	_box(Vector3((wing_inner+wing_outer)/2,PARKING_LEVEL+wing_height/2,d/2),
		Vector3(absf(wing_outer-wing_inner)+0.06,wing_height,0.30),"#a19e92",true)
	var props := preload("res://prop_mesh.gd")
	var asphalt := props.material("#656d70")
	var metal := props.material("#cbad5b")
	var rise := 0.085-PARKING_LEVEL
	var slope := Basis(Vector3.RIGHT,-atan2(rise,slot.size.y))
	var road := props.pivot(self,Vector3(center,(0.085+PARKING_LEVEL)*0.5,slot.get_center().y))
	road.basis = slope
	var run_length := Vector2(slot.size.y,rise).length()
	var size := Vector3(RAMP_WIDTH+0.03,0.24,run_length)
	props.box(road,size,Vector3.DOWN*0.12,asphalt)
	_solid(Transform3D(slope,road.position-slope.y*0.12),size)
	for side in [-1,1]:
		var rail := Vector3(side*(RAMP_WIDTH*0.5-0.02),0.34,0.34)
		size = Vector3(0.14,0.68,run_length-0.7)
		props.box(road,size,rail,metal)
		_solid(Transform3D(slope,road.transform*rail),size)
	for x in [-1,1]:
		var light := OmniLight3D.new()
		light.position = Vector3(x*w*0.27,PARKING_LEVEL+3.05,0)
		light.light_energy = 1.7
		light.omni_range = w*0.60
		light.distance_fade_enabled = true
		light.distance_fade_begin = 33.0
		light.light_color = Color("#e0eef4")
		light.hide()
		light.add_to_group("county_garage_light")
		add_child(light)
	var sign_label := Label3D.new()
	sign_label.text = "P  ↓"
	sign_label.font_size = 63
	sign_label.pixel_size = 0.011
	sign_label.position = Vector3(center,1.43,d/2+2.42)
	add_child(sign_label)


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
			_load_upper_room(index)
	for index in loaded_rooms.keys():
		if not wanted.has(index):
			loaded_rooms[index].queue_free()
			loaded_rooms.erase(index)


func _load_upper_room(index: int) -> Node3D:
	if not loaded_rooms.has(index):
		var room = _room_shell(0,base_height+index*STOREY)
		room.profile = profile
		room.set_meta("layout_epoch",room_generation())
		var kind: String = get_meta("kind")
		var doors: Array[Node3D] = preload("res://city_interior.gd").new().furnish_upper(room,kind,
			-room_size.x/2,_hall_partition(),_stair_lane()-STAIR_WIDTH/2,_room_spans(index+1),STOREY,layout_seed()+37*(index+1))
		room.set_meta("hall_doors",doors)
		room._batch()
		loaded_rooms[index] = room
	return loaded_rooms[index]


func _room_spans(floor_index: int) -> Array[Vector2]:
	var half := room_size.y/2
	var shift := (float(posmod(layout_seed()+37*floor_index,7))-3.0)*0.035
	if room_size.y < 17.0:
		return [Vector2(-half,room_size.y*shift),Vector2(room_size.y*shift,half)]
	var seam := room_size.y*0.21
	var middle := room_size.y*shift
	return [Vector2(-half,middle-seam),Vector2(middle-seam,middle+seam),Vector2(middle+seam,half)]


func _stair_lane() -> float:
	return (footprint.x-STAIR_WIDTH)/2


func _hall_partition() -> float:
	return footprint.x/2-STAIR_WIDTH-2.55


func _floor_passage(steps: Array[Dictionary], from: Vector3, to: Vector3, floor_index: int) -> void:
	if floor_index == 0:
		if absf(from.x-to.x)<0.75:
			return
		var aisle := footprint.y/2-0.8
		_route_step(steps,Vector3(from.x,floor_height(0),aisle))
		_route_step(steps,Vector3(to.x,floor_height(0),aisle))
		return
	var partition := _hall_partition()
	var hall := partition+1.30
	var y := floor_height(floor_index)
	var origin := _room_at(from,floor_index)
	var destination := _room_at(to,floor_index)
	if origin == destination and origin >= 0:
		return
	var spans := _room_spans(floor_index)
	if origin >= 0:
		var door_z := (spans[origin].x+spans[origin].y)/2
		var room := _load_upper_room(floor_index-1)
		var door: Node3D = room.get_meta("hall_doors")[origin]
		_route_step(steps,Vector3(partition-door.doorway_width-0.31,y,door_z),door)
		_route_step(steps,Vector3(hall,y,door_z),door)
	if destination >= 0:
		var door_z := (spans[destination].x+spans[destination].y)/2
		var room := _load_upper_room(floor_index-1)
		var door: Node3D = room.get_meta("hall_doors")[destination]
		_route_step(steps,Vector3(hall,y,door_z),door)
		_route_step(steps,Vector3(partition-0.92,y,door_z),door)


func _room_at(point: Vector3, floor_index: int) -> int:
	if point.x >= _hall_partition():
		return -1
	var spans := _room_spans(floor_index)
	for index in spans.size():
		if point.z <= spans[index].y:
			return index
	return spans.size()-1


func _entry_for(outside: Vector3) -> Fixture:
	var here := to_local(outside)
	return rear_door if here.z < 0.0 else front_door


func _entrance_corner(outside: Vector3, entry: Fixture) -> Vector3:
	var here := to_local(outside)
	var end := signf(entry.position.z)
	if absf(here.x)>footprint.x/2 and here.z*end<footprint.y/2+0.6:
		return Vector3(signf(here.x)*(footprint.x/2+1.15),0.10,_ground_door_anchor(entry,end).z)
	return Vector3.INF


func _ground_door_anchor(entry: Fixture, side: float) -> Vector3:
	var clearance := entry.doorway_width+0.39 if side>0.0 else 1.22
	return entry.position+Vector3.BACK*side*clearance


func floor_height(index: int) -> float:
	return 0.10 if index <= 0 else base_height+(index-1)*STOREY+0.035


func floor_for(at: Vector3) -> int:
	if storeys <= 0:
		return 0
	var y := to_local(at).y
	return clampi(floori((y-base_height+0.38)/STOREY)+1,0,storeys)


func stair_flight_at(at: Vector3) -> int:
	var local := to_local(at)
	if absf(local.x-_stair_lane())>STAIR_WIDTH*0.49 or absf(local.z)>=RUN/2-0.18:
		return -1
	var along := 0.5-local.z/RUN
	for floor_index in range(1,storeys+1):
		var surface := lerpf(floor_height(floor_index-1),floor_height(floor_index),along)
		if absf(local.y-surface)<0.38:
			return floor_index
	return -1


func inside_footprint(at: Vector3, tolerance := 0.35) -> bool:
	var local := to_local(at)
	return absf(local.x) <= footprint.x/2+tolerance and absf(local.z) <= footprint.y/2+tolerance


func balcony_at(at: Vector3) -> Fixture:
	if balcony_doors.is_empty():
		return null
	var local := to_local(at)
	var front := footprint.y*0.5
	if absf(local.x)>minf(6.4,footprint.x*0.52)*0.5 or local.z<front+0.12 or local.z>front+2.17:
		return null
	var entry: Fixture = balcony_doors.get(floor_for(at))
	if entry and local.y>=entry.position.y-0.40 and local.y<=entry.position.y+2.45:
		return entry
	return null


func pursuit_contains(at: Vector3) -> bool:
	return inside_footprint(at,0.12) or balcony_at(at)!=null


func pursuit_route(from: Vector3, to: Vector3) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var start_inside := pursuit_contains(from)
	var end_inside := pursuit_contains(to)
	var start_balcony := balcony_at(from)
	var end_balcony := balcony_at(to)
	if start_balcony and start_balcony==end_balcony:
		steps.append({"p":to,"door":null,"outdoor":false})
		return steps
	var last := floor_for(from) if start_inside else 0
	var target := floor_for(to) if end_inside else 0
	var start_flight := stair_flight_at(from) if start_inside else -1
	var target_flight := stair_flight_at(to) if end_inside else -1
	var source := to_local(from)
	var destination := to_local(to)
	if start_balcony:
		var approach := start_balcony.position+Vector3.BACK*1.63
		if absf(source.x-approach.x)>0.42 and source.z<approach.z-0.18:
			_route_step(steps,Vector3(source.x,approach.y,approach.z),start_balcony)
		_route_step(steps,approach,start_balcony)
		source = start_balcony.position-Vector3.BACK*1.04
		_route_step(steps,source,start_balcony)
	if end_balcony:
		destination = end_balcony.position-Vector3.BACK*1.04
	var lane := _stair_lane()
	var exit_door := _entry_for(to)
	var exit_direction := signf(exit_door.position.z)
	if start_inside and not end_inside:
		destination = _ground_door_anchor(exit_door,-exit_direction)
	if not start_inside and end_inside:
		var entry := _entry_for(from)
		var side := signf(entry.position.z)
		var approach := _ground_door_anchor(entry,side)
		var corner := _entrance_corner(from,entry)
		if corner.is_finite():
			_route_step(steps,corner,null,true)
		elif absf(source.x-entry.position.x)>0.52 and absf(source.z-entry.position.z)<absf(approach.z-entry.position.z)-0.25:
			_route_step(steps,Vector3(source.x,approach.y,approach.z),null,true)
		_route_step(steps,approach,entry,true)
		source = _ground_door_anchor(entry,-side)
		_route_step(steps,source,entry)
	var width := _hall_partition()+1.30
	var landing := RUN/2+0.77
	if start_flight>0 and start_flight==target_flight:
		steps.append({"p":to,"door":null,"outdoor":false,"stair":true})
		return steps
	if target_flight>0:
		target = target_flight if last>=target_flight else target_flight-1
		destination = Vector3(lane,floor_height(target),-landing if target==target_flight else landing)
	if start_flight>0:
		last = start_flight if target>=start_flight else start_flight-1
		var landing_z := -landing if last==start_flight else landing
		_route_step(steps,Vector3(lane,floor_height(last),landing_z),null,false,true)
		source = Vector3(width,floor_height(last),landing_z)
		_route_step(steps,source,null,false,true)
	elif start_inside and source.x>lane-STAIR_WIDTH*0.5-0.20 and absf(source.z)>RUN/2-0.45:
		var landing_z := landing*signf(source.z)
		_route_step(steps,Vector3(lane,floor_height(last),landing_z),null,false,true)
		source = Vector3(width,floor_height(last),landing_z)
		_route_step(steps,source,null,false,true)
	if last < target:
		_floor_passage(steps,source,Vector3(width,floor_height(last),landing),last)
		for floor_index in range(last,target):
			var y := floor_height(floor_index)
			var upper := floor_height(floor_index+1)
			_route_step(steps,Vector3(width,y,landing))
			_route_step(steps,Vector3(lane,y,landing),null,false,true)
			_route_step(steps,Vector3(lane,upper,-landing),null,false,true)
			_route_step(steps,Vector3(width,upper,-landing),null,false,true)
		source = Vector3(width,floor_height(target),-landing)
	elif last > target:
		_floor_passage(steps,source,Vector3(width,floor_height(last),-landing),last)
		for floor_index in range(last,target,-1):
			var y := floor_height(floor_index)
			var lower := floor_height(floor_index-1)
			_route_step(steps,Vector3(width,y,-landing))
			_route_step(steps,Vector3(lane,y,-landing),null,false,true)
			_route_step(steps,Vector3(lane,lower,landing),null,false,true)
			_route_step(steps,Vector3(width,lower,landing),null,false,true)
		source = Vector3(width,floor_height(target),landing)
	if target_flight>0:
		_route_step(steps,Vector3(width,destination.y,destination.z))
		_route_step(steps,destination,null,false,true)
	elif (start_inside or end_inside) and target > 0:
		_floor_passage(steps,source,destination,target)
	if end_balcony:
		_route_step(steps,destination,end_balcony)
		var approach := end_balcony.position+Vector3.BACK*1.63
		_route_step(steps,approach,end_balcony)
		var outside := to_local(to)
		if absf(outside.x-approach.x)>0.42 and outside.z<approach.z-0.18:
			_route_step(steps,Vector3(outside.x,approach.y,approach.z),end_balcony)
	elif start_inside and not end_inside:
		_floor_passage(steps,source,destination,0)
		_route_step(steps,destination,exit_door)
		var approach := _ground_door_anchor(exit_door,exit_direction)
		_route_step(steps,approach,exit_door,true)
		var corner := _entrance_corner(to,exit_door)
		if corner.is_finite():
			_route_step(steps,corner,null,true)
		else:
			var outside := to_local(to)
			if absf(outside.x-approach.x)>0.52 and outside.z*exit_direction<approach.z*exit_direction-0.16:
				_route_step(steps,Vector3(outside.x,approach.y,approach.z),exit_door,true)
	steps.append({"p":to,"door":null,"outdoor":not end_inside,"stair":target_flight>0})
	return steps


func _route_step(steps: Array[Dictionary], at: Vector3, door: Node3D = null, outdoor := false, stair := false) -> void:
	if steps.is_empty() or steps.back().p.distance_squared_to(to_global(at))>0.04 or door:
		steps.append({"p":to_global(at),"door":door,"outdoor":outdoor,"stair":stair})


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
