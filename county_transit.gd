extends Node3D

const Bus := preload("res://county_transit_vehicle.gd")
## Ab dieser Strecke pro Bild gilt eine Bewegung als Sprung.
const JUMP := 12.0
## So nah (ab Außenhaut) muss ein Spieler sein, damit ein Wagen Kollision hat.
const SOLID_RANGE := 20.0
## Halbe Breite von Auto und Bus zusammen.
const ROAD_WIDTH := 2.25
const Props := preload("res://prop_mesh.gd")
const FARE := 2
const DWELL := 11.0
const SEATS := 8
const LINE_STATE_WIDTH := 12
const Clock := preload("res://county_clock.gd")
const Sounds := preload("res://field_audio.gd")
const TrainCinematic := preload("res://county_train_cinematic.gd")
var world: Node3D
var cinematic: Node3D
var lines: Array[Dictionary] = []
var map_stops := PackedVector2Array()
var _stop_cells := {}
const STOP_CELL := 96.0
var station: Node3D
var wagon_dialog: Control
var _wagon_list: VBoxContainer
var _wagon_title: Label
var _wagon_line := -1
var riders := {}
var citizen_riders := {}
var _roads: Node3D
var _land: Node3D
var _sync_at := 0.0
var _traffic: Array[Node] = []
var _obstacle_cells := {}
const OBSTACLE_CELL := 26.0
var _traffic_at := 0.0
var _stop_furniture := {}
var _sign_green := Props.material("#286044")
var _sign_yellow := Props.material("#ebd953")
var _bench := Props.material("#8f674d")
var _stop_metal := Props.material("#485861")
var _drive_accumulator := 0.0
var _last_rail_clock := INF
const SIMULATION_STEP := 1.0/15.0


func setup(host: Node3D) -> void:
	world = host
	_land = world.get_node("Landscape")
	_roads = _land.roads
	_city_line("T1","West ↔ Ost",true,[-610,-478,-370,-235,-140,-65,64,151,257,392,510,612],34,true)
	_city_line("T2","Nord ↔ Süd",true,[-411,-315,-206,-125,-65,34,117,220,320,416],-65,false)
	_city_line("T3","Nordwest ↔ Innenstadt",true,[-411,-315,-206,-125,-65,34,117,220],-370,false)
	_city_line("T4","Ostallee",true,[-411,-315,-206,-125,-65,34,117,220,320,416],392,false)
	for spec in _roads.BUS_LINES:
		_city_line(str(spec[0]),"Stadtbus "+str(spec[0]),false,
			_roads.BUS_X if spec[2] else _roads.BUS_Z,spec[1],spec[2])
	var regional := 0
	for road in _roads.paved_routes:
		if road.urban:
			continue
		var curve: Curve2D = road.curve
		var a := curve.sample_baked(0)
		var b := curve.sample_baked(curve.get_baked_length())
		if maxf(maxf(absf(a.x),absf(a.y)),maxf(absf(b.x),absf(b.y))) >= 2035.0:
			_regional_bus(curve,"R"+str(regional+1))
			regional += 1
	station = _land.station
	for spec in station.services:
		_rail_service(spec)
	preload("res://static_merge.gd").plain(self,[],256.0)
	preload("res://static_merge.gd").merge(self,[],256.0)
	for part in get_children():
		if part is MeshInstance3D and part.name.begins_with("Zusammengefasst"):
			part.visibility_range_end = 620.0
	_build_wagon_dialog()
	cinematic = TrainCinematic.new()
	add_child(cinematic)
	cinematic.setup(world)
	reset_session()


func _build_wagon_dialog() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.hide()
	world.get_node("Interface").add_child(center)
	wagon_dialog = center
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 280
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,16)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	_wagon_title = Label.new()
	column.add_child(_wagon_title)
	_wagon_list = VBoxContainer.new()
	column.add_child(_wagon_list)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.pressed.connect(func(): world._show_panel(null))
	column.add_child(cancel)


func _choose_wagon(index: int) -> void:
	_wagon_line = index
	var line := lines[index]
	_wagon_title.text = "%s · Wagen wählen" % line.code
	for choice in _wagon_list.get_children():
		_wagon_list.remove_child(choice)
		choice.queue_free()
	for wagon in line.car.coaches.size():
		var button := Button.new()
		button.text = "Wagen %d · %d $" % [wagon+1,FARE]
		button.disabled = multiplayer.is_server() and _free_seat(index,wagon)<0
		button.pressed.connect(_confirm_wagon.bind(index,wagon))
		_wagon_list.add_child(button)
	world._show_panel(wagon_dialog)


func _confirm_wagon(index: int,wagon: int) -> void:
	world._show_panel(null)
	var choice := Vector2i(index,wagon)
	if multiplayer.is_server():
		_use(multiplayer.get_unique_id(),choice)
	else:
		_request_use.rpc_id(1,choice)


func _city_line(code: String, title: String, tram: bool, stations: Array, axis: int, east_west: bool) -> void:
	var junctions := []
	var names := []
	for i in stations.size():
		junctions.append(Vector2(stations[i],axis) if east_west else Vector2(axis,stations[i]))
		if i<stations.size()-1:
			var downtown := east_west and axis==34 and int(stations[i]) in [-65,64] or not east_west and axis==-65 and int(stations[i]) in [-65,34]
			names.append("Hauptbahnhof" if downtown else "%s · %02d" % [title,i+1])
	_line(code,title,tram,junctions,names,true)


func _regional_bus(curve: Curve2D, code: String) -> void:
	var distance := curve.get_baked_length()
	var route: Array[Dictionary] = []
	var stops: Array[Dictionary] = []
	var intervals := maxi(2,floori(distance/440.0))
	for side in [1,-1]:
		for i in range(1,ceili(distance/16.0)):
			var along := clampf(distance * i / ceili(distance/16.0),16.0,distance-16.0)
			var at := along if side==1 else distance-along
			var direction := curve.sample_baked(at-2).direction_to(curve.sample_baked(at+2))*float(side)
			var center := curve.sample_baked(at)-direction.orthogonal()*3.3
			var step := floori(along*intervals/distance+0.5)
			if step > 0 and step < intervals:
				var directed_distance := distance*step/intervals
				var sample_spacing := distance/ceili(distance/16.0)
				var number := step if side==1 else intervals-step
				var key := "%d/%d/%d" % [curve.get_instance_id(),number,side]
				if _roads.bus_bays.has(key) and absf(along-directed_distance)<29.0:
					if absf(along-directed_distance) <= sample_spacing*0.5:
						_append_bus_bay(route,stops,_roads.bus_bays[key],"Überland %s · %d" % [code,number])
					continue
			_add_waypoint(route,center,direction)
	_spawn_line(code,"Überlandbus "+code,"bus",route,stops,9.5)


