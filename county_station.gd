extends StaticBody3D

const Props := preload("res://prop_mesh.gd")
const LEVEL := -12.8
const SITE := Rect2(15,-57,28,67)
const NORTH_PLAZA := Rect2(15,-68.5,28,11.5)
const PLAZA := Rect2(15,9.5,29.3,18.3)
const UPPER := Rect2(-17,-12,105,9)
const UPPER_HEIGHT := 5.85
const SOUTH_CUT := Rect2(38.1,-6.2,4.6,31.7)
const SOUTH_TOP := Vector3(40.4,0.30,24.8)
const SOUTH_BOTTOM := Vector3(40.4,-7.45,-5.45)
const ENTRY := Rect2(32,-37,5,39)
const HALL := Rect2(-100,-73,206,89)
const LOWER := -7.45
const PLATFORM := LEVEL+0.29
const PASSAGE_X := 47.0
const STAIR_TOP := Vector3(34.5,0.30,1.4)
const STAIR_BOTTOM := Vector3(34.5,LOWER,-35.6)
const LOBBY := 0.30
var services: Array[Dictionary] = []
var waiting_seats := PackedVector3Array()
var upper_stairs: Array[Dictionary] = []
var sliding_doors: Array[Node3D] = []
var _concrete := Props.material("#737e86")
var _tile := ShaderMaterial.new()
var _steel := Props.material("#344b58",0.6)
var _light := Props.material("#e6d993")
var _portal_lights := Props.material("#fff0ba")
var _land: Node3D


func build_hall(land: Node3D) -> void:
	_land = land
	_tile.shader = preload("res://county_station_floor.gdshader")
	_portal_lights.emission_enabled = true
	_portal_lights.emission = Color("#eed9a3")
	land.register_parking_cut(Transform3D.IDENTITY,ENTRY)
	land.register_parking_cut(Transform3D.IDENTITY,SOUTH_CUT)
	_dome()
	_concourse()
	_platforms()
	_access()
	_upper_deck()
	var definitions := [
		["RE 1","Regionalzug Nord","regional",Vector2(50,-2033),Vector2(-70,-535),Color("#2874c1")],
		["RE 4","Regionalzug Nordost","regional",Vector2(1920,-1520),Vector2(746,-531),Color("#26798c")],
		["ICE 1","Schnellzug West","express",Vector2(-2020,-670),Vector2(-915,-303),Color("#b34350")],
		["ICE 2","Schnellzug Ost","express",Vector2(2020,710),Vector2(776,170),Color("#cf7046")],
		["RE 3","Regionalzug Südwest","regional",Vector2(-1950,1500),Vector2(-690,540),Color("#7f54b9")],
		["RE 2","Regionalzug Kurogane","regional",Vector2(230,2012),Vector2(100,575),Color("#378057")]
	]
	for i in definitions.size():
		_track(i,definitions[i])
	Props.compact_boxes(self)
	preload("res://static_merge.gd").plain(self,sliding_doors,96.0,true)
	preload("res://static_merge.gd").merge(self,sliding_doors)


func _dome() -> void:
	var glass := Props.material("#abc8d4",0.15,0.27)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.26
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glazing := SurfaceTool.new()
	glazing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rib in range(7):
		var z := lerpf(SITE.position.y,SITE.end.y,float(rib)/6.0)
		var next_z := z + SITE.size.y/6.0
		for step in 18:
			var a := _arch(z,step*PI/18.0)
			var b := _arch(z,(step+1)*PI/18.0)
			_beam(a,b,0.17,_steel)
			if rib < 6:
				_quad(glazing,a,Vector3(a.x,a.y,next_z),b,Vector3(b.x,b.y,next_z))
	_mesh(glazing,glass,"GlassDome",true)
	for x in [SITE.position.x,SITE.end.x]:
		_glass_side(x,glass)
	_glass_gable(SITE.position.y,29.0,glass)
	_glass_gable(SITE.end.y,28.0,glass)
	_placard("HAUPTBAHNHOF",Vector3(28,3.8,10.0),3.7)


func _glass_side(x: float,glass: Material) -> void:
	for section in [[SITE.position.y,-51.0],[-51.0,-29.0],[-29.0,UPPER.position.y],
			[UPPER.position.y,UPPER.end.y],[UPPER.end.y,SITE.end.y]]:
		var z0 := float(section[0])
		var z1 := float(section[1])
		var cuts := [[LOBBY,15.42]]
		if z0==-51.0:
			cuts = [[LOBBY,9.88],[14.5,15.42]]
		elif z0==UPPER.position.y:
			cuts = [[LOBBY,UPPER_HEIGHT-0.18],[UPPER_HEIGHT+3.15,15.42]]
		for section_height in cuts:
			var bottom := float(section_height[0])
			var top := float(section_height[1])
			_slab(Vector3(x,(bottom+top)*0.5,(z0+z1)*0.5),Vector3(0.13,top-bottom,z1-z0),glass)
		if z0!=-51.0 and z0!=UPPER.position.y:
			_slab(Vector3(x,7.9,z0),Vector3(0.32,15.16,0.32),_steel)


