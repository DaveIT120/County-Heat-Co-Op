extends StaticBody3D

const Props := preload("res://prop_mesh.gd")
const Soldier := preload("res://city_resident.gd")
const Fighter := preload("res://field_fighter.gd")
const Helicopter := preload("res://field_helicopter.gd")
const Tank := preload("res://field_tank.gd")
const Vision := preload("res://county_vision.gd")
const Sedan := preload("res://citizen_car.gd")
const GATE := Vector2(448,640)

var military_vehicles: Array[Sedan] = []
const SITE := Rect2(800,-2048,928,640)
const FLOOR := 18.0
const TOWER_DECK := 27.0
const TOWER_POSTS := [
	Vector3(30, 0, 30), Vector3(893, 0, 30),
	Vector3(30, 0, 605), Vector3(893, 0, 605),
	Vector3(435, 0, 543), Vector3(645, 0, 337)
]
const RUNWAYS := [156.0,356.0,556.0]
const CUT_PREFIX := "military_fence_"

var world: Node3D
var jets: Array[Fighter] = []
var gunships: Array[Helicopter] = []
var armor: Array[Tank] = []
var guards: Array[Soldier] = []
var launchers: Array[Vector3] = []
var opened := {}
var _panels := {}
var _alerts := {}
var _missiles: Array[Dictionary] = []
var _launch_time := {}
var _scan := 0.0
var _guard_tick := 0
var _taxi_paths := []


func setup(host: Node3D) -> void:
	world = host
	position = Vector3(SITE.position.x,FLOOR,SITE.position.y)
	_build_airfield()
	_build_fence()
	Props.compact_boxes(self)
	_build_units()


func _build_airfield() -> void:
	var road := Props.material("#44494a")
	var marking := Props.material("#ece3be")
	var yard := Props.material("#747a74")
	var facilities := Props.material("#555e56")
	_pave_compound()
	_build_support_facilities()
	for x in RUNWAYS:
		Props.box(self,Vector3(45,0.12,503),Vector3(x,0.07,315),road)
		Props.solid_box(self,Vector3(45,0.12,503),Vector3(x,0.07,315))
		for z in range(84,555,23):
			Props.box(self,Vector3(0.65,0.017,11.0),Vector3(x,0.139,z),marking)
		for z in [80,552]:
			for i in range(-4,5):
				Props.box(self,Vector3(1.0,0.016,6.6),Vector3(x+i*3.9,0.14,z),marking)
		_label("%02d" % int(x/20.0),Vector3(x,0.16,100)).rotation.x = -PI/2.0
	for z in [63,312,564]:
		Props.box(self,Vector3(800,0.10,23),Vector3(460,0.059,z),road)
		Props.solid_box(self,Vector3(800,0.10,23),Vector3(460,0.059,z))
		for x in range(70,854,13):
			Props.box(self,Vector3(6,0.014,0.19),Vector3(x,0.12,z),marking)
	_solid_box(Vector3(GATE.x,0.065,602),Vector3(32,0.11,79),road)
	for i in 4:
		var z := 143.0+i*104.0
		_hangar(Vector3(754,0,z),Vector2(105,74),facilities,yard)
		_label("HANGAR %02d" % (i+1),Vector3(699,13.3,z)).rotation.y = -PI/2.0
	for i in 6:
		var x := 74.0+i*108.0
		var at := Vector3(x,0,599)
		_solid_box(at+Vector3.UP*3.2,Vector3(57,6.4,28),facilities)
		Props.box(self,Vector3(59,0.27,29),at+Vector3.UP*6.53,yard)
		for panel in range(-2,3):
			Props.box(self,Vector3(4.6,1.37,0.06),at+Vector3(panel*8.6,3.8,14.04),road)
	_label("COUNTY AIR BASE",Vector3(448,5.7,633))
	for at in TOWER_POSTS:
		_tower(at,facilities,yard)
	for at in [Vector3(90,0,124),Vector3(642,0,273),Vector3(873,0,447),Vector3(631,0,574)]:
		_launcher(at,facilities,road)


