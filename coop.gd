extends Node3D

const PORT := 7000
const PLAYER := preload("res://player.tscn")
const Bindings := preload("res://keybindings.gd")
const ServiceDialog := preload("res://vehicle_service_dialog.gd")
const CountyMap := preload("res://county_map.gd")
const CountyClock := preload("res://county_clock.gd")
const Population := preload("res://county_population.gd")
const CountyCrime := preload("res://county_crime.gd")
const CountySecurity := preload("res://county_security.gd")
const CountyLockDialog := preload("res://county_lock_dialog.gd")
const CountyMarket := preload("res://county_market.gd")

var _active_panel: Control
var _coop_from_pause := false
var service_dialog: ServiceDialog
var minimap: CountyMap
var world_map: CountyMap
var clock: CountyClock
var population: Population
var crime: CountyCrime
var security: CountySecurity
var market: CountyMarket
var waypoints: Node3D
var lock_dialog: CountyLockDialog
var property_panel: PanelContainer
var _property_text: Label
var _property_from_map := false
var _hud_tick := 0.0
var city: Node3D

@onready var players: Node3D = $Players
@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var menu: Control = $Interface/Menu
@onready var chat := $Interface/CheatChat
@onready var address: LineEdit = $Interface/Menu/Fields/Address
@onready var status: Label = $Interface/Menu/Fields/Status
@onready var host_button: Button = $Interface/Menu/Fields/Actions/Host
@onready var join_button: Button = $Interface/Menu/Fields/Actions/Join
@onready var leave_button: Button = $Interface/Menu/Fields/Actions/Leave
@onready var pause_menu: Control = $Interface/Pause
@onready var settings_menu: Control = $Interface/Settings
@onready var binding_menu: Control = $Interface/Bindings
@onready var hint: Label = $Interface/Hint
@onready var field_site: Node3D = $FieldSite
@onready var field_menu: Control = $Interface/FieldMenu


func _ready() -> void:
	preload("res://county_audio_settings.gd").setup($Interface/Settings/Fields)
	city = $Landscape.get_node("City")
	clock = CountyClock.new()
	clock.name = "CountyClock"
	clock.add_to_group("county_clock")
	add_child(clock)
	$Landscape/StreetFurniture.clock = clock
	population = Population.new()
	population.name = "CountyPopulation"
	add_child(population)
	population.build(self,$Landscape,city,clock)
	crime = CountyCrime.new()
	crime.name = "CountyCrime"
	crime.world = self
	add_child(crime)
	security = CountySecurity.new()
	security.name = "CountySecurity"
	security.world = self
	add_child(security)
	market = CountyMarket.new()
	market.name = "CountyMarket"
	add_child(market)
	market.setup(self)
	waypoints = preload("res://county_waypoints.gd").new()
	waypoints.world = self
	add_child(waypoints)
	lock_dialog = CountyLockDialog.new()
	lock_dialog.security = security
	$Interface.add_child(lock_dialog)
	_create_property_panel()
	service_dialog = ServiceDialog.new()
	service_dialog.offset_left = 23.0
	service_dialog.offset_top = 54.0
	service_dialog.offset_right = 408.0
	$Interface.add_child(service_dialog)
	service_dialog.completed.connect(_finish_service_dialog)
	service_dialog.cancelled.connect(_show_panel.bind(null))
	minimap = CountyMap.new()
	minimap.world = self
	$Interface.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -212.0
	minimap.offset_right = -20.0
	minimap.offset_top = 18.0
	minimap.offset_bottom = 210.0
	world_map = CountyMap.new()
	world_map.world = self
	world_map.expanded = true
	$Interface.add_child(world_map)
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$Interface.move_child(property_panel,-1)
	var fps_counter := preload("res://fps_counter.gd").new()
	fps_counter.name = "FPSCounter"
	$Interface.add_child(fps_counter)
	spawner.spawn_function = _make_player
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	host_button.pressed.connect(_host)
	join_button.pressed.connect(_join)
	leave_button.pressed.connect(_leave)
	$Interface/Menu/Fields/Actions/Resume.pressed.connect(_show_menu.bind(false))
	$Interface/Pause/Fields/Resume.pressed.connect(_show_panel.bind(null))
	$Interface/Pause/Fields/Settings.pressed.connect(_show_panel.bind(settings_menu))
	$Interface/Pause/Fields/Coop.pressed.connect(_open_coop_from_pause)
	$Interface/Pause/Fields/Quit.pressed.connect(get_tree().quit)
	$Interface/Settings/Fields/Keybindings.pressed.connect(_show_panel.bind(binding_menu))
	$Interface/Settings/Fields/Back.pressed.connect(_show_panel.bind(pause_menu))
	binding_menu.back_requested.connect(_show_panel.bind(settings_menu))
	binding_menu.bindings_changed.connect(_refresh_hint)
	field_menu.close_requested.connect(_show_panel.bind(null))
	_start_solo("Lokales Spiel")
	_show_menu(false)
	_refresh_hint()


