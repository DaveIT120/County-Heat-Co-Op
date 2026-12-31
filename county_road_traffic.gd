extends Node3D
## Zivilverkehr in Stadt und Umland. Der Host lässt Autos dort entstehen, wo sie gerade niemand sieht (um die
## Ecke, hinter einem Haus, hinter dem Rücken), und entfernt sie wieder ab SIGHT Metern. Sie fahren über
## das Straßennetz (city_routes.gd), halten an Ampeln, hinter anderen Autos und vor Menschen, weichen
## stehenden Wagen aus, hupen und machen Einsatzwagen Platz.
##
## Kosten: Die Autos werden wiederverwendet (Vorrat, nie mehr als eines je Bild neu gebaut), fahren ohne
## Fahrzeugphysik auf vorberechneten Punkten. Ihre rund 170 Teile sind zu einer Handvoll Meshes verschmolzen
## (_fuse), ab DETAIL Metern ist es ein einziger Draw Call. Was im Weg
## steht, wird fünfmal je Sekunde gesucht. Mitspieler bekommen nur die Straßenfolge und fünfmal je Sekunde
## den Fortschritt; die Punkte rechnet jeder selbst aus.

const Vehicle := preload("res://citizen_car.gd")
const Props := preload("res://prop_mesh.gd")
const SimLod := preload("res://sim_lod.gd")
const Merge := preload("res://static_merge.gd")
const Race := preload("res://street_race.gd")
const COUNT := 14
const COUNT_NIGHT := 8
const COUNT_CHASE := 6
const COUNT_COUNTRY := 7
const LIMIT := 24
const SIGHT := 80.0
## Wer gerade hinschaut, sieht das Auto noch bis hierher, damit es nicht vor den Augen verschwindet.
const SIGHT_SEEN := 98.0
const NEAREST_SPAWN := 34.0
const DETAIL := 34.0
const DRIVER_DETAIL := 20.0
const LANE := 2.65
const LOOK_TIME := 0.2
const TRAIL := 1.5
## So lange bleibt ein Unfallwagen stehen, bis die Polizei da war; danach dauert es noch CRASH_CHECK Sekunden.
const CRASH_WAIT := 180.0
const CRASH_CHECK := 14.0
const PARKED := Vector3(0,-600,0)
const DESERTED_TIME := 90.0
## Kommt ein Fahrer nicht voran (rote Ampeln zählen nicht), versucht er nach TURN_AFTER Sekunden zu wenden;
## nach GIVE_UP Sekunden verschwindet er, auch wenn jemand hinsieht.
const TURN_AFTER := 13.0
const GIVE_UP := 30.0
const Gore := preload("res://county_gore.gd")

var world: Node3D
var land: Node3D
## id -> Fahrt; der Wagen selbst steckt in ride.car
var rides := {}
var _spare: Array[Vehicle] = []
static var _skins := {}
var _built := 0
var _tick := 0.0
## Der nächste Wagen, der auftaucht, ist ein Rennfahrer (/spawn rennfahrer).
var call_racer := false
var _net_tick := 0.0
var _sequence := 0
var _dead_ends := {}
var _closed_roads := {}
var _left_cars: Array[Dictionary] = []
var _people := PackedVector2Array()
var _vehicles: Array[Node3D] = []


## Die Liste ist bis zu ein paar Bilder alt: Der Wagen kann inzwischen weg oder aus der Welt genommen sein.
static func _gone(car: Variant) -> bool:
	return not is_instance_valid(car) or not car.is_inside_tree()



var _people_tick := 0.0
var _scared_until := -1.0
var _scared_at := Vector3.ZERO


func setup(host: Node3D, landscape: Node3D) -> void:
	world = host
	land = landscape
	for road in land.roads.paved_routes:
		if road.urban:
			continue
		var curve: Curve2D = road.curve
		var distance := curve.get_baked_length()
		var start := curve.sample_baked(0.0)
		var finish := curve.sample_baked(distance)
		if maxf(absf(start.x),absf(start.y))>=2035.0:
			_build_portal(curve.sample_baked(31.0),curve.sample_baked(56.0),road.radius)
		if maxf(absf(finish.x),absf(finish.y))>=2035.0:
			_build_portal(curve.sample_baked(distance-31.0),curve.sample_baked(distance-56.0),road.radius)
	_find_doubles()
	_find_dead_ends()


## An manchen Stellen liegen zwei Straßen fast übereinander (Landstraße auf einer Stadtstraße). Dort kämen
## sich die Autos auf derselben Spur entgegen, darum fahren sie nur auf der einen.
func _find_doubles() -> void:
	var travel = land.roads.travel
	var roads: Array = travel.street_segments
	for index in roads.size():
		var road: Dictionary = roads[index]
		var lane: PackedVector2Array = road.curve
		var length := _lane_length(lane)
		var shared := 0.0
		var mark := 14.0
		while mark<length-14.0:
			var here := _lane_at(lane,mark)
			for entry: Vector2i in travel._edge_cells.get(Vector2i((here[0]/travel.EDGE_CELL).floor()),[]):
				var other: Dictionary = roads[entry.x]
				if entry.x==index or _closed_roads.has(Vector2i(other.a,other.b)) or not road.rural and other.rural or road.rural==other.rural and entry.x>index:
					continue
				var a: Vector2 = other.curve[entry.y]
				var b: Vector2 = other.curve[entry.y+1]
				if absf(a.direction_to(b).dot(here[1]))>0.85 and Geometry2D.get_closest_point_to_segment(here[0],a,b).distance_to(here[0])<8.5:
					shared += 5.0
					break
			mark += 5.0
		if shared>=10.0:
			_close(road)
	# Spitze Einmündungen: Noch weit vor der Kreuzung liegt die Gegenspur der einen auf der Spur der anderen.
	var arms := {}
	for road: Dictionary in roads:
		for node in [road.a,road.b]:
			if not arms.has(node):
				arms[node] = []
			arms[node].append(road)
	for node in arms:
		for first: Dictionary in arms[node]:
			for second: Dictionary in arms[node]:
				if first==second or _closed_roads.has(Vector2i(first.a,first.b)) or _closed_roads.has(Vector2i(second.a,second.b)):
					continue
				if absf(_leaving(first,node).angle_to(_leaving(second,node)))<deg_to_rad(46.0):
					var spare := first if first.rural and not second.rural or first.rural==second.rural and _lane_length(first.curve)<_lane_length(second.curve) else second
					_close(spare)


func _close(road: Dictionary) -> void:
	_closed_roads[Vector2i(road.a,road.b)] = true
	_closed_roads[Vector2i(road.b,road.a)] = true


func _leaving(road: Dictionary, node: int) -> Vector2:
	var lane: PackedVector2Array = land.roads.travel.lanes[Vector2i(node,road.b if road.a==node else road.a)]
	return lane[0].direction_to(_lane_at(lane,minf(22.0,_lane_length(lane)*0.7))[0])


## Sackgassen (Zufahrten von Grundstücken): Dort fährt niemand hinein.
func _find_dead_ends() -> void:
	var graph: AStar2D = land.roads.travel.graph
	var degree := {}
	for id in graph.get_point_ids():
		degree[id] = 0
		for next in graph.get_point_connections(id):
			degree[id] += int(not _closed_roads.has(Vector2i(id,next)))
	var open := Array(graph.get_point_ids())
	while not open.is_empty():
		var id: int = open.pop_back()
		var at := graph.get_point_position(id)
		if _dead_ends.has(id) or degree[id]>1 or maxf(absf(at.x),absf(at.y))>2000.0:
			continue
		_dead_ends[id] = true
		for next in graph.get_point_connections(id):
			if not _closed_roads.has(Vector2i(id,next)):
				degree[next] -= 1
				open.append(next)


func _build_portal(at: Vector2, interior: Vector2, width: float) -> void:
	for portal in get_children():
		if portal.has_meta("portal") and Vector2(portal.position.x,portal.position.z).distance_squared_to(at)<1600.0:
			return
	var root := StaticBody3D.new()
	root.name = "CountyRoadPortal"
	root.set_meta("portal",true)
	root.position = Vector3(at.x,land._ground_y(at.x,at.y),at.y)
	var direction := at.direction_to(interior)
	root.rotation.y = atan2(-direction.x,-direction.y)
	add_child(root,true)
	var concrete := Props.material("#61686e")
	var dark := Props.material("#333b41")
	for z in range(-16,20,6):
		var first := root.to_global(Vector3(0,0,float(z)))
		var last := root.to_global(Vector3(0,0,float(z)+6.0))
		var low: float = land._ground_y(first.x,first.z)-root.global_position.y
		var high: float = land._ground_y(last.x,last.z)-root.global_position.y
		var cross := (low+high)*0.5
		var incline := atan2(low-high,6.0)
		var length := Vector2(6.0,high-low).length()+0.16
		for side in [-1,1]:
			var place := Vector3((width+0.55)*side,cross+2.55,float(z)+3.0)
			_portal_piece(root,place,Vector3(1.0,5.55,length),incline,concrete)
		_portal_piece(root,Vector3(0,cross+5.36,float(z)+3.0),Vector3(width*2.0+2.2,0.76,length),incline,dark)
		var lamp := Props.material("#dfdbad")
		lamp.emission_enabled = true
		lamp.emission = Color("#e6d9a1")
		Props.box(root,Vector3(3.2,0.07,0.19),Vector3(0,cross+4.94,float(z)+3.0),lamp)
	var road_entry := root.to_global(Vector3(0,0,-15.95))
	var entrance_y: float = land._ground_y(road_entry.x,road_entry.z)-root.global_position.y
	Props.box(root,Vector3(6.7,0.50,0.16),Vector3(0,entrance_y+5.47,-16.04),dark)
	var label := Label3D.new()
	label.text = "COUNTY  /  CITY LIMIT"
	label.position = Vector3(0,entrance_y+5.47,-16.13)
	label.rotation.y = PI
	label.outline_size = 0
	label.pixel_size = 0.019
	root.add_child(label)
	Merge.plain(root,[],1000.0)
	for part in root.get_children():
		if part is MeshInstance3D:
			part.visibility_range_end = 700.0