func _pave_compound() -> void:
	var concrete := Props.material("#777b78")
	var joint := Props.material("#676c69")
	_solid_box(Vector3(SITE.size.x*0.5,-0.025,SITE.size.y*0.5),Vector3(SITE.size.x,0.10,SITE.size.y),concrete)
	for x in range(32,int(SITE.size.x),32):
		Props.box(self,Vector3(0.10,0.009,SITE.size.y),Vector3(x,0.029,SITE.size.y*0.5),joint)
	for z in range(32,int(SITE.size.y),32):
		Props.box(self,Vector3(SITE.size.x,0.009,0.10),Vector3(SITE.size.x*0.5,0.029,z),joint)


func _build_support_facilities() -> void:
	_facility("KOMMANDOZENTRALE",Vector3(269,0,208),Vector2(94,59),11.5,"#5a6660")
	_facility("SANITÄTSSTATION",Vector3(73,0,229),Vector2(65,49),7.8,"#a4a89d")
	_facility("VERSORGUNG",Vector3(462,0,433),Vector2(89,52),8.8,"#6e7465")
	_facility("FAHRZEUGWERKSTATT",Vector3(653,0,513),Vector2(74,49),9.2,"#5d6668")
	_facility("FUNKKONTROLLE",Vector3(862,0,546),Vector2(62,42),10.0,"#727d77")
	var pole := Props.material("#7d8988",0.30)
	Props.cylinder(self,0.29,17.0,Vector3(875,8.5,576),pole)
	var dish := Props.ellipsoid(self,Vector3(4.0,0.44,4.0),Vector3(875,17.0,576),pole)
	dish.rotation.z = 0.62
	var paint := Props.material("#dbcda6")
	for z in [389.0,429.0]:
		for i in range(-1,5):
			Props.box(self,Vector3(0.11,0.012,10.7),Vector3(213+i*13.0,0.044,z),paint)


func _facility(title: String, at: Vector3, size: Vector2, height: float, color: String) -> void:
	var wall := Props.material(color)
	var roof := Props.material("#424d4d")
	var glass := Props.material("#41545a")
	var front := size.y*0.5
	for side in [-1,1]:
		_solid_box(at+Vector3(side*size.x*0.5,height*0.5,0),Vector3(0.62,height,size.y),wall)
	_solid_box(at+Vector3(0,height*0.5,-front),Vector3(size.x,height,0.62),wall)
	var opening := 14.0
	for side in [-1,1]:
		var width := (size.x-opening)*0.5
		_solid_box(at+Vector3(side*(width+opening)*0.5,height*0.5,front),Vector3(width,height,0.72),wall)
		for index in 3:
			Props.box(self,Vector3(3.9,1.08,0.06),at+Vector3(side*(opening*0.5+3.0+index*6.5),height*0.64,front+0.38),glass)
	_solid_box(at+Vector3(0,(height+4.0)*0.5,front),Vector3(opening,height-4.0,0.72),wall)
	_solid_box(at+Vector3.UP*(height+0.22),Vector3(size.x+1.6,0.56,size.y+1.5),roof)
	_label(title,at+Vector3(0,height-0.8,front+0.44))
	for side in [-1,1]:
		_solid_box(at+Vector3(side*size.x*0.28,1.0,-size.y*0.24),Vector3(size.x*0.18,2.0,3.8),roof)


func _hangar(at: Vector3, size: Vector2, wall: Material, trim: Material) -> void:
	var floor := Vector3(size.x,0.12,size.y)
	_solid_box(at+Vector3.UP*0.06,floor,trim)
	_solid_box(at+Vector3(size.x*0.5,7.0,0),Vector3(1.25,14.0,size.y),wall)
	for side in [-1,1]:
		_solid_box(at+Vector3(0,7.0,side*size.y*0.5),Vector3(size.x,14.0,0.95),wall)
	_solid_box(at+Vector3.UP*14.35,Vector3(size.x+2.0,0.72,size.y+2.0),trim)
	_solid_box(at+Vector3(-size.x*0.5,12.6,0),Vector3(1.25,3.1,size.y),wall)
	for index in range(-2,3):
		Props.box(self,Vector3(0.18,13.0,0.28),at+Vector3(-size.x*0.5-0.8,6.5,index*size.y*0.21),trim)


