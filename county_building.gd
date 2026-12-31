extends StaticBody3D

const WALLS := ["#ead8b6", "#b96e54", "#c5cfbd", "#99b3ae", "#dad0c1"]
const SimLod := preload("res://sim_lod.gd")
const ROOFS := ["#734a3e", "#47515b", "#586754"]
const GLASS := "#507982"
const DARK := "#363d40"
const TRIM := "#e9e3cf"
const PARKING_LEVEL := -4.65
const STASH_APRON := 8.0
const STASH_RAMP := 8.0
const RAMP_WIDTH := 8.6
const Property := preload("res://property_profile.gd")
const Props := preload("res://prop_mesh.gd")
const Fixture := preload("res://city_fixture.gd")
const RoomLayout := preload("res://county_room_layout.gd")
const FloorPlan := preload("res://county_floor_plan.gd")
const Tower := preload("res://county_tower_plan.gd")
const SIGNS := {"bank":"COUNTY TRUST", "police":"COUNTY POLICE", "jeweler":"OPAL & ORE",
	"fuel":"MILEPOST FUEL", "cafe":"COPPER CUP", "guns":"COUNTY GUNS", "clothing":"COUNTY CLOTHING", "market":"GREENWAY GROCERIES", "garage":"COUNTY MOTOR WORKS", "dealer":"COUNTY AUTO SALES", "hospital":"COUNTY HOSPITAL", "firehouse":"COUNTY FIRE DEPARTMENT"}
const ACCENTS := {"bank":"#555d4e", "police":"#344d73", "jeweler":"#22645b", "fuel":"#d45739",
	"cafe":"#a44337", "guns":"#29424b", "clothing":"#6d2c4c", "market":"#527549", "stash":"#494738", "casino":"#38283f", "garage":"#445e66", "dealer":"#334f65", "hospital":"#1f6fa8", "firehouse":"#a8261f"}
## Kurogane: Beton und dunkle Dächer, Schilder auf Japanisch mit einem Wort zum Verstehen.
const KURO_WALLS := ["#b9b4a8","#8f8a80","#cfc8b8","#7d8488","#a89c8a"]
const KURO_ROOFS := ["#39424b","#2f3840","#4a4038"]
const KURO_SIGNS := {"bank":"黒金銀行  BANK","police":"警察署  POLICE","jeweler":"宝石店  JEWELRY","fuel":"石油  GAS","cafe":"黒龍ラーメン  RAMEN","market":"コンビニ  OPEN 24H","garage":"自動車整備  SERVICE","dealer":"自動車販売  CARS"}
const KURO_BLADES := {"bank":"銀行","police":"警察","jeweler":"宝石","fuel":"石油","cafe":"ラーメン","market":"コンビニ","garage":"整備","dealer":"自動車"}
var japan := false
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
var parking_ramp := Rect2()
var basement_side := 0
var _refit_pending := false
var _refit_revision := 0
var _plan := {}
var _generated_rooms := {}
var _rear_shell: StaticBody3D
var _wall_color := ""
var tower_layout := false
var _tower_floors := {}
var _tower_structure: StaticBody3D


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
	japan = get_meta("style","")=="japan"
	profile = Property.make(absi(String(name).hash()) + variation, kind)
	if japan:
		Property.kurogane(profile,kind)
	if kind=="casino":
		profile.title = "County Grand Casino"
		profile.difficulty = 7.5
	if kind=="stash":
		set_meta("stash_tier",variation)
		profile.title = ["Abgelegenes Lagerhaus","Abgelegenes Labor","Großes Lagerhaus"][variation-1]
		profile.difficulty = [2.0,5.0,8.5][variation-1]
	footprint = dimensions
	interior_seed = variation
	var w := footprint.x
	var d := footprint.y
	var front := d * 0.5
	var urban := kind in ["office","apartment","terrace","hotel"]
	var home := kind in ["house","villa"] or urban
	var h := 3.5 if kind == "house" else 4.8
	if basement_side != 0:
		var bottom := -front+7.0
		var center_x := float(basement_side)*(w/2+RAMP_WIDTH/2+0.38)
		parking_ramp = Rect2(center_x-RAMP_WIDTH/2,bottom,RAMP_WIDTH,front+2.6-bottom)
	var wall: String = (KURO_WALLS if japan else WALLS)[variation % WALLS.size()] if home else "#c9c2b2" if japan else "#dfd4bd"
	if kind=="casino":
		wall = "#312132"
	elif kind=="hospital":
		wall = "#eef2f1"
	elif kind=="firehouse":
		wall = "#8d3b2c"
	_wall_color = wall
	var accent: String = (KURO_ROOFS if japan else ROOFS)[variation % ROOFS.size()] if home else ACCENTS[kind]
	var drive_in := kind in ["garage","dealer","firehouse"]
	var opening := 2.6 if drive_in else 1.2
	front_door = add_door(self,Vector3(0,0.07,front),0.0,2.37,2.55)
	if drive_in:
		front_door.door.hide()
		front_door._swing.collision_layer = 0
		front_door.set_meta("open_entry",true)
	# All buildings share an unobstructed central doorway opening onto a shallow apron.
	if kind=="bank":
		preload("res://bank_interior.gd").build(self,w,d,apron)
	else:
		_box(Vector3(0,0.015,apron/2),Vector3(w+0.72,0.13,d+apron),"#362334" if kind=="casino" else "#6b6f70" if has_meta("forecourt") else "#a7a49a",true)
	if kind=="stash":
		_build_stash_pad(w,d,variation)
	for side in [-1,1]:
		if kind=="stash":
			_box(Vector3(side*w/2,h/2,0),Vector3(0.26,h,d),wall,true)
		elif side == garage_side:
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
		var wing := w/2 - opening
		var mid: float = side * (opening + wing/2)
		if kind=="stash":
			_box(Vector3(mid,h*0.5,front),Vector3(wing,h,0.26),wall,true)
			continue
		_box(Vector3(mid,0.5,front),Vector3(wing,1.0,0.26),wall,true)
		_box(Vector3(mid,(h+2.6)/2,front),Vector3(wing,h-2.6,0.26),wall,true)
		for end in [-1,1]:
			_box(Vector3(mid+end*wing*0.445,1.8,front),Vector3(wing*0.11,1.6,0.26),wall,true)
		var pane_size := Vector3(wing*0.78,1.6,0.08)
		var pane_pos := Vector3(mid,1.8,front)
		panes.append(Transform3D(Basis.IDENTITY.scaled(pane_size),pane_pos))
		_box(pane_pos,Vector3(0.09,1.6,0.15),accent if kind=="casino" else TRIM)
	var clearance := 3.4 if drive_in else 2.7
	_box(Vector3(0,(h+clearance)/2,front),Vector3(opening*2,h-clearance,0.26),wall,true)
	if garage_side != 0:
		_home_garage(w,front,apron,wall,accent)
	if kind in ["house","villa","terrace"]:
		_garden(w, front, variation)
	var multilevel := urban or kind in ["house","villa","casino"] or (kind=="stash" and variation>1)
	if not multilevel:
		_box(Vector3(0,h+0.12,0),Vector3(w+0.6,0.24,d+0.7),accent,true)
	if multilevel:
		_upper_storeys(kind,w,d,h,variation,wall,accent)
		if parking_ramp.has_area():
			_underground_parking(w,d)
		if kind == "hotel":
			var sign_label := Label3D.new()
			sign_label.text = "黒金大旅館  GRAND HOTEL" if japan else "COUNTY GRAND HOTEL"
			if japan:
				sign_label.font = load("res://assets/kurogane_font.otf")
			sign_label.font_size = 60
			sign_label.pixel_size = 0.012
			sign_label.position = Vector3(0, 3.55, front+0.29)
			sign_label.visibility_range_end = 210
			add_child(sign_label)
			_neon(sign_label)
	if kind == "house":
		var roof := PrismMesh.new()
		roof.size = Vector3(w+1.2,2.4,d+1.0)
		Props.piece(self,roof,Vector3(0,h+storeys*STOREY+1.43,0),Props.material(accent))
		_box(Vector3(w*0.23,h+storeys*STOREY+1.6,-d*0.2),Vector3(0.8,2.9,0.85),"#936957")

	elif not multilevel and kind!="stash":
		_box(Vector3(0,h-0.55,front+0.24),Vector3(w-0.3,1.0,0.38),accent)
		var sign_label := Label3D.new()
		sign_label.text = KURO_SIGNS.get(kind,SIGNS[kind]) if japan else SIGNS[kind]
		if japan:
			sign_label.font = load("res://assets/kurogane_font.otf")
		sign_label.font_size = 60
		sign_label.pixel_size = 0.012
		sign_label.outline_size = 2
		sign_label.position = Vector3(0,h-0.55,front+0.45)
		sign_label.visibility_range_end = 210
		add_child(sign_label)
		_neon(sign_label)
		_furnish(kind,w,d,front,accent)
		_street_sign(kind,w,front,h,accent)
	if kind=="hospital":
		preload("res://county_hospital.gd").facade(self,w,d,h)
		preload("res://county_hospital.gd").wing(self)
		var ward := preload("res://county_hospital.gd").new()
		add_child(ward)
		ward.build(self)
	if kind=="firehouse":
		preload("res://fire_station.gd").facade(self,w,d,h)
		var hall := preload("res://fire_station.gd").new()
		add_child(hall)
		hall.build(self)
	if kind in ["cafe","jeweler","fuel","garage"]:
		if multilevel:
			_box(Vector3(-w*0.22,0.58,-d*0.23),Vector3(w*0.34,1.16,1.05),accent,true)
		var register := Vector3(-w*0.12,1.16,-d*0.23)
		_box(register+Vector3.UP*0.06,Vector3(0.43,0.12,0.34),DARK)
		_box(register+Vector3(0,0.23,0.08),Vector3(0.37,0.25,0.07),"#536e71")
		set_meta("cashier_station",Vector3(register.x,0.10,register.z-0.98))
	if kind=="casino":
		preload("res://county_casino_floor.gd").furnish(self)
	set_meta("exterior_visual",_batch(440.0 if storeys<10 else 1040.0))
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
	_plan = FloorPlan.generate(kind,footprint,storeys,STAIR_WIDTH,stair_run(),layout_seed())
	if tower_layout:
		_rebuild_tower_structure()
	_build_rear_wall()


