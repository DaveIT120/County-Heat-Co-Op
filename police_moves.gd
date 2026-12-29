extends Node3D
## Was die Polizei in Verfolgungen zusätzlich kann (county_population.gd fragt je Einheit nach, siehe controls):
##   PIT-Manöver: neben das Heck setzen und es zur Seite drücken, der Wagen dreht sich weg.
##   Nagelsperre: eine Zivilstreife parkt unauffällig am Rand, das Band liegt versteckt dahinter. Erst kurz bevor der
##   Flüchtige da ist, schießt es über die Straße. Danach rollen die beiden es ein und fahren hinterher.
##   Sperre (ab 3 Sternen): zwei Wagen quer, die Besatzung dahinter. Polizei, SWAT oder FBI, ohne Schilder.
## Der Host plant und entscheidet, die Figuren bewegt jeder Rechner selbst.

const PIT_RANGE := 15.0
const PIT_PAUSE := 8.0
const AHEAD := 135.0
const NEAREST := 100.0
const SPIKES_EVERY := 38.0
const BLOCK_EVERY := 55.0
const HALF_STRIP := 3.4
const PATIENCE := 55.0
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")

var world: Node3D
## Nummer -> {kind, at, way, peer, until, state, since, hit, node, last}
var posts := {}
var _serial := 0
var _tick := 0.0
var _next_spikes := {}
var _next_block := {}
var _fast_since := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "PoliceMoves"


func reset_session() -> void:
	for id in posts.keys():
		_clear(id)
	posts.clear()
	_next_spikes.clear()
	_next_block.clear()
	_fast_since.clear()


# ---------------------------------------------------------------- Planung (Host)

func _physics_process(delta: float) -> void:
	if not world or not world.in_game or not multiplayer.is_server():
		return
	for id: int in posts.keys():
		_judge(id,posts[id])
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var car: Node3D = world.field_site.occupied_car(peer)
		var stars: int = world.crime.wanted(peer)
		if stars<2 or not car or car.wrecked or absf(car.speed)<9.0 or car.is_in_group("player_helicopter") or car.is_in_group("two_wheeler") or car.is_in_group("player_tank") or car.is_in_group("player_fighter"):
			_fast_since.erase(peer)
			continue
		if not _fast_since.has(peer):
			_fast_since[peer] = now
		if now-float(_fast_since[peer])<7.0 or posts.values().any(func(post): return post.peer==peer):
			continue
		if stars>=3 and now>float(_next_block.get(peer,0.0)):
			if plan(peer,car,&"police" if stars==3 else &"swat" if randf()<0.5 else &"fbi"):
				_next_block[peer] = now+BLOCK_EVERY
				_next_spikes[peer] = now+SPIKES_EVERY*0.5
				continue
		if now>float(_next_spikes.get(peer,0.0)):
			_next_spikes[peer] = now+(SPIKES_EVERY if plan(peer,car,&"spikes") else 3.0)