func _append_bus_bay(route: Array[Dictionary], stops: Array[Dictionary], bay: Dictionary, title: String) -> void:
	var center: Vector2 = bay.center
	var axis: Vector2 = bay.axis
	var right: Vector2 = bay.right
	var offset := float(bay.edge)-1.48
	for point in [[-24.0,3.2],[-16.0,lerpf(3.2,offset,0.52)],[-8.0,offset]]:
		_add_waypoint(route,center+axis*float(point[0])+right*float(point[1]),axis)
	var stop := stops.size()
	stops.append({"name":title,"at":center+right*(float(bay.edge)+0.48)+axis*2.45,"furniture":bay.platform,"index":route.size()})
	_add_waypoint(route,center+right*offset,axis,stop)
	for point in [[8.0,offset],[16.0,lerpf(3.2,offset,0.52)],[24.0,3.2]]:
		_add_waypoint(route,center+axis*float(point[0])+right*float(point[1]),axis)


func _rail_service(spec: Dictionary) -> void:
	var route: Array[Dictionary] = []
	var stops: Array[Dictionary] = []
	var points: PackedVector3Array = spec.path
	var consist := int([3,4,7,9,3,4][int(spec.platform)])
	var distances := PackedFloat32Array([0.0])
	for i in range(1,points.size()):
		distances.append(distances[i-1]+points[i-1].distance_to(points[i]))
	var rail := {"path":points,"distances":distances}
	for side in [1,-1]:
		for i in range(0 if side==1 else 1,points.size() if side==1 else points.size()-1):
			var index := i if side==1 else points.size()-1-i
			var p := points[index]
			var other := points[index+1] if index<points.size()-1 else points[index-1]
			var forward := Vector2(other.x-p.x,other.z-p.z).normalized() * (1.0 if index<points.size()-1 else -1.0)
			var depth := Vector2(p.x,p.z)
			var stop := -1
			if spec.stops.has(index) and (index==0 or side<0):
				stop = stops.size()
				var at := depth-forward.orthogonal()*2.8+forward*(2.45+(Bus.COACH_STEP*0.5 if consist%2==0 else 0.0))
				var stop_data := {"name":spec.stops[index],"at":at,"height":p.y+(0.29 if index==0 else 0.22),"index":route.size(),
					"station":index==0,"platform":int(spec.platform)}
				if index==0:
					stop_data.map_at = Vector2(station.STAIR_TOP.x,station.STAIR_TOP.z+1.2)
					var boarding := Vector3(at.x,p.y+0.29,at.y)
					var walk: PackedVector3Array = station.pedestrian_route(spec.platform,station.STAIR_TOP,boarding)
					var walking := 0.0
					for j in range(1,walk.size()):
						walking += walk[j-1].distance_to(walk[j])
					stop_data.access_meters = walking
				stops.append(stop_data)
			route.append({"at":depth,"direction":forward,"stop":stop,"controlled":false,"height":p.y,"track_m":distances[index],"terminal":index==points.size()-1})
	_spawn_line(spec.code,spec.title,spec.type,route,stops,20.0 if spec.type=="regional" else 30.0,spec.color,consist)
	lines.back().rail = rail


func _rail_position(rail: Dictionary, distance: float) -> Vector3:
	var distances: PackedFloat32Array = rail.distances
	var points: PackedVector3Array = rail.path
	var last := distances.size()-1
	if distance>distances[last]:
		return points[last]+points[last-1].direction_to(points[last])*(distance-distances[last])
	if distance<0.0:
		return points[0]+points[1].direction_to(points[0])*(-distance)
	var low := 0
	var high := last
	while high-low>1:
		var middle := (high+low)/2
		if distances[middle] <= distance:
			low = middle
		else:
			high = middle
	return points[low].lerp(points[high],clampf(inverse_lerp(distances[low],distances[high],distance),0.0,1.0))


func _rail_frame(rail: Dictionary, distance: float) -> Transform3D:
	var forward := _rail_position(rail,distance+4.0)-_rail_position(rail,distance-4.0)
	return Transform3D(Basis.looking_at(forward),_rail_position(rail,distance))


func _drive_rail(line: Dictionary, point: Dictionary, delta: float) -> void:
	var remaining := absf(float(point.track_m)-float(line.rail_distance))
	var limit := float(line.limit)
	if point.stop >= 0 or point.terminal:
		limit = minf(limit,sqrt(7.0*remaining))
	line.speed = move_toward(float(line.speed),limit,delta*3.8)
	line.rail_distance = move_toward(float(line.rail_distance),float(point.track_m),maxf(0.35,float(line.speed))*delta)
	var frame := _rail_frame(line.rail,line.rail_distance)
	line.position = Vector2(frame.origin.x,frame.origin.z)
	line.height = frame.origin.y
	line.heading = frame.basis.get_euler().y
	if not is_equal_approx(float(line.rail_distance),float(point.track_m)):
		return
	_arrive(line,point)


func _stop_dwell(stop: Dictionary) -> float:
	return DWELL*2.0 if stop.get("station",false) else DWELL


func _planned_departure(line: Dictionary, stop: Dictionary, arrival: float) -> Vector2:
	var platform := int(stop.platform)
	var headway := 19.0 if line.kind=="regional" else 29.0
	var offset := fposmod(platform*7.0+(0.0 if stop.station else 11.0),headway)
	var earliest := arrival+_stop_dwell(stop)*Clock.RATE
	var slot := ceili((earliest-offset)/headway)
	var scheduled := offset+float(slot)*headway
	var roll := posmod(hash([line.code,slot,stop.station]),100)
	var delay := float(3+roll%8) if roll<30 else 0.0
	return Vector2(scheduled,delay)


func _set_rail_departure(line: Dictionary) -> void:
	var now: float = world.clock.minutes
	var departure := _planned_departure(line,line.stops[line.stop],now)
	line.departure = departure.x
	line.delay = departure.y
	line.dwell = (departure.x+departure.y-now)/Clock.RATE


func departure_info(line: Dictionary, index: int) -> String:
	if not line.has("rail") or index<0 or index>=line.stops.size():
		return ""
	var times := Vector2(line.departure,line.delay) if line.stop==index and line.get("departure",0.0)>0.0 else _planned_departure(
		line,line.stops[index],world.clock.minutes+float(eta(line,index))*Clock.RATE)
	var clock_minute := posmod(roundi(times.x+times.y),int(Clock.DAY))
	var planned := posmod(roundi(times.x),int(Clock.DAY))
	if times.y>0.0:
		return "Abfahrt %02d:%02d Uhr · +%d Min. (Plan %02d:%02d)" % [
			clock_minute/60,clock_minute%60,roundi(times.y),planned/60,planned%60]
	return "Abfahrt %02d:%02d Uhr" % [clock_minute/60,clock_minute%60]


func _arrive(line: Dictionary, point: Dictionary) -> void:
	if point.stop >= 0:
		line.speed = 0.0
		line.stop = point.stop
		if line.has("rail"):
			line.rail_visit = int(line.get("rail_visit",0))+1
			_set_rail_departure(line)
		else:
			line.dwell = _stop_dwell(line.stops[line.stop])
	line.step = (line.step+1)%line.route.size()