func _build_stash_pad(w: float, d: float, tier: int) -> void:
	var grade: Vector3 = get_meta("stash_pad",Vector3.ZERO)
	if grade.y<=0.0:
		return
	_box(Vector3(0,-grade.y*0.5,STASH_APRON*0.5),Vector3(w+0.65,grade.y,d+STASH_APRON),"#696d65",true)
	var rise := grade.z+0.12
	var slope := Basis(Vector3.RIGHT,atan2(rise,STASH_RAMP))
	var middle := Vector3(0,0.08-rise*0.5,d*0.5+STASH_APRON+STASH_RAMP*0.5)
	var ramp := Vector3(5.4,0.17,Vector2(STASH_RAMP,rise).length()+0.18)
	pieces.append(Transform3D(slope*Basis.from_scale(ramp),middle))
	colors.append(Color("#85877c"))
	_solid(Transform3D(slope,middle),ramp)
	if tier==3:
		var bay := Vector3(w*0.26,0,d*0.5+3.05)
		_box(bay+Vector3.UP*3.18,Vector3(4.95,0.22,5.9),"#414841",true)
		for edge in [-1,1]:
			_box(bay+Vector3(edge*2.35,1.57,2.60),Vector3(0.20,3.14,0.23),"#676d62",true)
		_box(bay+Vector3(2.35,1.50,-0.05),Vector3(0.18,3.0,5.3),"#777b6e",true)


func _build_rear_wall() -> void:
	if is_instance_valid(_rear_shell):
		remove_child(_rear_shell)
		_rear_shell.queue_free()
	_rear_shell = _room_shell(0,0)
	var x: float = _plan.get("rear",0.0)
	var front := -footprint.y/2
	var half := footprint.x/2
	var material := preload("res://prop_mesh.gd").material(_wall_color)
	var props := preload("res://prop_mesh.gd")
	if get_meta("kind","") == "casino":
		var dims := Vector3(footprint.x,ground_height,0.26)
		var at := Vector3(0,ground_height/2,front)
		props.box(_rear_shell,dims,at,material)
		props.solid_box(_rear_shell,dims,at)
		return
	rear_door = add_door(_rear_shell,Vector3(x,0.07,front),0.0,1.65,2.4,room_generation())
	# Pursuit and the map use building-local door coordinates.
	for gap in [Vector2(-half,x-0.825),Vector2(x+0.825,half)]:
		var dims := Vector3(gap.y-gap.x,ground_height,0.26)
		var at := Vector3((gap.x+gap.y)/2,ground_height/2,front)
		props.box(_rear_shell,dims,at,material)
		props.solid_box(_rear_shell,dims,at)
	var lintel := Vector3(1.65,ground_height-2.42,0.26)
	var above := Vector3(x,(ground_height+2.42)/2,front)
	props.box(_rear_shell,lintel,above,material)
	props.solid_box(_rear_shell,lintel,above)
	preload("res://static_merge.gd").merge(_rear_shell,[rear_door],1000.0)


func add_door(parent: Node3D, at: Vector3, yaw: float, width: float, height: float, epoch := 0) -> Fixture:
	var door := Fixture.new()
	door.position = at
	door.rotation.y = yaw
	parent.add_child(door)
	door.build_door(width, height, epoch)
	if parent!=_rear_shell and parent.has_meta("layout_epoch"):
		# Zimmertür: von draußen nur durch Fenster zu sehen, und Sonne fällt keine darauf.
		for leaf in door.find_children("*","MeshInstance3D",true,false):
			leaf.visibility_range_end = 78.0
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return door


