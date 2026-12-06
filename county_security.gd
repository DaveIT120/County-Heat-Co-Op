extends Node3D

const Citizen := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Property := preload("res://property_profile.gd")
const MAX_NEAR_STAFF := 12
const LOCK_PERIOD := 2.0
var world: Node3D
var _nearby := {}
var _staff := {}
var _installed := {}
var _alarms := {}
var _locks := {}
var _opened := {}
var _next_scan := 0.0


func _ready() -> void:
	add_to_group("county_security")


func owner_of(fixture: Node3D) -> Node3D:
	var node := fixture
	while node:
		if node.is_in_group("county_property"):
			return node
		node = node.get_parent()
	return null


func is_locked(fixture: Node3D) -> bool:
	var property := owner_of(fixture)
	if not world.crime.viable(property) or fixture.opened or _opened.has(_lock_key(fixture,property)):
		return false
	var difficulty: float = property.profile.difficulty
	match fixture.kind:
		"safe": return true
		"closet": return difficulty >= 4.5
		"door":
			return fixture in [property.front_door,property.rear_door] and property.get_meta("kind","") in Property.HOMES and difficulty>=2.6
	return false


func _lock_key(fixture: Node3D, site: Node3D) -> StringName:
	return StringName("%s@%d" % [fixture.action,site.room_generation()])


func _physics_process(delta: float) -> void:
	if not world:
		return
	_next_scan -= delta
	if _next_scan<=0.0:
		_next_scan = 0.24
		_stream_sites()
		_check_alarms()
	_update_staff(delta)


func _stream_sites() -> void:
	var wanted := {}
	for player in world.players.get_children():
		var site: Node3D = world.city.nearest_building(player.global_position,12.0)
		if world.crime.viable(site):
			var floor_index: int = site.floor_for(player.global_position)
			if not wanted.has(site):
				wanted[site] = {}
			wanted[site][floor_index] = true
	_nearby = wanted
	var people := {}
	for site in _nearby:
		if world.crime.remaining(site)>0.0:
			_remove_security(site)
			continue
		site.ensure_ground_room()
		if site._refit_pending:
			var visitors := PackedVector3Array()
			for player in world.players.get_children():
				visitors.append(player.global_position)
			site.renew_layout(world.clock.layout_epoch(),visitors)
		_install_floor(site,0)
		for floor_index in _nearby[site]:
			if floor_index>0:
				_install_floor(site,floor_index)
			for slot in staff_count(site,floor_index):
				var id := "Staff_%s_%02d_%02d_%d" % [site.name,floor_index,slot,site.room_generation()]
				if people.size()<MAX_NEAR_STAFF and world.population._actor_states.get(NodePath(id),{}).get("health",100)>0:
					people[id] = [site,floor_index,slot]
	for site in _installed.keys():
		if not _nearby.has(site):
			_remove_security(site)
		else:
			for floor_index in _installed[site].keys():
				if floor_index>0 and not _nearby[site].has(floor_index):
					_installed[site][floor_index].root.queue_free()
					_installed[site].erase(floor_index)
	for id in _staff.keys():
		var actor: Citizen = _staff[id]
		if not people.has(id) and actor.call_progress<0.0:
			actor.queue_free()
			_staff.erase(id)
	for id in people:
		if not _staff.has(id):
			_spawn_staff(id,people[id])


func staff_count(site: Node3D, _floor: int) -> int:
	var quiet: bool = site.get_meta("kind","") in Property.HOMES
	return 1+floori(float(site.profile.difficulty)/(4.0 if quiet else 2.4))


func _staff_spot(site: Node3D, floor_index: int, seed: int, time: int) -> Vector3:
	if floor_index>0:
		var spans: Array[Vector2] = site._room_spans(floor_index)
		var span := spans[posmod(seed+time,spans.size())]
		var hall_side := 1.42 if posmod(seed+time,3)==0 else -1.32
		return site.to_global(Vector3(site._hall_partition()+hall_side,site.floor_height(floor_index),(span.x+span.y)*0.5))
	var side := -1.0 if posmod(seed+time,2)==0 else 1.0
	var position := Vector3(side*minf(site.footprint.x*0.19,2.4),site.floor_height(floor_index),
		site.footprint.y*lerpf(0.06,0.31,float(posmod(seed+time*3,11))/10.0))
	return site.to_global(position)


