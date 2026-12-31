extends Node3D

const C := preload("res://underground_bar_config.gd")
const Rooms := preload("res://underground_bar_rooms.gd")
const Sounds := preload("res://field_audio.gd")
## Optionales Figurenpaket. Ohne den Ordner bar_cast/ läuft die Bar ohne Figuren.
const CAST_PATH := "res://bar_cast/bar_cast.gd"
enum DoorState { CLOSED, OPENING, OPEN, CLOSING }
var building: Node3D
var world: Node3D
var rooms: Node3D
var outside: Vector3
var _entry: Node3D
var _exit: Node3D
var _upper: Node3D
var _camera := Camera3D.new()
var _fade := ColorRect.new()
var _environment := Environment.new()
var _rider: Node3D
var _entering := false
var _previous_third := false
var _previous_input := true
var _rig_visible := true
var _phases: Array[Dictionary] = []
var _index := 0
var _elapsed := 0.0
var _began_at := 0
var _footfall := 0
var _stood_at: Vector3
var _cell_view := false
var _audio := AudioStreamPlayer3D.new()
var _tone := AudioStreamPlayer3D.new()
var _next_glass := 0.0
var _utility_doors := {}
var cast: Node3D


func build(host: Node3D) -> void:
	world = host
	building = world.city.get_node_or_null(NodePath(C.HOUSE_ID))
	if not building:
		push_error("Bar house %s is missing from the county layout." % C.HOUSE_ID)
		return
	building.set_meta("underground_bar",true)
	building.profile.title = "Verlassenes Haus"
	building.clear_bar_house()
	rooms = Rooms.new()
	rooms.name = "Geschlossener Bar-Komplex"
	add_child(rooms)
	rooms.global_position = C.CELL
	rooms.build()
	rooms.texture_surfaces()
	if ResourceLoader.exists(CAST_PATH):
		cast = load(CAST_PATH).new()
		cast.name = "Cast"
		add_child(cast)
		cast.setup(world,rooms)
	var anchor := Vector3(0,0.12,-building.footprint.y*0.5+1.35)
	_entry = rooms.door(building,anchor,0.0,"bar_enter",C.WALNUT,true)
	_exit = rooms.doors.bar_exit
	_upper = rooms.doors.bar_upper
	outside = _entry.to_global(Vector3(0,C.RIDER_CENTER,C.ENTRY_MARGIN))
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(C.SHADOW)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(C.AMBIENT).lightened(0.31)
	_environment.ambient_light_energy = C.AMBIENT_ENERGY
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(C.AMBIENT)
	_environment.fog_density = 0.013
	add_child(_camera)
	_camera.fov = 70.0
	_camera.near = C.NEAR
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.hide()
	add_child(_audio)
	_audio.global_position = C.CELL+C.GRAMOPHONE+Vector3.UP*1.10
	_audio.bus = &"Musik"
	_audio.max_distance = 13.0
	_audio.unit_size = 2.5
	_audio.volume_db = -25.0
	_audio.stream = Sounds.track(&"bar_gramophone")
	add_child(_tone)
	_tone.global_position = C.CELL+Vector3(0,2.4,-1.5)
	_tone.bus = &"Effects"
	_tone.unit_size = 3.4
	_tone.max_distance = C.ROOM_TONE_RANGE
	_tone.volume_db = -37.0
	_tone.stream = Sounds.track(&"bar_room_tone")


func contains(at: Vector3) -> bool:
	return is_instance_valid(rooms) and C.BOUNDS.has_point(rooms.to_local(at))


func transitioning() -> bool:
	return is_instance_valid(_rider)


func controls(player: Node3D) -> bool:
	return transitioning() and player==_rider


func use(player: Node3D,enter: bool) -> void:
	var target := _entry if enter else _exit
	if transitioning() or not is_instance_valid(target) or not player.is_multiplayer_authority() or player.health<=0 or player.car_pose>0.03:
		return
	if player.global_position.distance_to(target.global_position+Vector3.UP*C.RIDER_CENTER)>C.USE_REACH or contains(player.global_position)==enter:
		return
	if not enter and _exit.to_local(player.global_position).z>=0.0:
		return
	_rider = player
	_entering = enter
	_previous_third = player.third_person
	_previous_input = player.input_enabled
	_rig_visible = player.gear.rig.visible
	_stood_at = player.global_position-Vector3.UP*C.RIDER_CENTER
	_index = 0
	_elapsed = 0.0
	_began_at = Time.get_ticks_msec()
	_footfall = 0
	_build_phases()
	player.input_enabled = false
	player.gear._fire_pressed = false
	player.gear.pack_mount()
	player._set_third_person(false)
	player.gear.rig.hide()
	player.collider.set_deferred("disabled",true)
	_camera.environment = _environment if not enter else null
	_camera.far = player.camera.far
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	world.set_train_view(true)
	_fade.color = Color.TRANSPARENT
	_fade.show()
	_begin_phase()


