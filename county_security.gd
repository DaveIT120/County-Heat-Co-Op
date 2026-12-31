extends Node3D

const BankGuard := preload("res://bank_guard.gd")
const Citizen := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Property := preload("res://property_profile.gd")
const Vision := preload("res://county_vision.gd")
const MAX_NEAR_STAFF := 26
## Personal erscheint ab 12 m vor einem Gebäude und verschwindet erst wieder ab KEEP_RANGE.
const KEEP_RANGE := 75.0
const MAX_KEPT_STAFF := 20
const LOCK_PERIOD := 2.0
var world: Node3D
var _nearby := {}
var _staff := {}
var _kept := {}
var _staff_gone := {}
var _staff_memory := {}
var _stash_guards_ready := false
var _stash_alerts := {}
var _stash_next_shot := {}
const CASHIER_SECONDS := 20.0
const WARNING_BONUS := 3.0
var empty_registers := {}
var bank_records := {}
var subdued_until := {}
var _guard_clocks := {}
var _register_jobs := {}
var _register_display := {}
var _installed := {}
var _alarms := {}
var _locks := {}
var _opened := {}
var local_intimidation_target: Citizen
var _next_scan := 0.0
var _cones: MeshInstance3D
var _escaping := false
var _cone_material: StandardMaterial3D
var vision_sources: Array[Dictionary] = []
var _test_profiles := {}
var _suspicion := {}
var _questions := {}
var _footfalls := {}
var _devices := {}
var _disabled := {}
var _operations := {}
var _repair_jobs := {}
## Die übrigen Geräte: Bewegungsmelder, Druckplatte, Drohne …
var gadgets := preload("res://security_gadgets.gd").new()


func _ready() -> void:
	add_to_group("county_security")
	gadgets.setup(world,self)
	add_child(gadgets)
	_cones = MeshInstance3D.new()
	add_child(_cones)
	_cone_material = StandardMaterial3D.new()
	_cone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_material.albedo_color = Vision.RED
	_cones.material_override = _cone_material
	_cones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Häuser der Altstadt werden wieder abgeräumt (city_infill.gd): nur, wenn hier niemand mehr daran hängt.
func watches(site: Node3D) -> bool:
	if _nearby.has(site) or _kept.has(site):
		return true
	return _staff.values().any(func(actor): return is_instance_valid(actor) and actor.get_meta("staff_site")==site)


func forget(site: Node3D) -> void:
	if _installed.has(site):
		_remove_security(site)
	_test_profiles.erase(site)


func owner_of(fixture: Node3D) -> Node3D:
	var node := fixture
	while node:
		if node.is_in_group("county_property"):
			return node
		node = node.get_parent_node_3d()
	return null


func is_locked(fixture: Node3D) -> bool:
	var property := owner_of(fixture)
	if not world.crime.viable(property) or fixture.opened or _opened.has(_lock_key(fixture,property)):
		return false
	var difficulty: float = property.profile.difficulty
	if fixture.has_meta("bank_gate") or fixture.kind=="deposit_locker":
		return true
	match fixture.kind:
		"safe": return true
		"closet": return difficulty >= 4.5
		"door":
			return fixture.has_meta("restricted_room") or (fixture in [property.front_door,property.rear_door] and property.get_meta("kind","") in Property.HOMES and difficulty>=2.6)
	return false


func test_site(peer: int) -> bool:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var site: Node3D = world.city.nearest_building(player.global_position,12.0) if player else null
	if not world.crime.viable(site):
		return false
	_set_test_site(String(site.name))
	if not multiplayer.get_peers().is_empty():
		_set_test_site.rpc(String(site.name))
	return true


@rpc("any_peer","call_remote","reliable")
func request_test_site() -> void:
	if multiplayer.is_server():
		test_site(multiplayer.get_remote_sender_id())


@rpc("authority","call_remote","reliable")
func _set_test_site(id: String) -> void:
	var site := world.city.get_node_or_null(NodePath(id)) as Node3D
	if not world.crime.viable(site):
		return
	if not _test_profiles.has(site):
		_test_profiles[site] = site.profile.difficulty
	site.profile.difficulty = 2.5
	_remove_security(site)


func sync_test_sites(peer: int) -> void:
	for site_name in _stash_alerts:
		var alert: Dictionary = _stash_alerts[site_name]
		if alert.until>world.clock.seconds():
			_set_stash_alert.rpc_id(peer,site_name,alert.peer,alert.until)
	for id in _guard_clocks:
		_guard_clock.rpc_id(peer,id,_guard_clocks[id])
	for id in subdued_until:
		if subdued_until[id]>world.clock.seconds():
			_subdue.rpc_id(peer,id,subdued_until[id])
	for id in _register_display:
		_register_status.rpc_id(peer,id,_register_display[id])
	for site in _test_profiles:
		if is_instance_valid(site):
			_set_test_site.rpc_id(peer,String(site.name))
	for action in _disabled:
		_apply_disable.rpc_id(peer,action,_disabled[action])


func _lock_key(fixture: Node3D, site: Node3D) -> StringName:
	return StringName("%s@%d" % [fixture.action,site.room_generation()])


func _physics_process(delta: float) -> void:
	if not world:
		return
	delta = preload("res://sim_lod.gd").per_frame(self,delta)
	if delta<=0.0:
		return
	_next_scan -= delta
	_update_cameras()
	if multiplayer.is_server():
		_tick_operations()
	if _next_scan<=0.0:
		_next_scan = 0.24
		_stream_sites()
		var local := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
		local_intimidation_target = _intimidation_target(local)
		_check_alarms()
		if multiplayer.is_server():
			_check_stash_intruders()
			_check_registers()
		_scan_vision()
		if multiplayer.is_server():
			_find_repairs()
			_check_car_jobs()
	_update_staff(delta)


func _stream_sites() -> void:
	if not _stash_guards_ready:
		_stash_guards_ready = true
		for site in world.city.stash_sites:
			if site.player_owned_layout:
				continue
			for floor_index in range(site.storeys+1):
				for slot in staff_count(site,floor_index):
					var id := "StashGuard_%s_%02d_%02d" % [site.name,floor_index,slot]
					if world.population._actor_states.get(NodePath(id),{}).get("health",100)>0:
						_spawn_staff(id,[site,floor_index,slot])
	var wanted := {}
	for player in world.players.get_children():
		var here: Vector3 = world.vents.whereabouts(player)
		var site: Node3D = world.city.nearest_building(here,12.0)
		if site and site.has_meta("row") and not site.inside_footprint(here,2.2):
			# In den Gassen läuft man ständig an Häusern vorbei: Bewohner gibt es erst direkt an der Tür.
			continue
		if world.crime.viable(site):
			var floor_index: int = site.floor_for(here)
			if not wanted.has(site):
				wanted[site] = {}
			if site.get_meta("kind","")=="casino":
				for level in site.storeys+1:
					wanted[site][level] = true
				continue
			wanted[site][floor_index] = true
			if floor_index>0:
				wanted[site][floor_index-1] = true
			if floor_index<site.storeys:
				wanted[site][floor_index+1] = true
	_keep_left_sites(wanted)
	_nearby = wanted
	var people := {}
	for site in _nearby:
		site.ensure_ground_room()
		if site._refit_pending:
			var visitors := PackedVector3Array()
			for player in world.players.get_children():
				visitors.append(player.global_position)
			world.city.renew_property(site,world.clock.layout_epoch(),visitors)
		if site.has_meta("guard_route"):
			var guard_id := "Guard_%s" % site.name
			if world.population._actor_states.get(NodePath(guard_id),{}).get("health",100)>0:
				people[guard_id] = [site,0,-1]
		if site.has_meta("cashier_station"):
			var cashier_id := "Staff_%s_00_00" % site.name
			if world.population._actor_states.get(NodePath(cashier_id),{}).get("health",100)>0:
				people[cashier_id] = [site,0,0]
		if site.has_meta("stash_tier"):
			continue
		var casino: bool = site.get_meta("kind","")=="casino"
		var staff_floors: Array = range(site.storeys+1) if casino else _nearby[site].keys()
		for floor_index in staff_floors:
			if not casino and floor_index>0 and not site.loaded_rooms.has(floor_index-1):
				continue
			for slot in staff_count(site,floor_index):
				var id := "Staff_%s_%02d_%02d" % [site.name,floor_index,slot]
				if (casino or people.size()<MAX_NEAR_STAFF) and world.population._actor_states.get(NodePath(id),{}).get("health",100)>0:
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
		var site: Node3D = actor.get_meta("staff_site")
		if actor.has_meta("stash_guard"):
			continue
		if not people.has(id) and not _register_jobs.has(id) and actor.call_progress<0.0 and not _nearby.has(site) and not _kept.has(site) and (actor.panic_until<0.0 or not multiplayer.is_server()):
			_staff_memory[id] = {"at":actor.global_position,"yaw":actor.rotation.y,"shift":actor.get_meta("staff_shift",-1)}
			if multiplayer.is_server() and actor.has_meta("cashier"):
				_register_jobs.erase(id)
				_publish_register(id,-1)
			actor.queue_free()
			_staff.erase(id)
	for id in people:
		if not _staff.has(id) and float(_staff_gone.get(id,0.0))<=world.clock.seconds():
			_spawn_staff(id,people[id])
	for site in _nearby:
		_install_floor(site,0)
		for floor_index in _nearby[site]:
			if floor_index>0 and (site.get_meta("kind","")=="casino" or site.loaded_rooms.has(floor_index-1)):
				_install_floor(site,floor_index)


## Verlassene Gebäude behalten ihr Personal, solange ein Spieler in der Nähe ist. Die Obergrenze hält
## die Zahl der Figuren klein, wenn man an vielen Häusern vorbeiläuft; die fernsten gehen zuerst.
func _keep_left_sites(wanted: Dictionary) -> void:
	for site in _nearby:
		if not wanted.has(site):
			_kept[site] = _nearby[site]
	var gaps := []
	for site in _kept.keys():
		var gap := INF
		if is_instance_valid(site):
			for player in world.players.get_children():
				var offset: Vector3 = player.global_position-site.global_position
				gap = minf(gap,Vector2(offset.x,offset.z).length()-maxf(site.footprint.x,site.footprint.y)*0.5)
		if wanted.has(site) or gap>KEEP_RANGE:
			_kept.erase(site)
		else:
			gaps.append([gap,site])
	gaps.sort_custom(func(a,b): return a[0]<b[0])
	var counts := {}
	for actor: Citizen in _staff.values():
		var home: Node3D = actor.get_meta("staff_site")
		counts[home] = int(counts.get(home,0))+1
	var total := 0
	for entry in gaps:
		total += int(counts.get(entry[1],0))
		if total>MAX_KEPT_STAFF:
			_kept.erase(entry[1])


## Geflohen und außer Sicht: Der Platz bleibt eine Weile leer.
func staff_vanished(id: String) -> bool:
	if not _staff.has(id):
		return false
	_staff[id].queue_free()
	_staff.erase(id)
	_staff_memory.erase(id)
	_staff_gone[id] = world.clock.seconds()+world.population.GONE_TIME
	return true