func _tower(at: Vector3, wall: Material, trim: Material) -> void:
	for x in [-5.7, 5.7]:
		for z in [-5.7, 5.7]:
			_solid_box(at + Vector3(x, 13.5, z), Vector3(1.25, 27.0, 1.25), trim)
			_solid_box(at + Vector3(x, 0.3, z), Vector3(2.4, 0.6, 2.4), wall)
			Props.box(self, Vector3(0.42, 4.7, 0.42), at + Vector3(x, 29.5, z), trim)
	_solid_box(at + Vector3.UP * (TOWER_DECK - 0.35), Vector3(16.0, 0.7, 16.0), wall)
	_solid_box(at + Vector3.UP * 32.0, Vector3(16.8, 0.65, 16.8), trim)
	for side in [-1, 1]:
		Props.box(self, Vector3(15.8, 1.2, 0.34), at + Vector3(0, TOWER_DECK + 0.6, side * 7.7), wall)
		Props.box(self, Vector3(0.34, 1.2, 15.8), at + Vector3(side * 7.7, TOWER_DECK + 0.6, 0), wall)


func _launcher(at: Vector3, wall: Material, dark: Material) -> void:
	_solid_box(at+Vector3.UP*0.36,Vector3(7,0.72,6),wall)
	var rack := Props.pivot(self,at+Vector3.UP*1.65)
	rack.rotation.x = PI/4.0
	Props.box(rack,Vector3(4,0.28,3.25),Vector3.ZERO,wall)
	for x in [-1.4,-0.46,0.46,1.4]:
		var tube := Props.cylinder(rack,0.28,4.0,Vector3(x,0.28,0),dark)
		tube.rotation.x = PI/2.0
	launchers.append(to_global(at+Vector3.UP*2.7))


func _build_fence() -> void:
	var steel := Props.material("#717b74")
	var wire := Props.material("#839087")
	for side in 4:
		var along := Vector3.RIGHT if side<2 else Vector3.BACK
		var start := Vector3(0,0,0 if side==0 else SITE.size.y) if side<2 else Vector3(0 if side==2 else SITE.size.x,0,0)
		var length := SITE.size.x if side<2 else SITE.size.y
		var count := ceili(length/16.0)
		var step := length/count
		for index in count:
			var at := start+along*((index+0.5)*step)
			var gate := side==1 and absf(at.x-GATE.x)<21.0
			if gate:
				continue
			var cut := index%12==5
			var segment: Node3D = self
			var offset := at
			if cut:
				segment = StaticBody3D.new()
				add_child(segment)
				segment.position = at
				offset = Vector3.ZERO
			for y in [0.26,1.12,2.06,3.0,3.86,4.30]:
				Props.box(segment,Vector3(step+0.04,0.048,0.048) if side<2 else Vector3(0.048,0.048,step+0.04),offset+Vector3.UP*y,wire)
			for i in [-2,-1,0,1,2]:
				Props.box(segment,Vector3(0.052,4.32,0.052),offset+Vector3.UP*2.16+along*(i*step/5.0),steel)
			var wall := Vector3(step,4.3,0.16) if side<2 else Vector3(0.16,4.3,step)
			Props.solid_box(segment if cut else self,wall,offset+Vector3.UP*2.15)
			if cut:
				var id := StringName(CUT_PREFIX+str(side)+"_"+str(index))
				_panels[id] = segment
				Props.area(segment,Vector3(1.3,1.35,1.3),Vector3.UP*1.17,id)
				Props.box(segment,Vector3(0.38,0.34,0.38),Vector3.UP*1.55,Props.material("#d5a656"))


