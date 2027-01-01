extends Node3D
## Spieler fliegen als Ragdoll durch die Gegend: Explosionen, Autos und tiefe Stürze. Wer dabei gegen eine Wand
## oder auf den Boden kracht, nimmt Schaden nach Tempo. Selten bricht dabei etwas. Jeder Rechner baut die Puppe
## selbst; wo sie liegt, bestimmt der Spieler, dem sie gehört.

const Ragdoll := preload("res://county_ragdoll.gd")
const Gore := preload("res://county_gore.gd")
const Sounds := preload("res://field_audio.gd")
const MIN_TIME := 1.1
const MAX_TIME := 7.0
## Ab diesem Tempowechsel (m/s) tut es weh.
const PAIN := 5.2

var world: Node3D
## peer: {doll, since, last (Tempo), still, hurt}
var _live := {}
var _cam := Camera3D.new()
var _eye := Vector3.ZERO
var _cars := {}
var _scan := 0
var _safe := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	name = "Tumble"
	_cam.fov = 66.0
	add_child(_cam)


func reset_session() -> void:
	for peer in _live.keys():
		_finish(peer,false)
	_cars.clear()


## Eigener Sturz vorbei, ohne aufzustehen.
func cancel() -> void:
	if _live.has(multiplayer.get_unique_id()):
		_finish(multiplayer.get_unique_id(),false)
		if not multiplayer.get_peers().is_empty():
			_end_fall.rpc()


func active(peer: int) -> bool:
	return _live.has(peer)


func _own() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _can_fall(player: CharacterBody3D) -> bool:
	var peer := player.get_multiplayer_authority()
	return player.health>0 and not _live.has(peer) and player.car_pose<0.03 and player.transit_seat.x<0 and not player.at_terminal and not player.is_downed() \
		and not player.flying and not player.noclip and not is_instance_valid(player.taxi_vehicle) and not world.execution.active(peer) and not world.resting.busy(peer) \
		and not world.storage.acting(peer) and not (world.heist and world.heist.controls(player)) and not world.bar.controls(player)


## Nur für den eigenen Spieler: umhauen. push ist das Tempo, mit dem er losfliegt, damage der erste Schlag.
func knock(push: Vector3, damage := 0, caliber: StringName = &"", least := 0.0) -> bool:
	var player := _own()
	if not player or player.health<=0:
		return false
	if damage>0:
		player.apply_damage(damage,player.global_position-push.limit_length(3.0),caliber)
	if player.health<=0 or not _can_fall(player):
		return false
	push = push.limit_length(34.0)
	_begin(multiplayer.get_unique_id(),push)
	if least>0.0:
		# Faustkampf: So lange bleibt er liegen, und der Boden tut nicht noch extra weh.
		_live[multiplayer.get_unique_id()].least = least
		_live[multiplayer.get_unique_id()].hurt = 99.0
	if not multiplayer.get_peers().is_empty():
		_show_fall.rpc(push)
	return true


@rpc("any_peer","call_remote","reliable")
func _show_fall(push: Vector3) -> void:
	if push.is_finite():
		_begin(multiplayer.get_remote_sender_id(),push.limit_length(34.0))


func _begin(peer: int, push: Vector3) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or _live.has(peer):
		return
	var doll := Ragdoll.new()
	add_child(doll)
	doll.top_level = true
	doll.build(player.global_position-Vector3.UP*0.8,player.rotation.y,Color("#537686"),Vector3.ZERO,Vector3.INF,player.model,player.lost_parts())
	for body in doll._parts:
		body.linear_velocity = push
		body.linear_damp = 0.08
		body.continuous_cd = true
	# Die Beine schlagen unter ihm weg, der Rest überschlägt sich.
	var axis := Vector3.UP.cross(push.slide(Vector3.UP))
	axis = axis.normalized() if axis.length_squared()>0.01 else Vector3(randf_range(-1,1),0,randf_range(-1,1)).normalized()
	doll.torso().angular_velocity = axis*clampf(push.length()*0.55,2.0,11.0)+Vector3(randf_range(-2,2),randf_range(-3,3),randf_range(-2,2))
	_live[peer] = {"doll":doll,"time":0.0,"last":push,"trail":[push],"peak":Vector3.ZERO,"still":0.0,"hurt":0.0}
	player.model.hide()
	if peer==multiplayer.get_unique_id():
		player.gear.pack_mount()
		player.gear.rig._surface.hide()
		player._set_third_person(player.third_person)
		_eye = player.camera.global_position-player.camera.global_basis.z*-0.2
		var usual: Camera3D = player.third_person_camera
		_cam.cull_mask = usual.cull_mask
		_cam.far = usual.far
		_cam.environment = usual.environment
		_cam.look_at_from_position(_eye,player.global_position+player.global_basis.z*-1.0)
		_cam.make_current()
		Sounds.play_effect(player,&"land",-3.0)


