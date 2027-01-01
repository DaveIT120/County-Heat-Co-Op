extends Node3D
const Fixture := preload("res://city_fixture.gd")


const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Car := preload("res://field_car.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Models := preload("res://weapon_models.gd")
const Items := preload("res://item_models.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const Pickup := preload("res://field_pickup.gd")
const Wheel := preload("res://car_wheel.gd")
const Debris := preload("res://weapon_debris.gd")
const Melee := preload("res://melee_world.gd")
const Tracer := preload("res://shot_tracer.gd")
const IMPACT_SHADER := preload("res://bullet_hole.gdshader")
const MAX_HOLES := 128
const NEAR_DISTANCE := 1.45
## Hinter dem Krankenhaus: Bettenhaus mit Dachlandeplatz (county_hospital.gd).
const HOSPITAL_YARD := Rect2(-57,-19,22,11)
const RANGE_CENTER := Vector2(568.0, -575.0)
const RANGE_SIZE := Vector2(41.0, 52.0)
const LEAVE_RANGE := &"leave_shooting_range"

var interiors := preload("res://city_loot_state.gd").new()
var car: Car
var loot_bags: Array[Node3D] = []
var focused_car: Car
var melee: Melee
@onready var _landscape: Node3D = get_parent().get_node("Landscape")
var _loot: Dictionary = {}
var _targets: Array[Node3D] = []
var _target_tweens: Dictionary = {}
var _last_shot: Dictionary = {}
var _dropped_count := 0
var _pickups: Dictionary = {}
var _pickup_claims: Dictionary = {}
var _pending_pickups: Dictionary = {}
var _pickup_tick := 0.0
var _pickup_pose_revision := 0
var _awake_pickups: Dictionary = {}
var _market_drops := {}
var _civilian_evidence := {}
var _market_tick := 0.0
var _police_shots: Array[Dictionary] = []
var _tracers: Array[Node3D] = []
var _holes: Array[MeshInstance3D] = []
var _deployed := {}
var _broken_windows := {}
var _dummy_labels: Dictionary = {}
var _dummy_hits := PackedInt32Array()
var _range_floor := 0.0
var _range_geometry: Node3D
var _range_visibility_tick := 0.0
var _travel_buttons: Dictionary = {}
## Hierhin geht es mit /schießstand zurück.
var _town_arrival := Vector3(-47.5,0.12,16.6)
var _range_arrival: Vector3
var _hole_mesh: QuadMesh
var _hole_surface: ShaderMaterial


func _ready() -> void:
	add_to_group("county_field_site")
	interiors.name = "InteriorLoot"
	add_child(interiors)
	melee = Melee.new()
	melee.name = "Melee"
	melee.site = self
	add_child(melee)
	car = Car.new()
	car.name = "CountySedan"
	car.position = Vector3(-52.3,0.19,14.4)
	add_child(car)
	focused_car = car
	_build_start_court()
	_build_loot_bags()
	_range_geometry = Node3D.new()
	_range_geometry.name = "RangeGeometry"
	add_child(_range_geometry)
	var first_range_node := get_child_count()
	_build_range()
	for node in get_children().slice(first_range_node):
		if node is Node3D:
			node.reparent(_range_geometry)
	_range_geometry.hide()
	_dummy_hits.resize(_targets.size())
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.075, 0.075)
	_hole_surface = ShaderMaterial.new()
	_hole_surface.shader = IMPACT_SHADER


func _build_loot_bags() -> void:
	const Bag := preload("res://loot_bag.gd")
	for index in 2:
		var x := -7.2+0.78*index
		var bag := Bag.new()
		bag.name = "LootBag%d" % (index+1)
		bag.position = Vector3(x,_ground(x,6.5)+0.15,6.5)
		add_child(bag)
		loot_bags.append(bag)


func held_loot_bag(peer: int) -> Node3D:
	for bag in loot_bags:
		if bag.holder==peer:
			return bag
	return null


func stowed_loot_bag(path: NodePath) -> Node3D:
	for bag in loot_bags:
		if bag.vehicle_path==path:
			return bag
	return null


func _ground(x: float, z: float) -> float:
	var landscape := get_parent().get_node_or_null("Landscape")
	return landscape._ground_y(x, z) if landscape else 0.0


func _build_start_court() -> void:
	var forecourt := StaticBody3D.new()
	forecourt.name = "CopperCupYard"
	# Vorplatz des Krankenhauses, der Rest liegt unter dem Gebäude.
	forecourt.position = Vector3(-46.0,-0.02,15.8)
	add_child(forecourt)
	var floor_size := Vector3(22.0,0.20,6.45)
	Props.box(forecourt,floor_size,Vector3.ZERO,Props.material("#9b9990"))
	Props.solid_box(forecourt,floor_size,Vector3.ZERO)



func _build_melee_loot() -> void:
	var table := _bench(_range_position(-14.6,8.4),2.3,0.75)
	var tray := [&"knife",&"brass_knuckles",&"flashlight",&"lockpick",&"boltcutter",&"baton",&"bat",&"machete"]
	for index in tray.size():
		var item: StringName = tray[index]
		var at := Vector3((index-2.0)*0.35,0.97,0.04) if index<5 else Vector3((index-6.0)*0.52,0.97,-0.26)
		var prop := Props.pivot(table,at)
		Items.build(prop,item)
		_add_loot(table,prop,item,item,3 if item == &"lockpick" else 1,at,Vector3(0.32,0.19,0.32))


func _build_service_loot() -> void:
	var center := _range_position(-14.6,11.6)
	var stand := Props.pivot(self, center)
	stand.name = "VehicleSupplies"
	Props.box(stand, Vector3(1.7, 0.16, 1.53), Vector3(0, 0.08, 0), Props.material("#665441"))
	var index := 0
	for item in VehicleParts.PARTS:
		var at := Vector3(-0.56 + float(index % 3) * 0.56, 0.23, -0.52 + float(index / 3) * 0.52)
		var model := Props.pivot(stand, at)
		Items.build(model, item)
		var quantity := 4 if item == &"tires" else int(VehicleParts.item(item).stack)
		_add_loot(stand, model, item, item, quantity, at + Vector3.UP * 0.08, Vector3(0.45, 0.43, 0.44))
		index += 1
	_post_sign(stand, Vector3(0, 0, -0.85), "WERKSTATT", 2.45)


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

	_post_sign(deck, Vector3(-0.9, 0, 16.4), "SCHIESSSTAND", 4.10)
	_post_sign(deck, Vector3(-10.7, 0, 14.43), "ZURÜCK", 2.90)
	var return_station := StaticBody3D.new()
	return_station.name = "ReturnStation"
	deck.add_child(return_station)
	return_station.position = Vector3(-10.7, 0, 15.0)
	Props.solid_box(return_station, Vector3(0.60, 0.92, 0.58), Vector3(0, 0.46, 0))
	Props.box(return_station, Vector3(0.60, 0.92, 0.58), Vector3(0, 0.46, 0), trim)
	_red_button(return_station, Vector3(0, 0.92, 0.02), LEAVE_RANGE)
	_range_arrival = _range_position(-6.3, 19.7)
	_build_armory()
	_build_service_loot()
	_build_melee_loot()
	_build_clothing_table()
	_build_upgrade_benches()


func _build_upgrade_benches() -> void:
	for level in range(2, 6):
		var column := (level - 2) % 2
		var row := (level - 2) / 2
		var table := _bench(_range_position(7.7 + column * 5.9, 8.6 - row * 2.65), 4.7, 0.98)
		var sign := _sign(table, Vector3(0, 1.34, -0.39), "FAHRZEUGTEILE · %s" % Catalog.RARITY_NAMES[level - 1].to_upper())
		sign.modulate = Catalog.rarity_color(level)
		var index := 0
		for base in VehicleParts.PARTS:
			var id := VehicleParts.id_for(base, level)
			var at := Vector3((index - 4.0) * 0.50, 0.98, 0)
			var model := Props.pivot(table, at)
			Items.build(model, id)
			_add_loot(table, model, id, id, 1, at + Vector3.UP * 0.09, Vector3(0.54, 0.44, 0.62))
			index += 1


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
	var guns := Catalog.WEAPONS.keys().filter(func(id): return not Catalog.COLLECTORS.has(id))
	for row in ceili(guns.size()/10.0):
		rows.append(_bench(_range_position(-6.75, 11.6 - row * 2.7), 8.0, 1.16))
	for index in range(guns.size()):
		var id: StringName = guns[index]
		var table := rows[index / 10]
		var spec := Catalog.weapon(id)
		var x := (index % 10 - 4.5) * 0.80
		Props.box(table, Vector3(0.75, 0.018, 0.99), Vector3(x, 0.914, 0), mat)
		var holder := Props.pivot(table, Vector3(x + 0.10, 0.962, 0.02))
		holder.rotation = Vector3(0, -PI * 0.5, PI * 0.5)
		Models.build(holder, id)
		var title := "%s\n%s" % [spec.name, Catalog.AMMO[spec.ammo][0]]
		if spec.mounted:
			title += "\nDEPLOY ON LEVEL GROUND"
		var label: Label3D = _sign(table, Vector3(x, 0.98, 0.54), title)
		label.modulate = Color("#e1cc9a")
		_add_loot(table, holder, id, id, 1, Vector3(x, 1.025, 0.03), Vector3(0.79, 0.25, 0.99))

	var supplies: Array = Catalog.AMMO.keys().filter(func(id): return id not in Catalog.UNSOLD) + Catalog.PARTS.keys()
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
	# Nur eine Auswahl, der Rest hängt im Kleidungsladen.
	var stock := Outfits.ITEMS.keys().filter(func(id): return not Outfits.ITEMS[id].has("old") and (not Outfits.ITEMS[id].has("rarity") or id in [&"watch_rolax",&"leather_jacket",&"cowboy_hat"]))
	for index in stock.size():
		var id: StringName = stock[index]
		# Zwei Reihen, damit alles auf dem Tisch liegt.
		var columns := ceili(stock.size()/2.0)
		var x := (index%columns-(columns-1)*0.5)*4.16/columns
		var z := -0.24 if index<columns else 0.20
		var model := Props.pivot(table, Vector3(x, 0.967, z))
		Items.build(model, id)
		_sign(table, Vector3(x, 0.96, z+0.21), Outfits.item(id).name)
		_add_loot(table, model, id, id, 1, Vector3(x, 1.05, z), Vector3(4.0/columns, 0.30, 0.42))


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
	for path in _broken_windows.keys():
		for pane in _broken_windows[path].keys():
			_set_window(path,pane,false)
	_broken_windows.clear()
	interiors.reset()
	melee.reset()
	car.reset_session()
	for bag in loot_bags:
		bag.reset()
	_landscape.reset_saplings()
	_last_shot.clear()
	_deployed.clear()
	for action in _pickups.keys():
		_forget_pickup(action)
	_pickup_claims.clear()
	_police_shots.clear()
	_market_drops.clear()
	_civilian_evidence.clear()
	_pending_pickups.clear()
	_pickup_tick = 0.0
	_dropped_count = 0
	_spawn_court_balls.call_deferred()
	for action in _loot.keys():
		var entry: Dictionary = _loot[action]
		entry.quantity = entry.initial
		_set_loot_visible(entry, true)
	for hole in _holes:
		if is_instance_valid(hole):
			hole.queue_free()
	_holes.clear()
	_dummy_hits.fill(0)
	_sync_dummy_hits(_dummy_hits)


func _spawn_court_balls() -> void:
	if not multiplayer.is_server():
		return
	for court: Node3D in get_tree().get_nodes_in_group("basketball_court"):
		var action := StringName("ball_"+String(court.name))
		if _pickups.has(action):
			continue
		var pose := Transform3D(Basis.IDENTITY,court.to_global(Vector3(0,0.26,0.62)))
		_receive_pickup(action,&"basketball",1,{},pose)
		if not multiplayer.get_peers().is_empty():
			_receive_pickup.rpc(action,&"basketball",1,{},pose)


func sync_peer(peer: int) -> void:

	for path in _broken_windows:
		for pane in _broken_windows[path]:
			_set_window.rpc_id(peer,path,pane,true)
	car.sync_peer(peer)
	for bag in loot_bags:
		bag.sync_peer(peer)
	interiors.snapshot.rpc_id(peer,interiors.states)
	if multiplayer.is_server():
		_sync_dummy_hits.rpc_id(peer, _dummy_hits)
		for record in _landscape.fallen_saplings():
			_fall_sapling.rpc_id(peer, record.path, record.owner, record.direction, false)
		for action in _pickups:
			var body: Pickup = _pickups[action]
			_receive_pickup.rpc_id(peer, action, body.item, body.quantity, body.weapon_state, body.global_transform)


func release_pickup_claims(peer: int) -> void:
	melee.release(peer)
	for action in _pickup_claims.keys():
		if _pickup_claims[action].peer == peer:
			_pickup_claims.erase(action)


func knock_vehicle_obstacle(hit: KinematicCollision3D, direction: Vector3) -> bool:
	var collider: Object = hit.get_collider()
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


func is_loot(action: StringName) -> bool:
	return _loot.has(action) or _pickups.has(action)


func travel_label(action: StringName) -> String:
	if action == LEAVE_RANGE:
		return "Zurück in die Stadt"
	return ""


func use_travel_button(action: StringName, player: CharacterBody3D) -> bool:
	var button: Area3D = _travel_buttons.get(action)
	if button == null:
		return false
	var eye := player.global_position + Vector3.UP * 0.66
	if player.car_pose > 0.03 or eye.distance_to(button.global_position) > 3.2:
		return false
	leave_range(player)
	return true


func in_range(at: Vector3) -> bool:
	return Rect2(RANGE_CENTER-RANGE_SIZE*0.5,RANGE_SIZE).grow(6).has_point(Vector2(at.x,at.z))


func leave_range(player: CharacterBody3D) -> void:
	player.teleport_on_foot(_town_arrival + Vector3.UP * 0.96)


## /schießstand: hin und beim zweiten Mal wieder dorthin, wo man vorher stand.
func toggle_range(player: CharacterBody3D) -> String:
	if player.health<=0 or player.car_pose>0.03:
		return "Dafür musst du auf den Beinen stehen, nicht im Auto."
	if in_range(player.global_position):
		leave_range(player)
		return "Zurück in die Stadt."
	if get_parent().crime.wanted(player.get_multiplayer_authority())>0:
		return "Nicht, solange die Polizei hinter dir her ist."
	_town_arrival = player.global_position-Vector3.UP*0.9
	var arrival := _range_arrival
	arrival.x += -0.72 if player.get_multiplayer_authority() == 1 else 0.72
	player.teleport_on_foot(arrival + Vector3.UP * 0.96)
	return "Schießstand. Mit /schießstand oder dem roten Knopf geht es zurück."


func loot_label(action: StringName) -> String:
	var item: StringName = _pickups[action].item if _pickups.has(action) else _loot[action].item
	var token: Dictionary = _pickups[action].weapon_state.get("loot_token",{}) if _pickups.has(action) else {}
	return Catalog.item(item).name if token.is_empty() else "%s · Beute Lv. %.1f" % [Catalog.item(item).name,token.difficulty]


func take(action: StringName, gear: Node) -> void:
	if _pickups.has(action):
		_take_physical(action, gear)
		return
	if not _loot.has(action) or int(_loot[action].quantity) <= 0:
		return
	var entry: Dictionary = _loot[action]
	var quantity: int = 1 if Catalog.PARTS.has(entry.item) else entry.quantity
	entry.quantity -= gear.take_loot(entry.item,quantity,{},entry.visual.global_position)
	if entry.quantity == 0:
		_set_loot_visible(entry, false)


func drop_item(player: CharacterBody3D, item: StringName, quantity: int, state := {}, direction := Vector3.ZERO, charge := -1.0) -> bool:
	if item==&"loot_bag":
		return false
	if not _valid_drop(item, quantity, direction, charge):
		return false
	if multiplayer.is_server():
		_launch_pickup(player, item, quantity, state, direction, charge)
	else:
		_request_drop.rpc_id(1, item, quantity, state, direction, charge)
	return true


func _valid_drop(item: StringName, quantity: int, direction: Vector3, charge: float) -> bool:
	if item==&"loot_bag":
		return false
	return not Catalog.item(item).is_empty() and quantity > 0 and quantity <= 512 and direction.is_finite() and is_finite(charge) and (not Catalog.WEAPONS.has(item) or quantity == 1)


@rpc("any_peer", "call_remote", "reliable")
func _request_drop(item: StringName, quantity: int, state: Dictionary, direction: Vector3, charge: float) -> void:
	var player := _pickup_player(multiplayer.get_remote_sender_id())
	if multiplayer.is_server() and player != null and _valid_drop(item, quantity, direction, charge):
		_launch_pickup(player, item, quantity, state, direction, charge)


func _launch_pickup(player: CharacterBody3D, item: StringName, quantity: int, state: Dictionary, direction: Vector3, charge: float) -> void:
	_dropped_count += 1
	var action := StringName("dropped_%d" % _dropped_count)
	var forward := -player.global_basis.z
	var aim := direction.normalized() if not direction.is_zero_approx() else forward
	var flat := Vector3(aim.x, 0.0, aim.z).normalized()
	if flat.is_zero_approx():
		flat = forward
	var throwing := charge >= 0.0
	if throwing and Catalog.THROWN.has(item):
		var start := player.global_position+Vector3.UP*0.48+flat*0.45
		var wall := _ray(player.global_position+Vector3.UP*0.48,start)
		if not wall.is_empty():
			start = wall.position-flat*0.2
		get_parent().ordnance.throw_item(player.get_multiplayer_authority(),item,start,aim*lerpf(5.0,19.0,clampf(charge,0.0,1.0))+Vector3.UP*2.4)
		return
	var hand := player.global_position + Vector3.UP * (0.42 if throwing else 0.09)
	var clearance := _ray(hand, hand + flat * 0.78)
	var at := hand + flat * 0.78
	if not clearance.is_empty():
		at = clearance.position - flat * 0.27
	var right := flat.cross(Vector3.UP).normalized()
	var pose := Transform3D(Basis.looking_at(flat).rotated(right, 0.24 if throwing else -0.16), at)
	var sanitized := _pickup_weapon_state(item, state)
	var market: Node3D = get_parent().market
	var peer := player.get_multiplayer_authority()
	var sale: Variant = state.get("shady_sale",&"")
	if not throwing and quantity==1 and (sale is String or sale is StringName):
		var vendor = market.shady_dealers.get(StringName(sale))
		if is_instance_valid(vendor) and vendor.accept_sale(peer,player,item):
			return
	if not throwing and item!=&"basketball" and not Catalog.item(item).is_empty():
		for van in market.vans.values():
			if van.contains_cargo(player.global_position) and van.trunk.accept_loot(peer,item,sanitized,quantity):
				return
	_receive_pickup(action, item, quantity, sanitized, pose)
	if item!=&"basketball" and not Catalog.item(item).is_empty():
		_market_drops[action] = [peer,Time.get_ticks_msec()+8000]
	get_parent().remains.dropped(peer,action)
	var body: Pickup = _pickups[action]
	if throwing:
		body.throw_impact.connect(_thrown_impact.bind(item,peer),CONNECT_ONE_SHOT)
		body.arm_throw()
		var reach := 0.70 if Catalog.Valuables.bulky(item) and item!=&"basketball" else 1.0
		body.linear_velocity = aim * lerpf(3.2, 12.5, clampf(charge, 0.0, 1.0)) * reach + Vector3.UP * 1.2
		body.angular_velocity = right * lerpf(3.3, 10.0, clampf(charge, 0.0, 1.0)) + Vector3.UP * 3.0
	else:
		body.linear_velocity = flat * 0.65
		body.angular_velocity = right * 1.3
	if not multiplayer.get_peers().is_empty():
		_receive_pickup.rpc(action, item, quantity, sanitized, pose)


func spawn_collectible(item: StringName, quantity: int, state: Dictionary, at: Vector3) -> StringName:
	_dropped_count += 1
	var id := StringName("dropped_%d" % _dropped_count)
	var floor_hit := _ray(at + Vector3.UP*0.22, at - Vector3.UP*0.9)
	if not floor_hit.is_empty() and floor_hit.normal.y > 0.45:
		at.y = maxf(at.y, float(floor_hit.position.y) + 0.10)
	var pose := Transform3D(Basis.IDENTITY,at)
	_receive_pickup(id,item,quantity,state,pose)
	if not multiplayer.get_peers().is_empty():
		_receive_pickup.rpc(id,item,quantity,state,pose)
	return id


func tag_civilian_evidence(action: StringName) -> void:
	_civilian_evidence[action] = {"claim":0,"until":0.0}


func evidence_target(officer: Node3D, current: StringName, near: Vector3, now: float) -> StringName:
	var id := officer.get_instance_id()
	var best := &""
	var best_distance := 44.0*44.0
	for action: StringName in _civilian_evidence:
		var record: Dictionary = _civilian_evidence[action]
		if record.claim!=id and now<float(record.until):
			continue
		var body: Pickup = _pickups.get(action)
		if not body or _pickup_claims.has(action):
			continue
		if body.global_position.distance_squared_to(near)>34.0*34.0:
			continue
		var distance := officer.global_position.distance_squared_to(body.global_position)
		if action==current:
			distance *= 0.35
		if distance<best_distance:
			best = action
			best_distance = distance
	if best!=&"":
		_civilian_evidence[best] = {"claim":id,"until":now+2.0}
	return best


func secure_evidence(action: StringName, officer: Node3D) -> bool:
	var body: Pickup = _pickups.get(action)
	if not multiplayer.is_server() or not _civilian_evidence.has(action) or not body or _pickup_claims.has(action):
		return false
	var reach := officer.global_position+Vector3.UP*0.55
	if reach.distance_squared_to(body.global_position)>1.65*1.65 or not _ray(reach,body.global_position).is_empty():
		return false
	_consume_pickup(action,body.quantity)
	return true


func _pickup_weapon_state(item: StringName, state: Dictionary) -> Dictionary:
	var clean := {}
	var request: Variant = state.get("loot_token")
	if request is Dictionary:
		var token: Dictionary = get_parent().crime._loot_tokens.get(request.get("id",0),{})
		if token.get("item")==item:
			clean["loot_token"] = token
	if not Catalog.WEAPONS.has(item):
		return clean
	var requested: Variant = state.get("parts")
	var parts := Catalog.decode_parts(Catalog.encode_parts(Catalog.tidy_parts(requested.duplicate()))) if requested is Dictionary else Catalog.factory_parts(item)
	var capacity := Catalog.capacity(item, parts.magazine)
	var loaded: Variant = state.get("loaded", Catalog.weapon(item).capacity)
	var zooms := {}
	var saved: Variant = state.get("zoom")
	if saved is Dictionary:
		for sight in Catalog.OPTICAL_ZOOM:
			var value: Variant = saved.get(sight)
			if value is int and value in Catalog.zoom_steps(sight):
				zooms[sight] = value
	clean.merge({"parts":parts,"loaded":clampi(loaded,0,capacity) if loaded is int else capacity,"zoom":zooms})
	var paint := preload("res://paint_kit.gd").clean(state.get("paint"),512)
	if not paint.is_empty():
		clean["paint"] = paint
	return clean


@rpc("authority", "call_remote", "reliable")
func _receive_pickup(action: StringName, item: StringName, quantity: int, state: Dictionary, pose: Transform3D) -> void:
	if _pickups.has(action):
		return
	var body := Pickup.new()
	body.name = action
	add_child(body)
	body.global_transform = pose
	body.target_pose = pose
	body.build(action, item, quantity, state, not multiplayer.is_server())
	_pickups[action] = body
	if multiplayer.is_server():
		_awake_pickups[action] = body
		body.sleeping_state_changed.connect(_pickup_sleep_changed.bind(action))


func _physics_process(delta: float) -> void:
	if not _police_shots.is_empty():
		for i in mini(4,_police_shots.size()):
			var shot: Dictionary = _police_shots.pop_front()
			var officer := instance_from_id(shot.officer) as CharacterBody3D
			var player := instance_from_id(shot.player) as CharacterBody3D if shot.player>0 else null
			var escort := instance_from_id(shot.escort) as Car if shot.escort>0 else null
			if is_instance_valid(officer) and officer.health>0 and (not player or player.health>0):
				police_shot(officer,shot.at,player,escort,shot.damage,shot.get("origin",Vector3.INF),shot.get("blind",false))
	_range_visibility_tick -= delta
	if _range_visibility_tick<=0.0:
		_range_visibility_tick = 0.18
		var camera := get_viewport().get_camera_3d()
		if camera:
			var at := Vector2(camera.global_position.x,camera.global_position.z)
			_range_geometry.visible = at.distance_squared_to(RANGE_CENTER)<175.0*175.0
	if multiplayer.is_server() and not _market_drops.is_empty():
		_market_tick -= delta
		if _market_tick<=0.0:
			_market_tick = 0.12
			_market_deposits()
	if not multiplayer.is_server() or multiplayer.get_peers().is_empty() or _awake_pickups.is_empty():
		return
	_pickup_tick += delta
	if _pickup_tick >= 0.067:
		_pickup_tick = 0.0
		# A restored checkpoint can wake many items in the same frame.
		# Keep transform updates below the ENet packet limit for each guest.
		_pickup_pose_revision += 1
		var poses := {}
		for action in _awake_pickups:
			poses[action] = _awake_pickups[action].global_transform
			if poses.size()==12:
				_receive_pickup_poses.rpc(poses,_pickup_pose_revision)
				poses = {}
		if not poses.is_empty():
			_receive_pickup_poses.rpc(poses,_pickup_pose_revision)


func toss_coin(player: CharacterBody3D, aim: Vector3) -> void:
	_launch_pickup(player,&"dollar_coin",1,{},aim,0.48)
	var action := StringName("dropped_%d" % _dropped_count)
	var coin: Pickup = _pickups.get(action)
	var expiry := get_tree().create_timer(17.0)
	expiry.timeout.connect(func():
		if is_instance_valid(coin) and _pickups.get(action)==coin:
			_consume_pickup(action,1))


func _thrown_impact(at: Vector3, item: StringName, peer: int) -> void:
	var coin := item==&"dollar_coin"
	var reach := 6.5 if coin else (10.0 if Catalog.Valuables.bulky(item) else 7.7)
	get_parent().security.hear(at+Vector3.UP*0.21,reach,peer)
	_play_throw_impact(at,coin)
	if not multiplayer.get_peers().is_empty():
		_play_throw_impact.rpc(at,coin)


@rpc("authority","call_remote","unreliable")
func _play_throw_impact(at: Vector3, coin: bool) -> void:
	preload("res://field_audio.gd").play_at(self,&"coin_impact" if coin else &"object_impact",at,18.0,-11.0,1.35 if coin else 1.0)


func _market_deposits() -> void:
	for id in _market_drops.keys():
		var reservation: Array = _market_drops[id]
		var body: Pickup = _pickups.get(id)
		if not body or Time.get_ticks_msec()>int(reservation[1]):
			_market_drops.erase(id)
			continue
		if _pickup_claims.has(id):
			continue
		for van in get_parent().market.vans.values():
			if van.contains_cargo(body.global_position) and van.trunk.accept_loot(reservation[0],body.item,body.weapon_state,body.quantity):
				_market_drops.erase(id)
				_consume_pickup(id,body.quantity)
				break


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_pickup_poses(poses: Dictionary, revision: int) -> void:
	for action in poses:
		_apply_pickup_pose(action, poses[action], revision)


func _pickup_sleep_changed(action: StringName) -> void:
	var body: Pickup = _pickups.get(action)
	if body == null:
		return
	if body.sleeping:
		_awake_pickups.erase(action)
		if not multiplayer.get_peers().is_empty():
			_pickup_pose_revision += 1
			_apply_pickup_pose.rpc(action, body.global_transform, _pickup_pose_revision)
	else:
		_awake_pickups[action] = body


@rpc("authority", "call_remote", "reliable")
func _apply_pickup_pose(action: StringName, pose: Transform3D, revision: int) -> void:
	var body: Pickup = _pickups.get(action)
	if body != null and revision > body.pose_revision:
		body.target_pose = pose
		body.pose_revision = revision


func _pickup_player(peer: int) -> CharacterBody3D:
	return get_parent().get_node_or_null("Players/%d" % peer) as CharacterBody3D


func _take_physical(action: StringName, gear: Node) -> void:
	var body: Pickup = _pickups[action]
	if body.item==&"dollar_coin":
		return
	if multiplayer.is_server():
		if not _pickup_claims.has(action):
			_consume_pickup(action,gear.take_loot(body.item,body.quantity,body.weapon_state,body.global_position),multiplayer.get_unique_id())
	elif not _pending_pickups.has(action):
		if Catalog.WEAPONS.has(body.item) and gear.inventory.count(body.item) > 0:
			return
		var requested: int = mini(body.quantity, gear.pickup_capacity(body.item))
		if requested <= 0:
			gear.notice("Inventory full")
			return
		_pending_pickups[action] = true
		_request_pickup.rpc_id(1, action, requested)


@rpc("any_peer", "call_remote", "reliable")
func _request_pickup(action: StringName, requested: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	var body: Pickup = _pickups.get(action)
	var player := _pickup_player(peer)
	if body == null or player == null or body.item==&"dollar_coin" or _pickup_claims.has(action) or requested <= 0 or player.global_position.distance_to(body.global_position) > 4.0:
		_grant_pickup.rpc_id(peer, action, &"", 0, {})
		return
	var quantity := mini(requested, body.quantity)
	_pickup_claims[action] = {"peer": peer, "quantity": quantity}
	_grant_pickup.rpc_id(peer, action, body.item, quantity, body.weapon_state)


@rpc("authority", "call_remote", "reliable")
func _grant_pickup(action: StringName, item: StringName, quantity: int, state: Dictionary) -> void:
	if not _pending_pickups.erase(action) or quantity <= 0:
		return
	var player := _pickup_player(multiplayer.get_unique_id())
	var available: bool = player != null and player.input_enabled and player.car_pose < 0.03 and not player.gear.busy()
	var body: Pickup = _pickups.get(action)
	var accepted: int = player.gear.take_loot(item,quantity,state,body.global_position if body else Vector3.INF) if available else 0
	_confirm_pickup.rpc_id(1, action, accepted)


@rpc("authority","call_remote","reliable")
func collect_spawned(action: StringName) -> void:
	var player := _pickup_player(multiplayer.get_unique_id())
	if player and _pickups.has(action) and player.input_enabled and not player.gear.busy():
		_take_physical(action,player.gear)


@rpc("any_peer", "call_remote", "reliable")
func _confirm_pickup(action: StringName, accepted: int) -> void:
	var claim: Dictionary = _pickup_claims.get(action, {})
	if multiplayer.is_server() and not claim.is_empty() and claim.peer == multiplayer.get_remote_sender_id():
		_pickup_claims.erase(action)
		_consume_pickup(action, clampi(accepted, 0, claim.quantity),claim.peer)


func _consume_pickup(action: StringName, accepted: int, peer := 0) -> void:
	if not _pickups.has(action) or accepted <= 0:
		return
	var remaining: int = _pickups[action].quantity - accepted
	if peer>0:
		get_parent().security.note_collected(_pickups[action])
		get_parent().crime.loot_taken(peer,_pickups[action].weapon_state)
	_sync_pickup_quantity(action, remaining)
	if not multiplayer.get_peers().is_empty():
		_sync_pickup_quantity.rpc(action, remaining)


@rpc("authority", "call_remote", "reliable")
func _sync_pickup_quantity(action: StringName, quantity: int) -> void:
	if _pickups.has(action):
		if quantity <= 0:
			_forget_pickup(action)
		else:
			_pickups[action].quantity = quantity


func _forget_pickup(action: StringName) -> void:
	var body: Pickup = _pickups[action]
	_pickups.erase(action)
	_civilian_evidence.erase(action)
	_market_drops.erase(action)
	_awake_pickups.erase(action)
	_pickup_claims.erase(action)
	body.hide()
	body.queue_free()


func set_deployment(player: CharacterBody3D, planted: bool) -> void:
	var peer := player.get_multiplayer_authority()
	if multiplayer.is_server():
		_deployment(peer, planted, player.global_position, player.facing_heading())
	else:
		_request_deployment.rpc_id(1, planted, player.global_position, player.facing_heading())


@rpc("any_peer", "call_remote", "reliable")
func _request_deployment(planted: bool, at: Vector3, heading: float) -> void:
	_deployment(multiplayer.get_remote_sender_id(), planted, at, heading)


func _deployment(peer: int, planted: bool, at: Vector3, heading: float) -> void:
	_deployed.erase(peer)
	if not planted or not at.is_finite() or not is_finite(heading):
		return
	var player := _pickup_player(peer)
	if player != null and player.car_pose < 0.03 and player.global_position.distance_to(at) < 1.25:
		_deployed[peer] = [at, heading, Time.get_ticks_msec()]


func can_fire_mount(player: CharacterBody3D, heading: float) -> bool:
	var mount: Array = _deployed.get(player.get_multiplayer_authority(), [])
	return not mount.is_empty() and player.car_pose < 0.03 and player.global_position.distance_to(mount[0]) < 0.85 \
		and absf(angle_difference(mount[1], heading)) <= PI * 0.51 and Time.get_ticks_msec() - int(mount[2]) >= 300


func _set_loot_visible(entry: Dictionary, shown: bool) -> void:
	entry.visual.visible = shown
	entry.area.collision_layer = 2 if shown else 0


const HEADSHOT_DAMAGE := 160
const FLESH := -3


## Wie viel eine Waffe abreißt: 1 Pistole und MP, 2 Gewehr, 3 Schrot aus der Nähe und schwere Kaliber.
static func wound_power(weapon: StringName, distance: float) -> int:
	var style: StringName = Catalog.weapon(weapon).style
	if style in [&"pump",&"tube",&"break"]:
		return 3 if distance<11.0 else 2 if distance<20.0 else 1
	if weapon==&"sawed_shotgun":
		return 3 if distance<6.0 else 2 if distance<10.0 else 1
	if weapon==&"crossbow":
		return 2
	if style in [&"bolt",&"mounted"] or weapon in [&"marksman_rifle",&"silent_rifle"] or weapon in Catalog.CANNONS:
		return 3
	return 1 if style in [&"pistol",&"revolver",&"smg"] else 2


func looked_at(player: CharacterBody3D) -> StringName:
	var found := _looked_at(player)
	return found if found!=&"" or player.car_pose>0.03 else _open_doorway(player)


var _doors_near: Array = []
var _doors_all: Array = []
var _doors_found: Array = []
var _doors_wait := 0

## Offene Türen verschwinden oft in der Wand oder hinter Möbeln. Darum reicht zum Schließen ein Blick in die Öffnung.
func _open_doorway(player: CharacterBody3D) -> StringName:
	var view := get_viewport().get_camera_3d()
	if not view:
		return &""
	var eye := view.global_position
	# Reihum ein Stück der Liste je Bild: Alle Türen im Landkreis auf einmal wären ein Ruckler.
	if _doors_wait>=_doors_all.size():
		_doors_near = _doors_found
		_doors_found = []
		_doors_all = get_tree().get_nodes_in_group("room_door")
		_doors_wait = 0
	var here := player.global_position
	var until := mini(_doors_wait+70,_doors_all.size())
	while _doors_wait<until:
		var door: Variant = _doors_all[_doors_wait]
		if is_instance_valid(door) and door.is_inside_tree() and door.global_position.distance_squared_to(here)<60.0:
			_doors_found.append(door)
			if door not in _doors_near:
				_doors_near.append(door)
		_doors_wait += 1
	var best := 2.7
	var result := &""
	for door in _doors_near:
		if not is_instance_valid(door) or not door.is_inside_tree() or not door.opened or door.has_meta("casino_entrance"):
			continue
		var from: Vector3 = door.to_local(eye)
		var way: Vector3 = door.global_basis.inverse()*-view.global_basis.z
		if absf(way.z)<0.05:
			continue
		var reach := -from.z/way.z
		var at := from+way*reach
		if reach>0.05 and reach<best and absf(at.x)<door.doorway_width*0.5+0.12 and at.y>0.0 and at.y<float(door.get_meta("door_height",2.3))+0.1:
			best = reach
			result = door.action
	return result


func _looked_at(player: CharacterBody3D) -> StringName:
	focused_car = player.vehicle if is_instance_valid(player.vehicle) else car
	var view := get_viewport().get_camera_3d()
	if not view:
		return &""
	var eye: Vector3 = player.tracer_eye_origin() + Vector3.UP * 0.02
	var query := PhysicsRayQueryParameters3D.create(view.global_position, view.global_position - view.global_basis.z * 9.0, 3)
	var ignored: Array[RID] = [player.get_rid()]
	if player.car_pose > 0.8 and is_instance_valid(player.vehicle):
		if player.vehicle.has_method("scoping_for") and player.vehicle.scoping_for(player):
			return &""
		if player.chasing_vehicle() or player.vehicle.is_in_group("player_tank"):
			return _outside_view_action(player)
		ignored.append(player.vehicle.get_rid())
	query.exclude = ignored
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or eye.distance_to(hit.position) > (1.45 if player.car_pose > 0.8 else 3.2):
		return &""
	var focus: Node = hit.collider
	var action: StringName = focus.get_meta("interaction", &"")
	if action in [&"gun_shop",&"gun_paint"]:
		# Was auf Tresen oder Werkbank liegt, geht vor: durch das große Feld hindurch weitersuchen.
		ignored.append(hit.collider.get_rid())
		query.exclude = ignored
		var behind := get_world_3d().direct_space_state.intersect_ray(query)
		if not behind.is_empty() and eye.distance_to(behind.position)<=3.2:
			var goods: Node = behind.collider
			var found: StringName = goods.get_meta("interaction", &"")
			while goods != null and goods != self and not goods is Pickup:
				goods = goods.get_parent()
			if goods is Pickup and _pickups.has(found):
				return found
	while focus != null and focus != self:
		if focus is Car:
			if focus.has_meta("county_taxi"):
				return &""
			focused_car = focus
			if player.car_pose>.03:
				# Vom Sitz aus gibt es nur, was man im Innenraum erreicht: nicht Haube und Kofferraum.
				if focus!=player.vehicle or action in [&"car_hood",&"car_trunk"] or String(action).begins_with("car_wheel_"):
					return &""
				if focus.passenger_seat(player.get_multiplayer_authority())>0:
					return &"exit_passenger" if action in [&"enter_passenger",&"exit_passenger"] else &""
				if action in [&"enter_passenger",&"exit_passenger"]:
					return &""
			elif action==&"exit_passenger":
				return &"enter_passenger"
			elif action==&"":
				var right: bool = is_instance_valid(focus._passenger_door) and focus.to_local(player.global_position).x>0
				if player.global_position.distance_to(focus.passenger_door_position() if right else focus.door_position())<=2.85:
					return &"enter_passenger" if right else &"enter_car"
			break
		focus = focus.get_parent()
	return action


## Von außen sieht man Türgriff und Zündung nicht: Benutzen startet den Motor, im Stand steigt man aus.
func _outside_view_action(player: CharacterBody3D) -> StringName:
	var ridden: Car = player.vehicle
	var peer: int = player.get_multiplayer_authority()
	var parked: bool = absf(ridden.speed)<1.0 and (not ridden.has_method("grounded_for_exit") or ridden.grounded_for_exit())
	if ridden.passenger_seat(peer)>0:
		return &"exit_passenger" if parked else &""
	if ridden.driver_id!=peer:
		return &""
	if not ridden.engine_on and not ridden.wrecked and not ridden.hood_open and ridden._can_run() and not ridden.is_in_group("player_aircraft") and not ridden.is_in_group("player_helicopter"):
		return &"car_ignition"
	return &"exit_car" if parked else &""


func driven_car(peer: int) -> Car:
	var car := occupied_car(peer)
	return car if car and car.driver_id==peer else null


## Zu Fuß ist die häufigste Antwort „keins“: Die gilt für den Rest des Schritts.
var _afoot := {}


func occupied_car(peer: int) -> Car:
	var step := Engine.get_physics_frames()
	if int(_afoot.get(peer,-1))==step:
		return null
	for vehicle in get_tree().get_nodes_in_group("county_vehicle"):
		if vehicle.has_occupant(peer):
			return vehicle
	_afoot[peer] = step
	return null


func fire(player: CharacterBody3D, accuracy: float, weapon: StringName, suppressed: bool) -> void:
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var camera_origin: Vector3 = player.tracer_eye_origin() + view.global_basis.x * 0.12
	var from: Vector3 = player.model.muzzle_position(camera_origin, weapon, suppressed) if player.third_person else camera_origin
	var muzzle_shot: bool = player.third_person and not from.is_equal_approx(camera_origin)
	var effective_range: float = Catalog.weapon(weapon).range
	var forward := -view.global_basis.z
	var aim := view.global_position + forward * effective_range
	var view_hit := _shot_ray(view.global_position, aim, _own_car(player))
	if not view_hit.is_empty():
		aim = view_hit.position
	var direction := aim - from
	if muzzle_shot and direction.dot(forward) <= 0.001:
		direction = forward
	direction = direction.normalized()
	var receiver: Vector3 = camera_origin + forward * 0.34 + view.global_basis.x * 0.13 - Vector3.UP * 0.24
	var ejection: Vector3 = player.model.ejection_position(receiver, weapon) if player.third_person else receiver
	if get_parent().secret.here():
		get_parent().secret.shot(from,direction,weapon)
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_unique_id(), from, direction, weapon, accuracy, suppressed, muzzle_shot, ejection)
	else:
		_request_shot.rpc_id(1, from, direction, weapon, accuracy, suppressed, muzzle_shot, ejection)


## Wer sich aus dem Fenster lehnt, schießt nicht in den eigenen Wagen.
func _own_car(player: CharacterBody3D) -> Array[RID]:
	var own: Array[RID] = []
	var ride := player.vehicle as Car
	if player.lean>0.05 and is_instance_valid(ride):
		own.append(ride.get_rid())
		for wheel in ride.wheel_entities:
			own.append(wheel.get_rid())
	return own


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _shot_ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,1 | Wheel.SHOT_LAYER | 16)
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