func _label(text: String, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 56
	label.pixel_size = 0.045
	label.visibility_range_end = 210.0
	add_child(label)
	return label


func _solid_box(at: Vector3, dimensions: Vector3, material: Material) -> void:
	Props.box(self,dimensions,at,material)
	Props.solid_box(self,dimensions,at)


func _build_units() -> void:
	for x in [46,118,225,323,430,538,647,844]:
		for z in [115,365,589]:
			_add_guard(Vector3(x,0.15,z),false)
	for at in TOWER_POSTS:
		_add_guard(at + Vector3.UP * (TOWER_DECK + 0.03), true)
	for index in 7:
		var jet := Fighter.new()
		jet.name = "AirbaseFighter%d" % index
		var x: float = RUNWAYS[index%3]
		jet.position = Vector3(x,0.18,105.0) if index<3 else Vector3(745,0.19,143.0+(index-3)*104.0)
		jet.rotation.y = 0.0 if index<3 else PI/2.0
		add_child(jet)
		jets.append(jet)
		_taxi_paths.append([Vector2(x-8,90),Vector2(x-8,545),Vector2(x+8,545),Vector2(x+8,90)])
		jet.taxiing = index<3
	for index in 2:
		var craft := Helicopter.new()
		craft.name = "AirbaseGunship%d" % index
		craft.role = "military"
		craft.position = Vector3(300.0+index*16.0,0.16,409.0)
		add_child(craft)
		gunships.append(craft)
	for index in 2:
		var tank := Tank.new()
		tank.name = "AirbaseTank%d" % index
		tank.position = Vector3(282.0,0.16,392.0+index*26.0)
		add_child(tank)
		armor.append(tank)
	_build_motor_pool()


func _build_motor_pool() -> void:
	for row in 2:
		for column in 5:
			var serial := Sedan.ARMY_TRUCK_SEED if (column+row)%3==0 else Sedan.ARMY_JEEP_SEED
			var car := Sedan.new()
			car.name = "AirbaseMotorPool_%02d" % military_vehicles.size()
			car.civilian_style = Sedan.civilian_variant(serial)
			car.position = Vector3(213+column*13.0,0.14,389+row*40.0)
			car.rotation.y = PI if row==0 else 0.0
			add_child(car)
			car.build(serial)
			military_vehicles.append(car)


func _add_guard(at: Vector3, tower: bool) -> void:
	var soldier := Soldier.new()
	soldier.name = "AirbaseGuard%d" % guards.size()
	world.population.add_child(soldier)
	soldier.build({"owner":"County Army","description":"Soldat","seed":810+guards.size(),"uniform":"military"},true)
	soldier.duty_weapon = &"light_carbine"
	soldier.global_position = to_global(at)
	soldier.rotation.y = PI
	if tower:
		var toward := Vector2(at.x,at.z).direction_to(SITE.size*0.5)
		soldier.rotation.y = atan2(-toward.x,-toward.y)
	soldier.set_meta("airbase_post",soldier.global_transform)
	soldier.set_meta("airbase_tower",tower)
	guards.append(soldier)


func reset_session() -> void:
	_alerts.clear()
	_launch_time.clear()
	_scan = 0.0
	for id in opened.keys():
		_set_cut(id,false)
	for index in jets.size():
		jets[index].reset_session()
		jets[index].taxiing = index<3
	for craft in gunships:
		craft.reset_session()
	for tank in armor:
		tank.reset_session()
	for car in military_vehicles:
		car.reset_session()
		car.traffic_mode = true
	for soldier in guards:
		soldier.health = 100
		soldier.show()
		soldier.collision_layer = Soldier.ACTOR_LAYER
		soldier.global_transform = soldier.get_meta("airbase_post")
		soldier.navigation.clear()
		soldier.armed = false
	for missile in _missiles:
		missile.mesh.queue_free()
	_missiles.clear()


func sync_peer(peer: int) -> void:
	for id in opened:
		_set_cut.rpc_id(peer,id,true)
	for jet in jets:
		jet.sync_peer(peer)
	for craft in gunships:
		craft.sync_peer(peer)
	for tank in armor:
		tank.sync_peer(peer)
	for car in military_vehicles:
		car.sync_peer(peer)


func request_cut(id: StringName) -> void:
	if multiplayer.is_server():
		_cut(multiplayer.get_unique_id(),id)
	else:
		_request_cut.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _request_cut(id: StringName) -> void:
	if multiplayer.is_server():
		_cut(multiplayer.get_remote_sender_id(),id)


func _cut(peer: int, id: StringName) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var panel: Node3D = _panels.get(id)
	if not panel or opened.has(id) or not player or player.health<=0 or player.car_pose>0.03 or player.global_position.distance_to(panel.global_position+Vector3.UP)>3.15:
		return
	if peer==multiplayer.get_unique_id():
		_ask_for_cutter(id)
	else:
		_ask_for_cutter.rpc_id(peer,id)


@rpc("authority","call_remote","reliable")
func _ask_for_cutter(id: StringName) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player and player.gear.inventory.count(&"boltcutter")>0:
		if multiplayer.is_server():
			_finish_cut(multiplayer.get_unique_id(),id)
		else:
			_request_finish_cut.rpc_id(1,id)
	elif player:
		player.gear.notice("Du brauchst einen Bolzenschneider.")


@rpc("any_peer","call_remote","reliable")
func _request_finish_cut(id: StringName) -> void:
	if multiplayer.is_server():
		_finish_cut(multiplayer.get_remote_sender_id(),id)


func _finish_cut(peer: int, id: StringName) -> void:
	var panel: Node3D = _panels.get(id)
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not panel or opened.has(id) or not player or player.health<=0 or player.car_pose>0.03 or player.global_position.distance_to(panel.global_position+Vector3.UP)>3.15:
		return
	_set_cut(id,true)
	if not multiplayer.get_peers().is_empty():
		_set_cut.rpc(id,true)


@rpc("authority","call_remote","reliable")
func _set_cut(id: StringName, cut: bool) -> void:
	var panel: Node3D = _panels.get(id)
	if not panel:
		return
	panel.visible = not cut
	panel.set_deferred("process_mode",Node.PROCESS_MODE_DISABLED if cut else Node.PROCESS_MODE_INHERIT)
	if cut:
		opened[id] = true
	else:
		opened.erase(id)


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	# Simulationsweite: ohne Alarm und ohne Spieler in der Nähe rechnet der Stützpunkt seltener.
	if _alerts.is_empty():
		delta = preload("res://sim_lod.gd").step(self, delta, 260.0, 520.0)
		if delta <= 0.0:
			return
	_update_missiles(delta)
	_guard_tick += 1
	if not multiplayer.is_server():
		_pose_idle_guards(delta)
		return
	_scan -= delta
	if _scan<=0.0:
		_scan = 0.12
		_scan_airspace()
		_scan_trespass()
		if not _alerts.is_empty() and not multiplayer.get_peers().is_empty():
			var state := PackedVector4Array()
			for soldier in guards:
				var at := soldier.global_position
				state.append(Vector4(at.x,at.y,at.z,soldier.rotation.y))
			_receive_guard_poses.rpc(state)
	for index in 3:
		_taxi(jets[index],_taxi_paths[index],delta)
	if not _alerts.is_empty():
		for index in guards.size():
			if index%3==_guard_tick%3:
				_update_guard(guards[index],delta*3.0)


	else:
		_pose_idle_guards(delta)


func _pose_idle_guards(delta: float) -> void:
	var local := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	for index in guards.size():
		var soldier := guards[index]
		if index%3==_guard_tick%3 and local and soldier.health>0 and local.global_position.distance_squared_to(soldier.global_position)<105.0*105.0:
			soldier.pose(delta*3.0,Vector3.ZERO,"Wachposten",false)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_guard_poses(poses: PackedVector4Array) -> void:
	for index in mini(poses.size(),guards.size()):
		var pose := poses[index]
		var soldier := guards[index]
		soldier.global_position = Vector3(pose.x,pose.y,pose.z)
		soldier.rotation.y = pose.w


func _alarm(peer: int, at: Vector3) -> void:
	if peer<=0:
		return
	_alerts[peer] = world.clock.seconds()+40.0
	world.crime._confirm(peer,at,5)


func _scan_trespass() -> void:
	var space := get_world_3d().direct_space_state
	for player in world.players.get_children():
		var at: Vector3 = player.global_position
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or not SITE.has_point(Vector2(at.x,at.z)):
			_alerts.erase(peer)
			continue
		if _alerts.has(peer):
			continue
		for soldier in guards:
			if soldier.health<=0:
				continue
			var eyes := soldier.global_position+Vector3.UP*1.39
			var exclude: Array[RID] = [soldier.get_rid(),player.get_rid()]
			var seen := false
			if soldier.get_meta("airbase_tower",false):
				var flat := (at-eyes).slide(Vector3.UP)
				if flat.length_squared()<90.0*90.0 and flat.normalized().dot(-soldier.global_basis.z)>0.42:
					seen = space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes,at,1,exclude)).is_empty()
			else:
				seen = Vision.sees(eyes,-soldier.global_basis.z,at,62.0,space,exclude)
			if seen:
				_alarm(peer,at)
				break