func _glass_gable(z: float,door_x: float,glass: Material) -> void:
	var start := SITE.position.x
	var end := SITE.end.x
	for section in [[start,door_x-2.0],[door_x+2.0,end]]:
		var x := float(section[0]+section[1])*0.5
		_slab(Vector3(x,(15.4+LOBBY)*0.5,z),Vector3(float(section[1]-section[0]),15.4-LOBBY,0.13),glass)
	_slab(Vector3(door_x,9.15,z),Vector3(4.0,12.5,0.14),glass)
	_sliding_door(Vector3(door_x,LOBBY,z),4.0,glass)
	var gable := SurfaceTool.new()
	gable.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in 18:
		var a := _arch(z,step*PI/18.0)
		var b := _arch(z,(step+1)*PI/18.0)
		_quad(gable,Vector3(a.x,15.4,z),a,Vector3(b.x,15.4,z),b)
	_mesh(gable,glass,"GlassGable",true)


func _sliding_door(at: Vector3,width: float,glass: Material) -> void:
	var door := SlidingDoor.new()
	door.position = at
	add_child(door,true)
	door.player_root = _land.get_parent().get_node("Players")
	door.build(width,glass,_steel)
	sliding_doors.append(door)

func _arch(z: float, angle: float) -> Vector3:
	return Vector3(SITE.get_center().x+cos(angle)*SITE.size.x*0.5,15.4+sin(angle)*9.1,z)


func _concourse() -> void:
	_floor_around(SITE,[ENTRY,SOUTH_CUT],LOBBY)
	_floor_rect(NORTH_PLAZA,LOBBY,0.33)
	_floor_around(PLAZA,[SOUTH_CUT],LOBBY)
	_north_parking()
	_south_pavilion()
	for x in [ENTRY.position.x,ENTRY.end.x]:
		_guard(Vector3(x,LOBBY,ENTRY.position.y),Vector3(x,LOBBY,ENTRY.end.y))
	_guard(Vector3(ENTRY.position.x,LOBBY,ENTRY.position.y),Vector3(ENTRY.end.x,LOBBY,ENTRY.position.y))
	_placard("Gleise 1–6 ↓",Vector3(34.5,2.1,2.0),2.02)
	for i in 8:
		var at := Vector3(20.8,LOBBY,-55.0+i*7.8)
		_waiting_bench(at)
	for x in [SOUTH_CUT.position.x,SOUTH_CUT.end.x]:
		_guard(Vector3(x,LOBBY,SOUTH_CUT.position.y),Vector3(x,LOBBY,10.0))
	_guard(Vector3(SOUTH_CUT.position.x,LOBBY,SOUTH_CUT.position.y),Vector3(SOUTH_CUT.end.x,LOBBY,SOUTH_CUT.position.y))
	for stall in [[-34.0,"Cafe"],[-26.0,"Kiosk"],[-18.0,"Backwaren"]]:
		var desk := Vector3(25.0,LOBBY,float(stall[0]))
		_slab(desk+Vector3.UP*0.49,Vector3(3.0,0.98,1.8),_steel)
		_placard(stall[1],desk+Vector3(0,1.08,0.93),1.65)
	var kiosk := Vector3(39.8,LOBBY,-46.0)
	_slab(kiosk+Vector3.UP*0.48,Vector3(4.0,0.96,2.1),_steel)
	_placard("Fahrkarten / Info",kiosk+Vector3(0,0.71,1.10),1.85)


func _north_parking() -> void:
	var asphalt := Props.material("#50595b")
	for block in [[16.0,23.2],[24.3,32.7],[33.8,42.0]]:
		var start := float(block[0])
		var end := float(block[1])
		_slab(Vector3((start+end)*0.5,LOBBY+0.006,-65.1),Vector3(end-start,0.012,5.0),asphalt)
		var taxi := start>20.0 and start<30.0
		for i in range(1,4):
			var x := lerpf(start,end,float(i)/4.0)
			Props.box(self,Vector3(0.055,0.014,2.4),Vector3(x,LOBBY+0.02,-65.2),_light)
		_placard("Taxi · Kurzzeit" if taxi else "P",Vector3((start+end)*0.5,1.08,-62.45),1.2)


func _south_pavilion() -> void:
	var glass := Props.material("#82b4c6")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.39
	var cut_end := SOUTH_CUT.end.y
	_slab(Vector3(SOUTH_TOP.x,2.98,18.2),Vector3(5.2,0.20,15.4),_steel)
	for x in [SOUTH_TOP.x-2.6,SOUTH_TOP.x+2.6]:
		_slab(Vector3(x,1.58,18.2),Vector3(0.18,2.71,15.4),glass)
	_sliding_door(Vector3(SOUTH_TOP.x,LOBBY,cut_end+0.10),4.72,glass)
	_placard("Gleise 1–6",Vector3(SOUTH_TOP.x,3.08,cut_end+0.2),2.1)