func staff_count(site: Node3D, _floor: int) -> int:
	if site.get_meta("kind","")=="casino":
		return 3 if _floor==site.storeys else 2
	if site.has_meta("stash_tier"):
		return [2,2,3][int(site.get_meta("stash_tier"))-1] if _floor==0 else (1 if site.storeys==1 else 2)
	if site.get_meta("kind","") in ["guns","clothing"]:
		return 1
	if site.get_meta("kind","") in ["hospital","firehouse"]:
		return 3
	var quiet: bool = site.get_meta("kind","") in Property.HOMES
	return 1+floori(float(site.profile.difficulty)/(4.0 if quiet else 2.4))


func _staff_spot(site: Node3D, floor_index: int, seed: int, time: int) -> Vector3:
	if site.has_meta("stash_tier") and floor_index==0:
		var x := float(posmod(seed+time,5)-2)*0.85
		var z: float = site.footprint.y*0.28
		return site.to_global(Vector3(x,site.floor_height(floor_index),z))
	if site.uses_generated_rooms():
		var plan: Dictionary = site.generated_floor(floor_index)
		if not plan.is_empty():
			var available: Array = plan.rooms.filter(func(spec): return spec.use not in ["stairs","server","showroom","workshop"])
			if not available.is_empty():
				var rect: Rect2 = available[posmod(seed+time,available.size())].rect
				var at := rect.get_center()
				return site.to_global(Vector3(at.x,site.floor_height(floor_index),at.y))
	if floor_index>0 and site.tower_layout:
		return site.tower_station(floor_index,seed+time,"break")
	if floor_index>0:
		var spans: Array[Vector2] = site._room_spans(floor_index)
		var span := spans[posmod(seed+time,spans.size())]
		var hall_side := -1.45
		return site.to_global(Vector3(site._hall_partition()+hall_side,site.floor_height(floor_index),(span.x+span.y)*0.5))
	var side := -1.0 if posmod(seed+time,2)==0 else 1.0
	var position := Vector3(side*minf(site.footprint.x*0.19,2.4),site.floor_height(floor_index),
		site.footprint.y*lerpf(0.06,0.31,float(posmod(seed+time*3,11))/10.0))
	return site.to_global(position)


func _staff_activity(site: Node3D, floor_index: int, seed: int, staff_slot := 0) -> Dictionary:
	if site.get_meta("kind","")=="casino":
		if staff_slot==2 and floor_index==site.storeys:
			return {"at":site.to_global(site.get_meta("owner_seat")),"shift":0,"seated":true}
		var guard_x := -5.0 if staff_slot==0 else 5.0
		var at: Vector3 = site.to_global(Vector3(guard_x,site.floor_height(floor_index),0.0))
		return {"at":at,"kind":"break","label":"Bewacht das Casino","shift":0,"seated":false,"floor":floor_index}
	var minute: float = world.clock.minutes+posmod(seed,52)
	var slot := floori(minute/(23.0+posmod(seed,13)))
	var phase := posmod(slot,4)
	var kind := "study" if phase==0 else "kitchen" if phase==1 else "break"
	if site.uses_generated_rooms():
		var level := floor_index
		if site.storeys>0 and posmod(slot,3)==2:
			level = maxi(0,floor_index-1) if floor_index==site.storeys else floor_index+1
		var room: Node3D = site.ground_room if level==0 else site.loaded_rooms.get(level-1)
		var anchors: Array = room.get_meta("activity_stations",[]) if is_instance_valid(room) else []
		if not anchors.is_empty():
			var station: Dictionary = anchors[posmod(seed+slot,anchors.size())]
			return {"at":room.to_global(station.at),"kind":"station","label":station.label,"shift":slot,"seated":station.seated,"floor":level,"yaw":room.global_rotation.y+float(station.get("heading",0.0)),"hip":station.get("hip",0.60)}
		var fallback := _staff_spot(site,level,seed,slot)
		return {"at":fallback,"kind":"break","label":"Schaut sich um","shift":slot,"seated":false,"floor":level}
	var goal := _staff_spot(site,floor_index,seed,slot)
	var matched := false
	if floor_index>0 and site.tower_layout:
		goal = site.tower_station(floor_index,seed,kind)
		var floor_plan: Dictionary = site.tower_floor(floor_index)
		matched = floor_plan.rooms.values().any(func(room): return room.use==kind)
	elif floor_index>0:
		for spec in site._plan.floors[floor_index]:
			if spec.use!=kind:
				continue
			var z: float = (spec.span.x+spec.span.y)/2-0.45
			goal = site.to_global(Vector3(-site.footprint.x/2+1.65,site.floor_height(floor_index),z+(0.98 if kind=="study" else 0.97)))
			matched = true
			break
	elif is_instance_valid(site.ground_room):
		var anchor := "study_waypoint" if kind=="study" else "cook_waypoint"
		if kind!="break" and site.ground_room.has_meta(anchor):
			goal = site.ground_room.to_global(site.ground_room.get_meta(anchor))
			matched = true
	return {"at":goal,"kind":kind,"shift":slot,"seated":kind=="study" and matched}


func _spawn_staff(id: String, data: Array) -> void:
	var site: Node3D = data[0]
	var floor_index: int = data[1]
	var seed: int = absi(hash([site.profile.seed,floor_index,data[2]]))
	var guard := int(data[2])==-1
	var actor: Citizen = BankGuard.new() if guard else Citizen.new()
	actor.name = id
	world.population.add_child(actor)
	var identity := Property.make(seed,"house")
	var stash_tier: int = site.get_meta("stash_tier",0)
	if site.get_meta("kind","") in Property.HOMES:
		identity.description = "Bewohner"
	else:
		identity.description = "Angestellte"
	var cashier := floor_index==0 and int(data[2])==0 and site.has_meta("cashier_station")
	if cashier:
		identity.description = "Waffenhändler" if site.get_meta("kind")=="guns" else "Kassenpersonal"
		actor.set_meta("cashier",true)
		if site.get_meta("kind")=="bank":
			identity.sidearm = &""
	var trade := str(site.get_meta("kind",""))
	var merchants := preload("res://merchants.gd")
	if floor_index==0 and int(data[2])==0 and not merchants.of(trade).is_empty():
		var shops: Array = world.city.buildings.filter(func(other): return other.get_meta("kind","")==trade)
		identity = merchants.identity(merchants.at_work(trade,shops.find(site),world.clock.day_index()),identity)
	if guard:
		identity.description = "Sicherheitsdienst"
		identity.uniform = "security"
		identity.sidearm = &"pistol"
	if site.get_meta("kind","")=="firehouse":
		identity.description = "Leitstelle" if cashier else "Feuerwehrfrau" if posmod(seed,2)==0 else "Feuerwehrmann"
		identity.sidearm = &""
		identity.uniform = "fire"
	if site.get_meta("kind","")=="hospital":
		identity.description = "Empfang" if cashier else "Ärztin" if posmod(seed,2)==0 else "Pfleger"
		identity.sidearm = &""
		identity.uniform_color = Color("#e8eeee") if not cashier and posmod(seed,2)==0 else Color("#3f8fb0")
	if site.get_meta("kind","")=="casino":
		identity.description = "Casino-Sicherheitsdienst"
		identity.sidearm = &"pistol"
	if site.has_meta("owner_office") and floor_index==site.storeys and int(data[2])==2:
		actor.set_meta("casino_owner",true)
		actor.set_meta("stationary",true)
		actor.always_detailed = true
		actor.detail_reach = 16.0
		actor.chair_hip_height = 0.67
		identity.description = "Casinobesitzer"
		identity.sidearm = &""
		identity.uniform_color = Color("#401b33")
		identity.appearance = {"style":2,"hair":4,"pants":1,"skin":2,"cut":1}
		identity.office_glasses = true
	var armored := stash_tier==3 and int(data[2])==0
	if stash_tier>0:
		identity.description = "Wachposten"
		identity.sidearm = &"light_carbine" if armored else &"pistol"
		if armored:
			identity.uniform = "swat"
	actor.build(identity)
	if armored:
		actor.set_meta("armor",true)
	if stash_tier==3:
		actor.set_meta("large_stash_guard",true)
		actor.set_meta("stash_aim_time",0.26+int(data[2])*0.10)
	if stash_tier>0:
		_place_stash_guard(actor,site,floor_index,int(data[2]))
		_staff[id] = actor
		return
	if guard:
		actor.assign(site)
		actor.health = world.population._actor_states.get(NodePath(id),{}).get("health",100)
		actor.set_meta("staff_site",site)
		actor.set_meta("staff_floor",0)
		_staff[id] = actor
		if multiplayer.is_server() and not _guard_clocks.has(id):
			_set_guard_clock(id,Vector2(0,world.clock.seconds()))
		return
	actor.set_meta("staff_slot",int(data[2]))
	var schedule := _staff_activity(site,floor_index,seed,int(data[2]))
	var previous: Dictionary = _staff_memory.get(id,{})
	var resume: bool = previous.get("shift",-1)==schedule.shift
	var location: Vector3 = previous.at if resume else schedule.at
	for attempt in 5:
		if not _staff.values().any(func(peer):return peer.health>0 and peer.global_position.distance_squared_to(location)<0.69*0.69):
			break
		location = _staff_spot(site,floor_index,seed+attempt+3,schedule.shift+attempt)
		location += site.global_basis.x*(0.66 if attempt%2==0 else -0.66)*(1.0+attempt/4.0)
	actor.global_position = location
	actor.rotation.y = previous.yaw if resume else site.rotation.y
	if not resume and floor_index>0 and not schedule.seated:
		actor.rotation.y = site.global_rotation.y+PI/2
	if actor.has_meta("casino_owner"):
		actor.global_position = schedule.at
		actor.rotation.y = site.global_rotation.y+PI
	if cashier:
		actor.global_position = site.to_global(site.get_meta("cashier_station"))
		actor.rotation.y = site.global_rotation.y+(0.0 if site.get_meta("kind")=="market" else PI)
	actor.set_meta("staff_shift",schedule.shift)
	actor.set_meta("staff_site",site)
	actor.set_meta("staff_floor",floor_index)
	_staff[id] = actor


func _place_stash_guard(actor: Citizen, site: Node3D, floor_index: int, slot: int) -> void:
	var depth: float = site.footprint.y
	var gate: float = -site.STAIR_WIDTH*0.5 if site.storeys>0 else 0.0
	var hall: float = site._hall_partition()+1.30
	var point := Vector2(hall,-depth*0.22 if slot==0 else depth*0.29)
	var turn := 0.0 if slot==0 else PI
	if floor_index==0:
		var wall := depth*preload("res://stash_interior.gd").GROW_WALL_FRACTION
		var posts := [Vector2(2.0,wall+1.15),Vector2(gate,wall-2.0),Vector2(hall,depth*0.40)]
		point = posts[slot]
		turn = 0.0 if slot==2 else PI
	actor.global_position = site.to_global(Vector3(point.x,site.floor_height(floor_index),point.y))
	actor.rotation.y = site.global_rotation.y+turn
	actor.set_meta("staff_site",site)
	actor.set_meta("staff_floor",floor_index)
	actor.set_meta("stash_guard",true)
	actor.set_meta("stash_post",actor.global_transform)
	actor.set_meta("stationary",true)