## Voraussichtlicher Weg des Wagens: die Straße, auf der er fährt, möglichst geradeaus weiter.
func _road_ahead(car: Node3D) -> Dictionary:
	var traffic: Node3D = world.population.road_traffic
	var travel = world.population.roads.travel
	var graph: AStar2D = travel.graph
	var here := Vector2(car.global_position.x,car.global_position.z)
	var way := Vector2(-car.global_basis.z.x,-car.global_basis.z.z).normalized()*(1.0 if car.speed>=0.0 else -1.0)
	var edge: Dictionary = travel.start_edge(here)
	if edge.is_empty() or edge.at.distance_to(here)>12.0:
		return {}
	var a: int = edge.segment.a if edge.direction.dot(way)>=0.0 else edge.segment.b
	var b: int = edge.segment.b if edge.direction.dot(way)>=0.0 else edge.segment.a
	var nodes := PackedInt32Array([a,b])
	var length := here.distance_to(graph.get_point_position(b))
	while length<AHEAD+90.0 and nodes.size()<16:
		var at := graph.get_point_position(nodes[-1])
		var heading := graph.get_point_position(nodes[-2]).direction_to(at)
		var best := -1
		var score := 0.35
		for next in graph.get_point_connections(nodes[-1]):
			var straight := heading.dot(at.direction_to(graph.get_point_position(next)))
			if next not in nodes and straight>score:
				score = straight
				best = next
		if best<0:
			break
		length += at.distance_to(graph.get_point_position(best))
		nodes.append(best)
	if nodes.size()<3 or not travel.lanes.has(Vector2i(a,b)):
		return {}
	var empty: Array[float] = []
	var ride := {"seed":1,"points":PackedVector3Array(),"length":empty.duplicate(),"pace":empty.duplicate(),"turn":[],"stops":{},"joints":[],"index":0}
	for i in nodes.size()-2:
		traffic._append_leg(ride,nodes[i],nodes[i+1],nodes[i+2])
	var gone := 0.0
	var nearest := INF
	for i in ride.points.size():
		var gap := here.distance_squared_to(Vector2(ride.points[i].x,ride.points[i].z))
		if gap<nearest:
			nearest = gap
			gone = ride.length[i]
	ride.gone = gone
	return ride


func plan(peer: int, car: Node3D, kind: StringName) -> bool:
	var traffic: Node3D = world.population.road_traffic
	var ride := _road_ahead(car)
	if ride.is_empty():
		return false
	var spans: Array = world.population.roads.SPANS
	for extra: float in [0.0,14.0,-16.0,28.0,42.0]:
		var gone: float = ride.gone+AHEAD+extra
		if gone+12.0>float(ride.length[-1]) or ride.joints.any(func(joint): return gone>float(joint[0])-13.0 and gone<float(joint[1])+13.0):
			continue
		var lane: Vector3 = traffic._point_at(ride,gone)
		var way: Vector3 = (traffic._point_at(ride,gone+2.0)-traffic._point_at(ride,gone-2.0)).slide(Vector3.UP).normalized()
		var at := lane+Vector3.UP.cross(way).normalized()*2.65
		if spans.any(func(span): return span.grow(12.0).has_point(Vector2(at.x,at.z))) or absf(world.population._ground(Vector2(at.x,at.z)).y-lane.y)>0.6:
			continue
		if world.players.get_children().any(func(player): return player.global_position.distance_to(at)<NEAREST):
			continue
		traffic.clear_way(ride,-1,gone-16.0,gone+16.0)
		_serial += 1
		var post := {"kind":kind,"at":at,"way":way,"peer":peer,"until":world.clock.seconds()+PATIENCE,"state":"wait","since":0.0,"hit":false,"rolled":false}
		_place(_serial,post)
		if not multiplayer.get_peers().is_empty():
			_place.rpc(_serial,post)
		_man_post(_serial,post)
		return true
	return false


func _man_post(id: int, post: Dictionary) -> void:
	var population: Node3D = world.population
	var right: Vector3 = post.way.cross(Vector3.UP).normalized()
	var block: bool = post.kind!=&"spikes"
	var count := 2 if block else 1
	for slot in count:
		var pose: Transform3D
		if block:
			# Quer, leicht versetzt: Lücken nur ganz außen.
			var side := -1.0 if slot==0 else 1.0
			pose = Transform3D(Basis.looking_at((right*side+post.way*-0.28).normalized(),Vector3.UP),post.at+right*side*2.45+post.way*side*0.9)
		else:
			pose = Transform3D(Basis.looking_at(post.way,Vector3.UP),post.at+right*5.6+post.way*3.5)
		pose.origin.y = population._ground(Vector2(pose.origin.x,pose.origin.z)).y+0.12
		population._dispatch_sequence += 1
		var phase := {"mafia_van":false,"post":id,"slot":slot,"fbi":post.kind==&"fbi","undercover":not block}
		var role := "swat" if post.kind in [&"fbi",&"swat"] else "police"
		population.dispatch(population._dispatch_sequence,pose,post.at,role,post.peer,NodePath(),2,phase)
		if not multiplayer.get_peers().is_empty():
			population.dispatch.rpc(population._dispatch_sequence,pose,post.at,role,post.peer,NodePath(),2,phase)