func _waiting_bench(at: Vector3) -> void:
	_slab(at+Vector3.UP*0.43,Vector3(2.40,0.12,0.56),_light)
	_slab(at+Vector3(0,0.72,0.25),Vector3(2.40,0.46,0.09),_steel)
	for side in [-1,1]:
		_slab(at+Vector3(side*0.96,0.22,0),Vector3(0.11,0.45,0.42),_steel)
	waiting_seats.append(at+Vector3(0,0.02,0.0))


func _floor_rect(rect: Rect2, top: float, thickness: float) -> void:
	var mid := rect.get_center()
	_slab(Vector3(mid.x,top-thickness*0.5,mid.y),Vector3(rect.size.x,thickness,rect.size.y),_tile)


func _guard(from: Vector3, to: Vector3) -> void:
	var raised := Vector3.UP*0.56
	_beam(from+raised,to+raised,0.13,_steel,1.10,true)
	_beam(from+Vector3.UP*1.13,to+Vector3.UP*1.13,0.15,_light)


func _platforms() -> void:
	_floor_rect(HALL,LEVEL,0.72)
	_floor_around(HALL,[ENTRY,SOUTH_CUT],-0.29)
	_slab(Vector3(HALL.get_center().x,(LEVEL-0.29)*0.5,HALL.position.y),Vector3(HALL.size.x,absf(LEVEL+0.29),0.38))
	for section in [[HALL.position.x,SOUTH_CUT.position.x],[SOUTH_CUT.end.x,HALL.end.x]]:
		var center := float(section[0]+section[1])*0.5
		_slab(Vector3(center,(LEVEL-0.29)*0.5,HALL.end.y),Vector3(float(section[1]-section[0]),absf(LEVEL+0.29),0.38))
	_slab(Vector3(SOUTH_TOP.x,LEVEL+2.0,HALL.end.y),Vector3(SOUTH_CUT.size.x,4.0,0.38))
	_end_wall(HALL.position.x,-1)
	_end_wall(HALL.end.x,1)
	for i in 6:
		var z := track_z(i)
		var edge := z+platform_side(i)*3.45
		_slab(Vector3(HALL.get_center().x,LEVEL+0.125,edge),Vector3(HALL.size.x-1.0,0.25,4.0),_tile)
		Props.box(self,Vector3(HALL.size.x-1.0,0.025,0.12),Vector3(HALL.get_center().x,LEVEL+0.264,z+platform_side(i)*1.57),_light)
		for x in [-42.0,8.0,63.0]:
			_platform_sign(i,Vector3(x,LEVEL+0.25,edge+1.12*platform_side(i)))
			var light := OmniLight3D.new()
			light.position = Vector3(x,LEVEL+3.9,edge)
			light.omni_range = 19.0
			light.light_energy = 1.18
			light.light_color = Color("#d0e7f2")
			light.distance_fade_enabled = true
			light.distance_fade_begin = 20.0
			light.distance_fade_length = 14.0
			add_child(light)


func _end_wall(x: float,side: int) -> void:
	var ranges: Array[Vector2] = []
	for i in 6:
		if track_side(i)==side:
			ranges.append(Vector2(track_z(i)-3.60,track_z(i)+3.60))
	var from := HALL.position.y
	for opening in ranges:
		_wall_section(x,from,opening.x,LEVEL,-0.29)
		_wall_section(x,opening.x,opening.y,LEVEL+5.27,-0.29)
		from = opening.y
	_wall_section(x,from,HALL.end.y,LEVEL,-0.29)


func _wall_section(x: float,start: float,end: float,bottom: float,top: float) -> void:
	if end > start:
		_slab(Vector3(x,(bottom+top)*0.5,(start+end)*0.5),Vector3(0.55,top-bottom,end-start))


