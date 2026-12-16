extends Node3D
const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Mat := preload("res://heist_central/central_materials.gd")

var manager: Node3D
var markers := {}
var lines := Node3D.new()
var drain := StaticBody3D.new()
var drain_grate := StaticBody3D.new()
var shell := P.material("#77766d")
var iron := P.material("#393a36")
var pool := P.material("#456061",0.17,0.27)
var ladder: Node3D
var climb_areas := {}
var weak_panels: Array[Node3D] = []
var service_props := Node3D.new()


func build(heist: Node3D) -> void:
	manager = heist
	add_child(lines)
	add_child(drain)
	add_child(service_props)
	_drain()
	_marker("drain",L.point(Vector2(DRAIN_PORTAL-0.9,-610),DRAIN_DEPTH+0.9),Vector3(1.0,1.6,1.9))
	_marker("drain_exit",L.point(Vector2(DRAIN_END-1.4,-610),DRAIN_DEPTH+0.9),Vector3(1.4,1.8,1.9))
	_marker("cut_outer",L.OUTER_FENCE+Vector3(-0.26,1.37,0),Vector3(0.63,2.14,2.35))
	_marker("cut_inner",L.INNER_FENCE+Vector3(-0.24,1.37,0),Vector3(0.63,2.14,2.35))
	_marker("ladder",manager.building.to_global(Vector3(-0.70,1.32,12.0)),Vector3(1.24,2.2,1.24))
	_marker("slide",_hill()+Vector3(0,1.16,0),Vector3(2.56,2.0,2.26))
	_marker("charge",L.point(L.MAIN_GATE+Vector2(0,0.26),1.02),Vector3(1.53,1.72,0.57))
	_ladder()
	# Leiter ist nach dem Zaunschnitt jederzeit benutzbar: unten von außen, oben am Fenster.
	for end in ["bottom","top"]:
		var area := P.area(self,Vector3(1.3,2.1,1.4),Vector3.ZERO,StringName("heist_ladder_"+end))
		area.collision_layer = 0
		climb_areas[end] = area
	_fixtures()
	_set_marker_visibility("")


func _marker(action: String,point: Vector3,size: Vector3) -> void:
	var area := P.area(self,size,point,StringName("heist_route_"+action))
	area.collision_layer = 0
	markers[action] = area


## Der Kanal: Eine Betonrinne führt vom Gelände hinab zum vergitterten Durchlass. Nach dem
## Abschrauben läuft die Crew durch den Kanal unter dem Hof; am Ende startet die Szene c4b
## (Ausstieg durch die Bodenluke in der Halle). Der Kanal ist rundum geschlossen: Boden, Wände,
## Decke und Stirnwände sind Kollision, die Rinne deckt den Geländeausschnitt vollständig ab.
const DRAIN_DEPTH := -2.15
const DRAIN_TOP := -670.9
const DRAIN_PORTAL := -667.4
const DRAIN_END := -603.3