func _line(code: String, title: String, tram: bool, junctions: Array, names: Array, shuttle := false) -> void:
	var route: Array[Dictionary] = []
	var stops: Array[Dictionary] = []
	var road_ids: Dictionary = _roads.travel.point_ids
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_count := 0
	var edges := junctions.size() - 1
	# A tram returns on the same pair of rails. The bus stays in the right lane on its circuit.
	for i in (edges * 2 if shuttle else edges):
		var reverse := i >= edges
		var edge := 2 * edges - 1 - i if reverse else i
		var start: Vector2 = _roads._junction(junctions[edge+1 if reverse else edge].x, junctions[edge+1 if reverse else edge].y)
		var end: Vector2 = _roads._junction(junctions[edge if reverse else edge+1].x, junctions[edge if reverse else edge+1].y)
		if not road_ids.has(start) or not road_ids.has(end):
			return
		var key := Vector2i(road_ids[start],road_ids[end])
		var curve: PackedVector2Array = _roads.travel.lanes[key]
		var bay: Dictionary = _roads.bus_bays.get(key,{}) if not tram else {}
		var middle := curve.size() / 2
		for j in range(1, curve.size() - 1):
			var direction := curve[j-1].direction_to(curve[j+1])
			var normal := -direction.orthogonal()
			var point := curve[j] + normal * (0.0 if tram else 3.2)
			if not bay.is_empty() and curve[j].distance_to(bay.center) < 27.0 and j != curve.size()-2:
				if j == middle:
					_append_bus_bay(route,stops,bay,names[edge])
				continue
			if j == middle and tram:
				var at := point + normal * (2.55 if tram else 3.05) + direction * 2.45
				var stop := {"name": names[edge], "at": at, "index": route.size()}
				stops.append(stop)
				_add_waypoint(route, point, direction, stops.size()-1)
			elif j == curve.size() - 2 and _roads.travel.intersections.has(end):
				var incoming := curve[curve.size()-2].direction_to(end)
				var offset := 22.4 if tram else 21.0
				_add_waypoint(route, end - incoming * offset - incoming.orthogonal() * (0.0 if tram else 3.2), incoming, -1, true)
			elif curve[j].distance_to(start) > 9.0 and curve[j].distance_to(end) > 24.0:
				_add_waypoint(route, point, direction)
		if shuttle:
			var into := curve[curve.size()-2].direction_to(end)
			_add_waypoint(route,end-into*4.5-into.orthogonal()*(0.0 if tram else 3.2),into)
		if not shuttle:
			var leaving: Vector2 = _roads._junction(junctions[(i+2)%edges].x, junctions[(i+2)%edges].y)
			var incoming := curve[curve.size()-2].direction_to(end)
			var outgoing := end.direction_to(leaving)
			_add_waypoint(route, end - incoming * 4.0 - incoming.orthogonal() * 3.2 - outgoing.orthogonal() * 1.1, incoming)
			_add_waypoint(route, end + outgoing * 5.0 - outgoing.orthogonal() * 3.2, outgoing)
		if tram and not reverse:
			for j in curve.size() - 1:
				var a := curve[j]
				var b := curve[j+1]
				var na := curve[maxi(0,j-1)].direction_to(b).orthogonal() * -1.0
				var nb := a.direction_to(curve[mini(curve.size()-1,j+2)]).orthogonal() * -1.0
				for offset in [-0.72, 0.72]:
					_rail(rails,a,b,na,nb,float(offset))
					rail_count += 1
	if route.size() < 3 or stops.is_empty():
		return
	if rail_count > 0:
		rails.generate_normals()
		var track := MeshInstance3D.new()
		track.name = "TramTracks"
		track.mesh = rails.commit()
		track.material_override = Props.material("#777d81", 0.65, 0.42)
		add_child(track,true)
	_spawn_line(code,title,"tram" if tram else "bus",route,stops,11.0 if tram else 9.5)


func _spawn_line(code: String, title: String, kind: String, route: Array[Dictionary], stops: Array[Dictionary], speed: float, color := Color.TRANSPARENT, consist := 0) -> void:
	if route.size()<2 or stops.is_empty():
		return
	var vehicle := Bus.new()
	vehicle.name = code.validate_node_name()
	vehicle.line_name = code
	add_child(vehicle)
	vehicle.build(kind,color,consist)
	for stop in stops:
		var map_at: Vector2 = stop.get("map_at",stop.at)
		if not stop.get("station",false) or not map_stops.has(map_at):
			map_stops.append(map_at)
		var cell := Vector2i((map_at/STOP_CELL).floor())
		if not _stop_cells.has(cell):
			_stop_cells[cell] = []
		_stop_cells[cell].append(stop)
		_stop_sign(code,stop,route[stop.index].direction)
	# Line distances are calculated once for ETA and interchange queries.
	var distance := 0.0
	for i in route.size():
		if i>0:
			distance += route[i-1].at.distance_to(route[i].at)
		route[i].meters = distance
	lines.append({"code":code,"title":title,"tram":kind=="tram","kind":kind,"stops":stops,"route":route,
		"car":vehicle,"step":0,"stop":-1,"dwell":0.0,"speed":0.0,"limit":speed,
		"length":distance+route.back().at.distance_to(route[0].at),
		"height":INF,"display_height":INF,"position":Vector2.ZERO,"heading":0.0,"display":Vector2.ZERO,"display_yaw":0.0})


func _add_waypoint(route: Array[Dictionary], at: Vector2, direction: Vector2, stop := -1, controlled := false) -> void:
	route.append({"at": at, "direction": direction, "stop": stop, "controlled": controlled})


func _rail(surface: SurfaceTool, a: Vector2, b: Vector2, na: Vector2, nb: Vector2, offset: float) -> void:
	var left := _ground(a + na * (offset - 0.047), 0.091)
	var right := _ground(b + nb * (offset - 0.047), 0.091)
	var back := _ground(a + na * (offset + 0.047), 0.091)
	var end := _ground(b + nb * (offset + 0.047), 0.091)
	for point in [left,right,back,right,end,back]:
		surface.add_vertex(point)