func _access() -> void:
	_stair_flight(STAIR_TOP,STAIR_BOTTOM,4.65)
	_stair_flight(SOUTH_TOP,SOUTH_BOTTOM,4.48)
	for sign in [-1.0,1.0]:
		var edge := Vector3.RIGHT*2.26*float(sign)
		var landing_clearance := Vector3.BACK*2.05+Vector3.UP*0.52 if sign>0 else Vector3.ZERO
		_guard(SOUTH_TOP+edge,SOUTH_BOTTOM+edge+landing_clearance)
		var boundary := SOUTH_TOP.x+2.34*float(sign)
		_slab(Vector3(boundary,-3.18,20.78),Vector3(0.22,7.0,9.56),_concrete)
	_floor_rect(Rect2(38.1,-6.54,12.0,2.18),LOWER,0.34)
	_floor_rect(Rect2(SOUTH_CUT.position.x,24.93,SOUTH_CUT.size.x,1.09),LOBBY,0.33)
	for side in [-1,1]:
		var edge := Vector3.RIGHT*2.35*float(side)
		_guard(STAIR_TOP+edge,STAIR_BOTTOM+edge)
	_floor_rect(Rect2(32,-37.72,18,2.38),LOWER,0.34)
	_floor_rect(Rect2(PASSAGE_X-2.0,HALL.position.y+0.4,4,HALL.size.y-0.8),LOWER,0.34)
	_guard(Vector3(PASSAGE_X+2.0,LOWER,HALL.position.y+0.5),Vector3(PASSAGE_X+2.0,LOWER,HALL.end.y-0.5))
	for i in 6:
		var top := platform_ramp_top(i)
		var bottom := platform_ramp_bottom(i)
		var direction := top.direction_to(bottom).slide(Vector3.UP)
		var across := direction.cross(Vector3.UP).normalized()
		_stair_flight(top,bottom,2.9)
		for side in [-1,1]:
			var edge := across*1.46*float(side)
			_guard(top+edge,bottom+edge)
		_platform_sign(i,top+Vector3(0.32,0,1.70))


func _upper_deck() -> void:
	_floor_rect(UPPER,UPPER_HEIGHT,0.46)
	var south := UPPER.end.y
	var from := UPPER.position.x
	for x in [-13.8,18.7,36.8,83.5]:
		var column := float(x)
		var inside := column>15.0 and column<43.0
		var bottom := Vector3(column,LOBBY if inside else 0.22,8.0 if inside else 16.3)
		var top := Vector3(column,UPPER_HEIGHT,south-0.12)
		upper_stairs.append({"top":top,"bottom":bottom})
		_floor_rect(Rect2(column-1.42,bottom.z-0.18,2.84,1.64),bottom.y,0.28)
		_stair_flight(top,bottom,2.24)
		for edge in [-1.17,1.17]:
			var shift := Vector3.RIGHT*float(edge)
			_guard(top+shift,bottom+shift)
		_guard(Vector3(from,UPPER_HEIGHT,south),Vector3(column-1.17,UPPER_HEIGHT,south))
		from = column+1.17
	_guard(Vector3(from,UPPER_HEIGHT,south),Vector3(UPPER.end.x,UPPER_HEIGHT,south))
	_guard(Vector3(UPPER.position.x,UPPER_HEIGHT,UPPER.position.y),Vector3(UPPER.end.x,UPPER_HEIGHT,UPPER.position.y))
	for x in [UPPER.position.x,UPPER.end.x]:
		_guard(Vector3(x,UPPER_HEIGHT,UPPER.position.y),Vector3(x,UPPER_HEIGHT,south))
	for x in [-12.0,13.0,62.0,77.0]:
		var at := _sidewalk_support(Vector2(x,-8.5))
		if at.is_finite():
			_slab(Vector3(at.x,(UPPER_HEIGHT+0.22)*0.5,at.y),Vector3(0.60,UPPER_HEIGHT-0.22,0.60),_steel)


func _sidewalk_support(near: Vector2) -> Vector2:
	var best := INF
	var at := Vector2.INF
	var atlas: Image = _land.roads.atlas
	for dx in range(-6,7):
		for dz in range(-2,3):
			var probe := near+Vector2(dx,dz)
			var color := atlas.get_pixelv(Vector2i(probe.floor())+Vector2i.ONE*int(_land.roads.HALF))
			if color.r<0.08 and color.g>0.42 and color.b>0.9 and probe.distance_squared_to(near)<best:
				best = probe.distance_squared_to(near)
				at = probe
	return at


func upper_route(west: bool) -> PackedVector3Array:
	var outside := upper_stairs[0 if west else 3]
	var inside := upper_stairs[1 if west else 2]
	var points := PackedVector3Array([outside.bottom+Vector3.BACK*0.5,outside.bottom])
	_append_leg(points,outside.top,1.1)
	points.append(Vector3(outside.top.x,UPPER_HEIGHT,-6.0))
	points.append(Vector3(inside.top.x,UPPER_HEIGHT,-6.0))
	points.append(inside.top)
	_append_leg(points,inside.bottom,1.0)
	return points


func track_z(index: int) -> float:
	return -64.0+index*14.0


func track_side(index: int) -> int:
	return -1 if index%2==0 else 1


func platform_side(index: int) -> float:
	return float(track_side(index))


func platform_ramp_top(index: int) -> Vector3:
	return Vector3(PASSAGE_X-1.82,LOWER,track_z(index)+platform_side(index)*3.6)


func platform_ramp_bottom(index: int) -> Vector3:
	return Vector3(25.4,PLATFORM,track_z(index)+platform_side(index)*3.6)