func _spawn_staff(id: String, data: Array) -> void:
	var site: Node3D = data[0]
	var floor_index: int = data[1]
	var seed: int = absi(hash([site.profile.seed,floor_index,data[2],site.room_generation()]))
	var actor := Citizen.new()
	actor.name = id
	world.population.add_child(actor)
	var identity := Property.make(seed,"house")
	if site.get_meta("kind","") in Property.HOMES:
		identity.description = "Bewohner"
	else:
		identity.description = "Angestellte"
	actor.build(identity)
	actor.global_position = _staff_spot(site,floor_index,seed,0)
	actor.set_meta("staff_site",site)
	actor.set_meta("staff_floor",floor_index)
	_staff[id] = actor


func _update_staff(delta: float) -> void:
	var moment: float = world.clock.seconds()
	for actor: Citizen in _staff.values():
		if world.population.react_with_sidearm(actor,delta):
			continue
		var site: Node3D = actor.get_meta("staff_site")
		var floor_index: int = actor.get_meta("staff_floor")
		var duty := floori((moment+int(actor.profile.seed)%13)/13.0)
		var target := _staff_spot(site,floor_index,int(actor.profile.seed),duty)
		var motion := Vector3.ZERO
		if actor.call_progress<0.0 and actor.global_position.distance_to(target)>0.40:
			if floor_index>0:
				motion = world.population._follow_building_route(actor,target,1.52,delta,moment)
			else:
				motion = actor.walk_to(target,1.52,delta)
		actor.pose(delta,motion,"Unterwegs" if motion.length_squared()>0.00005 else "Arbeitet",false)


func _install_floor(site: Node3D, floor_index: int) -> void:
	if not _installed.has(site):
		_installed[site] = {}
	if _installed[site].has(floor_index):
		return
	var difficulty: float = site.profile.difficulty
	if difficulty<2.8 or (floor_index>0 and difficulty<6.0):
		return
	var root := Node3D.new()
	root.name = "Security_%d" % floor_index
	site.add_child(root)
	var y: float = site.floor_height(floor_index)
	var z: float = site.footprint.y/2-1.6
	var cameras: Array[Node3D] = []
	var gray := Props.material("#464f54")
	var lens := Props.material("#b7cfd5")
	for i in (2 if difficulty>=8.0 else 1):
		var side := -1.0 if i==0 else 1.0
		var camera := Props.pivot(root,Vector3(side*site.footprint.x*0.32,y+2.18,z))
		camera.rotation.y = side*0.54
		Props.box(camera,Vector3(0.23,0.17,0.42),Vector3.ZERO,gray)
		Props.box(camera,Vector3(0.16,0.10,0.035),Vector3.FORWARD*0.22,lens)
		Props.box(camera,Vector3(0.09,0.14,0.09),Vector3.UP*0.13,gray)
		cameras.append(camera)
	var laser: Node3D
	if difficulty>=5.0 and (floor_index==0 or difficulty>=8.0):
		var glow := Props.material("#f74c58")
		glow.emission_enabled = true
		glow.emission = Color("#ff3154")
		laser = Props.pivot(root,Vector3(0,y+0.74,z-0.8))
		Props.box(laser,Vector3(3.54,0.014,0.014),Vector3.ZERO,glow)
		for side in [-1,1]:
			Props.box(laser,Vector3(0.11,0.11,0.09),Vector3.RIGHT*side*1.76,gray)
	_installed[site][floor_index] = {"root":root,"cameras":cameras,"laser":laser}


func _remove_security(site: Node3D) -> void:
	if not _installed.has(site):
		return
	for floor_data: Dictionary in _installed[site].values():
		floor_data.root.queue_free()
	_installed.erase(site)


func _check_alarms() -> void:
	if not multiplayer.is_server():
		return
	for player in world.players.get_children():
		var id: int = player.get_multiplayer_authority()
		if not world.crime.masked(id):
			continue
		var site: Node3D = world.city.nearest_building(player.global_position,6.0)
		if not _installed.has(site):
			continue
		var floor_index: int = site.floor_for(player.global_position)
		var floor_data: Dictionary = _installed[site].get(floor_index,{})
		if floor_data.is_empty():
			continue
		var key := "%d:%s:%d" % [id,site.name,floor_index]
		var now: float = world.clock.seconds()
		if now<float(_alarms.get(key,-1.0)):
			continue
		if _detected(player,floor_data):
			_alarms[key] = now+13.0
			world.crime.alarm(id,player.global_position)


func _detected(player: CharacterBody3D, floor_data: Dictionary) -> bool:
	for camera: Node3D in floor_data.cameras:
		var target := player.global_position+Vector3.UP*0.36
		var ray := camera.global_position.direction_to(target)
		if camera.global_position.distance_squared_to(target)<13.0*13.0 and ray.dot(-camera.global_basis.z)>0.57:
			var query := PhysicsRayQueryParameters3D.create(camera.global_position,target,1)
			query.exclude = [player.get_rid()]
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				return true
	var laser: Node3D = floor_data.laser
	if laser:
		var local := laser.to_local(player.global_position)
		return absf(local.x)<1.76 and absf(local.y)<0.68 and absf(local.z)<0.72
	return false