func _in_office(player: Node3D, site: Node3D) -> bool:
	if not site or not site.has_meta("owner_office"):
		return false
	var at := site.to_local(player.global_position)
	var bounds: Rect2 = site.get_meta("owner_office")
	return at.y>=site.floor_height(site.storeys) and at.y<site.floor_height(site.storeys+1) and bounds.has_point(Vector2(at.x,at.z))


@rpc("authority","call_remote","reliable")
func _owner_phone(id: String, start: float) -> void:
	var actor: Citizen = _staff.get(id)
	if is_instance_valid(actor) and actor.has_meta("casino_owner"):
		actor.set_meta("dial_start",start)


func _update_owner(actor: Citizen, delta: float, now: float) -> void:
	const Crowd := preload("res://county_casino_crowd.gd")
	if actor.health<=0:
		actor.pose(delta,Vector3.ZERO,"",false)
		return
	var site: Node3D = actor.get_meta("staff_site")
	var subdued := is_subdued(actor)
	if multiplayer.is_server() and not subdued and actor.call_progress<0:
		for player in world.players.get_children():
			var peer: int = player.get_multiplayer_authority()
			if player.health>0 and _in_office(player,site) and world.crime.wanted(peer)==0:
				world.crime.office_call(peer,player.global_position,actor)
				break
	# Keep the call pose visible to peers whose local crime HUD tracks another player.
	if multiplayer.is_server():
		var dialing := actor.call_progress>=0 and not subdued
		if dialing != actor.get_meta("dialing",false):
			actor.set_meta("dialing",dialing)
			if not multiplayer.get_peers().is_empty():
				_owner_phone.rpc(String(actor.name),now if dialing else -1.0)
	else:
		var start: float = actor.get_meta("dial_start",-1.0)
		actor.call_progress = clampf((now-start)/world.crime.CALL_TIME,0,1) if start>=0 and not subdued and now-start<world.crime.CALL_TIME else -1.0
	var calling := actor.call_progress>=0 and not subdued
	var phone := calling or fposmod(now,12.0)>6.5
	var label := "Ruft die Polizei" if calling else ("Telefoniert" if phone else "Zählt Geld")
	actor.pose(delta,Vector3.ZERO,"Eingeschüchtert" if subdued else label,false,true,subdued)
	var body: Node3D = actor.body
	if not is_instance_valid(body) or not body.visible:
		return
	if not body.has_meta("office_props"):
		var props := Crowd.cash_props(body,0)
		props.phone = Props.pivot(body._head,Vector3(0.145,0.135,-0.01))
		body.build_phone_prop(props.phone)
		props.phone.rotation.y = PI/2
		body.set_meta("office_props",props)
	var props: Dictionary = body.get_meta("office_props")
	props.phone.visible = phone and not subdued
	props.stack.visible = not phone and not subdued
	props.bill.visible = false
	if subdued:
		return
	if phone:
		body.stool_pose()
		body._head.rotation.x = -0.07+0.04*sin(now*5.0)
		body._reach_hand(1,Vector3(0.18,0.56,-0.02),1.0)
		body._reach_hand(0,Vector3(-0.2,0.29+0.06*sin(now*4.0),-0.31),1.0)
	else:
		Crowd._count_cash(props,now,delta)


func _update_staff(delta: float) -> void:
	var moment: float = world.clock.seconds()
	var desks := {}
	for resident: Dictionary in world.population._active.values():
		var worker: Node3D = resident.avatar
		if is_instance_valid(worker) and worker.health>0 and worker.seated_at.is_finite():
			desks[_desk_key(worker.seated_at)] = worker
	for actor: Citizen in _staff.values():
		actor.seated_at = Vector3.INF
	var frame_delta := delta
	for actor: Citizen in _staff.values():
		delta = frame_delta
		if world.brawl.holds(actor):
			world.brawl.tend(actor,delta)
			continue
		if actor.has_meta("stash_guard"):
			_update_stash_guard(actor,delta)
			continue
		if actor.panic_until<0.0 and _kept.has(actor.get_meta("staff_site")):
			delta = preload("res://sim_lod.gd").step(actor,frame_delta,30.0,60.0,&"_lod_staff")
			if delta<=0.0:
				continue
		if actor is BankGuard:
			_update_guard(actor,delta,moment)
			continue
		if actor.has_meta("casino_owner"):
			_update_owner(actor,delta,moment)
			continue
		if pose_subdued(actor,delta):
			continue
		if actor.has_meta("cashier"):
			_pose_cashier(actor,delta)
			continue
		if world.population.react_with_sidearm(actor,delta):
			continue
		if actor.call_progress>=0.0:
			actor.pose(delta,Vector3.ZERO,"Ruft die Polizei",false)
			continue
		if world.population.flee_gunshot(actor,delta):
			continue
		if repair_device(actor,delta):
			continue
		if world.population.investigate(actor,delta):
			continue
		var site: Node3D = actor.get_meta("staff_site")
		var floor_index: int = actor.get_meta("staff_floor")
		var schedule := _staff_activity(site,floor_index,int(actor.profile.seed),actor.get_meta("staff_slot"))
		var target: Vector3 = schedule.at
		if schedule.seated:
			var desk := _desk_key(target)
			if desks.has(desk) and desks[desk]!=actor:
				target = _staff_spot(site,floor_index,int(actor.profile.seed),schedule.shift)
				schedule.seated = false
			else:
				desks[desk] = actor
		var nearby_floors: Dictionary = _nearby.get(site,{})
		if nearby_floors.is_empty() and _kept.has(site) and (floor_index==0 or site.loaded_rooms.has(floor_index-1)):
			nearby_floors = _kept[site]
		if not nearby_floors.has(floor_index) and not nearby_floors.has(site.floor_for(actor.global_position)) and not nearby_floors.has(schedule.get("floor",floor_index)) and actor.call_progress<0.0:
			if actor.get_meta("staff_shift",-1)!=schedule.shift:
				actor.global_position = target
				actor.set_meta("staff_shift",schedule.shift)
			actor.set_distance_detail(delta)
			continue
		actor.set_meta("staff_shift",schedule.shift)
		var motion := Vector3.ZERO
		if actor.call_progress<0.0 and actor.global_position.distance_to(target)>(0.81 if schedule.seated else 0.40):
			if floor_index>0 or site.uses_generated_rooms():
				motion = world.population._follow_building_route(actor,target,1.52,delta,moment)
			else:
				motion = actor.walk_to(target,1.52,delta)
		var arrived := actor.global_position.distance_to(target)<(0.82 if schedule.seated else 0.48)
		if arrived and schedule.seated:
			actor.seated_at = target
			actor.rotation.y = float(schedule.get("yaw",site.global_rotation.y))
			actor.chair_hip_height = float(schedule.get("hip",0.60))
		if arrived and schedule.kind in ["study","kitchen"]:
			actor.rotation.y = site.global_rotation.y
		var label: String = schedule.get("label","Kocht" if schedule.kind=="kitchen" else "Arbeitet" if schedule.kind=="study" else "Pause")
		actor.pose(delta,motion,"Unterwegs" if not arrived else label,false,arrived and schedule.seated)


@rpc("authority","call_remote","reliable")
func _guard_clock(id: String, clock: Vector2) -> void:
	_guard_clocks[id] = clock


func _set_guard_clock(id: String, clock: Vector2) -> void:
	_guard_clock(id,clock)
	if not multiplayer.get_peers().is_empty():
		_guard_clock.rpc(id,clock)


func _update_guard(guard: BankGuard, delta: float, now: float) -> void:
	if guard.health<=0:
		guard.update_passage()
		return
	var id := String(guard.name)
	var clock: Vector2 = _guard_clocks.get(id,Vector2(0,-1))
	var phase := clock.x + (maxf(0,now-clock.y) if clock.y>=0 else 0.0)
	var fighting: bool = world.population.react_with_sidearm(guard,delta)
	if multiplayer.is_server() and fighting!=(clock.y<0):
		_set_guard_clock(id,Vector2(phase,-1.0 if fighting else now))
	if fighting:
		guard.update_passage()
	else:
		guard.patrol(phase,delta)


func _desk_key(at: Vector3) -> Vector3i:
	return Vector3i((at*2.0).round())


func reserve_stash_shot(actor: Citizen, peer: int, now: float) -> bool:
	var site: Node3D = actor.get_meta("staff_site")
	var site_shots: Dictionary = _stash_next_shot.get(site.name,{})
	if now<float(site_shots.get(peer,0.0)):
		return false
	site_shots[peer] = now+0.46
	_stash_next_shot[site.name] = site_shots
	return true


func _update_stash_guard(actor: Citizen, delta: float) -> void:
	var site: Node3D = actor.get_meta("staff_site")
	var alert: Dictionary = _stash_alerts.get(site.name,{})
	var fighting := false
	if not alert.is_empty() and world.clock.seconds()<alert.until:
		var suspect := world.players.get_node_or_null(str(alert.peer)) as CharacterBody3D
		fighting = is_instance_valid(suspect) and suspect.health>0 and site.global_position.distance_squared_to(suspect.global_position)<105.0*105.0
	if actor.health<=0:
		actor.set_distance_detail(delta)
		return
	if not fighting and not _nearby.has(site):
		_return_stash_guard(actor,delta)
		return
	if pose_subdued(actor,delta):
		return
	if fighting:
		if actor.defense_peer!=alert.peer or actor.defense_until<world.clock.seconds():
			world.population._receive_civilian_defense(world.population.get_path_to(actor),alert.peer,alert.until)
		actor.defense_until = alert.until
	else:
		world.population.watch_hostile(actor)
	if not world.population.react_with_sidearm(actor,delta):
		_return_stash_guard(actor,delta)


func _return_stash_guard(actor: Citizen, delta: float) -> void:
	var post: Transform3D = actor.get_meta("stash_post")
	if actor.global_position.distance_squared_to(post.origin)<0.15:
		if _nearby.has(actor.get_meta("staff_site")):
			actor.pose(delta,Vector3.ZERO,"Wachposten",false)
		else:
			actor.set_distance_detail(delta)
		return
	if pose_subdued(actor,delta):
		return
	var watched: bool = world.players.get_children().any(func(player): return player.global_position.distance_squared_to(actor.global_position)<78.0*78.0)
	actor.armed = false
	actor.response_look = Vector3.INF
	if not watched:
		actor.global_transform = post
		actor.navigation.clear()
		actor.set_distance_detail(delta)
		return
	var motion: Vector3 = world.population._follow_building_route(actor,post.origin,2.4,delta,world.clock.seconds())
	actor.pose(delta,motion,"Kehrt zum Posten zurück",false)
	if actor.global_position.distance_squared_to(post.origin)<0.15:
		actor.global_basis = post.basis


