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
			_index_segment(street_segments.size()-1)
			samples = samples.duplicate()
			samples.reverse()
			lanes[Vector2i(id,previous)] = samples
		previous = id


func _index_segment(index: int) -> void:
	var samples: PackedVector2Array = street_segments[index].curve
	for i in samples.size()-1:
		var low := Vector2i((samples[i].min(samples[i+1])/EDGE_CELL).floor())
		var high := Vector2i((samples[i].max(samples[i+1])/EDGE_CELL).floor())
		for x in range(low.x,high.x+1):
			for z in range(low.y,high.y+1):
				var key := Vector2i(x,z)
				if not _edge_cells.has(key):
					_edge_cells[key] = []
				_edge_cells[key].append(Vector2i(index,i))


## Straßen, die sich auf gleicher Höhe kreuzen oder in eine andere münden, bekommen dort eine Kreuzung.
## Ohne sie führte der Weg zum Nachbarhaus über den nächsten gemeinsamen Punkt, oft weit vor der Stadt.
## decks: Brücken; dort geht es darunter durch. Die alten Einträge in lanes bleiben für die Buslinien.
func join_crossings(decks: Array) -> void:
	var cuts := {}
	var seen := {}
	for key in _edge_cells:
		var entries: Array = _edge_cells[key]
		for i in entries.size():
			for j in range(i+1,entries.size()):
				var first: Vector2i = entries[i]
				var second: Vector2i = entries[j]
				if first.x==second.x or seen.has([first,second]):
					continue
				seen[[first,second]] = true
				var a: PackedVector2Array = street_segments[first.x].curve
				var b: PackedVector2Array = street_segments[second.x].curve
				var at: Variant = Geometry2D.segment_intersects_segment(a[first.y],a[first.y+1],b[second.y],b[second.y+1])
				if at==null or _on_deck(first.x,at,decks) or _on_deck(second.x,at,decks):
					continue
				var node := _cut_node(cuts,first.x,at)
				var other := _cut_node(cuts,second.x,at)
				if node<0 and other<0:
					node = graph.get_available_point_id()
					graph.add_point(node,at)
				elif node<0:
					node = other
				_cut(cuts,first.x,first.y,at,node)
				if other>=0 and other!=node:
					_link(node,other,PackedVector2Array([graph.get_point_position(node),graph.get_point_position(other)]),street_segments[second.x])
				else:
					_cut(cuts,second.x,second.y,at,node)
	# Enden, die knapp vor oder auf einer anderen Straße liegen.
	for id in graph.get_point_ids():
		var end := graph.get_point_position(id)
		if graph.get_point_connections(id).size()!=1 or maxf(absf(end.x),absf(end.y))>2000.0:
			continue
		for index in street_segments.size():
			var road: Dictionary = street_segments[index]
			if road.a==id or road.b==id:
				continue
			for i in road.curve.size()-1:
				var near := Geometry2D.get_closest_point_to_segment(end,road.curve[i],road.curve[i+1])
				if near.distance_to(end)<float(road.width)+4.0 and not _on_deck(index,near,decks):
					var node := _cut_node(cuts,index,near)
					if node<0:
						_cut(cuts,index,i,near,id)
					elif node!=id:
						_link(id,node,PackedVector2Array([end,graph.get_point_position(node)]),road)
					break
	_split(cuts)


func _on_deck(index: int, at: Vector2, decks: Array) -> bool:
	var road: PackedVector2Array = street_segments[index].curve
	return decks.any(func(deck): return deck.grow(1.0).has_point(at) and deck.grow(1.0).has_point(road[0]) and deck.grow(1.0).has_point(road[-1]))


## Vorhandene Kreuzung dieser Straße ganz in der Nähe, sonst -1.
func _cut_node(cuts: Dictionary, index: int, at: Vector2) -> int:
	for id in [street_segments[index].a,street_segments[index].b]:
		if graph.get_point_position(id).distance_to(at)<9.0:
			return id
	for cut in cuts.get(index,[]):
		if graph.get_point_position(cut.node).distance_to(at)<9.0:
			return cut.node
	return -1


func _cut(cuts: Dictionary, index: int, piece: int, at: Vector2, node: int) -> void:
	var road: Dictionary = street_segments[index]
	if node in [road.a,road.b] or cuts.get(index,[]).any(func(cut): return cut.node==node):
		return
	if not cuts.has(index):
		cuts[index] = []
	cuts[index].append({"order":float(piece)+road.curve[piece].distance_to(at)/maxf(0.01,road.curve[piece].distance_to(road.curve[piece+1])),"node":node})


