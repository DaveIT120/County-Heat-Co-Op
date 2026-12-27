extends Node3D

var world: Node3D
var marker := Vector2.INF
## Ziel eines Auftrags: gelbe Spur statt blauer.
var quest := false
const BLUE := Color("#58cfee")
const YELLOW := Color("#ffd23e")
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


func place(point: Vector2, for_quest := false) -> void:
	if point.is_finite():
		clear()
		quest = for_quest
		_paint.albedo_color = YELLOW if quest else BLUE
		marker = point
		_origin = Vector2.INF
		_refresh = 0.0


func clear() -> void:
	marker = Vector2.INF
	quest = false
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
	return _drive(car,here)


const BRAKING := 8.0
const LANE := 2.65
var _shift := 0.0
var _shift_goal := 0.0
var _passing_until := 0.0
var _hazard := INF
var _hazard_tick := 0
var _standing := 0.0
var _backing := 0.0
var _behind := 0.0


## Autopilot: so schnell, wie Kurven, Ampeln und Verkehr es zulassen. Langsame und stehende Autos werden
## überholt, wenn die Gegenspur frei ist.
func _drive(car: CharacterBody3D, here: Vector2) -> Vector3:
	var delta := get_physics_process_delta_time()
	var speed: float = absf(car.speed)
	var facing := _xz(-car.global_basis.z).normalized()
	var top: float = car.top_speed()
	# Weg voraus mit Länge je Punkt
	var trail := PackedVector2Array([here])
	var marks := PackedFloat32Array([0.0])
	var reach := clampf(speed*speed/(2.0*BRAKING)+24.0,34.0,110.0)
	var last := step
	for i in range(step,route.size()):
		var at: Vector2 = route[i].at
		var piece := trail[-1].distance_to(at)
		if piece<0.4:
			last = i
			continue
		marks.append(marks[-1]+piece)
		trail.append(at)
		last = i
		if marks[-1]>reach:
			break
	if trail.size()<2:
		return Vector3(0,0,1)
	var limit := top
	# Kurven: Radius aus dem Knick je Wegstück, gemittelt über einige Meter
	var bend_ahead := 0.0
	for i in range(1,trail.size()-1):
		var before := trail[i]-_along(trail,marks,marks[i]-6.0)
		var after := _along(trail,marks,marks[i]+6.0)-trail[i]
		if before.length()<1.0 or after.length()<1.0:
			continue
		var angle := absf(before.angle_to(after))
		if marks[i]<55.0:
			bend_ahead = maxf(bend_ahead,angle)
		if angle<0.05:
			continue
		var pace := clampf(1.12*(before.length()+after.length())*0.5/angle,3.4,top)
		limit = minf(limit,sqrt(pace*pace+2.0*BRAKING*maxf(0.0,marks[i]-5.0)))
	# Ziel und rote Ampeln
	var length := 0.0
	var signal_near := false
	for i in range(step,last+1):
		length += (here if i==step else route[i-1].at).distance_to(route[i].at)
		if route[i].controlled and length<48.0:
			signal_near = true
		if _red(route[i]) and (route[i].at-here).dot(facing)>-1.0:
			limit = minf(limit,0.0 if length<1.0 else sqrt(2.0*BRAKING*(length-0.9)))
			break
		if i==route.size()-1:
			limit = minf(limit,sqrt(2.0*5.0*maxf(0.0,length-2.0)))
	_hazard_tick -= 1
	if _hazard_tick<=0:
		_hazard_tick = 3
		_hazard = _look_out(car,here,facing,trail,marks,limit,bend_ahead<0.30 and not signal_near)
	limit = minf(limit,_hazard)
	_shift = move_toward(_shift,_shift_goal,delta*clampf(speed*0.45,0.8,4.5))
	# Zielpunkt voraus, in Kurven näher
	var aim_at := clampf(speed*0.42,3.8,11.0)
	var aim := _along(trail,marks,aim_at)
	var way := (_along(trail,marks,aim_at+2.0)-_along(trail,marks,aim_at-2.0)).normalized()
	aim += Vector2(-way.y,way.x)*_shift
	var to := aim-here
	var heading := angle_difference(facing.angle(),to.angle())
	if absf(heading)>0.5:
		limit = minf(limit,lerpf(7.0,3.0,clampf((absf(heading)-0.5)/1.2,0.0,1.0)))
	# Feststecken oder falsch herum: zurücksetzen
	_standing = _standing+delta if speed<0.5 and limit>1.0 else 0.0
	if _standing>1.4 or absf(heading)>2.2 and speed<3.0:
		_backing = 1.3
		_standing = 0.0
	if _backing>0.0:
		_backing -= delta
		var rear := car.global_position+Vector3.UP*0.7
		var clear := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(rear,rear+car.global_basis.z*4.2,1|16,[car.get_rid()])).is_empty()
		if clear:
			return Vector3(clampf(-heading*2.0,-1.0,1.0),-0.6,0)
		_backing = 0.0
	var steer := clampf(heading*2.8,-1.0,1.0)
	# Menschen und Hindernisse auf dem Weg
	var eye := car.global_position+Vector3.UP*0.72
	var probe := _along(trail,marks,minf(reach,3.4+speed*speed/28.0))+Vector2(-way.y,way.x)*_shift
	var end := Vector3(probe.x,eye.y,probe.y)
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,end,16,[car.get_rid()])).is_empty():
		return Vector3(steer,0,1)
	if speed>limit+1.2 or limit<0.4:
		return Vector3(steer,0,1)
	return Vector3(steer,clampf(limit/top,0.0,1.0),0)


