extends RefCounted

const DOOR_WIDTH := 1.64
const WALK_WIDTH := 0.96


static func generate(kind: String, footprint: Vector2, count: int, stair_width: float, run: float, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for attempt in 5:
		var plan := _candidate(kind,footprint,count,stair_width,run,rng,attempt==4)
		if reachable(plan,footprint,stair_width,run):
			return plan
	return {}


static func _candidate(kind: String, size: Vector2, count: int, stair_width: float, run: float, rng: RandomNumberGenerator, fallback: bool) -> Dictionary:
	var homes := kind in ["house","villa","terrace"]
	var rear_fraction := rng.randf_range(0.30,0.38) if homes else rng.randf_range(0.02,0.09)
	var floors := [[]]
	for floor_index in range(1,count+1):
		var rooms := []
		var count_rooms := 2 if size.y<15.0 else rng.randi_range(2,3) if size.y<22.0 else rng.randi_range(3,4)
		var start := -size.y/2
		for i in count_rooms:
			var finish := -size.y/2+size.y*(i+1)/count_rooms
			if i<count_rooms-1 and not fallback:
				finish += rng.randf_range(-0.42,0.42)
			var doorway := (start+finish)/2
			if not fallback:
				doorway += rng.randf_range(-0.42,0.42)
			var uses := ["study","kitchen","lounge","bedroom"] if homes or kind=="apartment" or kind=="hotel" else ["study","meeting","study","kitchen"]
			var use: String = uses[posmod(rng.randi()+i+floor_index,uses.size())]
			var loot: String = ["vase","closet","safe","painting"][rng.randi_range(0,3)]
			if i==0 and floor_index==count:
				loot = "painting"
			rooms.append({"span":Vector2(start,finish),"door":doorway,"use":use,"loot":loot})
			start = finish
		floors.append(rooms)
	return {"floors":floors,"rear":0.0 if kind in ["guns","clothing","hospital","firehouse"] else size.x*rear_fraction,"hall_x":size.x/2-stair_width-2.55,
		"landing":minf(run/2+0.77,size.y/2-0.42)}


static func reachable(plan: Dictionary, size: Vector2, stair_width: float, run: float) -> bool:
	if plan.is_empty() or absf(plan.rear)+0.825>size.x/2-0.12:
		return false
	var floors: Array = plan.floors
	if floors.size()==1:
		return size.x>WALK_WIDTH+2.0 and size.y>2.0
	var hall_width: float = size.x/2-stair_width-plan.hall_x
	var landing_width := (size.y-run)/2
	if stair_width<WALK_WIDTH or hall_width<WALK_WIDTH or landing_width<WALK_WIDTH or plan.landing<=run/2:
		return false
	var graph := AStar3D.new()
	graph.add_point(0,Vector3.ZERO)
	graph.add_point(1,Vector3(plan.rear,0,-size.y/2))
	graph.connect_points(0,1)
	var previous := 0
	var next := 2
	for index in range(1,floors.size()):
		var corridor := next
		next += 1
		graph.add_point(corridor,Vector3(plan.hall_x+hall_width/2,index,0))
		graph.connect_points(previous,corridor)
		previous = corridor
		for room in floors[index]:
			var span: Vector2 = room.span
			if DOOR_WIDTH<WALK_WIDTH or room.door-span.x<DOOR_WIDTH/2+0.22 or span.y-room.door<DOOR_WIDTH/2+0.22:
				return false
			graph.add_point(next,Vector3(plan.hall_x-0.8,index,room.door))
			graph.connect_points(corridor,next)
			if graph.get_id_path(0,next).is_empty():
				return false
			next += 1
	return not graph.get_id_path(1,previous).is_empty()