func pedestrian_route(platform: int, from: Vector3, boarding: Vector3, south := false) -> PackedVector3Array:
	var top := platform_ramp_top(platform)
	var bottom := platform_ramp_bottom(platform)
	var descent_top := SOUTH_TOP if south else STAIR_TOP
	var descent_bottom := SOUTH_BOTTOM if south else STAIR_BOTTOM
	var corridor_z := descent_bottom.z-1.35 if not south else SOUTH_BOTTOM.z
	var corridor_x := PASSAGE_X-0.28
	var entry := descent_top+Vector3.BACK*(1.12 if south else 0.52)
	var join := Vector3(descent_bottom.x,LOWER,corridor_z)
	var corner := Vector3(corridor_x,LOWER,corridor_z)
	var gate := Vector3(corridor_x,LOWER,top.z)
	var platform_path := Vector3(boarding.x,PLATFORM,bottom.z)
	var points := PackedVector3Array()
	if from.y > LOWER+1.0:
		points.append(entry)
		points.append(descent_top)
		_append_leg(points,descent_bottom,1.3)
		points.append(join)
		points.append(corner)
	points.append(gate)
	points.append(top)
	_append_leg(points,bottom,1.25)
	points.append(platform_path)
	points.append(Vector3(boarding.x,PLATFORM,boarding.z))
	return points


func permits_depth(at: Vector3) -> bool:
	if at.y < LEVEL-3.0 or at.y > 1.0:
		return false
	var flat := Vector2(at.x,at.z)
	if HALL.grow(0.45).has_point(flat):
		return true
	for service in services:
		var path: PackedVector3Array = service.path
		for i in path.size()-1:
			if minf(path[i].y,path[i+1].y)>0.0:
				break
			var from := Vector2(path[i].x,path[i].z)
			var to := Vector2(path[i+1].x,path[i+1].z)
			if Geometry2D.get_closest_point_to_segment(flat,from,to).distance_squared_to(flat)<25.0:
				return true
	return false


func _floor_around(bounds: Rect2,cuts: Array,top: float) -> void:
	var pieces: Array[Rect2] = [bounds]
	for cut: Rect2 in cuts:
		var usable: Array[Rect2] = []
		for part in pieces:
			var opening := part.intersection(cut)
			if not opening.has_area():
				usable.append(part)
				continue
			for rect in [Rect2(part.position,Vector2(part.size.x,opening.position.y-part.position.y)),
				Rect2(part.position.x,opening.end.y,part.size.x,part.end.y-opening.end.y),
				Rect2(part.position.x,opening.position.y,opening.position.x-part.position.x,opening.size.y),
				Rect2(opening.end.x,opening.position.y,part.end.x-opening.end.x,opening.size.y)]:
				if rect.has_area():
					usable.append(rect)
		pieces = usable
	for part in pieces:
		_floor_rect(part,top,0.33)


func _stair_flight(top: Vector3,bottom: Vector3,width: float) -> void:
	var direction := top.direction_to(bottom)
	var horizontal := direction.slide(Vector3.UP).normalized()
	var across := horizontal.cross(Vector3.UP).normalized()
	var dimensions := Vector3(width,0.26,top.distance_to(bottom)+0.34)
	var ramp := Props.box(self,dimensions,(top+bottom)*0.5,_tile)
	ramp.look_at(bottom,Vector3.UP)
	ramp.position -= ramp.basis.y*0.13
	var collision := Props.solid_box(self,dimensions,ramp.position)
	collision.basis = ramp.basis
	var count := ceili((top.y-bottom.y)/0.17)
	for i in range(1,count):
		var at := top.lerp(bottom,float(i)/count)+Vector3.UP*0.025
		_beam(at-across*(width/2-0.05),at+across*(width/2-0.05),0.045,_light,0.016)