func _neon(sign_label: Label3D) -> void:
	var glowing := sign_label.duplicate() as Label3D
	glowing.position.z += 0.035
	glowing.modulate = Color("#ffc9fc")
	glowing.no_depth_test = false
	glowing.hide()
	glowing.add_to_group("county_night_light")
	add_child(glowing)
	# Kegel schräg vom Haus weg: Eine Kugel schien durch die Wand auf den Ladenboden.
	var light := SpotLight3D.new()
	light.position = sign_label.position + Vector3(0,-0.45,0.52)
	light.rotation = Vector3(deg_to_rad(-52.0),PI,0)
	light.spot_angle = 48.0
	light.spot_angle_attenuation = 0.6
	light.light_color = Color("#f0a3ff")
	light.light_energy = 1.6
	light.spot_range = 8.0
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
	if player_owned_layout:
		return ""
	var kind: String = get_meta("kind")
	if kind=="bank":
		return "Geldkoffer im Tresor · Wertgegenstände in den Schließfächern"
	if get_meta("underground_bar",false):
		return ""
	if uses_generated_rooms():
		ensure_ground_room()
		var items: Array[String] = []
		var catalog := preload("res://city_valuables.gd")
		for fixture in ground_room.get_children():
			var reward: Variant = fixture.get("reward")
			if reward in catalog.ITEMS and reward not in [&"safe_key",&"lockpick"]:
				var label: String = catalog.ITEMS[reward][0]
				if not items.has(label):
					items.append(label)
		return " · ".join(items) if not items.is_empty() else "Keine Beute im Erdgeschoss"
	if kind=="stash":
		return ["Cannabis","Cannabis · LSD · Methamphetamin","Cannabis · LSD · Methamphetamin · Kokain"][int(get_meta("stash_tier"))-1]
	return Property.loot_list(profile, kind, layout_seed())


var production_rooms: Array = []
var production_workers: Array = []


func set_owned_layout(owned: bool, equipment: Array = [], workers: Array = []) -> void:
	var changed := production_rooms != equipment
	var staff_changed := production_workers != workers
	production_workers = workers.duplicate()
	production_rooms = equipment.duplicate()
	if player_owned_layout==owned and changed and has_meta("stash_tier") and is_instance_valid(ground_room):
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null
		_build_ground_room()
	elif owned and player_owned_layout and staff_changed and has_meta("stash_tier") and is_instance_valid(ground_room):
		preload("res://stash_interior.gd").update_staff(ground_room,footprint,equipment,workers)
	if player_owned_layout==owned:
		return
	player_owned_layout = owned
	if not owned and plan_revision>0:
		player_owned_layout = false
		plan_revision = -1
		set_custom_plan({})
	if owned:
		_refit_pending = false
		ground_room_pinned = false
	var rebuild := is_instance_valid(ground_room)
	if rebuild:
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null
	var floors := loaded_rooms.keys()
	for room in loaded_rooms.values():
		remove_child(room)
		room.queue_free()
	loaded_rooms.clear()
	if rebuild:
		_build_ground_room()
	for index in floors:
		_load_upper_room(index)


func clear_bar_house() -> void:
	if is_instance_valid(ground_room):
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null
	for room in loaded_rooms.values():
		remove_child(room)
		room.queue_free()
	loaded_rooms.clear()
	ground_room_pinned = false


func _build_ground_room() -> void:
	if get_meta("underground_bar",false) or get_meta("kind","")=="casino":
		ground_room = _room_shell(0.0,0.0)
		ground_room.profile = profile
		return
	var left := -footprint.x/2
	var right := footprint.x/2-(STAIR_WIDTH if storeys>0 else 0.0)
	ground_room = _room_shell(0.0 if uses_generated_rooms() or tower_layout or get_meta("kind") in ["house","stash"] else (left+right)*0.5,0)
	ground_room.set_meta("layout_epoch", room_generation())
	ground_room.profile = profile
	var interior := preload("res://city_interior.gd").new()
	if get_meta("kind")=="stash":
		if player_owned_layout:
			preload("res://stash_interior.gd").furnish_owned(ground_room,footprint,production_rooms,production_workers)
		else:
			preload("res://stash_interior.gd").furnish_ground(ground_room,footprint,get_meta("stash_tier"),ground_height,STAIR_WIDTH if storeys>0 else 0.0)
	elif uses_generated_rooms():
		interior.furnish_generated(ground_room,generated_floor(0),ground_height,layout_seed(),true)
	elif tower_layout:
		interior.furnish_tower_lobby(ground_room,footprint,ground_height,layout_seed())
	elif get_meta("kind")=="bank":
		preload("res://bank_interior.gd").furnish_lockers(ground_room,self)
		return
	elif get_meta("kind")=="house":
		interior.furnish_house_ground(ground_room,footprint,ground_height,layout_seed())
	else:
		interior.furnish(ground_room,get_meta("kind"),right-left,footprint.y,ground_height,layout_seed())
	ground_room._batch(85.0)


## Eingerichtete Räume gibt es eigentlich nur im Umkreis von 56 m (stream_ground_room). Streifenwagen
## lassen sie aber überall in der Stadt entstehen; gezeichnet werden sie trotzdem nur in der Nähe.
const ROOM_VIEW := 72.0


func ensure_ground_room() -> void:
	if ground_height > 0.0 and not is_instance_valid(ground_room):
		_build_ground_room()
		if get_meta("kind","")!="casino":
			SimLod.cap_range(ground_room,ROOM_VIEW+maxf(footprint.x,footprint.y)*0.5)


func stream_ground_room(visitors: PackedVector3Array) -> void:
	if ground_height <= 0.0:
		return
	var available := is_instance_valid(ground_room)
	var distance := 56.0 if available else 40.0
	for visitor in visitors:
		if absf(visitor.y-global_position.y) < 14.0 and global_position.distance_squared_to(visitor) < distance*distance:
			ensure_ground_room()
			return
	if available and not ground_room_pinned:
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null


func renew_layout(epoch: int, visitors: PackedVector3Array) -> void:
	if ground_height<=0.0 or (layout_epoch == epoch and not _refit_pending):
		return
	for visitor in visitors:
		var local := to_local(visitor)
		if absf(local.x) < footprint.x/2+1.5 and absf(local.z) < footprint.y/2+1.5 and local.y < ground_height+storeys*STOREY+4:
			return
	apply_layout(epoch,_refit_revision+int(_refit_pending))


func apply_layout(epoch: int, revision: int) -> void:
	if ground_height<=0.0 or (layout_epoch==epoch and _refit_revision==revision):
		return
	var old_epoch := layout_epoch
	var old_revision := _refit_revision
	layout_epoch = epoch
	_refit_revision = revision
	var next := FloorPlan.generate(get_meta("kind"),footprint,storeys,STAIR_WIDTH,stair_run(),layout_seed())
	var tower_next := _new_tower_floors() if tower_layout and not uses_generated_rooms() else {}
	var generated := _make_generated_floor(0) if uses_generated_rooms() else {}
	if (uses_generated_rooms() and generated.is_empty()) or next.is_empty() or not FloorPlan.reachable(next,footprint,STAIR_WIDTH,stair_run()) or (tower_layout and not uses_generated_rooms() and tower_next.size()!=storeys):
		layout_epoch = old_epoch
		_refit_revision = old_revision
		return
	_plan = next
	_generated_rooms.clear()
	if not generated.is_empty():
		_generated_rooms[0] = generated
	_tower_floors = tower_next
	if tower_layout:
		_rebuild_tower_structure()
	_refit_pending = false
	var state = get_tree().get_first_node_in_group("city_loot_state")
	for door in [front_door,rear_door]:
		if is_instance_valid(door) and not door.has_meta("open_entry"):
			door.apply(0)
			if state:
				state.states.erase(door.action)
	_build_rear_wall()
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
const RUN := 5.2
const STOREY := 3.35
var storeys := 0
var garage_side := 0
var tower_levels := 0
var base_height := 0.0
var room_size := Vector2.ZERO
var interior_seed := 0
var loaded_rooms := {}
var player_owned_layout := false