func _stop_sign(code: String, stop: Dictionary, heading: Vector2) -> void:
	if stop.get("station",false):
		return
	var right := -heading.orthogonal()
	var at: Vector2 = stop.at
	if stop.has("furniture"):
		at = stop.furniture
	elif not stop.has("height"):
		var clear := false
		for i in 52:
			var pixel := Vector2i(at.round())+Vector2i.ONE*int(_roads.HALF)
			if pixel.x<0 or pixel.y<0 or pixel.x>=_roads.atlas.get_width() or pixel.y>=_roads.atlas.get_height() or _roads.atlas.get_pixelv(pixel).r<0.7:
				clear = true
				break
			at += right*0.47
		if not clear:
			return
		at += right*1.35
	else:
		at += right*0.92
	var cell := Vector2i((at/3.5).floor())
	if _stop_furniture.has(cell):
		return
	_stop_furniture[cell] = true
	var fixture := StaticBody3D.new()
	fixture.name = "Stop_%s" % code.validate_node_name()
	fixture.position = _ground(at,0.22)
	if stop.has("height"):
		fixture.position.y = float(stop.height)
	fixture.rotation.y = atan2(-right.x,-right.y)
	add_child(fixture,true)
	var pole := Vector3(-1.58,0.85,0.16)
	Props.cylinder(fixture,0.034,1.70,pole,_stop_metal)
	Props.solid_box(fixture,Vector3(0.075,1.70,0.075),pole)
	var disc := Props.cylinder(fixture,0.145,0.034,Vector3(-1.58,1.69,0.16),_sign_green)
	disc.rotation.x = PI * 0.5
	var yellow := Props.cylinder(fixture,0.117,0.016,Vector3(-1.58,1.69,0.184),_sign_yellow)
	yellow.rotation.x = PI * 0.5
	_stop_print(fixture,"H",Vector3(-1.58,1.69,0.199),0.0028,46,Color("#214936"))
	Props.box(fixture,Vector3(0.31,0.20,0.034),Vector3(-1.58,1.37,0.169),_stop_metal)
	_stop_print(fixture,stop.name,Vector3(-1.58,1.40,0.189),0.00052,25,Color("#f4eddd"))
	_stop_print(fixture,code,Vector3(-1.58,1.33,0.189),0.00065,28,Color("#f4eddd"))
	Props.box(fixture,Vector3(1.72,0.095,0.47),Vector3(0,0.45,0),_bench)
	Props.box(fixture,Vector3(1.72,0.36,0.072),Vector3(0,0.72,-0.23),_bench)
	Props.solid_box(fixture,Vector3(1.72,0.52,0.47),Vector3(0,0.25,0))
	for side in [-1,1]:
		Props.box(fixture,Vector3(0.08,0.42,0.42),Vector3(float(side)*0.71,0.21,0),_stop_metal)
	# Setup fasst die unbewegten Teile aller Haltestellen am Ende zusammen (static_merge.gd).
	for part in fixture.get_children():
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _stop_print(parent: Node3D,caption: String,at: Vector3,scale_value: float,font: int,tint: Color) -> void:
	var text := Label3D.new()
	text.text = caption
	text.position = at
	text.pixel_size = scale_value
	text.font_size = font
	text.outline_size = 0
	text.modulate = tint
	text.visibility_range_end = 18.0
	parent.add_child(text)


func _ground(at: Vector2, lift: float) -> Vector3:
	return Vector3(at.x, _land._ground_y(at.x, at.y) + lift, at.y)


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	if multiplayer.is_server():
		var now: float = world.clock.minutes
		if absf(now-_last_rail_clock)>2.0:
			for line in lines:
				if line.has("rail") and line.stop>=0:
					_set_rail_departure(line)
		_last_rail_clock = now
		_traffic_at -= delta
		if _traffic_at <= 0.0:
			_traffic_at = 0.25
			_traffic = get_tree().get_nodes_in_group("county_vehicle")
		_drive_accumulator += delta
		if _drive_accumulator >= SIMULATION_STEP:
			var elapsed := _drive_accumulator
			_drive_accumulator = 0.0
			_index_traffic()
			for line in lines:
				_drive(line, elapsed)
		for id in riders.keys():
			var player: Node3D = world.players.get_node_or_null(str(id))
			if not player or player.health <= 0:
				_clear_ride(id, Vector3.INF)
		_sync_at -= delta
		if _sync_at <= 0.0 and not multiplayer.get_peers().is_empty():
			_sync_at = 0.10
			var snapshot := PackedFloat32Array()
			snapshot.resize(lines.size()*LINE_STATE_WIDTH)
			for index in lines.size():
				var line := lines[index]
				var offset := index*LINE_STATE_WIDTH
				snapshot[offset] = line.position.x
				snapshot[offset+1] = line.position.y
				snapshot[offset+2] = line.heading
				snapshot[offset+3] = line.stop
				snapshot[offset+4] = line.dwell
				snapshot[offset+5] = line.step
				snapshot[offset+6] = line.speed
				snapshot[offset+7] = line.height
				snapshot[offset+8] = line.get("rail_distance",0.0)
				snapshot[offset+9] = line.get("departure",0.0)
				snapshot[offset+10] = line.get("delay",0.0)
				snapshot[offset+11] = line.get("rail_visit",0)
			_receive_lines.rpc(snapshot)
	if wagon_dialog.visible and _wagon_line>=0:
		var line := lines[_wagon_line]
		if line.stop<0 or line.dwell<=0.9:
			world._show_panel(null)
	var factor := 1.0 - exp(-18.0 * delta)
	for line in lines:
		if line.has("rail"):
			line.display_distance = float(line.rail_distance) if line.stop >= 0 else lerpf(float(line.display_distance),float(line.rail_distance),factor)
		# Unsichtbar weit weg: Der Fahrplan läuft in _drive() weiter, das Bild braucht nur jede Achtelsekunde eins.
		if not line.get("near",true) and (Engine.get_physics_frames()+hash(line.code))%8!=0:
			continue
		line.display = line.display.lerp(line.position, factor)
		line.display_yaw = lerp_angle(line.display_yaw, line.heading, factor)
		if is_finite(line.height):
			line.display_height = lerpf(line.display_height,line.height,factor) if is_finite(line.display_height) else line.height
		_place(line)


func _place(line: Dictionary, force := false) -> void:
	var vehicle: Bus = line.car
	var at: Vector2 = line.display
	var nearby := false
	for player in world.players.get_children():
		var origin := Vector2(player.global_position.x,player.global_position.z)
		if origin.distance_squared_to(at) < 225.0*225.0:
			nearby = true
			break
	line.near = nearby
	if vehicle.visible != nearby:
		vehicle.visible = nearby
	if not nearby:
		for coach in vehicle.coaches:
			coach.set_solid(false)
	if not nearby and not force:
		if line.has("rail"):
			_rail_sound(line,false)
		return
	# Außerhalb des Bilds und ohne Fahrgast reicht jedes dritte Bild.
	if not force and not line.has("rider") and riders.is_empty() and preload("res://sim_lod.gd").aside(vehicle.global_position,float(vehicle.length_m)+4.0) and (Engine.get_physics_frames()+hash(line.code))%3!=0:
		return
	# Weit weg wird die Lage nicht nachgeführt, beim Näherkommen springt der Zug also hunderte Meter.
	# Die Physik wertet das als Bewegung und prüft alles dazwischen (über 200.000 Paare, 0,3 s Standbild).
	var front := _rail_frame(line.rail,line.display_distance+vehicle.coach_offset(0)) if line.has("rail") else Transform3D(Basis.IDENTITY,_ground(at,0.08))
	var jump := vehicle.position.distance_squared_to(front.origin)>JUMP*JUMP
	if line.has("rail"):
		# Steht der Zug, bleibt er unangetastet: Sonst meldet jeder Wagen der Physik jedes Bild eine Bewegung.
		if jump or not vehicle.transform.is_equal_approx(front):
			vehicle.transform = front
			var relative := front.affine_inverse()
			for index in range(1,vehicle.coaches.size()):
				var pose := _rail_frame(line.rail,line.display_distance+vehicle.coach_offset(index))
				vehicle.coaches[index].transform = relative*pose
	else:
		var desired := front.origin
		if not vehicle.position.is_equal_approx(desired):
			vehicle.position = desired
		if not is_equal_approx(vehicle.rotation.y,float(line.display_yaw)):
			vehicle.rotation.y = line.display_yaw
	if jump:
		for coach in vehicle.coaches:
			coach.settle()
	if nearby:
		_update_collision(vehicle)
	vehicle.doors_open = line.stop >= 0 and line.dwell > 0.7
	vehicle.update_doors(get_physics_process_delta_time())
	if line.has("rail"):
		_rail_sound(line,nearby)


