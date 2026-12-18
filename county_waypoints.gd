extends Node3D

var world: Node3D
var marker := Vector2.INF
var route: Array[Dictionary] = []
var step := 0
var autopilot := false
var _origin := Vector2.INF
var position_xz := Vector2.INF
var remaining := 0.0
var instruction := ""
var bearing := Vector2.ZERO
var _driving := false
var _refresh := 0.0
var _guide := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()


func _ready() -> void:
	_paint.albedo_color = Color("#58cfee")
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.mesh = _guide
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func place(point: Vector2) -> void:
	if point.is_finite():
		clear()
		marker = point
		_origin = Vector2.INF
		_refresh = 0.0


func clear() -> void:
	marker = Vector2.INF
	position_xz = Vector2.INF
	instruction = ""
	step = 0
	autopilot = false
	route.clear()
	_guide.clear_surfaces()


func toggle_drive(player: CharacterBody3D) -> void:
	if autopilot:
		autopilot = false
		player.gear.notice("Autopilot aus")
	elif not marker.is_finite() or not is_instance_valid(player.vehicle) or player.car_pose<0.92:
		player.gear.notice("Im Auto ein Kartenziel auswählen.")
	elif not player.vehicle.engine_on:
		player.gear.notice("Motor starten, um automatisch zu fahren.")
	else:
		_rebuild(_xz(player.vehicle.global_position),true)
		autopilot = not route.is_empty()
		player.gear.notice("Autopilot aktiv" if autopilot else "Keine Straßenroute verfügbar.")


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh>0.0 or not marker.is_finite():
		return
	_refresh = 0.15
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player:
		return
	var driving: bool = is_instance_valid(player.vehicle) and player.car_pose>0.88
	var here := _xz(player.vehicle.global_position if driving else player.global_position)
	position_xz = here
	if not driving or player.vehicle.driver_id!=multiplayer.get_unique_id():
		autopilot = false
	if not _origin.is_finite() or driving!=_driving:
		_rebuild(here,driving)
	else:
		_advance(here)
		# Don't keep searching for a road every frame in open country.
		var deviation := here.distance_to(_origin)
		if not route.is_empty():
			var start: Vector2 = route[step-1].at if step>0 else _origin
			deviation = here.distance_to(Geometry2D.get_closest_point_to_segment(here,start,route[step].at))
		if deviation > (12.0 if driving else 8.0) and here.distance_to(_origin)>10.0:
			_rebuild(here,driving)
	if not driving and not route.is_empty() and (here.distance_to(marker)<12 or
			(step==route.size()-1 and here.distance_to(route[step].at)<3)):
		route.clear()
		_origin = here
		step = 0
	if route.is_empty():
		autopilot = false
	_guidance(here)
	if driving and here.distance_to(marker)>4.0:
		_draw_road(here)
	else:
		_guide.clear_surfaces()


func _rebuild(from: Vector2, driving: bool) -> void:
	_origin = from
	_driving = driving
	step = 0
	var travel = world.population.roads.travel
	if driving:
		route = travel.navigation_route(from,marker)
	elif from.distance_to(marker)<18.0:
		route.clear()
	else:
		route = travel.foot_route(from,marker)
		# The sidewalk graph only covers the city. Avoid detours through
		# town when either endpoint is well outside its coverage.
		if route.is_empty() or from.distance_to(route.front().at)>36 or marker.distance_to(route.back().at)>36:
			route = travel.navigation_route(from,marker)
	var distance := 0.0
	var last := marker
	for i in range(route.size()-1,-1,-1):
		distance += last.distance_to(route[i].at)
		route[i].remaining = distance
		last = route[i].at
	_advance(from)


func _red(point: Dictionary) -> bool:
	return autopilot and point.controlled and not world.clock.cars_may_cross(point.east)


func _advance(here: Vector2) -> void:
	while step+1<route.size():
		var target: Vector2 = route[step].at
		var forward := target.direction_to(route[step+1].at)
		var offset := here-target
		var passed := offset.dot(forward)>0 and absf(offset.cross(forward))<7 and offset.length()<20
		if _red(route[step]) and offset.dot(forward)<0.4:
			break
		if not passed and offset.length()>(3.3 if _driving else 1.8):
			break
		step += 1