func _portal_piece(root: StaticBody3D,at: Vector3,dims: Vector3,angle: float,material: Material) -> void:
	var mesh := Props.box(root,dims,at,material)
	mesh.rotation.x = angle
	var collider := Props.solid_box(root,dims,at)
	collider.rotation.x = angle


# ---------------------------------------------------------------- Straßenfolge

## Punkte einer Straße auf der rechten Spur, vorn und hinten um die Kreuzung gekürzt, danach der Bogen
## in die nächste. Jeder Eintrag: Ort, Haltelinie (0 nein, 1 Nord-Süd, 2 Ost-West), Tempo.
func _append_leg(ride: Dictionary, a: int, b: int, next: int) -> void:
	var travel = land.roads.travel
	var lane: PackedVector2Array = travel.lanes[Vector2i(a,b)]
	var length := _lane_length(lane)
	var rural: bool = not land.roads.in_city(lane[lane.size()/2])
	var cruise := 15.0 if rural else 9.5+float(int(ride.seed)%5)*0.45
	var from := _trim(a,length)
	var to := length-_trim(b,length)
	var signal_at := length-minf(travel.stop_center_offset,length*0.55) if travel.intersections.has(travel.graph.get_point_position(b)) else -1.0
	var steps := maxi(1,ceili((to-from)/4.5))
	var marks: Array[float] = []
	for i in steps+1:
		marks.append(lerpf(from,to,float(i)/steps))
	if signal_at>from:
		marks.append(signal_at)
		marks.sort()
	for mark in marks:
		var spot := _lane_at(lane,mark)
		_append_point(ride,spot[0]+travel.right(spot[1])*LANE,(2 if absf(spot[1].x)>absf(spot[1].y) else 1) if mark==signal_at else 0,cruise)
	if next<0 or to>=length:
		return
	# Bogen über die Kreuzung, beginnt und endet genau in Fahrtrichtung der Spuren.
	var other: PackedVector2Array = travel.lanes[Vector2i(b,next)]
	var leave := _lane_at(lane,to)
	var enter := _lane_at(other,_trim(b,_lane_length(other)))
	var start: Vector2 = leave[0]+travel.right(leave[1])*LANE
	var finish: Vector2 = enter[0]+travel.right(enter[1])*LANE
	var bend: float = leave[1].angle_to(enter[1])
	var handle := start.distance_to(finish)*lerpf(0.33,0.46,smoothstep(0.4,1.6,absf(bend)))
	var pace := lerpf(cruise,4.6,smoothstep(0.25,1.2,absf(bend)))
	var entry: float = ride.length[-1]
	var pieces := maxi(4,ceili(start.distance_to(finish)/2.0))
	for i in range(1,pieces+1):
		_append_point(ride,start.bezier_interpolate(start+leave[1]*handle,finish-enter[1]*handle,finish,float(i)/pieces),0,pace,1 if bend>0.35 else -1 if bend< -0.35 else 0)
	if travel.graph.get_point_connections(b).size()>2:
		ride.joints.append([entry,ride.length[-1],b])


static func _lane_length(lane: PackedVector2Array) -> float:
	var total := 0.0
	for i in lane.size()-1:
		total += lane[i].distance_to(lane[i+1])
	return total


## Ort und Richtung auf der Straßenmitte; die Richtung ist über ein paar Meter gemittelt.
static func _lane_at(lane: PackedVector2Array, mark: float) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for goal: float in [mark-2.0,mark,mark+2.0]:
		var left := maxf(0.0,goal)
		var at := lane[-1]
		for i in lane.size()-1:
			var piece := lane[i].distance_to(lane[i+1])
			if left<=piece:
				at = lane[i].move_toward(lane[i+1],left)
				break
			left -= piece
		spots.append(at)
	var way := spots[0].direction_to(spots[2])
	return [spots[1],way]


## Abstand zur Kreuzung, in dem der Bogen beginnt. 0, wo die Straße einfach weitergeht.
func _trim(node: int, length: float) -> float:
	var graph: AStar2D = land.roads.travel.graph
	var arms := graph.get_point_connections(node)
	if arms.size()>2:
		return minf(11.0,length*0.36)
	if arms.size()==2:
		var here := graph.get_point_position(node)
		if absf(angle_difference(here.direction_to(graph.get_point_position(arms[0])).angle()+PI,here.direction_to(graph.get_point_position(arms[1])).angle()))>0.2:
			return minf(8.0,length*0.36)
	return 0.0


func _append_point(ride: Dictionary, at: Vector2, stop: int, pace: float, turn := 0) -> void:
	var points: PackedVector3Array = ride.points
	var height: float = land._ground_y(at.x,at.y)+0.16
	if not points.is_empty():
		var last := points[-1]
		var gap := Vector2(last.x,last.z).distance_to(at)
		if gap<0.6:
			if stop>0:
				ride.stops[points.size()-1] = stop
			return
		height = land.roads.navigation_height(at,at-Vector2(last.x,last.z),height-0.075)+0.075
		ride.length.append(ride.length[-1]+gap)
	else:
		ride.length.append(0.0)
	points.append(Vector3(at.x,height,at.y))
	ride.points = points
	ride.pace.append(pace)
	ride.turn.append(turn)
	if stop>0:
		ride.stops[points.size()-1] = stop


func _next_node(a: int, b: int) -> int:
	var graph: AStar2D = land.roads.travel.graph
	var here := graph.get_point_position(b)
	var incoming := graph.get_point_position(a).direction_to(here)
	var options := []
	var total := 0.0
	for next in graph.get_point_connections(b):
		if next==a or _dead_ends.has(next) or _closed_roads.has(Vector2i(b,next)):
			continue
		var ahead := incoming.dot(here.direction_to(graph.get_point_position(next)))
		if ahead< -0.6:
			continue
		var weight := 3.0 if ahead>0.8 else 1.0
		options.append([next,weight])
		total += weight
	var pick := randf()*total
	for option in options:
		pick -= option[1]
		if pick<=0.0:
			return option[0]
	return -1


# ---------------------------------------------------------------- Entstehen und verschwinden (Host)

var _beat := 0


func _physics_process(delta: float) -> void:
	# Der Vorrat entsteht schon im Startmenü.
	_stock_up()
	if not world.in_game:
		return
	delta = SimLod.per_frame(self,delta)
	if delta<=0.0:
		return
	_people_tick -= delta
	if _people_tick<=0.0:
		_people_tick = LOOK_TIME
		_look_around()
	_beat += 1
	for id in rides.keys():
		# Weit weg reicht jeder zweite oder dritte Schritt mit der aufgelaufenen Zeit, das sieht man nicht.
		var ride: Dictionary = rides[id]
		var every := 1
		if is_instance_valid(ride.car) and not ride.has("race"):
			var gap := INF
			for eye in SimLod.focus:
				gap = minf(gap,eye.distance_squared_to(ride.car.global_position))
			every = 1 if gap<85.0*85.0 else 2 if gap<170.0*170.0 else 3
		ride.owed = float(ride.get("owed",0.0))+delta
		if every==1 or (_beat+id)%every==0:
			var step: float = ride.owed
			ride.owed = 0.0
			_advance(id,ride,step)
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.3
		_tidy()
		_try_spawn()
	_net_tick -= delta
	if _net_tick<=0.0 and not multiplayer.get_peers().is_empty():
		_net_tick = LOOK_TIME
		var state := PackedFloat32Array()
		for id in rides:
			state.append_array([float(id),rides[id].gone,rides[id].speed,rides[id].side_goal])
		if not state.is_empty():
			_receive_progress.rpc(state)


## Der Vorrat wächst langsam, damit nirgends ein Ruckler entsteht.
func _stock_up() -> void:
	if _spare.size()+rides.size()>=COUNT+2 or world.in_game and not _spare.is_empty() and Engine.get_physics_frames()%30!=0:
		return
	_spare.append(_build_car(_built))


## Einen fehlenden Rennwagen auf Vorrat bauen, höchstens einen je Aufruf (street_race.gd).
func ready_racer() -> void:
	for model in range(Race.FIRST,Race.FIRST+Race.CARS.size()):
		if not _spare.any(func(car): return int(car.get_meta("model"))==model) and not rides.values().any(func(ride): return is_instance_valid(ride.car) and int(ride.car.get_meta("model"))==model):
			_spare.append(_build_car(model))
			return