## Kollision nur dort, wo jemand einsteigen, danebenstehen oder dagegenlaufen kann. Weiter weg ist
## das Fahrzeug nur Bild und Ton. Der Fahrplan läuft davon unabhängig in _drive().
func _update_collision(vehicle: Bus) -> void:
	for coach in vehicle.coaches:
		# Etwas Spielraum beim Loslassen, damit ein Wagen an der Grenze nicht hin- und herschaltet.
		var reach := SOLID_RANGE+(3.0 if coach.solid else 0.0)
		coach.set_solid(world.players.get_children().any(func(player): return coach.gap_to(player.global_position)<reach))


## Steht oder fährt ein Bus oder eine Bahn auf den nächsten Metern im Weg? Für KI-Autos, weil ferne
## Busse keine Kollision haben. Gerechnet wird mit der Mittellinie des Fahrzeugs.
func vehicle_ahead(at: Vector3, direction: Vector2, reach: float) -> bool:
	var from := Vector2(at.x,at.z)
	for line in lines:
		if line.kind not in ["bus","tram"] or from.distance_squared_to(line.display)>40.0*40.0:
			continue
		if absf(_land._ground_y(line.display.x,line.display.y)-at.y)>2.5:
			continue
		var half := Vector2(sin(line.display_yaw),cos(line.display_yaw))*float(line.car.length_m)*0.5
		var points := Geometry2D.get_closest_points_between_segments(from+direction,from+direction*maxf(1.1,reach),line.display-half,line.display+half)
		if points[0].distance_to(points[1])<ROAD_WIDTH:
			return true
	return false


func _at_station() -> bool:
	var view := get_viewport().get_camera_3d()
	const Station := preload("res://county_station.gd")
	return view!=null and view.global_position.y<-3.0 and Station.HALL.grow(14.0).has_point(Vector2(view.global_position.x,view.global_position.z))


func _rail_sound(line: Dictionary,nearby: bool) -> void:
	var state: int = line.stop
	var previous: int = line.get("sound_stop",-2)
	line.sound_stop = state
	var closing: bool = state>=0 and line.dwell>0.60 and line.dwell<4.2
	var was_closing: bool = line.get("sound_closing",false)
	line.sound_closing = closing
	var train: Node3D = line.car
	var exterior: float = 1.0-cinematic.cabin_mix(train)
	# Zu hören ist die Bahn nur unten am Hauptbahnhof, nicht in der ganzen Stadt.
	var audible: bool = nearby and world.in_game and exterior>0.015 and _at_station()
	var roll: AudioStreamPlayer3D = line.get("roll_audio")
	var cue: AudioStreamPlayer3D = line.get("exterior_cue")
	var running: bool = audible and state<0 and line.speed>1.3
	if running:
		if not roll:
			roll = _train_emitter(train)
			roll.stream = Sounds.track(&"train_roll")
			line.roll_audio = roll
		var speed_mix := clampf(float(line.speed)/float(line.limit),0.0,1.0)
		roll.volume_db = lerpf(-24.0,-11.0,speed_mix)+linear_to_db(exterior)
		roll.pitch_scale = lerpf(0.82,1.12,speed_mix)
		if not roll.playing:
			roll.play()
	elif roll and roll.playing:
		roll.stop()
	if not audible:
		if cue and cue.playing:
			cue.stop()
		return
	var event := &""
	if previous>=0 and state<0:
		event = &"train_depart"
	elif previous!=-2 and closing and not was_closing:
		event = &"train_door"
	if not event.is_empty():
		if not cue:
			cue = _train_emitter(train)
			line.exterior_cue = cue
		cue.stream = Sounds.track(event)
		cue.play()
	if (roll and roll.playing) or (cue and cue.playing):
		var source := _nearest_train_audio_point(train)
		if roll and roll.playing:
			roll.global_position = source
		if cue and cue.playing:
			cue.global_position = source
			cue.volume_db = -8.0+linear_to_db(exterior)


func _train_emitter(train: Node3D) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.bus = &"Effects"
	source.max_distance = 120.0
	source.unit_size = 12.0
	train.add_child(source)
	return source


func _nearest_train_audio_point(train: Node3D) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera==null:
		return train.global_position+Vector3.UP
	var listener := camera.global_position
	var best: Vector3 = train.global_position+Vector3.UP
	var gap := best.distance_squared_to(listener)
	for i in range(1,train.coaches.size()):
		var before: Vector3 = train.coaches[i-1].global_position+Vector3.UP
		var after: Vector3 = train.coaches[i].global_position+Vector3.UP
		var point := Geometry3D.get_closest_point_to_segment(listener,before,after)
		var distance := point.distance_squared_to(listener)
		if distance<gap:
			best = point
			gap = distance
	return best


func _drive(line: Dictionary, delta: float) -> void:
	if line.stop >= 0:
		line.dwell -= delta
		if line.dwell > 0.0:
			return
		line.stop = -1
	var point: Dictionary = line.route[line.step]
	if line.has("rail"):
		_drive_rail(line,point,delta)
		return
	var from: Vector2 = line.position
	var distance: float = from.distance_to(point.at)
	var direction: Vector2 = from.direction_to(point.at) if distance > 0.02 else point.direction
	var east := absf(point.direction.x) > absf(point.direction.y)
	var wait: bool = point.controlled and not world.clock.cars_may_cross(east)
	var limit: float = line.limit
	if point.stop >= 0 or wait:
		limit = minf(limit, sqrt(7.0 * distance))
	var blocked := not point.has("height") and _blocked(line, direction)
	line.speed = move_toward(float(line.speed), 0.0 if blocked else limit, delta * (8.0 if blocked else 3.8))
	if not blocked:
		line.position = from.move_toward(point.at, line.speed * delta)
	if point.has("height"):
		line.height = lerpf(float(line.height),float(point.height),clampf(from.distance_to(line.position)/maxf(0.01,distance),0.0,1.0))
		direction = point.direction
	var target_yaw := atan2(-direction.x, -direction.y)
	line.heading = lerp_angle(float(line.heading), target_yaw, 1.0 - exp(-4.5 * delta))
	if (line.position as Vector2).distance_squared_to(point.at) > 0.03 or wait:
		return
	if point.stop >= 0:
		line.heading = atan2(-point.direction.x, -point.direction.y)
	_arrive(line,point)


