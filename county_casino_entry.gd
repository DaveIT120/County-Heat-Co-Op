extends Node

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")

var world: Node3D
var _camera := Camera3D.new()
var _fade := ColorRect.new()
var _player: Node3D
var _site: Node3D
var _previous_camera: Camera3D
var _sequence: Tween
var _patron: Node3D
var _blackjack: Node3D
var _leaving := false
var _arrived := false
var _rig_visible := true


func setup(host: Node3D, interface: Node) -> void:
	world = host
	_camera.fov = 52.0
	add_child(_camera)
	interface.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color.TRANSPARENT
	_fade.hide()
	set_process(false)


func transitioning() -> bool:
	return is_instance_valid(_player)


func enter(action: StringName, player: Node3D) -> bool:
	if transitioning() or not is_instance_valid(player) or not player.is_multiplayer_authority() or player.health <= 0 or player.car_pose > 0.03:
		return false
	var site: Node3D = world.city.nearest_building(player.global_position,4.0)
	if not site or site.get_meta("kind","") != "casino":
		return false
	var door: Node3D = site.front_door
	if door.action != action:
		return false
	if door.global_position.distance_squared_to(player.global_position) > 3.2 * 3.2:
		return false
	if door.to_local(player.global_position).z <= 0.0:
		_begin(player,site,true)
		_sequence.tween_property(_fade,"color:a",1.0,0.28)
		_queue_arrival()
		return true
	var blackjack := site.get_node_or_null("CasinoStation_0_0_0") as Node3D
	var slots := site.get_node_or_null("CasinoStation_0_1_0") as Node3D
	var roulette := site.get_node_or_null("CasinoStation_0_2_0") as Node3D
	if not blackjack or not slots or not roulette:
		return false
	_begin(player,site,false)
	_blackjack = blackjack
	var front: float = site.footprint.y * 0.5
	_camera.look_at_from_position(site.to_global(Vector3(2.1,1.66,front+4.0)),door.global_position+Vector3.UP*1.52)
	_camera.make_current()
	world.field_site.interiors.set_casino_entrance(action,true)
	_sequence.tween_property(_camera,"global_position",site.to_global(Vector3(0,1.65,front+0.6)),0.85)
	_sequence.tween_property(_fade,"color:a",1.0,0.22)
	_sequence.tween_callback(_cards.bind(blackjack,false))
	_sequence.tween_property(_fade,"color:a",0.0,0.23)
	_sequence.tween_interval(0.61)
	_sequence.tween_callback(_cards.bind(blackjack,true))
	_sequence.tween_interval(0.73)
	_sequence.tween_callback(_slot_loss.bind(slots))
	_sequence.tween_interval(1.76)
	_sequence.tween_callback(_react_to_loss)
	_sequence.tween_interval(0.62)
	_sequence.tween_callback(_roulette.bind(roulette))
	_sequence.tween_interval(0.86)
	_sequence.tween_property(_fade,"color:a",1.0,0.26)
	_queue_arrival()
	return true


func _begin(player: Node3D, site: Node3D, leaving: bool) -> void:
	_player = player
	_site = site
	_leaving = leaving
	_arrived = false
	_previous_camera = get_viewport().get_camera_3d()
	_rig_visible = player.gear.rig.visible
	player.input_enabled = false
	player.gear._fire_pressed = false
	player.gear.pack_mount()
	player.gear.rig.hide()
	world.set_train_view(true)
	world.hint.hide()
	world.minimap.hide()
	_fade.color = Color.TRANSPARENT
	_fade.show()
	set_process(true)
	_sequence = create_tween()


func _queue_arrival() -> void:
	_sequence.tween_callback(_arrive)
	_sequence.tween_property(_fade,"color:a",0.0,0.3)
	_sequence.tween_callback(finish.bind(false))


func _arrive() -> void:
	if _arrived or not is_instance_valid(_player) or _player.health <= 0 or not is_instance_valid(_site):
		return
	_arrived = true
	world.field_site.interiors.set_casino_entrance(_site.front_door.action,false)
	var front: float = _site.footprint.y * 0.5
	var offset := 2.45 if _leaving else -2.8
	_player.teleport_on_foot(_site.to_global(Vector3(0,0.98,front+offset)))
	_player.face_service(_site.to_global(Vector3(0,1.50,front+offset*2.0)))
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()


func _cards(station: Node3D, reveal: bool) -> void:
	_camera.look_at_from_position(station.to_global(Vector3(0.80 if reveal else -0.75,1.64,-0.41)),
		station.to_global(Vector3(0,1.17,-1.62)))
	station.present({"hand":[8, 24],"dealer":[17,32] if reveal else [17,-1],"fresh":not reveal})


func _slot_loss(station: Node3D) -> void:
	_camera.look_at_from_position(station.to_global(Vector3(0.99,1.53,0.26)),
		station.to_global(Vector3(0,1.24,-0.73)))
	_patron = Crew.new()
	_site.add_child(_patron)
	_patron.global_position = station.to_global(Vector3(-0.19,0.78,-0.12))
	_patron.global_rotation.y = station.global_rotation.y
	_patron.build(Color("#793e5f"),false,"",{"style":1})
	_patron.dealer_pose(0.42,0.72)
	station.present({"symbols":[0,1,3]})


func _react_to_loss() -> void:
	if not is_instance_valid(_patron):
		return
	var reaction := create_tween()
	reaction.tween_method(_dejected_pose,0.0,1.0,0.55)


func _dejected_pose(weight: float) -> void:
	if is_instance_valid(_patron):
		_patron.dealer_pose(weight,0.0)
		_patron._head.rotation.x = weight * 0.48


func _roulette(station: Node3D) -> void:
	_camera.look_at_from_position(station.to_global(Vector3(-0.74,2.1,-0.80)),
		station.to_global(Vector3(-0.63,1.12,-1.55)))
	station.present({"pocket":17})


func _process(_delta: float) -> void:
	if not is_instance_valid(_player) or _player.health <= 0:
		finish(false)


func finish(arrive: bool) -> void:
	if not _fade.visible:
		return
	if _sequence and _sequence.is_running():
		_sequence.kill()
	if is_instance_valid(_blackjack):
		_blackjack.clear_cards()
	_blackjack = null
	if is_instance_valid(_patron):
		_patron.queue_free()
		_patron = null
	if is_instance_valid(_player):
		if arrive:
			_arrive()
		elif not _arrived and not _leaving and is_instance_valid(_site):
			world.field_site.interiors.set_casino_entrance(_site.front_door.action,false)
		_player.gear.rig.visible = _rig_visible
		_player.input_enabled = world._active_panel == null
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	else:
		_camera.clear_current()
	_player = null
	_site = null
	_previous_camera = null
	_fade.hide()
	set_process(false)
	world.set_train_view(false)
	world.hint.visible = world._active_panel == null
	world.minimap.visible = world._active_panel == null
