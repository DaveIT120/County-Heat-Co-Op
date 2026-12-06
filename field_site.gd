extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Car := preload("res://field_car.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Models := preload("res://weapon_models.gd")
const Items := preload("res://item_models.gd")
const Outfits := preload("res://outfit_catalog.gd")
const PoliceOfficer := preload("res://police_officer.tscn")
const VehicleParts := preload("res://vehicle_parts.gd")
const Tracer := preload("res://shot_tracer.gd")
const IMPACT_SHADER := preload("res://bullet_hole.gdshader")
const MAX_HOLES := 128
const NEAR_DISTANCE := 1.45
const RANGE_CENTER := Vector2(548.0, -575.0)
const RANGE_SIZE := Vector2(41.0, 52.0)
const ENTER_RANGE := &"enter_shooting_range"
const LEAVE_RANGE := &"leave_shooting_range"

var car: Car
var _officer: StaticBody3D
@onready var _landscape: Node3D = get_parent().get_node("Landscape")
var _loot: Dictionary = {}
var _targets: Array[Node3D] = []
var _target_tweens: Dictionary = {}
var _last_shot: Dictionary = {}
var _dropped_count := 0
var _holes: Array[MeshInstance3D] = []
var _mount: Vector3
var _dummy_labels: Dictionary = {}
var _dummy_hits := PackedInt32Array()
var _range_floor := 0.0
var _travel_buttons: Dictionary = {}
var _town_arrival: Vector3
var _range_arrival: Vector3
var _hole_mesh: QuadMesh
var _hole_surface: ShaderMaterial


func _ready() -> void:
	car = Car.new()
	car.name = "CountySedan"
	car.position = Vector3(-5.1, _ground(-5.1, 5.2) + 0.06, 5.2)
	add_child(car)
	_build_service_loot()
	_build_spawn_button()
	_officer = PoliceOfficer.instantiate() as StaticBody3D
	_officer.position = Vector3(4.65, _ground(4.65, 3.8), 3.8)
	_officer.rotation.y = PI
	add_child(_officer)
	_build_range()
	_dummy_hits.resize(_targets.size())
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.075, 0.075)
	_hole_surface = ShaderMaterial.new()
	_hole_surface.shader = IMPACT_SHADER


func _ground(x: float, z: float) -> float:
	var landscape := get_parent().get_node_or_null("Landscape")
	return landscape._ground_y(x, z) if landscape else 0.0


func _build_service_loot() -> void:
	var center := Vector3(-8.1, _ground(-8.1, 4.1), 4.1)
	var stand := Props.pivot(self, center)
	stand.name = "VehicleSupplies"
	Props.box(stand, Vector3(1.7, 0.16, 1.0), Vector3(0, 0.08, 0), Props.material("#665441"))
	var index := 0
	for item in VehicleParts.PARTS:
		var at := Vector3(-0.56 + float(index % 3) * 0.56, 0.23, -0.27 + float(index / 3) * 0.53)
		var model := Props.pivot(stand, at)
		Items.build(model, item)
		var quantity := int(VehicleParts.item(item).stack)
		_add_loot(stand, model, item, item, quantity, at + Vector3.UP * 0.08, Vector3(0.45, 0.43, 0.44))
		index += 1
	_post_sign(stand, Vector3(0, 0, -0.63), "WERKSTATT", 2.45)


func _build_spawn_button() -> void:
	var table_x := 1.85
	var table_z := 3.80
	var table := _bench(Vector3(table_x, _ground(table_x, table_z), table_z), 1.48, 0.86)
	table.name = "ShootingRangeTeleportTable"
	_red_button(table, Vector3(0, 0.91, 0.05), ENTER_RANGE)
	_post_sign(self, Vector3(table_x, _ground(table_x, table_z - 0.63), table_z - 0.63), "SHOOTING RANGE", 3.15)
	_town_arrival = Vector3(table_x, _ground(table_x, table_z + 2.14), table_z + 2.14)