func garage_plan_rect() -> Rect2:
	if garage_side==0:
		return Rect2()
	var wall := footprint.x/2
	return Rect2(wall if garage_side>0 else -wall-5.10,footprint.y/2-6.60,5.10,6.60)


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
	var titles := {"guns":"GUNS","clothing":"FASHION","police":"POLICE","bank":"BANK","jeweler":"JEWELRY","fuel":"GAS","cafe":"CAFE","market":"GROCERY","garage":"SERVICE","dealer":"AUTO SALES","hospital":"HOSPITAL","firehouse":"FIRE DEPT"}
	var at := Vector3(w*0.36,h+0.9,front+0.8)
	_box(at-Vector3.UP*0.95,Vector3(0.16,2.4,0.16),DARK)
	_box(at,Vector3(0.28,1.35,3.8),accent)
	for side in [-1,1]:
		var label := Label3D.new()
		label.text = KURO_BLADES.get(kind,titles[kind]) if japan else titles[kind]
		if japan:
			label.font = load("res://assets/kurogane_font.otf")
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
	elif kind == "house":
		storeys = 2
	elif kind == "villa":
		storeys = 1
	elif kind == "stash":
		storeys = variation-1
	elif kind == "casino":
		storeys = 3
	base_height = base
	room_size = Vector2(w,d)
	interior_seed = variation
	var lane := (w-STAIR_WIDTH)/2
	var run := stair_run()
	tower_layout = w>=16.0 and d>=16.0 and kind in ["office","hotel","apartment"]
	for level in storeys:
		var y := base + level*STOREY
		var lower := 0.08 if level == 0 else y-STOREY
		_mark_core(true)
		if not tower_layout:
			_stairs(lane,lower,y)
			var slab := Rect2(-w/2,-d/2,w-STAIR_WIDTH,d)
			var fascia := "#282030" if kind=="casino" else TRIM
			for section in [slab]:
				var center: Vector2 = section.get_center()
				_box(Vector3(center.x,y-0.09,center.y),Vector3(section.size.x,0.18,section.size.y),fascia,true)
		var landing := (d-run)/2
		for side in [-1,1]:
			if not tower_layout:
				_box(Vector3(lane,y-0.09,side*(run+landing)/2),Vector3(STAIR_WIDTH,0.18,landing),"#282030" if kind=="casino" else TRIM,true)
		if not tower_layout:
			_box(Vector3(w/2-STAIR_WIDTH,y+0.48,0),Vector3(0.11,0.96,run),accent,true)
		_mark_core(false)
		for side in [-1,1]:
			_box(Vector3(side*w/2,y+STOREY/2,0),Vector3(0.20,STOREY,d),wall,true)
			var balcony: bool = side == 1 and (kind in ["villa","terrace","apartment"] or kind == "hotel" and level%3 == 0)
			if kind=="stash":
				_box(Vector3(0,y+STOREY*0.5,side*d*0.5),Vector3(w,STOREY,0.26),wall,true)
			else:
				_window_wall(w,side*d/2,y,wall,balcony)
	var top := base+storeys*STOREY
	if storeys >= 30 and kind != "hotel":
		_box(Vector3(0,top+0.85,0),Vector3(w*0.78,1.7,d*0.76),wall,true)
		_box(Vector3(0,top+1.85,0),Vector3(w*0.58,0.65,d*0.55),accent,true)
	if kind == "hotel":
		if not tower_layout:
			_stairs(lane,top-STOREY,top+0.12)
			_box(Vector3(-STAIR_WIDTH/2,top,0),Vector3(w-STAIR_WIDTH,0.24,d),accent,true)
		var landing := (d-run)/2
		for side in [-1,1]:
			if not tower_layout:
				_box(Vector3(lane,top,side*(run+landing)/2),Vector3(STAIR_WIDTH,0.24,landing),accent,true)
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


func public_car_bays() -> Array[Transform3D]:
	var bays: Array[Transform3D] = []
	if has_meta("stash_tier"):
		for side in [-1,1]:
			var at := Vector3(side*footprint.x*0.26,0.17,footprint.y*0.5+3.18)
			bays.append(global_transform*Transform3D(Basis(Vector3.UP,PI),at))
	elif get_meta("kind","")=="dealer":
		for side in [-1,1]:
			for z in [0.2,3.8,7.4]:
				var at := Vector3(side*(footprint.x/2.0-3.55),0.18,z)
				bays.append(global_transform*Transform3D(Basis(Vector3.UP,side*PI/2),at))
	elif parking_ramp.has_area() and posmod(int(profile.get("seed",0)),5)==0:
		var at := Vector3(-signf(basement_side)*(footprint.x/2-2.85),PARKING_LEVEL+0.08,-footprint.y/2+2.35)
		bays.append(global_transform*Transform3D(Basis(Vector3.UP,PI/2),at))
	return bays


func parking_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if not parking_ramp.has_area():
		return slots
	var ramp := parking_ramp
	var x := ramp.get_center().x
	var ramp_y := PARKING_LEVEL+0.09
	var inbound := x+2.05
	var outbound := x-2.05
	var turnaround := ramp.position.y-2.45
	var end_x := -signf(basement_side)*(footprint.x/2-2.7)
	var aisle := end_x+signf(basement_side)*4.8
	for z in range(ceili(-footprint.y/2+6.6),floori(footprint.y/2-3.0),4):
		var spot := Vector3(end_x,ramp_y,float(z))
		var arrival := PackedVector3Array()
		var departure := PackedVector3Array()
		for p in [Vector3(inbound,0.085,ramp.end.y+2.3),Vector3(inbound,0.085,ramp.end.y-0.18),Vector3(inbound,ramp_y,ramp.position.y+0.30),
				Vector3(inbound,ramp_y,turnaround),Vector3(aisle,ramp_y,turnaround),Vector3(aisle,ramp_y,z),spot]:
			arrival.append(to_global(p))
		for p in [Vector3(aisle,ramp_y,z),Vector3(aisle,ramp_y,turnaround),Vector3(outbound,ramp_y,turnaround),
				Vector3(outbound,ramp_y,ramp.position.y+0.30),Vector3(outbound,0.085,ramp.end.y-0.18),Vector3(outbound,0.085,ramp.end.y+2.3)]:
			departure.append(to_global(p))
		slots.append({"route":arrival,"exit_route":departure,"yaw":global_rotation.y+signf(basement_side)*PI/2.0,"garage":self,"underground":true})
	return slots


func pedestrian_exit(at: Vector3, _seed: int) -> PackedVector3Array:
	var lane := parking_ramp.end.x-0.64
	var floor := PARKING_LEVEL+0.12
	var z := parking_ramp.position.y-2.5
	var local := to_local(at)
	return PackedVector3Array([to_global(Vector3(local.x,floor,z)),to_global(Vector3(lane,floor,z)),
		to_global(Vector3(lane,floor,parking_ramp.position.y+0.22)),
		to_global(Vector3(lane,0.12,parking_ramp.end.y+1.9))])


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
	Props.box(road,Vector3(0.10,0.018,run_length-0.5),Vector3.UP*0.012,metal)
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


func parking_contains(at: Vector3, approach := false) -> bool:
	if not parking_ramp.has_area():
		return false
	var local := to_local(at)
	var point := Vector2(local.x,local.z)
	if parking_ramp.grow(0.35 if not approach else 3.2).has_point(point):
		return local.y <= (1.9 if approach else 0.65) and local.y>PARKING_LEVEL-1.0
	var wing := Rect2(Vector2(minf(-footprint.x/2,parking_ramp.position.x),-footprint.y/2),
		Vector2(footprint.x+parking_ramp.size.x+0.38,footprint.y))
	return local.y<-1.5 and local.y>PARKING_LEVEL-1.0 and wing.has_point(point)