func _process(delta: float) -> void:
	_hud_tick -= delta
	if _hud_tick > 0.0:
		return
	_hud_tick = 0.20
	var player := players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if player == null:
		return
	var building: Node3D = city.nearest_building(player.global_position,12.0)
	var title: String = building.profile.title if building else ""
	var difficulty: String = "Schwierigkeit %.1f / 10" % building.profile.difficulty if building else ""
	if building and crime.remaining(building)>0.0:
		difficulty = crime.timer_text(building)
	player.hud.county_money = market.account(multiplayer.get_unique_id()).money
	player.hud.update_county(clock.label(),title,difficulty,_active_panel == null,crime.can_change_mask(multiplayer.get_unique_id(),player))
	var raiding: bool = crime.viable(building) and building.has_method("_load_upper_room") and building.pursuit_contains(player.global_position)
	if raiding:
		crime.loot_manifest(building)
	player.hud.raid_progress = crime.raid_details(building).progress if raiding else -1.0
	player.hud.queue_redraw()


func _create_property_panel() -> void:
	property_panel = PanelContainer.new()
	property_panel.offset_left = 22
	property_panel.offset_top = 125
	property_panel.offset_right = 470
	property_panel.hide()
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#19262c")
	surface.border_color = Color("#a18c63")
	surface.border_width_left = 3
	surface.set_corner_radius_all(7)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		surface.set_content_margin(side,16.0)
	property_panel.add_theme_stylebox_override("panel",surface)
	$Interface.add_child(property_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 13)
	property_panel.add_child(layout)
	_property_text = Label.new()
	_property_text.custom_minimum_size.x = 385
	_property_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_property_text)
	var close := Button.new()
	close.text = "Schließen"
	close.pressed.connect(_close_property)
	layout.add_child(close)


func _open_property(building: Node3D, from_map: bool) -> void:
	if building == null:
		return
	_property_from_map = from_map
	var info: Dictionary = building.profile
	_property_text.text = "%s\nSchwierigkeit %.1f / 10\n\nBeutepool\n%s" % [info.title,info.difficulty,building.loot_pool()]
	if crime.remaining(building)>0.0:
		_property_text.text += "\n\n"+crime.timer_text(building)
	_show_panel(property_panel)


func _close_property() -> void:
	_show_panel(world_map if _property_from_map else null)


