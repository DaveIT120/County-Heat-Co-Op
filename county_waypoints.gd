extends Node3D

var world: Node3D
var marker := Vector2.INF
var route: Array[Dictionary] = []
var step := 0
var autopilot := false
var _origin := Vector2.INF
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
		marker = point
		_origin = Vector2.INF
		autopilot = false
		_refresh = 0.0


func clear() -> void:
	marker = Vector2.INF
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
		_rebuild(_xz(player.vehicle.global_position))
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
	if route.is_empty() or (not autopilot and here.distance_squared_to(_origin)>27.0*27.0):
		_rebuild(here)
	if driving:
		_advance(here)
		_draw_road(here)
	else:
		autopilot = false
		_guide.clear_surfaces()


func _rebuild(from: Vector2) -> void:
	_origin = from
	route = world.population.roads.travel.route(from,marker)
	step = 0
	_advance(from)


func _advance(here: Vector2) -> void:
	while step+1<route.size() and here.distance_squared_to(route[step].at)<4.0*4.0:
		if route[step].controlled and not world.clock.cars_may_cross(route[step].east):
			break
		step += 1


func controls(car: CharacterBody3D, manual: Vector3) -> Vector3:
	if not autopilot:
		return manual
	if manual.length_squared()>0.03 or not car.engine_on or car.wrecked or route.is_empty():
		autopilot = false
		return manual
	var here := _xz(car.global_position)
	_advance(here)
	var next: Dictionary = route[step]
	if here.distance_squared_to(next.at)>42.0*42.0 and here.distance_squared_to(_origin)>27.0*27.0:
		_rebuild(here)
		if route.is_empty():
			autopilot = false
			return Vector3(0,0,1)
		next = route[step]
	var to: Vector2 = next.at-here
	var length := to.length()
	if step==route.size()-1 and length<4.2:
		if absf(car.speed)<0.45:
			autopilot = false
		return Vector3(0,0,1)
	var facing := _xz(-car.global_basis.z).normalized()
	var heading := angle_difference(facing.angle(),to.angle())
	var reverse := absf(heading)>2.12 and absf(car.speed)<3.2 and step==0
	var reverse_heading := angle_difference((-facing).angle(),to.angle())
	var steer := clampf((-reverse_heading if reverse else heading)*2.6,-1.0,1.0)
	var speed_target := 9.5 if absf(heading)<0.22 else 6.0 if absf(heading)<0.65 else 2.8
	if next.controlled and not world.clock.cars_may_cross(next.east):
		if length < 0.72:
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
			_guide.surface_add_vertex(at+Vector3.UP*0.17)
		current = target
	if begun:
		_guide.surface_end()


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)
