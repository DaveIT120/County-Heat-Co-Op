extends Node3D

const Sounds := preload("res://field_audio.gd")
const Passenger := preload("res://county_train_passenger.gd")
const DURATION := 2.45
const HANDOFF := 0.89
const EXIT_DURATION := 2.50
const WALK_STRIDE := 0.63
var world: Node3D
var _view := Camera3D.new()
var _cabin_roll := AudioStreamPlayer.new()
var _cabin_cue := AudioStreamPlayer.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _fade := ColorRect.new()
var _label := Label.new()
var _clock := Label.new()
var _root := Control.new()
var _rider: Node3D
var _vehicle: Node3D
var _entry_coach: Node3D
var _seated_coach: Node3D
var _entry_pose: Transform3D
var _entry_fov := 69.0
var _seat := -1
var _elapsed := DURATION
var _bar_blend := 0.0
var _look_was_third := false
var _passengers: Array[Node3D] = []
var _exiting := false
var _exit_frame: Transform3D
var _exit_pose: Transform3D
var _exit_target: Vector3
var _last_stop := -1
var _has_departed := false
var _event_until := 0.0
var _caption := ""
var _caption_tick := 0.0
var _arrival_visit := 0
var _announced_visit := -1
var _cabin_closing := false
var _walk_segment := -1
var _step := 0
var _entry_walk_distance := 0.0


func setup(host: Node3D) -> void:
	world = host
	add_child(_view)
	_view.fov = 69.0
	_view.near = 0.045
	for voice in [_cabin_roll,_cabin_cue]:
		voice.bus = &"Effects"
		add_child(voice)
	var canvas := CanvasLayer.new()
	canvas.layer = 4
	add_child(canvas)
	canvas.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for rect in [_top,_bottom,_fade]:
		rect.color = Color.BLACK
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(rect)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size",19)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_label)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock.add_theme_font_size_override("font_size",18)
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_clock)
	_root.hide()
	set_process(false)


func start(rider: Node3D, train: Node3D, seat: int) -> void:
	finish()
	_rider = rider
	_vehicle = train
	_seat = seat
	_look_was_third = rider.third_person
	var active := get_viewport().get_camera_3d()
	var initial: Transform3D = active.global_transform if active else rider.camera.global_transform
	_entry_fov = active.fov if active else rider.camera.fov
	_entry_coach = train.coaches[train.nearest_door(rider.global_position)]
	_seated_coach = train.coaches[train.wagon_for_seat(seat)]
	_entry_pose = _entry_coach.global_transform.affine_inverse()*initial
	var feet: Vector3 = _entry_coach.to_local(rider.global_position)
	var threshold := Vector2(_entry_coach._coach_width*0.5+0.21,-_entry_coach.door_offset)
	_entry_walk_distance = Vector2(feet.x,feet.z).distance_to(threshold)
	_walk_segment = -1
	_elapsed = 0.0
	_last_stop = -1
	_has_departed = false
	_caption_tick = 0.0
	_event_until = 0.0
	_bar_blend = 0.0
	_rider._set_third_person(false)
	_view.fov = _entry_fov
	_view.global_transform = initial
	_view.make_current()
	var service: Dictionary = world.transit.lines[rider.transit_seat.x]
	_last_stop = int(service.stop)
	_arrival_visit = int(service.get("rail_visit",0))
	_announced_visit = -1
	_cabin_closing = false
	set_process(true)
	_update_overlay(0.0)
	if not service.has("rail"):
		return
	var seats := range(train.companion_capacity())
	var random := RandomNumberGenerator.new()
	random.seed = hash([service.code,roundi(service.get("departure",0.0)),train.wagon_for_seat(seat)])
	for i in random.randi_range(4,7):
		var actor := Passenger.new()
		actor.name = "WagonPassenger%d" % (i+1)
		_seated_coach.add_child(actor)
		var slot := random.randi_range(0,seats.size()-1)
		actor.setup(i,train.companion_seat(seats[slot]))
		seats.remove_at(slot)
		_passengers.append(actor)


func boarding() -> bool:
	return is_instance_valid(_rider) and not _exiting and _elapsed<DURATION


func transitioning() -> bool:
	return _exiting or boarding()


func start_exit(at: Vector3) -> void:
	_exiting = true
	_walk_segment = -1
	_elapsed = 0.0
	_exit_frame = _seated_coach.global_transform
	_exit_pose = _exit_frame.affine_inverse()*_rider.camera.global_transform
	_exit_target = _exit_frame.affine_inverse()*(at+Vector3.UP*_rider._eye_offset.y)
	_view.global_transform = _rider.camera.global_transform
	_view.fov = _rider.camera.fov
	_view.make_current()


func active() -> bool:
	return is_instance_valid(_rider)