func _build_car(index: int) -> Vehicle:
	var racer := index>=Race.FIRST
	if not racer:
		_built = maxi(_built,index)+1
	var car := Vehicle.new()
	car.name = "Traffic%d" % index
	car.set_meta("commuter",true)
	car.set_meta("model",index)
	car.position = PARKED
	car.civilian_style = Vehicle.civilian_variant(index*7+3)
	if racer:
		Race.prepare(car,index)
	add_child(car)
	car.build(index*7+3)
	if racer:
		Race.tune(car,index)
	car.set_physics_process(false)
	car.set_process(false)
	var driver := _seat_figure(car,index)
	Merge.merge(driver)
	_hide_far(driver)
	car.set_meta("figure",driver)
	_fuse(car,driver)
	car._limit_detail(car,DETAIL)
	if is_instance_valid(car._distance_mesh):
		car._distance_mesh.visibility_range_begin = DETAIL
	car.set_meta("layer",car.collision_layer)
	_store(car)
	return car


## Aussehen des Fahrers. Wer aussteigt oder als Leiche herausgezogen wird, sieht genauso aus.
static func driver_looks(index: int) -> Dictionary:
	if index>=Race.FIRST:
		return {"merchant":Race.racer(index).who,"cut":2}
	var looks: Dictionary = preload("res://county_profiles.gd").appearance(hash(["driver",index]))
	looks["detail_seed"] = absi(hash(["driver_face",index]))
	return looks


static func driver_color(index: int) -> Color:
	return Color(["#53747a","#7a5a53","#5d6b4c","#6a5f7c","#8a7a58"][index%5])


## Sitzende Figur am Steuer, noch aus Einzelteilen.
func _seat_figure(car: Vehicle, index: int) -> Node3D:
	var driver := preload("res://crew_model.gd").new()
	driver.npc_render = true
	car.add_child(driver)
	driver.build(driver_color(index),false,"",driver_looks(index))
	driver.position = car.to_local(car.crew_seat_position(0))
	if car.civilian_style=="supercar":
		# Flaches Dach: tiefer und etwas kleiner sitzen, sonst schaut der Kopf heraus.
		driver.scale = Vector3.ONE*0.86
		driver.position.y -= 0.17
	driver.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0)
	# Der Klotz, der sonst nur den Schatten wirft, wäre ohne Schatten als dunkler Kasten zu sehen.
	for part: GeometryInstance3D in driver.find_children("*","GeometryInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			part.free()
	return driver


func _hide_far(driver: Node3D) -> void:
	for part: GeometryInstance3D in driver.find_children("*","GeometryInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(driver.get_parent() as Vehicle)._limit_detail(driver,DRIVER_DETAIL)


## Alles Undurchsichtige, das nicht leuchtet, kommt mit seiner Farbe in den Ecken in ein Mesh für die
## Karosserie und je eines pro Rad. Die Einzelteile bleiben versteckt erhalten, bis jemand einsteigt.
func _fuse(car: Vehicle, driver: Node3D) -> void:
	var hidden: Array[GeometryInstance3D] = []
	var tools := {}
	for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		if part==car._distance_mesh or driver.is_ancestor_of(part) or not part.is_visible_in_tree() or not part.mesh or part.mesh is ImmediateMesh:
			continue
		var root: Node3D = car
		for wheel in car._wheels:
			if wheel==part or wheel.is_ancestor_of(part):
				root = wheel
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface) as BaseMaterial3D
			if not paint or paint.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or paint.albedo_texture:
				continue
			# Leuchtendes (Rücklichter, Scheinwerfer) behält sein Material, das wird umgeschaltet.
			var key: Variant = paint if paint.emission_enabled else root==car and paint.metallic>=0.3
			if not tools.has([root,key]):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[[root,key]] = tool
			_append_colored(tools[[root,key]],part.mesh,surface,root.global_transform.affine_inverse()*part.global_transform,paint)
			if part not in hidden:
				hidden.append(part)
	if _skins.is_empty():
		for shiny in [false,true]:
			var skin := StandardMaterial3D.new()
			skin.vertex_color_use_as_albedo = true
			skin.vertex_color_is_srgb = true
			skin.metallic = 0.40 if shiny else 0.05
			skin.roughness = 0.32 if shiny else 0.74
			_skins[shiny] = skin
	var merged: Array[Node3D] = []
	for entry: Array in tools:
		var node := MeshInstance3D.new()
		node.mesh = tools[entry].commit()
		node.material_override = entry[1] if entry[1] is Material else _skins[entry[1]]
		if entry[1] is Material:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		entry[0].add_child(node)
		merged.append(node)
	for label: Label3D in car.find_children("*","Label3D",true,false):
		if label.is_visible_in_tree():
			hidden.append(label)
	for part in hidden:
		part.hide()
	car.set_meta("parts",hidden)
	car.set_meta("merged",merged)


static func _append_colored(tool: SurfaceTool, mesh: Mesh, surface: int, pose: Transform3D, paint: BaseMaterial3D) -> void:
	var data := mesh.surface_get_arrays(surface)
	var tints: Variant = data[Mesh.ARRAY_COLOR] if paint.vertex_color_use_as_albedo else null
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var order: Variant = data[Mesh.ARRAY_INDEX]
	var turn := pose.basis.inverse().transposed()
	for i in (order.size() if order else points.size()):
		var k: int = order[i] if order else i
		var tint := paint.albedo_color
		if tints:
			tint *= tints[k] if paint.vertex_color_is_srgb else (tints[k] as Color).linear_to_srgb()
		tool.set_color(tint)
		tool.set_normal((turn*normals[k]).normalized())
		tool.add_vertex(pose*points[k])


## Wieder das volle Auto: Türen, Haube, Innenraum.
func _split_up(car: Vehicle) -> void:
	for node in car.get_meta("merged",[]):
		node.queue_free()
	for part in car.get_meta("parts",[]):
		if is_instance_valid(part):
			part.show()
	car.remove_meta("merged")
	car.remove_meta("parts")


func _store(car: Vehicle) -> void:
	car.hide()
	car.collision_layer = 0
	car.global_position = PARKED
	car.speed = 0.0
	car.remove_from_group("county_vehicle")
	if car._engine.playing:
		car._engine.stop()


func _wanted_count(player: Node3D) -> int:
	if world.crime.wanted(player.get_multiplayer_authority())>=2:
		return COUNT_CHASE
	if not land.roads.in_city(_xz(player.global_position),40.0):
		return COUNT_COUNTRY
	return COUNT_NIGHT if world.clock.night else COUNT


func _try_spawn() -> void:
	if rides.size()>=LIMIT or world.players.get_child_count()==0:
		return
	var player: Node3D = world.players.get_child(randi()%world.players.get_child_count())
	var centre := _xz(player.global_position)
	var near := 0
	for ride in rides.values():
		near += int(centre.distance_to(_xz(ride.car.global_position))<SIGHT_SEEN+4.0)
	if near>=_wanted_count(player):
		return
	var travel = land.roads.travel
	for attempt in 5:
		var probe := centre+Vector2.from_angle(randf()*TAU)*randf_range(NEAREST_SPAWN,SIGHT-6.0)
		var edge: Dictionary = travel.start_edge(probe)
		if edge.is_empty() or edge.at.distance_to(probe)>26.0:
			continue
		var road: Dictionary = edge.segment
		if _dead_ends.has(road.a) or _dead_ends.has(road.b) or _closed_roads.has(Vector2i(road.a,road.b)) or not travel.graph.are_points_connected(road.a,road.b):
			continue
		var forward := randf()<0.5
		var from: int = road.a if forward else road.b
		var to: int = road.b if forward else road.a
		var way: Vector2 = edge.direction if forward else -edge.direction
		var at: Vector2 = edge.at+travel.right(way)*LANE
		if _on_junction(at) or not _hidden_spot(at) or _occupied(at):
			continue
		_sequence += 1
		var next := _next_node(from,to)
		var model := _pick_model()
		_begin(_sequence,PackedInt32Array([from,to,next]),at,model)
		if not multiplayer.get_peers().is_empty():
			_begin.rpc(_sequence,PackedInt32Array([from,to,next]),at,model)
		return


## Meistens ein gewöhnlicher Wagen. Ab und zu einer der vier Rennfahrer, aber nie zwei auf einmal.
func _pick_model() -> int:
	if (call_racer or randf()<0.09) and not rides.values().any(func(ride): return is_instance_valid(ride.car) and int(ride.car.get_meta("model"))>=Race.FIRST):
		call_racer = false
		return Race.FIRST+randi()%Race.CARS.size()
	for car in _spare:
		if int(car.get_meta("model"))<Race.FIRST:
			return car.get_meta("model")
	return _built


## Neue Strecke für ein Rennen: die Fahrt beginnt bei `at` von vorn (street_race.gd).
@rpc("authority","call_remote","reliable")
func reroute(id: int, nodes: PackedInt32Array, at: Vector2) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	var empty: Array[float] = []
	ride.nodes = nodes
	ride.points = PackedVector3Array()
	ride.length = empty.duplicate()
	ride.pace = empty.duplicate()
	ride.turn = []
	ride.stops = {}
	ride.joints = []
	ride.index = 0
	ride.inside = -1
	ride.erase("fast")
	ride.erase("target")
	for i in nodes.size()-2:
		_append_leg(ride,nodes[i],nodes[i+1],nodes[i+2])
	var best := INF
	for i in ride.points.size():
		var distance := _xz(ride.points[i]).distance_squared_to(at)
		if distance<best:
			best = distance
			ride.gone = ride.length[i]
	ride.speed = 0.0
	ride.side = 0.0
	ride.side_goal = 0.0
	ride.blocked = 0.0
	ride.stuck = 0.0
	ride.wall = INF
	_place(ride,0.0)
	ride.car.reset_physics_interpolation()


## Räumt die Fahrbahn zwischen zwei Stellen einer Strecke (nur Host).
func clear_way(ride: Dictionary, keep: int, from: float, to: float) -> void:
	var spots := PackedVector2Array()
	var gone := from
	while gone<to:
		spots.append(_xz(_point_at(ride,gone)))
		gone += 8.0
	for id: int in rides.keys():
		if id==keep:
			continue
		var at := _xz(rides[id].car.global_position)
		if Array(spots).any(func(spot: Vector2): return spot.distance_squared_to(at)<14.0*14.0):
			_end(id)
			if not multiplayer.get_peers().is_empty():
				_end.rpc(id)
	_tick = 6.0


func _on_junction(at: Vector2) -> bool:
	var graph: AStar2D = land.roads.travel.graph
	return graph.get_point_position(graph.get_closest_point(at)).distance_to(at)<17.0


func _occupied(at: Vector2) -> bool:
	for car in _vehicles:
		if not _gone(car) and _xz(car.global_position).distance_squared_to(at)<13.0*13.0:
			return true
	return world.transit.vehicle_ahead(Vector3(at.x,land._ground_y(at.x,at.y),at.y),Vector2.RIGHT,9.0)


## Darf hier ein Auto auftauchen? Nur, wo es kein Spieler sieht; am Rand der Sichtweite immer.
func _hidden_spot(at: Vector2) -> bool:
	var place := Vector3(at.x,land._ground_y(at.x,at.y)+1.0,at.y)
	for player in world.players.get_children():
		var gap := _xz(player.global_position).distance_to(at)
		if gap<NEAREST_SPAWN or gap<SIGHT-7.0 and _sees(player,place):
			return false
	return true


func _sees(player: Node3D, place: Vector3) -> bool:
	var eye: Vector3 = player.global_position+Vector3.UP*0.7
	var view: Vector3 = player.view_direction() if player.is_multiplayer_authority() else Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	if view.slide(Vector3.UP).normalized().dot(eye.direction_to(place).slide(Vector3.UP).normalized())<0.25:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,place,1)).is_empty()