func _range_position(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(RANGE_CENTER.x + x, _range_floor + y, RANGE_CENTER.y + z)


func _build_range() -> void:
	for x in [-RANGE_SIZE.x * 0.5, 0.0, RANGE_SIZE.x * 0.5]:
		for z in [-RANGE_SIZE.y * 0.5, 0.0, RANGE_SIZE.y * 0.5]:
			_range_floor = maxf(_range_floor, _ground(RANGE_CENTER.x + x, RANGE_CENTER.y + z))
	_range_floor += 0.10
	var deck := StaticBody3D.new()
	deck.name = "ShootingRange"
	add_child(deck)
	deck.position = _range_position(0, 0)
	var surface := Props.material("#4b5350")
	var trim := Props.material("#333e3c")
	var backstop := Props.material("#746856")
	var lines := Props.material("#b6a777")
	var deck_size := Vector3(RANGE_SIZE.x, 0.44, RANGE_SIZE.y)
	Props.solid_box(deck, deck_size, Vector3(0, -0.22, 0))
	Props.box(deck, deck_size, Vector3(0, -0.22, 0), surface)
	_range_wall(deck, Vector3(40.0, 4.0, 1.1), Vector3(0, 2.0, -24.8), backstop)
	_range_wall(deck, Vector3(0.65, 1.66, 34.0), Vector3(-19.7, 0.83, -7.7), trim)
	_range_wall(deck, Vector3(0.65, 1.66, 34.0), Vector3(19.7, 0.83, -7.7), trim)
	Props.box(deck, Vector3(33.0, 0.014, 0.12), Vector3(0, 0.008, -2.0), lines)
	for lane in range(5):
		var x := (lane - 2) * 5.4
		Props.box(deck, Vector3(0.085, 0.012, 2.0), Vector3(x - 2.7, 0.008, -0.94), lines)
		for row in range(3):
			var z := -8.0 - row * 6.4
			var stagger := (row - 1) * 1.66
			_build_dummy(_range_position(x + stagger, z))
	for index in range(3):
		_build_target(_range_position(13.9 + index * 1.85, -8.2 - index * 4.0), _targets.size())

	_post_sign(deck, Vector3(-0.9, 0, 16.4), "SHOOTING RANGE", 4.10)
	_post_sign(deck, Vector3(-10.7, 0, 14.43), "RETURN TO SPAWN", 2.90)
	var return_station := StaticBody3D.new()
	return_station.name = "ReturnStation"
	deck.add_child(return_station)
	return_station.position = Vector3(-10.7, 0, 15.0)
	Props.solid_box(return_station, Vector3(0.60, 0.92, 0.58), Vector3(0, 0.46, 0))
	Props.box(return_station, Vector3(0.60, 0.92, 0.58), Vector3(0, 0.46, 0), trim)
	_red_button(return_station, Vector3(0, 0.92, 0.02), LEAVE_RANGE)
	_range_arrival = _range_position(-6.3, 19.7)
	_build_armory()
	_build_clothing_table()


func _range_wall(deck: StaticBody3D, size: Vector3, at: Vector3, material: Material) -> void:
	Props.solid_box(deck, size, at)
	Props.box(deck, size, at, material)


func _post_sign(parent: Node3D, at: Vector3, title: String, width: float) -> void:
	var sign := Props.pivot(parent, at)
	var frame := Props.material("#2c3532")
	for side in [-1.0, 1.0]:
		Props.box(sign, Vector3(0.09, 2.24, 0.10), Vector3(side * (width * 0.5 - 0.16), 1.12, 0), frame)
	Props.box(sign, Vector3(width, 0.54, 0.11), Vector3(0, 2.06, 0), frame)
	var text := _sign(sign, Vector3(0, 2.06, 0.063), title)
	text.font_size = 66
	text.pixel_size = 0.0050
	text.modulate = Color("#ffde99")


func _red_button(parent: Node3D, at: Vector3, action: StringName) -> void:
	var button := Props.pivot(parent, at)
	var dark := Props.material("#343d3a")
	var cap := Props.material("#d52c27")
	cap.emission_enabled = true
	cap.emission = Color("#f84735")
	cap.emission_energy_multiplier = 0.32
	Props.cylinder(button, 0.23, 0.067, Vector3(0, 0.035, 0), dark)
	Props.cylinder(button, 0.163, 0.082, Vector3(0, 0.094, 0), cap)
	_travel_buttons[action] = Props.area(button, Vector3(0.49, 0.22, 0.49), Vector3(0, 0.12, 0), action)


func _build_armory() -> void:
	var mat := Props.material("#283731")
	var rows: Array[StaticBody3D] = []
	for row in range(3):
		rows.append(_bench(_range_position(-6.75, 11.6 - row * 2.7), 8.0, 1.16))
	var guns := Catalog.WEAPONS.keys()
	for index in range(guns.size()):
		var id: StringName = guns[index]
		var table := rows[index / 7]
		var spec := Catalog.weapon(id)
		var x := (index % 7 - 3) * 1.12
		Props.box(table, Vector3(0.94, 0.018, 0.99), Vector3(x, 0.914, 0), mat)
		var holder := Props.pivot(table, Vector3(x + 0.10, 0.962, 0.02))
		if not spec.mounted:
			holder.rotation = Vector3(0, -PI * 0.5, PI * 0.5)
		else:
			holder.position.y += 0.24
			_mount = holder.global_position + Vector3(0, 0, 1.0)
			var mount := Props.material("#414744", 0.45)
			Props.box(table, Vector3(0.52, 0.055, 0.65), Vector3(x, 0.936, -0.07), mount)
			Props.box(table, Vector3(0.22, 0.11, 0.25), Vector3(x, 1.014, -0.19), mount)
		Models.build(holder, id)
		var title := "%s\n%s" % [spec.name, Catalog.AMMO[spec.ammo][0]]
		if spec.mounted:
			title += "\nFIRE FROM MOUNT"
		var label: Label3D = _sign(table, Vector3(x, 0.98, 0.54), title)
		label.modulate = Color("#e1cc9a")
		_add_loot(table, holder, id, id, 1, Vector3(x, 1.025, 0.03), Vector3(0.99, 0.25, 0.99))

	var supplies: Array = Catalog.AMMO.keys() + Catalog.PARTS.keys()
	for row in range(ceili(float(supplies.size()) / 11.0)):
		var table := _bench(_range_position(0.50, 11.6 - row * 2.7), 6.0, 0.87)
		for column in range(11):
			var index := row * 11 + column
			if index >= supplies.size():
				break
			var id: StringName = supplies[index]
			var x := (column - 5.0) * 0.51
			var ammo := Catalog.AMMO.has(id)
			var data := Catalog.item(id)
			var pack := Props.pivot(table, Vector3(x, 0.979, 0.02))
			Items.build(pack, id)
			var title: String = Catalog.AMMO[id][0] if ammo else data.name
			_sign(table, Vector3(x, 0.956, 0.402), title)
			var quantity: int = data.stack * 2 if ammo else 3
			_add_loot(table, pack, id, id, quantity, pack.position + Vector3(0, 0.06, 0), Vector3(0.46, 0.25, 0.40))


func _build_clothing_table() -> void:
	var table := _bench(_range_position(7.7, 11.6), 4.26, 0.92)
	table.name = "ClothingTable"
	var stock := Outfits.ITEMS.keys()
	for index in stock.size():
		var id: StringName = stock[index]
		var x := (index - 2) * 0.77
		var model := Props.pivot(table, Vector3(x, 0.967, -0.04))
		Items.build(model, id)
		_sign(table, Vector3(x, 0.96, 0.39), Outfits.item(id).name)
		_add_loot(table, model, id, id, 1, Vector3(x, 1.05, 0), Vector3(0.66, 0.30, 0.62))


func _bench(at: Vector3, width: float, depth: float) -> StaticBody3D:
	var table := StaticBody3D.new()
	table.position = at
	add_child(table)
	Props.solid_box(table, Vector3(width, 0.90, depth), Vector3(0, 0.45, 0))
	Props.box(table, Vector3(width, 0.11, depth), Vector3(0, 0.845, 0), Props.material("#66523e"))
	for side in [-1.0, 1.0]:
		for leg in [-1.0, 1.0]:
			Props.box(table, Vector3(0.11, 0.81, 0.11), Vector3(side * (width * 0.5 - 0.12), 0.40, leg * (depth * 0.5 - 0.10)), Props.material("#32352f"))
	return table


func _sign(parent: Node3D, at: Vector3, title: String) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.font_size = 27
	label.pixel_size = 0.00155
	label.outline_size = 6
	label.modulate = Color("#f0e2c6")
	parent.add_child(label)
	label.position = at
	return label


func _add_loot(table: Node3D, model: Node3D, action: StringName, item: StringName, quantity: int, at: Vector3, size: Vector3) -> void:
	var trigger := Props.area(table, size, at, action)
	_loot[action] = {"item": item, "area": trigger, "visual": model, "quantity": quantity, "initial": quantity}


func reset_session() -> void:
	car.reset_session()
	_landscape.reset_saplings()
	_officer.reset_pose()
	_last_shot.clear()
	for action in _loot.keys():
		var entry: Dictionary = _loot[action]
		if String(action).begins_with("dropped_"):
			entry.visual.queue_free()
			_loot.erase(action)
			continue
		entry.quantity = entry.initial
		_set_loot_visible(entry, true)
	for hole in _holes:
		if is_instance_valid(hole):
			hole.queue_free()
	_holes.clear()
	_dummy_hits.fill(0)
	_sync_dummy_hits(_dummy_hits)


func sync_peer(peer: int) -> void:
	car.sync_peer(peer)
	if multiplayer.is_server():
		_sync_dummy_hits.rpc_id(peer, _dummy_hits)
		for record in _landscape.fallen_saplings():
			_fall_sapling.rpc_id(peer, record.path, record.owner, record.direction, false)
		if not _officer.fallen_direction.is_zero_approx():
			_fall_officer.rpc_id(peer, _officer.fallen_direction, false)


func knock_vehicle_obstacle(hit: KinematicCollision3D, direction: Vector3) -> bool:
	var collider: Object = hit.get_collider()
	if collider == _officer and _officer.knock_down(direction):
		if not multiplayer.get_peers().is_empty():
			_fall_officer.rpc(direction, true)
		return true
	if collider is StaticBody3D and collider.has_meta("saplings"):
		var path := _landscape.get_path_to(collider)
		var owner: int = collider.shape_find_owner(hit.get_collider_shape_index())
		if _landscape.fell_sapling(path, owner, direction):
			if not multiplayer.get_peers().is_empty():
				_fall_sapling.rpc(path, owner, direction, true)
			return true
	return false


@rpc("authority", "call_remote", "reliable")
func _fall_sapling(path: NodePath, owner: int, direction: Vector3, animated: bool) -> void:
	_landscape.fell_sapling(path, owner, direction, animated)


@rpc("authority", "call_remote", "reliable")
func _fall_officer(direction: Vector3, animated: bool) -> void:
	_officer.knock_down(direction, animated)


func is_loot(action: StringName) -> bool:
	return _loot.has(action)


func travel_label(action: StringName) -> String:
	if action == ENTER_RANGE:
		return "Enter shooting range"
	if action == LEAVE_RANGE:
		return "Return to spawn"
	return ""


func use_travel_button(action: StringName, player: CharacterBody3D) -> bool:
	var button: Area3D = _travel_buttons.get(action)
	if button == null:
		return false
	var eye := player.global_position + Vector3.UP * 0.66
	if player.car_pose > 0.03 or eye.distance_to(button.global_position) > 3.2:
		return false
	var arrival := _range_arrival if action == ENTER_RANGE else _town_arrival
	arrival.x += -0.72 if player.get_multiplayer_authority() == 1 else 0.72
	player.teleport_on_foot(arrival + Vector3.UP * 0.96)
	return true


func loot_label(action: StringName) -> String:
	return Catalog.item(_loot[action].item).name


func take(action: StringName, gear: Node) -> void:
	if not _loot.has(action) or int(_loot[action].quantity) <= 0:
		return
	var entry: Dictionary = _loot[action]
	var quantity: int = 1 if Catalog.PARTS.has(entry.item) else entry.quantity
	entry.quantity -= gear.take_loot(entry.item, quantity)
	if entry.quantity == 0:
		_set_loot_visible(entry, false)
		if String(action).begins_with("dropped_"):
			entry.visual.queue_free()
			_loot.erase(action)


func return_weapon(id: StringName) -> void:
	if _loot.has(id):
		_loot[id].quantity = 1
		_set_loot_visible(_loot[id], true)


func drop_item(player: Node3D, item: StringName, quantity: int) -> void:
	_dropped_count += 1
	var action := StringName("dropped_%d" % _dropped_count)
	var at := player.global_position - player.global_basis.z * (0.65 + float(_dropped_count % 3) * 0.24)
	var floor_hit := _ray(at + Vector3.UP * 0.25, at - Vector3.UP * 2.0)
	var resting: Vector3 = floor_hit.get("position", at - Vector3.UP * 0.65)
	var holder := Props.pivot(self, to_local(resting + Vector3.UP * 0.13))
	var model := Props.pivot(holder, Vector3.ZERO)
	Items.build(model, item)
	_add_loot(holder, holder, action, item, quantity, Vector3.ZERO, Vector3(0.30, 0.26, 0.29))


func can_fire_mount(player: CharacterBody3D) -> bool:
	return player.global_position.distance_to(_mount) < 1.65 and player.velocity.length() < 0.9 and player.is_on_floor()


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


func fire(player: CharacterBody3D, accuracy: float, weapon: StringName, suppressed: bool) -> void:
	var view := get_viewport().get_camera_3d()
	var from := player.global_position + Vector3.UP * 0.64 + view.global_basis.x * 0.12
	var effective_range: float = Catalog.weapon(weapon).range
	var aim := view.global_position - view.global_basis.z * effective_range
	var view_hit := _ray(view.global_position, aim)
	if not view_hit.is_empty():
		aim = view_hit.position
	var direction := (aim - from).normalized()
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_unique_id(), from, direction, weapon, accuracy, suppressed)
	else:
		_request_shot.rpc_id(1, from, direction, weapon, accuracy, suppressed)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