func break_window(window: StaticBody3D, shape_index: int, source_peer := 0) -> void:
	if not multiplayer.is_server() or not window.is_in_group("county_window"):
		return
	var path := get_parent().get_path_to(window)
	var pane: int = window.index_from_shape(shape_index)
	if pane < 0 or _broken_windows.get(path,{}).has(pane):
		return
	_set_window(path,pane,true)
	get_parent().security.hear(window.pane_position(pane),13.5,source_peer)
	if not multiplayer.get_peers().is_empty():
		_set_window.rpc(path,pane,true)


@rpc("authority","call_remote","reliable")
func _set_window(path: NodePath, pane: int, broken: bool) -> void:
	var window := get_parent().get_node_or_null(path) as StaticBody3D
	if window and window.is_in_group("county_window") and window.set_pane(pane,broken):
		if broken:
			if not _broken_windows.has(path):
				_broken_windows[path] = {}
			_broken_windows[path][pane] = true
			Sounds.play_at(self,&"glass",window.pane_position(pane),31.0,-7.0)
		else:
			if _broken_windows.has(path):
				_broken_windows[path].erase(pane)
				if _broken_windows[path].is_empty():
					_broken_windows.erase(path)


@rpc("any_peer", "call_remote", "reliable")
func _request_shot(from: Vector3, direction: Vector3, weapon: StringName, accuracy: float, suppressed: bool, muzzle_shot: bool, ejection: Vector3) -> void:
	if multiplayer.is_server():
		_resolve_shot(multiplayer.get_remote_sender_id(), from, direction, weapon, accuracy, suppressed, muzzle_shot, ejection)


