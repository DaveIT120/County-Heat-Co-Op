extends Node
const Fixture := preload("res://city_fixture.gd")
const Car := preload("res://field_car.gd")


const REACH := 2.15
const Valuables := preload("res://city_valuables.gd")
const Arms := preload("res://melee_arms.gd")
const PARRY_MS := 185
var _guards: Dictionary = {}
var _next_strike: Dictionary = {}
var _last_fist_hit: Dictionary = {}
var site: Node3D


func reset() -> void:
	_guards.clear()
	_next_strike.clear()
	_last_fist_hit.clear()


func release(peer: int) -> void:
	_guards.erase(peer)
	_next_strike.erase(peer)
	_last_fist_hit.erase(peer)


func guard(active: bool) -> void:
	if multiplayer.is_server():
		_set_guard(multiplayer.get_unique_id(), active)
	else:
		_request_guard.rpc_id(1, active)


@rpc("any_peer", "call_remote", "reliable")
func _request_guard(active: bool) -> void:
	if multiplayer.is_server():
		_set_guard(multiplayer.get_remote_sender_id(), active)


func _set_guard(peer: int, active: bool) -> void:
	if active and not _guards.has(peer):
		_guards[peer] = Time.get_ticks_msec()
	elif not active:
		_guards.erase(peer)


func strike(direction: Vector3, heavy: bool) -> void:
	var secret: Node3D = site.get_parent().secret
	if secret.here():
		var me: CharacterBody3D = site._pickup_player(multiplayer.get_unique_id())
		var arm: StringName = me.gear.held_item
		if secret.strike(me.global_position+Vector3.UP*0.44,direction,REACH+Arms.value(arm,1,"reach",0.0),(20.0 if heavy else 11.0)*Arms.harm(arm,1,0)*1.4):
			return
	if multiplayer.is_server():
		_resolve(multiplayer.get_unique_id(), direction, heavy)
	else:
		_request_strike.rpc_id(1, direction, heavy)


@rpc("any_peer", "call_remote", "reliable")
func _request_strike(direction: Vector3, heavy: bool) -> void:
	if multiplayer.is_server():
		_resolve(multiplayer.get_remote_sender_id(), direction, heavy)