@rpc("any_peer", "call_remote", "reliable")
func _request_shot(from: Vector3, direction: Vector3, weapon: StringName, accuracy: float, suppressed: bool) -> void:
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_remote_sender_id(), from, direction, weapon, accuracy, suppressed)


func _resolve_shot(peer: int, from: Vector3, direction: Vector3, weapon: StringName = &"pistol", accuracy := 0.0, suppressed := false) -> void:
	var shooter := get_parent().get_node_or_null("Players/%d" % peer) as CharacterBody3D
	if shooter == null or not from.is_finite() or not direction.is_finite() or not is_finite(accuracy) or not Catalog.WEAPONS.has(weapon):
		return
	if shooter.global_position.distance_to(from) > 4.0 or not is_equal_approx(direction.length(), 1.0):
		return
	var spec := Catalog.weapon(weapon)
	if spec.mounted and not can_fire_mount(shooter):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_shot.get(peer, -1000)) < int(spec.interval * 800.0):
		return
	_last_shot[peer] = now
	var endpoints := PackedVector3Array()
	var normals := PackedVector3Array()
	var targets := PackedInt32Array()
	var threatened := {}
	var right := direction.cross(Vector3.UP).normalized() if absf(direction.y) < 0.98 else Vector3.RIGHT
	var up := right.cross(direction).normalized()
	var spread := clampf(accuracy, 0.0, float(spec.spread) * 2.0)
	for pellet in range(spec.pellets):
		var ray_dir := (direction + right * randf_range(-spread, spread) + up * randf_range(-spread, spread)).normalized()
		var far := from + ray_dir * float(spec.range)
		var hit := _ray(from, far)
		var impact: Vector3 = hit.get("position", far)
		var collider: Node = hit.get("collider")
		endpoints.append(impact)
		normals.append(hit.get("normal", Vector3.ZERO))
		targets.append(-2 if collider == car else int(collider.get_meta("target_index", -1)) if collider else -1)
		_find_threatened_peers(peer, from, impact, threatened)
	for victim in threatened:
		if victim == multiplayer.get_unique_id():
			_incoming_fire(from)
		else:
			_incoming_fire.rpc_id(victim, from)
	var dummy_hit := false
	for index in targets:
		if _dummy_labels.has(index):
			_dummy_hits[index] += 1
			dummy_hit = true
	if dummy_hit:
		_sync_dummy_hits(_dummy_hits)
		if not multiplayer.get_peers().is_empty():
			_sync_dummy_hits.rpc(_dummy_hits)
	var quiet: bool = suppressed and &"suppressor" in Catalog.choices(weapon, &"barrel")
	_shot_effect(from, endpoints, normals, targets, quiet)
	if not multiplayer.get_peers().is_empty():
		_shot_effect.rpc(from, endpoints, normals, targets, quiet)