## Durchschlag: So viel Schaden bleibt nach einer Wand übrig. Wie viele Wände eine Waffe schafft, steht in weapon_catalog.gd.
const THROUGH_WALL := 0.35
const THROUGH_PANE := 0.9
const WALL_THICK := [0.10,0.20,0.32,0.45,0.60]
const HARD := ["padlock","gadget","security_camera","heist_camera","target_index","air_unit"]


## Wo ein Geschoss auf der anderen Seite wieder herauskommt. cost: 1 je Wand, 2 für Boden oder Decke. Leer: zu dick oder nichts zum Durchschießen.
func _out_of_wall(collider: Node, hit: Dictionary, way: Vector3) -> Dictionary:
	if not collider is StaticBody3D or collider is Wheel or hit.is_empty() or HARD.any(func(key): return collider.has_meta(key)):
		return {}
	var at: Vector3 = hit.position
	if collider.is_in_group("county_window"):
		return {"position":at+way*0.08,"wall":false,"cost":0.0}
	var normal: Vector3 = hit.normal
	var level := absf(normal.y)>0.6
	var space := get_world_3d().direct_space_state
	var point := PhysicsPointQueryParameters3D.new()
	point.collision_mask = 1
	for thick: float in WALL_THICK:
		point.position = at+way*thick
		if not space.intersect_point(point,1).is_empty():
			continue
		var back := _ray(point.position,at)
		if back.is_empty() or back.normal.dot(way)<0.05:
			return {}
		return {"position":back.position,"wall":true,"cost":Catalog.FLOOR_COST if level else 1.0}
	return {}