func parking_route(from: Vector3, to: Vector3, same_garage := false) -> PackedVector3Array:
	var ramp := parking_ramp
	var x := ramp.get_center().x + (2.05 if same_garage else -2.05)
	var mouth := Vector3(x,0.085,ramp.end.y+2.3)
	var top := Vector3(x,0.085,ramp.end.y-0.18)
	var bottom := Vector3(x,PARKING_LEVEL+0.10,ramp.position.y+0.34)
	var turn := Vector3(x,PARKING_LEVEL+0.09,ramp.position.y-2.0)
	var points := PackedVector3Array()
	var start := to_local(from)
	var goal := to_local(to)
	var on_ramp := start.y>PARKING_LEVEL+0.65 and parking_ramp.grow(0.30).has_point(Vector2(start.x,start.z))
	var toward_deck := goal.y<PARKING_LEVEL+0.7
	if on_ramp and not same_garage:
		for p in [top,mouth]:
			points.append(to_global(p))
		return points
	if on_ramp and not toward_deck:
		var climb := clampf((goal.z-ramp.position.y)/ramp.size.y,0.0,1.0)
		points.append(to_global(Vector3(x,lerpf(PARKING_LEVEL+0.07,0.09,climb),goal.z)))
		return points
	if start.y>-1.4 and not on_ramp:
		for p in [mouth,top,bottom]:
			points.append(to_global(p))
	elif start.y>PARKING_LEVEL+0.75:
		points.append(to_global(bottom))
	elif absf(start.x-x)>2.0:
		points.append(to_global(Vector3(start.x,turn.y,turn.z)))
		points.append(to_global(turn))
	if same_garage and toward_deck:
		if absf(goal.x-x)>2.0 and (start.y>PARKING_LEVEL+0.75 or absf(start.x-x)<2.0):
			points.append(to_global(turn))
			points.append(to_global(Vector3(goal.x,turn.y,turn.z)))
		points.append(to_global(Vector3(goal.x,PARKING_LEVEL+0.09,goal.z)))
	elif same_garage:
		var climb := clampf((goal.z-ramp.position.y)/ramp.size.y,0.0,1.0)
		points.append(to_global(Vector3(x,lerpf(PARKING_LEVEL+0.07,0.09,climb),goal.z)))
	else:
		for p in [bottom,top,mouth]:
			points.append(to_global(p))
	return points