func _find_threatened_peers(shooter: int, from: Vector3, to: Vector3, alerted: Dictionary) -> void:
	var travel := to - from
	for target in get_parent().get_node("Players").get_children():
		var peer := target.get_multiplayer_authority()
		if peer == shooter or alerted.has(peer):
			continue
		var center: Vector3 = target.global_position
		if travel.dot(center - from) <= 0.0:
			continue
		var points := Geometry3D.get_closest_points_between_segments(from, to, center - Vector3.UP * 0.48, center + Vector3.UP * 0.63)
		if points[0].distance_squared_to(points[1]) > NEAR_DISTANCE * NEAR_DISTANCE:
			continue
		# Test from just before the nearest point to avoid warning players on the far side of cover.
		var visible_point := points[0].move_toward(from, 0.10)
		if visible_point.is_equal_approx(points[1]) or _ray(visible_point, points[1]).is_empty():
			alerted[peer] = true


@rpc("authority", "call_remote", "reliable")
func _incoming_fire(from: Vector3) -> void:
	var local_player := get_parent().get_node_or_null("Players/%d" % multiplayer.get_unique_id())
	if local_player and local_player.get("hud"):
		local_player.hud.show_incoming_fire(from)


@rpc("authority", "call_remote", "reliable")
func _sync_dummy_hits(totals: PackedInt32Array) -> void:
	_dummy_hits = totals
	for index in _dummy_labels:
		var label: Label3D = _dummy_labels[index]
		label.text = "DUMMY %02d\nHITS %d" % [index + 1, _dummy_hits[index]]