func _install_floor(site: Node3D, floor_index: int) -> void:
	if site.has_meta("stash_tier"):
		return
	if not _installed.has(site):
		_installed[site] = {}
	if _installed[site].has(floor_index):
		return
	var difficulty: float = site.profile.difficulty
	var casino: bool = site.get_meta("kind","")=="casino"
	if not casino and (difficulty<2.8 or (floor_index>0 and difficulty<6.0)):
		return
	var root := Node3D.new()
	root.name = "Security_%d" % floor_index
	site.add_child(root)
	var y: float = site.floor_height(floor_index)
	var z: float = site.footprint.y/2-1.6
	var layout: Dictionary = site.generated_floor(floor_index)
	var monitored: Array = []
	if not layout.is_empty():
		monitored = layout.rooms.filter(func(spec): return spec.use not in ["stairs","bedroom","washroom","guest"])
	var cameras: Array[Node3D] = []
	var gray := Props.material("#464f54")
	var lens := Props.material("#b7cfd5")
	# Each pair contains a camera position and its resting target in floor coordinates.
	var mounts := []
	if casino:
		mounts = [
			[Vector2(-13,14),Vector2(-6,7)], [Vector2(13,14),Vector2(6,7)],
			[Vector2(-15,-12),Vector2(-9,-5)], [Vector2(19,3.8),Vector2(14,-3)],
			[Vector2(-5,1),Vector2(4,1)], [Vector2(7,-8),Vector2(13,-6)]
		]
		if floor_index==site.storeys:
			mounts[5] = [Vector2(16,-2.62),Vector2(11,1)]
			mounts.append_array([
				[Vector2(-4,-2.62),Vector2(0,0)], [Vector2(4,-2.62),Vector2(0,-1)],
				[Vector2(-6.42,-3.6),Vector2(0,-10)], [Vector2(6.42,-12.4),Vector2(0,-5)]
			])
	for i in (mounts.size() if casino else (2 if difficulty>=8.0 else 1)):
		var side := -1.0 if i==0 else 1.0
		var at := Vector2(side*site.footprint.x*0.32,z)
		var heading := side*0.54
		var height := 2.18
		if casino:
			at = mounts[i][0]
			var aim := at.direction_to(mounts[i][1])
			heading = atan2(-aim.x,-aim.y)
			var ceiling: float = site.floor_height(floor_index+1)-y-0.035-(0.12 if floor_index==site.storeys else 0.18)
			height = ceiling-0.34
			Props.box(root,Vector3(0.25,0.05,0.25),Vector3(at.x,y+ceiling-0.02,at.y),gray)
			Props.box(root,Vector3(0.064,0.25,0.064),Vector3(at.x,y+height+0.20,at.y),gray)
		elif i<monitored.size():
			var monitored_room: Rect2 = monitored[i].rect
			at = monitored_room.end-Vector2(.44,.45)
			var aim := at.direction_to(monitored_room.get_center())
			heading = atan2(-aim.x,-aim.y)
		var camera := Props.pivot(root,Vector3(at.x,y+height,at.y))
		camera.set_meta("mount_height",height)
		camera.rotation.y = heading
		camera.set_meta("sweep",heading)
		Props.box(camera,Vector3(0.23,0.17,0.42),Vector3.ZERO,gray)
		var glass := Props.box(camera,Vector3(0.16,0.10,0.035),Vector3.FORWARD*0.22,lens)
		camera.set_meta("lens_mesh",glass)
		Props.box(camera,Vector3(0.09,0.14,0.09),Vector3.UP*0.13,gray)
		_device(camera,site,floor_index,i,Vector3.ZERO,"camera")
		cameras.append(camera)
	var laser: Node3D
	if site.get_meta("kind","")!="casino" and difficulty>=5.0 and (floor_index==0 or difficulty>=8.0):
		var wall_inset := 0.13 if floor_index==0 else 0.10
		var half_span: float = site.footprint.x*0.5-wall_inset-0.055
		var at := Vector2(0,z-.8)
		var across := false
		if not monitored.is_empty():
			var line := _laser_line(site,floor_index,layout,monitored)
			at = line.at
			half_span = line.half
			across = line.across
		laser = Props.pivot(root,Vector3(at.x,y+0.74,at.y))
		laser.rotation.y = PI*0.5 if across else 0.0
		var beam := Props.box(laser,Vector3(half_span*2.0,0.020,0.020),Vector3.ZERO,_beam_skin(1.0))
		var halo := Props.box(beam,Vector3(half_span*2.0,0.085,0.085),Vector3.ZERO,_beam_skin(0.22))
		for part in [beam,halo]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser.set_meta("beam",beam)
		laser.set_meta("half_span",half_span)
		for side in [-1,1]:
			Props.box(laser,Vector3(0.11,0.11,0.09),Vector3.RIGHT*side*half_span,gray)
		_device(laser,site,floor_index,2,Vector3.RIGHT*half_span,"laser")
		# Der Kasten am anderen Ende gehört zum selben Kabel: Man kommt von beiden Seiten heran.
		var action: StringName = laser.get_meta("action")
		_devices[action].other = Props.area(laser,Vector3(0.34,0.32,0.32),Vector3.LEFT*half_span,action)
	_installed[site][floor_index] = {"root":root,"cameras":cameras,"laser":laser,"gadgets":gadgets.install(root,site,floor_index,layout)}


## Leuchtet auch im dunklen Zimmer: Der Strahl wird nach der Raumdunkelheit gezeichnet (Rang über
## county_light_volumes.gd), sonst würde sie ihn mit abdunkeln.
func _beam_skin(strength: float) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.albedo_color = Color(1.0,0.16,0.20,strength)
	skin.disable_fog = true
	skin.render_priority = 20
	return skin


## Türen und Durchgänge einer Etage als Punkte im Grundriss.
func _openings(site: Node3D, floor_index: int, layout: Dictionary) -> PackedVector2Array:
	var found := PackedVector2Array()
	for edge in layout.walls:
		if edge.kind in ["door","open"]:
			found.append((edge.from as Vector2).lerp(edge.to,0.5))
	# Haustür und Balkontür
	found.append(Vector2(0,site.footprint.y*0.5))
	for spot in preload("res://vent_plan.gd").spots(site,floor_index):
		found.append(spot.at)
	return found


## Wo der Laser durchs Zimmer läuft: längs oder quer, möglichst weit weg von allen Türen.
func _laser_line(site: Node3D, floor_index: int, layout: Dictionary, rooms: Array) -> Dictionary:
	var doors := _openings(site,floor_index,layout)
	var best := {}
	var most := -INF
	for spec in rooms:
		var rect: Rect2 = spec.rect
		var bonus := 0.8 if spec.use in ["server","parts","stock"] else 0.0
		for across in [false,true]:
			var length: float = rect.size.y if across else rect.size.x
			if length<1.6 or (rect.size.x if across else rect.size.y)<2.4:
				continue
			for share in [0.5,0.4,0.6,0.3,0.7,0.22,0.78]:
				var middle := Vector2(rect.position.x+rect.size.x*share,rect.get_center().y) if across else Vector2(rect.get_center().x,rect.position.y+rect.size.y*share)
				var reach := Vector2(0,length*0.5) if across else Vector2(length*0.5,0)
				var gap := INF
				for door in doors:
					gap = minf(gap,door.distance_to(Geometry2D.get_closest_point_to_segment(door,middle-reach,middle+reach)))
				# Ab 2,2 m ist es weit genug; darüber zählt nur noch das Zimmer.
				var score := minf(gap,2.2)*4.0+bonus-absf(share-0.5)
				if score>most:
					most = score
					best = {"at":middle,"half":length*0.5-0.16,"across":across,"gap":gap}
	if best.is_empty():
		var rect: Rect2 = rooms.back().rect
		best = {"at":rect.get_center(),"half":rect.size.x*0.5-0.16,"across":false,"gap":0.0}
	return best


func _update_cameras() -> void:
	var moment: float = world.clock.seconds()
	for floors: Dictionary in _installed.values():
		for floor_data: Dictionary in floors.values():
			if floor_data.laser:
				# Bei Stromausfall geht auch der Strahl aus.
				floor_data.laser.get_meta("beam").visible = _device_active(floor_data.laser)
			for camera: Node3D in floor_data.cameras:
				if not _device_active(camera):
					continue
				var rest: float = camera.get_meta("sweep")
				camera.rotation.y = rest+sin(moment*0.60+rest*3.0)*0.82
				camera.rotation.x = -0.25


func _casino_witnesses(local: Node3D, allow: bool, space: PhysicsDirectSpaceState3D, vertices: PackedVector3Array) -> void:
	var site := world.casino.lounge.get_parent() as Node3D
	if not site or not _nearby.has(site):
		return
	var crowd := site.get_node("CasinoCrowd")
	var levels := {}
	for player in world.players.get_children():
		if player.health>0 and site.inside_footprint(player.global_position,0.0):
			levels[site.floor_for(player.global_position-Vector3.UP*0.68)] = true
	for level in levels:
		for guest in crowd.guests(level):
			if guest.kind=="game" and world.casino.current_station==world.casino.get_path_to(guest.station):
				continue
			var actor: Node3D = guest.node
			_record_vision(actor,actor.global_position-Vector3.UP*0.68,10.0,"guest",local,allow,space,vertices)


func _scan_vision() -> void:
	vision_sources.clear()
	var local := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	var space := get_world_3d().direct_space_state
	var me := multiplayer.get_unique_id()
	# Kegel sieht man beim Schleichen und wieder, sobald der Flucht-Countdown läuft.
	_escaping = local!=null and world.crime.escape_left(me)>=0.0
	var chase_over: bool = world.players.get_children().any(func(player): return world.crime.escape_left(player.get_multiplayer_authority())>=0.0)
	var police_reach := Vision.ESCAPE_REACH if chase_over else 0.0
	var masked: bool = local!=null and world.crime.masked(me)
	var allow: bool = masked and (world.crime.wanted(me)==0 or _escaping)
	var allow_police := allow or _escaping
	var vertices := PackedVector3Array()
	_casino_witnesses(local,allow,space,vertices)
	var nearby: Array[Vector3] = []
	for player in world.players.get_children():
		nearby.append(player.global_position)
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body.has_meta("airbase_post") or not body.reports_to_police() or is_subdued(body) or body.has_meta("cashier") or body.has_meta("casino_owner") or body.health<=0 or body.resting or is_instance_valid(body.seated_car) or body.call_progress>=0.0:
			continue
		if not body.uniform and not nearby.any(func(at): return at.distance_squared_to(body.global_position)<48.0*48.0):
			continue
		_record_vision(body,body.global_position+Vector3.UP*0.09,maxf(16.0,police_reach) if body.uniform else 10.0,
			"police" if body.uniform else "civilian",local,allow_police if body.uniform else allow,space,vertices)
	for unit in world.population._dispatches:
		var car: Node3D = unit.car
		if not is_instance_valid(car) or car.wrecked or unit.role=="mafia" or unit.role.ends_with("medical"):
			continue
		_record_vision(car,car.global_position+Vector3.UP*0.09,maxf(13.0,police_reach) if unit.arrival<0.0 and is_instance_valid(car.traffic_driver) and not car.player_owned else 0.0,
			"patrol",local,allow_police,space,vertices)
	for floors: Dictionary in _installed.values():
		for floor_data: Dictionary in floors.values():
			for camera: Node3D in floor_data.cameras:
				if _device_active(camera):
					var base: Vector3 = camera.global_position-Vector3.UP*(float(camera.get_meta("mount_height"))-0.10)
					if not nearby.any(func(at): return absf(at.y-base.y)<3.0):
						continue
					_record_vision(camera,base,13.0,"camera",local,allow,space,vertices)
	for watcher in gadgets.watchers():
		if nearby.any(func(at): return absf(at.y-watcher[1].y)<3.0 and at.distance_squared_to(watcher[1])<900.0):
			_record_vision(watcher[0],watcher[1],watcher[2],watcher[3],local,allow,space,vertices)
	for watcher in world.characters.watchers():
		if nearby.any(func(at): return absf(at.y-watcher[1].y)<3.0 and at.distance_squared_to(watcher[1])<900.0):
			_record_vision(watcher[0],watcher[1],watcher[2],"camera",local,allow,space,vertices)
	if multiplayer.is_server():
		for player in world.players.get_children():
			_player_awareness(player,space)
	if not vertices.is_empty() and allow_police and not get_viewport().disable_3d:
		var mesh := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_cones.mesh = mesh
	else:
		_cones.mesh = null