func _resolve(peer: int, direction: Vector3, heavy: bool) -> void:
	var player: CharacterBody3D = site._pickup_player(peer)
	var now := Time.get_ticks_msec()
	if player == null or player.car_pose > 0.03 or not direction.is_finite() or not is_equal_approx(direction.length(), 1.0) or now < _next_strike.get(peer, 0) or _guards.has(peer):
		return
	_next_strike[peer] = now + (520 if heavy else 290)
	var from := player.global_position + Vector3.UP * 0.44
	var to := from + direction * REACH
	var held: StringName = player.gear.held_item if is_instance_valid(player.gear) else player.model._carried_id
	var using_tool := held in Valuables.MELEE
	var excluded: Array[RID] = [player.get_rid()]
	var hit: Dictionary = site._shot_ray(from,to,excluded)
	var stop: Vector3 = hit.get("position", to)
	var target := _nearby_peer(peer, from, stop)
	var population = site.get_parent().population
	var ring: Node = site.get_parent().brawl
	if target != null:
		_hit_player(peer, player, target, heavy, now,not using_tool)
		if not ring.locked(peer):
			ring.square_off(player,target)
		return
	# Durch das Fenster auf den, der im Auto sitzt. Auf Höhe der Scheiben trifft der Strahl kein Blech.
	if population!=null and (hit.is_empty() or hit.collider is Car):
		var driver: Dictionary = population.road_traffic.driver_on_line(from,direction,REACH,0.22)
		if not driver.is_empty() and absf(driver.car.speed)<4.0:
			if population.road_traffic.strike_driver(driver.car,peer,driver.position,from,heavy):
				site.hit_feedback(peer,&"melee")
				if driver.car.has_meta("dead_driver"):
					site.get_parent().crime.force_mask(peer)
			return
		hit = site._vehicle_occupant_shot(from,to,hit)
	if hit.is_empty():
		return
	var collider: Node = hit.collider
	var index: int = collider.get_meta("target_index", -1)
	if collider is StaticBody3D and collider.is_in_group("county_window"):
		site.break_window(collider,hit.shape,peer)
		if not using_tool:
			_feedback(peer,5,from,&"glass")
		site.hit_feedback(peer,&"melee")
	elif collider.is_in_group("county_actor") and not ring.locked(peer) and ring.fair(collider):
		# Der erste Schlag tut kaum weh, er eröffnet den Kampf.
		ring.open_with(peer,collider,heavy,held)
		if population != null and collider.health>0 and not collider.uniform and site.get_parent().crime.masked(peer):
			population.vision_alert(collider,peer,from,true)
	elif collider.is_in_group("county_actor"):
		var damage := roundi(((11 if heavy else 6) + (4 if using_tool else 0))*site.get_parent().stims.fists(peer))
		if collider.receive_strike(damage,from,peer,3.8 if heavy else 2.4,heavy,Arms.blade(held)):
			site.hit_feedback(peer,&"melee")
			if population != null:
				population.actor_hurt(collider,peer)
				if collider.health>0 and not collider.uniform and site.get_parent().crime.masked(peer):
					population.vision_alert(collider,peer,from,true)
			if collider.health==0 and site.get_parent().crime:
				site.get_parent().crime.force_mask(peer)
				site.get_parent().crime.killed(peer,collider.uniform,collider.global_position)
	elif collider is Fixture and collider.kind == "vase":
		site.interiors.activate(collider,peer)
	elif index >= 0:
		site.count_target_hits(PackedInt32Array([index]))
		site.hit_feedback(peer, &"melee")


func _nearby_peer(attacker: int, start: Vector3, stop: Vector3) -> CharacterBody3D:
	var nearest: CharacterBody3D
	var distance := INF
	for node in site.get_parent().players.get_children():
		var victim := node as CharacterBody3D
		if victim.get_multiplayer_authority() == attacker or victim.car_pose > 0.03:
			continue
		var at := victim.global_position
		var points := Geometry3D.get_closest_points_between_segments(start, stop, at - Vector3.UP * 0.46, at + Vector3.UP * 0.63)
		var along := start.distance_squared_to(points[0])
		if points[0].distance_squared_to(points[1]) <= 0.52 * 0.52 and along < distance and (points[0].is_equal_approx(points[1]) or site._ray(points[0].move_toward(start, 0.05), points[1]).is_empty()):
			nearest = victim
			distance = along
	return nearest


## Host: Eine Figur schlägt nach einem Spieler, der die Deckung oben hat. Gibt zurück, was noch durchkommt.
## Mit Waffe fängt er alles ab; eine Klinge verletzt den Angreifer dabei.
func parry(player: CharacterBody3D, actor: Node3D, damage: int) -> int:
	var peer := player.get_multiplayer_authority()
	if not _guards.has(peer) or player.car_pose>0.03:
		return damage
	var toward := (actor.global_position-player.global_position).slide(Vector3.UP).normalized()
	if Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading()).dot(toward)<0.16:
		return damage
	var held: StringName = player.gear.held_item if is_instance_valid(player.gear) else player.model._carried_id
	var perfect := Time.get_ticks_msec()-int(_guards[peer])<=PARRY_MS
	var at := player.global_position+Vector3.UP*0.42+toward*0.55
	var cut := Arms.blade(held)
	_blocked(at,Arms.metal(held),cut)
	if not multiplayer.get_peers().is_empty():
		_blocked.rpc(at,Arms.metal(held),cut)
	_feedback(peer,0,actor.global_position,&"parry" if perfect else &"blocked")
	if cut and actor.has_method("suffer") and actor.health>0:
		actor.wound_power = 1
		actor.wound_point = actor.global_position+Vector3.UP*1.12
		actor.by_hand = true
		actor.suffer(24 if perfect else 14,player.global_position,peer,1.4)
		actor.by_hand = false
	return 0 if Arms.has(held) or perfect else maxi(1,roundi(damage*0.3))


