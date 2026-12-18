extends RefCounted

var graph := AStar2D.new()
var point_ids := {}
var lanes := {}
var intersections := {}
var stop_center_offset := 19.0
var street_segments: Array[Dictionary] = []
var sidewalks := AStar2D.new()
var pedestrian_crossings := {}
const EDGE_CELL := 44.0
var _edge_cells := {}


func add_street(points: Array, curve: Curve2D, width: int, rural := false) -> void:
	var previous := -1
	for index in points.size():
		var point: Vector2 = points[index]
		if not point_ids.has(point):
			point_ids[point] = graph.get_available_point_id()
			graph.add_point(point_ids[point],point)
		var id: int = point_ids[point]
		if previous != -1:
			graph.connect_points(previous,id)
			var start := curve.get_closest_offset(graph.get_point_position(previous))
			var end := curve.get_closest_offset(point)
			var samples := PackedVector2Array()
			var count := maxi(2,ceili((end-start)/(3.0 if rural else 6.0)))
			for step in range(count+1):
				samples.append(curve.sample_baked(lerpf(start,end,float(step)/count)))
			lanes[Vector2i(previous,id)] = samples
			street_segments.append({"a": previous, "b": id, "curve": samples, "width": width,"rural":rural})
			for i in samples.size()-1:
				var low := Vector2i((samples[i].min(samples[i+1])/EDGE_CELL).floor())
				var high := Vector2i((samples[i].max(samples[i+1])/EDGE_CELL).floor())
				for x in range(low.x,high.x+1):
					for z in range(low.y,high.y+1):
						var key := Vector2i(x,z)
						if not _edge_cells.has(key):
							_edge_cells[key] = []
						_edge_cells[key].append(Vector2i(street_segments.size()-1,i))
			samples = samples.duplicate()
			samples.reverse()
			lanes[Vector2i(id,previous)] = samples
		previous = id


func start_edge(position: Vector2) -> Dictionary:
	var best := INF
	var result := {}
	var center := Vector2i((position/EDGE_CELL).floor())
	for radius in [1,2]:
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				for entry: Vector2i in _edge_cells.get(center+Vector2i(x,z),[]):
					var segment := street_segments[entry.x]
					var samples: PackedVector2Array = segment.curve
					var at := Geometry2D.get_closest_point_to_segment(position,samples[entry.y],samples[entry.y+1])
					var distance := at.distance_squared_to(position)
					if distance<best:
						best = distance
						result = {"segment":segment,"at":at,"direction":samples[entry.y].direction_to(samples[entry.y+1]),"index":entry.y}
		if best<EDGE_CELL*EDGE_CELL*radius*radius:
			return result
	for segment in street_segments:
		var samples: PackedVector2Array = segment.curve
		for i in samples.size()-1:
			var nearest := Geometry2D.get_closest_point_to_segment(position,samples[i],samples[i+1])
			var dist := nearest.distance_squared_to(position)
			if dist < best:
				best = dist
				result = {"segment": segment, "at": nearest, "direction": samples[i].direction_to(samples[i+1]), "index":i}
	return result


static func right(direction: Vector2) -> Vector2:
	return Vector2(-direction.y,direction.x)