func _index_traffic() -> void:
	_obstacle_cells.clear()
	for line in lines:
		if line.kind not in ["bus","tram"]:
			continue
		var point: Vector2 = line.position
		_add_obstacle(line.car.get_instance_id(),_ground(point,0.08),2.3 if not line.tram else 1.55)
	for node in _traffic:
		if is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion():
			_add_obstacle(node.get_instance_id(),node.global_position,2.35)
	for player in world.players.get_children():
		if player.health>0 and not riders.has(player.get_multiplayer_authority()):
			_add_obstacle(player.get_instance_id(),player.global_position,1.65)


func _add_obstacle(id: int,at: Vector3,width: float) -> void:
	var cell := Vector2i((Vector2(at.x,at.z)/OBSTACLE_CELL).floor())
	if not _obstacle_cells.has(cell):
		_obstacle_cells[cell] = []
	_obstacle_cells[cell].append([id,at,width])


func _blocked(line: Dictionary, direction: Vector2) -> bool:
	var place: Vector2 = line.position
	var id: int = line.car.get_instance_id()
	var y: float = _land._ground_y(place.x,place.y)+0.08
	var cell := Vector2i((place/OBSTACLE_CELL).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for candidate in _obstacle_cells.get(cell+Vector2i(x,z),[]):
				if int(candidate[0])==id or absf(y-float(candidate[1].y))>2.0:
					continue
				if _in_front(line,direction,candidate[1],candidate[2]):
					return true
	return false


func _in_front(line: Dictionary, direction: Vector2, target: Vector3, width: float) -> bool:
	var offset: Vector2 = Vector2(target.x, target.z) - line.position
	var ahead := offset.dot(direction)
	return ahead > 0.0 and ahead < line.car.length_m * 0.5 + 2.1 + line.speed * 0.32 and absf(offset.cross(direction)) < width


func reset_session() -> void:
	if cinematic.active():
		cinematic.finish()
		world.set_train_view(false)
	riders.clear()
	_drive_accumulator = 0.0
	citizen_riders.clear()
	for i in lines.size():
		var line := lines[i]
		line.stop = 0
		line.dwell = _stop_dwell(line.stops[0]) + (0.0 if line.has("rail") else float(posmod(i*7,8))*1.1)
		var stop: Dictionary = line.stops[0]
		var point: Dictionary = line.route[stop.index]
		line.step = int(stop.index) + 1
		line.position = point.at
		line.display = point.at
		line.heading = atan2(-point.direction.x, -point.direction.y)
		line.display_yaw = line.heading
		line.speed = 0.0
		line.height = point.get("height",INF)
		line.display_height = line.height
		if line.has("rail"):
			line.rail_visit = 0
			line.sound_stop = -2
			line.sound_closing = false
			line.rail_distance = point.track_m
			line.display_distance = line.rail_distance
			_set_rail_departure(line)
			var approach := float([0,510,900,1080,620,0][int(stop.platform)])
			if approach>0.0:
				_start_rail_approach(line,approach)
		_place(line,true)

func _start_rail_approach(line: Dictionary, distance: float) -> void:
	line.rail_distance = distance
	line.display_distance = distance
	line.step = line.route.size()-1
	while line.step>0 and float(line.route[line.step-1].track_m)<distance:
		line.step -= 1
	line.stop = -1
	line.dwell = 0.0
	line.speed = line.limit
	var frame := _rail_frame(line.rail,distance)
	line.position = Vector2(frame.origin.x,frame.origin.z)
	line.display = line.position
	line.height = frame.origin.y
	line.display_height = line.height
	line.heading = frame.basis.get_euler().y
	line.display_yaw = line.heading



func _available(player: Node3D,opening_allowed := false) -> int:
	for index in lines.size():
		var line := lines[index]
		if line.stop >= 0 and line.dwell > 0.9 and (line.car.boarding_open() or opening_allowed and line.car.doors_open) and _board_near(line,player.global_position):
			return index
	return -1



func _board_near(line: Dictionary, at: Vector3) -> bool:
	if line.has("rail") and line.stop >= 0:
		var stop: Dictionary = line.stops[line.stop]
		if absf(at.y-float(stop.height))>=1.65:
			return false
		for wagon in line.car.coaches.size():
			var coach: Node3D = line.car.coaches[wagon]
			if coach.to_local(at).x>1.4:
				var door: Vector3 = line.car.boarding_point(wagon)
				if Vector2(door.x,door.z).distance_squared_to(Vector2(at.x,at.z))<4.1*4.1:
					return true
		return false
	var place: Vector2 = line.position
	if Vector2(at.x,at.z).distance_squared_to(place)>7.0*7.0:
		return false
	var yaw: float = line.heading
	var offset := Basis(Vector3.UP,yaw)*Vector3(2.6,0,-line.car.door_offset)
	var height: float = float(line.height) if is_finite(line.height) else _land._ground_y(place.x,place.y)+0.08
	return at.distance_squared_to(Vector3(place.x,height,place.y)+offset)<2.65*2.65


func prompt(player: Node3D, peer: int) -> String:
	if riders.has(peer):
		var line: Dictionary = lines[riders[peer].x]
		return "%s   %s" % [line.code, "Aussteigen" if line.stop >= 0 and line.dwell > 0.9 else "Nächster Halt: " + stop_name(line)]
	if player.car_pose <= 0.03 and _available(player) >= 0:
		return "Einsteigen · %d $" % FARE
	return ""


func stop_name(line: Dictionary) -> String:
	return line.stops[line.stop].name if line.stop>=0 else next_stop_name(line)


func next_stop_name(line: Dictionary) -> String:
	var index := next_stop_index(line)
	return line.stops[index].name if index>=0 else ""


func next_stop_index(line: Dictionary) -> int:
	for offset in line.route.size():
		var point: Dictionary = line.route[(line.step+offset)%line.route.size()]
		if point.stop>=0:
			return point.stop
	return -1


func eta(line: Dictionary, index: int) -> int:
	if line.stop == index:
		return 0
	var target: float = line.route[line.stops[index].index].meters
	var point: Dictionary = line.route[line.step]
	var before: Dictionary = line.route[posmod(line.step-1,line.route.size())]
	var edge_length: float = before.at.distance_to(point.at)
	var traveled: float = edge_length-line.position.distance_to(point.at) if line.stop<0 else 0.0
	var along := fposmod(float(before.meters)+maxf(0.0,traveled),float(line.length))
	if line.stop>=0:
		along = line.route[line.stops[line.stop].index].meters
	var remaining := fposmod(target-along,line.length)
	var dwell := maxf(0.0,float(line.dwell)) if line.stop>=0 else 0.0
	for stop in line.stops:
		var wait_at: float = fposmod(float(line.route[stop.index].meters)-along,line.length)
		if wait_at>0.1 and wait_at<remaining-0.1:
			dwell += _stop_dwell(stop)
	return ceili(remaining/float(line.limit)+dwell)


func seat_count(line: Dictionary) -> int:
	return line.car.coaches.size()*Bus.COACH_SEATS if line.has("rail") else SEATS


func _seat_taken(assignment: Vector2i) -> bool:
	return assignment in riders.values() or citizen_riders.values().any(func(ride): return ride.seat==assignment)


func board_citizen(actor: Node3D, plan: Dictionary) -> bool:
	var index: int = plan.line
	var line := lines[index]
	if line.stop != plan.board or line.dwell < 1.15 or not line.car.boarding_open() or not _board_near(line,actor.global_position):
		return false
	var first: int = line.car.nearest_door(actor.global_position)*Bus.COACH_SEATS if line.has("rail") else 0
	var last := first+Bus.COACH_SEATS if line.has("rail") else SEATS
	for i in range(first+2,last):
		var assigned := Vector2i(index,i)
		if _seat_taken(assigned):
			continue
		var path: NodePath = world.population.get_path_to(actor)
		citizen_riders[path] = {"seat":assigned,"exit":plan.exit}
		_set_citizen_seat(path,assigned,Vector3.INF)
		if not multiplayer.get_peers().is_empty():
			_set_citizen_seat.rpc(path,assigned,Vector3.INF)
		return true
	return false


func release_citizen(actor: Node3D) -> void:
	var path: NodePath = world.population.get_path_to(actor)
	if not citizen_riders.has(path):
		return
	var ride: Dictionary = citizen_riders[path]
	var where := _exit_point(lines[ride.seat.x],ride.seat.y)
	citizen_riders.erase(path)
	_set_citizen_seat(path,Vector2i(-1,-1),where)
	if not multiplayer.get_peers().is_empty():
		_set_citizen_seat.rpc(path,Vector2i(-1,-1),where)


@rpc("authority","call_remote","reliable")
func _set_citizen_seat(path: NodePath, assigned: Vector2i, at: Vector3) -> void:
	var actor: Node3D = world.population.get_node_or_null(path)
	if not actor:
		return
	if assigned.x>=0:
		actor.occupy_vehicle(true,lines[assigned.x].car,assigned.y)
	else:
		actor.occupy_vehicle(false)
		if at.is_finite():
			actor.global_position = at


func _meters(line: Dictionary, start: int, end: int) -> float:
	var a: float = line.route[line.stops[start].index].meters
	var b: float = line.route[line.stops[end].index].meters
	return b-a if b>=a else line.length-a+b


func _legs(line: Dictionary, start: int, end: int) -> float:
	var count: int = posmod(end-start,line.stops.size())
	var duration := _meters(line,start,end)/float(line.limit)
	for i in range(1,count):
		duration += _stop_dwell(line.stops[(start+i)%line.stops.size()])
	return duration



func nearest_stop(at: Vector2, radius: float) -> Dictionary:
	var best := {}
	var distance := radius*radius
	var low := Vector2i(((at-Vector2.ONE*radius)/STOP_CELL).floor())
	var high := Vector2i(((at+Vector2.ONE*radius)/STOP_CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			for stop in _stop_cells.get(Vector2i(x,z),[]):
				var gap := at.distance_squared_to(stop.get("map_at",stop.at))
				if gap<distance:
					distance = gap
					best = stop
	return best


func itinerary_paths(found: Dictionary, from: Vector2, goal: Vector2) -> Dictionary:
	var paths: Array[Dictionary] = []
	var walk_meters := 0.0
	var last := from
	var ride_plans := [found,found.next] if found.has("next") else [found]
	for leg in ride_plans:
		var walking := _walk_path(last,leg.board_at)
		walk_meters += _path_distance(walking)
		paths.append({"points":walking,"walk":true})
		var line: Dictionary = lines[leg.line]
		var first: int = line.stops[leg.board].index
		var final: int = line.stops[leg.exit].index
		var count: int = posmod(final-first,line.route.size())
		var points := PackedVector2Array()
		for offset in range(0,count+1,2):
			points.append(line.route[(first+offset)%line.route.size()].at)
		points.append(line.route[final].at)
		paths.append({"points":points,"walk":false,"color":line.car.map_color})
		last = leg.exit_at
	var finish := _walk_path(last,goal)
	walk_meters += _path_distance(finish)
	paths.append({"points":finish,"walk":true})
	return {"paths":paths,"board":found.board_at,"goal":goal,"walking":walk_meters}


func _walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([from])
	if from.distance_squared_to(to)>225.0 and _roads.CITY_BOUNDS.has_point(from) and _roads.CITY_BOUNDS.has_point(to):
		for step in _roads.travel.foot_route(from,to):
			points.append(step.at)
	points.append(to)
	return points


func _path_distance(path: PackedVector2Array) -> float:
	var result := 0.0
	for i in range(1,path.size()):
		result += path[i-1].distance_to(path[i])
	return result


func journey(from: Vector2, to: Vector2, requested_name := "", street_only := false, via_name := "", ready_after := 0.0) -> Dictionary:
	var best := {}
	var best_time := INF
	for index in lines.size():
		var line := lines[index]
		if street_only and line.kind in ["regional","express"]:
			continue
		var arrival_picks := []
		for stop_index in line.stops.size():
			var stop: Dictionary = line.stops[stop_index]
			var approach := to.distance_to(stop.get("map_at",stop.at))
			if (requested_name.is_empty() and approach<210.0) or (not requested_name.is_empty() and (stop.name==requested_name or approach<75.0)):
				arrival_picks.append(stop_index)
		if arrival_picks.is_empty():
			continue
		for i in line.stops.size():
			var boarding: Dictionary = line.stops[i]
			if not via_name.is_empty() and boarding.name!=via_name:
				continue
			var start_at: Vector2 = boarding.get("map_at",boarding.at)
			var walk := from.distance_to(start_at)+float(boarding.get("access_meters",0.0))
			if walk >= minf(540.0,best_time*1.35):
				continue
			var walking_time := walk/1.35
			var wait := float(eta(line,i))
			var available_at := ready_after+walking_time
			var window := _stop_dwell(boarding)*0.68
			if available_at > wait+window:
				var cycle: float = line.length/float(line.limit)
				for stop in line.stops:
					cycle += _stop_dwell(stop)
				wait += cycle*maxf(1.0,ceilf((available_at-wait-window)/cycle))
			wait = maxf(0.0,wait-ready_after)
			for j: int in arrival_picks:
				if j==i:
					continue
				var arrival: Dictionary = line.stops[j]
				var end_at: Vector2 = arrival.get("map_at",arrival.at)
				var last_walk := to.distance_to(end_at)+float(arrival.get("access_meters",0.0))
				var ride := _legs(line,i,j)
				var total := maxf(walking_time,wait)+ride+last_walk/1.35
				if total >= best_time:
					continue
				best_time = total
				best = {"line":index,"board":i,"exit":j,"walk":walk,"last_walk":last_walk,"wait":ceili(maxf(0.0,wait-walking_time)),
					"meters":roundi(walk+_meters(line,i,j)+last_walk),"seconds":ceili(total),"ride":ceili(ride),
					"board_at":start_at,"exit_at":end_at,"code":line.code,"board_name":boarding.name,"exit_name":arrival.name}
	return best


func connection(from: Vector2,to: Vector2,name_value: String) -> Dictionary:
	var direct := journey(from,to,name_value)
	var hub := Vector2(station.STAIR_TOP.x,station.STAIR_TOP.z+1.2)
	if from.distance_to(hub)<52.0 or to.distance_to(hub)<52.0:
		return direct
	var first := journey(from,hub,"Hauptbahnhof")
	if first.is_empty():
		return direct
	var second := journey(first.exit_at,to,name_value,false,"Hauptbahnhof",float(first.seconds)+24.0)
	if second.is_empty() or first.line==second.line or (not direct.is_empty() and direct.seconds<=first.seconds+second.seconds+24):
		return direct
	first.transfer = second.code
	first.destination = second.exit_name
	first.next = second
	first.seconds += second.seconds+24
	first.meters += second.meters
	return first


func interact() -> void:
	if cinematic.transitioning():
		return
	var peer := multiplayer.get_unique_id()
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if player and not riders.has(peer):
		var index := _available(player)
		if index>=0 and lines[index].has("rail"):
			_choose_wagon(index)
			return
	if multiplayer.is_server():
		_use(multiplayer.get_unique_id())
	else:
		_request_use.rpc_id(1,Vector2i(-1,-1))


@rpc("any_peer","call_remote","reliable")
func _request_use(choice: Vector2i) -> void:
	if multiplayer.is_server() and world.in_game:
		_use(multiplayer.get_remote_sender_id(),choice)


func _exit_point(line: Dictionary,seat := 0) -> Vector3:
	if line.stop >= 0:
		var stop: Dictionary = line.stops[line.stop]
		if line.has("rail"):
			var door: Vector3 = line.car.boarding_point(seat/Bus.COACH_SEATS)
			return Vector3(door.x,stop.height,door.z)
		if stop.has("furniture"):
			var at: Vector2 = stop.at
			return _ground(at,0.27 if _roads.CITY_BOUNDS.grow(15).has_point(at) else 0.345)
	return line.car.boarding_point()


func _use(peer: int,choice := Vector2i(-1,-1)) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if not player or player.health <= 0:
		return
	if riders.has(peer):
		var line: Dictionary = lines[riders[peer].x]
		if line.stop >= 0 and line.dwell > 0.9 and line.car.boarding_open():
			_clear_ride(peer, _exit_point(line,riders[peer].y) + Vector3.UP * 0.87)
		return
	if player.car_pose > 0.03 or world.field_site.driven_car(peer):
		return
	var index := _available(player,true)
	if index<0 or (choice.x>=0 and index!=choice.x):
		if choice.x>=0:
			_feedback(peer,"Der Zug ist von hier aus nicht mehr erreichbar.")
		return
	var line := lines[index]
	var wagon := choice.y
	if wagon>=line.car.coaches.size() or (line.has("rail") and wagon<0):
		return
	if not line.car.boarding_open():
		await get_tree().create_timer(0.48).timeout
		if not riders.has(peer):
			_use(peer,choice)
		return
	var wallet: Dictionary = world.market.account(peer)
	if wallet.money < FARE:
		_feedback(peer, "Fahrt kostet %d $. Guthaben zu niedrig." % FARE)
		return
	var seat := _free_seat(index,maxi(wagon,0))
	if seat<0:
		_feedback(peer,"Dieser Wagen ist voll.")
		return
	wallet.money -= FARE
	world.market._publish(peer,wallet)
	_publish_ride(peer,Vector2i(index,seat),Vector3.INF)


func _free_seat(index: int,wagon: int) -> int:
	var per_coach := Bus.COACH_SEATS if lines[index].has("rail") else SEATS
	for seat in range(wagon*per_coach,(wagon+1)*per_coach):
		if not _seat_taken(Vector2i(index,seat)):
			return seat
	return -1


func _feedback(peer: int, message: String) -> void:
	if peer == multiplayer.get_unique_id():
		_show_feedback(message)
	else:
		_show_feedback.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _show_feedback(message: String) -> void:
	world.hint.text = message
	get_tree().create_timer(2.4).timeout.connect(world._refresh_hint)


func _clear_ride(peer: int, exit_at: Vector3) -> void:
	_publish_ride(peer, Vector2i(-1, -1), exit_at)


func _publish_ride(peer: int, assignment: Vector2i, exit_at: Vector3) -> void:
	_receive_ride(peer, assignment, exit_at)
	if peer in multiplayer.get_peers():
		_receive_ride.rpc_id(peer, peer, assignment, exit_at)


@rpc("authority","call_remote","reliable")
func _receive_ride(peer: int, assignment: Vector2i, exit_at: Vector3) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if assignment.x >= 0:
		riders[peer] = assignment
	else:
		riders.erase(peer)
	if player and peer == multiplayer.get_unique_id():
		var boarding := assignment.x>=0
		var rail_exit: bool = not boarding and cinematic.active() and exit_at.is_finite()
		if rail_exit:
			cinematic.start_exit(exit_at)
		elif not boarding:
			cinematic.finish()
		player.set_transit_seat(assignment,exit_at)
		if boarding:
			cinematic.start(player,lines[assignment.x].car,assignment.y)
		world.set_train_view(boarding or rail_exit)
		if rail_exit:
			player.input_enabled = false


@rpc("authority","call_remote","unreliable_ordered")
func _receive_lines(snapshot: PackedFloat32Array) -> void:
	for i in mini(lines.size(),snapshot.size()/LINE_STATE_WIDTH):
		var offset := i*LINE_STATE_WIDTH
		var line := lines[i]
		line.position = Vector2(snapshot[offset],snapshot[offset+1])
		line.heading = snapshot[offset+2]
		line.stop = int(snapshot[offset+3])
		line.dwell = snapshot[offset+4]
		line.step = int(snapshot[offset+5])
		line.speed = snapshot[offset+6]
		line.height = snapshot[offset+7]
		if line.has("rail"):
			line.rail_distance = snapshot[offset+8]
			line.departure = snapshot[offset+9]
			line.delay = snapshot[offset+10]
			line.rail_visit = int(snapshot[offset+11])