func finish() -> void:
	_cabin_roll.stop()
	_cabin_cue.stop()
	_exiting = false
	if is_instance_valid(_rider):
		_rider._set_third_person(_look_was_third)
	for actor in _passengers:
		if is_instance_valid(actor):
			actor.hide()
			actor.queue_free()
	_passengers.clear()
	_rider = null
	_vehicle = null
	_root.hide()
	set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_rider) or not is_instance_valid(_vehicle):
		finish()
		return
	if _exiting:
		_elapsed += delta
		if _elapsed>=EXIT_DURATION:
			var rider := _rider
			finish()
			world.set_train_view(false)
			rider.input_enabled = world._active_panel==null
			return
		_blend_exit()
		_update_cabin_audio({})
		_update_overlay(delta)
		return
	if _elapsed<DURATION:
		_elapsed += delta
		if _elapsed<DURATION:
			_blend_camera()
		else:
			_rider.camera.make_current()
	_update_caption(delta)
	_update_cabin_audio(world.transit.lines[_rider.transit_seat.x])
	_update_overlay(delta)


func _blend_camera() -> void:
	_view.fov = lerpf(_entry_fov,_rider.camera.fov,smoothstep(0.0,DURATION,_elapsed))
	if _elapsed<HANDOFF:
		var door := Vector3(_entry_coach._coach_width*0.5+0.21,1.63,-_entry_coach.door_offset)
		var heading := Basis.looking_at(Vector3(-1,0.03,0.14))
		var blend := smoothstep(0.0,HANDOFF,_elapsed)
		var pose := _entry_pose.interpolate_with(Transform3D(heading,door),blend)
		_view.global_transform = _entry_coach.global_transform*_walk_pose(pose,0,blend,_entry_walk_distance,false)
		return
	var seated := _seated_coach.to_local(_vehicle.seat(_seat))
	var approach := smoothstep(HANDOFF,1.79,_elapsed)
	var hallway := Vector3(0.33,1.66,-_seated_coach.door_offset+0.12).lerp(
		Vector3(0.04,1.67,seated.z-0.05),approach)
	var aisle := Transform3D(Basis.looking_at(Vector3(0.03,-0.035,1)),hallway)
	var finish_blend := smoothstep(1.59,DURATION,_elapsed)
	var destination: Transform3D = _seated_coach.global_transform.affine_inverse()*_rider.camera.global_transform
	var pose := aisle.interpolate_with(destination,finish_blend)
	var metres := absf(seated.z+_seated_coach.door_offset)
	_view.global_transform = _seated_coach.global_transform*_walk_pose(pose,1,approach,metres,true,1.0-finish_blend)


func _blend_exit() -> void:
	var aisle := Transform3D(Basis.looking_at(Vector3(0.2,0,-1)),Vector3(0,1.68,_exit_pose.origin.z))
	var door := Transform3D(Basis.looking_at(Vector3(1,-0.05,0)),Vector3(0.33,1.68,-_seated_coach.door_offset))
	var outside := Transform3D(Basis.looking_at(Vector3(1,-0.05,0.25)),_exit_target)
	var progress := smoothstep(0.0,0.77,_elapsed)
	var pose := _exit_pose.interpolate_with(aisle,progress)
	if _elapsed>=1.64:
		progress = smoothstep(1.64,EXIT_DURATION,_elapsed)
		pose = door.interpolate_with(outside,progress)
		pose = _walk_pose(pose,4,progress,door.origin.distance_to(outside.origin),false)
	elif _elapsed>=0.77:
		progress = smoothstep(0.77,1.64,_elapsed)
		pose = aisle.interpolate_with(door,progress)
		pose = _walk_pose(pose,3,progress,aisle.origin.distance_to(door.origin),true)
	else:
		pose = _walk_pose(pose,2,progress,absf(_exit_pose.origin.x),true)
	_view.global_transform = _exit_frame*pose


func _walk_pose(pose: Transform3D,segment: int,progress: float,metres: float,inside: bool,strength := 1.0) -> Transform3D:
	if _walk_segment!=segment:
		_walk_segment = segment
		_step = 0
	var distance := minf(metres,2.55)*progress
	var step := floori((distance+0.24)/WALK_STRIDE)
	if step>_step and progress<0.98:
		_step = step
		Sounds.play_effect(self,&"walk",-13.0 if inside else -10.0,randf_range(0.94,1.05))
	var phase := distance*TAU/WALK_STRIDE
	var weight := smoothstep(0.0,0.12,progress)*(1.0-smoothstep(0.84,1.0,progress))*strength
	pose.origin += Vector3.UP*sin(phase)*0.031*weight
	pose.origin += pose.basis.x*sin(phase*0.5)*0.022*weight
	pose.basis *= Basis(Vector3.BACK,sin(phase*0.5)*0.018*weight)
	return pose