func _tidy() -> void:
	for id in rides.keys():
		var car: Vehicle = rides[id].car
		if car.wrecked or car.burning or not car._can_run():
			release(car,0)
			continue
		if rides[id].has("race"):
			continue
		var gap := INF
		var seen := false
		for player in world.players.get_children():
			var distance: float = player.global_position.distance_to(car.global_position)
			gap = minf(gap,distance)
			seen = seen or distance<SIGHT_SEEN and distance>SIGHT and _sees(player,car.global_position+Vector3.UP)
		var stuck: float = rides[id].stuck
		var watched: bool = stuck>GIVE_UP*0.6 and world.players.get_children().any(func(player): return player.global_position.distance_to(car.global_position)<SIGHT and _sees(player,car.global_position+Vector3.UP))
		if rides[id].crash>0.0 and gap<220.0:
			_settle_crash(id,rides[id])
		elif gap>SIGHT and not seen or stuck>GIVE_UP or stuck>GIVE_UP*0.6 and gap>20.0 and not watched:
			_end(id)
			if not multiplayer.get_peers().is_empty():
				_end.rpc(id)
	for i in range(_left_cars.size()-1,-1,-1):
		var left: Dictionary = _left_cars[i]
		var car: Vehicle = left.car if is_instance_valid(left.car) else null
		if not car or car.is_queued_for_deletion():
			_left_cars.remove_at(i)
		elif car.driver_id!=0 or car.has_passengers():
			left.since = world.clock.seconds()
		elif world.clock.seconds()-float(left.since)>DESERTED_TIME and world.players.get_children().all(func(player): return player.global_position.distance_to(car.global_position)>140.0):
			_left_cars.remove_at(i)
			_drop(car.name)
			if not multiplayer.get_peers().is_empty():
				_drop.rpc(car.name)


@rpc("authority","call_remote","reliable")
func _drop(label: StringName) -> void:
	var car := get_node_or_null(NodePath(label))
	if car:
		car.queue_free()


@rpc("authority","call_remote","reliable")
func _begin(id: int, nodes: PackedInt32Array, at: Vector2, model: int, gone := -1.0) -> void:
	if rides.has(id):
		return
	var car := _take(id,model)
	var empty: Array[float] = []
	var ride := {"car":car,"seed":id,"nodes":nodes,"points":PackedVector3Array(),"length":empty.duplicate(),"pace":empty.duplicate(),"turn":[],"stops":{},
		"index":0,"gone":0.0,"speed":0.0,"limit":0.0,"side":0.0,"side_goal":0.0,"look":randf()*LOOK_TIME,"blocked":0.0,"stuck":0.0,"stuck_at":0.0,"turned":false,"red":false,"waiting":false,"joints":[],"inside":-1,"queued_at":0.0,"hold_limit":0.0,"wall":INF,"crash":0.0,"attended":0.0,"honk_at":0.0,"passed":-1,"ignore":0,"ignore_until":0.0}
	# Die letzte Straße kommt erst mit _extend dazu, wenn feststeht, wie es weitergeht. Sonst stünde sie
	# doppelt in der Strecke und der Wagen führe am Ende gegen den Verkehr zurück.
	for i in nodes.size()-2:
		if nodes[i+1]>=0:
			_append_leg(ride,nodes[i],nodes[i+1],nodes[i+2])
	rides[id] = ride
	if gone<0.0:
		# An die Stelle auf der ersten Straße, an der es entstehen soll.
		var best := INF
		for i in ride.points.size():
			var distance := _xz(ride.points[i]).distance_squared_to(at)
			if distance<best:
				best = distance
				gone = ride.length[i]
	ride.gone = gone
	ride.speed = 7.0
	car.show()
	car.collision_layer = int(car.get_meta("layer"))
	car.traffic_driver = car.get_meta("figure")
	car.traffic_driver.show()
	car.add_to_group("county_vehicle")
	_place(ride,0.0)
	car.reset_physics_interpolation()


## Gleicher Name auf allen Rechnern, sonst passen Einsteigen und Schäden nicht zusammen.
func _take(id: int, model: int) -> Vehicle:
	var car: Vehicle
	for i in _spare.size():
		if int(_spare[i].get_meta("model"))==model:
			car = _spare.pop_at(i)
			break
	if not car:
		car = _build_car(model)
	car.name = "Ride%d" % id
	car.set_meta("ride",id)
	return car


@rpc("authority","call_remote","reliable")
func _extend(id: int, next: int) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	var nodes: PackedInt32Array = ride.nodes
	nodes.append(next)
	ride.nodes = nodes
	if nodes[-2]>=0:
		_append_leg(ride,nodes[-3],nodes[-2],next)


## Wenden: im Bogen auf die Gegenspur und zurück, woher er kam.
@rpc("authority","call_remote","reliable")
func _turn_back(id: int, at: Vector3, back: Vector3, next: int) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	var travel = land.roads.travel
	var edge: Array = _edge_under(ride,_xz(at))
	var nodes := PackedInt32Array([edge[1],edge[0],next])
	var fresh := {"seed":ride.seed,"points":PackedVector3Array(),"length":[] as Array[float],"pace":[] as Array[float],"turn":[],"stops":{},"joints":[]}
	_append_leg(fresh,nodes[0],nodes[1],next)
	var way := _xz(back).normalized()
	var start := _xz(at)
	var across: Vector2 = travel.right(-way)
	var best := 0
	var nearest := INF
	var goal := start+across*LANE*2.0-way*1.5
	for i in fresh.points.size():
		var gap := _xz(fresh.points[i]).distance_squared_to(goal)
		if gap<nearest:
			nearest = gap
			best = i
	var target := _xz(fresh.points[best])
	for key in ["points","length","pace","turn"]:
		ride[key] = fresh[key].duplicate()
		ride[key].clear()
	ride.stops = {}
	for share in [0.0,0.17,0.33,0.5,0.67,0.83,1.0]:
		_append_point(ride,_bow(start,way,across,target,share),0,3.2)
	var shift: float = ride.length[-1]-float(fresh.length[best])
	for i in range(best+1,fresh.points.size()):
		_append_point(ride,_xz(fresh.points[i]),int(fresh.stops.get(i,0)),fresh.pace[i],fresh.turn[i])
	ride.joints = []
	for joint in fresh.joints:
		if joint[0]>fresh.length[best]:
			ride.joints.append([joint[0]+shift,joint[1]+shift,joint[2]])
	ride.inside = -1
	ride.queued_at = 0.0
	ride.wall = INF
	ride.nodes = nodes
	ride.index = 0
	ride.gone = 0.0
	ride.erase("target")
	ride.side = 0.0
	ride.side_goal = 0.0
	ride.blocked = 0.0
	ride.stuck_at = 0.0


