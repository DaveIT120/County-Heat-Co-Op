extends Node3D

const Passenger := preload("res://county_train_passenger.gd")
const DURATION := 2.45
const HANDOFF := 0.89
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
	_bar_blend = 0.0
	_rider._set_third_person(false)
	_view.fov = _entry_fov
	_view.global_transform = initial
	_view.make_current()
	for i in 4:
		var actor := Passenger.new()
		actor.name = "WagonPassenger%d" % (i+1)
		_seated_coach.add_child(actor)
		actor.setup(i,train.companion_seat(i))
		_passengers.append(actor)
	set_process(true)
	_update_overlay(0.0)


func boarding() -> bool:
	return is_instance_valid(_rider) and _elapsed<DURATION


func active() -> bool:
	return is_instance_valid(_rider)


func finish() -> void:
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
	if _elapsed<DURATION:
		_elapsed += delta
		if _elapsed<DURATION:
			_blend_camera()
		else:
			_rider.camera.make_current()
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
	_fade.color.a = smoothstep(0.62,HANDOFF-0.045,_elapsed)*(1.0-smoothstep(HANDOFF+0.045,1.14,_elapsed))
	_label.position = _bottom.position
	_label.size = _bottom.size
	_label.modulate.a = smoothstep(1.03,1.51,_elapsed)
	_label.text = "Nächster Halt  "+world.transit.next_stop_name(world.transit.lines[_rider.transit_seat.x]) if _rider.transit_seat.x>=0 else ""