## Leuchtkugel: wer getroffen wird, brennt; sonst brennt es dort, wo sie liegen bleibt.
func _flare_lands(peer: int, at: Vector3, way: Vector3, struck: Node) -> void:
	var fires: Node = get_parent().ordnance
	if is_instance_valid(struck) and struck.is_in_group("county_actor"):
		fires.burn_actor(struck,peer)
	fires.ignite(at-way*0.25,peer,9.0)


## Der Bolzen bleibt stecken und lässt sich wieder aufheben.
func _arrow_lands(at: Vector3, way: Vector3) -> void:
	spawn_collectible(&"ammo_arrow",1,{},at-way*0.22)


## Verstärkte Mündung des Schützen: beim eigenen Spieler aus der Ausrüstung, sonst aus der gemeldeten Haltung.
func _muzzle_of(shooter: CharacterBody3D) -> StringName:
	if shooter.is_multiplayer_authority():
		return shooter.gear.attachments.get(&"pierce",&"")
	return Catalog.decode_parts(int(shooter._remote_kit)>>4).get(&"pierce",&"")


func _resolve_shot(peer: int, from: Vector3, direction: Vector3, weapon: StringName = &"pistol", accuracy := 0.0, suppressed := false, muzzle_shot := false, ejection := Vector3.INF) -> void:
	var shooter := get_parent().get_node_or_null("Players/%d" % peer) as CharacterBody3D
	if shooter == null or not from.is_finite() or not direction.is_finite() or not is_finite(accuracy) or not Catalog.WEAPONS.has(weapon):
		return
	if shooter.global_position.distance_to(from) > 4.0 or not is_equal_approx(direction.length(), 1.0):
		return
	var spec := Catalog.weapon(weapon)
	var heading := atan2(-direction.x, -direction.z)
	if get_parent().crime and not get_parent().crime.can_fire(peer,shooter.global_position):
		return
	var pierce := Catalog.pierce(weapon,_muzzle_of(shooter))
	if spec.mounted and not can_fire_mount(shooter, heading):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_shot.get(peer, -1000)) < int(spec.interval * 800.0):
		return
	_last_shot[peer] = now
	var population = get_parent().population
	if spec.style in [&"launcher",&"flamethrower"]:
		var side := direction.cross(Vector3.UP).normalized()
		var mouth := from if muzzle_shot else from+direction*0.55+side*0.12-Vector3.UP*0.10
		var wall := _ray(shooter.tracer_eye_origin(),mouth)
		if not wall.is_empty():
			mouth = wall.position-direction*0.1
		if spec.style==&"launcher":
			get_parent().ordnance.launch(peer,&"rocket",mouth,direction)
			population.gunshot(from,peer)
			get_parent().security.hear(from,40.0,peer)
		elif weapon==&"arc_thrower":
			get_parent().ordnance.storm(peer,mouth,direction)
			if now%6==0:
				population.gunshot(from,peer)
		else:
			get_parent().ordnance.flame(peer,mouth,direction)
			if now%6==0:
				population.gunshot(from,peer)
		return
	var cover := {}
	if muzzle_shot:
		var eye: Vector3 = shooter.tracer_eye_origin()
		cover = _ray(eye, from)
		if not cover.is_empty():
			from = cover.position.move_toward(eye, 0.09)
	var headshot := false
	var endpoints := PackedVector3Array()
	var normals := PackedVector3Array()
	var targets := PackedInt32Array()
	var threatened := {}
	var confirmed := false
	var lock_hit := &""
	var struck: Node
	var vehicle_hits := {}
	var right := direction.cross(Vector3.UP).normalized() if absf(direction.y) < 0.98 else Vector3.RIGHT
	var up := right.cross(direction).normalized()
	var spread := clampf(accuracy, 0.0, float(spec.spread) * 2.0)
	var own := _own_car(shooter)
	for pellet in range(spec.pellets):
		var ray_dir := (direction + right * randf_range(-spread, spread) + up * randf_range(-spread, spread)).normalized()
		var far := from + ray_dir * float(spec.range)
		var start := from
		var walls := 0
		var spent := 0.0
		var force := 1.0
		while true:
			var hit := _vehicle_occupant_shot(start,far,_shot_ray(start,far,own),own) if cover.is_empty() else cover
			var impact: Vector3 = hit.get("position", far)
			var collider: Node = hit.get("collider")
			var pierced := _through_glass(start,impact,weapon,shooter.vehicle if not own.is_empty() else null)
			if pierced.stop.is_finite():
				impact = pierced.stop
				collider = null
				hit = {"normal":-ray_dir}
			var flesh := false
			for other in get_parent().players.get_children():
				if other==shooter or not cover.is_empty() or not own.is_empty() and other.vehicle==shooter.vehicle:
					continue
				var contact := _player_bullet_impact(other,start,impact)
				if not contact.is_finite():
					continue
				var height: float = contact.y-other.collider.global_position.y
				var region := &"head" if height>0.48 else &"right_leg" if height< -0.35 else &"torso"
				var damage := 52 if region==&"head" else 19 if region==&"right_leg" else 31
				if weapon in Catalog.CANNONS:
					damage *= 2
				# Ein Kopftreffer bleibt auch hinter Wänden ein Kopftreffer.
				damage = damage if region==&"head" else maxi(1,roundi(damage*force))
				var power := wound_power(weapon,from.distance_to(contact)) if walls==0 else mini(1,wound_power(weapon,from.distance_to(contact)))
				var victim: int = other.get_multiplayer_authority()
				if victim==multiplayer.get_unique_id():
					_friendly_hit(damage,from,spec.ammo,region,power,contact)
				else:
					_friendly_hit.rpc_id(victim,damage,from,spec.ammo,region,power,contact)
				impact = contact
				collider = null
				hit = {}
				confirmed = true
				flesh = true
				break
			get_parent().power.shot(start,impact)
			if collider and collider.has_meta("gadget"):
				get_parent().characters.break_gadget(collider)
			if collider is StaticBody3D and collider.is_in_group("county_window"):
				break_window(collider,hit.shape,peer)
			if collider and collider.has_meta("heist_camera") and get_parent().heist:
				confirmed = get_parent().heist.damage_camera(collider.get_meta("heist_camera")) or confirmed
			if collider and collider.has_meta("padlock") and lock_hit==&"":
				lock_hit = collider.get_meta("padlock")
				confirmed = true
			if collider and collider.has_meta("security_camera"):
				confirmed = get_parent().security.damage_camera(collider) or confirmed
			if collider and collider.is_in_group("county_actor"):
				var region := impact.y-float(collider.global_position.y)
				var head := 0.99 if collider.is_in_group("county_seated_vehicle_actor") else 1.31
				# Kopftreffer sind tödlich: 160 Schaden (auch Schutzwesten halten das kaum auf). Der Boss
				# rechnet Kopf und Uhrwerk selbst (central_boss.gd) und bekommt den alten Grundwert.
				var head_damage := 52 if collider.get("combat_phase")!=null else HEADSHOT_DAMAGE
				var damage := head_damage if region>head else 31 if region>0.72 else 19
				if weapon in Catalog.CANNONS and region<=head and walls==0:
					damage *= 4
				damage = damage if region>head else maxi(1,roundi(damage*force))
				struck = collider
				var health_before: int = collider.health
				if collider.get("combat_phase")==null:
					collider.wound_power = wound_power(weapon,from.distance_to(impact)) if walls==0 else 1
					collider.wound_point = impact
					collider.spent = walls>0
					collider.torn = weapon in Catalog.CANNONS and walls==0
					flesh = true
				if collider.receive_shot(damage,from,peer,1.35,impact):
					confirmed = true
					if region>head and health_before>0:
						headshot = true
					if population != null:
						population.actor_hurt(collider,peer)
					if health_before > 0 and collider.health==0 and get_parent().crime:
						get_parent().crime.killed(peer,collider.uniform,impact)
			if hit.has("at_wheel"):
				if population.road_traffic.kill_driver(collider,peer,impact,from,wound_power(weapon,from.distance_to(impact)),hit.at_wheel):
					headshot = headshot or hit.at_wheel
				flesh = true
				confirmed = true
				collider = null
			if collider and collider.has_meta("air_unit"):
				if population != null:
					population.air_hit(collider.get_meta("air_unit"),6 if weapon==&"anti_rifle" else 3 if weapon in [&"heavy_mg",&"bolt_rifle",&"marksman_rifle"] else 1)
				confirmed = true
				# Kein Einschussloch in der Luft: Der Hubschrauber fliegt weiter.
				collider = null
				hit = {}
			if collider is Fixture and collider.kind == "vase":
				interiors.activate(collider,peer)
			endpoints.append(impact)
			# Bei Fleisch gibt es kein Einschussloch, sondern Blut (Ziel -3).
			normals.append(Vector3.ZERO if flesh else hit.get("normal", Vector3.ZERO))
			var wheel_hit := collider is Wheel
			var vehicle: Car = collider.get_parent() as Car if wheel_hit else collider as Car
			if vehicle:
				if not vehicle_hits.has(vehicle):
					var wheels: Array[int] = []
					vehicle_hits[vehicle] = {"body":0,"wheels":wheels}
				if wheel_hit:
					vehicle_hits[vehicle].wheels.append(collider.index)
				elif vehicle!=pierced.car:
					vehicle_hits[vehicle].body += 1
			var target := -2 if vehicle == car else int(collider.get_meta("target_index", -1)) if collider else -1
			targets.append(FLESH if flesh else target)
			confirmed = confirmed or target >= 0 or vehicle != null
			_find_threatened_peers(peer, start, impact, threatened)
			# Durch die Wand hindurch: dahinter kommt nur noch wenig an.
			var out := _out_of_wall(collider,hit,ray_dir) if cover.is_empty() and not flesh and is_same(hit.get("collider"),collider) else {}
			if out.is_empty() or spent+float(out.cost)>pierce+0.001:
				break
			walls += int(out.wall)
			spent += float(out.cost)
			# Was vom Durchschlag übrig ist, macht die Kugel dahinter stärker.
			force *= THROUGH_WALL+0.30*clampf(pierce-spent,0.0,1.0) if out.wall else THROUGH_PANE
			start = out.position+ray_dir*0.01
			if out.wall:
				endpoints.append(out.position)
				normals.append(ray_dir)
				targets.append(-1)
			if start.distance_squared_to(from)>=float(spec.range)*float(spec.range):
				break
	get_parent().security.register_warning_shot(shooter,from,endpoints)
	_notify_threatened(threatened,from)
	var quiet: bool = weapon in Catalog.HUSHED or suppressed and &"suppressor" in Catalog.choices(weapon, &"barrel")
	if weapon==&"flare_pistol":
		_flare_lands(peer,endpoints[0],direction,struck)
	elif weapon==&"crossbow" and randf()<0.75:
		_arrow_lands(endpoints[0],direction)
	# Mit Schalldämpfer hört kein NPC den Schuss. Ohne laufen Zivilisten weg, der Rest sieht nach.
	if lock_hit!=&"":
		# Alle ringsum kommen nachsehen, statt wegzulaufen (county_locks.gd).
		get_parent().locks.break_open(lock_hit,peer,quiet)
	elif not quiet:
		if population != null:
			population.gunshot(from,peer)
		get_parent().security.hear(from,21.0,peer)
	if confirmed:
		count_target_hits(targets)
		hit_feedback(peer, &"headshot" if headshot else &"shot")
	for vehicle in vehicle_hits:
		var damage: Dictionary = vehicle_hits[vehicle]
		vehicle.receive_bullet_damage(damage.body,damage.wheels,weapon)
	var visible_muzzle := muzzle_shot and cover.is_empty()
	if not ejection.is_finite() or shooter.global_position.distance_to(ejection) > 3.0:
		ejection = from
	_shot_effect(from,endpoints,normals,targets,quiet,visible_muzzle,ejection,direction,peer,spec.pellets>1,weapon)
	if not multiplayer.get_peers().is_empty():
		_shot_effect.rpc(from,endpoints,normals,targets,quiet,visible_muzzle,ejection,direction,peer,spec.pellets>1,weapon)