func _drain() -> void:
	var z := -610.0
	var concrete := P.material("#8c8a80",0.0,0.9)
	var dark := P.material("#5d5c55",0.0,0.95)
	var moss := P.material("#55613f",0.0,0.95)
	var earth := P.material("#4f6a39",0.0,0.95)
	var floor_y := DRAIN_DEPTH
	# Rampe hinab (oben überlappt sie das Gelände, damit am Rand keine Lücke bleibt).
	var first := L.point(Vector2(DRAIN_TOP,z),0.0)
	var last := L.point(Vector2(DRAIN_PORTAL-0.3,z),floor_y)
	var ramp := Mat.beam(drain,first-Vector3.UP*0.12,last-Vector3.UP*0.12,1.96,0.24,concrete)
	P.solid_box(drain,Vector3(1.96,0.24,first.distance_to(last)),ramp.position).basis = ramp.basis
	# Rinnenwände über der Rampe – bis knapp über Geländehöhe, decken den Ausschnitt seitlich ab.
	for side in [-1.0,1.0]:
		Mat.solid(drain,drain,Vector3(DRAIN_PORTAL-DRAIN_TOP+0.4,2.6,0.26),L.point(Vector2((DRAIN_TOP+DRAIN_PORTAL)*0.5-0.2,z+side*1.08),floor_y+1.3-0.05),concrete)
		P.box(drain,Vector3(DRAIN_PORTAL-DRAIN_TOP+0.4,0.08,0.34),L.point(Vector2((DRAIN_TOP+DRAIN_PORTAL)*0.5-0.2,z+side*1.08),floor_y+2.62),dark)
	# Durchgehende Sohle vom Rampenfuß bis zur Stirnwand am Ende.
	var length := DRAIN_END-(DRAIN_PORTAL-0.5)
	var middle := (DRAIN_END+DRAIN_PORTAL-0.5)*0.5
	Mat.solid(drain,drain,Vector3(length,0.3,2.5),L.point(Vector2(middle,z),floor_y-0.15),dark)
	P.box(drain,Vector3(length-1.0,0.02,0.6),L.point(Vector2(middle+0.5,z),floor_y+0.012),pool)
	# Stirnwand (Durchlass) mit Sturz und Flügelmauern über Gelände.
	Mat.solid(drain,drain,Vector3(0.5,0.8,4.4),L.point(Vector2(DRAIN_PORTAL+0.25,z),0.25),concrete)
	P.box(drain,Vector3(0.62,0.14,4.6),L.point(Vector2(DRAIN_PORTAL+0.25,z),0.70),concrete)
	P.box(drain,Vector3(0.52,0.22,4.4),L.point(Vector2(DRAIN_PORTAL+0.22,z),0.52),moss)
	for side in [-1.0,1.0]:
		var wing := P.box(drain,Vector3(2.2,1.0,0.4),L.point(Vector2(DRAIN_PORTAL-0.6,z+side*2.0),0.5),concrete)
		wing.rotation.y = side*0.35
		P.solid_box(drain,Vector3(2.2,1.0,0.4),wing.position).basis = wing.basis
	# Dach über dem Rest des Geländeausschnitts, darauf die Böschung.
	var roof_from := DRAIN_PORTAL+0.5
	var roof_to := -663.0
	Mat.solid(drain,drain,Vector3(roof_to-roof_from,0.2,2.6),L.point(Vector2((roof_from+roof_to)*0.5,z),-0.08),earth)
	for k in 3:
		var mound := P.box(drain,Vector3(4.6-k*0.9,0.7,5.6-k*1.2),L.point(Vector2(-664.4+k*0.3,z),0.2+k*0.35),earth)
		mound.rotation.z = 0.18
	Mat.solid(drain,drain,Vector3(3.2,1.2,4.6),L.point(Vector2(-664.2,z),0.6),earth)
	# Kanalröhre: Seitenwände, Decke (unter der Grasnarbe), Stirnwand am Ende.
	var tube_from := DRAIN_PORTAL+0.5
	var tube_len := DRAIN_END-tube_from
	var tube_mid := (DRAIN_END+tube_from)*0.5
	# Seitenwände beginnen schon unter dem Sturz, damit neben der Öffnung keine Lücke bleibt.
	var wall_from := DRAIN_PORTAL-0.15
	for side in [-1.0,1.0]:
		Mat.solid(drain,drain,Vector3(DRAIN_END-wall_from,2.4,0.26),L.point(Vector2((DRAIN_END+wall_from)*0.5,z+side*1.08),floor_y+1.1),dark)
	Mat.solid(drain,drain,Vector3(tube_len,0.16,2.5),L.point(Vector2(tube_mid,z),-0.24),dark)
	Mat.solid(drain,drain,Vector3(0.3,2.6,2.5),L.point(Vector2(DRAIN_END+0.15,z),floor_y+1.2),dark)
	# Rohre, Sprossen und schwaches Licht im Kanal.
	for side in [-1.0,1.0]:
		var pipe := P.cylinder(drain,0.09,tube_len,L.point(Vector2(tube_mid,z+side*0.82),floor_y+1.55),P.material("#3f4a4a",0.4,0.5))
		pipe.rotation.z = PI*0.5
	for x in range(int(tube_from)+6,int(DRAIN_END),11):
		Mat.light(drain,L.point(Vector2(x,z+0.7),floor_y+1.5),Color("#8d9496"),0.35,6.0)
		P.box(drain,Vector3(0.24,0.08,0.12),L.point(Vector2(x,z+0.9),floor_y+1.55),P.material("#cfd4c8"))
	for i in 5:
		P.box(drain,Vector3(0.06,0.05,0.5),L.point(Vector2(DRAIN_END+0.05,z),floor_y+0.5+i*0.32),iron)
	Mat.light(drain,L.point(Vector2(DRAIN_PORTAL-1.5,z),-0.6),Color("#6f8b8f"),0.3,4.0)
	# Das abschraubbare Gitter im Durchlass.
	add_child(drain_grate)
	drain_grate.position = L.point(Vector2(DRAIN_PORTAL-0.08,z),floor_y+1.0)
	Mat.solid(drain_grate,drain_grate,Vector3(0.06,2.0,1.9),Vector3.ZERO,iron)
	for bar_z in [-0.8,-0.55,-0.3,-0.05,0.2,0.45,0.7]:
		P.box(drain_grate,Vector3(0.07,2.02,0.05),Vector3(-0.04,0,bar_z+0.05),iron)
	for y in [-0.7,0.0,0.7]:
		P.box(drain_grate,Vector3(0.07,0.05,1.92),Vector3(-0.05,y,0),iron)
	for corner in [Vector2(-0.9,-0.85),Vector2(-0.9,0.85),Vector2(0.9,-0.85),Vector2(0.9,0.85)]:
		P.box(drain_grate,Vector3(0.1,0.1,0.1),Vector3(-0.07,corner.x,corner.y),P.material("#8a7a55",0.6,0.4))


## Liegt ein Punkt im Kanal (inkl. Rinne)? Für Ausstieg und Fallschutz.
func in_drain(at: Vector3,margin := 0.0) -> bool:
	return at.x>DRAIN_TOP-1.0-margin and at.x<DRAIN_END+margin and absf(at.z+610.0)<1.3+margin