func _update_guard(soldier: Soldier, delta: float) -> void:
	if soldier.health<=0:
		return
	var suspect: CharacterBody3D
	var nearest := INF
	for peer in _alerts:
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if not player or player.health<=0:
			continue
		var distance := soldier.global_position.distance_squared_to(player.global_position)
		if distance<nearest:
			nearest = distance
			suspect = player
	if not suspect:
		return
	var target: Vector3 = world.population._suspect_sight(soldier,suspect)
	soldier.armed = target.is_finite() and nearest<55.0*55.0
	soldier.response_look = target
	var now: float = world.clock.seconds()
	if soldier.armed and now>=soldier.next_response_action:
		soldier.next_response_action = now+randf_range(0.8,1.55)
		world.field_site.queue_police_shot(soldier,target,suspect)
	var motion := Vector3.ZERO
	if not soldier.get_meta("airbase_tower") and (not soldier.armed or nearest>20.0*20.0):
		motion = world.population._follow_building_route(soldier,suspect.global_position-Vector3.UP*0.8,4.7,delta,now)
	soldier.pose(delta,motion,"Alarm",false)


func _taxi(jet: Fighter, path: Array, delta: float) -> void:
	if not jet.taxiing or jet.driver_id>0 or jet.wrecked:
		return
	var index: int = jet.get_meta("taxi_leg",0)
	var goal: Vector2 = path[index]
	var at := Vector2(jet.position.x,jet.position.z)
	if at.distance_to(goal)<1.0:
		index = (index+1)%path.size()
		jet.set_meta("taxi_leg",index)
		goal = path[index]
	var direction := at.direction_to(goal)
	jet.rotation.y = lerp_angle(jet.rotation.y,atan2(-direction.x,-direction.y),minf(delta*2.3,1.0))
	jet.speed = 2.45
	var next := at.move_toward(goal,jet.speed*delta)
	jet.move_and_collide(Vector3(next.x-at.x,0,next.y-at.y))