func police_passenger_origin(escort: Car) -> Vector3:
	return escort.to_global(Vector3(0.94,1.30,-0.32))


func police_wheel_target(escort: Car, suspect: Car) -> Vector3:
	var from := police_passenger_origin(escort)
	var excluded := _police_vehicle_exclusions(escort)
	var target := Vector3.INF
	var best := 42.0*42.0
	for wheel in suspect.wheel_entities:
		var distance := from.distance_squared_to(wheel.global_position)
		if wheel.health<=0 or distance>=best:
			continue
		var outer := suspect.global_basis.x*signf(wheel.position.x)*0.10
		for at: Vector3 in [wheel.global_position,wheel.global_position+outer]:
			var hit := _shot_ray(from,at,excluded)
			if hit.get("collider")==wheel:
				best = distance
				target = at
				break
	return target


func _police_vehicle_exclusions(escort: Car) -> Array[RID]:
	var excluded: Array[RID] = [escort.get_rid()]
	for wheel in escort.wheel_entities:
		excluded.append(wheel.get_rid())
	return excluded


func police_clear_window(officer: CharacterBody3D, target: Vector3) -> bool:
	var from := officer.global_position+Vector3.UP*1.35
	if from.distance_squared_to(target)>28.0*28.0:
		return false
	var excluded: Array[RID] = [officer.get_rid()]
	# Polizei schießt an den eigenen Einsatzschilden vorbei.
	for shield in get_tree().get_nodes_in_group("riot_shield"):
		excluded.append((shield as CollisionObject3D).get_rid())
	var hit := _shot_ray(from,target,excluded)
	var window := hit.get("collider") as StaticBody3D
	if not window or not window.is_in_group("county_window"):
		return false
	break_window(window,hit.shape)
	var endpoints := PackedVector3Array([hit.position])
	var normals := PackedVector3Array([hit.normal])
	var targets := PackedInt32Array([-1])
	_shot_effect(from,endpoints,normals,targets,false,true,Vector3.INF,Vector3.FORWARD,0,false,officer.duty_weapon)
	if not multiplayer.get_peers().is_empty():
		_shot_effect.rpc(from,endpoints,normals,targets,false,true,Vector3.INF,Vector3.FORWARD,0,false,officer.duty_weapon)
	return true


