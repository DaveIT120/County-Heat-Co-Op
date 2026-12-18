extends RefCounted

const L := preload("res://heist_central/central_layout.gd")
const CAMERA_ANGLE := 0.53
const CAMERA_RANGE := 15.0


static func select(day: int,difficulty: int,repeated := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var tier := clampi(difficulty,1,3)
	rng.seed = hash(["heist_central",day,tier,repeated])
	var camera_count := 4+tier*2+(2 if repeated else 0)
	var candidates := _camera_candidates()
	var cameras: Array[Dictionary] = []
	for zone in L.CAMERA_ANCHORS:
		var eligible := candidates.filter(func(camera): return camera.zone==zone)
		_choose_camera(eligible,cameras,rng)
	while cameras.size()<camera_count and not candidates.is_empty():
		var count := cameras.size()
		_choose_camera(candidates,cameras,rng)
		if cameras.size()==count:
			break
	while not _all_entries_clear(cameras):
		var worst := -1
		var highest := 0
		for i in cameras.size():
			var alone: Array[Dictionary] = [cameras[i]]
			var weight := _covered_nodes(alone).size()
			if weight>highest:
				worst = i
				highest = weight
		if worst<0:
			break
		cameras.remove_at(worst)
	for potential in candidates:
		if cameras.size()>=camera_count:
			break
		if not _camera_fits(potential,cameras):
			continue
		cameras.append(potential)
		if not _all_entries_clear(cameras):
			cameras.pop_back()
	var locks := {}
	for gate in L.LOCKS:
		var choices: Array = L.LOCKS[gate]
		locks[gate] = choices[rng.randi_range(0,choices.size()-1)]
	return {
		"cameras":cameras,"locks":locks,
		"lasers":_pick_indices(L.LASER_ANCHORS.size(),tier+1+int(repeated),rng),
		"plates":_pick_indices(L.PLATE_ANCHORS.size(),[3,4,6][tier-1]+2*int(repeated),rng),
		"posts":_pick_indices(L.POST_ANCHORS.size(),2+int(tier>1)+int(repeated),rng),
		"patrol_count":3+(tier-1)*2+int(repeated)-int(tier>1),
		"perimeter_count":2+int(tier==3)+int(repeated),
		"desks":_pick_indices(L.DESKS.size(),4+tier*2,rng)
	}


static func _pick_indices(total: int,count: int,rng: RandomNumberGenerator) -> Array[int]:
	var remaining: Array[int] = []
	var picked: Array[int] = []
	for i in total:
		remaining.append(i)
	for _slot in mini(count,total):
		var index := rng.randi_range(0,remaining.size()-1)
		picked.append(remaining[index])
		remaining.remove_at(index)
	return picked


static func _camera_candidates() -> Array[Dictionary]:
	var cameras: Array[Dictionary] = []
	for zone in L.CAMERA_ANCHORS:
		var entries: Array = L.CAMERA_ANCHORS[zone]
		for i in entries.size():
			var data: Array = entries[i]
			var at := Vector3(data[0],data[1],data[2])
			var heading := at.direction_to(Vector3(data[3],data[1],data[4]))
			cameras.append({"id":"%s_%02d" % [zone,i],"zone":zone,"at":at,"yaw":atan2(-heading.x,-heading.z),
				"weight":4 if zone=="gewölbe" else (3 if zone=="saal" else 2)})
	return cameras


static func _camera_fits(candidate: Dictionary,selected: Array[Dictionary]) -> bool:
	for camera in selected:
		if candidate.id==camera.id or candidate.at.distance_squared_to(camera.at)<36.0:
			return false
	return true


static func _choose_camera(candidates: Array,selected: Array[Dictionary],rng: RandomNumberGenerator) -> void:
	var bag: Array[Dictionary] = []
	for camera in candidates:
		if _camera_fits(camera,selected):
			for _ticket in camera.weight:
				bag.append(camera)
	if not bag.is_empty():
		selected.append(bag[rng.randi_range(0,bag.size()-1)])


static func _covered_nodes(cameras: Array[Dictionary]) -> Dictionary:
	var blocked := {}
	for point in L.PATROL_NODES:
		var at: Vector3 = L.PATROL_NODES[point]+Vector3.UP*1.25
		for camera in cameras:
			var offset: Vector3 = at-camera.at
			var horizontal := offset.slide(Vector3.UP)
			var forward := Vector3.FORWARD.rotated(Vector3.UP,camera.yaw)
			if absf(offset.y)<2.7 and horizontal.length_squared()<CAMERA_RANGE*CAMERA_RANGE and horizontal.normalized().dot(forward)>=cos(CAMERA_ANGLE):
				blocked[point] = true
				break
	return blocked


static func _all_entries_clear(cameras: Array[Dictionary]) -> bool:
	var blocked := _covered_nodes(cameras)
	for route in ["a","b","c","d"]:
		if route_between(L.ENTRY_NODES[route],"cellar_up",blocked).is_empty():
			return false
	return true


## Kürzester Weg nach Länge (Dijkstra) – für Einheiten, die quer übers Gelände anrücken. route_between
## zählt nur Kanten und nimmt dabei gern einen weiten Umweg über den Hof.
## penalty: zusätzliche Kosten (Meter) für bestimmte Kanten, Schlüssel edge_key(a,b) – so verteilen
## sich Einheiten auf verschiedene Wege, statt alle denselben Gang zu nehmen.
static func edge_key(a: String,b: String) -> String:
	return a+"|"+b if a<b else b+"|"+a


static func shortest_route(start: String,finish: String,blocked := {},penalty := {}) -> Array[String]:
	if blocked.has(start) or blocked.has(finish) or not L.PATROL_NODES.has(start) or not L.PATROL_NODES.has(finish):
		return []
	var cost := {start:0.0}
	var previous := {start:""}
	var open: Array[String] = [start]
	var done := {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if float(cost[open[i]])<float(cost[open[best]]):
				best = i
		var point: String = open[best]
		open.remove_at(best)
		if point==finish:
			var result: Array[String] = [point]
			while point!=start:
				point = previous[point]
				result.push_front(point)
			return result
		done[point] = true
		for edge in L.PATROL_EDGES:
			if point not in edge:
				continue
			var next: String = edge[1] if edge[0]==point else edge[0]
			if done.has(next) or blocked.has(next):
				continue
			var step: float = float(cost[point])+(L.PATROL_NODES[point] as Vector3).distance_to(L.PATROL_NODES[next])+float(penalty.get(edge_key(point,next),0.0))
			if not cost.has(next) or step<float(cost[next]):
				cost[next] = step
				previous[next] = point
				if next not in open:
					open.append(next)
	return []


static func route_between(start: String,finish: String,blocked := {}) -> Array[String]:
	if blocked.has(start) or blocked.has(finish):
		return []
	var queue: Array[String] = [start]
	var previous := {start:""}
	var cursor := 0
	while cursor<queue.size():
		var point := queue[cursor]
		cursor += 1
		if point==finish:
			var result: Array[String] = [point]
			while point!=start:
				point = previous[point]
				result.push_front(point)
			return result
		for edge in L.PATROL_EDGES:
			if point not in edge:
				continue
			var next: String = edge[1] if edge[0]==point else edge[0]
			if not previous.has(next) and not blocked.has(next):
				previous[next] = point
				queue.append(next)
	return []


## Wegkosten von jedem Knoten bis finish (Dijkstra rückwärts), für „von wo aus loslaufen?“.
static func distances_to(finish: String,blocked := {},penalty := {}) -> Dictionary:
	var cost := {finish:0.0}
	var open: Array[String] = [finish]
	var done := {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if float(cost[open[i]])<float(cost[open[best]]):
				best = i
		var point: String = open[best]
		open.remove_at(best)
		done[point] = true
		for edge in L.PATROL_EDGES:
			if point not in edge:
				continue
			var next: String = edge[1] if edge[0]==point else edge[0]
			if done.has(next) or blocked.has(next):
				continue
			var step: float = float(cost[point])+(L.PATROL_NODES[point] as Vector3).distance_to(L.PATROL_NODES[next])+float(penalty.get(edge_key(point,next),0.0))
			if not cost.has(next) or step<float(cost[next]):
				cost[next] = step
				if next not in open:
					open.append(next)
	return cost