static func _bow(start: Vector2, way: Vector2, across: Vector2, target: Vector2, share: float) -> Vector2:
	var far := start+way*4.5
	return start.bezier_interpolate(far,far+across*LANE*2.0,target,share)


## Auf welchem Stück seiner Strecke er gerade ist.
func _edge_under(ride: Dictionary, at: Vector2) -> Array:
	var best := INF
	var result := [ride.nodes[0],ride.nodes[1]]
	for i in ride.nodes.size()-1:
		if ride.nodes[i+1]<0:
			break
		for point: Vector2 in land.roads.travel.lanes[Vector2i(ride.nodes[i],ride.nodes[i+1])]:
			var gap := point.distance_squared_to(at)
			if gap<best:
				best = gap
				result = [ride.nodes[i],ride.nodes[i+1]]
	return result


func _try_turn(id: int, ride: Dictionary) -> void:
	var car: Vehicle = ride.car
	var at := _xz(car.global_position)
	var way := _xz(-car.global_basis.z).normalized()
	var edge := _edge_under(ride,at)
	var graph: AStar2D = land.roads.travel.graph
	# Nur auf freier Strecke, nie in der Schlange vor einer Kreuzung.
	if _dead_ends.has(edge[0]) or graph.get_point_position(edge[1]).distance_to(at)<38.0 or graph.get_point_position(edge[0]).distance_to(at)<24.0 or not _oncoming_clear(car,at,way):
		return
	# Platz für den ganzen Bogen?
	var across: Vector2 = land.roads.travel.right(-way)
	var bow := PackedVector2Array()
	for share in 9:
		bow.append(_bow(at,way,across,at+across*LANE*2.0-way*1.5,share/8.0))
	bow.append(at+across*LANE*2.0-way*5.0)
	for other in _vehicles:
		if other!=car and not _gone(other) and _touch(bow,0.0,other,_half_length(other)+1.3)<INF:
			return
	ride.turned = true
	var next := _next_node(edge[1],edge[0])
	var back := car.global_basis.z
	_turn_back(id,car.global_position,back,next)
	if not multiplayer.get_peers().is_empty():
		_turn_back.rpc(id,car.global_position,back,next)


@rpc("authority","call_remote","reliable")
func _end(id: int) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	rides.erase(id)
	if is_instance_valid(ride.car):
		ride.car.traffic_driver = null
		ride.car.race_safe = false
		ride.car.remove_meta("crash")
		# Beschädigte kommen nicht zurück in den Vorrat.
		if ride.has("dead") or ride.car.condition.x<99.0 or _spare.size()>=COUNT:
			ride.car.queue_free()
		else:
			_store(ride.car)
			_spare.append(ride.car)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_progress(state: PackedFloat32Array) -> void:
	for i in range(0,state.size(),4):
		var ride: Dictionary = rides.get(int(state[i]),{})
		if not ride.is_empty():
			ride.target = state[i+1]
			ride.speed = state[i+2]
			ride.side_goal = state[i+3]


func sync_peer(peer: int) -> void:
	for id in rides:
		_begin.rpc_id(peer,id,rides[id].nodes,Vector2.ZERO,int(rides[id].car.get_meta("model")),rides[id].gone)
		if rides[id].has("dead"):
			_driver_dead.rpc_id(peer,id,int(rides[id].dead),Vector3.INF,Vector3.ZERO)


## Der Wagen gehört nicht mehr zum Verkehr: gestohlen, Fahrer vertrieben, zerstört.
func release(car: Node3D, thief: int) -> bool:
	for id in rides:
		if rides[id].car==car:
			_release(id)
			if multiplayer.is_server():
				_left_cars.append({"car":car,"since":world.clock.seconds()})
				if not multiplayer.get_peers().is_empty():
					_release.rpc(id)
				if car.has_meta("dead_driver"):
					if not car.wrecked:
						pull_out(car)
				elif not car.wrecked:
					world.population.leave_car(car.exit_position(),car.global_rotation.y,thief,int(car.get_meta("model")))
			return true
	return false


# ---------------------------------------------------------------- Fahrer erschossen oder erschlagen

## Trifft die Linie einen Fahrer im Verkehr? {car,position,distance} oder leer. wide: Schläge treffen großzügiger.
func driver_on_line(from: Vector3, direction: Vector3, reach: float, wide := 0.0) -> Dictionary:
	var best := {}
	for ride: Dictionary in rides.values():
		var car: Vehicle = ride.car
		if not is_instance_valid(car) or ride.has("dead") or not is_instance_valid(car.traffic_driver) or car.wrecked:
			continue
		var seat := car.crew_seat_position(0)
		var middle := seat+car.global_basis.y*0.4-from
		var along := middle.dot(direction)
		if along<-1.0 or along>reach+1.0 or middle.length_squared()-along*along>1.0:
			continue
		for region: Vector2 in [Vector2(0.57,0.19),Vector2(0.26,0.26)]:
			var center := seat+car.global_basis.y*region.x
			var offset := center-from
			var projection := offset.dot(direction)
			var size := region.y+wide
			var radial := offset.length_squared()-projection*projection
			if radial>size*size:
				continue
			var distance := maxf(0.0,projection-sqrt(size*size-radial))
			if projection<0.0 or distance>reach or not best.is_empty() and distance>=best.distance:
				continue
			var point := from+direction*distance
			if car.cabin_allows_shot(from,center if wide>0.0 else point):
				best = {"car":car,"position":point,"distance":distance,"head":region.y<0.2}
	return best


## Nur Host. Der Fahrer sackt zusammen, der Wagen rollt aus und bleibt mit der Leiche stehen.
func kill_driver(car: Node3D, peer: int, at: Vector3, from: Vector3, power: int, head: bool) -> bool:
	var ride := _ride_of(car)
	if not multiplayer.is_server() or ride.is_empty() or ride.has("dead") or car.wrecked:
		return false
	ride.killer = peer
	var wound := (Gore.fatal_parts(power,Vector3(0,1.5,0)) if head else power<<8) & (Gore.HEAD|(7<<8))
	var push := from.direction_to(at)*2.2
	var id := int(car.get_meta("ride"))
	_driver_dead(id,wound,at,push)
	if not multiplayer.get_peers().is_empty():
		_driver_dead.rpc(id,wound,at,push)
	if int(car.get_meta("model"))>=Race.FIRST:
		world.races.fallen(int(car.get_meta("model")),peer)
	if peer>0:
		world.crime.killed(peer,false,at)
	return true


## Ein Schlag durch das Fenster. Schwere Schläge töten, leichte erst der dritte.
func strike_driver(car: Node3D, peer: int, at: Vector3, from: Vector3, heavy: bool) -> bool:
	var ride := _ride_of(car)
	if ride.is_empty() or ride.has("dead"):
		return false
	ride.bruises = int(ride.get("bruises",0))+(2 if heavy else 1)
	if ride.bruises<9:
		world.gore.hit(at,from.direction_to(at),1)
		scare(from)
		return true
	return kill_driver(car,peer,at,from,1,false)


@rpc("authority","call_remote","reliable")
func _driver_dead(id: int, wound: int, at: Vector3, push: Vector3) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty() or ride.has("dead") or not is_instance_valid(ride.car):
		return
	ride.dead = wound
	var car: Vehicle = ride.car
	if car.has_meta("figure"):
		preload("res://voice_bank.gd").hush(car.get_meta("figure"))
		car.get_meta("figure").queue_free()
		car.remove_meta("figure")
	var model := int(car.get_meta("model"))
	var figure := _seat_figure(car,model)
	_slump(figure,wound)
	Merge.merge(figure)
	_hide_far(figure)
	# Tote reden nicht und handeln nicht mehr.
	for rig in figure.find_children("MerchantRig","",true,false):
		rig.remove_from_group("merchant")
		rig.set_process(false)
	car.traffic_driver = null
	car.set_meta("dead_driver",{"figure":figure,"model":model,"wound":wound,"killer":int(ride.get("killer",0))})
	if at.is_finite():
		world.gore.death(at,push,wound,figure._skin_material.albedo_color,figure._hair_material.albedo_color)
		world.gore.hit(at,push,maxi(1,wound>>8))


## Vornüber auf dem Lenkrad, Kopf auf der Brust, Arme hängen.
func _slump(figure: Node3D, wound: int) -> void:
	figure._torso.rotation.x -= 0.26
	figure._torso.rotation.z += 0.16
	figure._head.rotation.x -= 0.50
	figure._head.rotation.z += 0.28
	for side in 2:
		figure._arms[side].rotation = Vector3(1.02,0,0.10 if side==1 else -0.10)
		figure._forearms[side].rotation = Vector3(0.42,0,0)
	for key in ["crew_body","crew_body_female"]:
		if figure.has_meta(key):
			(figure.get_meta(key) as ShaderMaterial).set_shader_parameter("blood",0.58)
	if (wound&Gore.HEAD)!=0:
		figure._head.hide()
		for layer in [[Vector3(0.10,0.05,0.10),"#a30408"],[Vector3(0.035,0.075,0.035),"#ddd0b4"]]:
			Props.box(figure._head.get_parent(),layer[0],figure._head.position,Props.material(layer[1],0.0,0.30))