func _player_awareness(player: Node3D, space: PhysicsDirectSpaceState3D) -> void:
	var peer := player.get_multiplayer_authority()
	var scores: Dictionary = _suspicion.get(peer,{})
	var visible := {}
	var questions: Array[NodePath] = []
	var masked: bool = world.crime.masked(peer)
	if masked:
		for notice in gadgets.noticed(player,space):
			var eye: Node3D = notice[0]
			var seen_by := eye.get_instance_id()
			if world.crime.wanted(peer)>0:
				world.crime.spot(peer,player.global_position)
				continue
			visible[seen_by] = true
			var grown := float(scores.get(seen_by,{}).get("value",0.0))+float(notice[1])
			if grown>=1.0:
				world.crime.alarm(peer,player.global_position)
				scores.erase(seen_by)
				continue
			scores[seen_by] = {"value":grown,"at":eye.global_position+Vector3.UP*2.0,"suspect":player.global_position-Vector3.UP*0.85,"seen":true,"camera":true,"guest":false,"hold_until":world.clock.seconds()+1.6}
		for source in vision_sources:
			if source.kind=="sensor":
				continue
			var actor: Node3D = source.body
			var camera: bool = source.kind=="camera"
			var eyes := actor.global_position
			var target := player.global_position+Vector3.UP*(0.36 if camera else 0.1)
			var exclude: Array[RID] = [player.get_rid()]
			var guest: bool = source.kind=="guest"
			if guest:
				eyes.y += 0.62
			elif not camera:
				eyes.y += 1.12 if source.kind=="patrol" else 1.39
				exclude.append(actor.get_rid())
			var vertical_limit := maxf(2.7,float(actor.get_meta("mount_height"))-0.25) if camera else 2.7
			var reach: float = source.reach if camera or guest else minf(source.reach,world.lighting.sight_limit(actor,peer))
			if not Vision.sees(eyes,-actor.global_basis.z,target,reach,space,exclude,vertical_limit):
				continue
			if world.crime.wanted(peer)>0 or (not camera and not guest and (source.kind!="civilian" or actor is Citizen and actor.civilian_sidearm!=&"")):
				if camera or guest:
					world.crime.spot(peer,player.global_position)
				else:
					world.population.vision_alert(actor,peer,player.global_position)
				continue
			var id := actor.get_instance_id()
			visible[id] = true
			var progress := minf(1.0,float(scores.get(id,{}).get("value",0.0))+0.14)
			if progress>=1.0 and (camera or guest):
				world.crime.alarm(peer,player.global_position)
				scores.erase(id)
				continue
			scores[id] = {"value":progress,"at":actor.global_position,
				"suspect":player.global_position-Vector3.UP*0.85,"seen":true,"camera":camera,"guest":guest,"hold_until":world.clock.seconds()+3.4}
			if progress>=1.0:
				world.population.vision_alert(actor,peer,player.global_position)
	for id in scores.keys():
		var watch: Dictionary = scores[id]
		var source := instance_from_id(id) as Node3D
		var camera: bool = watch.get("camera",false)
		var reported: bool = (camera or watch.get("guest",false)) and world.crime.wanted(peer)>0
		if not masked or reported or not is_instance_valid(source) or not _can_watch(source) or (camera and not _device_active(source)):
			scores.erase(id)
			continue
		var actor := source as Citizen
		if not visible.has(id):
			if world.clock.seconds() >= float(watch.get("hold_until",0.0)):
				watch.value -= 0.035
			if watch.get("seen",false) and actor and actor.call_progress<0.0 and actor.defense_peer==0:
				_start_search(actor,watch.suspect,"Sucht nach dem Verdächtigen")
			watch.seen = false
		if watch.value<=0.0 or (actor and actor.call_progress>=0.0):
			scores.erase(id)
	_suspicion[peer] = scores
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
		if actor.health>0 and actor.heard_until>world.clock.seconds() and actor.global_position.distance_squared_to(player.global_position)<28.0*28.0:
			questions.append(world.population.get_path_to(actor))
	_send_awareness(peer,questions)


func _can_watch(source: Node) -> bool:
	var actor := source as Citizen
	return not actor or actor.health>0 and actor.ko==0 and not actor.is_injured()


func _send_awareness(peer: int, questions: Array[NodePath]) -> void:
	_questions[peer] = questions
	var warning: Array[Dictionary] = []
	for watch: Dictionary in _suspicion.get(peer,{}).values():
		warning.append({"at":watch.at,"value":watch.value,"calling":false,"camera":watch.get("camera",false)})
	for call in world.crime.calling_cues(peer):
		warning.append(call)
	if peer==multiplayer.get_unique_id():
		_awareness(warning,questions)
	elif not multiplayer.get_peers().is_empty():
		_awareness.rpc_id(peer,warning,questions)


## Zeuge ausgeschaltet: Seine Anzeige verschwindet sofort, nicht erst mit dem nächsten Durchgang (nur Host).
func watcher_down(actor: Node) -> void:
	var id := actor.get_instance_id()
	var path: NodePath = world.population.get_path_to(actor)
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var questions: Array[NodePath] = _questions.get(peer,[] as Array[NodePath])
		var known: bool = _suspicion.get(peer,{}).erase(id)
		known = world.crime.drop_call(peer,id) or known
		if path in questions:
			questions.erase(path)
			known = true
		if known:
			_send_awareness(peer,questions)


@rpc("authority","call_remote","unreliable_ordered")
func _awareness(warning: Array[Dictionary], questions: Array[NodePath]) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.hud:
		player.hud.witness_cues = warning
		player.hud.hearing_cues.clear()
		for path in questions:
			var actor: Node3D = world.population.get_node_or_null(path)
			if is_instance_valid(actor):
				player.hud.hearing_cues.append(actor)
		player.hud.queue_redraw()


func hear(at: Vector3, radius: float, source_peer := 0) -> void:
	if not multiplayer.is_server() or (source_peer>0 and not world.crime.masked(source_peer)):
		return
	gadgets.heard(at,radius,source_peer)
	var now: float = world.clock.seconds()
	var space := get_world_3d().direct_space_state
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
		if is_subdued(actor) or actor.has_meta("cashier") or actor.has_meta("casino_owner") or actor.health<=0 or actor.uniform or actor.call_progress>=0.0 or is_instance_valid(actor.seated_car):
			continue
		var ears := actor.global_position+Vector3.UP*1.35
		var distance := ears.distance_to(at)
		if distance>radius or absf(ears.y-at.y)>1.65:
			continue
		if radius<=8.0 and distance>radius*0.48 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(ears,at,1)).is_empty():
			continue
		if actor.heard_until>now and (actor.search_origin=="Sucht nach dem Verdächtigen" or actor.heard_at.distance_squared_to(at)<2.5*2.5):
			continue
		if actor is BankGuard or actor.panic_until>now:
			continue
		_start_search(actor,Vector3(at.x,actor.global_position.y,at.z),"Untersucht ein Geräusch")


func _start_search(actor: Citizen, at: Vector3, activity: String) -> void:
	var path: NodePath = world.population.get_path_to(actor)
	var deadline: float = world.clock.seconds()+45.0
	_heard(path,at,deadline,activity)
	if not multiplayer.get_peers().is_empty():
		_heard.rpc(path,at,deadline,activity)


@rpc("authority","call_remote","reliable")
func _heard(path: NodePath, at: Vector3, until: float, activity: String) -> void:
	var actor := world.population.get_node_or_null(path) as Citizen
	if actor:
		actor.heard_at = at
		actor.heard_until = until
		actor.search_started = -1.0
		actor.search_origin = activity
		actor.navigation.clear()
		actor.resting = false


func footfall(loud: bool) -> void:
	if world.stims.on(&"stim_quiet"):
		return
	if multiplayer.is_server():
		_footfall(multiplayer.get_unique_id(),loud)
	elif loud:
		_request_footfall.rpc_id(1,loud)


@rpc("any_peer","call_remote","unreliable")
func _request_footfall(loud: bool) -> void:
	if multiplayer.is_server():
		_footfall(multiplayer.get_remote_sender_id(),loud)


func _footfall(peer: int, loud: bool) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
	var now: float = world.clock.seconds()
	if not player or player.car_pose>0.03 or now<float(_footfalls.get(peer,0.0)):
		return
	_footfalls[peer] = now+0.38
	hear(player.global_position,7.0 if loud else 2.8,peer)


func _record_vision(source: Node3D, at: Vector3, reach: float, kind: String, local: Node3D,
		allow: bool, space: PhysicsDirectSpaceState3D, vertices: PackedVector3Array) -> void:
	if kind in ["police","patrol","civilian"]:
		reach = world.lighting.cone_reach(source,reach)
	var hunting := _escaping and kind in ["police","patrol"]
	var drawn := 48.0 if hunting else 28.0
	var visible_here := local!=null and local.global_position.distance_squared_to(at)<drawn*drawn
	var exclude: Array[RID] = []
	if source is CollisionObject3D:
		exclude.append(source.get_rid())
	var path := PackedVector3Array()
	if allow and reach>0.0:
		path = Vision.outline(at,-source.global_basis.z,reach,space if visible_here else null,exclude)
	var seen := hunting or kind=="camera" or (not allow and kind in ["police","patrol"])
	if allow and local and not seen and local.global_position.distance_squared_to(at)<80.0*80.0:
		var eye: Vector3 = local.tracer_eye_origin()
		var camera := get_viewport().get_camera_3d()
		for height in [1.32,0.84]:
			var target := at+Vector3.UP*float(height)
			if camera and camera.is_position_in_frustum(target) and Vision._sight_ray(eye,target,space,exclude).is_empty():
				seen = true
				break
	vision_sources.append({"seen":seen,"body":source,"at":at,"kind":kind,"reach":reach,"path":path})
	if visible_here and not get_viewport().disable_3d:
		for i in range(1,path.size()-1):
			vertices.append(to_local(path[0]))
			vertices.append(to_local(path[i]))
			vertices.append(to_local(path[i+1]))