func _solid(pose: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var owner_id := create_shape_owner(self)
	shape_owner_set_transform(owner_id,pose)
	shape_owner_add_shape(owner_id,shape)


func _stairs(x: float, bottom: float, top: float) -> void:
	var rise := top-bottom
	var run := stair_run()
	var steps := ceili(rise/0.18)
	var casino: bool = get_meta("kind","")=="casino"
	for i in steps:
		var step_top := bottom+(i+1)*rise/steps
		var z := run*(0.5-(i+0.5)/steps)
		_box(Vector3(x,step_top-0.085,z),Vector3(STAIR_WIDTH,0.17,run/steps+0.015),"#302034" if casino else "#aa9279")
		if casino:
			_box(Vector3(x,step_top,z),Vector3(1.63,0.016,run/steps),"#802844")
			_box(Vector3(x,step_top-0.007,z+run/steps*0.5),Vector3(1.87,0.034,0.024),"#d4a84e")
	# A continuous walking surface avoids snagging a capsule on individual risers.
	var slope := Basis(Vector3.RIGHT,atan2(rise,run))
	var middle := Vector3(x,(bottom+top)/2,0)
	_solid(Transform3D(slope,middle-slope.y*0.08),Vector3(STAIR_WIDTH,0.16,Vector2(run,rise).length()))
	var rail := Vector3(x+STAIR_WIDTH*0.43,(bottom+top)/2+0.87,0)
	pieces.append(Transform3D(slope * Basis.IDENTITY.scaled(Vector3(0.075,0.085,Vector2(run,rise).length())),rail))
	colors.append(Color("#d4a84e" if casino else DARK))
	for i in 5:
		var t := i/4.0
		_box(Vector3(rail.x,lerpf(bottom,top,t)+0.43,run*(0.5-t)),Vector3(0.05,0.86,0.05),DARK)


func uses_generated_rooms() -> bool:
	return RoomLayout.USES.has(get_meta("kind",""))


func _room_stair_run() -> float:
	return 6.0 if tower_layout else stair_run()


func _make_generated_floor(index: int) -> Dictionary:
	var core := 5.20 if tower_layout else STAIR_WIDTH if storeys>0 else 0.0
	for attempt in 5:
		var plan := RoomLayout.generate(get_meta("kind"),footprint,index,core,_room_stair_run(),layout_seed()+119*index+7907*attempt)
		if not plan.is_empty():
			return plan
	return {}


func generated_floor(index: int) -> Dictionary:
	if not uses_generated_rooms():
		return {}
	if not _generated_rooms.has(index):
		if player_owned_layout and custom_floors.has(index):
			_generated_rooms[index] = custom_floors[index]
		else:
			_generated_rooms[index] = _make_generated_floor(index)
	return _generated_rooms[index]


func tower_flight(index: int) -> Dictionary:
	if uses_generated_rooms():
		var second := tower_layout and posmod(index+layout_seed(),2)==1
		var x := (footprint.x/2.0-1.30)*(-1.0 if second else 1.0) if tower_layout else _stair_lane()
		var z := _room_stair_run()/2.0
		var direction := 1.0 if second else -1.0
		var start := Vector2(x,-direction*z)
		var finish := Vector2(x,direction*z)
		return {"start":start,"end":finish,"direction":Vector2(0,direction)}
	return Tower.flight(index,footprint,layout_seed())


func _new_tower_floors() -> Dictionary:
	var plans := {}
	for index in range(1,storeys+1):
		var incoming := tower_flight(index)
		var outgoing := tower_flight(index+1) if index<storeys or get_meta("kind","")=="hotel" else incoming
		var plan := Tower.make(footprint,incoming,outgoing,layout_seed()+index*119)
		if plan.is_empty():
			return {}
		plans[index] = plan
	return plans


func _rebuild_tower_structure() -> void:
	if is_instance_valid(_tower_structure):
		remove_child(_tower_structure)
		_tower_structure.queue_free()
	var structure = _room_shell(0,0)
	structure.footprint = footprint
	var last := storeys+int(get_meta("kind","")=="hotel")
	for index in range(1,last+1):
		var flight := tower_flight(index)
		var upper := base_height+(index-1)*STOREY
		var lower := 0.08 if index==1 else upper-STOREY
		structure._tower_stairs(flight,lower,upper)
		structure._tower_slab(flight,upper)
	structure._batch(110.0)
	_tower_structure = structure


func tower_floor(index: int) -> Dictionary:
	if not _tower_floors.has(index):
		var incoming := tower_flight(index)
		var outgoing := tower_flight(index+1) if index<storeys or get_meta("kind","")=="hotel" else incoming
		_tower_floors[index] = Tower.make(footprint,incoming,outgoing,layout_seed()+index*119)
	return _tower_floors[index]


func tower_station(floor_index: int, seed: int, kind: String) -> Vector3:
	var plan := tower_floor(floor_index)
	var options: Array = plan.rooms.keys().filter(func(tile): return plan.rooms[tile].use==kind)
	if options.is_empty():
		options = plan.rooms.keys()
	if options.is_empty():
		return Vector3.INF
	var tile: Vector2i = options[posmod(seed,options.size())]
	var center := Tower.point(tile,footprint)
	var unit := footprint/float(Tower.GRID)
	if kind=="study":
		center += Vector2(-unit.x*0.28,-unit.y*0.26+0.57)
	elif kind=="kitchen":
		center += Vector2(-unit.x*0.28,0)
	return to_global(Vector3(center.x,floor_height(floor_index),center.y))


func _tower_cell(local: Vector3, plan: Dictionary) -> Vector2i:
	var point := Vector2(local.x,local.z)
	var tile := Tower.cell(point,footprint)
	if not plan.blocked.has(tile):
		return tile
	var best := INF
	for x in Tower.GRID:
		for z in Tower.GRID:
			var possible := Vector2i(x,z)
			if plan.blocked.has(possible):
				continue
			var distance := Tower.point(possible,footprint).distance_squared_to(point)
			if distance<best:
				tile = possible
				best = distance
	return tile


func _tower_walk(steps: Array[Dictionary], from: Vector3, to: Vector3, floor_index: int) -> void:
	if uses_generated_rooms():
		_walk_generated(steps,from,to,floor_index)
		return
	if floor_index<=0:
		_route_step(steps,to)
		return
	var plan := tower_floor(floor_index)
	var start := _tower_cell(from,plan)
	var goal := _tower_cell(to,plan)
	var itinerary := Tower.route(start,goal,plan.passage)
	var height := floor_height(floor_index)
	var last := start
	for tile in itinerary:
		var a := Tower.point(last,footprint)
		var b := Tower.point(tile,footprint)
		var key := Tower.edge_key(last,tile)
		if plan.passage.get(key)=="door":
			var face := (a+b)/2
			var heading := a.direction_to(b)
			var clearance := minf(1.68,a.distance_to(b)*0.46)
			var approach := face-heading*clearance
			var crossed := face+heading*clearance
			for point in [approach,crossed]:
				steps.append({"p":to_global(Vector3(point.x,height,point.y)),"door":null,"outdoor":false,
					"tower":self,"floor":floor_index,"key":key})
		_route_step(steps,Vector3(b.x,height,b.y))
		last = tile
	_route_step(steps,to)


func _walk_generated(steps: Array[Dictionary], from: Vector3, to: Vector3, index: int) -> void:
	var plan := generated_floor(index)
	if plan.is_empty():
		_route_step(steps,to)
		return
	var current := RoomLayout.room_at(plan,Vector2(from.x,from.z))
	var goal := RoomLayout.room_at(plan,Vector2(to.x,to.z))
	var height := floor_height(index)
	for passage in RoomLayout.route(plan,current,goal):
		var edge: Dictionary = passage.edge
		var at: Vector2 = edge.from.lerp(edge.to,0.5)
		var a: Rect2 = plan.rooms[passage.from].rect
		var b: Rect2 = plan.rooms[passage.to].rect
		var dir := (b.get_center()-a.get_center()).normalized()
		if is_equal_approx(edge.from.x,edge.to.x):
			dir = Vector2(signf(dir.x),0)
		else:
			dir = Vector2(0,signf(dir.y))
		for pos: Vector2 in [at-dir*0.91,at+dir*0.91]:
			var waypoint := {"p":to_global(Vector3(pos.x,height,pos.y)),"door":null,"outdoor":false}
			if edge.kind=="door":
				waypoint.merge({"tower":self,"floor":index,"key":edge.id})
			steps.append(waypoint)
	_route_step(steps,to)


func tower_door(floor_index: int, key: Variant) -> Node3D:
	if floor_index==0:
		ensure_ground_room()
	var room := ground_room if floor_index==0 else _load_upper_room(floor_index-1)
	return room.get_meta("tower_doors").get(key)


func _tower_landing(flight: Dictionary, top: bool, floor_index: int) -> Vector3:
	if uses_generated_rooms():
		var edge: Vector2 = flight.end if top else flight.start
		var outward: Vector2 = flight.direction
		edge += outward*(0.94 if top else -0.94)
		return Vector3(edge.x,floor_height(floor_index),edge.y)
	var tile: Vector2i = flight.b if top else flight.a
	var center := Tower.point(tile,footprint)
	return Vector3(center.x,floor_height(floor_index),center.y)


func _tower_ramp_point(flight: Dictionary, top: bool, floor_index: int) -> Vector3:
	var center: Vector2 = flight.end if top else flight.start
	var outward: Vector2 = flight.direction
	center += outward*(0.32 if top else -0.32)
	return Vector3(center.x,floor_height(floor_index),center.y)


func _tower_route(from: Vector3, to: Vector3) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var start_inside := pursuit_contains(from)
	var end_inside := pursuit_contains(to)
	var level := floor_for(from) if start_inside else 0
	var target := floor_for(to) if end_inside else 0
	var source := to_local(from)
	var destination := to_local(to)
	var start_balcony := balcony_at(from)
	var end_balcony := balcony_at(to)
	if start_balcony!=null and start_balcony==end_balcony:
		_route_step(steps,destination)
		return steps
	if start_balcony:
		_route_step(steps,start_balcony.position+Vector3.BACK*1.60,start_balcony)
		source = start_balcony.position-Vector3.BACK*1.06
		_route_step(steps,source,start_balcony)
	elif not start_inside and end_inside:
		var door := _entry_for(from)
		var side := signf(door.position.z)
		var corner := _entrance_corner(from,door)
		if corner.is_finite():
			_route_step(steps,corner,null,true)
		var approach := _ground_door_anchor(door,side)
		if absf(source.x-approach.x)>0.55 and absf(source.z-door.position.z)<absf(approach.z-door.position.z):
			_route_step(steps,Vector3(source.x,approach.y,approach.z),null,true)
		_route_step(steps,approach,door,true)
		source = _ground_door_anchor(door,-side)
		_route_step(steps,source,door)
	var active_flight := stair_flight_at(from) if start_inside else -1
	if active_flight>0:
		var flight := tower_flight(active_flight)
		var climb := target>=active_flight
		level = active_flight if climb else active_flight-1
		_route_step(steps,_tower_ramp_point(flight,climb,level),null,false,true)
		source = _tower_landing(flight,climb,level)
		_route_step(steps,source,null,false,true)
	while level!=target:
		var upward := level<target
		var flight := tower_flight(level+1 if upward else level)
		var approach := _tower_landing(flight,not upward,level)
		_tower_walk(steps,source,approach,level)
		_route_step(steps,_tower_ramp_point(flight,not upward,level),null,false,true)
		level += 1 if upward else -1
		_route_step(steps,_tower_ramp_point(flight,upward,level),null,false,true)
		source = _tower_landing(flight,upward,level)
		_route_step(steps,source,null,false,true)
	if end_balcony:
		destination = end_balcony.position-Vector3.BACK*1.06
		_tower_walk(steps,source,destination,target)
		_route_step(steps,destination,end_balcony)
		_route_step(steps,end_balcony.position+Vector3.BACK*1.63,end_balcony)
	elif start_inside and not end_inside:
		var door := _entry_for(to)
		var side := signf(door.position.z)
		_tower_walk(steps,source,_ground_door_anchor(door,-side),0)
		_route_step(steps,_ground_door_anchor(door,-side),door)
		_route_step(steps,_ground_door_anchor(door,side),door,true)
		var corner := _entrance_corner(to,door)
		if corner.is_finite():
			_route_step(steps,corner,null,true)
	elif start_inside or end_inside:
		_tower_walk(steps,source,destination,target)
	_route_step(steps,destination if not end_balcony else to_local(to),null,not end_inside)
	return steps


func _tower_slab(flight: Dictionary, y: float) -> void:
	var a: Vector2 = flight.start
	var b: Vector2 = flight.end
	var cut := Rect2(a.min(b), (a-b).abs()).grow(0.0)
	if absf(flight.direction.x)>0.5:
		cut.position.y -= STAIR_WIDTH*0.5
		cut.size.y = STAIR_WIDTH
	else:
		cut.position.x -= STAIR_WIDTH*0.5
		cut.size.x = STAIR_WIDTH
	var half := footprint/2
	for area in [
		Rect2(-half.x,-half.y,cut.position.x+half.x,footprint.y),
		Rect2(cut.end.x,-half.y,half.x-cut.end.x,footprint.y),
		Rect2(cut.position.x,-half.y,cut.size.x,cut.position.y+half.y),
		Rect2(cut.position.x,cut.end.y,cut.size.x,half.y-cut.end.y)]:
		_slabs(area.position.x,area.end.x,area.position.y,area.end.y,y-0.09,0.18)


func _tower_stairs(flight: Dictionary, lower: float, upper: float) -> void:
	var a: Vector2 = flight.start
	var b: Vector2 = flight.end
	var dir := a.direction_to(b)
	var length := a.distance_to(b)
	var flat := Basis.looking_at(Vector3(dir.x,0,dir.y))
	var rise := upper-lower
	var steps := ceili(rise/0.18)
	for i in steps:
		var p := a.lerp(b,(i+0.5)/steps)
		var at := Vector3(p.x,lower+(i+1)*rise/steps-0.085,p.y)
		pieces.append(Transform3D(flat*Basis.from_scale(Vector3(STAIR_WIDTH,0.17,length/steps+0.015)),at))
		colors.append(Color("#aa9279"))
	var slope := flat*Basis(Vector3.RIGHT,atan2(rise,length))
	var middle := (a+b)*0.5
	var surface := Vector3(middle.x,(lower+upper)/2,middle.y)
	_solid(Transform3D(slope,surface-slope.y*0.08),Vector3(STAIR_WIDTH,0.16,Vector2(length,rise).length()))


## Eingerichtete Etagen bleiben nach dem letzten Besuch noch eine Weile stehen: Ein Trupp im
## Treppenhaus hat sie sonst ständig neu aufgebaut (mehrere Millisekunden je Etage).
const ROOM_LINGER := 15000
const ROOM_LIMIT := 14
var _room_used := {}


## true, solange noch Nachbaretagen auf den Aufbau warten (höchstens eine pro Aufruf).
func update_rooms(visitors: PackedVector3Array) -> bool:
	var wanted := {}
	var built := false
	var waiting := false
	var now := Time.get_ticks_msec()
	for visitor in visitors:
		var p := to_local(visitor)
		if absf(p.x)>footprint.x/2+2.35 or absf(p.z)>footprint.y/2+2.35 or p.y<base_height-1.6:
			continue
		var nearest := clampi(floori((p.y-base_height)/STOREY),0,storeys-1)
		for index in range(maxi(0,nearest-1),mini(storeys,nearest+2)):
			wanted[index] = true
			_room_used[index] = now
			if loaded_rooms.has(index):
				continue
			if index!=nearest and built:
				waiting = true
				continue
			_load_upper_room(index)
			built = true
	var oldest := -1
	for index in loaded_rooms:
		if not wanted.has(index) and (oldest<0 or int(_room_used.get(index,0))<int(_room_used.get(oldest,0))):
			oldest = index
	if oldest>=0 and (loaded_rooms.size()>ROOM_LIMIT or now-int(_room_used.get(oldest,0))>ROOM_LINGER):
		loaded_rooms[oldest].queue_free()
		loaded_rooms.erase(oldest)
	return waiting


func _load_upper_room(index: int) -> Node3D:
	_room_used[index] = Time.get_ticks_msec()
	if not loaded_rooms.has(index):
		var room = _room_shell(0,base_height+index*STOREY)
		room.profile = profile
		room.set_meta("layout_epoch",room_generation())
		if has_meta("stash_tier"):
			room.set_meta("stash_tier",get_meta("stash_tier"))
			room.set_meta("stash_floor",index+1)
		var kind: String = get_meta("kind")
		var interior := preload("res://city_interior.gd").new()
		if get_meta("underground_bar",false) or kind=="casino":
			loaded_rooms[index] = room
			return room
		if uses_generated_rooms():
			interior.furnish_generated(room,generated_floor(index+1),STOREY,layout_seed()+37*(index+1),false)
		elif tower_layout:
			room.set_meta("tower_doors",interior.furnish_tower(room,footprint,tower_floor(index+1),STOREY,layout_seed()+37*(index+1)))
		else:
			var doors: Array[Node3D] = interior.furnish_upper(room,kind,
				-room_size.x/2,_hall_partition(),_stair_lane()-STAIR_WIDTH/2,_plan.floors[index+1],STOREY,layout_seed()+37*(index+1))
			room.set_meta("hall_doors",doors)
		room._batch()
		SimLod.cap_range(room,ROOM_VIEW+maxf(footprint.x,footprint.y)*0.5)
		loaded_rooms[index] = room
	return loaded_rooms[index]


func _room_spans(floor_index: int) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	for spec in _plan.floors[floor_index]:
		spans.append(spec.span)
	return spans


func _stair_lane() -> float:
	return (footprint.x-STAIR_WIDTH)/2*stair_side


# ---------------------------------------------------------------- Umbau des eigenen Hauses (house_plan.gd)

## 1: Treppe rechts wie gebaut, -1: links.
var stair_side := 1
## Eigener Grundriss {Etage: {rooms, walls}}
var custom_floors := {}
var plan_revision := 0
var _core_pieces: Array[Vector2i] = []
var _core_shapes: Array[Vector2i] = []
var _core: StaticBody3D


## Merkt sich, welche Kästen und Kollisionen zu Treppe und Decken gehören.
func _mark_core(begin: bool) -> void:
	var shapes := get_shape_owners().size()
	if begin:
		_core_pieces.append(Vector2i(pieces.size(),pieces.size()))
		_core_shapes.append(Vector2i(shapes,shapes))
	else:
		_core_pieces[-1].y = pieces.size()
		_core_shapes[-1].y = shapes


func can_remodel() -> bool:
	return uses_generated_rooms() and not tower_layout and not has_meta("stash_tier")


func set_custom_plan(plan: Dictionary) -> void:
	var revision := int(plan.get("revision",0)) if player_owned_layout else 0
	if revision==plan_revision or not can_remodel():
		return
	plan_revision = revision
	custom_floors = plan.get("floors",{}) if revision>0 else {}
	_move_stairs(int(plan.get("side",1)) if revision>0 else 1)
	_generated_rooms.clear()
	var upstairs := loaded_rooms.keys()
	for room in loaded_rooms.values():
		remove_child(room)
		room.queue_free()
	loaded_rooms.clear()
	if is_instance_valid(ground_room):
		remove_child(ground_room)
		ground_room.queue_free()
		ground_room = null
		_build_ground_room()
	for index in upstairs:
		_load_upper_room(index)


func _move_stairs(side: int) -> void:
	side = -1 if side<0 else 1
	if side==stair_side or storeys<=0:
		return
	stair_side = side
	# Die gebauten Teile verschwinden bzw. kommen zurück, die neuen liegen in einem eigenen Körper.
	var visual: MultiMeshInstance3D = get_meta("exterior_visual")
	if not has_meta("core_poses"):
		var poses := {}
		for span in _core_pieces:
			for i in range(span.x,span.y):
				poses[i] = visual.multimesh.get_instance_transform(i)
		set_meta("core_poses",poses)
	var poses: Dictionary = get_meta("core_poses")
	for i: int in poses:
		visual.multimesh.set_instance_transform(i,poses[i] if side>0 else Transform3D(Basis.from_scale(Vector3.ONE*0.0001),Vector3(0,-40,0)))
	var owners := get_shape_owners()
	for span in _core_shapes:
		for i in range(span.x,mini(span.y,owners.size())):
			shape_owner_set_disabled(owners[i],side<0)
	if is_instance_valid(_core):
		remove_child(_core)
		_core.queue_free()
		_core = null
	if side>0:
		return
	_core = _room_shell(0,0)
	_core.footprint = footprint
	var lane := _stair_lane()
	var run := stair_run()
	var landing := (footprint.y-run)*0.5
	for level in storeys:
		var y := base_height+level*STOREY
		_core._stairs(lane,0.08 if level==0 else y-STOREY,y)
		for section in [Rect2(-footprint.x*0.5+STAIR_WIDTH,-footprint.y*0.5,footprint.x-STAIR_WIDTH,footprint.y)]:
			var center: Vector2 = section.get_center()
			_core._box(Vector3(center.x,y-0.09,center.y),Vector3(section.size.x,0.18,section.size.y),TRIM,true)
		for end in [-1,1]:
			var strip := Rect2(-footprint.x*0.5,run*0.5 if end>0 else -footprint.y*0.5,STAIR_WIDTH,landing)
			for section in [strip]:
				var center: Vector2 = section.get_center()
				_core._box(Vector3(center.x,y-0.09,center.y),Vector3(section.size.x,0.18,section.size.y),TRIM,true)
		_core._box(Vector3(-footprint.x*0.5+STAIR_WIDTH,y+0.48,0),Vector3(0.11,0.96,run),_wall_color,true)
	_core._batch(110.0)


func stair_run() -> float:
	return minf(RUN,footprint.y-2.38)


func _hall_partition() -> float:
	return footprint.x/2-STAIR_WIDTH-2.55


func _floor_passage(steps: Array[Dictionary], from: Vector3, to: Vector3, floor_index: int) -> void:
	if floor_index==0 and has_meta("stash_tier"):
		var wall_z := footprint.y*preload("res://stash_interior.gd").GROW_WALL_FRACTION
		var gate := Vector3(-STAIR_WIDTH*0.5 if storeys>0 else 0.0,floor_height(0),wall_z)
		if (from.z-wall_z)*(to.z-wall_z)<0.0:
			_route_step(steps,gate+Vector3.BACK*signf(from.z-wall_z)*0.85)
			_route_step(steps,gate+Vector3.BACK*signf(to.z-wall_z)*0.85)
		return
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
	# Säle wie im Casino haben keine Flurtüren: dort geht es geradeaus.
	if not _load_upper_room(floor_index-1).has_meta("hall_doors"):
		return
	if origin >= 0:
		var door_z: float = _plan.floors[floor_index][origin].door
		var room := _load_upper_room(floor_index-1)
		var door: Node3D = room.get_meta("hall_doors")[origin]
		_route_step(steps,Vector3(partition-door.doorway_width-0.31,y,door_z),door)
		_route_step(steps,Vector3(hall,y,door_z),door)
	if destination >= 0:
		var door_z: float = _plan.floors[floor_index][destination].door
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
	return rear_door if is_instance_valid(rear_door) and (here.z < 0.0 or not is_instance_valid(front_door)) else front_door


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
	if tower_layout:
		for index in range(maxi(1,floor_for(at)-1),mini(storeys,floor_for(at)+2)+1):
			var flight := tower_flight(index)
			var point := Vector2(local.x,local.z)
			var delta: Vector2 = flight.end-flight.start
			var ratio := (point-Vector2(flight.start)).dot(delta)/delta.length_squared()
			if ratio>0.02 and ratio<0.98 and point.distance_to(Vector2(flight.start)+delta*ratio)<STAIR_WIDTH*0.5 and absf(local.y-lerpf(floor_height(index-1),floor_height(index),ratio))<0.48:
				return index
		return -1
	var run := stair_run()
	if absf(local.x-_stair_lane())>STAIR_WIDTH*0.49 or absf(local.z)>=run/2-0.18:
		return -1
	var along := 0.5-local.z/run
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
	return ground_height>0.0 and (inside_footprint(at,0.12) or balcony_at(at)!=null)


func pursuit_route(from: Vector3, to: Vector3) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	if ground_height<=0.0 or _plan.is_empty():
		steps.append({"p":to,"door":null,"outdoor":true})
		return steps
	if tower_layout or uses_generated_rooms():
		return _tower_route(from,to)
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
	var landing: float = _plan.landing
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
	elif start_inside and source.x*stair_side>absf(lane)-STAIR_WIDTH*0.5-0.20 and absf(source.z)>stair_run()/2-0.45:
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
	if kind not in ["market","bank","guns","clothing","hospital","firehouse"] and not uses_generated_rooms():
		_box(Vector3(-w*0.22,0.58,-d*0.23),Vector3(w*0.34,1.16,1.05),accent,true)
	match kind:
		"bank", "police":
			_box(Vector3(0,3.28,front+1.5),Vector3(w+0.6,0.34,3.4),TRIM,true)
			for side in [-1,1]:
				_box(Vector3(side*(w/2-0.9),1.58,front+2.65),Vector3(0.55,3.16,0.55),TRIM,true)
			if kind == "police":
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
			if has_meta("forecourt"):
				# Preistafel an der Straße.
				_box(Vector3(w*0.5+2.4,1.6,front+12.0),Vector3(0.24,3.2,0.24),DARK,true)
				_box(Vector3(w*0.5+2.4,4.1,front+12.0),Vector3(2.0,1.9,0.26),accent,true)
				for face in [0.0,PI]:
					var board := Label3D.new()
					board.text = ("石油 GAS" if japan else "MILEPOST")+"\nSuper 1,89\nDiesel 1,74"
					board.font_size = 48
					board.pixel_size = 0.0068
					board.modulate = Color("#fff4dc")
					board.outline_size = 0
					board.line_spacing = -4.0
					board.position = Vector3(w*0.5+2.4,4.1,front+12.0+(0.14 if face==0.0 else -0.14))
					board.rotation.y = face
					board.visibility_range_end = 70.0
					add_child(board)


func _batch(draw_distance := 0.0) -> MultiMeshInstance3D:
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
	exterior.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(exterior)
	pieces.clear()
	colors.clear()
	return exterior
