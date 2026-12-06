extends Node

const MASK_TIME := 1.15
const CALL_TIME := 3.2
const ABANDONED_FOR := 2880.0
const STAR_INTERVAL := 120.0

var world: Node3D
var states := {}
var robbed_until := {}
var _mask_jobs := {}
var _calls := {}
var _call_views := {}
var local_mask_started := -1.0
var _local_hud_tick := 0.0


func _state(peer: int) -> Dictionary:
	if not states.has(peer):
		states[peer] = {"masked":false,"stars":0,"traffic":false,"victims":0,"last_seen":-100.0,
			"position":Vector3.INF,"next_dispatch":0.0,"next_decay":0.0,"next_search":0.0}
	return states[peer]


func masked(peer: int) -> bool:
	return _state(peer).masked


func wanted(peer: int) -> int:
	return _state(peer).stars


func last_position(peer: int) -> Vector3:
	return _state(peer).position


func send_mask_input(held: bool) -> void:
	if held and not masked(multiplayer.get_unique_id()):
		var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
		if not player or not viable(world.city.nearest_building(player.global_position,12.0)):
			return
	local_mask_started = world.clock.seconds() if held else -1.0
	if multiplayer.is_server():
		_mask_input(multiplayer.get_unique_id(),held)
	else:
		_request_mask.rpc_id(1,held)


@rpc("any_peer","call_remote","reliable")
func _request_mask(held: bool) -> void:
	if multiplayer.is_server():
		_mask_input(multiplayer.get_remote_sender_id(),held)


func _mask_input(peer: int, held: bool) -> void:
	if not held:
		_mask_jobs.erase(peer)
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player == null or player.car_pose > 0.03:
		return
	var state := _state(peer)
	if state.masked:
		if state.stars > 0 and world.clock.seconds()-state.last_seen < 8.0:
			return
	else:
		var site: Node3D = world.city.nearest_building(player.global_position,12.0)
		if not viable(site):
			return
	_mask_jobs[peer] = {"at":player.global_position,"start":world.clock.seconds(),"on":not state.masked}


func viable(site: Node3D) -> bool:
	return is_instance_valid(site) and site.get_meta("kind","") in ["house","villa","terrace","apartment","office","hotel","market","bank","jeweler","cafe","garage","fuel"]


func can_fire(peer: int, at: Vector3) -> bool:
	var range_bounds: Rect2 = Rect2(world.field_site.RANGE_CENTER-world.field_site.RANGE_SIZE/2,world.field_site.RANGE_SIZE).grow(4.0)
	return masked(peer) or range_bounds.has_point(Vector2(at.x,at.z))


func spot(peer: int, at: Vector3) -> void:
	if multiplayer.is_server() and wanted(peer) > 0:
		var state := _state(peer)
		state.position = at
		state.last_seen = world.clock.seconds()
		if state.last_seen >= float(state.get("next_lead",0.0)) and not multiplayer.get_peers().is_empty():
			state.next_lead = state.last_seen+0.40
			_receive_lead.rpc(peer,at,state.last_seen)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_lead(peer: int, at: Vector3, time: float) -> void:
	var state := _state(peer)
	state.position = at
	state.last_seen = time


func evidence(peer: int, at: Vector3, witness: Node3D, police := false) -> void:
	if not multiplayer.is_server() or not masked(peer):
		return
	if wanted(peer)>0:
		spot(peer,at)
		return
	if police:
		_confirm(peer,at)
		return
	if not is_instance_valid(witness) or witness.health <= 0 or _calls.has(peer):
		return
	var start: float = world.clock.seconds()
	_calls[peer] = {"start":start,"actor":witness.get_instance_id(),"at":at}
	witness.call_progress = 0.0
	_publish_call(peer,start)


func alarm(peer: int, at: Vector3) -> void:
	if multiplayer.is_server() and masked(peer):
		_confirm(peer,at)


func pedestrian_hit(peer: int, at: Vector3) -> void:
	if not multiplayer.is_server() or peer <= 0 or world.players.get_node_or_null(str(peer)) == null:
		return
	var state := _state(peer)
	var newly_identified := not bool(state.traffic)
	var previous_stars := int(state.stars)
	state.traffic = true
	_confirm(peer,at)
	if newly_identified and previous_stars == state.stars:
		_publish(peer)