static func _along(trail: PackedVector2Array, marks: PackedFloat32Array, at: float) -> Vector2:
	if at<=0.0:
		return trail[0]
	for i in trail.size()-1:
		if marks[i+1]>=at:
			return trail[i].lerp(trail[i+1],(at-marks[i])/maxf(0.01,marks[i+1]-marks[i]))
	return trail[-1]


## Tempo, mit dem man niemandem ins Auto fährt. Entscheidet auch übers Überholen.
func _look_out(car: CharacterBody3D, here: Vector2, facing: Vector2, trail: PackedVector2Array, marks: PackedFloat32Array, wish: float, may_pass: bool) -> float:
	var speed: float = absf(car.speed)
	var result := INF
	var lead_gap := INF
	var lead_speed := 0.0
	var against := INF
	var beside := false
	var traffic: Node3D = world.population.road_traffic
	for other: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		if other==car or not other.visible or absf(other.global_position.y-car.global_position.y)>2.4:
			continue
		var at := _xz(other.global_position)
		var offset := at-here
		if offset.length_squared()>105.0*105.0:
			continue
		var nose := _xz(-other.global_basis.z).normalized()
		var motion: Vector2 = nose*float(other.speed)
		# Wo liegt er, gemessen am eigenen Weg?
		var spot := INF
		var mark := 0.0
		var side := 0.0
		var course := facing
		for i in trail.size()-1:
			var near := Geometry2D.get_closest_point_to_segment(at,trail[i],trail[i+1])
			var gap := near.distance_to(at)
			if gap<spot:
				spot = gap
				mark = marks[i]+trail[i].distance_to(near)
				course = trail[i].direction_to(trail[i+1])
				side = Vector2(-course.y,course.x).dot(at-near)
		var ahead := offset.dot(facing)
		var pace := motion.dot(course)
		if side< -2.0 and side> -8.0 and mark>0.5 and pace<1.0:
			against = minf(against,mark)
		if ahead>-9.0 and ahead<7.0 and offset.dot(Vector2(-facing.y,facing.x))>0.9 and offset.dot(Vector2(-facing.y,facing.x))<4.5 and _shift<-1.0:
			beside = true
		if spot<2.1 and mark>1.0 and mark<lead_gap:
			lead_gap = mark
			lead_speed = pace
		if absf(side-_shift)<2.35 and spot<6.0 and ahead>0.0 and mark>1.0:
			# Vor mir in meiner jetzigen Spur
			var room := mark-6.4
			var closing := maxf(0.0,-pace)
			result = minf(result,sqrt(2.0*BRAKING*maxf(0.0,room-closing*1.4)+pow(maxf(0.0,pace),2.0)) if room>0.0 else maxf(0.0,pace*0.7))
			continue
		# Kreuzt er meinen Weg?
		var ride: Dictionary = traffic._ride_of(other)
		if motion.length()<1.0 or offset.length()>62.0:
			continue
		for k in range(1,13):
			var time := k*0.3
			var there: Vector2 = _xz(traffic._point_at(ride,ride.gone+ride.speed*time)) if not ride.is_empty() else at+motion*time
			var mine := minf(marks[-1],minf(speed*time+2.0*time*time,wish*time))
			var me := _along(trail,marks,mine)
			if me.distance_to(there)<3.1:
				var stop := mine-6.5
				if stop>0.5:
					result = minf(result,sqrt(2.0*BRAKING*stop))
				elif speed<5.0:
					result = minf(result,0.0)
				break
	# Busse und Bahnen, auch hinter der nächsten Biegung
	var checked := 0.0
	while checked<marks[-1]-1.0 and checked<speed*speed/(2.0*BRAKING)+22.0:
		var from := _along(trail,marks,checked)
		var toward := _along(trail,marks,checked+9.0)
		if from.distance_to(toward)<1.0:
			break
		if world.transit.vehicle_ahead(Vector3(from.x,car.global_position.y,from.y),from.direction_to(toward),9.0):
			result = minf(result,sqrt(2.0*BRAKING*maxf(0.0,checked-3.0)))
			break
		checked += 8.0
	# Menschen: wer auf der Fahrbahn steht oder gleich darauf läuft
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor")+world.players.get_children():
		if not actor.visible or absf(actor.global_position.y-car.global_position.y)>2.2 or actor.get("health")!=null and int(actor.health)<=0 or is_instance_valid(actor.get("seated_car")) or actor.get("car_pose")!=null and float(actor.car_pose)>0.03:
			continue
		var at := _xz(actor.global_position)
		var offset := at-here
		if offset.length_squared()>42.0*42.0 or offset.dot(facing)<0.5:
			continue
		var nose := _xz(-actor.global_basis.z)
		for i in trail.size()-1:
			var near := Geometry2D.get_closest_point_to_segment(at,trail[i],trail[i+1])
			var gap := near.distance_to(at)
			if gap>5.0:
				continue
			var mark := marks[i]+trail[i].distance_to(near)
			if gap<2.3 or gap<4.6 and nose.dot(at.direction_to(near))>0.6 and world.population._street_at(at):
				result = minf(result,sqrt(2.0*BRAKING*maxf(0.0,mark-5.0)))
				break
	# Überholen
	var now: float = world.clock.seconds()
	var slow: bool = lead_gap<14.0+speed*1.3 and lead_speed<wish*0.72 and lead_speed>-0.5
	var needed := 26.0+maxf(speed,8.0)*2.6
	if _shift_goal<0.0:
		if beside or lead_gap<9.0 and slow:
			_passing_until = now+0.4
		if now>_passing_until or against<speed*1.6+10.0 and not beside:
			_shift_goal = 0.0
	elif slow and may_pass and against>needed and lead_gap>5.0:
		_shift_goal = -LANE*1.5
		_passing_until = now+2.5
	# Zu dicht hinter einem stehenden Wagen: erst ein Stück zurück, dann vorbei
	_behind = _behind+0.05 if lead_gap<8.5 and lead_speed<0.4 and may_pass and against>needed and speed<0.5 else 0.0
	if _behind>1.5:
		_behind = 0.0
		_backing = 1.1
		_shift_goal = -LANE*1.5
		_passing_until = now+4.5
	return result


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