func _input(event: InputEvent) -> void:
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	var local_gear: Node = local_player.get("gear") if local_player else null
	if event.is_action_released("toggle_mask") or _active_panel == null and local_gear and not local_gear.busy() and event.is_action_pressed("toggle_mask"):
		crime.send_mask_input(event.is_action_pressed("toggle_mask"))
		get_viewport().set_input_as_handled()
		return
	if local_gear and local_gear.locked():
		return
	if _active_panel == binding_menu and binding_menu.is_listening():
		if binding_menu.capture(event):
			get_viewport().set_input_as_handled()
		return
	if chat.visible:
		if event.is_action_pressed("pause_menu"):
			_show_panel(null)
		elif not (event is InputEventKey and event.pressed and not event.echo and chat.handle_key(event.keycode)):
			return
		get_viewport().set_input_as_handled()
		return
	if _active_panel == service_dialog:
		if event.is_action_pressed("jump") or event.is_action_released("jump"):
			service_dialog.keyboard_action(event.is_action_pressed("jump"))
			get_viewport().set_input_as_handled()
		elif _cancels_activity(event):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == lock_dialog:
		if not lock_dialog._timed and event.is_action_pressed("jump"):
			lock_dialog.press()
			get_viewport().set_input_as_handled()
		elif _cancels_activity(event):
			security.cancel_lock()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == world_map:
		if event.is_action_pressed("coop_menu"):
			world_map.show_county_view = not world_map.show_county_view
			world_map._interior_scan = 0.0
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("property_info"):
			_open_property(world_map.pointed_property(),true)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("world_map") or event.is_action_pressed("pause_menu"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == property_panel:
		if event.is_action_pressed("property_info") or event.is_action_pressed("pause_menu"):
			_close_property()
			get_viewport().set_input_as_handled()
		return
	if _active_panel == field_menu:
		if local_gear and not field_menu.customizing:
			for slot in Bindings.SLOT_ACTIONS.size():
				if event.is_action_pressed(Bindings.SLOT_ACTIONS[slot]):
					local_gear.select_slot(slot)
					get_viewport().set_input_as_handled()
					return
		if field_menu.trunk or field_menu.dealer:
			if event.is_action_pressed("pause_menu") or event.is_action_pressed("field_inventory") or (field_menu.dealer and event.is_action_pressed("interact")):
				_show_panel(null)
				get_viewport().set_input_as_handled()
			return
		if not field_menu.customizing and not field_menu.wardrobe and event.is_action_pressed("customize_weapon"):
			field_menu.drop_selected()
			get_viewport().set_input_as_handled()
			return
		if not field_menu.customizing and event.is_action_pressed("wardrobe"):
			if field_menu.wardrobe:
				_show_panel(null)
			else:
				field_menu.show_wardrobe(true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("customize_weapon" if field_menu.customizing else "field_inventory"):
			_show_panel(null)
			get_viewport().set_input_as_handled()
		return
	if _active_panel == null and local_gear and not local_gear.busy():
		if event.is_action_pressed("toss_coin") and local_player.car_pose<0.03 and not local_gear.carrying_cargo():
			market.toss_coin(-get_viewport().get_camera_3d().global_basis.z)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("property_info"):
			_open_property(city.nearest_building(local_player.global_position,12.0),false)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("world_map"):
			_show_panel(world_map)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("field_inventory") or event.is_action_pressed("wardrobe"):
			var vehicle = local_player.get("vehicle")
			if event.is_action_pressed("field_inventory") and is_instance_valid(vehicle) and vehicle.glovebox.accessible(local_player):
				open_glovebox(local_gear,vehicle)
			else:
				field_menu.open(local_gear, false, event.is_action_pressed("wardrobe"))
			_show_panel(field_menu)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("customize_weapon"):
			if local_gear.carrying_cargo():
				local_gear.drop_cargo()
			elif local_gear.open_customization():
				field_menu.open(local_gear, true)
				_show_panel(field_menu)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause_menu"):
		if _active_panel == binding_menu:
			_show_panel(settings_menu)
		elif _active_panel == settings_menu:
			_show_panel(pause_menu)
		elif _active_panel == menu and _coop_from_pause:
			_show_panel(pause_menu)
		else:
			_show_panel(null if _active_panel == pause_menu else pause_menu)
		get_viewport().set_input_as_handled()
	elif (_active_panel == null or _active_panel == menu) and event.is_action_pressed("coop_menu"):
		if _active_panel == null:
			_show_menu(true)
		else:
			_show_panel(pause_menu if _coop_from_pause else null)
		get_viewport().set_input_as_handled()
	elif _active_panel == null and Bindings.opens_command_chat(event):
		if local_player:
			_show_panel(chat)
			chat.open_for(local_player)
			get_viewport().set_input_as_handled()


func _show_menu(visible_menu: bool) -> void:
	_coop_from_pause = false
	_show_panel(menu if visible_menu else null)


func _open_coop_from_pause() -> void:
	_coop_from_pause = true
	_show_panel(menu)


func _cancels_activity(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	for action in [&"move_forward",&"move_back",&"move_left",&"move_right",&"fly_boost"]:
		if event.is_action(action):
			return false
	return true


func _show_panel(panel: Control) -> void:
	if _active_panel == field_menu and panel != field_menu:
		field_menu.close()
	if _active_panel == service_dialog and panel != service_dialog:
		service_dialog.close()
	_active_panel = panel
	menu.visible = panel == menu
	pause_menu.visible = panel == pause_menu
	settings_menu.visible = panel == settings_menu
	binding_menu.visible = panel == binding_menu
	field_menu.visible = panel == field_menu
	service_dialog.visible = panel == service_dialog
	lock_dialog.visible = panel == lock_dialog
	world_map.visible = panel == world_map or panel == property_panel and _property_from_map
	world_map.mouse_filter = Control.MOUSE_FILTER_STOP if panel == world_map else Control.MOUSE_FILTER_IGNORE
	property_panel.visible = panel == property_panel
	minimap.visible = panel == null
	if panel != chat:
		chat.hide()
		chat.player = null
	hint.visible = panel == null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if panel == null else Input.MOUSE_MODE_VISIBLE
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player:
		local_player.set("input_enabled", panel == null)


func set_scope_only(active: bool) -> void:
	hint.visible = _active_panel == null and not active
	minimap.visible = _active_panel == null and not active


func open_trunk(gear: Node, vehicle: Node = null) -> void:
	var selected: Node = vehicle if is_instance_valid(vehicle) else field_site.car
	field_menu.open(gear,false,false,selected.trunk)
	_show_panel(field_menu)


func open_glovebox(gear: Node, vehicle: Node = null) -> void:
	var selected: Node = vehicle if is_instance_valid(vehicle) else field_site.car
	field_menu.open(gear, false, false, selected.glovebox)
	_show_panel(field_menu)


func open_market(gear: Node, action: StringName) -> void:
	if action==&"gun_shop":
		field_menu.open(gear,false,false,null,true)
	elif String(action).begins_with("dealer_"):
		var van: Node3D = market.dealer_van(action)
		if not van or not van.at_driver_window(gear.player):
			return
		field_menu.open(gear,false,false,null,false,van)
	else:
		var van: Node3D = market.vans.get(action)
		if not van or not van.trunk.accessible(gear.player):
			return
		field_menu.open(gear,false,false,van.trunk)
	_show_panel(field_menu)


func open_service_dialog(gear: Node, item: StringName) -> void:
	service_dialog.begin(gear, item)
	_show_panel(service_dialog)


func _finish_service_dialog(item: StringName) -> void:
	var gear := service_dialog.gear
	var wheel: int = gear.service_wheel if is_instance_valid(gear) else -1
	var vehicle: Node = gear.service_car if is_instance_valid(gear) else null
	_show_panel(null)
	if is_instance_valid(gear) and is_instance_valid(vehicle):
		var error: String = vehicle.request_service(item, wheel)
		if not error.is_empty():
			gear.notice(error)



func _refresh_hint() -> void:
	hint.text = "%s  Menü     %s  Koop     %s  Perspektive     %s  Inventar     %s  Kleidung     %s  Karte" % [
		Bindings.display_name(&"pause_menu"),
		Bindings.display_name(&"coop_menu"),
		Bindings.display_name(&"toggle_camera"),
		Bindings.display_name(&"field_inventory"),
		Bindings.display_name(&"wardrobe"),
		Bindings.display_name(&"world_map"),
	]
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player and local_player.get("hud"):
		local_player.hud.queue_redraw()


func _make_player(peer_id: int) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	player.set("input_enabled", _active_panel == null)
	player.set("field_site", field_site)
	player.position = Vector3(-1.5 if peer_id == 1 else 1.5, 1, 8)
	if peer_id != 1:
		player.set("jacket_color", Color("#44a6ae"))
	return player


func _clear_players() -> void:
	if _active_panel == field_menu:
		_show_panel(null)
	for player in players.get_children():
		players.remove_child(player)
		player.queue_free()


func _set_session_active(active: bool) -> void:
	host_button.disabled = active
	join_button.disabled = active
	leave_button.disabled = not active
	address.editable = not active


func _start_solo(message: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	security.reset_session()
	clock.sync_clock(CountyClock.START)
	players.add_child(_make_player(1))
	_set_session_active(false)
	status.text = message


func _host() -> void:
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(PORT, 1)
	if result != OK:
		status.text = "Host konnte UDP-Port %s nicht öffnen (%s)." % [PORT, error_string(result)]
		return
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	security.reset_session()
	clock.sync_clock(CountyClock.START)
	multiplayer.multiplayer_peer = peer
	spawner.spawn(1)
	_set_session_active(true)
	status.text = "Host aktiv. Warte auf Mitspieler (UDP %s)." % PORT
	_show_menu(false)


func _join() -> void:
	var target := address.text.strip_edges()
	if target.is_empty():
		status.text = "Gib die IP-Adresse des Hosts ein."
		return
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(target, PORT)
	if result != OK:
		status.text = "Verbindung konnte nicht gestartet werden (%s)." % error_string(result)
		return
	_clear_players()
	field_site.reset_session()
	population.reset_session()
	crime.reset_session()
	market.reset_session()
	security.reset_session()
	multiplayer.multiplayer_peer = peer
	_set_session_active(true)
	status.text = "Verbinde mit %s …" % target


func _leave() -> void:
	multiplayer.multiplayer_peer.close()
	_start_solo("Sitzung verlassen.")
	_show_menu(true)


func _connected() -> void:
	status.text = "Mit Host verbunden."
	_show_menu(false)


func _connection_failed() -> void:
	_start_solo("Verbindung fehlgeschlagen. Prüfe IP und UDP-Port %s." % PORT)
	_show_menu(true)


func _server_disconnected() -> void:
	_start_solo("Verbindung zum Host getrennt.")
	_show_menu(true)


func _peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		spawner.spawn(peer_id)
		city.sync_layouts(peer_id)
		field_site.sync_peer(peer_id)
		crime.sync_peer(peer_id)
		market.sync_peer(peer_id)
		security.sync_test_sites(peer_id)
		population.sync_response(peer_id)
		clock.sync_clock.rpc_id(peer_id,clock.minutes,clock.seconds())
		status.text = "Mitspieler verbunden."


func _peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		for vehicle in get_tree().get_nodes_in_group("county_vehicle"):
			vehicle.release_peer(peer_id)
		field_site.release_pickup_claims(peer_id)
		var player := players.get_node_or_null(str(peer_id))
		if player:
			players.remove_child(player)
			player.queue_free()
		status.text = "Warte auf Mitspieler (UDP %s)." % PORT