## Der Wagen steht (nur Host): Er gehört nicht mehr zum Verkehr, unter der Tür sammelt sich Blut.
func _rolled_out(id: int) -> void:
	var ride: Dictionary = rides[id]
	var car: Vehicle = ride.car
	_release(id)
	if not multiplayer.get_peers().is_empty():
		_release.rpc(id)
	_left_cars.append({"car":car,"since":world.clock.seconds()})
	var at: Vector3 = world.population._ground(_xz(car.exit_position()))
	_drip(at)
	if not multiplayer.get_peers().is_empty():
		_drip.rpc(at)
	world.gore.add_scene(at,int(ride.get("killer",0)))


@rpc("authority","call_remote","reliable")
func _drip(at: Vector3) -> void:
	world.gore.pool(at,0.42)


## Leiche aus dem Wagen ziehen (nur Host): Daneben liegt danach eine ganz normale Leiche.
func pull_out(car: Node3D) -> void:
	var body: Dictionary = car.get_meta("dead_driver")
	var path := get_path_to(car)
	_clear_seat(path)
	if not multiplayer.get_peers().is_empty():
		_clear_seat.rpc(path)
	world.population.leave_corpse(car.exit_position(),car.global_rotation.y,int(body.model),int(body.wound),int(body.killer))


@rpc("authority","call_remote","reliable")
func _clear_seat(path: NodePath) -> void:
	var car := get_node_or_null(path) as Node3D
	if car and car.has_meta("dead_driver"):
		var figure: Variant = car.get_meta("dead_driver").figure
		if is_instance_valid(figure):
			figure.queue_free()
		car.remove_meta("dead_driver")


@rpc("authority","call_remote","reliable")
func _release(id: int) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	rides.erase(id)
	var car: Vehicle = ride.car
	if not is_instance_valid(car):
		return
	if car.has_meta("figure"):
		car.get_meta("figure").queue_free()
		car.remove_meta("figure")
	car.remove_meta("commuter")
	car.remove_meta("ride")
	car.remove_meta("crash")
	_split_up(car)
	car.traffic_driver = null
	car.speed = 0.0
	car.blink(0,0.0)
	car.set_physics_process(true)
	car.set_process(true)
	car._limit_detail(car,car.DETAIL_DISTANCE)
	if car.has_meta("dead_driver"):
		car.set_meta("abandoned",true)
		car._limit_detail(car.get_meta("dead_driver").figure,DRIVER_DETAIL)
	if is_instance_valid(car._distance_mesh):
		car._distance_mesh.visibility_range_begin = car.DETAIL_DISTANCE


func scare(at: Vector3) -> void:
	_scared_at = at
	_scared_until = world.clock.seconds()+12.0


# ---------------------------------------------------------------- Fahren

func _look_around() -> void:
	_vehicles.clear()
	for car: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		if car.visible and SimLod.distance_squared(car.global_position)<130.0*130.0:
			_vehicles.append(car)
	if multiplayer.is_server():
		_people = world.population._crossing_people()


func _advance(id: int, ride: Dictionary, delta: float) -> void:
	var car: Vehicle = ride.car
	if not is_instance_valid(car):
		rides.erase(id)
		return
	var length: Array = ride.length
	if multiplayer.is_server():
		if ride.gone>float(length[-1])-45.0:
			var nodes: PackedInt32Array = ride.nodes
			if nodes[-1]>=0:
				var next := _next_node(nodes[-2],nodes[-1])
				_extend(id,next)
				if not multiplayer.get_peers().is_empty():
					_extend.rpc(id,next)
			elif ride.gone>=float(length[-1])-0.5:
				# Durch das Tor am Kartenrand hinaus
				_end(id)
				if not multiplayer.get_peers().is_empty():
					_end.rpc(id)
				return
		var racing: bool = ride.has("race")
		if racing:
			world.races.drive(id,ride,delta)
			ride.gone += ride.speed*delta
			_finish_step(car,ride,delta)
			world.races.collide(id,ride,delta)
			return
		ride.look -= delta
		if ride.look<=0.0:
			ride.look = LOOK_TIME
			_decide(ride,LOOK_TIME)
			if absf(ride.gone-ride.stuck_at)>2.5:
				ride.stuck_at = ride.gone
				ride.stuck = 0.0
			elif ride.waiting or ride.crash>0.0:
				pass # In der Schlange vor einer Ampel oder Kreuzung steckt niemand fest.
			else:
				ride.stuck += LOOK_TIME
				if ride.stuck>TURN_AFTER and not ride.turned:
					_try_turn(id,ride)
		var limit: float = ride.limit
		if ride.has("dead"):
			# Niemand bremst: Er rollt aus.
			limit = 0.0
			ride.speed = move_toward(ride.speed,0.0,delta*3.2)
			if ride.speed<0.05:
				ride.speed = 0.0
				_place(ride,delta)
				_rolled_out(id)
				return
		else:
			ride.speed = move_toward(ride.speed,limit,delta*(3.0 if limit>ride.speed else 9.0))
		# Nie in den Wagen davor hinein, egal wie schnell sich die Lage geändert hat.
		var next_gone: float = ride.gone+ride.speed*delta
		if next_gone>ride.wall:
			next_gone = maxf(ride.gone,ride.wall)
			ride.speed = 0.0
		ride.gone = next_gone
	else:
		ride.gone += ride.speed*delta
		if ride.has("target"):
			ride.target += ride.speed*delta
			var error: float = ride.target-ride.gone
			ride.gone = ride.target if absf(error)>12.0 else ride.gone+error*minf(1.0,delta*3.0)
		ride.look -= delta
		if ride.look<=0.0:
			ride.look = LOOK_TIME
			_dress(car,ride,world.clock.seconds())
	_finish_step(car,ride,delta)


func _finish_step(_car: Vehicle, ride: Dictionary, delta: float) -> void:
	ride.gone = minf(ride.gone,float(ride.length[-1]))
	_place(ride,delta)


func _place(ride: Dictionary, delta: float) -> void:
	var car: Vehicle = ride.car
	var points: PackedVector3Array = ride.points
	var length: Array = ride.length
	var index: int = ride.index
	while index<points.size()-2 and float(length[index+1])<ride.gone:
		index += 1
	while index>0 and float(length[index])>ride.gone:
		index -= 1
	ride.index = index
	var a := points[index]
	var b := points[index+1]
	var at := a.lerp(b,clampf((ride.gone-float(length[index]))/maxf(0.01,float(length[index+1])-float(length[index])),0.0,1.0))
	# Blick auf einen Punkt etwas voraus: weiche Kurven statt Knicke.
	var ahead := _point_at(ride,ride.gone+3.2)
	var behind := _point_at(ride,ride.gone-1.4)
	var way := ahead-behind
	if way.length_squared()<0.01:
		way = b-a
	way = way.normalized()
	var racing: bool = ride.has("race")
	ride.side = move_toward(ride.side,ride.side_goal,delta*minf(6.5 if racing else 2.4,maxf(absf(ride.speed)*0.85,1.4 if racing else 0.0)))
	var left := Vector3.UP.cross(way).normalized()
	at += left*ride.side
	var steer: float = clampf((ride.side_goal-ride.side)*0.35,-0.42,0.42)*minf(1.0,ride.speed*0.6)
	if racing or ride.get("lean",0.0)!=0.0:
		# Rennfahrer driften: Die Nase zeigt schon in die Kurve, das Heck kommt nach.
		var goal := 0.0
		if racing and ride.speed>7.5:
			var next := _point_at(ride,ride.gone+4.0+ride.speed*0.75)-_point_at(ride,ride.gone+3.0+ride.speed*0.5)
			var bend := Vector2(way.x,way.z).angle_to(Vector2(next.x,next.z))
			goal = -signf(bend)*0.75*smoothstep(0.16,0.75,absf(bend))
		ride.lean = move_toward(lerpf(ride.get("lean",0.0),goal,1.0-exp(-5.0*delta)),goal,delta*0.15)
		car.slip = ride.lean
		steer += ride.lean
	if ride.get("whirl",0.0)>0.0:
		# PIT: einmal um die eigene Achse.
		ride.whirl = maxf(0.0,ride.whirl-delta/1.5)
		var share := 1.0-float(ride.whirl)
		steer += float(ride.whirl_side)*TAU*(1.0-pow(1.0-share,2.2))
	if racing:
		# Für die Zusammenstöße im Rennen zählt die genaue Lage, auch wenn das Bild unten ausgelassen wird.
		ride.pose = Transform3D(Basis.looking_at(way.rotated(Vector3.UP,steer),Vector3.UP),at)
	ride.passed = ride.turn[mini(index+3,ride.turn.size()-1)]
	# Ein Auto hat rund 70 Teile, das Versetzen ist das Teure daran. Außerhalb des Bilds reicht jedes dritte Mal.
	if SimLod.aside(at,6.0) and car.global_position.distance_squared_to(at)<4.0 and (SimLod.tick+int(ride.get("beat",hash(car.name))))%3!=0:
		return
	var pose := Basis.looking_at(way.rotated(Vector3.UP,steer),Vector3.UP)
	car.global_transform = Transform3D(pose,at)
	car.speed = ride.speed
	if SimLod.distance_squared(at)<DETAIL*DETAIL:
		for wheel in car._wheels:
			wheel.rotation.x -= ride.speed*delta/0.34