func _split(cuts: Dictionary) -> void:
	for index: int in cuts:
		var road: Dictionary = street_segments[index]
		var list: Array = cuts[index]
		list.sort_custom(func(a,b): return a.order<b.order)
		graph.disconnect_points(road.a,road.b)
		var from: int = road.a
		var start := 0.0
		for cut in list+[{"order":float(road.curve.size()-1),"node":road.b}]:
			var samples := PackedVector2Array([graph.get_point_position(from)])
			for i in range(floori(start)+1,ceili(cut.order)):
				samples.append(road.curve[i])
			samples.append(graph.get_point_position(cut.node))
			_link(from,cut.node,samples,road)
			from = cut.node
			start = cut.order
	var kept: Array[Dictionary] = []
	for index in street_segments.size():
		if not cuts.has(index):
			kept.append(street_segments[index])
	street_segments = kept
	_edge_cells.clear()
	for index in street_segments.size():
		_index_segment(index)


func _link(a: int, b: int, samples: PackedVector2Array, road: Dictionary) -> void:
	if graph.are_points_connected(a,b):
		return
	graph.connect_points(a,b)
	lanes[Vector2i(a,b)] = samples
	street_segments.append({"a":a,"b":b,"curve":samples,"width":road.width,"rural":road.rural})
	samples = samples.duplicate()
	samples.reverse()
	lanes[Vector2i(b,a)] = samples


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
		var span := origin.distance_to(end)
		_add_point(result,origin+outgoing*minf(11.0,span*0.35)+right(outgoing)*2.65)
		for i in range(1,edge.size()-1):
			var point := edge[i]
			if point.distance_to(origin) <= 13.0 or point.distance_to(end) <= stop_center_offset + 2.0:
				continue
			_add_point(result,point+right(edge[i-1].direction_to(edge[i+1]))*2.65)
		if intersections.has(end):
			_add_point(result,end-incoming*minf(stop_center_offset,span*0.55)+right(incoming)*2.65,true,absf(incoming.x)>absf(incoming.y))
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


func build_sidewalks(from_segment := 0) -> void:
	var corners := {}
	for segment in street_segments.slice(from_segment):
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


## Gehwege neuer Viertel an die alten anschließen: Jede Insel im Wegenetz bekommt Übergänge zu ihren nächsten Nachbarn.
func join_walks() -> void:
	var island := {}
	var groups := []
	for id in sidewalks.get_point_ids():
		if island.has(id):
			continue
		var members := [id]
		island[id] = groups.size()
		var at := 0
		while at<members.size():
			for next in sidewalks.get_point_connections(members[at]):
				if not island.has(next):
					island[next] = groups.size()
					members.append(next)
			at += 1
		groups.append(members)
	if groups.size()<2:
		return
	const FIELD := 40.0
	var cells := {}
	for id in island:
		var spot := sidewalks.get_point_position(id)
		cells.get_or_add(Vector2i((spot/FIELD).floor()),[]).append(id)
	var links := []
	for id in island:
		var here := sidewalks.get_point_position(id)
		var cell := Vector2i((here/FIELD).floor())
		for x in range(-1,2):
			for y in range(-1,2):
				for other in cells.get(cell+Vector2i(x,y),[]):
					if other>id and island[other]!=island[id]:
						var gap := here.distance_to(sidewalks.get_point_position(other))
						if gap<38.0:
							links.append([gap,id,other])
	links.sort()
	var used := {}
	var root := range(groups.size())
	var top := func(group: int) -> int:
		while root[group]!=group:
			group = root[group]
		return group
	for link in links:
		# Höchstens ein paar kurze Übergänge je Paar, nie zweimal am selben Punkt.
		var pair := Vector2i(mini(island[link[1]],island[link[2]]),maxi(island[link[1]],island[link[2]]))
		if int(used.get(pair,0))>=6 or used.has(link[1]) or used.has(link[2]) or link[0]>20.0 and used.has(pair):
			continue
		used[pair] = int(used.get(pair,0))+1
		used[link[1]] = true
		used[link[2]] = true
		sidewalks.connect_points(link[1],link[2])
		root[top.call(island[link[1]])] = top.call(island[link[2]])
	# Was noch allein liegt (die andere Stadt), hängt am nächsten Punkt der größten Insel.
	var main := 0
	for group in groups.size():
		if groups[group].size()>groups[main].size():
			main = group
	for group in groups.size():
		if top.call(group)==top.call(main):
			continue
		var best := []
		for id in groups[group]:
			var spot := sidewalks.get_point_position(id)
			for other in groups[main]:
				var gap := spot.distance_squared_to(sidewalks.get_point_position(other))
				if best.is_empty() or gap<best[0]:
					best = [gap,id,other]
		sidewalks.connect_points(best[1],best[2])
		root[top.call(group)] = top.call(main)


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
