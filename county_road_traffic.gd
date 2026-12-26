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
const PARKED := Vector3(0,-600,0)
const DESERTED_TIME := 90.0
## Kommt ein Fahrer nicht voran (rote Ampeln zählen nicht), versucht er nach TURN_AFTER Sekunden zu wenden;
## nach GIVE_UP Sekunden verschwindet er, auch wenn jemand hinsieht.
const TURN_AFTER := 13.0
const GIVE_UP := 30.0

var world: Node3D
var land: Node3D
## id -> Fahrt; der Wagen selbst steckt in ride.car
var rides := {}
var _spare: Array[Vehicle] = []
static var _skins := {}
var _built := 0
var _tick := 0.0
var _net_tick := 0.0
var _sequence := 0
var _dead_ends := {}
var _left_cars: Array[Dictionary] = []
var _people := PackedVector2Array()
var _vehicles: Array[Node3D] = []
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
	_find_dead_ends()


## Sackgassen (Zufahrten von Grundstücken): Dort fährt niemand hinein.
func _find_dead_ends() -> void:
	var graph: AStar2D = land.roads.travel.graph
	var degree := {}
	for id in graph.get_point_ids():
		degree[id] = graph.get_point_connections(id).size()
	var open := Array(graph.get_point_ids())
	while not open.is_empty():
		var id: int = open.pop_back()
		var at := graph.get_point_position(id)
		if _dead_ends.has(id) or degree[id]>1 or maxf(absf(at.x),absf(at.y))>2000.0:
			continue
		_dead_ends[id] = true
		for next in graph.get_point_connections(id):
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
	var graph: AStar2D = travel.graph
	var lane: PackedVector2Array = travel.lanes[Vector2i(a,b)]
	var length := 0.0
	for i in lane.size()-1:
		length += lane[i].distance_to(lane[i+1])
	var rural: bool = not land.roads.CITY_BOUNDS.has_point(lane[lane.size()/2])
	var cruise := 15.0 if rural else 9.5+float(int(ride.seed)%5)*0.45
	var trim_start := minf(11.0,length*0.35) if graph.get_point_connections(a).size()>2 else 0.0
	var trim_end := minf(11.0,length*0.35) if graph.get_point_connections(b).size()>2 else 0.0
	var signal_at := length-minf(travel.stop_center_offset,length*0.55) if travel.intersections.has(graph.get_point_position(b)) else -1.0
	var gone := 0.0
	for i in lane.size():
		if i>0:
			var piece := lane[i-1].distance_to(lane[i])
			var way := lane[i-1].direction_to(lane[i])
			if signal_at>gone and signal_at<=gone+piece:
				_append_point(ride,lane[i-1]+way*(signal_at-gone)+travel.right(way)*LANE,2 if absf(way.x)>absf(way.y) else 1,cruise)
			gone += piece
		if gone<trim_start or gone>length-trim_end:
			continue
		var tangent := lane[maxi(0,i-1)].direction_to(lane[mini(i+1,lane.size()-1)])
		_append_point(ride,lane[i]+travel.right(tangent)*LANE,0,cruise)
	if next<0:
		return
	# Bogen über die Kreuzung
	var other: PackedVector2Array = travel.lanes[Vector2i(b,next)]
	var other_length := 0.0
	for i in other.size()-1:
		other_length += other[i].distance_to(other[i+1])
	var incoming := lane[-2].direction_to(lane[-1])
	var outgoing := other[0].direction_to(other[1])
	var start: Vector2 = lane[-1]-incoming*trim_end+travel.right(incoming)*LANE
	var finish: Vector2 = other[0]+outgoing*(minf(11.0,other_length*0.35) if trim_end>0.0 else 0.0)+travel.right(outgoing)*LANE
	var bend := absf(incoming.angle_to(outgoing))
	if trim_end<=0.0 or start.distance_to(finish)<1.0:
		return
	var corner: Vector2 = lane[-1]+(travel.right(incoming)+travel.right(outgoing)).normalized()*LANE if bend>0.2 else start.lerp(finish,0.5)
	var pace := lerpf(cruise,4.6,smoothstep(0.25,1.2,bend))
	for share in [0.0,0.2,0.4,0.6,0.8,1.0]:
		_append_point(ride,start.lerp(corner,share).lerp(corner.lerp(finish,share),share),0,pace,1 if incoming.cross(outgoing)>0.3 else -1 if incoming.cross(outgoing)< -0.3 else 0)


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
		if next==a or _dead_ends.has(next):
			continue
		var ahead := incoming.dot(here.direction_to(graph.get_point_position(next)))
		if ahead< -0.75:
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
	for id in rides.keys():
		_advance(id,rides[id],delta)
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