@rpc("authority", "call_remote", "unreliable")
func _shot_effect(from: Vector3, endpoints: PackedVector3Array, normals: PackedVector3Array, targets: PackedInt32Array, quiet: bool) -> void:
	var emitter := AudioStreamPlayer3D.new()
	emitter.stream = Sounds.track(&"suppressed_shot" if quiet else &"shot")
	emitter.volume_db = -12 if quiet else -6
	emitter.max_distance = 28.0 if quiet else 90.0
	add_child(emitter)
	emitter.global_position = from
	emitter.finished.connect(emitter.queue_free)
	emitter.play()
	for index in range(endpoints.size()):
		var impact := endpoints[index]
		if index < 3:
			var glow := Tracer.new()
			glow.from = from
			glow.to = impact
			add_child(glow)
		var target_id := targets[index]
		if not normals[index].is_zero_approx():
			_add_bullet_hole(impact, normals[index], target_id)
		if target_id >= 0 and target_id < _targets.size():
			_react_to_hit(target_id)


func _add_bullet_hole(impact: Vector3, normal: Vector3, target_id: int) -> void:
	var parent: Node3D = self
	if target_id == -2:
		parent = car
	elif target_id >= 0 and target_id < _targets.size():
		parent = _targets[target_id]
	var mark := Props.piece(parent, _hole_mesh, Vector3.ZERO, _hole_surface)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := Vector3.RIGHT if absf(normal.y) > 0.95 else Vector3.UP
	mark.global_transform = Transform3D(Basis.looking_at(-normal, up), impact + normal * 0.008)
	_holes.append(mark)
	if _holes.size() > MAX_HOLES:
		var oldest: MeshInstance3D = _holes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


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


