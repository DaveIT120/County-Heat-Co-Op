extends RefCounted
## Grundriss des eigenen Hauses umbauen. Eine Etage ist {"rooms":[{rect,use}],"walls":[…]} wie bei
## county_room_layout.gd: Zimmer sind Rechtecke, die Wände dazwischen ergeben sich daraus. Treppenhaus-Teile
## („stairs“) bleiben, wo die Treppe ist.

const Layout := preload("res://county_room_layout.gd")
const SMALLEST := 1.75
const GRID := 0.25
## Reihenfolge beim Durchklicken einer Wand.
const KINDS := ["wall","door","open","gone"]
const KIND_NAMES := {"wall":"Wand","door":"Tür","open":"Durchgang","gone":"Wand weg"}


static func copy(plan: Dictionary) -> Dictionary:
	var result := {"rooms":[],"walls":[]}
	for room: Dictionary in plan.rooms:
		result.rooms.append({"rect":room.rect,"use":room.use})
	for wall: Dictionary in plan.walls:
		var edge := {}
		for field in ["from","to","a","b","kind","id","width"]:
			if wall.has(field):
				edge[field] = wall[field]
		# Lüftungen gibt es im eigenen Haus nicht.
		if edge.get("kind")=="vent":
			edge.kind = "wall"
		if edge.get("kind")=="open" and plan.rooms[edge.a].use!="stairs" and plan.rooms[edge.b].use!="stairs" and edge.width>edge.from.distance_to(edge.to)-0.3:
			edge.gone = true
		result.walls.append(edge)
	return result


## Links und rechts vertauscht (Treppe auf der anderen Seite).
static func mirror(plan: Dictionary) -> Dictionary:
	var result := copy(plan)
	for room: Dictionary in result.rooms:
		var rect: Rect2 = room.rect
		room.rect = Rect2(-rect.end.x,rect.position.y,rect.size.x,rect.size.y)
	for wall: Dictionary in result.walls:
		wall.from = Vector2(-wall.from.x,wall.from.y)
		wall.to = Vector2(-wall.to.x,wall.to.y)
		if wall.from.x>wall.to.x:
			var swap: Vector2 = wall.from
			wall.from = wall.to
			wall.to = swap
	return result


static func kind_of(edge: Dictionary) -> String:
	return "gone" if edge.get("gone",false) else str(edge.kind)


static func set_kind(edge: Dictionary, kind: String) -> bool:
	var span: float = edge.from.distance_to(edge.to)
	if kind in ["door","open"] and span<Layout.DOOR+0.3:
		return false
	edge.erase("gone")
	edge.kind = "open" if kind=="gone" else kind
	edge.width = Layout.DOOR if kind=="door" else minf(2.2,span-0.25) if kind=="open" else span-0.02
	if kind=="gone":
		edge.gone = true
	return true


## Nach jeder Änderung an den Zimmern: Wände neu aus den Rechtecken, Türen bleiben zwischen denselben Zimmern.
static func rewall(plan: Dictionary, footprint: Vector2, stair: float, run: float, side: int) -> void:
	var before := {}
	for wall: Dictionary in plan.walls:
		if wall.has("a"):
			before[Vector2i(wall.a,wall.b)] = kind_of(wall)
	var walls: Array = []
	for a in plan.rooms.size():
		for b in range(a+1,plan.rooms.size()):
			var edge: Dictionary = Layout._shared(plan.rooms[a].rect,plan.rooms[b].rect)
			if edge.is_empty():
				continue
			edge.merge({"a":a,"b":b,"kind":"wall","id":walls.size(),"width":Layout.DOOR})
			var kind: String = before.get(Vector2i(a,b),"open" if "stairs" in [plan.rooms[a].use,plan.rooms[b].use] else "wall")
			set_kind(edge,kind)
			walls.append(edge)
	if stair>0.0:
		var x := (footprint.x*0.5-stair)*side
		for room: Dictionary in plan.rooms:
			var rect: Rect2 = room.rect
			var low := maxf(rect.position.y,-run*0.5)
			var high := minf(rect.end.y,run*0.5)
			if room.use!="stairs" and high-low>0.02 and is_equal_approx(rect.end.x if side>0 else rect.position.x,x):
				walls.append({"from":Vector2(x,low),"to":Vector2(x,high),"kind":"wall"})
	plan.walls = walls


## Alle Zimmerkanten, die auf derselben durchgehenden Linie liegen. axis 0: senkrechte Wand (x fest).
static func line_of(plan: Dictionary, edge: Dictionary) -> Dictionary:
	var axis := 0 if is_equal_approx(edge.from.x,edge.to.x) else 1
	var at: float = edge.from[axis]
	var other := 1-axis
	var low: float = minf(edge.from[other],edge.to[other])
	var high: float = maxf(edge.from[other],edge.to[other])
	var before: Array = []
	var after: Array = []
	var grown := true
	while grown:
		grown = false
		for i in plan.rooms.size():
			var rect: Rect2 = plan.rooms[i].rect
			if rect.end[other]<=low+0.02 or rect.position[other]>=high-0.02 or i in before or i in after:
				continue
			if is_equal_approx(rect.end[axis],at):
				before.append(i)
			elif is_equal_approx(rect.position[axis],at):
				after.append(i)
			else:
				continue
			low = minf(low,rect.position[other])
			high = maxf(high,rect.end[other])
			grown = true
	return {"axis":axis,"at":at,"before":before,"after":after}