func _guidance(here: Vector2) -> void:
	remaining = here.distance_to(marker)
	bearing = marker-here
	instruction = "Direkt zum Ziel"
	if remaining<4.0:
		instruction = "Ziel erreicht"
		return
	if route.is_empty():
		return
	var next: Vector2 = route[step].at
	if step==route.size()-1 and here.distance_to(next)<5.0:
		instruction = "Weiter zu Fuß" if _driving else "Zum Ziel"
		return
	remaining = here.distance_to(next)+route[step].remaining
	instruction = "Geradeaus"
	var distance := here.distance_to(next)
	var end := mini(route.size()-1,step+60)
	for i in range(step,end+1):
		var at: Vector2 = route[i].at
		if distance<10.0 or i==step:
			bearing = at-here
		if _red(route[i]) and distance<24:
			instruction = "Rote Ampel"
			return
		# Measure over several samples to ignore small lane offsets at junctions.
		var before: Vector2 = route[maxi(0,i-2)].at
		var after: Vector2 = route[mini(route.size()-1,i+2)].at
		if before.distance_to(at)>4 and after.distance_to(at)>4:
			var angle := (at-before).angle_to(after-at)
			if absf(angle)>0.72:
				if distance<12:
					bearing = after-here
				instruction = ("Rechts" if angle>0 else "Links") + " in %d m" % roundi(distance)
				return
		if i<end:
			distance += at.distance_to(route[i+1].at)
		if distance>200:
			break


func controls(car: CharacterBody3D, manual: Vector3) -> Vector3:
	if not autopilot:
		return manual
	if manual.length_squared()>0.03 or not car.engine_on or car.wrecked or route.is_empty():
		autopilot = false
		return manual
	var here := _xz(car.global_position)
	_advance(here)
	var next: Dictionary = route[step]
	var to: Vector2 = next.at-here
	var length := to.length()
	if step==route.size()-1 and length<4.2:
		if absf(car.speed)<0.45:
			autopilot = false
		return Vector3(0,0,1)
	# Aim ahead on straights but never look past a stop line.
	var aim := step
	while aim+1<route.size() and to.length()<clampf(absf(car.speed)*0.7,4.0,8.0) and not _red(route[aim]):
		aim += 1
		to = route[aim].at-here
	var facing := _xz(-car.global_basis.z).normalized()
	var heading := angle_difference(facing.angle(),to.angle())
	var reverse := absf(heading)>2.12 and absf(car.speed)<3.2 and step==0
	var reverse_heading := angle_difference((-facing).angle(),to.angle())
	var steer := clampf((-reverse_heading if reverse else heading)*2.6,-1.0,1.0)
	var speed_target := 9.5 if absf(heading)<0.22 else 6.0 if absf(heading)<0.65 else 2.8
	var stop_distance := length
	for i in range(step,mini(step+6,route.size())):
		if i>step:
			stop_distance += route[i-1].at.distance_to(route[i].at)
		if i==route.size()-1 or _red(route[i]):
			speed_target = minf(speed_target,sqrt(10.0*maxf(0,stop_distance-0.6)))
			break
	if _red(next):
		if length<0.72 or (length<6.0 and to.dot(facing)<0.72):
			return Vector3(steer,0,1)
		speed_target = minf(speed_target,sqrt(12.0*(length-0.60)))
		if absf(car.speed)>speed_target+0.25:
			return Vector3(steer,0,1)
	var eye := car.global_position+Vector3.UP*0.72
	var ahead := -car.global_basis.z if not reverse else car.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(eye,eye+ahead*(2.2+absf(car.speed)*0.45),1|16,[car.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty() or absf(car.speed)>speed_target+1.5:
		return Vector3(steer,0,1)
	return Vector3(steer,-0.27 if reverse else clampf(speed_target/22.0,0.12,0.73),0)


func _draw_road(here: Vector2) -> void:
	_guide.clear_surfaces()
	if route.is_empty() or step>=route.size():
		return
	var current := here
	var begun := false
	for index in range(step,mini(step+15,route.size())):
		var target: Vector2 = route[index].at
		if here.distance_squared_to(target)>76.0*76.0:
			break
		var side := (target-current).normalized().orthogonal()*0.13
		if side.is_zero_approx():
			continue
		if not begun:
			_guide.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_paint)
			begun = true
		for point in [current-side,current+side,target+side,current-side,target+side,target-side]:
			var at: Vector3 = world.population._ground(point)
			at.y = world.population.roads.navigation_height(point,target-current,at.y)
			_guide.surface_add_vertex(at+Vector3.UP*0.17)
		current = target
	if begun:
		_guide.surface_end()


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)