func killed(peer: int, was_police: bool, at: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var state := _state(peer)
	if state.stars<=0:
		return
	var escalation := 1
	if not was_police:
		state.victims += 1
		escalation = int(state.victims>=2)
		state.victims %= 2
	if escalation>0:
		_confirm(peer,at if world.clock.seconds()-state.last_seen < 4.0 else state.position,escalation)


func _confirm(peer: int, at: Vector3, escalation := 0) -> void:
	var state := _state(peer)
	if state.stars == 0:
		state.victims = 0
		state.next_decay = world.clock.seconds()+STAR_INTERVAL
	var level := clampi(state.stars+escalation,1,5)
	var changed := level != int(state.stars)
	state.stars = level
	spot(peer,at)
	if changed:
		state.next_dispatch = 0.0
		_publish(peer)
	_send_response(peer,state)


func _send_response(peer: int, state: Dictionary) -> void:
	var now: float = world.clock.seconds()
	if wanted(peer) > 0 and state.position.is_finite() and now >= float(state.next_dispatch):
		state.next_dispatch = now+2.0
		world.population.ensure_pursuit(peer,state.stars,state.position)


func mark_robbed(peer: int, site: Node3D) -> void:
	if not multiplayer.is_server() or not masked(peer) or not viable(site) or remaining(site)>0.0:
		return
	var id := String(site.name)
	var until: float = world.clock.minutes+ABANDONED_FOR
	_robbed(id,until)
	if not multiplayer.get_peers().is_empty():
		_robbed.rpc(id,until)


@rpc("authority","call_remote","reliable")
func _robbed(id: String, until: float) -> void:
	if until > 0.0:
		robbed_until[id] = until
	else:
		robbed_until.erase(id)
		var site := world.city.get_node_or_null(NodePath(id)) as Node3D
		if site:
			site.mark_for_refurbishment()


func remaining(site: Node3D) -> float:
	return maxf(0.0,float(robbed_until.get(String(site.name),0.0))-world.clock.minutes) if is_instance_valid(site) else 0.0


func timer_text(site: Node3D) -> String:
	var time := ceili(remaining(site))
	return "Ausgeraubt · %02dh %02dm" % [time/60,time%60]


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	if multiplayer.is_server():
		_tick_host()
	_local_hud_tick -= delta
	if _local_hud_tick > 0.0:
		return
	_local_hud_tick = 0.08
	var peer := multiplayer.get_unique_id()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and player.hud:
		var now: float = world.clock.seconds()
		var progress := clampf((now-local_mask_started)/MASK_TIME,0.0,1.0) if local_mask_started >= 0.0 else -1.0
		var call: float = _call_views.get(peer,-1.0)
		player.hud.crime_display(masked(peer),wanted(peer),progress if progress<1.0 else -1.0,
			clampf((now-call)/CALL_TIME,0.0,1.0) if call>=0.0 else -1.0)


func _tick_host() -> void:
	var now: float = world.clock.seconds()
	for peer in _mask_jobs.keys():
		var job: Dictionary = _mask_jobs[peer]
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if player == null or player.health <= 0 or player.car_pose > 0.03 or player.global_position.distance_to(job.at)>1.65:
			_mask_jobs.erase(peer)
		elif now-job.start >= MASK_TIME:
			_mask_jobs.erase(peer)
			var state := _state(peer)
			if job.on or state.stars == 0 or now-state.last_seen >= 8.0:
				state.masked = job.on
				_publish(peer)
	for peer in _calls.keys():
		var call: Dictionary = _calls[peer]
		var actor := instance_from_id(call.actor) as Node3D
		if not is_instance_valid(actor) or actor.health <= 0 or not masked(peer):
			_calls.erase(peer)
			_publish_call(peer,-1.0)
			var state := _state(peer)
			if state.stars == 0:
				state.victims = 0
			if is_instance_valid(actor):
				actor.call_progress = -1.0
		elif now-call.start >= CALL_TIME:
			_calls.erase(peer)
			_publish_call(peer,-1.0)
			actor.call_progress = -1.0
			_confirm(peer,call.at)
		else:
			actor.call_progress = (now-call.start)/CALL_TIME
	for peer in states.keys():
		var state: Dictionary = states[peer]
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if state.stars<=0:
			continue
		var before := int(state.stars)
		if player == null or player.health <= 0:
			state.stars = 0
		elif now>=float(state.next_decay):
			var ticks := 1+floori((now-float(state.next_decay))/STAR_INTERVAL)
			state.next_decay += ticks*STAR_INTERVAL
			state.stars = maxi(0,before-ticks)
		if state.stars!=before:
			state.next_dispatch = 0.0
			if state.stars==0:
				state.traffic = false
				state.victims = 0
			_publish(peer)
		if state.stars>0:
			if now-state.last_seen>10.0 and now>=float(state.next_search):
				state.next_search = now+8.0
				# Without sight, units get a search block rather than an exact aiming position.
				var area := player.global_position.snapped(Vector3(38.0,12.0,38.0))
				state.position = area
				if not multiplayer.get_peers().is_empty():
					_receive_lead.rpc(peer,area,state.last_seen)
			_send_response(peer,state)
	for id in robbed_until.keys():
		if world.clock.minutes >= float(robbed_until[id]):
			_robbed(id,0.0)
			if not multiplayer.get_peers().is_empty():
				_robbed.rpc(id,0.0)


func _publish(peer: int) -> void:
	var state := _state(peer)
	_receive(peer,state.masked,state.stars,state.traffic)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,state.masked,state.stars,state.traffic)


@rpc("authority","call_remote","reliable")
func _receive(peer: int, mask: bool, stars: int, traffic: bool) -> void:
	var state := _state(peer)
	state.masked = mask
	state.traffic = traffic
	state.stars = stars
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player:
		player.model.set_masked(mask)
	if peer == multiplayer.get_unique_id():
		local_mask_started = -1.0


func _publish_call(peer: int, start: float) -> void:
	_receive_call(peer,start)
	if peer != multiplayer.get_unique_id() and not multiplayer.get_peers().is_empty():
		_receive_call.rpc_id(peer,start)


@rpc("authority","call_remote","reliable")
func _receive_call(peer: int, start: float) -> void:
	_call_views[peer] = start


func reset_session() -> void:
	states.clear()
	robbed_until.clear()
	_mask_jobs.clear()
	_calls.clear()
	_call_views.clear()
	local_mask_started = -1.0


func sync_peer(peer: int) -> void:
	for id in states:
		_receive.rpc_id(peer,id,states[id].masked,states[id].stars,states[id].traffic)
		if states[id].position.is_finite():
			_receive_lead.rpc_id(peer,id,states[id].position,states[id].last_seen)
	for id in robbed_until:
		_robbed.rpc_id(peer,id,robbed_until[id])