@rpc("authority","call_remote","unreliable")
func _blocked(at: Vector3, metal: bool, cut: bool) -> void:
	const Motion := preload("res://fight_motion.gd")
	const Sounds := preload("res://field_audio.gd")
	Sounds.play_at(site.get_parent(),&"blade_hit" if cut else &"clash" if metal else &"club_hit",at,18.0,-6.0,randf_range(1.0,1.15))
	if metal:
		Motion.sparks(site.get_parent(),at)


func _hit_player(attacker: int, source: CharacterBody3D, target: CharacterBody3D, heavy: bool, now: int, fists: bool) -> void:
	var peer := target.get_multiplayer_authority()
	var guarded := _guards.has(peer)
	if guarded:
		var facing: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, target.facing_heading())
		var toward: Vector3 = source.global_position - target.global_position
		toward.y = 0.0
		guarded = facing.dot(toward.normalized()) > 0.16
	if guarded and now - int(_guards[peer]) <= PARRY_MS:
		_next_strike[attacker] = now + 540
		_feedback(attacker, 0, target.global_position, &"parried")
		_feedback(peer, 0, source.global_position, &"parry")
	elif guarded:
		var shield: StringName = target.gear.held_item if is_instance_valid(target.gear) else target.model._carried_id
		_feedback(peer, 0 if Arms.has(shield) else 4 if heavy else 2, source.global_position, &"blocked")
		site.hit_feedback(attacker, &"guard")
		if Arms.blade(shield):
			# In die Klinge geschlagen.
			_feedback(attacker,7 if heavy else 5,target.global_position,&"")
			_blocked(target.global_position+Vector3.UP*0.4,true,true)
			if not multiplayer.get_peers().is_empty():
				_blocked.rpc(target.global_position+Vector3.UP*0.4,true,true)
	else:
		if fists:
			_last_fist_hit[peer] = {"attacker":attacker,"expires":now+550}
		_feedback(peer,7 if heavy else 4,source.global_position,&"fists_damage" if fists else &"")
		site.hit_feedback(attacker, &"melee")


func _feedback(peer: int, damage: int, from: Vector3, kind: StringName, caliber := &"", power := 0, at := Vector3.INF) -> void:
	if damage>0 and kind!=&"fists_damage":
		_last_fist_hit.erase(peer)
	if peer == multiplayer.get_unique_id():
		_receive_feedback(damage, from, kind, caliber, power, at)
	else:
		_receive_feedback.rpc_id(peer, damage, from, kind, caliber, power, at)


@rpc("authority", "call_remote", "reliable")
func _receive_feedback(damage: int, from: Vector3, kind: StringName, caliber := &"", power := 0, at := Vector3.INF) -> void:
	var player: CharacterBody3D = site._pickup_player(multiplayer.get_unique_id())
	if player == null:
		return
	var loss := mini(damage,maxi(0,player.health-1)) if kind==&"glass" else damage
	player.take_bullet(power,at,from)
	player.apply_damage(loss, from, caliber, &"right_arm" if kind == &"glass" else &"torso")
	if kind == &"parried":
		player.gear.fists.stagger()
	if kind not in [&"",&"fists_damage"]:
		player.hud.confirm_hit(kind)


func confirm_melee_death(peer: int) -> void:
	var hit: Dictionary = _last_fist_hit.get(peer,{})
	_last_fist_hit.erase(peer)
	if not hit.is_empty() and Time.get_ticks_msec()<int(hit.expires):
		site.get_parent().crime.force_mask(hit.attacker)