func cabin_mix(train: Node3D) -> float:
	if train!=_vehicle or not is_instance_valid(_rider):
		return 0.0
	if _exiting:
		return 1.0-smoothstep(1.45,2.18,_elapsed)
	return smoothstep(HANDOFF-0.09,HANDOFF+0.18,_elapsed)


func _update_cabin_audio(line: Dictionary) -> void:
	var mix := cabin_mix(_vehicle)
	var moving: bool = line.has("rail") and line.stop<0 and line.speed>1.3
	var gain := linear_to_db(maxf(mix,0.001))
	if moving and mix>0.015:
		if _cabin_roll.stream==null:
			_cabin_roll.stream = Sounds.track(&"train_roll")
		var speed_mix := clampf(float(line.speed)/float(line.limit),0.0,1.0)
		_cabin_roll.volume_db = lerpf(-27.0,-16.0,speed_mix)+gain
		_cabin_roll.pitch_scale = lerpf(0.87,1.07,speed_mix)
		if not _cabin_roll.playing:
			_cabin_roll.play()
	elif _cabin_roll.playing:
		_cabin_roll.stop()
	if _cabin_cue.playing:
		if mix<=0.015:
			_cabin_cue.stop()
		else:
			_cabin_cue.volume_db = -10.0+gain


func _play_cabin_event(event: StringName) -> void:
	var mix := cabin_mix(_vehicle)
	if mix<=0.015:
		return
	_cabin_cue.stream = Sounds.track(event)
	_cabin_cue.volume_db = -10.0+linear_to_db(mix)
	_cabin_cue.play()



func _update_caption(delta: float) -> void:
	if _rider.transit_seat.x<0:
		return
	var line: Dictionary = world.transit.lines[_rider.transit_seat.x]
	var current: int = line.stop
	var now: float = world.clock.seconds()
	var closing: bool = current>=0 and line.dwell>0.60 and line.dwell<4.2
	var visit := int(line.get("rail_visit",0))
	if line.has("rail") and current>=0 and float(line.speed)<=0.15 and visit>_arrival_visit:
		_arrival_visit = visit
		_play_cabin_event(&"train_arrive")
	elif line.has("rail") and _last_stop>=0 and current<0:
		_play_cabin_event(&"train_depart")
	elif line.has("rail") and closing and not _cabin_closing:
		_play_cabin_event(&"train_door")
	_cabin_closing = closing
	if current>=0:
		var name_value: String = line.stops[current].name
		if _has_departed and _last_stop<0:
			_event_until = now+4.4
		var verb := "Ankunft" if _has_departed and now<_event_until else "Am Halt"
		_caption = verb+" · "+name_value
		if line.has("rail"):
			_caption += "   |   "+world.transit.departure_info(line,current)
		_caption_tick = 0.0
	elif _last_stop>=0:
		_has_departed = true
		_caption = "Abfahrt · "+str(line.stops[_last_stop].name)
		_event_until = now+4.0
	elif now>=_event_until:
		_caption_tick -= delta
		if _caption_tick<=0.0:
			_caption_tick = 0.45
			var target: int = world.transit.next_stop_index(line)
			if target>=0:
				var arrival: int = world.transit.eta(line,target)
				_caption = "Nächster Halt · %s   |   Ankunft in %d s" % [line.stops[target].name,arrival]
				if line.has("rail") and arrival>=2 and arrival<=7 and _announced_visit!=visit:
					_announced_visit = visit
					_play_cabin_event(&"train_announcement")
	_last_stop = current


func _update_overlay(delta: float) -> void:
	_root.visible = world._active_panel==null
	if not _root.visible:
		return
	_bar_blend = move_toward(_bar_blend,1.0,delta*3.1)
	var viewport_size := _root.size
	var height := minf(viewport_size.y*0.098,84.0)*smoothstep(0.0,1.0,_bar_blend)
	_top.size = Vector2(viewport_size.x,height)
	_bottom.position = Vector2(0,viewport_size.y-height)
	_bottom.size = Vector2(viewport_size.x,height)
	_fade.color.a = 0.0 if _exiting else smoothstep(0.62,HANDOFF-0.045,_elapsed)*(1.0-smoothstep(HANDOFF+0.045,1.14,_elapsed))
	_label.position = _bottom.position
	_label.size = _bottom.size
	_label.modulate.a = 1.0-smoothstep(1.64,EXIT_DURATION,_elapsed) if _exiting else smoothstep(1.03,1.51,_elapsed)
	_label.text = _caption
	_clock.position = Vector2.ZERO
	_clock.size = Vector2(maxf(0.0,_top.size.x-24.0),_top.size.y)
	_clock.modulate.a = _label.modulate.a
	_clock.text = world.clock.label()