static func movable(plan: Dictionary, edge: Dictionary) -> bool:
	if not edge.has("a"):
		return false
	var line := line_of(plan,edge)
	return not line.before.is_empty() and not line.after.is_empty() and (line.before+line.after).all(func(i): return plan.rooms[i].use!="stairs")


## Wie weit die Linie wandern darf.
static func limits(plan: Dictionary, line: Dictionary) -> Vector2:
	var span := Vector2(-INF,INF)
	for i: int in line.before:
		span.x = maxf(span.x,plan.rooms[i].rect.position[line.axis]+SMALLEST)
	for i: int in line.after:
		span.y = minf(span.y,plan.rooms[i].rect.end[line.axis]-SMALLEST)
	return span


static func move_line(plan: Dictionary, line: Dictionary, to: float) -> void:
	for i: int in line.before:
		var rect: Rect2 = plan.rooms[i].rect
		rect.size[line.axis] = to-rect.position[line.axis]
		plan.rooms[i].rect = rect
	for i: int in line.after:
		var rect: Rect2 = plan.rooms[i].rect
		var end := rect.end[line.axis]
		rect.position[line.axis] = to
		rect.size[line.axis] = end-to
		plan.rooms[i].rect = rect
	line.at = to


## Zimmer teilen. false: Eine Hälfte wäre zu klein.
static func split(plan: Dictionary, index: int, axis: int, at: float) -> bool:
	var rect: Rect2 = plan.rooms[index].rect
	if plan.rooms[index].use=="stairs" or at-rect.position[axis]<SMALLEST or rect.end[axis]-at<SMALLEST or plan.rooms.size()>=16:
		return false
	var second := rect
	second.position[axis] = at
	second.size[axis] = rect.end[axis]-at
	rect.size[axis] = at-rect.position[axis]
	plan.rooms[index].rect = rect
	plan.rooms.append({"rect":second,"use":plan.rooms[index].use})
	return true


## Zwei Zimmer zu einem, wenn zusammen ein Rechteck herauskommt.
static func merge_rooms(plan: Dictionary, edge: Dictionary) -> bool:
	if not edge.has("a"):
		return false
	var a: Dictionary = plan.rooms[edge.a]
	var b: Dictionary = plan.rooms[edge.b]
	var both: Rect2 = (a.rect as Rect2).merge(b.rect)
	if a.use=="stairs" or b.use=="stairs" or absf(both.get_area()-a.rect.get_area()-b.rect.get_area())>0.05:
		return false
	a.rect = both
	var gone: int = edge.b
	plan.rooms.remove_at(gone)
	var kept: Array = []
	for wall: Dictionary in plan.walls:
		if not wall.has("a") or gone in [wall.a,wall.b] and edge.a in [wall.a,wall.b]:
			continue
		for field in ["a","b"]:
			if wall[field]==gone:
				wall[field] = edge.a
			elif wall[field]>gone:
				wall[field] -= 1
		if wall.a>wall.b:
			var swap: int = wall.a
			wall.a = wall.b
			wall.b = swap
		kept.append(wall)
	plan.walls = kept
	return true


## Leer = alles gut, sonst der Grund, warum es so nicht geht.
static func problem(plan: Dictionary) -> String:
	var links: Array = plan.walls.filter(func(edge): return edge.has("a") and edge.kind in ["door","open"])
	var seen := {0:true}
	var queue := [0]
	while not queue.is_empty():
		var room: int = queue.pop_back()
		for edge: Dictionary in links:
			if room in [edge.a,edge.b]:
				var next: int = edge.b if edge.a==room else edge.a
				if not seen.has(next):
					seen[next] = true
					queue.append(next)
	for i in plan.rooms.size():
		if not seen.has(i):
			return "%s hat keine Tür zum Rest vom Haus." % ("Die Treppe" if plan.rooms[i].use=="stairs" else "Ein Zimmer (%s)" % Layout.LABELS[plan.rooms[i].use])
	return ""


## Was übers Netz kommt oder im Spielstand steht: nur ganze, passende Grundrisse.
static func valid(plan: Variant, footprint: Vector2) -> bool:
	if not plan is Dictionary or not plan.get("rooms") is Array or not plan.get("walls") is Array or plan.rooms.is_empty() or plan.rooms.size()>20 or plan.walls.size()>120:
		return false
	var area := 0.0
	var bounds := Rect2(-footprint*0.5,footprint).grow(0.05)
	for room: Variant in plan.rooms:
		if not room is Dictionary or not room.get("rect") is Rect2 or not Layout.LABELS.has(room.get("use")) or not (room.rect as Rect2).is_finite() or not bounds.encloses(room.rect) or minf(room.rect.size.x,room.rect.size.y)<0.5:
			return false
		area += room.rect.get_area()
	for wall: Variant in plan.walls:
		if not wall is Dictionary or not wall.get("from") is Vector2 or not wall.get("to") is Vector2 or wall.get("kind") not in ["wall","door","open"] or not bounds.has_point(wall.from) or not bounds.has_point(wall.to):
			return false
		if wall.has("a") and (int(wall.a)<0 or int(wall.b)<0 or int(wall.a)>=plan.rooms.size() or int(wall.b)>=plan.rooms.size()):
			return false
		if wall.kind!="wall" and (not wall.has("a") or not wall.has("id") or not wall.get("width") is float):
			return false
	return area<footprint.x*footprint.y+0.5 and problem(plan).is_empty()
