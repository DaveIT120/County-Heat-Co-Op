extends AnimatableBody3D

const Props := preload("res://prop_mesh.gd")
const COACH_STEP := 18.3
const COACH_SEATS := 12
const PASSENGER_ROWS := [0,1,3,4,6,7]
const COMPANION_ROWS := [-6.0,-4.88,-3.76,2.32,5.56]
const DOOR_WIDTH := 1.50
const DECK := 0.53
const DOOR_TOP := 2.58
var kind := "bus"
var line_name := ""
var map_color := Color("#397fc8")
var length_m := 11.8
var door_offset := 2.45
var doors_open := false
var coaches: Array[Node3D] = []
var solid := true
var _doors: Array[Node3D] = []
var _door_amount := 0.0
var _door_collider: CollisionShape3D
var _coach_width := 2.55
## Länge nur dieses Wagens; length_m meint beim vordersten Wagen den ganzen Zug.
var _cabin_length := 11.8


func build(service: String, tint := Color.TRANSPARENT, consist := 0) -> void:
	kind = service
	var count := clampi(consist,7,9) if kind=="express" else clampi(consist,3,4) if kind=="regional" else 1
	var cabin_length := 17.5 if count>1 else 19.0 if kind=="tram" else 11.8
	map_color = tint if tint.a>0.0 else Color("#356db6") if kind=="tram" else Color("#267c92")
	_build_coach(kind,cabin_length,map_color,[1.0] if count>1 else [-1.0,1.0],count==1)
	length_m = cabin_length + (count-1)*COACH_STEP + (7.4 if kind=="express" else 0.0)
	coaches.append(self)
	for index in range(1,count):
		var coach: AnimatableBody3D = get_script().new()
		coach.name = "Wagon%d" % (index+1)
		add_child(coach)
		coach._build_coach(kind,cabin_length,map_color,[-1.0] if index==count-1 else [],index==count-1)
		coaches.append(coach)