func _build_dummy(at: Vector3) -> void:
	var stand := Props.pivot(self, at)
	var steel := Props.material("#383d40")
	Props.box(stand, Vector3(0.64, 0.07, 0.50), Vector3(0, 0.035, 0), steel)
	Props.box(stand, Vector3(0.10, 0.72, 0.14), Vector3(0, 0.39, 0), steel)
	var dummy := StaticBody3D.new()
	stand.add_child(dummy)
	dummy.position.y = 0.72
	var index := _targets.size()
	dummy.set_meta("target_index", index)
	var canvas := Props.material("#e1a650")
	for panel in [[Vector3(0.58, 0.59, 0.18), Vector3(0, 0.37, 0)], [Vector3(0.30, 0.28, 0.17), Vector3(0, 0.84, 0)]]:
		Props.box(dummy, panel[0], panel[1], canvas)
		Props.solid_box(dummy, panel[0], panel[1])
	var bullseye := Props.cylinder(dummy, 0.126, 0.012, Vector3(0, 0.44, 0.096), Props.material("#5c3c36"))
	bullseye.rotation.x = PI * 0.5
	var label := _sign(stand, Vector3(0, 1.97, 0.04), "DUMMY %02d\nHITS 0" % (index + 1))
	label.pixel_size = 0.0026
	_dummy_labels[index] = label
	_targets.append(dummy)


func _react_to_hit(index: int) -> void:
	var previous: Tween = _target_tweens.get(index)
	if previous:
		previous.kill()
	var effect := create_tween().set_trans(Tween.TRANS_SINE)
	_target_tweens[index] = effect
	var is_dummy := _dummy_labels.has(index)
	effect.tween_property(_targets[index], "rotation:x", -0.22 if is_dummy else -1.33, 0.16)
	effect.tween_interval(0.1 if is_dummy else 0.7)
	effect.tween_property(_targets[index], "rotation:x", 0.0, 0.33)