func _point_at(ride: Dictionary, gone: float) -> Vector3:
	var length: Array = ride.length
	var index: int = ride.index
	while index<length.size()-2 and float(length[index+1])<gone:
		index += 1
	while index>0 and float(length[index])>gone:
		index -= 1
	return ride.points[index].lerp(ride.points[index+1],clampf((gone-float(length[index]))/maxf(0.01,float(length[index+1])-float(length[index])),0.0,1.0))


## Fünfmal je Sekunde: Wie schnell darf ich, was steht im Weg, muss ich ausweichen?
func _decide(ride: Dictionary, delta: float) -> void:
	var car: Vehicle = ride.car
	var now: float = world.clock.seconds()
	var at := _xz(car.global_position)
	var way := _xz(-car.global_basis.z).normalized()
	var height := car.global_position.y
	var index: int = ride.index
	var limit: float = ride.pace[index]
	var panic := now<_scared_until and car.global_position.distance_squared_to(_scared_at)<60.0*60.0
	if panic:
		limit = maxf(limit*1.6,13.0)
	ride.red = false
	# Vor Kurven und roten Ampeln bremsen
	var i := index+1
	while i<ride.points.size():
		var gap: float = float(ride.length[i])-ride.gone
		if gap>32.0:
			break
		limit = minf(limit,sqrt(pow(float(ride.pace[i])*(1.25 if panic else 1.0),2.0)+2.0*3.5*maxf(0.0,gap)))
		if ride.stops.has(i) and gap> -0.2 and not panic and not world.clock.cars_may_cross(ride.stops[i]==2):
			ride.red = true
			limit = minf(limit,0.0 if gap<0.5 else sqrt(2.0*4.0*maxf(0.0,gap-0.3)))
		i += 1
	# Links abbiegen: erst den Gegenverkehr durchlassen, vor der Kreuzung.
	for k in range(index+1,mini(index+7,ride.turn.size())):
		if ride.turn[k]==-1 and ride.turn[k-1]!=-1:
			var gap: float = float(ride.length[k])-ride.gone
			if gap<16.0 and ride.blocked<9.0 and _oncoming(car,at,way):
				limit = minf(limit,0.0 if gap<0.8 else sqrt(2.0*4.0*maxf(0.0,gap-0.5)))
				if gap<1.2:
					ride.waited = float(ride.get("waited",0.0))+delta
				if float(ride.get("waited",0.0))>8.0:
					limit = 4.0
			elif gap<1.2:
				ride.waited = 0.0
			break
	var own := _half_length(car)
	var reach: float = 7.0+ride.speed*1.6+own
	var side: float = ride.side
	var trail := _trail(ride,reach+3.0)
	var stopped_by := 0
	var swerve := 0.0
	var make_way := false
	var free := INF
	ride.waiting = ride.red
	for other in _vehicles:
		if other==car or _gone(other) or absf(other.global_position.y-height)>2.2:
			continue
		var offset := _xz(other.global_position)-at
		if offset.length_squared()>34.0*34.0:
			continue
		var along := offset.dot(way)
		if other.get("siren_on") and along<2.0:
			make_way = true
		if along< -7.0:
			continue
		var across := way.cross(offset)
		var length := _half_length(other)
		var crashed: bool = other.has_meta("crash")
		var standing: bool = absf(other.speed)<0.4 and (crashed or other.has_meta("post") or not other.has_meta("commuter") and not is_instance_valid(other.traffic_driver) and (other.driver_id==0 or ride.blocked>5.0))
		if standing and along<20.0 and absf(across)<2.4:
			# Stehendes Auto: links vorbei, wenn nichts entgegenkommt. Ist es zu nah zum Ausscheren, geht das nicht.
			var room := along-own-length
			if _oncoming_clear(car,at,way) and (room>3.0 or side>2.2 or along<0.0):
				swerve = 3.6
				if side<3.0 and room>-0.5:
					limit = minf(limit,maxf(2.6,room*0.8))
				if side>2.2 or room>3.4-side*0.9:
					continue
		if other.get_instance_id()==ride.ignore and now<ride.ignore_until:
			continue
		var gap := _touch(trail,side,other,length)
		if gap==INF or gap<0.8 and along<0.3:
			continue
		var facing := _xz(-other.global_basis.z).dot(way)
		var room := gap-own-(3.6 if standing else 0.7)
		var pace := maxf(0.0,other.speed*facing)
		limit = minf(limit,sqrt(2.0*4.5*maxf(0.0,room)+pace*pace*0.85) if room>0.0 else 0.0 if room<0.4-0.6 else pace*0.6)
		free = minf(free,maxf(0.0,gap-own-0.25)+pace*LOOK_TIME*1.5)
		if room<2.5 and pace<0.6:
			stopped_by = maxi(stopped_by,3 if other.driver_id!=0 else 2) if stopped_by!=1 else 1
			if other.driver_id!=0 and not crashed and not other.wrecked:
				stopped_by = 1
			var lead := _ride_of(other)
			if not lead.is_empty():
				ride.waiting = ride.waiting or lead.waiting
			elif ride.blocked>6.0 and is_instance_valid(other.traffic_driver) and facing<0.8:
				# Bewohner oder Streife, und beide warten aufeinander.
				ride.ignore = other.get_instance_id()
				ride.ignore_until = now+4.0
	# Kommt mir jemand auf meiner Spur entgegen: hart bremsen und nach rechts ausweichen.
	for other in _vehicles:
		if other==car or _gone(other) or absf(other.speed)<1.5 or other.has_meta("ride") or absf(other.global_position.y-height)>2.2:
			continue
		var offset := _xz(other.global_position)-at
		var along := offset.dot(way)
		var motion := _xz(-other.global_basis.z).normalized()*float(other.speed)
		var closing := float(ride.speed)-motion.dot(way)
		if along<2.0 or along>46.0 or motion.dot(way)>-1.0 or closing<1.0:
			continue
		var meet := along/closing
		if meet<3.2 and absf(way.cross(offset+motion*meet))<2.4:
			limit = minf(limit,sqrt(2.0*7.0*maxf(0.0,along*0.45-5.0)))
			swerve = -1.7
	if not _may_enter(ride,own,now):
		limit = minf(limit,ride.hold_limit)
		ride.waiting = true
	ride.wall = ride.gone+free
	for player in world.players.get_children():
		if player.car_pose>0.03 or absf(player.global_position.y-height)>2.5:
			continue
		var offset := _xz(player.global_position)-at
		var along := offset.dot(way)
		if along>0.0 and along<reach and absf(way.cross(offset))<1.75:
			limit = minf(limit,sqrt(2.0*6.0*maxf(0.0,along-4.4)))
			if along<8.0:
				stopped_by = 1
				# Einmal angesetzt, wird auch vorbeigefahren; sonst rückte er nur zentimeterweise vor.
				if ride.blocked>7.0 and _oncoming_clear(car,at,way):
					ride.passing_until = now+6.0
				if now<float(ride.get("passing_until",0.0)):
					swerve = 3.5
					limit = maxf(limit,2.5)
	for person in _people:
		var offset := person-at
		var along := offset.dot(way)
		if along>0.0 and along<reach and absf(way.cross(offset))<2.0:
			limit = minf(limit,sqrt(2.0*6.0*maxf(0.0,along-4.6)))
	if world.transit.vehicle_ahead(car.global_position,way,4.0+minf(6.0,ride.speed*0.7)):
		limit = 0.0
	if make_way and swerve==0.0:
		swerve = -1.5
		limit = minf(limit,3.5)
	if int(car.get_meta("model"))>=Race.FIRST:
		limit = minf(limit,_chat_speed(car,ride,delta))
	ride.side_goal = swerve
	if ride.crash>0.0 or ride.has("dead"):
		limit = 0.0
		ride.side_goal = side
	ride.limit = maxf(0.0,limit)
	ride.blocked = ride.blocked+delta if ride.speed<0.5 and limit<0.5 and stopped_by>0 else 0.0
	if ride.waiting:
		# An der roten Ampel hupt niemand; nach Grün hat der Vordermann noch einen Moment.
		ride.honk_at = maxf(ride.honk_at,now+2.8)
	if stopped_by==1 and not ride.waiting and ride.crash<=0.0 and not ride.has("dead") and ride.blocked>1.2 and now>ride.honk_at:
		ride.honk_at = now+randf_range(2.2,5.0)
		_honk(car.name)
		if not multiplayer.get_peers().is_empty():
			_honk.rpc(car.name)
	_dress(car,ride,now)


## Rennfahrer bleiben neben einem Spieler stehen, der auf gleicher Höhe anhält, aber nicht ewig.
func _chat_speed(car: Vehicle, ride: Dictionary, delta: float) -> float:
	for player in world.players.get_children():
		var own: Node3D = player.vehicle if is_instance_valid(player.vehicle) else null
		if not own or own.get("driver_id")!=player.get_multiplayer_authority() or absf(own.speed)>7.0:
			continue
		var gap := car.to_local(own.global_position)
		if absf(gap.x)<6.2 and gap.z<9.0 and gap.z> -7.0:
			ride.chat = float(ride.get("chat",0.0))+delta
			return INF if ride.chat>25.0 else maxf(0.0,absf(own.speed)-(1.5 if gap.z>1.0 else 0.0))
	ride.chat = maxf(0.0,float(ride.get("chat",0.0))-delta*0.2)
	return INF