func _build_car(index: int) -> Vehicle:
	_built = maxi(_built,index)+1
	var car := Vehicle.new()
	car.name = "Traffic%d" % index
	car.set_meta("commuter",true)
	car.set_meta("model",index)
	car.position = PARKED
	car.civilian_style = Vehicle.civilian_variant(index*7+3)
	add_child(car)
	car.build(index*7+3)
	car.set_physics_process(false)
	car.set_process(false)
	var driver := preload("res://crew_model.gd").new()
	driver.npc_render = true
	car.add_child(driver)
	var looks := preload("res://county_profiles.gd").appearance(hash(["driver",index]))
	looks["detail_seed"] = absi(hash(["driver_face",index]))
	driver.build(Color(["#53747a","#7a5a53","#5d6b4c","#6a5f7c","#8a7a58"][index%5]),false,"",looks)
	driver.position = car.to_local(car.crew_seat_position(0))
	driver.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0)
	Merge.merge(driver)
	for part: GeometryInstance3D in driver.find_children("*","GeometryInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.set_meta("figure",driver)
	_fuse(car,driver)
	car._limit_detail(car,DETAIL)
	car._limit_detail(driver,DRIVER_DETAIL)
	if is_instance_valid(car._distance_mesh):
		car._distance_mesh.visibility_range_begin = DETAIL
	car.set_meta("layer",car.collision_layer)
	_store(car)
	return car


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
	if not land.roads.CITY_BOUNDS.grow(40.0).has_point(_xz(player.global_position)):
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
		if _dead_ends.has(road.a) or _dead_ends.has(road.b) or not travel.graph.are_points_connected(road.a,road.b):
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
		var model: int = _spare[0].get_meta("model") if not _spare.is_empty() else _built
		_begin(_sequence,PackedInt32Array([from,to,next]),at,model)
		if not multiplayer.get_peers().is_empty():
			_begin.rpc(_sequence,PackedInt32Array([from,to,next]),at,model)
		return


func _on_junction(at: Vector2) -> bool:
	var graph: AStar2D = land.roads.travel.graph
	return graph.get_point_position(graph.get_closest_point(at)).distance_to(at)<17.0


func _occupied(at: Vector2) -> bool:
	for car in _vehicles:
		if is_instance_valid(car) and _xz(car.global_position).distance_squared_to(at)<13.0*13.0:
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
		var gap := INF
		var seen := false
		for player in world.players.get_children():
			var distance: float = player.global_position.distance_to(car.global_position)
			gap = minf(gap,distance)
			seen = seen or distance<SIGHT_SEEN and distance>SIGHT and _sees(player,car.global_position+Vector3.UP)
		var stuck: float = rides[id].stuck
		var watched: bool = stuck>GIVE_UP*0.6 and world.players.get_children().any(func(player): return player.global_position.distance_to(car.global_position)<SIGHT and _sees(player,car.global_position+Vector3.UP))
		if gap>SIGHT and not seen or stuck>GIVE_UP or stuck>GIVE_UP*0.6 and gap>20.0 and not watched:
			_end(id)
			if not multiplayer.get_peers().is_empty():
				_end.rpc(id)
		elif car.wrecked or car.burning or not car._can_run():
			release(car,0)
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
		"index":0,"gone":0.0,"speed":0.0,"limit":0.0,"side":0.0,"side_goal":0.0,"look":randf()*LOOK_TIME,"blocked":0.0,"stuck":0.0,"stuck_at":0.0,"turned":false,"red":false,"honk_at":0.0,"passed":-1,"ignore":0,"ignore_until":0.0}
	for i in nodes.size()-1:
		if nodes[i+1]>=0:
			_append_leg(ride,nodes[i],nodes[i+1],nodes[i+2] if i+2<nodes.size() else -1)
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
	var fresh := {"seed":ride.seed,"points":PackedVector3Array(),"length":[] as Array[float],"pace":[] as Array[float],"turn":[],"stops":{}}
	_append_leg(fresh,nodes[0],nodes[1],next)
	var way := _xz(back).normalized()
	var start := _xz(at)
	var across: Vector2 = -travel.right(-way)
	var best := 0
	var nearest := INF
	var goal := start+across*LANE*2.0+way*3.0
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
	for share in [0.0,0.2,0.4,0.6,0.8,1.0]:
		var bow := start.lerp(start-way*5.5,share).lerp((start-way*5.5+across*LANE*2.0).lerp(target,share),share)
		_append_point(ride,bow,0,3.2)
	for i in range(best+1,fresh.points.size()):
		_append_point(ride,_xz(fresh.points[i]),int(fresh.stops.get(i,0)),fresh.pace[i],fresh.turn[i])
	ride.nodes = nodes
	ride.index = 0
	ride.gone = 0.0
	ride.erase("target")
	ride.side = 0.0
	ride.side_goal = 0.0
	ride.blocked = 0.0
	ride.stuck_at = 0.0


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
	if _dead_ends.has(edge[0]) or _on_junction(at) or not _oncoming_clear(car,at,way):
		return
	# Platz für den Bogen?
	for other in _vehicles:
		if other!=car and is_instance_valid(other) and _xz(other.global_position).distance_to(at+way*1.5-land.roads.travel.right(way)*LANE*2.0)<4.0:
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
		# Beschädigte kommen nicht zurück in den Vorrat.
		if ride.car.condition.x<99.0 or _spare.size()>=COUNT:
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