func vacate_home(site: Node3D) -> void:
	_stash_alerts.erase(site.name)
	_remove_security(site)
	for id in _staff.keys():
		var actor: Citizen = _staff[id]
		if actor.get_meta("staff_site") != site:
			continue
		actor.hide()
		actor.collision_layer = 0
		actor.collision_mask = 0
		actor.queue_free()
		_staff.erase(id)
		_staff_memory.erase(id)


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
		if _laser_detects(player,floor_data):
			_alarms[key] = now+13.0
			world.crime.alarm(id,player.global_position)


func _laser_detects(player: CharacterBody3D, floor_data: Dictionary) -> bool:
	var laser: Node3D = floor_data.laser
	if laser and _device_active(laser):
		var local := laser.to_local(player.global_position)
		return absf(local.x)<float(laser.get_meta("half_span")) and absf(local.y)<0.68 and absf(local.z)<0.72
	return false


func _device(equipment: Node3D, site: Node3D, floor_index: int, slot: int, at: Vector3, kind: String) -> void:
	var action := StringName("security_cut_%s_%d_%d" % [site.name,floor_index,slot])
	var cable := Props.area(equipment,Vector3(0.42,0.42,0.56) if kind=="camera" else Vector3(0.34,0.32,0.32),at,action)
	equipment.set_meta("action",action)
	_devices[action] = {"equipment":equipment,"cable":cable,"kind":kind,"site":site,"floor":floor_index}
	if kind=="camera":
		var target := StaticBody3D.new()
		target.collision_layer = 16
		target.collision_mask = 0
		target.set_meta("security_camera",action)
		equipment.add_child(target)
		Props.solid_box(target,Vector3(0.25,0.22,0.46),Vector3.ZERO)
		_devices[action].shot_target = target
	var until: float = _disabled.get(action,0.0)
	if until>0.0:
		equipment.set_meta("quiet_camera_restore",true)
		_apply_disable(action,until)
		equipment.remove_meta("quiet_camera_restore")


func damage_camera(target: Node3D) -> bool:
	if not multiplayer.is_server() or not target or not target.has_meta("security_camera"):
		return false
	var action: StringName = target.get_meta("security_camera")
	if is_inf(float(_disabled.get(action,0.0))) or not _devices.has(action):
		return false
	_disable_device(action,INF)
	return true


func broken_cameras() -> Array:
	return _disabled.keys().filter(func(action): return is_inf(float(_disabled[action])))


func restore_broken_cameras(actions: Array) -> void:
	for action in actions:
		_apply_disable(StringName(action),INF)


func _device_active(equipment: Node3D) -> bool:
	var action: StringName = equipment.get_meta("action",&"")
	if _disabled.has(action):
		return false
	# Ohne Strom ist alles tot. Nur der Stolperdraht braucht keinen.
	var data: Dictionary = _devices.get(action,{})
	return data.is_empty() or data.kind=="tripwire" or not is_instance_valid(data.site) or not world.power.out.has(String(data.site.name))


func device_prompt(action: StringName) -> String:
	var data: Dictionary = _devices.get(action,{})
	if data.is_empty():
		return ""
	if _disabled.has(action):
		if data.has("gadget") and is_inf(float(_disabled[action])):
			return gadgets.prompt(data,true)
		return "Kamera zerstört" if is_inf(float(_disabled[action])) else "Kabel getrennt"
	if not world.crime.masked(multiplayer.get_unique_id()):
		return "Maske zum Manipulieren aufsetzen"
	if data.has("gadget"):
		return gadgets.prompt(data,false)
	return "Kamera austricksen" if data.kind=="camera" else "Laser umlenken"


func begin_timed(action: StringName) -> void:
	if multiplayer.is_server():
		_start_timed(multiplayer.get_unique_id(),action)
	else:
		_request_timed.rpc_id(1,action)


@rpc("any_peer","call_remote","reliable")
func _request_timed(action: StringName) -> void:
	if multiplayer.is_server():
		_start_timed(multiplayer.get_remote_sender_id(),action)


func _operation_target(peer: int, action: StringName) -> Node3D:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03:
		return null
	if _devices.has(action):
		if not world.crime.masked(peer):
			return null
		var cable: Node3D = _devices[action].cable if is_instance_valid(_devices[action].cable) else null
		if not cable or _disabled.has(action):
			return null
		for end in [cable,_devices[action].get("other")]:
			if is_instance_valid(end) and player.global_position.distance_squared_to(end.global_position)<3.7*3.7:
				return end
		return null
	return _valid_fixture(peer,action)


func _start_timed(peer: int, action: StringName) -> void:
	var target := _operation_target(peer,action)
	if not target or _operations.has(peer):
		return
	var kind: String = "wire" if _devices.has(action) else target.kind
	if kind not in ["wire","closet","cabinet","drawer","safe"] or (kind!="wire" and (target.opened or is_locked(target))):
		return
	var start: float = world.clock.seconds()
	if kind=="wire":
		# Jedes Gerät hat sein eigenes Minispiel (security_games). Der Host merkt sich nur, wer woran arbeitet.
		_operations[peer] = {"action":action,"kind":"game","since":start,"until":start+75.0}
		if peer==multiplayer.get_unique_id():
			gadgets.open_game(action)
		else:
			gadgets.open_game.rpc_id(peer,action)
		return
	var duration := 1.15
	_operations[peer] = {"action":action,"kind":kind,"until":start+duration}
	if peer==multiplayer.get_unique_id():
		_timed_panel(kind,start,duration)
	else:
		_timed_panel.rpc_id(peer,kind,start,duration)


@rpc("authority","call_remote","reliable")
func _timed_panel(kind: String, start: float, duration: float) -> void:
	world.lock_dialog.begin_timed(kind,start,duration)
	world._show_panel(world.lock_dialog)


func _tick_operations() -> void:
	var now: float = world.clock.seconds()
	for peer in _operations.keys():
		var job: Dictionary = _operations[peer]
		if job.kind=="game":
			if now>=float(job.until) or not _operation_target(peer,job.action):
				_cancel(peer)
			continue
		if now<float(job.until):
			continue
		var target := _operation_target(peer,job.action)
		if target:
			world.field_site.interiors.use(peer,job.action,false,false,true)
		_cancel(peer)


func _disable_device(action: StringName, until: float) -> void:
	_apply_disable(action,until)
	if not multiplayer.get_peers().is_empty():
		_apply_disable.rpc(action,until)


@rpc("authority","call_remote","reliable")
func _apply_disable(action: StringName, until: float) -> void:
	if until>0.0:
		_disabled[action] = until
		if is_inf(until):
			_repair_jobs.erase(action)
	else:
		_disabled.erase(action)
		_repair_jobs.erase(action)
	var data: Dictionary = _devices.get(action,{})
	if data.is_empty() or not is_instance_valid(data.equipment):
		return
	if data.has("gadget"):
		gadgets.switched(data,until)
	elif data.kind=="laser":
		data.equipment.get_meta("beam").visible = until<=0.0
	elif is_inf(until):
		var camera: Node3D = data.equipment
		var glass: MeshInstance3D = camera.get_meta("lens_mesh")
		glass.hide()
		camera.rotation.x = -0.75
		data.shot_target.set_deferred("collision_layer",0)
		if camera.is_inside_tree() and not camera.has_meta("quiet_camera_restore"):
			preload("res://field_audio.gd").play_at(self,&"glass",camera.global_position,14.0,-15.0)


func _find_repairs() -> void:
	var now: float = world.clock.seconds()
	for action in _disabled.keys():
		if is_inf(float(_disabled[action])):
			continue
		if now>=float(_disabled[action]):
			_disable_device(action,0.0)
			_repair_jobs.erase(action)
			continue
		var data: Dictionary = _devices.get(action,{})
		var current: Dictionary = _repair_jobs.get(action,{})
		if not current.is_empty():
			var assigned: Citizen = current.actor if is_instance_valid(current.actor) else null
			if assigned and assigned.health>0:
				continue
			_repair_jobs.erase(action)
		if data.is_empty() or not is_instance_valid(data.cable):
			continue
		var at: Vector3 = data.cable.global_position
		for actor: Citizen in get_tree().get_nodes_in_group("county_actor"):
			if actor is BankGuard or is_subdued(actor) or actor.has_meta("cashier") or actor.has_meta("casino_owner") or actor.health<=0 or actor.uniform or actor.resting or actor.call_progress>=0.0 or actor.has_meta("device_repair") or is_instance_valid(actor.seated_car) or absf(actor.global_position.y+1.0-at.y)>1.65:
				continue
			var eyes := actor.global_position+Vector3.UP*1.38
			var excluded: Array[RID] = [actor.get_rid()]
			if Vision.sees(eyes,-actor.global_basis.z,at,11.0,get_world_3d().direct_space_state,excluded):
				var path: NodePath = world.population.get_path_to(actor)
				_assign_repair(action,path)
				if not multiplayer.get_peers().is_empty():
					_assign_repair.rpc(action,path)
				break


@rpc("authority","call_remote","reliable")
func _assign_repair(action: StringName, path: NodePath) -> void:
	var actor := world.population.get_node_or_null(path) as Citizen
	if actor:
		actor.set_meta("device_repair",action)
		_repair_jobs[action] = {"actor":actor,"finish":-1.0}


func repair_device(actor: Citizen, delta: float) -> bool:
	var action: StringName = actor.get_meta("device_repair",&"")
	if action==&"":
		return false
	var data: Dictionary = _devices.get(action,{})
	var job: Dictionary = _repair_jobs.get(action,{})
	if job.is_empty() or not _disabled.has(action) or data.is_empty() or not is_instance_valid(data.cable) or actor.health<=0:
		actor.remove_meta("device_repair")
		_repair_jobs.erase(action)
		return false
	var at: Vector3 = data.cable.global_position
	var foot := Vector3(at.x,data.site.global_position.y+data.site.floor_height(data.floor),at.z)
	var motion := Vector3.ZERO
	var now: float = world.clock.seconds()
	if actor.global_position.distance_squared_to(foot)>1.2*1.2:
		motion = world.population._follow_building_route(actor,foot,1.9,delta,now)
	elif float(job.finish)<0.0:
		job.finish = now+2.2
	elif multiplayer.is_server() and now>=float(job.finish):
		_disable_device(action,0.0)
		_repair_jobs.erase(action)
		actor.remove_meta("device_repair")
		return false
	actor.pose(delta,motion,"Repariert Sicherheitstechnik",false)
	return true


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


func begin_car(peer: int, car: Node3D, ignition: bool) -> void:
	if not multiplayer.is_server() or _locks.has(peer) or _operations.has(peer):
		return
	var job := {"car":car,"action":&"ignition" if ignition else &"door","stage":0,"total":2,"width":0.12,"start":world.clock.seconds()}
	if not _car_valid(peer,job):
		return
	_locks[peer] = job
	if ignition:
		_alert_stash_for_hotwire(peer,car)
		var order := [0,1,2,3]
		order.shuffle()
		job.order = order
		job.matched = []
		if peer==multiplayer.get_unique_id():
			_open_cables(order)
		else:
			_open_cables.rpc_id(peer,order)
	else:
		_next_lock_stage(peer,false)