func _build_phases() -> void:
	var house_front := outside-Vector3.UP*C.RIDER_CENTER
	var threshold := _entry.global_position
	var through := _entry.to_global(Vector3(0,0,-C.ENTRY_THROUGH))
	var upper: Vector3 = rooms.helix(0.0)
	var lower: Vector3 = rooms.helix(1.0)
	var door_foot: Vector3 = rooms.east.to_global(Vector3(0,0,0.95))
	var seated_side: Vector3 = rooms.east.to_global(Vector3(0,0,-C.BAR_MARGIN))
	var bed: Vector3 = rooms.upper_door()
	var upper_landing := Vector3(upper.x,bed.y,upper.z).lerp(bed,0.74)
	var bar_look := C.CELL+Vector3(0,C.HEAD,-3.1)
	var house_look := house_front+_entry.global_basis.z*3.0+Vector3.UP*C.HEAD
	if _entering:
		_phases = [
			_phase("open",C.HOUSE_OPEN,_stood_at,_stood_at,threshold+Vector3.UP*C.HEAD,_entry),
			_phase("walk",C.HOUSE_WALK,_stood_at,through,through+Vector3.UP*C.HEAD-_entry.global_basis.z),
			_phase("dark",C.FADE,through,through,through+Vector3.UP*C.HEAD-_entry.global_basis.z),
			_phase("arrive",C.FADE,upper,upper,_helix_look(0.0)),
			_phase("helix",C.HELIX_TIME,upper,lower,door_foot),
			_phase("walk_open",C.LOWER_WALK,lower,door_foot,_exit.global_position+Vector3.UP*C.HEAD,_exit),
			_phase("walk",C.BAR_WALK,door_foot,seated_side,bar_look),
			_phase("close",C.DOOR_TIME,seated_side,seated_side,bar_look,_exit),
		]
	else:
		var step_in: Vector3 = rooms.east.to_global(Vector3(0,0,1.70))
		_phases = [
			_phase("open",C.DOOR_TIME,_stood_at,_stood_at,_exit.global_position+Vector3.UP*C.HEAD,_exit),
			_phase("walk",C.EXIT_WALK,_stood_at,step_in,lower+Vector3.UP*C.HEAD),
			_phase("dark",C.FADE,step_in,step_in,lower+Vector3.UP*C.HEAD),
			_phase("arrive",C.FADE,lower,lower,_helix_look(1.0)),
			_phase("helix",C.HELIX_TIME,lower,upper,upper_landing),
			_phase("walk_open",C.UPPER_WALK,upper,upper_landing,bed+Vector3.UP*C.HEAD,_upper),
			_phase("dark",C.FADE,upper_landing,upper_landing,bed+Vector3.UP*C.HEAD),
			_phase("arrive",C.FADE,house_front,house_front,house_look),
		]


func _phase(action: String,duration: float,from: Vector3,to: Vector3,look: Vector3,door: Node3D = null) -> Dictionary:
	return {"action":action,"duration":duration,"from":from,"to":to,"look":look,"door":door}


func _begin_phase() -> void:
	_began_at = Time.get_ticks_msec()
	var phase: Dictionary = _phases[_index]
	_footfall = 0
	match phase.action:
		"open","walk_open":
			_set_door(phase.door,DoorState.OPENING,0.0)
			Sounds.play_effect(self,&"bar_creak",-12.0,1.35 if phase.door==_entry else 1.17)
		"close":
			_set_door(phase.door,DoorState.CLOSING,1.0)
		"arrive":
			_close_route()
			_fade.color = Color.BLACK
			_rider.teleport_on_foot(phase.from+Vector3.UP*C.RIDER_CENTER)
			_camera.environment = _environment if contains(_rider.global_position) else null
			_camera.far = C.FAR if contains(_rider.global_position) else _normal_far.x
			_camera.global_transform = Transform3D(Basis.looking_at((phase.look-phase.from-Vector3.UP*C.HEAD).normalized()),phase.from+Vector3.UP*C.HEAD)