func queue_police_shot(officer: CharacterBody3D, target: Vector3, player: CharacterBody3D, escort: Car = null, damage := 24, origin := Vector3.INF, blind := false) -> void:
	if get_tree().paused:
		return
	if multiplayer.is_server():
		_police_shots.append({"officer":officer.get_instance_id(),"at":target,
			"player":player.get_instance_id() if player else 0,"escort":escort.get_instance_id() if escort else 0,"damage":damage,"origin":origin,"blind":blind})


## Kein Sichtkontakt, aber er ist sich ziemlich sicher, dass jemand gleich hinter der Wand steht: selten ein Schuss
## hindurch. Trifft fast nie, und wenn, tut es nicht sehr weh.
const GUESS_CHANCE := 0.22


func guess_shot(officer: CharacterBody3D, suspect: CharacterBody3D, lost_for: float, now: float) -> void:
	if now<float(officer.get_meta("guess_at",0.0)):
		return
	officer.set_meta("guess_at",now+randf_range(2.5,6.0))
	var at := suspect.global_position
	if lost_for>7.0 or absf(at.y-officer.global_position.y)>2.0 or at.distance_to(officer.global_position)>15.0 or randf()>GUESS_CHANCE:
		return
	at += Vector3(randf_range(-0.9,0.9),0.1,randf_range(-0.9,0.9))
	officer.set_meta("guessing",[now+0.7,at])
	queue_police_shot(officer,at,suspect,null,24,Vector3.INF,true)


