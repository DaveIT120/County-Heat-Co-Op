extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Pistol := preload("res://pistol_spec.gd")
const Car := preload("res://field_car.gd")

var car: Car
var _loot: Dictionary = {}
var _targets: Array[Node3D] = []
var _target_tweens: Dictionary = {}
var _last_shot: Dictionary = {}


func _ready() -> void:
	car = Car.new()
	car.name = "CountySedan"
	car.position = Vector3(-5.1, _ground(-5.1, 5.2) + 0.06, 5.2)
	add_child(car)
	_build_table()
	for index in range(3):
		var x := 2.8 + index * 2.5
		var z := -5.5 - index * 2.5
		_build_target(Vector3(x, _ground(x, z), z), index)


func _ground(x: float, z: float) -> float:
	var landscape := get_parent().get_node_or_null("Landscape")
	return landscape._ground_y(x, z) if landscape else 0.0


func _build_table() -> void:
	var table := StaticBody3D.new()
	table.position = Vector3(0, _ground(0, 5.6), 5.6)
	add_child(table)
	var wood := Props.material("#66523e")
	var trim := Props.material("#32352f")
	var rubber := Props.material("#2c3535")
	var amber := Props.material("#ad9257")
	Props.solid_box(table, Vector3(2.40, 0.90, 0.83), Vector3(0, 0.45, 0))
	Props.box(table, Vector3(2.40, 0.11, 0.83), Vector3(0, 0.845, 0), wood)
	for x in [-1.03, 1.03]:
		for z in [-0.29, 0.29]:
			Props.box(table, Vector3(0.10, 0.80, 0.11), Vector3(x, 0.40, z), trim)
	Props.box(table, Vector3(0.57, 0.018, 0.33), Vector3(-0.88, 0.91, 0.0), rubber)
	var display_gun := Props.pivot(table, Vector3(-0.86, 0.96, 0.05))
	display_gun.rotation.z = PI * 0.5
	Pistol.build(display_gun)
	_add_loot(table, display_gun, &"pistol", 1, Vector3(-0.86, 0.99, 0.025))

	for entry in [[&"rounds", 36, -0.36, "#9d8050"], [&"dot", 1, 0.08, "#657e76"],
			[&"extended", 1, 0.50, "#6a7074"], [&"brake", 1, 0.92, "#674e43"]]:
		var item: StringName = entry[0]
		var pack := Props.pivot(table, Vector3(float(entry[2]), 0.94, 0.02))
		Props.box(pack, Vector3(0.24, 0.080, 0.23), Vector3.ZERO, Props.material(entry[3]))
		Props.box(pack, Vector3(0.12, 0.003, 0.10), Vector3(0, 0.042, 0.012), amber)
		_add_loot(table, pack, item, entry[1], pack.position + Vector3(0, 0.02, 0))


func _add_loot(table: Node3D, model: Node3D, item: StringName, quantity: int, at: Vector3) -> void:
	var trigger := Props.area(table, Vector3(0.32, 0.18, 0.31), at, item)
	_loot[item] = {"area": trigger, "visual": model, "quantity": quantity, "initial": quantity}


func reset_session() -> void:
	car.reset_session()
	_last_shot.clear()
	for entry in _loot.values():
		entry.quantity = entry.initial
		_set_loot_visible(entry, true)


func take(item: StringName, gear: Node) -> void:
	if not _loot.has(item) or int(_loot[item].quantity) <= 0:
		return
	var entry: Dictionary = _loot[item]
	entry.quantity -= gear.take_loot(item, entry.quantity)
	if entry.quantity == 0:
		_set_loot_visible(entry, false)


func _set_loot_visible(entry: Dictionary, shown: bool) -> void:
	entry.visual.visible = shown
	entry.area.collision_layer = 2 if shown else 0


func looked_at(player: CharacterBody3D) -> StringName:
	var view := get_viewport().get_camera_3d()
	if not view:
		return &""
	var eye := player.global_position + Vector3.UP * 0.66
	var query := PhysicsRayQueryParameters3D.create(view.global_position, view.global_position - view.global_basis.z * 9.0, 3)
	var ignored: Array[RID] = [player.get_rid()]
	if player.car_pose > 0.8:
		ignored.append(car.get_rid())
	query.exclude = ignored
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or eye.distance_to(hit.position) > (1.45 if player.car_pose > 0.8 else 3.2):
		return &""
	return hit.collider.get_meta("interaction", &"")