func tick_player(player: Node3D,delta: float) -> void:
	if not controls(player):
		return
	if player.health<=0 or Time.get_ticks_msec()-_began_at>int(C.TIMEOUT*1000.0):
		abort("Bar-Sequenz abgebrochen (Zeitlimit oder Spielerstatus).")
		return
	_elapsed += delta
	var phase: Dictionary = _phases[_index]
	while _elapsed>=float(phase.duration):
		_pose(phase,1.0,delta)
		_elapsed -= float(phase.duration)
		_index += 1
		if _index>=_phases.size():
			_finish(true)
			return
		_begin_phase()
		phase = _phases[_index]
	_pose(phase,_elapsed/float(phase.duration),delta)


func _walk_curve(progress: float) -> float:
	var ease := 0.11
	if progress<ease:
		return progress*progress/(2.0*ease*(1.0-ease))
	if progress>1.0-ease:
		var tail := 1.0-progress
		return 1.0-tail*tail/(2.0*ease*(1.0-ease))
	return (progress-ease*0.5)/(1.0-ease)


func _helix_look(progress: float) -> Vector3:
	var t := clampf(progress,0.0,1.0)
	var direction := 1.0 if _entering else -1.0
	var future := clampf(t+direction*0.024,0.0,1.0)
	var current := rooms.helix(t) as Vector3
	var tangent: Vector3 = rooms.helix(future)-current
	if tangent.length_squared()<0.0001:
		tangent = current-rooms.helix(clampf(t-direction*0.024,0.0,1.0))
	return current+tangent.normalized()+Vector3.UP*(C.HEAD-0.09)


func _pose(phase: Dictionary,progress: float,delta: float) -> void:
	var moving: bool = phase.action in ["walk","walk_open","helix"]
	var eased := _walk_curve(progress)
	var foot: Vector3 = phase.from.lerp(phase.to,eased)
	var look: Vector3 = phase.look
	var step_count := 0
	var target_steps := 0
	match phase.action:
		"open","walk_open":
			_set_door(phase.door,DoorState.OPEN if progress>=1.0 else DoorState.OPENING,smoothstep(0.0,1.0,progress))
			if moving:
				target_steps = maxi(1,roundi(phase.from.distance_to(phase.to)/0.59))
		"close":
			if progress>=1.0 and phase.door.get_meta("bar_state")!=DoorState.CLOSED:
				Sounds.play_effect(self,&"latch",-14.0,0.92)
			_set_door(phase.door,DoorState.CLOSED if progress>=1.0 else DoorState.CLOSING,1.0-smoothstep(0.0,1.0,progress))
		"dark":
			_fade.color.a = smoothstep(0.0,1.0,progress)
		"arrive":
			_fade.color.a = 1.0-smoothstep(0.0,1.0,progress)
		"helix":
			var t := eased if _entering else 1.0-eased
			foot = rooms.helix(t)
			look = _helix_look(t)
			target_steps = C.STEP_COUNT
		"walk":
			target_steps = maxi(1,roundi(phase.from.distance_to(phase.to)/0.59))
	if moving:
		step_count = mini(target_steps,floori(eased*target_steps+0.001))
		while _footfall<step_count:
			_footfall += 1
			Sounds.play_effect(self,&"walk",-12.0,randf_range(0.94,1.05))
	var wave := eased*TAU*target_steps
	var motion_weight := smoothstep(0.0,0.09,progress)*(1.0-smoothstep(0.9,1.0,progress))
	var eye := foot+Vector3.UP*(C.HEAD+sin(wave)*C.BOB*motion_weight)
	var direction := (look-eye).normalized()
	if direction.length_squared()<0.0001:
		direction = -_camera.global_basis.z
	if absf(direction.y)>0.88:
		direction = Vector3(direction.x,0,direction.z).normalized() if absf(direction.x)+absf(direction.z)>0.01 else -_camera.global_basis.z
	var pose := Basis.looking_at(direction)
	eye += pose.x*sin(wave*0.5)*C.STEP_SWAY*motion_weight
	var current := _camera.global_basis
	var blend := 1.0-exp(-14.0*delta)
	_camera.global_transform = Transform3D(current.slerp(pose,blend).orthonormalized(),eye)
	var yaw := atan2(-direction.x,-direction.z)
	_rider.global_position = foot+Vector3.UP*C.RIDER_CENTER
	_rider.rotation.y = yaw
	_rider._view_yaw = yaw
	_rider.velocity = Vector3.ZERO
	_rider._render_and_sync(delta,Vector2(0,-0.5) if moving else Vector2.ZERO,true,0.0)