func police_shot(officer: CharacterBody3D, target: Vector3, player: CharacterBody3D, escort: Car = null, damage := 24, origin := Vector3.INF, blind := false) -> void:
	if get_tree().paused or not multiplayer.is_server() or officer.get("ko"):
		return
	get_parent().characters.shooting(officer.global_position)
	if player and officer.get("uniform") and get_parent().gangs.rival_of_police(officer):
		player = null
	var from: Vector3 = origin if origin.is_finite() else officer.gun_point() if officer.has_method("gun_point") else officer.global_position+Vector3.UP*1.35
	var excluded: Array[RID] = [officer.get_rid()]
	var rail := bool(escort and escort.has_method("has_mafia_rails") and escort.has_mafia_rails() and officer.is_mafia_rider())
	if escort:
		from = escort.mafia_rail_shot_origin(officer.seat_side) if rail else police_passenger_origin(escort)
		excluded.append_array(_police_vehicle_exclusions(escort))
	var range_to_target := from.distance_to(target)
	var arm: StringName = Catalog.weapon(officer.duty_weapon).style
	if damage==24 and arm==&"smg":
		damage = 11
	elif damage==24 and arm==&"pump":
		damage = roundi(lerpf(46.0,9.0,smoothstep(4.0,28.0,range_to_target)))
	var aim := from.direction_to(target)
	var side := aim.cross(Vector3.UP).normalized()
	var up := side.cross(aim).normalized()
	var spread := 0.16+range_to_target*(0.025 if officer.duty_weapon==&"light_carbine" else 0.034)
	if officer.has_meta("ghost"):
		spread *= 0.55
	if officer.has_meta("stash_guard"):
		var error_per_meter := 0.035 if officer.has_meta("armor") else 0.055
		spread += 0.08+range_to_target*error_per_meter
	if escort:
		spread += 0.17+absf(escort.speed)*0.016
	if blind:
		spread = 0.9+range_to_target*0.07
	var drift := Vector2(randf_range(-spread,spread),randf_range(-spread,spread))
	if randf()<0.27:
		drift.x += (-1.0 if drift.x<0.0 else 1.0)*maxf(0.75,spread)
	var direction := from.direction_to(target+side*drift.x+up*drift.y)
	var end := from+direction*maxf(46.0,range_to_target+0.5)
	var start := from
	var holes := []
	if blind:
		# Auf gut Glück durch die Wand, hinter der er jemanden vermutet.
		for i in 2 if float(Catalog.weapon(officer.duty_weapon).pierce)>=2.0 else 1:
			var wall := _shot_ray(start,end,excluded)
			var out := _out_of_wall(wall.get("collider"),wall,direction) if not wall.is_empty() else {}
			if out.is_empty() or not out.wall or float(out.cost)>1.0:
				break
			holes.append([wall.position,wall.normal])
			holes.append([out.position,direction])
			start = out.position+direction*0.01
			damage = maxi(1,roundi(damage*THROUGH_WALL))
	var hit := _vehicle_occupant_shot(start,end,_shot_ray(start,end,excluded),excluded)
	var collider: Node = hit.get("collider")
	end = hit.get("position",end)
	var pierced := _through_glass(start,end,officer.duty_weapon,escort)
	if pierced.stop.is_finite():
		end = pierced.stop
		collider = null
		hit = {"normal":-direction}
	var flesh := false
	var player_impact := _player_bullet_impact(player,start,end)
	if rail and not player_impact.is_finite():
		player_impact = _rail_driver_impact(player,from,direction,collider,end,excluded)
	if player_impact.is_finite():
		end = player_impact
		flesh = true
		hit.clear()
		var caliber: StringName = Catalog.weapon(officer.duty_weapon).ammo if officer.has_meta("large_stash_guard") else &""
		melee._feedback(player.get_multiplayer_authority(),damage,from,&"police",caliber,wound_power(officer.duty_weapon,from.distance_to(end)),end)
	elif collider is StaticBody3D and collider.is_in_group("county_window"):
		break_window(collider,hit.shape)
	elif collider is Wheel or collider is Car:
		var wheels: Array[int] = []
		var vehicle := collider as Car
		if collider is Wheel:
			vehicle = collider.get_parent() as Car
			wheels.append(collider.index)
		vehicle.receive_bullet_damage(int(wheels.is_empty() and vehicle!=pierced.car),wheels,officer.duty_weapon)
	elif collider and collider.is_in_group("county_actor"):
		if collider.get("combat_phase")==null:
			collider.wound_power = wound_power(officer.duty_weapon,from.distance_to(end))
			collider.wound_point = end
			collider.spent = not holes.is_empty()
			flesh = true
		collider.receive_shot(damage,from,0,1.25,end)
	var endpoints := PackedVector3Array([end])
	var normals := PackedVector3Array([Vector3.ZERO if flesh else hit.get("normal",Vector3.ZERO)])
	var targets := PackedInt32Array([FLESH if flesh else -1])
	for hole in holes:
		endpoints.append(hole[0])
		normals.append(hole[1])
		targets.append(-1)
	if arm==&"pump" and holes.is_empty():
		# Die übrigen Schrotkörner: nur zu sehen, der Schaden steckt im ersten.
		for pellet in 5:
			var way := (direction+side*randf_range(-0.055,0.055)+up*randf_range(-0.055,0.055)).normalized()
			var found := _shot_ray(from,from+way*46.0,excluded)
			endpoints.append(found.get("position",from+way*46.0))
			normals.append(found.get("normal",Vector3.ZERO) if found.get("collider") is StaticBody3D else Vector3.ZERO)
			targets.append(-1)
	var threatened := {}
	_find_threatened_peers(0,start,end,threatened)
	if player_impact.is_finite():
		threatened[player.get_multiplayer_authority()] = true
	_notify_threatened(threatened,from)
	_shot_effect(from,endpoints,normals,targets,officer.has_meta("silenced"),true,Vector3.INF,Vector3.FORWARD,0,false,officer.duty_weapon)
	if not multiplayer.get_peers().is_empty():
		_shot_effect.rpc(from,endpoints,normals,targets,officer.has_meta("silenced"),true,Vector3.INF,Vector3.FORWARD,0,false,officer.duty_weapon)


@rpc("authority","call_remote","reliable")
func _friendly_hit(damage: int, origin: Vector3, caliber: StringName, region: StringName, power := 0, at := Vector3.INF) -> void:
	var local := _pickup_player(multiplayer.get_unique_id())
	if local:
		local.take_bullet(power,at,origin)
		local.apply_damage(damage,origin,caliber,region)


func _vehicle_occupant_shot(from: Vector3,to: Vector3,original: Dictionary,exclude: Array[RID] = []) -> Dictionary:
	var direction := from.direction_to(to)
	if direction.is_zero_approx():
		return original
	var first := original.get("collider") as Car
	var original_end: Vector3 = original.get("position",to)
	var closest := from.distance_to(to)
	var initial_limit := from.distance_to(original_end)
	var through_cabin := -1.0
	var selected: Node3D
	for actor in get_tree().get_nodes_in_group("county_seated_vehicle_actor"):
		if actor.health<=0 or not actor.is_visible_in_tree() or exclude.has(actor.get_rid()):
			continue
		var vehicle := actor.seated_car as Car
		if not is_instance_valid(vehicle) or exclude.has(vehicle.get_rid()):
			continue
		var obstruction := initial_limit
		if vehicle==first:
			if through_cabin<0.0:
				var next_excluded: Array[RID] = exclude.duplicate()
				next_excluded.append(vehicle.get_rid())
				var blocked := _shot_ray(from,to,next_excluded)
				through_cabin = from.distance_to(blocked.get("position",to))
			obstruction = through_cabin
		for region in [Vector2(1.13,0.19),Vector2(0.82,0.26)]:
			var center: Vector3 = actor.global_position+vehicle.global_basis.y*region.x
			var offset := center-from
			var projection := offset.dot(direction)
			var radial := offset.length_squared()-projection*projection
			if radial>region.y*region.y:
				continue
			var distance := projection-sqrt(maxf(0.0,region.y*region.y-radial))
			if distance<0.0 or distance>=minf(closest,obstruction):
				continue
			var point := from+direction*distance
			if not vehicle.cabin_allows_shot(from,point):
				continue
			closest = distance
			selected = actor
	# Fahrer im normalen Verkehr sind nur Figuren, keine eigenen NPCs.
	var population = get_parent().population
	if population and is_instance_valid(population.road_traffic):
		var driver: Dictionary = population.road_traffic.driver_on_line(from,direction,closest)
		if not driver.is_empty() and not exclude.has(driver.car.get_rid()):
			var limit := initial_limit
			if driver.car==first:
				var next_excluded: Array[RID] = exclude.duplicate()
				next_excluded.append(driver.car.get_rid())
				limit = from.distance_to(_shot_ray(from,to,next_excluded).get("position",to))
			if driver.distance<limit:
				return {"collider":driver.car,"position":driver.position,"normal":-direction,"at_wheel":driver.head}
	if selected:
		return {"collider":selected,"position":from+direction*closest,"normal":-direction}
	return original


func _rail_driver_impact(player: CharacterBody3D, from: Vector3, direction: Vector3, obstacle: Node, stop: Vector3, excluded: Array[RID]) -> Vector3:
	if not is_instance_valid(player) or player.health<=0:
		return Vector3.INF
	var car := driven_car(player.get_multiplayer_authority())
	if not is_instance_valid(car):
		return Vector3.INF
	var center := car.driver_position()+car.global_basis.y*0.46
	var along := (center-from).dot(direction)
	var near := from+direction*along
	if along<0.0 or near.distance_squared_to(center)>0.30*0.30 or not car.cabin_allows_shot(from,near):
		return Vector3.INF
	if obstacle==car:
		var ignored := excluded.duplicate()
		ignored.append_array(_police_vehicle_exclusions(car))
		var blocked := _shot_ray(from,near,ignored)
		return near if blocked.is_empty() else Vector3.INF
	return near if from.distance_squared_to(stop)>=along*along else Vector3.INF