func route(from: Vector2, to: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var start := start_edge(from)
	var finish := start_edge(to)
	if start.is_empty() or finish.is_empty():
		return result
	if start.segment.rural or finish.segment.rural:
		return _county_route(start,finish)
	if start.segment == finish.segment:
		var curve: PackedVector2Array = start.segment.curve
		var forward: bool = start.index<finish.index or (start.index==finish.index and start.direction.dot(finish.at-start.at)>=0.0)
		var direction := 1 if forward else -1
		_add_point(result,start.at+right(start.direction*direction)*2.65)
		for i in range(start.index+1 if forward else start.index,finish.index+1 if forward else finish.index,direction):
			var tangent := curve[maxi(0,i-1)].direction_to(curve[mini(i+1,curve.size()-1)])*direction
			_add_point(result,curve[i]+right(tangent)*2.65)
		_add_point(result,finish.at+right(finish.direction*direction)*2.65)
		return result
	var path := _best_path(start,finish)
	if path.is_empty():
		return result
	if path.size() == 1:
		# Two street segments can share a junction without a graph edge between them.
		return _county_route(start,finish)
	var source := path[0]
	var destination := path[-1]
	var first_direction: Vector2 = start.at.direction_to(graph.get_point_position(source))
	if first_direction.is_zero_approx():
		first_direction = start.direction
	_add_point(result,start.at+right(first_direction)*2.65)
	for id in path.size()-1:
		var edge: PackedVector2Array = lanes[Vector2i(path[id],path[id+1])]
		var origin := edge[0]
		var end := edge[-1]
		var outgoing := origin.direction_to(edge[1])
		var incoming := edge[-2].direction_to(end)
		_add_point(result,origin+outgoing*11.0+right(outgoing)*2.65)
		for i in range(1,edge.size()-1):
			var point := edge[i]
			if point.distance_to(origin) <= 13.0 or point.distance_to(end) <= stop_center_offset + 2.0:
				continue
			_add_point(result,point+right(edge[i-1].direction_to(edge[i+1]))*2.65)
		if intersections.has(end):
			_add_point(result,end-incoming*stop_center_offset+right(incoming)*2.65,true,absf(incoming.x)>absf(incoming.y))
		var turn := 0
		if id+2 < path.size():
			var next: PackedVector2Array = lanes[Vector2i(path[id+1],path[id+2])]
			var next_direction := next[0].direction_to(next[1])
			var bend := incoming.cross(next_direction)
			turn = int(signf(bend)) if absf(bend) > 0.30 else 0
		_add_point(result,end-incoming*3.0+right(incoming)*2.65,false,false,turn)
	var last_direction: Vector2 = graph.get_point_position(destination).direction_to(finish.at)
	if last_direction.is_zero_approx():
		last_direction = finish.direction
	_add_point(result,finish.at+right(last_direction)*2.65)
	return result


func navigation_route(from: Vector2, to: Vector2) -> Array[Dictionary]:
	if street_segments.is_empty():
		return []
	return _county_route(start_edge(from),start_edge(to),true)


func _county_route(start: Dictionary, finish: Dictionary, navigation := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var curve: PackedVector2Array = start.segment.curve
	if start.segment==finish.segment:
		var forward: bool = start.index<finish.index or (start.index==finish.index and start.direction.dot(finish.at-start.at)>=0.0)
		var direction := 1 if forward else -1
		_add_point(result,start.at+right(start.direction*direction)*2.65)
		_append_county_samples(result,curve,start.index+1 if forward else start.index,finish.index+1 if forward else finish.index,direction)
		_add_point(result,finish.at+right(finish.direction*direction)*2.65)
		return result
	var path := _best_path(start,finish)
	if path.is_empty():
		return result
	var start_forward: bool = path[0]==start.segment.b
	var first_direction := 1 if start_forward else -1
	_add_point(result,start.at+right(start.direction*first_direction)*2.65)
	_append_county_samples(result,curve,start.index+1 if start_forward else start.index,curve.size() if start_forward else -1,first_direction,navigation and intersections.has(graph.get_point_position(path[0])))
	for i in path.size()-1:
		var lane: PackedVector2Array = lanes[Vector2i(path[i],path[i+1])]
		_append_county_samples(result,lane,0,lane.size(),1,intersections.has(lane[-1]))
	curve = finish.segment.curve
	var finish_forward: bool = path[-1]==finish.segment.a
	var last_direction := 1 if finish_forward else -1
	_append_county_samples(result,curve,0 if finish_forward else curve.size()-1,finish.index+1 if finish_forward else finish.index,-1 if not finish_forward else 1)
	_add_point(result,finish.at+right(finish.direction*last_direction)*2.65)
	return result


func _append_county_samples(result: Array[Dictionary], curve: PackedVector2Array, first: int, end: int, direction: int, signalized := false) -> void:
	var added_signal := false
	for i in range(first,end,direction):
		var tangent := curve[maxi(0,i-1)].direction_to(curve[mini(i+1,curve.size()-1)])*direction
		var point := curve[i]+right(tangent)*2.65
		var controlled := signalized and not added_signal and curve[i].distance_to(curve[-1 if direction>0 else 0])<=stop_center_offset
		_add_point(result,point,controlled,absf(tangent.x)>absf(tangent.y))
		added_signal = added_signal or controlled


func _best_path(start: Dictionary, finish: Dictionary) -> PackedInt64Array:
	var best := INF
	var result := PackedInt64Array()
	for source in [start.segment.a,start.segment.b]:
		for destination in [finish.segment.a,finish.segment.b]:
			var path := graph.get_id_path(source,destination)
			if path.is_empty():
				continue
			var distance: float = start.at.distance_to(graph.get_point_position(source)) + finish.at.distance_to(graph.get_point_position(destination))
			for index in path.size()-1:
				distance += graph.get_point_position(path[index]).distance_to(graph.get_point_position(path[index+1]))
			if distance < best:
				best = distance
				result = path
	return result


func _add_point(points: Array[Dictionary], at: Vector2, controlled := false, east := false, turn := 0) -> void:
	if points.is_empty() or points.back().at.distance_squared_to(at) > 1.0:
		points.append({"at": at, "controlled": controlled, "east": east, "turn": turn})


func build_sidewalks() -> void:
	var corners := {}
	for segment in street_segments:
		var curve: PackedVector2Array = segment.curve
		var start := curve[0].direction_to(curve[1])
		var end := curve[-2].direction_to(curve[-1])
		var entries := PackedInt64Array()
		var exits := PackedInt64Array()
		for side in [-1,1]:
			var width: float = segment.width+2
			var first: Vector2 = curve[0]+start*13.0+right(start)*width*side
			var last: Vector2 = curve[-1]-end*13.0+right(end)*width*side
			var current := _walk_point(first)
			entries.append(current)
			for index in range(1,curve.size()-1):
				var sample := curve[index]
				if sample.distance_to(curve[0]) < 17.0 or sample.distance_to(curve[-1]) < 17.0:
					continue
				var node := _walk_point(sample+right(curve[index-1].direction_to(curve[index+1]))*width*side)
				sidewalks.connect_points(current,node)
				current = node
			var final := _walk_point(last)
			sidewalks.connect_points(current,final)
			exits.append(final)
		for endpoint in [segment.a, segment.b]:
			var approach := entries if endpoint == segment.a else exits
			if not corners.has(endpoint):
				corners[endpoint] = []
			corners[endpoint].append_array(Array(approach))
			sidewalks.connect_points(approach[0],approach[1])
			if intersections.has(graph.get_point_position(endpoint)):
				pedestrian_crossings[Vector2i(approach[0],approach[1])] = true
				pedestrian_crossings[Vector2i(approach[1],approach[0])] = true
	for node in corners:
		var arms: Array = corners[node]
		for index in arms.size():
			var a: int = arms[index]
			var first := sidewalks.get_point_position(a)
			var best := INF
			var nearest := -1
			for other in arms.size():
				if index/2 == other/2:
					continue
				var b: int = arms[other]
				var distance := first.distance_to(sidewalks.get_point_position(b))
				if distance < best and distance < 20.0:
					best = distance
					nearest = b
			if nearest != -1 and not sidewalks.are_points_connected(a,nearest):
				sidewalks.connect_points(a,nearest)


func _walk_point(at: Vector2) -> int:
	var id := sidewalks.get_available_point_id()
	sidewalks.add_point(id,at)
	return id


func foot_route(from: Vector2, to: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sidewalks.get_point_count() == 0:
		return result
	var path := sidewalks.get_id_path(sidewalks.get_closest_point(from),sidewalks.get_closest_point(to))
	for index in path.size():
		var is_crossing := index > 0 and pedestrian_crossings.has(Vector2i(path[index-1],path[index]))
		_add_point(result,sidewalks.get_point_position(path[index]),is_crossing)
	return result