func _set_door(door: Node3D,state: DoorState,amount: float) -> void:
	if not is_instance_valid(door):
		return
	door.set_meta("bar_state",state)
	door.opened = state==DoorState.OPEN
	door.door.rotation.y = -1.55*amount
	door._swing.set_deferred("collision_layer",1 if state==DoorState.CLOSED else 0)


func _close_route() -> void:
	for door in [_entry,_exit,_upper]:
		_set_door(door,DoorState.CLOSED,0.0)


func abort(reason: String) -> void:
	if not _phases.is_empty():
		push_warning(reason)
		_finish(true)


func cancel_session() -> void:
	_finish(false)


func _finish(place: bool) -> void:
	var player := _rider if is_instance_valid(_rider) else null
	_rider = null
	_phases.clear()
	_close_route()
	_fade.color = Color.TRANSPARENT
	_fade.hide()
	if not player:
		world.set_train_view(false)
		return
	if place:
		var at: Vector3 = rooms.east.to_global(Vector3(0,C.RIDER_CENTER,-C.BAR_MARGIN)) if _entering else outside
		player.teleport_on_foot(at)
		var heading := (C.CELL+Vector3(0,0,-3.1)-at) if _entering else _entry.global_basis.z
		player.rotation.y = atan2(-heading.x,-heading.z)
		player._view_yaw = player.rotation.y
		player._sync_cameras()
	player.collider.set_deferred("disabled",false)
	player._set_third_person(_previous_third)
	player.gear.rig.visible = _rig_visible
	player.input_enabled = _previous_input and world._active_panel==null
	_update_view(player)
	world.set_train_view(false)


func _update_view(player: Node3D) -> void:
	if world.undercity and world.undercity.view(player):
		return
	if world.facility and world.facility.view(player):
		return
	if world.canals and world.canals.view(player):
		return
	if world.secret and world.secret.view(player):
		return
	if world.vents and world.vents.view(player):
		return
	var inside := contains(player.global_position)
	var environment := _environment if inside else null
	player.camera.environment = environment
	player.third_person_camera.environment = environment
	if inside:
		player.camera.near = C.NEAR
		player.third_person_camera.near = C.NEAR
		player.camera.far = C.FAR
		player.third_person_camera.far = C.FAR
	elif _cell_view:
		player.camera.near = _normal_near.x
		player.third_person_camera.near = _normal_near.y
		player.camera.far = _normal_far.x
		player.third_person_camera.far = _normal_far.y
	_cell_view = inside
	if inside:
		world.minimap.hide()


var _normal_near := Vector2(0.05,0.05)
var _normal_far := Vector2(4000.0,4000.0)
var _view_player: Node3D


func _process(_delta: float) -> void:
	if not is_instance_valid(rooms):
		return
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if player!=_view_player:
		_view_player = player
		_cell_view = false
		if player:
			_normal_near = Vector2(player.camera.near,player.third_person_camera.near)
			_normal_far = Vector2(player.camera.far,player.third_person_camera.far)
	if not player:
		if not _phases.is_empty():
			_finish(false)
		_audio.stop()
		_tone.stop()
		return
	if transitioning() and Time.get_ticks_msec()-_began_at>int(C.TIMEOUT*1000.0):
		abort("Ein Schritt der Bar-Sequenz hat das Zeitlimit überschritten.")
	if not transitioning():
		var was_inside := _cell_view
		_update_view(player)
		if was_inside and not _cell_view:
			world.set_scope_only(false)
	rooms.tick(player.global_position,float(Time.get_ticks_msec())/1000.0)
	_disarm(player)
	var local: Vector3 = rooms.to_local(player.global_position)
	var inside := contains(player.global_position)
	var in_main := inside and absf(local.x)<6.0 and absf(local.z)<4.5 and absf(local.x)+absf(local.z)<9.0
	if inside and not _tone.playing:
		_tone.play()
	elif not inside and _tone.playing:
		_tone.stop()
	if in_main and float(Time.get_ticks_msec())/1000.0>=_next_glass:
		_next_glass = float(Time.get_ticks_msec())/1000.0+C.GLASS_PAUSE+randf_range(0.0,7.0)
		Sounds.play_at(self,&"bar_clink",C.CELL+Vector3(1.61,1.12,-2.94),8.0,-29.0)
	if in_main and not _audio.playing:
		_audio.play()
	elif not in_main and _audio.playing:
		_audio.stop()


