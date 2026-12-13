extends Node3D

const Passenger := preload("res://county_train_passenger.gd")
const DURATION := 2.45
const HANDOFF := 0.89
const EXIT_DURATION := 2.50
var world: Node3D
var _view := Camera3D.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _fade := ColorRect.new()
var _label := Label.new()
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


func setup(host: Node3D) -> void:
	world = host
	add_child(_view)
	_view.fov = 69.0
	_view.near = 0.045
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
	var seats := range(train.companion_capacity())
	var service: Dictionary = world.transit.lines[rider.transit_seat.x]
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
	set_process(true)
	_update_overlay(0.0)


func boarding() -> bool:
	return is_instance_valid(_rider) and not _exiting and _elapsed<DURATION


func transitioning() -> bool:
	return _exiting or boarding()


func start_exit(at: Vector3) -> void:
	_exiting = true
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
		_update_overlay(delta)
		return
	if _elapsed<DURATION:
		_elapsed += delta
		if _elapsed<DURATION:
			_blend_camera()
		else:
			_rider.camera.make_current()
	_update_caption(delta)
	_update_overlay(delta)


func _blend_camera() -> void:
	_view.fov = lerpf(_entry_fov,_rider.camera.fov,smoothstep(0.0,DURATION,_elapsed))
	if _elapsed<HANDOFF:
		var door := Vector3(_entry_coach._coach_width*0.5+0.21,1.63,-_entry_coach.door_offset)
		var heading := Basis.looking_at(Vector3(-1,0.03,0.14))
		var blend := smoothstep(0.0,HANDOFF,_elapsed)
		_view.global_transform = _entry_coach.global_transform*_entry_pose.interpolate_with(Transform3D(heading,door),blend)
		return
	var seated := _seated_coach.to_local(_vehicle.seat(_seat))
	var approach := smoothstep(HANDOFF,1.79,_elapsed)
	var hallway := Vector3(0.33,1.66,-_seated_coach.door_offset+0.12).lerp(
		Vector3(0.04,1.67,seated.z-0.05),approach)
	hallway.y += sin(approach*TAU*1.8)*0.024*(1.0-approach)
	var aisle := Transform3D(Basis.looking_at(Vector3(0.03,-0.035,1)),hallway)
	var finish_blend := smoothstep(1.59,DURATION,_elapsed)
	var destination: Transform3D = _seated_coach.global_transform.affine_inverse()*_rider.camera.global_transform
	_view.global_transform = _seated_coach.global_transform*aisle.interpolate_with(destination,finish_blend)


func _blend_exit() -> void:
	var aisle := Transform3D(Basis.looking_at(Vector3(0.2,0,-1)),Vector3(0,1.68,_exit_pose.origin.z))
	var door := Transform3D(Basis.looking_at(Vector3(1,-0.05,0)),Vector3(0.33,1.68,-_seated_coach.door_offset))
	var outside := Transform3D(Basis.looking_at(Vector3(1,-0.05,0.25)),_exit_target)
	var pose := _exit_pose.interpolate_with(aisle,smoothstep(0.0,0.77,_elapsed))
	if _elapsed>=0.77:
		pose = aisle.interpolate_with(door,smoothstep(0.77,1.64,_elapsed))
	if _elapsed>=1.64:
		pose = door.interpolate_with(outside,smoothstep(1.64,EXIT_DURATION,_elapsed))
	_view.global_transform = _exit_frame*pose


func _update_caption(delta: float) -> void:
	if _rider.transit_seat.x<0:
		return
	var line: Dictionary = world.transit.lines[_rider.transit_seat.x]
	var current: int = line.stop
	var now: float = world.clock.seconds()
	if current>=0:
		var name_value: String = line.stops[current].name
		if _has_departed and _last_stop<0:
			_event_until = now+4.4
		var verb := "Ankunft" if _has_departed and now<_event_until else "Am Halt"
		_caption = verb+" · "+name_value+"   |   "+world.transit.departure_info(line,current)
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
				_caption = "Nächster Halt · %s   |   Ankunft in %d s" % [line.stops[target].name,world.transit.eta(line,target)]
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