## Der Wagen gehört nicht mehr zum Verkehr: gestohlen, Fahrer vertrieben, zerstört.
func release(car: Node3D, thief: int) -> bool:
	for id in rides:
		if rides[id].car==car:
			_release(id)
			if multiplayer.is_server():
				_left_cars.append({"car":car,"since":world.clock.seconds()})
				if not multiplayer.get_peers().is_empty():
					_release.rpc(id)
				if not car.wrecked:
					world.population.leave_car(car.exit_position(),car.global_rotation.y,thief)
			return true
	return false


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
	_split_up(car)
	car.traffic_driver = null
	car.speed = 0.0
	car.blink(0,0.0)
	car.set_physics_process(true)
	car.set_process(true)
	car._limit_detail(car,car.DETAIL_DISTANCE)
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
		ride.look -= delta
		if ride.look<=0.0:
			ride.look = LOOK_TIME
			_decide(ride,LOOK_TIME)
			if absf(ride.gone-ride.stuck_at)>2.5 or ride.red:
				ride.stuck_at = ride.gone
				ride.stuck = 0.0 if not ride.red else ride.stuck
			else:
				ride.stuck += LOOK_TIME
				if ride.stuck>TURN_AFTER and not ride.turned:
					_try_turn(id,ride)
		var limit: float = ride.limit
		ride.speed = move_toward(ride.speed,limit,delta*(3.0 if limit>ride.speed else 9.0))
		ride.gone += ride.speed*delta
	else:
		ride.gone += ride.speed*delta
		if ride.has("target"):
			ride.target += ride.speed*delta
			var error: float = ride.target-ride.gone
			ride.gone = ride.target if absf(error)>12.0 else ride.gone+error*minf(1.0,delta*3.0)
	ride.gone = minf(ride.gone,float(length[-1]))
	_place(ride,delta)