## Waffenfreie Zone: gezogene Waffen, Granaten und Nahkampfwaffen werden in der Bar weggesteckt.
func _disarm(player: Node3D) -> void:
	var gear: Node = player.get("gear")
	if not gear or transitioning() or not contains(player.global_position):
		return
	var held: StringName = gear.held_item
	if gear.equipped:
		gear.set_equipped(false)
		gear.notice("In der Bar bleiben Waffen stecken.")
	elif preload("res://weapon_catalog.gd").THROWN.has(held) or held in preload("res://city_valuables.gd").MELEE:
		gear.hold_item(&"")
		gear.notice("In der Bar bleiben Waffen stecken.")


func use_room(action: StringName,player: Node3D) -> void:
	var door: Node3D = rooms.doors.get(str(action)) if is_instance_valid(rooms) else null
	if not door or transitioning() or not contains(player.global_position) or door.global_position.distance_to(player.global_position)>C.USE_REACH:
		return
	var id := str(action)
	if _utility_doors.has(id) and _utility_doors[id].is_running():
		return
	var opening: bool = not door.opened
	Sounds.play_at(self,&"bar_creak" if opening else &"latch",door.global_position,7.0,-17.0,1.25 if opening else 0.9)
	var tween := create_tween()
	_utility_doors[id] = tween
	tween.tween_method(func(t:float): _set_door(door,DoorState.OPENING if opening else DoorState.CLOSING,t),
		0.0 if opening else 1.0,1.0 if opening else 0.0,C.HOUSE_OPEN)
	tween.finished.connect(func(): _set_door(door,DoorState.OPEN if opening else DoorState.CLOSED,1.0 if opening else 0.0))


func debug(command: String,player: Node3D,extra := "") -> String:
	if not is_instance_valid(rooms) or not is_instance_valid(player) or not player.is_multiplayer_authority() or transitioning():
		return "Bar ist gerade nicht verfügbar."
	world._show_panel(null)
	match command:
		"house": player.teleport_on_foot(outside)
		"stairs": player.teleport_on_foot(rooms.helix(0.0)+Vector3.UP*C.RIDER_CENTER)
		"cast":
			if not is_instance_valid(cast):
				return "Kein Figurenpaket installiert."
			# Fester Platz vor der Theke (Vespers Heimplatz), egal wo er gerade herumläuft.
			var figure: Node3D = cast.member(cast.owner_id)
			var room: Node3D = figure.get_parent()
			var home: Vector3 = room.to_global(figure._home[1])
			var front: Vector3 = room.global_basis*(Basis(Vector3.UP,float(figure._home[2]))*Vector3(0,0,-2.4))
			player.teleport_on_foot(home+front+Vector3.UP*C.RIDER_CENTER)
			var heading: Vector3 = home-player.global_position
			player.rotation.y = atan2(-heading.x,-heading.z)
			player._view_yaw = player.rotation.y
			player._sync_cameras()
			return "Bar: heute da sind %s" % cast.present_names()
		"park":
			if not is_instance_valid(cast):
				return "Kein Figurenpaket installiert."
			var target := ""
			for id in cast.disguised:
				if extra.is_empty() or id==extra or str(cast.characters[id].NAME).to_lower()==extra:
					target = id
					break
			if target.is_empty():
				return "Keine verkleidete Händlerin gefunden. Heute im Park: %s" % (", ".join(cast.disguised.keys()) if not cast.disguised.is_empty() else "niemand")
			var hidden: Node3D = cast.disguised[target]
			var front: Vector3 = hidden.global_position-hidden.global_basis.z*5.0
			player.teleport_on_foot(front+Vector3.UP*(C.RIDER_CENTER+0.2))
			var look: Vector3 = hidden.global_position-front
			player.rotation.y = atan2(-look.x,-look.z)
			player._view_yaw = player.rotation.y
			player._sync_cameras()
			return "Park: %s sitzt 5 m vor dir. Näher als 2,6 m – und sie ist weg." % cast.characters[target].NAME
		"rotate":
			return cast.rotate_roster() if is_instance_valid(cast) else "Kein Figurenpaket installiert."
		"enter":
			player.teleport_on_foot(outside)
			use(player,true)
		"exit":
			player.teleport_on_foot(rooms.east.to_global(Vector3(0,C.RIDER_CENTER,-C.BAR_MARGIN)))
			use(player,false)
	return "Bar: "+command