func fire(player: CharacterBody3D, accuracy: float) -> void:
	var view := get_viewport().get_camera_3d()
	var from := player.global_position + Vector3.UP * 0.64
	var aim := view.global_position - view.global_basis.z * Pistol.RANGE
	var view_hit := _ray(view.global_position, aim)
	if not view_hit.is_empty():
		aim = view_hit.position
	var direction := (aim - from).normalized()
	direction = (direction + view.global_basis.x * randf_range(-accuracy, accuracy) + view.global_basis.y * randf_range(-accuracy, accuracy)).normalized()
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_unique_id(), from, direction)
	else:
		_request_shot.rpc_id(1, from, direction)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


@rpc("any_peer", "call_remote", "reliable")
func _request_shot(from: Vector3, direction: Vector3) -> void:
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_remote_sender_id(), from, direction)


func _resolve_shot(peer: int, from: Vector3, direction: Vector3) -> void:
	var shooter := get_parent().get_node_or_null("Players/%d" % peer) as Node3D
	if shooter == null or not from.is_finite() or not direction.is_finite():
		return
	if shooter.global_position.distance_to(from) > 4.0 or not is_equal_approx(direction.length(), 1.0):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_shot.get(peer, -1000)) < 120:
		return
	_last_shot[peer] = now
	var hit := _ray(from, from + direction * Pistol.RANGE)
	var target_id := -1
	if not hit.is_empty():
		target_id = hit.collider.get_meta("target_index", -1)
	var impact: Vector3 = hit.get("position", from + direction * Pistol.RANGE)
	_shot_effect(from, impact, target_id, not hit.is_empty())
	if not multiplayer.get_peers().is_empty():
		_shot_effect.rpc(from, impact, target_id, not hit.is_empty())


@rpc("authority", "call_remote", "unreliable")
func _shot_effect(from: Vector3, impact: Vector3, target_id: int, hit: bool) -> void:
	var emitter := AudioStreamPlayer3D.new()
	emitter.stream = Sounds.track(&"shot")
	emitter.volume_db = -6
	emitter.max_distance = 90
	add_child(emitter)
	emitter.global_position = from
	emitter.finished.connect(emitter.queue_free)
	emitter.play()
	if hit:
		var spark := Props.box(self, Vector3(0.055, 0.055, 0.055), to_local(impact), Props.material("#f7b467"))
		create_tween().tween_callback(spark.queue_free).set_delay(0.12)
	if target_id >= 0 and target_id < _targets.size():
		_react_to_hit(target_id)


func _build_target(at: Vector3, index: int) -> void:
	var stand := Props.pivot(self, at)
	var trim := Props.material("#4b4741")
	Props.box(stand, Vector3(0.09, 1.16, 0.10), Vector3(0, 0.58, 0), trim)
	Props.box(stand, Vector3(0.65, 0.055, 0.40), Vector3(0, 0.025, 0), trim)
	var plate := StaticBody3D.new()
	plate.position = Vector3(0, 1.12, 0)
	plate.set_meta("target_index", index)
	stand.add_child(plate)
	Props.solid_box(plate, Vector3(0.47, 0.55, 0.085), Vector3(0, 0.27, 0))
	Props.box(plate, Vector3(0.47, 0.55, 0.073), Vector3(0, 0.27, 0), Props.material("#bc7951", 0.32))
	var center := Props.cylinder(plate, 0.115, 0.015, Vector3(0, 0.29, 0.041), Props.material("#efd6a5"))
	center.rotation.x = PI * 0.5
	_targets.append(plate)


func _react_to_hit(index: int) -> void:
	var previous: Tween = _target_tweens.get(index)
	if previous:
		previous.kill()
	var effect := create_tween().set_trans(Tween.TRANS_SINE)
	_target_tweens[index] = effect
	effect.tween_property(_targets[index], "rotation:x", -1.33, 0.22)
	effect.tween_interval(0.7)
	effect.tween_property(_targets[index], "rotation:x", 0.0, 0.33)