func _judge(id: int, post: Dictionary) -> void:
	var now: float = world.clock.seconds()
	var car: Node3D = world.field_site.occupied_car(post.peer)
	var player: Node3D = world.players.get_node_or_null(str(post.peer))
	if post.state=="collect":
		if now-float(post.since)>9.0:
			_tell_state(id,"gone")
		return
	if post.state=="gone":
		return
	if not player or world.crime.wanted(post.peer)<=0 or now>float(post.until):
		_tell_state(id,"collect" if post.kind==&"spikes" else "gone")
		return
	var here: Vector3 = car.global_position if car else player.global_position
	var along: float = (here-post.at).dot(post.way)
	var across: float = absf((here-post.at).dot(post.way.cross(Vector3.UP)))
	var last: float = post.get("last",along)
	post.last = along
	if post.kind==&"spikes" and car and not post.hit:
		if post.rolled:
			_run_over(id,post,car)
		elif along<0.0 and across<14.0 and -along<maxf(13.0,absf(car.speed)*0.95) and absf(car.speed)>3.0:
			_roll_out(id)
			if not multiplayer.get_peers().is_empty():
				_roll_out.rpc(id)
	if along>9.0 and last<=9.0 or along>14.0 or across>60.0 or along< -190.0:
		# Vorbei, über das Band oder daneben: zusammenpacken und hinterher.
		_tell_state(id,"collect" if post.kind==&"spikes" else "gone")
	elif not car and here.distance_to(post.at)<26.0 or car and absf(car.speed)<1.5 and here.distance_to(post.at)<24.0:
		# Er hält davor an: Dann gehen sie auf ihn los.
		_tell_state(id,"gone")


## Das Band schießt hinter dem Wagen hervor über beide Spuren.
@rpc("authority","call_remote","reliable")
func _roll_out(id: int) -> void:
	if not posts.has(id):
		return
	posts[id].rolled = true
	var strip: Variant = posts[id].get("node")
	if is_instance_valid(strip):
		strip.show()
		strip.scale.x = 0.04
		create_tween().tween_property(strip,"scale:x",1.0,0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		Sounds.play_at(self,&"swish",strip.global_position,40.0,4.0,0.7)
		Sounds.play_at(self,&"heist_ratchet",strip.global_position,40.0,-2.0,1.5)


## Räder über den Nägeln: platt, auch bei allen anderen Wagen.
func _run_over(id: int, post: Dictionary, car: Node3D) -> void:
	if car.get("wheel_entities")==null:
		return
	var right: Vector3 = post.way.cross(Vector3.UP).normalized()
	for wheel in car.wheel_entities:
		var place: Vector3 = car.to_global(wheel.position)-post.at
		if absf(place.dot(post.way))<maxf(0.5,absf(car.speed)*0.03) and absf(place.dot(right))<HALF_STRIP and absf(place.y)<1.2 and wheel.health>0.0:
			wheel.set_health(0.0)
			post.burst = true
	if post.get("burst",false) and (car.global_position-post.at).dot(post.way)>2.2:
		post.hit = true
		car._publish_condition()
		_bang(car.global_position)
		if not multiplayer.get_peers().is_empty():
			_bang.rpc(car.global_position)
		world.traffic_stops._tell(post.peer,"Nagelband! Deine Reifen sind platt.")


@rpc("authority","call_remote","reliable")
func _bang(at: Vector3) -> void:
	Sounds.play_at(self,&"glass",at,45.0,0.0,0.6)
	Sounds.play_at(self,&"object_impact",at,45.0,2.0,0.8)


func _tell_state(id: int, state: String) -> void:
	_receive_state(id,state)
	if not multiplayer.get_peers().is_empty():
		_receive_state.rpc(id,state)


@rpc("authority","call_remote","reliable")
func _receive_state(id: int, state: String) -> void:
	if not posts.has(id):
		return
	posts[id].state = state
	posts[id].since = world.clock.seconds()
	if state=="gone":
		_clear(id)
		posts.erase(id)


func _clear(id: int) -> void:
	var node: Variant = posts[id].get("node")
	if is_instance_valid(node):
		node.queue_free()


# ---------------------------------------------------------------- Aufbau auf der Straße

@rpc("authority","call_remote","reliable")
func _place(id: int, post: Dictionary) -> void:
	posts[id] = post
	if post.kind!=&"spikes":
		return
	# Ursprung am rechten Rand, dort liegt das Band zusammengeschoben hinter dem Wagen.
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis.looking_at(post.way,Vector3.UP),post.at+post.way.cross(Vector3.UP).normalized()*(HALF_STRIP+0.9))
	root.global_position.y = world.population._ground(Vector2(post.at.x,post.at.z)).y+0.09
	post.node = root
	_build_strip(root)
	root.visible = post.get("rolled",false)