func begin_lock(action: StringName, gear: Node) -> void:
	if not world.crime.masked(multiplayer.get_unique_id()):
		gear.notice("Maske aufsetzen, um das Schloss zu öffnen.")
		return
	if multiplayer.is_server():
		_begin(multiplayer.get_unique_id(),action)
	else:
		_begin_lock.rpc_id(1,action)


@rpc("any_peer","call_remote","reliable")
func _begin_lock(action: StringName) -> void:
	if multiplayer.is_server():
		_begin(multiplayer.get_remote_sender_id(),action)


func _valid_fixture(peer: int, action: StringName) -> Node3D:
	var fixture := get_tree().get_first_node_in_group(action) as Node3D
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if fixture and player and world.crime.masked(peer) and player.global_position.distance_to(fixture.global_position)<3.9:
		return fixture
	return null


func _begin(peer: int, action: StringName) -> void:
	var fixture := _valid_fixture(peer,action)
	if not fixture or not is_locked(fixture):
		return
	var difficulty: float = owner_of(fixture).profile.difficulty
	_locks[peer] = {"action":action,"stage":0,"total":2+floori(difficulty/3.2),
		"width":lerpf(0.145,0.075,difficulty/10.0),"start":0.0,"center":0.0}
	_next_lock_stage(peer,false)


func lock_phase(now: float, start: float) -> float:
	return fposmod(maxf(0.0,now-start),LOCK_PERIOD)/LOCK_PERIOD


func _next_lock_stage(peer: int, failed: bool) -> void:
	var job: Dictionary = _locks[peer]
	job.start = world.clock.seconds()+0.18
	job.center = 0.26+float(posmod(hash([job.action,job.stage]),45))*0.01
	if peer == multiplayer.get_unique_id():
		_lock_stage(job.stage,job.total,job.start,job.center,job.width,failed)
	else:
		_lock_stage.rpc_id(peer,job.stage,job.total,job.start,job.center,job.width,failed)


@rpc("authority","call_remote","reliable")
func _lock_stage(stage: int, total: int, start: float, center: float, width: float, failed: bool) -> void:
	world.lock_dialog.begin(stage,total,start,center,width,failed)
	world._show_panel(world.lock_dialog)


func tap_lock() -> void:
	if multiplayer.is_server():
		_tap(multiplayer.get_unique_id())
	else:
		_request_tap.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_tap() -> void:
	if multiplayer.is_server():
		_tap(multiplayer.get_remote_sender_id())


func _tap(peer: int) -> void:
	if not _locks.has(peer):
		return
	var job: Dictionary = _locks[peer]
	var fixture := _valid_fixture(peer,job.action)
	var now: float = world.clock.seconds()
	if not fixture or now-job.start>12.0:
		_cancel(peer)
		return
	if absf(lock_phase(now,job.start)-float(job.center))>float(job.width)+0.025:
		job.stage = maxi(0,int(job.stage)-1)
		_next_lock_stage(peer,true)
		return
	job.stage += 1
	if job.stage < job.total:
		_next_lock_stage(peer,false)
		return
	var unlocked := _lock_key(fixture,owner_of(fixture))
	_unlocked(unlocked)
	if not multiplayer.get_peers().is_empty():
		_unlocked.rpc(unlocked)
	world.field_site.interiors.use(peer,job.action,false,false,true)
	_cancel(peer)


@rpc("authority","call_remote","reliable")
func _unlocked(action: StringName) -> void:
	_opened[action] = true


func cancel_lock() -> void:
	if world._active_panel == world.lock_dialog:
		world._show_panel(null)
	if multiplayer.is_server():
		_locks.erase(multiplayer.get_unique_id())
	else:
		_request_cancel.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_cancel() -> void:
	if multiplayer.is_server():
		_locks.erase(multiplayer.get_remote_sender_id())


func _cancel(peer: int) -> void:
	_locks.erase(peer)
	if peer == multiplayer.get_unique_id():
		_hide_lock()
	else:
		_hide_lock.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _hide_lock() -> void:
	if world._active_panel == world.lock_dialog:
		world._show_panel(null)


func reset_session() -> void:
	for actor in _staff.values():
		actor.queue_free()
	_staff.clear()
	for site in _installed.keys():
		_remove_security(site)
	_locks.clear()
	_opened.clear()
	_alarms.clear()