func _place(ride: Dictionary, delta: float) -> void:
	var car: Vehicle = ride.car
	var points: PackedVector3Array = ride.points
	var length: Array = ride.length
	var index: int = ride.index
	while index<points.size()-2 and float(length[index+1])<ride.gone:
		index += 1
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
	ride.side = move_toward(ride.side,ride.side_goal,delta*minf(2.4,absf(ride.speed)*0.5))
	var left := Vector3.UP.cross(way).normalized()
	at += left*ride.side
	var steer: float = clampf((ride.side_goal-ride.side)*0.10,-0.22,0.22)
	var pose := Basis.looking_at(way.rotated(Vector3.UP,steer),Vector3.UP)
	car.global_transform = Transform3D(pose,at)
	car.speed = ride.speed
	if SimLod.distance_squared(at)<DETAIL*DETAIL:
		for wheel in car._wheels:
			wheel.rotation.x -= ride.speed*delta/0.34
	ride.passed = ride.turn[mini(index+3,ride.turn.size()-1)]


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
	var reach: float = 7.0+ride.speed*1.5
	var stopped_by := 0
	var swerve := 0.0
	var make_way := false
	for other in _vehicles:
		if other==car or not is_instance_valid(other) or absf(other.global_position.y-height)>2.2:
			continue
		var offset := _xz(other.global_position)-at
		var gap := offset.length()
		if gap>36.0:
			continue
		var along := offset.dot(way)
		var across := way.cross(offset)
		if other.get("siren_on") and along<2.0:
			make_way = true
		var standing: bool = absf(other.speed)<0.4 and not other.has_meta("commuter") and other.driver_id==0 and not is_instance_valid(other.traffic_driver)
		if standing and along> -7.0 and along<20.0 and absf(across)<2.3:
			# Stehendes Auto: links vorbei, wenn nichts entgegenkommt, sonst dahinter warten.
			if _oncoming_clear(car,at,way):
				swerve = 3.5
				continue
		if along<0.5 or along>reach:
			continue
		# Gemessen an der eigenen Spur, nicht geradeaus: In Kurven ist der Gegenverkehr kein Hindernis.
		var facing := _xz(-other.global_basis.z).dot(way)
		if _xz(_point_at(ride,ride.gone+along)+Vector3(way.y,0,-way.x)*float(ride.side)).distance_to(_xz(other.global_position))>(1.55 if facing< -0.6 else 1.9):
			continue
		if other.get_instance_id()==ride.ignore and now<ride.ignore_until:
			continue
		limit = minf(limit,sqrt(2.0*5.0*maxf(0.0,along-6.2)))
		if along<9.5:
			stopped_by = 1 if other.driver_id!=0 else 2
			# Zwei warten an einer Kreuzung aufeinander: Nach einer Weile fährt einer.
			if stopped_by==2 and ride.blocked>2.0 and absf(other.speed)<0.4 and is_instance_valid(other.traffic_driver) and facing<0.8:
				ride.ignore = other.get_instance_id()
				ride.ignore_until = now+4.0
	for player in world.players.get_children():
		if player.car_pose>0.03 or absf(player.global_position.y-height)>2.5:
			continue
		var offset := _xz(player.global_position)-at
		var along := offset.dot(way)
		if along>0.0 and along<reach and absf(way.cross(offset))<1.75:
			limit = minf(limit,sqrt(2.0*6.0*maxf(0.0,along-4.4)))
			if along<8.0:
				stopped_by = 1
				if ride.blocked>7.0 and _oncoming_clear(car,at,way):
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
	ride.side_goal = swerve
	ride.limit = maxf(0.0,limit)
	ride.blocked = ride.blocked+delta if ride.speed<0.5 and limit<0.5 and stopped_by>0 else 0.0
	if stopped_by==1 and ride.blocked>1.2 and now>ride.honk_at:
		ride.honk_at = now+randf_range(2.2,5.0)
		_honk(car.name)
		if not multiplayer.get_peers().is_empty():
			_honk.rpc(car.name)
	_dress(car,ride,now)


func _oncoming(car: Node3D, at: Vector2, way: Vector2) -> bool:
	for other in _vehicles:
		if other==car or not is_instance_valid(other) or absf(other.speed)<1.0 or _xz(-other.global_basis.z).dot(way)> -0.6:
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
		if other==car or not is_instance_valid(other):
			continue
		var offset := _xz(other.global_position)-at
		var along := offset.dot(way)
		var across := way.cross(offset)
		if along> -4.0 and along<34.0 and across< -1.9 and across> -7.5 and (absf(other.speed)>0.4 or other.has_meta("commuter")):
			return false
	return true


@rpc("authority","call_remote","unreliable")
func _honk(label: StringName) -> void:
	var car := get_node_or_null(NodePath(label)) as Node3D
	if car and SimLod.distance_squared(car.global_position)<60.0*60.0:
		world.taxi._honk(car)


## Blinker und Motor, nur in der Nähe.
func _dress(car: Vehicle, ride: Dictionary, now: float) -> void:
	var near := SimLod.distance_squared(car.global_position)<42.0*42.0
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