func _build_coach(service: String, cabin_length: float, tint: Color, ends: Array, driver_cab: bool) -> void:
	kind = service
	length_m = cabin_length
	_cabin_length = cabin_length
	var rail := service in ["regional","express"]
	var roof := 3.14 if rail else 2.93 if kind=="tram" else 2.83
	_coach_width = 2.78 if rail else 2.55
	var width := _coach_width
	var paint := Props.material("#dce4e8" if kind in ["bus","express"] else tint.to_html())
	var trim := Props.material("#263944")
	var glass := Props.material("#82b3c9",0.05,0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.32
	var light := Props.material("#fff2c9")
	var seats := Props.material("#a48669")
	var stripe := Props.material(tint.to_html())
	collision_mask = 0
	sync_to_physics = false
	add_to_group("transit_vehicle")
	_shell(Vector3(width,0.25,cabin_length),Vector3(0,DECK-0.125,0),paint)
	_shell(Vector3(width,0.24,cabin_length),Vector3(0,roof-0.12,0),paint)
	for side in [-1.0,1.0]:
		var x := float(side)*width*0.5
		if side<0.0:
			_window_wall(x,-cabin_length*0.5,cabin_length*0.5,roof,paint,trim,glass,stripe)
		else:
			var start := -door_offset-DOOR_WIDTH*0.5
			var finish := -door_offset+DOOR_WIDTH*0.5
			_window_wall(x,-cabin_length*0.5,start,roof,paint,trim,glass,stripe)
			_window_wall(x,finish,cabin_length*0.5,roof,paint,trim,glass,stripe)
			_shell(Vector3(0.13,roof-DOOR_TOP,DOOR_WIDTH),Vector3(x,(roof+DOOR_TOP)*0.5,-door_offset),paint)
			_build_doors(x,paint,glass,trim)
		for row in (8 if rail else 4):
			var z := _seat_row(row)
			Props.box(self,Vector3(0.53,0.12,0.49),Vector3(float(side)*0.82,0.79,z),seats)
			Props.box(self,Vector3(0.53,0.47,0.11),Vector3(float(side)*0.82,1.06,z+0.22),seats)
		if rail:
			for z in COMPANION_ROWS.slice(0,3):
				Props.box(self,Vector3(0.53,0.12,0.49),Vector3(float(side)*0.82,0.79,z),seats)
				Props.box(self,Vector3(0.53,0.47,0.11),Vector3(float(side)*0.82,1.06,z+0.22),seats)
		for offset in ([-0.37,-0.27,0.27,0.37] if rail else [-0.31,0.31]):
			var wheel := Props.cylinder(self,0.38,0.21,Vector3(float(side)*1.10,0.39,float(offset)*cabin_length),trim)
			wheel.rotation.z = PI*0.5
	for end in [-1.0,1.0]:
		var z := float(end)*cabin_length*0.5
		_end_wall(z,roof,paint,glass,end in ends and kind!="express")
		if rail and end not in ends:
			Props.box(self,Vector3(0.65,0.24,0.96),Vector3(0,0.46,z+float(end)*0.35),trim)
	if kind=="express":
		_express_cabs(width,cabin_length,roof,paint,stripe,trim,light,ends)
	elif kind=="regional":
		_regional_cabs(width,roof,paint,glass,light,ends)
	elif kind=="tram":
		for side in [-1.0,1.0]:
			var stem := Props.box(self,Vector3(0.055,0.79,0.06),Vector3(float(side)*0.27,roof+0.38,0),trim)
			stem.rotation.z = float(side)*0.67
		Props.box(self,Vector3(0.98,0.06,0.12),Vector3(0,roof+0.72,0),trim)
	if driver_cab:
		var driver := preload("res://crew_model.gd").new()
		driver.npc_render = true
		add_child(driver)
		var looks := preload("res://county_profiles.gd").appearance(hash(["transit_driver", name]))
		looks["detail_seed"] = absi(hash(["transit_face", name]))
		driver.build(Color("#325361"),false,"",looks)
		driver.position = Vector3(-0.74,0.89,-cabin_length*0.41)
		driver.animate(0.05,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0)
	Props.compact_boxes(self)
	const Merge := preload("res://static_merge.gd")
	Merge.plain(self,_doors,1000.0,true)
	for panel in _doors:
		Merge.plain(panel,[],1000.0,true)
	_update_own_doors(1.0)


## Nur nahe Wagen stehen in der Physik (county_transit.gd, SOLID_RANGE). Alle anderen sind komplett
## herausgenommen und kosten dort nichts, egal wie weit sie fahren oder springen.
func set_solid(value: bool) -> void:
	if solid==value or not is_inside_tree():
		return
	solid = value
	collision_layer = 1 if solid else 0
	if not solid:
		PhysicsServer3D.body_set_space(get_rid(),RID())
		return
	PhysicsServer3D.body_set_mode(get_rid(),PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(get_rid(),get_world_3d().space)
	settle()


## Lage ohne Physik-Weg übernehmen: Als statischer Körper gilt sie sofort, danach fährt er wieder.
func settle() -> void:
	if not solid:
		return
	force_update_transform()
	PhysicsServer3D.body_set_mode(get_rid(),PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,global_transform)
	PhysicsServer3D.body_set_mode(get_rid(),PhysicsServer3D.BODY_MODE_KINEMATIC)


## Abstand von einem Punkt zur Außenhaut dieses Wagens (0 = drinnen).
func gap_to(at: Vector3) -> float:
	var local := global_transform.affine_inverse()*at
	var nose := 3.7 if kind=="express" else 0.0
	return Vector3(maxf(0.0,absf(local.x)-_coach_width*0.5),maxf(0.0,maxf(-local.y,local.y-3.2)),
		maxf(0.0,absf(local.z)-_cabin_length*0.5-nose)).length()


func _shell(size: Vector3, at: Vector3, material: Material) -> void:
	Props.box(self,size,at,material)
	Props.solid_box(self,size,at)


func _window_wall(x: float, start: float, finish: float, roof: float, paint: Material, trim: Material, glass: Material, stripe: Material) -> void:
	var size := finish-start
	var center := (start+finish)*0.5
	var sill := 1.15 if kind in ["regional","express"] else 1.10
	var lintel := 2.28 if kind=="regional" else 2.37
	_shell(Vector3(0.13,sill-DECK,size),Vector3(x,(sill+DECK)*0.5,center),paint)
	_shell(Vector3(0.13,roof-lintel,size),Vector3(x,(roof+lintel)*0.5,center),paint)
	Props.box(self,Vector3(0.025,0.095,size),Vector3(x+signf(x)*0.072,0.88,center),stripe)
	var count := maxi(1,roundi(size/1.82))
	var spacing := size/count
	for pane in count:
		var z := start+(pane+0.5)*spacing
		var frame := 0.22 if kind in ["regional","express"] else 0.12
		for edge in [-1.0,1.0]:
			Props.box(self,Vector3(0.13,lintel-sill,frame*0.5),
				Vector3(x,(sill+lintel)*0.5,z+float(edge)*(spacing*0.5-frame*0.25)),trim)
		Props.box(self,Vector3(0.08,lintel-sill,spacing-frame),Vector3(x,(sill+lintel)*0.5,z),glass)
	Props.solid_box(self,Vector3(0.13,lintel-sill,size),Vector3(x,(sill+lintel)*0.5,center))


func _end_wall(z: float, roof: float, paint: Material, glass: Material, windowed: bool) -> void:
	var width := _coach_width
	if not windowed:
		_shell(Vector3(width,roof-DECK,0.13),Vector3(0,(roof+DECK)*0.5,z),paint)
		return
	_shell(Vector3(width,0.73,0.13),Vector3(0,DECK+0.365,z),paint)
	_shell(Vector3(width,roof-2.41,0.13),Vector3(0,(roof+2.41)*0.5,z),paint)
	_shell(Vector3(width-0.48,1.15,0.11),Vector3(0,1.835,z),glass)
	for side in [-1.0,1.0]:
		_shell(Vector3(0.24,1.15,0.13),Vector3(float(side)*(width*0.5-0.12),1.835,z),paint)


func _build_doors(x: float, paint: Material, glass: Material, trim: Material) -> void:
	var half := DOOR_WIDTH*0.5
	_door_collider = Props.solid_box(self,Vector3(0.18,DOOR_TOP-DECK,DOOR_WIDTH),Vector3(x,(DECK+DOOR_TOP)*0.5,-door_offset))
	for i in 2:
		var panel := Node3D.new()
		add_child(panel)
		_doors.append(panel)
		Props.box(panel,Vector3(0.13,0.69,half+0.012),Vector3(0,DECK+0.345,0),paint)
		Props.box(panel,Vector3(0.13,0.23,half+0.012),Vector3(0,DOOR_TOP-0.115,0),paint)
		Props.box(panel,Vector3(0.10,DOOR_TOP-DECK-0.92,half+0.012),Vector3(0,1.785,0),glass)
		for side in [-1.0,1.0]:
			Props.box(panel,Vector3(0.15,DOOR_TOP-DECK,0.045),Vector3(0,(DECK+DOOR_TOP)*0.5,float(side)*(half*0.5-0.02)),trim)

func _express_cabs(width: float, body_length: float, roof: float, paint: Material, stripe: Material, glass: Material, light: Material, ends: Array) -> void:
	for direction in ends:
		var shoulder := body_length*0.5
		for band in [[0.0,1.18,1.0,roof-0.29],[1.18,0.98,0.81,2.4],[2.16,0.83,0.58,1.77],[2.99,0.71,0.32,1.19]]:
			var span := float(band[1])
			var cab_width := width*float(band[2])
			var top := float(band[3])
			var z := float(direction)*(shoulder+float(band[0])+span*0.5)
			var box := Vector3(cab_width,top-0.32,span+0.01)
			var at := Vector3(0,(top+0.32)*0.5,z)
			Props.box(self,box,at,paint)
			Props.solid_box(self,box,at)
			for side in [-1.0,1.0]:
				Props.box(self,Vector3(0.032,0.12,span),Vector3(side*cab_width*0.5,0.83,z),stripe)
		var shield := Props.box(self,Vector3(width*0.74,0.10,1.43),Vector3(0,2.65,direction*(shoulder+1.17)),glass)
		shield.rotation.x = direction*0.49
		for side in [-1.0,1.0]:
			Props.box(self,Vector3(0.25,0.16,0.04),Vector3(side*0.25,0.95,direction*length_m*0.5),light)


func _regional_cabs(width: float, roof: float, paint: Material, glass: Material, light: Material, ends: Array) -> void:
	var skirt := Props.material("#70808b")
	Props.box(self,Vector3(width-0.22,0.26,length_m-0.48),Vector3(0,0.34,0),skirt)
	Props.box(self,Vector3(width*0.63,0.19,length_m*0.58),Vector3(0,roof+0.165,0),skirt)
	for direction in ends:
		var z := float(direction)*length_m*0.5
		Props.box(self,Vector3(width-0.07,0.26,0.22),Vector3(0,roof-0.25,z),paint)
		Props.box(self,Vector3(width*0.79,0.91,0.058),Vector3(0,2.12,z+direction*0.13),glass)
		Props.box(self,Vector3(width*0.48,0.16,0.06),Vector3(0,2.73,z+direction*0.13),glass)
		Props.box(self,Vector3(width*0.75,0.28,0.15),Vector3(0,0.44,z+direction*0.12),skirt)
		for side in [-1.0,1.0]:
			Props.box(self,Vector3(0.31,0.16,0.045),Vector3(side*0.86,0.95,z+direction*0.13),light)



func update_doors(delta: float) -> void:
	for coach in coaches:
		coach.doors_open = doors_open
		coach._update_own_doors(delta)


var _door_shown := -1.0


func _update_own_doors(delta: float) -> void:
	var goal := 1.0 if doors_open else 0.0
	if _door_amount==goal and _door_shown==goal:
		return
	_door_amount = move_toward(_door_amount,goal,delta*2.2)
	_door_shown = _door_amount
	var open := _door_amount>=0.985
	if _door_collider.disabled != open:
		_door_collider.set_deferred("disabled",open)
	for index in _doors.size():
		var side := -1.0 if index==0 else 1.0
		_doors[index].position = Vector3(_coach_width*0.5+0.13*_door_amount,0,-door_offset+side*DOOR_WIDTH*(0.25+0.5*_door_amount))


func boarding_open() -> bool:
	return doors_open and _door_amount>=0.985


func boarding_point(wagon := 0) -> Vector3:
	return coaches[wagon].to_global(Vector3(_coach_width*0.5+1.35,0,-door_offset))


func _seat_row(row: int) -> float:
	return 0.16+float(row)*1.08


func seat(index: int) -> Vector3:
	var per_coach := COACH_SEATS if kind in ["regional","express"] else 8
	var coach := index/per_coach
	var row := (index%per_coach)/2
	if kind in ["regional","express"]:
		row = PASSENGER_ROWS[row]
	return coaches[coach].to_global(Vector3(-0.82 if index%2==0 else 0.82,0.89,_seat_row(row)))


func seat_heading(index: int) -> float:
	var per_coach := COACH_SEATS if kind in ["regional","express"] else 8
	return coaches[index/per_coach].global_basis.get_euler().y


func coach_offset(index: int) -> float:
	return (float(index)-float(coaches.size()-1)*0.5)*COACH_STEP


func companion_seat(index: int) -> Vector3:
	return Vector3(-0.82 if index%2==0 else 0.82,0.89,COMPANION_ROWS[index/2])


func wagon_for_seat(index: int) -> int:
	return index/COACH_SEATS if kind in ["regional","express"] else 0


func nearest_door(at: Vector3) -> int:
	var closest := 0
	var distance := INF
	for index in coaches.size():
		var gap := boarding_point(index).distance_squared_to(at)
		if gap<distance:
			distance = gap
			closest = index
	return closest


func companion_capacity() -> int:
	return COMPANION_ROWS.size()*2