## Scherengitter mit Nägeln, ein Mesh.
func _build_strip(root: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color("#3a3f45")
	var spike := Color("#d7dde0")
	var cells := 14
	var wide := HALF_STRIP*2.0/cells
	for i in cells:
		var x := -HALF_STRIP*2.0-0.9+wide*(i+0.5)
		for turn: float in [0.62,-0.62]:
			_append(tool,Transform3D(Basis(Vector3.UP,turn),Vector3(x,0.02,0)),Vector3(0.05,0.025,0.72),steel)
		for z: float in [-0.24,0.0,0.24]:
			_append(tool,Transform3D(Basis(Vector3(1,0,1).normalized(),0.78),Vector3(x,0.075,z)),Vector3(0.022,0.10,0.022),spike)
	_append(tool,Transform3D(Basis.IDENTITY,Vector3(-0.62,0.05,0)),Vector3(0.42,0.09,0.30),Color("#c9a227"))
	var strip := _finish(root,tool)
	strip.name = "Band"


static func _append(tool: SurfaceTool, pose: Transform3D, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var data := box.get_mesh_arrays()
	for index: int in data[Mesh.ARRAY_INDEX]:
		tool.set_color(color)
		tool.set_normal(pose.basis*(data[Mesh.ARRAY_NORMAL][index] as Vector3))
		tool.add_vertex(pose*(data[Mesh.ARRAY_VERTEX][index] as Vector3))


static func _finish(root: Node3D, tool: SurfaceTool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.6
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 130.0
	root.add_child(node)
	return node


# ---------------------------------------------------------------- Einheiten

## Neue Einheit an einer Sperre: aussteigen und auf den Platz stellen (dispatch in county_population.gd).
func man(unit: Dictionary, post_id: int, slot: int) -> void:
	if not posts.has(post_id):
		return
	unit.post = post_id
	unit.slot = slot
	world.population._disembark(unit)
	for index in unit.crew.size():
		var officer: Node3D = unit.crew[index]
		officer.global_position = _stand(unit,posts[post_id],index)


func _stand(unit: Dictionary, post: Dictionary, index: int) -> Vector3:
	var right: Vector3 = post.way.cross(Vector3.UP).normalized()
	var at: Vector3
	if post.kind!=&"spikes":
		var side := -1.0 if int(unit.slot)==0 else 1.0
		at = post.at+post.way*(3.1+side*0.9)+right*side*(1.5+index*1.9)
	else:
		# Geduckt hinter dem Wagen; zum Einrollen kommt der erste ans Band.
		at = post.at+right*(HALF_STRIP+3.9)+post.way*(2.6+index*1.7)
	return world.population._ground(Vector2(at.x,at.z))


## true: Diese Einheit wird hier bewegt.
func controls(unit: Dictionary, now: float, delta: float) -> bool:
	if unit.has("post"):
		if posts.has(unit.post):
			_hold(unit,posts[unit.post],now,delta)
			return true
		# Fertig: einsteigen und hinterher.
		unit.erase("post")
		if world.crime.wanted(unit.peer)>0 and not unit.car.wrecked:
			unit.returning = true
		return false
	if unit.has("pit"):
		return _pit(unit,now,delta)
	return _start_pit(unit,now)


func _hold(unit: Dictionary, post: Dictionary, now: float, delta: float) -> void:
	var population: Node3D = world.population
	var suspect: CharacterBody3D = world.players.get_node_or_null(str(unit.peer))
	unit.car.siren_on = false
	unit.car.speed = 0.0
	for index in unit.crew.size():
		var officer: Node3D = unit.crew[index]
		if not is_instance_valid(officer):
			continue
		if officer.health<=0 or officer.impact_left>0.0:
			officer.armed = false
			officer.pose(delta,Vector3.ZERO,"",false)
			continue
		if world.security.pose_subdued(officer,delta):
			continue
		var goal := _stand(unit,post,index)
		var text := "Bewacht die Sperre" if post.kind!=&"spikes" else ""
		var visible_point := Vector3.INF
		if post.state=="collect" and index==0:
			# Zur Mitte laufen, Band einrollen.
			var spent := now-float(post.since)
			goal = world.population._ground(Vector2(post.at.x,post.at.z)+Vector2(post.way.cross(Vector3.UP).x,post.way.cross(Vector3.UP).z)*(HALF_STRIP+0.4))+post.way*0.5
			text = "Rollt das Nagelband ein"
			if officer.global_position.distance_to(goal)<1.3 or spent>6.0:
				var strip: Variant = post.get("node")
				if is_instance_valid(strip):
					strip.scale.x = move_toward(strip.scale.x,0.02,delta*0.7)
					if strip.scale.x<=0.03 and multiplayer.is_server():
						_tell_state(unit.post,"gone")
						return
		elif suspect and suspect.health>0 and (post.kind!=&"spikes" or post.rolled):
			visible_point = population._tracked_suspect(officer,suspect,world.field_site.occupied_car(unit.peer))
		officer.response_look = visible_point if visible_point.is_finite() else post.at-post.way*40.0+Vector3.UP
		var gentle: bool = world.crime.nonlethal(unit.peer)
		officer.armed = visible_point.is_finite() and visible_point.distance_to(officer.global_position)<(46.0 if post.kind!=&"spikes" else 26.0) and not gentle
		if officer.armed and multiplayer.is_server() and officer.can_fire_on_sight(suspect.get_instance_id(),now) and now>=officer.next_response_action:
			officer.next_response_action = now+(randf_range(0.8,1.3)+index*0.12)*population.fire_pause(officer)
			world.field_site.queue_police_shot(officer,visible_point,suspect,null,24)
		var motion := Vector3.ZERO
		if officer.global_position.distance_to(goal)>0.7:
			motion = population._follow_building_route(officer,goal,4.2,delta,now)
		officer.pose(delta,motion,text,false)


# ---------------------------------------------------------------- PIT-Manöver

func _start_pit(unit: Dictionary, now: float) -> bool:
	if not unit.get("chasing",false) or unit.arrival>=0.0 or unit.role not in ["police","swat"] or now<float(unit.get("pit_at",0.0)):
		return false
	var car: Node3D = unit.car
	var target: Node3D = world.field_site.occupied_car(unit.peer)
	if not target or target.wrecked or target.get("slip")==null or absf(target.speed)<9.0 or car.global_position.distance_squared_to(target.global_position)>PIT_RANGE*PIT_RANGE:
		return false
	var forward := -target.global_basis.z
	if (-car.global_basis.z).dot(forward)<0.80 or target.to_local(car.global_position).z<2.0 or absf(target.global_position.y-car.global_position.y)>1.5:
		return false
	# Immer nur einer auf einmal.
	if world.population._dispatches.any(func(other): return other.has("pit") and other.peer==unit.peer):
		return false
	unit.pit = {"side":-1.0 if target.to_local(car.global_position).x<0.0 else 1.0,"since":now,"push":0.0}
	car.add_collision_exception_with(target)
	return _pit(unit,now,0.0)


func _pit(unit: Dictionary, now: float, delta: float) -> bool:
	var pit: Dictionary = unit.pit
	var car: Node3D = unit.car
	var target: Node3D = world.field_site.occupied_car(unit.peer)
	var local := target.to_local(car.global_position) if target else Vector3.ZERO
	if not target or target.wrecked or car.wrecked or now-float(pit.since)>5.5 or absf(target.speed)<5.0 or local.length()>PIT_RANGE+6.0 or local.z< -2.5 or unit.crew.front().health<=0:
		_end_pit(unit,now)
		return false
	for officer in unit.crew:
		if is_instance_valid(officer) and officer.health>0:
			world.population._passenger_engagement(unit,officer,target,now)
			officer.pose_driver(delta)
	if delta<=0.0:
		return true
	# Erst neben das Hinterrad, dann hineinziehen.
	var beside := absf(local.x-pit.side*2.25)<0.45 and absf(local.z-2.3)<0.9
	if beside and pit.push==0.0:
		pit.push = now
	var pushing: bool = pit.push>0.0
	var goal := target.to_global(Vector3(pit.side*(1.25 if pushing else 2.25),0,2.0 if pushing else 2.3))
	goal += target.velocity*0.10
	var here := Vector2(car.global_position.x,car.global_position.z)
	var gap := Vector2(goal.x,goal.z)-here
	var forward := Vector2(-sin(car.rotation.y),-cos(car.rotation.y))
	var pace := clampf(absf(target.speed)+gap.dot(forward)*2.2,3.0,30.0)
	car.speed = move_toward(car.speed,pace,delta*16.0)
	var side_step := clampf(gap.dot(forward.orthogonal()),-1.0,1.0)*3.2*delta
	var heading := Vector2(-target.global_basis.z.x,-target.global_basis.z.z).normalized()+gap.normalized()*minf(0.35,gap.length()*0.10)
	car.rotation.y = lerp_angle(car.rotation.y,atan2(-heading.x,-heading.y),1.0-exp(-6.0*delta))
	var next: Vector2 = here+forward*car.speed*delta+forward.orthogonal()*side_step
	var hit: KinematicCollision3D = world.population._move_traffic_car(car,world.population._traffic_destination(car,next,true))
	if hit and hit.get_normal().y<0.66 and hit.get_collider() is StaticBody3D:
		_end_pit(unit,now)
		return false
	if pushing and absf(local.x)<1.95 and now-float(pit.push)>0.12:
		if multiplayer.is_server():
			_spin(target,pit.side)
		_end_pit(unit,now)
		car.speed *= 0.55
	elif pushing and now-float(pit.push)>1.6:
		_end_pit(unit,now)
	return true


func _end_pit(unit: Dictionary, now: float) -> void:
	var target: Node3D = world.field_site.occupied_car(unit.peer)
	if target:
		# Erst wieder zusammenstoßen lassen, wenn sie auseinander sind.
		get_tree().create_timer(0.8).timeout.connect(func():
			if is_instance_valid(unit.car) and is_instance_valid(target):
				unit.car.remove_collision_exception_with(target))
	unit.erase("pit")
	unit.pit_at = now+PIT_PAUSE+float(int(unit.serial)%4)*1.5
	unit.next_route = 0.0


## Das Heck wird weggedrückt. Gegenlenken fängt den Wagen noch, sonst dreht er sich ein.
func _spin(car: Node3D, side: float) -> void:
	car.pit_spin = side*2.9
	car._drifting = false
	car._damage(4.4,0.0)
	car._publish_condition()
	_bang(car.global_position)
	if not multiplayer.get_peers().is_empty():
		_bang.rpc(car.global_position)