func _track(i: int, data: Array) -> void:
	var z := track_z(i)
	var terminal := Vector3(3.0,LEVEL+0.10,z)
	var side := float(track_side(i))
	var portal: Vector2 = data[4]
	var edge: Vector2 = data[3]
	var exit := portal.lerp(edge,0.12)
	var heading := portal.direction_to(exit)
	var ramp_length := portal.distance_to(exit)
	var portal_pose := Transform3D(Basis(Vector3.UP,atan2(heading.x,heading.y)),Vector3(portal.x,0,portal.y))
	_land.register_parking_cut(portal_pose,Rect2(-4.20,0.0,8.40,ramp_length))
	var path := PackedVector3Array([terminal])
	var wall_x := HALL.position.x if side<0.0 else HALL.end.x
	var outside := Vector3(wall_x+side*7.0,LEVEL+0.10,z)
	_append_leg(path,outside,8.0)
	var lead := portal-heading*44.0
	var transition := Curve3D.new()
	transition.bake_interval = 3.2
	var end := Vector3(lead.x,LEVEL+0.10,lead.y)
	var bend := minf(110.0,outside.distance_to(end)*0.34)
	transition.add_point(outside,Vector3.ZERO,Vector3.RIGHT*side*bend)
	transition.add_point(end,-Vector3(heading.x,0,heading.y)*bend,Vector3.ZERO)
	var curve := transition.get_baked_points()
	for j in range(1,curve.size()):
		path.append(curve[j])
	_append_leg(path,Vector3(portal.x,LEVEL+0.10,portal.y),7.0)
	var mouth := path.size()-1
	# Keep the approach completely under the surface until it reaches the mouth.
	var ramp_steps := ceili(ramp_length/9.0)
	for step in range(1,ramp_steps+1):
		var progress := float(step)/ramp_steps
		var point := portal.lerp(exit,progress)
		var ground: float = _land._ground_y(point.x,point.y)
		var elevation := lerpf(LEVEL+0.10,ground+0.13,smoothstep(0.0,1.0,progress))
		path.append(Vector3(point.x,elevation,point.y))
	var upper_ramp := path.size()-1
	var middle := _station_runway(exit,edge,heading)
	if data[0]=="RE 2":
		# Der Bahnsteig von Kurogane liegt zwischen zwei Querstraßen am Ostrand der Stadt.
		middle = exit+heading*(952.0-exit.y)/heading.y
	var platform_y := 0.0
	for distance in range(-92,93,4):
		var at := middle+heading*float(distance)
		platform_y = maxf(platform_y,_land._ground_y(at.x,at.y)+0.13)
	var flat_start := middle-heading*92.0
	var flat_end := middle+heading*92.0
	_surface_leg(path,flat_start-heading*36.0)
	_append_leg(path,Vector3(flat_start.x,platform_y,flat_start.y),4.0)
	_append_leg(path,Vector3(middle.x,platform_y,middle.y),6.0)
	var outside_stop := path.size()-1
	_append_leg(path,Vector3(flat_end.x,platform_y,flat_end.y),6.0)
	_surface_leg(path,edge)
	var tracks := SurfaceTool.new()
	var tunnel := SurfaceTool.new()
	tracks.begin(Mesh.PRIMITIVE_TRIANGLES)
	tunnel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gauge in [-0.77,0.77]:
		var a := terminal+Vector3.UP*0.026+Vector3.BACK*float(gauge)
		var b := a-Vector3.RIGHT*side*88.0
		var rim := Vector3.BACK*0.065
		if side>0.0:
			_quad(tracks,b-rim,a-rim,b+rim,a+rim)
		else:
			_quad(tracks,a-rim,b-rim,a+rim,b+rim)
	for j in path.size()-1:
		var a := path[j]
		var b := path[j+1]
		var offset_a := _track_side(path,j)
		var offset_b := _track_side(path,j+1)
		for gauge in [-0.77,0.77]:
			var rail_a := a + offset_a*float(gauge) + Vector3.UP*0.026
			var rail_b := b + offset_b*float(gauge) + Vector3.UP*0.026
			_quad(tracks,rail_a-offset_a*0.065,rail_b-offset_b*0.065,rail_a+offset_a*0.065,rail_b+offset_b*0.065)
		var open_cut := j>=mouth and j<upper_ramp
		var covered := j<mouth and not HALL.has_point(Vector2(b.x,b.z))
		var width := 4.65 if open_cut or j==mouth-1 else 3.5
		var near := a-Vector3.UP*0.09
		var far := b-Vector3.UP*0.09
		var midpoint := (a+b)*0.5
		var paved_crossing := false
		if j>=upper_ramp:
			for across in [-width,0.0,width]:
				for corner: Vector3 in [a+offset_a*float(across),midpoint+offset_a*float(across),b+offset_b*float(across)]:
					paved_crossing = paved_crossing or _land.roads.paved_at(Vector2(corner.x,corner.z))
		if not paved_crossing:
			_quad(tunnel,near-offset_a*width,far-offset_b*width,near+offset_a*width,far+offset_b*width)
		if j>=mouth-1:
			_land.reserve_rail_verge(Vector2(a.x,a.z),Vector2(b.x,b.z),8.0 if open_cut else 6.0)
		if covered:
			_quad(tunnel,a-offset_a*width+Vector3.UP*5.2,b-offset_b*width+Vector3.UP*5.2,a+offset_a*width+Vector3.UP*5.2,b+offset_b*width+Vector3.UP*5.2)
		if open_cut or covered:
			for side_sign in [-1,1]:
				var side_a := offset_a*width*float(side_sign)
				var side_b := offset_b*width*float(side_sign)
				var wall_a := a+side_a
				var wall_b := b+side_b
				var highest_a: float = maxf(a.y+1.0,_land._ground_y(wall_a.x,wall_a.z)+1.05) if open_cut else a.y+5.25
				var highest_b: float = maxf(b.y+1.0,_land._ground_y(wall_b.x,wall_b.z)+1.05) if open_cut else b.y+5.25
				_quad(tunnel,wall_a-Vector3.UP*0.26,wall_b-Vector3.UP*0.26,Vector3(wall_a.x,highest_a,wall_a.z),Vector3(wall_b.x,highest_b,wall_b.z))
				if covered and j%5==1:
					Props.box(self,Vector3(0.12,0.15,0.70),wall_a-side_a.normalized()*0.10+Vector3.UP*3.85,_portal_lights)
	_mesh(tracks,_steel,"Rail_%d" % i,false)
	var lining := Props.material("#6a747a")
	lining.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(tunnel,lining,"TunnelLining_%d" % i,true)
	var entrance := path[mouth]
	var portal_axis := _track_side(path,mouth)
	var outer_height: float = maxf(5.5,_land._ground_y(entrance.x,entrance.z)-entrance.y+1.1)
	for side_sign in [-1,1]:
		var post := entrance+portal_axis*float(side_sign)*4.20
		_slab(post+Vector3.UP*outer_height*0.5,Vector3(0.48,outer_height,0.48),_steel)
	_beam(entrance-portal_axis*4.44+Vector3.UP*5.18,entrance+portal_axis*4.44+Vector3.UP*5.18,0.67,_steel,0.55,true)
	var deck_point := portal+heading*3.1
	var shoulder := PortalCover.new()
	shoulder.name = "PortalFootGuard_%d" % i
	shoulder.position = Vector3(deck_point.x,_land._ground_y(deck_point.x,deck_point.y)+0.05,deck_point.y)
	shoulder.rotation.y = portal_pose.basis.get_euler().y
	add_child(shoulder)
	shoulder.build(_concrete,_steel)

	var p := path[outside_stop]
	var direction := Vector2(edge.x-middle.x,edge.y-middle.y).normalized()
	var platform := StaticBody3D.new()
	platform.position = p
	platform.rotation.y = atan2(-direction.x,-direction.y)
	add_child(platform)
	var deck := Vector3(3.1,0.44,184.0)
	Props.box(platform,deck,Vector3(3.35,0.0,0.0),_concrete)
	Props.solid_box(platform,deck,Vector3(3.35,0.0,0.0))
	var access_top := platform.to_global(Vector3(4.78,0.22,0))
	var side_vector := platform.global_basis.x
	var trial := access_top+side_vector*9.0
	var terrain: float = _land._ground_y(trial.x,trial.z)
	var access_bottom := access_top+side_vector*clampf(absf(access_top.y-terrain)*3.2+7.0,8.0,31.0)
	access_bottom.y = _land._ground_y(access_bottom.x,access_bottom.z)+0.06
	_stair_flight(access_top,access_bottom,2.4)
	services.append({"code":data[0],"title":data[1],"type":data[2],"color":data[5],"path":path,
		"stops":{0:"Hauptbahnhof",outside_stop:data[1].get_slice(" ",1)},"platform":i,"portal":portal})



