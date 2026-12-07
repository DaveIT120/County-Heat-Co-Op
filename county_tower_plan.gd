extends RefCounted

const GRID := 5
const OFFSETS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const WIDTH := 2.15


static func point(cell: Vector2i, size: Vector2) -> Vector2:
	return (Vector2(cell)+Vector2(0.5,0.5))*size/GRID-size/2.0


static func cell(at: Vector2, size: Vector2) -> Vector2i:
	return Vector2i(((at+size/2.0)*GRID/size).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(GRID-1))


static func flight(floor_index: int, size: Vector2, seed: int) -> Dictionary:
	var horizontal := posmod(hash([seed,8]),2)==0
	var lane := 1+2*posmod(floor_index+seed,2)
	var a := Vector2i(0,lane) if horizontal else Vector2i(lane,0)
	var b := Vector2i(4,lane) if horizontal else Vector2i(lane,4)
	if posmod(hash([seed,floor_index]),2)==0:
		var swap := a
		a = b
		b = swap
	var from := point(a,size)
	var to := point(b,size)
	var direction := from.direction_to(to)
	var trim := (size.x if horizontal else size.y)*0.145
	return {"a":a,"b":b,"start":from+direction*trim,"end":to-direction*trim,"direction":direction}


static func make(size: Vector2, incoming: Dictionary, outgoing: Dictionary, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rooms := {}
	var blocked := {}
	var shafts := {}
	var edges := []
	for x in range(1,4):
		for z in range(1,4):
			var index := Vector2i(x,z)
			if (incoming.a.x==incoming.b.x and x==incoming.a.x) or (incoming.a.y==incoming.b.y and z==incoming.a.y):
				blocked[index] = true
				shafts[index] = true
			elif (outgoing.a.x==outgoing.b.x and x==outgoing.a.x) or (outgoing.a.y==outgoing.b.y and z==outgoing.a.y):
				blocked[index] = true
			else:
				rooms[index] = {"id":rng.randi_range(0,5),"use":["study","kitchen","meeting","lounge"][rng.randi_range(0,3)]}
	var passage := {}
	for x in GRID:
		for z in GRID:
			var a := Vector2i(x,z)
			if blocked.has(a):
				continue
			for offset in [Vector2i.RIGHT,Vector2i.DOWN]:
				var b: Vector2i = a+offset
				if not _valid(b) or blocked.has(b):
					continue
				var ordered := edge_key(a,b)
				if not rooms.has(a) and not rooms.has(b):
					passage[ordered] = "open"
				else:
					passage[ordered] = "door" if rng.randf()<0.45 else "wall"
	# All room cells must have a walkable route to both stair landings.
	var reachable := _reachable(incoming.b,passage)
	while reachable.size()<GRID*GRID-blocked.size():
		var added := false
		for key: Vector4i in passage:
			if passage[key]!="wall":
				continue
			var a := Vector2i(key.x,key.y)
			var b := Vector2i(key.z,key.w)
			if reachable.has(a)!=reachable.has(b):
				passage[key] = "door"
				added = true
				break
		if not added:
			return {}
		reachable = _reachable(incoming.b,passage)
	if not reachable.has(outgoing.a):
		return {}
	var has_vent := false
	var has_window := false
	for key: Vector4i in passage:
		var a := Vector2i(key.x,key.y)
		var b := Vector2i(key.z,key.w)
		var label: String = passage[key]
		if label=="wall" and not has_vent and (rooms.has(a) or rooms.has(b)):
			label = "vent"
			passage[key] = label
			has_vent = true
		elif label=="wall" and not has_window and rooms.has(a)!=rooms.has(b) and posmod(hash([seed,key]),3)==0:
			label = "security_glass"
			passage[key] = label
			has_window = true
		if label!="open":
			edges.append({"a":a,"b":b,"kind":label,"key":key})
	for a: Vector2i in blocked:
		for shift in OFFSETS:
			var b: Vector2i = a+shift
			if not _valid(b) or blocked.has(b):
				continue
			var entry: Vector2i = incoming.b
			if rooms.has(b):
				edges.append({"a":a,"b":b,"kind":"wall","key":edge_key(a,b)})
			elif shafts.has(a) and b!=entry and b!=outgoing.a:
				edges.append({"a":a,"b":b,"kind":"rail","key":edge_key(a,b)})
	return {"rooms":rooms,"blocked":blocked,"edges":edges,"passage":passage,"incoming":incoming,"outgoing":outgoing}


static func _valid(at: Vector2i) -> bool:
	return at.x>=0 and at.x<GRID and at.y>=0 and at.y<GRID


static func edge_key(a: Vector2i,b: Vector2i) -> Vector4i:
	if a.x*GRID+a.y>b.x*GRID+b.y:
		return Vector4i(b.x,b.y,a.x,a.y)
	return Vector4i(a.x,a.y,b.x,b.y)


static func _reachable(from: Vector2i, passage: Dictionary) -> Dictionary:
	var seen := {from:from}
	var queue: Array[Vector2i] = [from]
	var index := 0
	while index<queue.size():
		var at := queue[index]
		index += 1
		for offset in OFFSETS:
			var to: Vector2i = at+offset
			if seen.has(to) or not passage.get(edge_key(at,to),"wall") in ["open","door"]:
				continue
			seen[to] = at
			queue.append(to)
	return seen


static func route(from: Vector2i, to: Vector2i, passage: Dictionary) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	var seen := _reachable(from,passage)
	if not seen.has(to):
		return steps
	while to!=from:
		steps.push_front(to)
		to = seen[to]
	return steps
