extends RefCounted

const MIN_WIDTH := 3.8
const DOOR := 1.48
const VENT := 1.40
const VENT_HEIGHT := 1.54
const LABELS := {
	"lounge":"Wohnzimmer", "bedroom":"Schlafzimmer", "kitchen":"Küche",
	"dining":"Esszimmer", "washroom":"Bad", "study":"Büro", "meeting":"Besprechung",
	"open_office":"Großraumbüro", "reception":"Empfang", "archive":"Archiv",
	"server":"Serverraum", "manager":"Leitung", "stock":"Lager", "staff_kitchen":"Teeküche",
	"workshop":"Werkhalle", "parts":"Teilelager", "tools":"Werkzeugraum",
	"cafe_room":"Gastraum", "showroom":"Verkaufsraum", "sales":"Verkaufsbüro", "guest":"Hotelzimmer",
	"stairs":"Treppenpodest"
}
const FINISH := {
	"lounge":["#ae9570",0], "bedroom":["#748cac",0], "kitchen":["#509994",1],
	"dining":["#b78052",2], "washroom":["#a7c7cf",3], "study":["#728695",3],
	"meeting":["#aa7851",2], "open_office":["#728197",3], "reception":["#c8d1d1",4],
	"archive":["#a2ad91",0], "server":["#415765",3], "manager":["#8b4e56",0],
	"stock":["#8d9695",5], "staff_kitchen":["#509994",1], "workshop":["#758080",5],
	"parts":["#8d9695",5], "tools":["#8e9b90",5], "showroom":["#bac2c2",4],
	"cafe_room":["#ac8055",2], "sales":["#8b9baf",3], "guest":["#748cac",0], "stairs":["#a49988",3]
}
const USES := {
	"house":[["lounge","kitchen","bedroom","washroom","dining","study"],["bedroom","washroom","study","lounge","bedroom","dining"]],
	"villa":[["lounge","kitchen","bedroom","washroom","dining","study"],["bedroom","washroom","study","lounge","bedroom","dining"]],
	"terrace":[["lounge","kitchen","bedroom","washroom","dining","study"],["bedroom","washroom","study","lounge","bedroom","dining"]],
	"apartment":[["reception","lounge","washroom","bedroom","kitchen","stock"],["lounge","bedroom","washroom","kitchen","bedroom","study"]],
	"office":[["reception","open_office","study","meeting","washroom","archive"],["open_office","study","meeting","server","staff_kitchen","manager"]],
	"hotel":[["reception","lounge","washroom","stock","staff_kitchen","study"],["guest","guest","washroom","guest","stock","lounge"]],
	"garage":[["workshop","parts","tools","study"],[]],
	"dealer":[["showroom","sales","staff_kitchen","stock"],[]],
	"cafe":[["cafe_room","stock","kitchen"],[]]
}