func _station_runway(from: Vector2,to: Vector2,axis: Vector2) -> Vector2:
	var chosen := from.lerp(to,0.59)
	var best := INF
	for fraction in [0.41,0.50,0.59,0.68,0.76]:
		var candidate := from.lerp(to,float(fraction))
		var low := INF
		var high := -INF
		for distance in range(-92,93,12):
			var at := candidate+axis*float(distance)
			var y: float = _land._ground_y(at.x,at.y)
			low = minf(low,y)
			high = maxf(high,y)
		var score := high-low+absf(float(fraction)-0.59)*4.0
		if score<best:
			best = score
			chosen = candidate
	return chosen


class SlidingDoor extends Node3D:
	var passage: Area3D
	var player_root: Node3D
	var leaves: Array[AnimatableBody3D] = []
	var opening := 0.0
	var span := 0.0

	func build(width: float, glass: Material, trim: Material) -> void:
		span = width
		passage = Area3D.new()
		passage.collision_layer = 0
		passage.collision_mask = 0xffffffff
		add_child(passage)
		var sensor := Props.solid_box(passage,Vector3(width+0.55,2.45,3.9),Vector3.UP*1.12)
		sensor.name = "DoorSensor"
		for side in [-1.0,1.0]:
			var leaf := AnimatableBody3D.new()
			leaf.sync_to_physics = false
			leaf.collision_mask = 0
			add_child(leaf)
			leaves.append(leaf)
			leaf.position.x = width*0.25*float(side)
			Props.box(leaf,Vector3(width*0.5+0.026,2.66,0.11),Vector3.UP*1.33,glass)
			Props.solid_box(leaf,Vector3(width*0.5+0.026,2.68,0.13),Vector3.UP*1.34)
			for height in [0.08,1.05,2.57]:
				Props.box(leaf,Vector3(width*0.5,0.09,0.14),Vector3.UP*float(height),trim)
		Props.box(self,Vector3(width,0.24,0.32),Vector3.UP*2.78,trim)

	func _physics_process(delta: float) -> void:
		var active := false
		for player in player_root.get_children():
			var local := to_local(player.global_position)
			if absf(local.x)<span*0.5+0.32 and absf(local.z)<2.06 and local.y>-0.48 and local.y<2.6 and player.car_pose<0.03:
				active = true
				break
		for body in passage.get_overlapping_bodies():
			if body is CharacterBody3D and (body.is_in_group("county_actor") or body.get_parent().name=="Players"):
				active = true
				break
		opening = move_toward(opening,1.0 if active else 0.0,delta*1.75)
		leaves[0].position.x = -span*(0.25+opening*0.5)
		leaves[1].position.x = span*(0.25+opening*0.5)