func drain_end() -> Vector3:
	return L.point(Vector2(DRAIN_END-1.6,-610.0),DRAIN_DEPTH+0.92)


func _hill() -> Vector3:
	var land: Node3D = manager.world.get_node("Landscape")
	return Vector3(L.HILL.x,land._ground_y(L.HILL.x,L.HILL.y)+0.05,L.HILL.y)


func _ladder() -> void:
	ladder = Node3D.new()
	add_child(ladder)
	ladder.position = manager.building.to_global(Vector3(-0.54,0,12.0))
	for side in [-1,1]:
		Mat.beam(ladder,Vector3(-0.25,0,0.33*side),Vector3(0.31,4.1,0.33*side),0.063,0.075,iron)
	for i in 13:
		var y := 0.21+i*0.29
		P.box(ladder,Vector3(0.068,0.051,0.70),Vector3(-0.25+y*0.136,y,0),iron)
	ladder.hide()


func _fixtures() -> void:
	for i in 3:
		var at := L.point(Vector2(-490.3,-593.8+i*1.41))
		P.box(service_props,Vector3(1.31,0.96,1.14),at+Vector3.UP*0.48,P.material("#755638"))
		for j in [-1,1]:
			P.box(service_props,Vector3(0.126,1.0,1.22),at+Vector3(j*0.49,0.5,0),P.material("#4b3829"))
	var at := _hill()
	P.box(service_props,Vector3(1.03,0.14,1.18),at+Vector3.UP*0.07,iron)
	Mat.beam(service_props,at+Vector3(-0.51,0.10,0),at+Vector3(-0.51,1.25,0),0.082,0.084,iron)
	Mat.beam(service_props,at+Vector3(0.51,0.10,0),at+Vector3(0.51,1.25,0),0.082,0.084,iron)
	Mat.beam(service_props,at+Vector3(-0.51,1.25,0),at+Vector3(0.51,1.25,0),0.092,0.085,iron)


func update(route: String,opened: PackedStringArray,pending: bool) -> void:
	var stage := ""
	if pending:
		match route:
			"b": stage = "drain_exit" if "drain" in opened else "drain"
			"c": stage = "ladder" if "cut_inner" in opened else ("cut_inner" if "cut_outer" in opened else "cut_outer")
			"d": stage = "slide"
			"e": stage = "charge"
	_set_marker_visibility(stage)
	drain_grate.visible = "drain" not in opened
	drain_grate.collision_layer = 1 if drain_grate.visible else 0
	ladder.visible = "cut_inner" in opened
	var path := traversal_points("c")
	if path.size()>=4 and climb_areas.has("bottom"):
		climb_areas.bottom.global_position = path[0]
		climb_areas.top.global_position = path[3]
		for area in climb_areas.values():
			area.collision_layer = 2 if ladder.visible and not pending else 0
	manager.fences.open_weak(0,"cut_outer" in opened)
	manager.fences.open_weak(1,"cut_inner" in opened)
	var show_cable := "slide" in opened
	if show_cable and lines.get_child_count()==0:
		var from := _hill()+Vector3.UP*1.24
		var destination: Vector3 = manager.building.to_global(L.SLIDE_CABLE)
		var prev := from
		for i in range(1,41):
			var t := i/40.0
			var point := from.lerp(destination,t)-Vector3.UP*(sin(t*PI)*4.3)
			Mat.beam(lines,prev,point,0.034,0.035,iron)
			prev = point
	if not show_cable:
		for piece in lines.get_children():
			lines.remove_child(piece)
			piece.queue_free()


func _set_marker_visibility(stage: String) -> void:
	for id in markers:
		markers[id].collision_layer = 2 if stage==id else 0


func start_point(route: String,index: int) -> Vector3:
	if route=="d":
		return _hill()+Vector3(0,0.95,index*0.47+1.23)
	var spot: Vector2 = {"b":Vector2(-671.8,-610),"c":Vector2(-643.0,L.WEAK_Z),"e":L.MAIN_GATE+Vector2(0,3.8)}.get(route,L.MAIN_GATE)
	var land: Node3D = manager.world.get_node("Landscape")
	return Vector3(spot.x+index*0.4,land._ground_y(spot.x,spot.y)+0.92,spot.y)


func traversal_points(route: String) -> PackedVector3Array:
	match route:
		"c":
			return PackedVector3Array([ladder.position+Vector3(-0.51,0.92,0),ladder.position+Vector3(-0.55,3.05,0),
					ladder.position+Vector3(-0.11,4.61,0),ladder.position+Vector3(1.46,4.53,0)])
		"d":
			var from := _hill()+Vector3.UP*1.24
			var end: Vector3 = manager.building.to_global(L.SLIDE_CABLE)
			var points := PackedVector3Array([_hill()+Vector3.UP*0.93])
			for i in range(1,16):
				var t := i/16.0
				points.append(from.lerp(end,t)-Vector3.UP*(sin(t*PI)*4.3+1.2))
			points.append(manager.building.to_global(L.SLIDE_LAND+Vector3.UP*0.93))
			return points
	return PackedVector3Array()