func _player_bullet_impact(player: CharacterBody3D, from: Vector3, to: Vector3) -> Vector3:
	if not is_instance_valid(player) or player.health<=0:
		return Vector3.INF
	if player.car_pose>0.03:
		return _riding_player_impact(player,from,to)
	# Players use collision layer zero for co-op movement. Use their live capsule for the bullet.
	var line: PackedVector3Array = player.body_line()
	if not line.is_empty():
		var lying := line.size()==2
		for i in line.size()-1:
			var near := Geometry3D.get_closest_points_between_segments(from,to,line[i],line[i+1])
			var thick := 0.19 if lying else 0.24 if i==0 else 0.28
			if near[0].distance_squared_to(near[1])<=thick*thick:
				return near[0]
		return Vector3.INF
	var shape: CapsuleShape3D = player.collider.shape
	var center: Vector3 = player.collider.global_position
	var height := shape.height
	if not player.is_multiplayer_authority() and player._remote_posture.x>0.5:
		height = player.CROUCH_HEIGHT
		center.y -= (shape.height-height)*0.5
	var axis := Vector3.UP*maxf(0.0,height*0.5-shape.radius)
	var closest := Geometry3D.get_closest_points_between_segments(from,to,center-axis,center+axis)
	if closest[0].distance_squared_to(closest[1]) <= shape.radius*shape.radius:
		return closest[0]
	return Vector3.INF


## Autoscheiben auf dem Weg der Kugel. Einfaches Glas zerspringt und lässt sie durch, besseres hält sie auf:
## Dann steht in "stop", wo. "car" ist der Wagen, dessen Glas getroffen wurde.
func _through_glass(from: Vector3, to: Vector3, weapon: StringName, skip: Node3D) -> Dictionary:
	var result := {"stop":Vector3.INF,"car":null}
	var near: Array = []
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		if car==skip or not car is Car or not car.glass or not car.is_visible_in_tree():
			continue
		var middle: Vector3 = car.global_position+Vector3.UP
		if Geometry3D.get_closest_point_to_segment(middle,from,to).distance_squared_to(middle)<9.0:
			near.append(car)
	near.sort_custom(func(a,b): return a.global_position.distance_squared_to(from)<b.global_position.distance_squared_to(from))
	for car: Car in near:
		var pane: int = car.glass.pane_for(from,to)
		if pane<0:
			continue
		var at: Vector3 = car.glass.entry_point
		result.car = car
		var held: bool = not car.glass.broken(pane) and car.glass.tier(pane)>1
		car.glass.damage(pane,weapon)
		if held:
			result.stop = at
			return result
		# Hinten wieder hinaus.
		var middle := at+from.direction_to(to)*0.05
		if car.cabin_box().has_point(car.to_local(middle)):
			var behind: int = car.glass.pane_for(middle,to)
			if behind>=0:
				var out: Vector3 = car.glass.entry_point
				var sturdy: bool = not car.glass.broken(behind) and car.glass.tier(behind)>1
				car.glass.damage(behind,weapon)
				if sturdy:
					result.stop = out
					return result
	return result


## Spieler im Auto: getroffen wird, wer sich hinauslehnt oder hinter einer kaputten Scheibe sitzt.
func _riding_player_impact(player: CharacterBody3D, from: Vector3, to: Vector3) -> Vector3:
	var car := player.vehicle as Car
	if is_instance_valid(car) and car.is_in_group("two_wheeler") and player.car_pose>0.6:
		# Auf dem Zweirad schützt nichts: vom Sattel bis zum Kopf. Der Strahl endet oft schon am Rahmen, daher etwas weiter.
		var saddle: Vector3 = player.global_position
		var chest := Geometry3D.get_closest_points_between_segments(from,to+from.direction_to(to)*0.45,saddle-car.global_basis.y*0.12,saddle+car.global_basis.y*0.55)
		return chest[0] if chest[0].distance_squared_to(chest[1])<=0.29*0.29 else Vector3.INF
	if not is_instance_valid(car) or player.car_pose<0.95 or car.is_in_group("player_helicopter") or car.is_in_group("player_fighter"):
		return Vector3.INF
	var center: Vector3 = player.lean_point() if player.lean>0.5 else car.to_global(car.to_local(player.global_position)+Vector3(0,0.42,0))
	# Beim großen Transporter endet der Strahl schon am Blech, die Kugel fliegt durch die offene Scheibe weiter.
	var far := to+from.direction_to(to)*(1.6 if car.civilian_style=="bigvan" else 0.0)
	var near := Geometry3D.get_closest_point_to_segment(center,from,far)
	if near.distance_squared_to(center)>0.31*0.31:
		return Vector3.INF
	if player.lean>0.5:
		return near if from.distance_to(near)<from.distance_to(to)+0.3 else Vector3.INF
	var pane: int = car.glass.pane_for(from,near) if car.glass else -1
	return near if pane>=0 and car.glass.broken(pane) else Vector3.INF


func count_target_hits(targets: PackedInt32Array) -> void:
	var counted := false
	for index in targets:
		if _dummy_labels.has(index):
			_dummy_hits[index] += 1
			counted = true
	if counted:
		_sync_dummy_hits(_dummy_hits)
		if not multiplayer.get_peers().is_empty():
			_sync_dummy_hits.rpc(_dummy_hits)


func hit_feedback(peer: int, kind: StringName) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_hit_feedback(kind)
	else:
		_receive_hit_feedback.rpc_id(peer, kind)


@rpc("authority", "call_remote", "reliable")
func _receive_hit_feedback(kind: StringName) -> void:
	var player := _pickup_player(multiplayer.get_unique_id())
	if player != null:
		player.hud.confirm_hit(kind)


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


func _notify_threatened(threatened: Dictionary, from: Vector3) -> void:
	for victim in threatened:
		if victim==multiplayer.get_unique_id():
			_incoming_fire(from)
		else:
			_incoming_fire.rpc_id(victim,from)


@rpc("authority", "call_remote", "reliable")
func _sync_dummy_hits(totals: PackedInt32Array) -> void:
	_dummy_hits = totals
	for index in _dummy_labels:
		var label: Label3D = _dummy_labels[index]
		label.text = "DUMMY %02d\nHITS %d" % [index + 1, _dummy_hits[index]]


@rpc("authority", "call_remote", "unreliable")
func _shot_effect(from: Vector3, endpoints: PackedVector3Array, normals: PackedVector3Array, targets: PackedInt32Array, quiet: bool, visible_muzzle := false,
		ejection := Vector3.INF, direction := Vector3.FORWARD, _peer := 0, wide_case := false, weapon := &"pistol") -> void:
	if ejection.is_finite() and weapon not in [&"crossbow",&"flare_pistol"]:
		var up := Vector3.RIGHT if absf(direction.y) > 0.97 else Vector3.UP
		Debris.casing(self, Transform3D(Basis.looking_at(direction, up), ejection), wide_case)
	var barrel := _visible_barrel(_peer,from,weapon,quiet)
	if not barrel.is_equal_approx(from):
		from = barrel
		visible_muzzle = true
	if _peer>0 and weapon not in Catalog.HUSHED:
		_player_blast(_peer,from,direction,weapon,quiet)
	Sounds.play_shot(self,weapon,from,quiet)
	if Catalog.weapon(weapon).style==&"pump":
		_rack(from)
	var wet := 0
	for index in range(endpoints.size()):
		var impact := endpoints[index]
		if index<3 and not get_viewport().disable_3d:
			_play_tracer(from,impact,0.0 if visible_muzzle else 0.18)
		var target_id := targets[index]
		if not normals[index].is_zero_approx():
			_add_bullet_hole(impact, normals[index], target_id)
		wet += int(target_id==FLESH)
		if target_id==FLESH and wet%4==1:
			get_parent().gore.hit(impact,from.direction_to(impact),wound_power(weapon,from.distance_to(impact)))
			get_parent().wounds.touched(impact,wound_power(weapon,from.distance_to(impact)))
		if target_id >= 0 and target_id < _targets.size():
			_react_to_hit(target_id)


## Feuer und Pulverdampf nur an Waffen von Spielern. In der Ich-Ansicht kommt das Feuer aus first_person_rig.gd.
var _blasts := {}


func _player_blast(peer: int, at: Vector3, way: Vector3, weapon: StringName, quiet: bool) -> void:
	var shooter := get_parent().get_node_or_null("Players/%d" % peer) as CharacterBody3D
	if not shooter or get_viewport().disable_3d:
		return
	if not is_instance_valid(_blasts.get(peer)):
		_blasts[peer] = preload("res://muzzle_blast.gd").new()
		add_child(_blasts[peer])
		_blasts[peer].with_light()
	var own: bool = shooter.is_multiplayer_authority() and not shooter.third_person
	var night: float = get_parent().lighting.night_weight if get_parent().get("lighting") else 0.0
	_blasts[peer].burst(at,way,weapon,quiet,not own,true,lerpf(1.0,0.26,night))
	if own and not quiet:
		_blasts[peer].flash(at+way*0.25)


## Der Vorderschaft: zurück und vor, kurz nach dem Schuss.
func _rack(at: Vector3) -> void:
	await get_tree().create_timer(0.27).timeout
	Sounds.play_at(self,&"pump_rack",at,26.0,-5.0,randf_range(0.95,1.05))


## Gerechnet wird der Schuss vom Auge aus; zu sehen sein soll er an der Mündung der gezeichneten Waffe.
func _visible_barrel(peer: int, from: Vector3, weapon: StringName, quiet: bool) -> Vector3:
	var shooter := get_parent().get_node_or_null("Players/%d" % peer) as CharacterBody3D if peer>0 else null
	if not shooter:
		return from
	var barrel := from
	if shooter.is_multiplayer_authority() and not shooter.third_person:
		barrel = shooter.gear.rig.barrel_in_world(shooter.camera,quiet)
	elif shooter.model.visible:
		barrel = shooter.model.muzzle_position(from,weapon,quiet)
	return barrel if barrel.is_finite() and barrel.distance_to(from)<2.5 else from


func _play_tracer(from: Vector3, to: Vector3, gap: float) -> void:
	for tracer in _tracers:
		if not tracer.is_processing():
			tracer.restart(from,to,gap)
			return
	if _tracers.size()>=36:
		return
	var tracer := Tracer.new()
	add_child(tracer)
	_tracers.append(tracer)
	tracer.restart(from,to,gap)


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
