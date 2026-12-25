extends Node3D

const Sedan := preload("res://citizen_car.gd")
const Props := preload("res://prop_mesh.gd")
const SPEED := 18.0
const SPACING := 19.0
const RENDER_RANGE := 185.0
var world: Node3D
var land: Node3D
var lanes: Array[Dictionary] = []
var cars := {}
var _progress := {}
var _tick := 0.0


func setup(host: Node3D, landscape: Node3D) -> void:
	world = host
	land = landscape
	for road in land.roads.paved_routes:
		var curve: Curve2D = road.curve
		var distance := curve.get_baked_length()
		var start := curve.sample_baked(0.0)
		var finish := curve.sample_baked(distance)
		if road.urban:
			continue
		var edge_at_start := maxf(absf(start.x),absf(start.y)) >= 2035.0
		var edge_at_end := maxf(absf(finish.x),absf(finish.y)) >= 2035.0
		if not edge_at_start and not edge_at_end:
			continue
		lanes.append({"curve":curve,"length":distance,"offset":float(lanes.size())*7.2,"limit":clampi(ceili(distance/360),3,9)})
		if edge_at_start:
			_build_portal(curve.sample_baked(31.0),curve.sample_baked(56.0),road.radius)
		if edge_at_end:
			_build_portal(curve.sample_baked(distance-31.0),curve.sample_baked(distance-56.0),road.radius)
	# Connected roads can share a portal at the same map boundary.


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


func _initial_progress(lane: Dictionary, index: int, elapsed: float) -> float:
	var length: float = lane.length
	return fposmod(elapsed*SPEED+lane.offset*14.0+index*(length/lane.limit+SPACING),length+92.0)-46.0


func _lane_position(lane: Dictionary, index: int, progress: float) -> Dictionary:
	var curve: Curve2D = lane.curve
	var length: float = lane.length
	var reverse := index%2==0
	var distance := length-progress if reverse else progress
	var point := curve.sample_baked(distance)
	var heading := curve.sample_baked(maxf(0.0,distance-2.0)).direction_to(curve.sample_baked(minf(length,distance+2.0)))
	if reverse:
		heading = -heading
	return {"at":point+Vector2(-heading.y,heading.x)*2.65,"direction":heading}


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	delta = preload("res://sim_lod.gd").per_frame(self,delta)
	if delta<=0.0:
		return
	for id: Vector2i in cars.keys():
		_advance(id,delta)
	_tick += delta
	if _tick<0.18:
		return
	_tick = 0.0
	var now: float = world.clock.seconds()
	for i in lanes.size():
		var lane := lanes[i]
		for j in int(lane.limit):
			var id := Vector2i(i,j)
			if cars.has(id):
				continue
			var distance := _initial_progress(lane,j,now)
			if distance<0.0 or distance>=lane.length:
				continue
			var pose := _lane_position(lane,j,distance)
			if _near_player(pose.at):
				_add_commuter(id,pose,distance)


func _advance(id: Vector2i, delta: float) -> void:
	var car: Sedan = cars[id]
	var lane := lanes[id.x]
	var current: float = _progress[id]
	var state := _lane_position(lane,id.y,current)
	if current>=float(lane.length)-0.02 or not _near_player(state.at,RENDER_RANGE+28.0):
		_remove_commuter(id)
		return
	var future := _lane_position(lane,id.y,minf(lane.length,current+10.0))
	var heading: Vector2 = state.direction
	var bend := heading.dot(future.direction)
	var target_speed := lerpf(7.5,SPEED,smoothstep(0.60,0.98,bend))
	var next := minf(lane.length,current+target_speed*delta)
	var next_state := _lane_position(lane,id.y,next)
	car.rotation.y = lerp_angle(car.rotation.y,atan2(-heading.x,-heading.y),1.0-exp(-10.0*delta))
	var destination: Vector3 = world.population._traffic_destination(car,next_state.at,true)
	var before := car.global_position
	world.population._move_traffic_car(car,destination)
	car.speed = (car.global_position-before).slide(Vector3.UP).length()/maxf(delta,0.001)
	var at := Vector2(car.global_position.x,car.global_position.z)
	if at.distance_squared_to(next_state.at)<0.14*0.14:
		_progress[id] = next


func _near_player(at: Vector2, distance := RENDER_RANGE) -> bool:
	for player in world.players.get_children():
		if Vector2(player.global_position.x,player.global_position.z).distance_squared_to(at)<distance*distance:
			return true
	return false


func _add_commuter(id: Vector2i, pose: Dictionary, distance: float) -> void:
	var at: Vector2 = pose.at
	var heading: Vector2 = pose.direction
	var vehicle := Sedan.new()
	vehicle.name = "CountyCommuter%d_%d" % [id.x,id.y]
	vehicle.set_meta("commuter",true)
	vehicle.position = Vector3(at.x,land._ground_y(at.x,at.y)+0.19,at.y)
	vehicle.rotation.y = atan2(-heading.x,-heading.y)
	add_child(vehicle)
	vehicle.build(id.x*19+id.y)
	vehicle.set_physics_process(false)
	vehicle.set_process(false)
	vehicle.collision_mask = 1 | 16
	cars[id] = vehicle
	_progress[id] = distance
	var driver := preload("res://crew_model.gd").new()
	driver.npc_render = true
	vehicle.add_child(driver)
	var looks := preload("res://county_profiles.gd").appearance(hash(["driver", id]))
	looks["detail_seed"] = absi(hash(["driver_face", id]))
	driver.build(Color("#53747a"),false,"",looks)
	driver.position = vehicle.to_local(vehicle.crew_seat_position(0))
	driver.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,0,1.0,&"",0.0)


func _remove_commuter(id: Vector2i) -> void:
	cars[id].queue_free()
	cars.erase(id)
	_progress.erase(id)


func reset() -> void:
	for car in cars.values():
		car.queue_free()
	cars.clear()
	_progress.clear()