## Der eigene Spieler, solange er herumfliegt. Wird aus player._physics_process gerufen.
func drive(player: CharacterBody3D, delta: float) -> void:
	var state: Dictionary = _live[player.get_multiplayer_authority()]
	var torso: RigidBody3D = state.doll.torso()
	state.time += delta
	state.hurt = maxf(0.0,state.hurt-delta)
	player.velocity = torso.linear_velocity
	player.global_position = torso.global_position+Vector3.UP*0.12
	var speed := torso.linear_velocity
	# Arme und Beine federn den Rumpf ab, deshalb zählt der Unterschied zu vor ein paar Bildern.
	var trail: Array = state.trail
	trail.append(speed)
	if trail.size()>6:
		trail.pop_front()
	state.last = trail[0]
	var change: Vector3 = speed-state.last
	if state.time>0.05 and state.hurt<=0.0 and change.length()>PAIN and (state.last as Vector3).length()>PAIN:
		# Erst zählen, wenn er ganz abgebremst ist.
		if change.length()>(state.peak as Vector3).length()+0.4:
			state.peak = change
		else:
			_crash(player,state,torso,state.peak)
			if not _live.has(player.get_multiplayer_authority()):
				return
	state.still = state.still+delta if speed.length()<0.7 else 0.0
	_film(player,torso,delta)
	player.model.hide()
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	player.model.hide()
	player.gear.rig._surface.hide()
	if state.time>float(state.get("least",MIN_TIME)) and state.still>0.45 or state.time>MAX_TIME or _in_water(torso.global_position) or torso.global_position.y<(-280.0 if world.facility.contains(torso.global_position) else -60.0):
		_finish(player.get_multiplayer_authority(),true)
		if not multiplayer.get_peers().is_empty():
			_end_fall.rpc()


## Aufprall. Zu schnell heißt: Er zerplatzt an der Wand.
func _crash(player: CharacterBody3D, state: Dictionary, torso: RigidBody3D, change: Vector3) -> void:
	var hit := change.length()
	var speed: Vector3 = state.last
	state.hurt = 0.35
	state.trail = [torso.linear_velocity]
	state.peak = Vector3.ZERO
	var damage := roundi(pow(hit-PAIN+0.4,1.36)*2.0)
	Sounds.play_at(self,&"land" if hit<8.0 else &"object_impact",torso.global_position,26.0,0.0,randf_range(0.8,1.0))
	_shared_splat(torso.global_position,speed,0 if hit<11.0 else 1)
	if damage>=player.health and not player.godmode:
		_shared_splat(torso.global_position,speed,2)
		# Reißt ihn auseinander, der Rest klebt an der Wand.
		player.take_bullet(3,player.global_position+Vector3.UP*0.35,player.global_position+Vector3.UP*0.35)
		_finish(player.get_multiplayer_authority(),false)
		if not multiplayer.get_peers().is_empty():
			_end_fall.rpc()
		player.apply_damage(damage+200,player.global_position-speed.normalized()*2.0,&"",&"head")
		return
	var floor_hit := change.normalized().y>0.55
	player.apply_damage(damage,player.global_position-speed.normalized()*2.0,&"",&"left_leg" if floor_hit else &"torso")
	if hit>8.5 and randf()<clampf(0.10+(hit-8.5)*0.055,0.0,0.6):
		player.break_bone([&"left_leg",&"right_leg"].pick_random() if floor_hit or randf()<0.35 else [&"left_arm",&"right_arm"].pick_random())


func _shared_splat(at: Vector3, way: Vector3, kind: int) -> void:
	_splat(at,way,kind)
	if not multiplayer.get_peers().is_empty():
		_splat.rpc(at,way,kind)


@rpc("any_peer","call_remote","reliable")
func _splat(at: Vector3, way: Vector3, kind: int) -> void:
	if not at.is_finite() or not way.is_finite():
		return
	var forward := way.normalized() if way.length()>0.1 else Vector3.DOWN
	match kind:
		0: world.gore.hit(at,forward,1)
		1: world.gore.hit(at,forward,3)
		2:
			world.gore.death(at,forward,Gore.HEAD|Gore.TORSO|4<<8)
			world.gore._splash_behind(at,forward,1.7,46,2,6.0)
			world.gore._splash_behind(at-forward*0.4,forward,2.6,40,1,6.0)


@rpc("any_peer","call_remote","reliable")
func _end_fall() -> void:
	_finish(multiplayer.get_remote_sender_id(),true)


func _finish(peer: int, stand: bool) -> void:
	if not _live.has(peer):
		return
	var state: Dictionary = _live[peer]
	_live.erase(peer)
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var at: Vector3 = state.doll.resting_place()
	state.doll.queue_free()
	if not player:
		return
	if peer!=multiplayer.get_unique_id():
		player.model.show()
		return
	_cam.clear_current(false)
	player.gear.rig._surface.show()
	player.velocity = Vector3.ZERO
	if stand:
		player.global_position = _room(player,at)
		player.stand_up()
	player._set_third_person(player.third_person)
	player._sync_cameras()