func _check_stash_intruders() -> void:
	var now: float = world.clock.seconds()
	for player in world.players.get_children():
		if player.health <= 0 or player.car_pose > 0.03:
			continue
		var site: Node3D = world.city.nearest_building(player.global_position,2.0)
		if not site or site.player_owned_layout or not site.has_meta("stash_tier"):
			continue
		var local: Vector3 = site.to_local(player.global_position)
		var ceiling: float = site.floor_height(site.storeys)+site.STOREY
		if local.y < 0.0 or local.y >= ceiling or not site.inside_footprint(player.global_position,-0.16):
			continue
		var alert: Dictionary = _stash_alerts.get(site.name,{})
		if float(alert.get("until",0.0)) < now+10.0:
			_publish_stash_alert(site.name,int(str(player.name)),now+45.0)


func _alert_stash_for_hotwire(peer: int, car: Node3D) -> void:
	# get_meta() meldet auch mit null als Vorgabe einen Fehler, wenn der Eintrag fehlt.
	var site := car.get_meta("stash_site") as Node3D if car.has_meta("stash_site") else null
	if not is_instance_valid(site) or site.player_owned_layout:
		return
	_publish_stash_alert(site.name,peer,world.clock.seconds()+45.0)


func _publish_stash_alert(site_name: StringName, peer: int, until: float) -> void:
	_set_stash_alert(site_name,peer,until)
	if not multiplayer.get_peers().is_empty():
		_set_stash_alert.rpc(site_name,peer,until)


@rpc("authority","call_remote","reliable")
func _set_stash_alert(site_name: StringName, peer: int, until: float) -> void:
	_stash_alerts[site_name] = {"peer":peer,"until":until}
	for actor: Citizen in _staff.values():
		var site: Node3D = actor.get_meta("staff_site")
		if actor.has_meta("stash_guard") and actor.health>0 and site.name==site_name and actor.defense_peer!=peer:
			world.population._receive_civilian_defense(world.population.get_path_to(actor),peer,until)


func _car_valid(peer: int, job: Dictionary) -> bool:
	if is_instance_valid(job.car) and job.car.has_meta("county_taxi"):
		return false
	var player: Node = world.players.get_node_or_null(str(peer))
	if not player or player.health<=0 or not is_instance_valid(job.car) or job.car.wrecked:
		return false
	var car = job.car
	if job.action==&"ignition":
		return car.driver_id==peer and car.needs_hotwire and not car.engine_on and not car.hood_open and car._can_run()
	return world.field_site.occupied_car(peer)==null and car.needs_pick() and player.car_pose<0.03 and player.global_position.distance_to(car.door_position())<=3.2


func _check_car_jobs() -> void:
	for peer in _locks.keys():
		var job: Dictionary = _locks[peer]
		if job.has("car"):
			if not _car_valid(peer,job):
				_cancel(peer)
			elif world.clock.seconds()-job.start>(35.0 if job.has("order") else 12.0):
				_car_failed(peer,job.car)


func _car_failed(peer: int, car: Node3D) -> void:
	trigger_car_alarm(peer,car.global_position)
	_cancel(peer)


func trigger_car_alarm(peer: int, at: Vector3) -> void:
	world.crime.vehicle_alarm(peer,at)
	_car_sound(at)
	if not multiplayer.get_peers().is_empty():
		_car_sound.rpc(at)