func _half_length(car: Node3D) -> float:
	return 2.85 if car.get("civilian_style")=="bigvan" else 2.1


func _ride_of(car: Node3D) -> Dictionary:
	return rides.get(int(car.get_meta("ride")),{}) if car.has_meta("ride") else {}


## Punkte auf der eigenen Strecke voraus, alle TRAIL Meter.
func _trail(ride: Dictionary, reach: float, from := 0.0) -> PackedVector2Array:
	var result := PackedVector2Array()
	var points: PackedVector3Array = ride.points
	var length: Array = ride.length
	var index: int = ride.index
	var gone := from
	while gone<=reach:
		var goal: float = ride.gone+gone
		if goal>float(length[-1]):
			break
		while index<points.size()-2 and float(length[index+1])<goal:
			index += 1
		var at := points[index].lerp(points[index+1],clampf((goal-float(length[index]))/maxf(0.01,float(length[index+1])-float(length[index])),0.0,1.0))
		result.append(Vector2(at.x,at.z))
		gone += TRAIL
	return result


## Wie weit voraus die eigene Spur an diesen Wagen stößt, INF, wenn gar nicht. Gemessen am gedrehten
## Kasten des anderen, damit auch lange und quer stehende Wagen stimmen.
func _touch(trail: PackedVector2Array, side: float, other: Node3D, length: float) -> float:
	var centre := _xz(other.global_position)
	var forward := _xz(-other.global_basis.z).normalized()
	for i in trail.size():
		if not _covers(_beside(trail,i,side),centre,forward,length):
			continue
		if i==0:
			return 0.0
		# Zwischen den beiden Punkten genau nachsehen, sonst wäre der Abstand bis zu TRAIL Meter falsch.
		var near := _beside(trail,i-1,side)
		var far := _beside(trail,i,side)
		var low := 0.0
		var high := 1.0
		for step in 4:
			var middle := (low+high)*0.5
			if _covers(near.lerp(far,middle),centre,forward,length):
				high = middle
			else:
				low = middle
		return (i-1+low)*TRAIL
	return INF


static func _beside(trail: PackedVector2Array, i: int, side: float) -> Vector2:
	if side==0.0:
		return trail[i]
	var way := (trail[mini(i+1,trail.size()-1)]-trail[maxi(0,i-1)]).normalized()
	return trail[i]+Vector2(way.y,-way.x)*side


static func _covers(at: Vector2, centre: Vector2, forward: Vector2, length: float) -> bool:
	var offset := at-centre
	return absf(offset.dot(forward))<length+0.35 and absf(forward.cross(offset))<2.02


## Kreuzung: Hinein darf nur, wessen Weg den der Wagen darin nicht schneidet, und nur, wenn dahinter
## Platz ist. Wer zuerst da war, fährt zuerst.
func _may_enter(ride: Dictionary, own: float, now: float) -> bool:
	while not ride.joints.is_empty() and ride.gone>float(ride.joints[0][1])+own:
		ride.joints.pop_front()
	if ride.joints.is_empty():
		return true
	var joint: Array = ride.joints[0]
	var ahead: float = float(joint[0])-ride.gone-own
	if ahead<0.6 or ahead>18.0:
		ride.inside = joint[2] if ahead<0.6 else -1
		ride.queued_at = 0.0
		return true
	ride.inside = -1
	if ride.red:
		return true
	if ride.queued_at<=0.0:
		ride.queued_at = now
	ride.hold_limit = 0.0 if ahead<1.0 else sqrt(2.0*4.5*maxf(0.0,ahead-0.9))
	var mine := PackedVector2Array()
	var exit := PackedVector2Array()
	for id in rides:
		var other: Dictionary = rides[id]
		if other.car==ride.car or other.joints.is_empty() or other.joints[0][2]!=joint[2]:
			continue
		var first: bool = other.inside==joint[2] or other.queued_at>0.0 and not other.red and (other.queued_at<ride.queued_at or other.queued_at==ride.queued_at and int(id)<int(ride.seed)) and now-ride.queued_at<9.0
		if not first or other.nodes==ride.nodes and other.gone>ride.gone and other.joints[0][0]==joint[0]:
			continue
		if mine.is_empty():
			mine = _trail(ride,float(joint[1])-ride.gone+4.0,maxf(0.0,float(joint[0])-ride.gone-1.0))
		var theirs := _trail(other,float(other.joints[0][1])-other.gone+4.0,maxf(-0.0,float(other.joints[0][0])-other.gone-1.0) if other.inside!=joint[2] else 0.0)
		for a in mine:
			for b in theirs:
				if a.distance_squared_to(b)<2.5*2.5:
					return false
	# Hinter der Kreuzung staut es sich: davor warten, statt sie zu blockieren.
	exit = _trail(ride,float(joint[1])-ride.gone+own*2.0+1.5,float(joint[1])-ride.gone)
	for other in _vehicles:
		if other!=ride.car and not _gone(other) and absf(other.speed)<1.2 and _xz(other.global_position).distance_squared_to(exit[0] if not exit.is_empty() else Vector2.INF)<12.0*12.0 and _touch(exit,0.0,other,_half_length(other))<INF:
			return false
	return true


func _oncoming(car: Node3D, at: Vector2, way: Vector2) -> bool:
	for other in _vehicles:
		if other==car or _gone(other) or absf(other.speed)<1.0 or _xz(-other.global_basis.z).dot(way)> -0.6:
			continue
		var offset := _xz(other.global_position)-at
		var along := offset.dot(way)
		var across := way.cross(offset)
		if along>4.0 and along<38.0 and across< -1.5 and across> -13.0:
			return true
	return false


## Links vorbei: Kommt auf der Gegenspur jemand?
func _oncoming_clear(car: Node3D, at: Vector2, way: Vector2) -> bool:
	for other in _vehicles:
		if other==car or _gone(other):
			continue
		var offset := _xz(other.global_position)-at
		var along := offset.dot(way)
		var across := way.cross(offset)
		if along> -4.0 and along<34.0 and across< -1.9 and across> -7.5 and (absf(other.speed)>0.4 or other.has_meta("commuter")):
			return false
	return true


## Zusammenstoß: Der Wagen bleibt mit Warnblinker stehen, bis die Polizei ihn sich angesehen hat (nur Host).
func crashed(car: Node3D, by: Node3D = null) -> void:
	var ride := _ride_of(car)
	if ride.is_empty() or ride.crash>0.0:
		return
	if ride.has("race") and world.races.bumped(int(car.get_meta("ride")),ride,by):
		return
	_set_crash(int(car.get_meta("ride")),world.clock.seconds())
	if not multiplayer.get_peers().is_empty():
		_set_crash.rpc(int(car.get_meta("ride")),world.clock.seconds())


@rpc("authority","call_remote","reliable")
func _set_crash(id: int, since: float) -> void:
	var ride: Dictionary = rides.get(id,{})
	if ride.is_empty():
		return
	ride.crash = since
	ride.attended = 0.0
	if since>0.0:
		ride.car.set_meta("crash",true)
		ride.speed = 0.0
	else:
		ride.car.remove_meta("crash")
		ride.stuck = 0.0


## War schon eine Streife da? Dann darf er nach kurzer Zeit weiter.
func _settle_crash(id: int, ride: Dictionary) -> void:
	for unit in world.population._dispatches:
		if unit.role=="police" and unit.crew.any(func(officer): return is_instance_valid(officer) and officer.health>0 and officer.visible and not is_instance_valid(officer.seated_car) and officer.global_position.distance_to(ride.car.global_position)<14.0):
			ride.attended += 0.3
			break
	if ride.attended>CRASH_CHECK or world.clock.seconds()-ride.crash>CRASH_WAIT:
		_set_crash(id,0.0)
		if not multiplayer.get_peers().is_empty():
			_set_crash.rpc(id,0.0)


@rpc("authority","call_remote","unreliable")
func _honk(label: StringName) -> void:
	var car := get_node_or_null(NodePath(label)) as Node3D
	if car and SimLod.distance_squared(car.global_position)<60.0*60.0:
		world.taxi._honk(car)


## Blinker und Motor, nur in der Nähe.
func _dress(car: Vehicle, ride: Dictionary, now: float) -> void:
	var near := SimLod.distance_squared(car.global_position)<42.0*42.0
	if ride.crash>0.0:
		for lamp in car.lamps:
			lamp.visible = near and fposmod(now,0.9)<0.45
	else:
		car.blink(int(ride.passed) if near else 0,now)
	if near and ride.speed>0.4:
		car._engine.pitch_scale = 0.72+minf(ride.speed,21.0)*0.035
		car._engine.max_distance = 45.0
		car._engine.volume_db = -23.0
		if not car._engine.playing:
			car._engine.play()
	elif car._engine.playing:
		car._engine.stop()


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


func reset() -> void:
	for id in rides.keys():
		_end(id)
	for left in _left_cars:
		if is_instance_valid(left.car):
			left.car.queue_free()
	_left_cars.clear()
	_scared_until = -1.0