class PortalCover extends StaticBody3D:
	func build(concrete: Material,steel: Material) -> void:
		var deck := Vector3(9.42,0.30,9.3)
		Props.box(self,deck,Vector3.DOWN*0.15,concrete)
		Props.solid_box(self,deck,Vector3.DOWN*0.15)
		var guard := Vector3(9.42,1.10,0.16)
		Props.box(self,guard,Vector3(0,0.55,4.52),steel)
		Props.solid_box(self,guard,Vector3(0,0.55,4.52))


func _append_leg(points: PackedVector3Array, end: Vector3, interval: float) -> void:
	var from := points[-1]
	var count := maxi(1,ceili(from.distance_to(end)/interval))
	for i in range(1,count+1):
		points.append(from.lerp(end,float(i)/count))


func _surface_leg(points: PackedVector3Array, end: Vector2) -> void:
	var start := Vector2(points[-1].x,points[-1].z)
	var count := maxi(1,ceili(start.distance_to(end)/16))
	for i in range(1,count+1):
		var at := start.lerp(end,float(i)/count)
		# An Straßen genau dem Boden folgen, sonst steht das Gleisbett als Stufe in der Fahrbahn.
		var before := Vector2(points[-1].x,points[-1].z)
		var length := before.distance_to(at)
		var crossing := false
		for step in range(-2,ceili(length/3.0)+3):
			crossing = crossing or _land.roads.paved_at(before+before.direction_to(at)*step*3.0)
		var pieces := ceili(length/3.0) if crossing else 1
		for piece in range(1,pieces+1):
			var point := before.lerp(at,float(piece)/pieces)
			points.append(Vector3(point.x,_land._ground_y(point.x,point.y)+0.13,point.y))


func _slab(at: Vector3, dims: Vector3, material: Material = null) -> void:
	Props.box(self,dims,at,material if material else _concrete)
	Props.solid_box(self,dims,at)


func _beam(from: Vector3, to: Vector3, width: float, material: Material, height := 0.0, solid := false) -> void:
	var dimensions := Vector3(width,height if height>0.0 else width,from.distance_to(to))
	var beam := Props.box(self,dimensions,(from+to)*0.5,material)
	beam.look_at(to,Vector3.UP if absf(from.direction_to(to).y)<0.98 else Vector3.FORWARD)
	if solid:
		var collision := Props.solid_box(self,dimensions,beam.position)
		collision.basis = beam.basis



func reserves_landscape(at: Vector2) -> bool:
	return SITE.has_point(at) or PLAZA.has_point(at) or NORTH_PLAZA.has_point(at)


func blocks_surface(at: Vector2) -> bool:
	return ENTRY.has_point(at) or SOUTH_CUT.has_point(at)


func _track_side(path: PackedVector3Array, index: int) -> Vector3:
	var a := path[maxi(0,index-1)]
	var b := path[mini(path.size()-1,index+1)]
	return Vector3(a.z-b.z,0,b.x-a.x).normalized()


func _quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for point in [a,b,c,b,d,c]:
		surface.add_vertex(point)


func _mesh(surface: SurfaceTool,material: Material,label: String,solid: bool) -> void:
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	instance.material_override = material
	add_child(instance)
	if solid:
		var shape := instance.mesh.create_trimesh_shape()
		shape.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		add_child(collider)


func _platform_sign(index: int, foot: Vector3) -> void:
	var sign_at := foot+Vector3.UP*2.08
	_slab(foot+Vector3.UP*0.98,Vector3(0.10,1.96,0.10),_steel)
	_placard("Gleis %d" % (index+1),sign_at,1.45)
	var reverse := Label3D.new()
	reverse.text = "Gleis %d" % (index+1)
	reverse.position = sign_at-Vector3.BACK*0.053
	reverse.rotation.y = PI
	reverse.pixel_size = 0.0040
	reverse.font_size = 35
	reverse.outline_size = 0
	reverse.modulate = Color("#f4f3df")
	reverse.visibility_range_end = 48.0
	add_child(reverse)



func _placard(value: String, at: Vector3, width: float) -> void:
	Props.box(self,Vector3(width,0.32,0.09),at,_steel)
	var sign := Label3D.new()
	sign.text = value
	sign.position = at+Vector3.BACK*0.053
	sign.pixel_size = 0.0040
	sign.font_size = 35
	sign.outline_size = 0
	sign.modulate = Color("#f4f3df")
	sign.visibility_range_end = 48.0
	add_child(sign)