@rpc("authority","call_remote","reliable")
func _car_sound(at: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	add_child(sound)
	sound.global_position = at
	sound.stream = preload("res://field_audio.gd").track(&"siren")
	sound.bus = &"Effects"
	sound.max_distance = 65
	sound.pitch_scale = 1.45
	sound.play()
	get_tree().create_timer(4.0).timeout.connect(sound.queue_free)


@rpc("authority","call_remote","reliable")
func _open_cables(order: Array) -> void:
	world.cables.begin(order)
	world._show_panel(world.cables)


func connect_wire(left: int, right: int) -> void:
	if multiplayer.is_server():
		_wire(multiplayer.get_unique_id(),left,right)
	else:
		_request_wire.rpc_id(1,left,right)


@rpc("any_peer","call_remote","reliable")
func _request_wire(left: int, right: int) -> void:
	if multiplayer.is_server():
		_wire(multiplayer.get_remote_sender_id(),left,right)


func _wire(peer: int,left: int,right: int) -> void:
	var job: Dictionary = _locks.get(peer,{})
	if not job.has("order") or right<0 or right>=4 or left in job.matched:
		return
	if not _car_valid(peer,job):
		_cancel(peer)
		return
	if job.order[right]!=left or world.clock.seconds()-job.start>35.0:
		_car_failed(peer,job.car)
		return
	job.matched.append(left)
	if peer==multiplayer.get_unique_id():
		_wire_done(left,right)
	else:
		_wire_done.rpc_id(peer,left,right)
	if job.matched.size()==4:
		_alert_stash_for_hotwire(peer,job.car)
		job.car.needs_hotwire = false
		job.car.engine_on = true
		job.car._refresh_dashboard()
		job.car._publish_state()
		_cancel(peer)


@rpc("authority","call_remote","reliable")
func _wire_done(left: int,right: int) -> void:
	world.cables.accept(left,right)


func lock_phase(now: float, start: float) -> float:
	return fposmod(maxf(0.0,now-start),LOCK_PERIOD)/LOCK_PERIOD


func _next_lock_stage(peer: int, failed: bool) -> void:
	var job: Dictionary = _locks[peer]
	job.start = world.clock.seconds()+0.18
	job.center = 0.26+float(posmod(hash([job.action,job.stage]),45))*0.01
	if peer == multiplayer.get_unique_id():
		_lock_stage(job.stage,job.total,job.start,job.center,job.width,failed,job.has("car"))
	else:
		_lock_stage.rpc_id(peer,job.stage,job.total,job.start,job.center,job.width,failed,job.has("car"))


@rpc("authority","call_remote","reliable")
func _lock_stage(stage: int, total: int, start: float, center: float, width: float, failed: bool, vehicle := false) -> void:
	world.lock_dialog.begin(stage,total,start,center,width,failed)
	world.lock_dialog.vehicle_lock = vehicle
	if vehicle:
		world.lock_dialog._title.text = "Autotür knacken"
	world._show_panel(world.lock_dialog)


func tap_lock() -> void:
	preload("res://field_audio.gd").play_effect(self,&"lockpick",-14.0)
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
	if job.has("car"):
		if job.has("order"):
			return
		if not _car_valid(peer,job):
			_cancel(peer)
			return
		var elapsed: float = world.clock.seconds()-job.start
		if elapsed>12.0 or absf(lock_phase(world.clock.seconds(),job.start)-float(job.center))>job.width+0.025:
			_car_failed(peer,job.car)
		elif job.stage+1<job.total:
			job.stage += 1
			_next_lock_stage(peer,false)
		else:
			job.car.engine_on = false
			job.car.needs_hotwire = true
			job.car.take_driver_seat(peer)
			_cancel(peer)
		return
	var fixture := _valid_fixture(peer,job.action)
	var now: float = world.clock.seconds()
	if not fixture or now-job.start>12.0:
		_cancel(peer)
		return
	hear(fixture.global_position+Vector3.UP*0.72,3.8,peer)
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
	if fixture.kind in ["closet","safe"]:
		_locks.erase(peer)
		_start_timed(peer,job.action)
	else:
		world.field_site.interiors.use(peer,job.action,false,false,true)
		_cancel(peer)


@rpc("authority","call_remote","reliable")
func _unlocked(action: StringName) -> void:
	_opened[action] = true


func cancel_lock() -> void:
	if world._active_panel in [world.lock_dialog,world.cables]:
		world._show_panel(null)
	if multiplayer.is_server():
		_cancel(multiplayer.get_unique_id())
	else:
		_request_cancel.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_cancel() -> void:
	if multiplayer.is_server():
		_cancel(multiplayer.get_remote_sender_id())


func _cancel(peer: int) -> void:
	_locks.erase(peer)
	_operations.erase(peer)
	if peer == multiplayer.get_unique_id():
		_hide_lock()
	else:
		_hide_lock.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _hide_lock() -> void:
	gadgets.close_game()
	if world._active_panel in [world.lock_dialog,world.cables]:
		world._show_panel(null)


func reset_session() -> void:
	gadgets.reset_session()
	_suspicion.clear()
	_questions.clear()
	_footfalls.clear()
	for site in _test_profiles:
		if is_instance_valid(site):
			site.profile.difficulty = _test_profiles[site]
	_test_profiles.clear()
	_staff_memory.clear()
	_stash_guards_ready = false
	_stash_alerts.clear()
	_stash_next_shot.clear()
	_register_jobs.clear()
	_register_display.clear()
	empty_registers.clear()
	local_intimidation_target = null
	subdued_until.clear()
	_guard_clocks.clear()
	bank_records.clear()
	for actor in _staff.values():
		actor.queue_free()
	_staff.clear()
	_kept.clear()
	_staff_gone.clear()
	for site in _installed.keys():
		_remove_security(site)
	_locks.clear()
	_opened.clear()
	_alarms.clear()
	_disabled.clear()
	_devices.clear()
	_repair_jobs.clear()
	_operations.clear()

func _counter_forward(site: Node3D) -> Vector3:
	return site.global_basis.z.normalized() * (-1.0 if site.get_meta("kind")=="market" else 1.0)


func _threatens_cashier(player: CharacterBody3D, actor: Citizen) -> bool:
	if not player.has_drawn_firearm() or not world.crime.masked(player.get_multiplayer_authority()):
		return false
	var site: Node3D = actor.get_meta("staff_site")
	var offset := player.global_position-actor.global_position
	var depth := offset.dot(_counter_forward(site))
	if depth<1.38 or depth>4.6 or absf(offset.dot(site.global_basis.x))>1.8:
		return false
	var eyes: Vector3 = player.tracer_eye_origin()
	var face := actor.global_position+Vector3.UP*1.50
	if absf(eyes.y-face.y)>1.15 or player.gaze().dot(eyes.direction_to(face))<0.88:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eyes,face,1|Citizen.ACTOR_LAYER,[player.get_rid(),actor.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _inside_cashier_building(shop: Node3D, at: Vector3) -> bool:
	var height := shop.to_local(at).y
	return shop.inside_footprint(at,0.0) and height>=-0.1 and height<shop.ground_height+shop.storeys*shop.STOREY


func _check_registers() -> void:
	var now: float = world.clock.seconds()
	for actor: Citizen in _staff.values():
		if not actor.has_meta("cashier"):
			continue
		var id := String(actor.name)
		var shop: Node3D = actor.get_meta("staff_site")
		var job: Dictionary = _register_jobs.get(id,{})
		if not job.is_empty():
			var packer := world.players.get_node_or_null(str(job.peer)) as CharacterBody3D
			if not packer or not _inside_cashier_building(shop,packer.global_position) or actor.health<=0:
				_register_jobs.erase(id)
				job = {}
		if job.is_empty():
			var robber: CharacterBody3D
			if actor.health>0 and not is_subdued(actor):
				for player in world.players.get_children():
					if _inside_cashier_building(shop,player.global_position) and _threatens_cashier(player,actor):
						robber = player
						break
			if not robber:
				_publish_register(id,-1)
				continue
			if shop.get_meta("kind")=="bank":
				_drop_bank_note(shop)
				_publish_register(id,0)
				continue
			if actor.civilian_sidearm!=&"":
				if actor.defense_peer==0:
					world.population.vision_alert(actor,robber.get_multiplayer_authority(),robber.global_position)
				continue
			if empty_registers.has(id):
				_publish_register(id,0)
				continue
			job = {"peer":robber.get_multiplayer_authority(),"until":now+CASHIER_SECONDS}
			_register_jobs[id] = job
		var remaining := ceili(float(job.until)-now)
		if remaining>0:
			_publish_register(id,remaining)
			continue
		empty_registers[id] = true
		_register_jobs.erase(id)
		_publish_register(id,0)
		var site: Node3D = actor.get_meta("staff_site")
		var at: Vector3 = site.to_global(site.get_meta("cashier_station"))
		at += _counter_forward(site)*1.12-site.global_basis.x*0.52+Vector3.UP*1.17
		world.field_site.spawn_collectible(&"cash_bundle",1,{},at)


func register_warning_shot(shooter: CharacterBody3D, origin: Vector3, ends: PackedVector3Array) -> void:
	for id in _register_jobs:
		var actor: Citizen = _staff.get(id)
		if not is_instance_valid(actor) or actor.health<=0 or not _threatens_cashier(shooter,actor):
			continue
		var chest := actor.global_position+Vector3.UP*1.26
		for end in ends:
			if origin.distance_squared_to(end)<0.01:
				continue
			var nearest := Geometry3D.get_closest_point_to_segment(chest,origin,end)
			if nearest.distance_squared_to(chest)<=1.15*1.15 and origin.distance_to(nearest)>1.0:
				_register_jobs[id].until -= WARNING_BONUS
				break


func _publish_register(id: String, seconds: int) -> void:
	if _register_display.get(id,-1)==seconds:
		return
	_register_status(id,seconds)
	if not multiplayer.get_peers().is_empty():
		_register_status.rpc(id,seconds)


@rpc("authority","call_remote","reliable")
func _register_status(id: String, seconds: int) -> void:
	if seconds<0:
		_register_display.erase(id)
	else:
		_register_display[id] = seconds


func _pose_cashier(actor: Citizen, delta: float) -> void:
	if world.population.react_with_sidearm(actor,delta):
		return
	var id := String(actor.name)
	var seconds: int = _register_display.get(id,-1)
	var activity := "An der Kasse"
	if seconds==0 or empty_registers.has(id):
		activity = "Tresornotiz ausgehändigt" if actor.get_meta("staff_site").get_meta("kind")=="bank" else "Kasse leer"
	elif seconds>0:
		activity = "Packt das Geld zusammen · %d s" % seconds
	actor.pose(delta,Vector3.ZERO,activity,false,false,seconds>=0 and actor.health>0)

func _intimidation_target(player: CharacterBody3D) -> Citizen:
	if not player or player.health<=0 or player.car_pose>.03 or not world.crime.masked(player.get_multiplayer_authority()):
		return null
	var shop: Node3D = world.city.nearest_building(player.global_position,4.0)
	var in_shop: bool = shop and shop.has_meta("cashier_station") and shop.inside_footprint(player.global_position,0.0)
	if not in_shop and not _in_office(player,shop) and not player.has_drawn_firearm():
		return null
	var eyes: Vector3 = player.tracer_eye_origin()
	var ray := PhysicsRayQueryParameters3D.create(eyes,eyes+player.gaze()*5.0,1|Citizen.ACTOR_LAYER,[player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var actor := hit.get("collider") as Citizen
	if not actor or actor.health<=0 or is_instance_valid(actor.seated_car):
		return null
	if actor.has_meta("casino_owner"):
		return actor if actor.get_meta("staff_site")==shop and _in_office(player,shop) else null
	var vendor = world.market.shady_dealers.get(actor.get_meta("shady_dealer",&""))
	if is_instance_valid(vendor):
		return actor if vendor.can_trade(player) and player.has_drawn_firearm() else null
	if not in_shop or not shop.inside_footprint(actor.global_position,0.0):
		return null
	return actor


func try_intimidate(player: CharacterBody3D) -> bool:
	var target := _intimidation_target(player)
	if not target:
		return false
	if multiplayer.is_server():
		_intimidate(target,player.get_multiplayer_authority())
	else:
		_request_intimidation.rpc_id(1,get_path_to(target))
	return true


@rpc("any_peer","call_remote","reliable")
func _request_intimidation(path: NodePath) -> void:
	if multiplayer.is_server():
		var peer := multiplayer.get_remote_sender_id()
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		var target := _intimidation_target(player)
		if target and get_path_to(target)==path:
			_intimidate(target,peer)


func _intimidate(target: Citizen, peer: int) -> void:
	if not multiplayer.is_server() or not world.crime.masked(peer):
		return
	var vendor = world.market.shady_dealers.get(target.get_meta("shady_dealer",&""))
	if is_instance_valid(vendor):
		vendor._rob(peer,false)
		return
	if target.has_meta("boss"):
		return
	if target is BankGuard:
		world.population.vision_alert(target,peer,target.global_position,true)
		return
	var deadline: float = world.clock.seconds()+120.0
	var id := String(target.name)
	_subdue(id,deadline)
	if not multiplayer.get_peers().is_empty():
		_subdue.rpc(id,deadline)
	if target.has_meta("casino_owner"):
		_drop_bank_note(target.get_meta("staff_site"))
		return
	if not target.has_meta("cashier"):
		return
	var shop: Node3D = target.get_meta("staff_site")
	if shop.get_meta("kind")=="bank":
		_drop_bank_note(shop)


func _drop_bank_note(shop: Node3D) -> void:
	var key := String(shop.name)
	if not bank_records.has(key):
		bank_records[key] = {"code":"%04d" % randi_range(0,9999),"collected":false}
	var record: Dictionary = bank_records[key]
	if record.collected:
		return
	for body in world.field_site._pickups.values():
		if body.weapon_state.get("bank","")==key and String(body.item)=="vault_note_"+str(record.code):
			return
	var at := shop.to_global(shop.get_meta("note_drop"))
	world.field_site.spawn_collectible(StringName("vault_note_"+str(record.code)),1,{"bank":key},at)


@rpc("authority","call_remote","reliable")
func _subdue(id: String, deadline: float) -> void:
	subdued_until[id] = deadline


func is_subdued(actor: Node3D) -> bool:
	if actor is Citizen and (actor.ko!=0 or actor.is_injured()):
		return true
	return float(subdued_until.get(String(actor.name),-1.0))>world.clock.seconds()


func pose_subdued(actor: Citizen, delta: float) -> bool:
	if world.shove and world.shove.holds(actor,delta):
		return true
	if world.brawl and world.brawl.holds(actor):
		world.brawl.tend(actor,delta)
		return true
	if world.ordnance and world.ordnance.controls(actor,delta):
		return true
	if actor.maimed():
		# Arm ab: Er ist raus aus allem und rennt nur noch weg.
		if not world.population.flee_gunshot(actor,delta):
			actor.pose(delta,Vector3.ZERO,"Verblutet",false)
		return true
	if actor.health<=0 or not is_subdued(actor):
		return false
	if actor.ko!=0:
		actor.pose_out(delta)
		return true
	actor.armed = false
	actor.defense_peer = 0
	actor.response_look = Vector3.INF
	actor.pose(delta,Vector3.ZERO,"Eingeschüchtert",false,true)
	return true


func restock_bank(bank: Node3D) -> void:
	var vault: Node3D = bank.get_meta("bank_vault")
	var gate: Node3D = vault.get_meta("gate")
	const Bank := preload("res://bank_interior.gd")
	var lockers := bank.get_node_or_null("CasinoLockers")
	var locker_count := lockers.get_child_count() if lockers else Bank.LOCKER_COUNT
	for number in range(1,locker_count+1):
		var action := Bank.locker_action(bank,number)
		world.field_site.interiors.states.erase(action)
		_opened.erase(StringName("%s@%d" % [action,bank.room_generation()]))
		var locker := get_tree().get_first_node_in_group(action)
		if locker:
			locker.apply(0)
	bank_records.erase(String(bank.name))
	_opened.erase(_lock_key(gate,bank))
	for fixture in [gate,vault]:
		world.field_site.interiors.states.erase(fixture.action)
		fixture.apply(0)


func note_collected(body: Node3D) -> void:
	var bank: String = body.weapon_state.get("bank","")
	if bank_records.has(bank) and String(body.item)=="vault_note_"+str(bank_records[bank].code):
		bank_records[bank].collected = true


func open_keypad(vault: Node3D) -> void:
	if vault.opened:
		return
	world._show_panel(world.keypad)
	world.keypad.begin(vault.action)


func submit_vault(action: StringName, digits: String) -> void:
	if action==world.secret.ACTION:
		world.secret.enter(digits)
		return
	if multiplayer.is_server():
		_unlock_vault(multiplayer.get_unique_id(),action,digits)
	else:
		_request_vault.rpc_id(1,action,digits)


@rpc("any_peer","call_remote","reliable")
func _request_vault(action: StringName,digits: String) -> void:
	if multiplayer.is_server():
		_unlock_vault(multiplayer.get_remote_sender_id(),action,digits)


func _unlock_vault(peer: int, action: StringName,digits: String) -> void:
	var vault := _valid_fixture(peer,action)
	var result := "Maske aufsetzen und am Tresor bleiben."
	if vault and vault.kind=="vault":
		var site := owner_of(vault)
		var gate: Node3D = vault.get_meta("gate")
		var record: Dictionary = bank_records.get(String(site.name),{})
		if vault.opened:
			result = ""
		elif is_locked(gate):
			result = "Zuerst die Tresorraumtür knacken." if site.has_meta("owner_office") else "Zuerst das Gitter aufschließen."
		elif not record.get("collected",false):
			result = "Casinobesitzer einschüchtern und Notiz vom Schreibtisch nehmen." if site.has_meta("owner_office") else "Zuerst die Tresornotiz aufheben."
		elif digits!=record.code:
			result = "Falscher Code."
		else:
			world.field_site.interiors.activate(vault,peer)
			result = ""
	if peer==multiplayer.get_unique_id():
		_vault_result(action,result)
	else:
		_vault_result.rpc_id(peer,action,result)


@rpc("authority","call_remote","reliable")
func _vault_result(action: StringName, result: String) -> void:
	if world._active_panel!=world.keypad or world.keypad.target!=action:
		return
	if result.is_empty():
		world._show_panel(null)
	else:
		world.keypad.message.text = result
		world.keypad.entry.select_all()