static func generate(kind: String, footprint: Vector2, floor_index: int, stair_width: float, run: float, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var half := footprint/2.0
	var split_stairs := stair_width>=5.0
	var left_inset := stair_width*.5 if split_stairs else 0.0
	var right_inset := stair_width-left_inset
	var left := Rect2(-half+Vector2(left_inset,0),Vector2(footprint.x-stair_width,footprint.y))
	var rooms: Array[Dictionary] = []
	var industrial := kind in ["garage","dealer","cafe"]
	var rear_depth := clampf(footprint.y*(rng.randf_range(0.27,0.33) if industrial else rng.randf_range(0.43,0.57)),MIN_WIDTH,footprint.y-MIN_WIDTH)
	var rear := Rect2(left.position,Vector2(left.size.x,rear_depth))
	var front := Rect2(left.position+Vector2(0,rear_depth),Vector2(left.size.x,left.size.y-rear_depth))
	if industrial:
		rooms.append({"rect":front,"use":USES[kind][0][0]})
		for rect in _split(rear,2 if kind=="cafe" else 3,rng):
			rooms.append({"rect":rect,"use":USES[kind][0][rooms.size()]})
	else:
		var rear_count := 3 if kind in ["house","villa","terrace"] and left.size.x>=3.0*MIN_WIDTH else clampi(floori(left.size.x/5.5),2,3)
		var front_count := rear_count if rng.randf()<0.65 else 2
		var ordered := _split(front,front_count,rng)
		# The primary room receives the entry and the most space.
		ordered.sort_custom(func(a,b):
			if floor_index==0 and a.has_point(Vector2(0,a.get_center().y))!=b.has_point(Vector2(0,b.get_center().y)):
				return a.has_point(Vector2(0,a.get_center().y))
			return a.get_area()>b.get_area())
		var back := _split(rear,rear_count,rng)
		back.sort_custom(func(a,b): return a.get_area()>b.get_area())
		var program: Array = USES[kind][int(floor_index>0)]
		var front_roles: Array = program.slice(0,front_count)
		var rear_roles: Array = program.slice(front_count,front_count+rear_count)
		for index in ordered.size():
			rooms.append({"rect":ordered[index],"use":front_roles[index]})
		for index in back.size():
			rooms.append({"rect":back[index],"use":rear_roles[index]})
	if stair_width>0.0:
		var remaining := half.y-run/2
		for side in [-1,1]:
			rooms.append({"rect":Rect2(left.end.x,-half.y if side<0 else run/2,right_inset,remaining),"use":"stairs"})
			if split_stairs:
				rooms.append({"rect":Rect2(-half.x,-half.y if side<0 else run/2,left_inset,remaining),"use":"stairs"})

	var walls: Array[Dictionary] = []
	for a in rooms.size():
		for b in range(a+1,rooms.size()):
			var edge := _shared(rooms[a].rect,rooms[b].rect)
			if not edge.is_empty():
				edge.merge({"a":a,"b":b,"kind":"wall","id":walls.size(),"width":DOOR})
				walls.append(edge)
	# Guard both shaft openings, keeping each stair landing on the door graph.
	if stair_width>0.0:
		for spec in rooms:
			var rect: Rect2 = spec.rect
			if spec.use=="stairs":
				continue
			var low := maxf(rect.position.y,-run/2)
			var high := minf(rect.end.y,run/2)
			if high-low<=0.02:
				continue
			if is_equal_approx(rect.end.x,left.end.x):
				walls.append({"from":Vector2(left.end.x,low),"to":Vector2(left.end.x,high),"kind":"wall"})
			if split_stairs and is_equal_approx(rect.position.x,left.position.x):
				walls.append({"from":Vector2(left.position.x,low),"to":Vector2(left.position.x,high),"kind":"wall"})

	var choices := walls.filter(func(edge): return edge.has("a") and edge.from.distance_to(edge.to)>=DOOR+0.52)
	# Assign a spanning tree first, then connect rooms by additional doors to create loops.
	var components: Array[int] = []
	var degree: Array[int] = []
	for i in rooms.size():
		components.append(i)
		degree.append(0)
	for edge in choices:
		edge.priority = rng.randf()
		if rooms[edge.a].use=="stairs" or rooms[edge.b].use=="stairs":
			edge.priority -= 1.0
	choices.sort_custom(func(a,b): return a.priority<b.priority)
	for edge in choices:
		var a: int = components[edge.a]
		var b: int = components[edge.b]
		if a==b:
			continue
		_set_door(edge,rooms,degree)
		for i in components.size():
			if components[i]==b:
				components[i]=a
	if components.any(func(component):return component!=components[0]):
		return {}
	var vent_wall: Dictionary = {}
	var fallback_wall: Dictionary = {}
	for edge in choices:
		if rooms[edge.a].use=="stairs" or rooms[edge.b].use=="stairs":
			continue
		if edge.kind=="wall":
			var restricted: bool = rooms[edge.a].use in ["server","archive","manager"] or rooms[edge.b].use in ["server","archive","manager"]
			if vent_wall.is_empty() or restricted:
				vent_wall = edge
		elif edge.kind=="door" and edge.from.distance_to(edge.to)>=DOOR+2.0*VENT+.68:
			fallback_wall = edge
	if not vent_wall.is_empty():
		vent_wall.kind = "vent"
		vent_wall.width = VENT
	elif not fallback_wall.is_empty():
		# Keep both openings clear of each other and the end of the wall.
		var start: Vector2 = fallback_wall.from
		fallback_wall.vent_at = start+start.direction_to(fallback_wall.to)*(VENT/2.0+.23)
	for edge in choices:
		if edge.kind=="wall" and degree[edge.a]<3 and degree[edge.b]<3:
			_set_door(edge,rooms,degree)
	return {"rooms":rooms,"walls":walls}


static func _split(rect: Rect2, count: int, rng: RandomNumberGenerator) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var x := rect.position.x
	var short_side := maxf(MIN_WIDTH,rect.size.y/2.5)
	for i in count:
		var remaining := rect.end.x-x
		var width := remaining
		if i<count-1:
			width = clampf(remaining/(count-i)+rng.randf_range(-1.65,1.65),short_side,remaining-short_side*(count-i-1))
		result.append(Rect2(x,rect.position.y,width,rect.size.y))
		x += width
	return result


static func _shared(a: Rect2,b: Rect2) -> Dictionary:
	var vertical := is_equal_approx(a.end.x,b.position.x) or is_equal_approx(b.end.x,a.position.x)
	var horizontal := is_equal_approx(a.end.y,b.position.y) or is_equal_approx(b.end.y,a.position.y)
	if vertical:
		var x := maxf(a.position.x,b.position.x)
		var start := maxf(a.position.y,b.position.y)
		var end := minf(a.end.y,b.end.y)
		if end-start>0.02:
			return {"from":Vector2(x,start),"to":Vector2(x,end)}
	if horizontal:
		var z := maxf(a.position.y,b.position.y)
		var start := maxf(a.position.x,b.position.x)
		var end := minf(a.end.x,b.end.x)
		if end-start>0.02:
			return {"from":Vector2(start,z),"to":Vector2(end,z)}
	return {}


static func _set_door(edge: Dictionary,rooms: Array[Dictionary],degree: Array[int]) -> void:
	edge.kind = "door"
	if rooms[edge.a].use=="stairs" or rooms[edge.b].use=="stairs":
		edge.kind = "open"
		edge.width = minf(1.95,edge.from.distance_to(edge.to)-0.25)
	elif rooms[edge.a].use in ["server","manager"] or rooms[edge.b].use in ["server","manager"]:
		edge.secure = true
	degree[edge.a]+=1
	degree[edge.b]+=1


static func room_at(plan: Dictionary,at: Vector2) -> int:
	var best := INF
	var closest := 0
	for i in plan.rooms.size():
		var rect: Rect2 = plan.rooms[i].rect
		if rect.has_point(at):
			return i
		var distance := at.distance_squared_to(at.clamp(rect.position,rect.end))
		if distance<best:
			best = distance
			closest = i
	return closest


static func route(plan: Dictionary,from: int,to: int) -> Array[Dictionary]:
	var queue := [from]
	var visited := {from:{}}
	var index := 0
	while index<queue.size() and not visited.has(to):
		var current: int = queue[index]
		index += 1
		for edge in plan.walls:
			if edge.kind not in ["door","open"] or current not in [edge.a,edge.b]:
				continue
			var next: int = edge.b if edge.a==current else edge.a
			if not visited.has(next):
				visited[next] = {"edge":edge,"from":current,"to":next}
				queue.append(next)
	var result: Array[Dictionary] = []
	while to!=from and visited.has(to):
		result.push_front(visited[to])
		to = visited[to].from
	return result