func _scan_airspace() -> void:
	var now: float = world.clock.seconds()
	for group in ["player_helicopter","player_aircraft"]:
		for aircraft in get_tree().get_nodes_in_group(group):
			var at: Vector3 = aircraft.global_position
			if aircraft.wrecked or at.y<FLOOR+4.0 or not SITE.has_point(Vector2(at.x,at.z)):
				continue
			if now<float(_launch_time.get(aircraft.get_instance_id(),-1.0)):
				continue
			_launch_time[aircraft.get_instance_id()] = now+5.0
			_alarm(aircraft.driver_id,at)
			var nearest := launchers.front() as Vector3
			for launch in launchers:
				if launch.distance_squared_to(at)<nearest.distance_squared_to(at):
					nearest = launch
			var path := get_path_to(aircraft)
			_launch(path,nearest)
			if not multiplayer.get_peers().is_empty():
				_launch.rpc(path,nearest)


@rpc("authority","call_remote","reliable")
func _launch(path: NodePath, at: Vector3) -> void:
	var mesh := Props.box(self,Vector3(0.30,0.30,1.65),Vector3.ZERO,Props.material("#efe3b0"))
	mesh.global_position = at
	_missiles.append({"mesh":mesh,"target":path,"age":0.0})


func _update_missiles(delta: float) -> void:
	for data in _missiles.duplicate():
		data.age += delta
		var target := get_node_or_null(data.target) as Node3D
		var mesh: Node3D = data.mesh
		if not is_instance_valid(target) or target.wrecked or data.age>9.0:
			mesh.queue_free()
			_missiles.erase(data)
			continue
		var at := mesh.global_position
		var aim := target.global_position+Vector3.UP*0.7
		if at.distance_to(aim)<4.0:
			if multiplayer.is_server():
				target._damage(52.0,1.0)
			mesh.queue_free()
			_missiles.erase(data)
			continue
		mesh.look_at(aim)
		mesh.global_position = at.move_toward(aim,112.0*delta)