## Platz zum Aufstehen in der Nähe der Stelle, an der er liegt.
func _room(player: CharacterBody3D, at: Vector3) -> Vector3:
	for water in get_tree().get_nodes_in_group("swimming_pool"):
		if water.surface>1.6 and water.overlaps(at):
			# Im tiefen Wasser schwimmt er einfach weiter.
			return Vector3(at.x,minf(at.y,water.global_position.y+water.surface-0.45),at.z)
	var space := get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.0
	shape.shape = body
	shape.collision_mask = 1
	for reach: float in [0.0,0.35,0.7,1.1]:
		for turn in (1 if reach==0.0 else 8):
			var spot := at+Vector3(cos(turn*TAU/8.0),0,sin(turn*TAU/8.0))*reach
			if reach>0.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.1,spot+Vector3.UP*0.1,1)).is_empty():
				continue
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP*0.45,spot-Vector3.UP*1.6,1))
			if ground.is_empty():
				continue
			shape.transform.origin = ground.position+Vector3.UP*0.62
			if space.intersect_shape(shape,1).is_empty():
				return ground.position+Vector3.UP*0.86
	return player._safe_spot+Vector3.UP*0.35 if player._safe_spot.is_finite() else at+Vector3.UP*0.9


func _in_water(at: Vector3) -> bool:
	for water in get_tree().get_nodes_in_group("swimming_pool"):
		if water.overlaps(at) and at.y<water.global_position.y+water.surface:
			return true
	return false


func _film(player: CharacterBody3D, torso: Node3D, delta: float) -> void:
	var aim := torso.global_position
	var back := Vector3(sin(player._view_yaw),0.42,cos(player._view_yaw)).normalized()
	var spot := aim+back*3.7
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(aim+Vector3.UP*0.1,spot,1))
	if not hit.is_empty():
		spot = hit.position+hit.normal*0.18
	_eye = _eye.lerp(spot,1.0-exp(-6.5*delta))
	if _eye.distance_squared_to(aim)>0.04:
		_cam.look_at_from_position(_eye,aim)
	if not _cam.current and world._active_panel==null:
		_cam.make_current()


func _physics_process(delta: float) -> void:
	# Puppen der anderen folgen der gesendeten Position.
	for peer in _live.keys():
		if peer==multiplayer.get_unique_id():
			continue
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		var state: Dictionary = _live[peer]
		state.time += delta
		if not player or state.time>MAX_TIME+3.0:
			_finish(peer,false)
			continue
		player.model.hide()
		var torso: RigidBody3D = state.doll.torso()
		var gap: Vector3 = player.global_position-Vector3.UP*0.12-torso.global_position
		if gap.length()>4.0:
			for body in state.doll._parts:
				body.global_position += gap
		else:
			torso.linear_velocity = torso.linear_velocity.lerp(player._remote_velocity+gap*7.0,0.25)
	_safe = maxf(0.0,_safe-delta)
	_scan += 1
	if _scan%3==0:
		_watch_cars(delta*3.0)


## Jeder Rechner schaut selbst, ob ein Auto den eigenen Spieler erwischt. Tempo aus der Bewegung, das stimmt überall.
func _watch_cars(span: float) -> void:
	var player := _own()
	if not player or player.car_pose>0.03 or player.health<=0:
		_cars.clear()
		return
	var here := player.global_position
	var seen := {}
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		var place: Vector3 = car.global_position
		if place.distance_squared_to(here)>196.0 or absf(place.y-here.y)>3.0:
			continue
		seen[car] = place
		if not _cars.has(car) or _safe>0.0 or active(player.get_multiplayer_authority()):
			continue
		var speed: Vector3 = (place-_cars[car])/span
		speed.y = 0.0
		var pace := speed.length()
		if pace<4.5 or pace>70.0 or not car.is_visible_in_tree():
			continue
		var local: Vector3 = car.to_local(here)
		var near := Vector2(maxf(0.0,absf(local.x)-1.0),maxf(0.0,absf(local.z)-2.2-pace*0.02))
		if near.length()>0.32 or local.y<-0.6 or local.y>1.75 or (here-place).dot(speed)<0.0:
			continue
		_safe = 1.0
		Sounds.play_at(self,&"object_impact",here,34.0,1.0,0.7)
		var aside: Vector3 = car.global_basis.x*signf(local.x)*minf(2.5,pace*0.12)
		knock(speed*1.05+aside+Vector3.UP*(2.0+pace*0.20),roundi(pace*1.5))
		if pace>13.0 and randf()<0.25:
			player.break_bone([&"left_leg",&"right_leg"].pick_random())
	_cars = seen
