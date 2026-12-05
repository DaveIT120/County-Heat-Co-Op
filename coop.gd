extends Node3D

const PORT := 7000
const PLAYER := preload("res://player.tscn")

@onready var players: Node3D = $Players
@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var menu: Control = $Interface/Menu
@onready var chat := $Interface/CheatChat
@onready var address: LineEdit = $Interface/Menu/Fields/Address
@onready var status: Label = $Interface/Menu/Fields/Status
@onready var host_button: Button = $Interface/Menu/Fields/Actions/Host
@onready var join_button: Button = $Interface/Menu/Fields/Actions/Join
@onready var leave_button: Button = $Interface/Menu/Fields/Actions/Leave


func _ready() -> void:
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
	_start_solo("Lokales Spiel")
	_show_menu(false)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if chat.visible:
		if event.keycode == KEY_ESCAPE:
			_show_menu(false)
		elif not chat.handle_key(event.keycode):
			return
		get_viewport().set_input_as_handled()
	elif not menu.visible and (event.physical_keycode == KEY_T or event.unicode == 47):
		var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
		if local_player:
			local_player.set("input_enabled", false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			chat.open_for(local_player)
			get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_TAB:
		_show_menu(not menu.visible)
		get_viewport().set_input_as_handled()


func _show_menu(visible_menu: bool) -> void:
	chat.hide()
	chat.player = null
	menu.visible = visible_menu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible_menu else Input.MOUSE_MODE_CAPTURED
	var local_player := players.get_node_or_null(str(multiplayer.get_unique_id()))
	if local_player:
		local_player.set("input_enabled", not visible_menu)


func _make_player(peer_id: int) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	player.set("input_enabled", not menu.visible)
	player.position = Vector3(-1.5 if peer_id == 1 else 1.5, 1, 8)
	if peer_id != 1:
		player.set("jacket_color", Color("#44a6ae"))
	return player


func _clear_players() -> void:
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
		status.text = "Mitspieler verbunden."


func _peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		var player := players.get_node_or_null(str(peer_id))
		if player:
			players.remove_child(player)
			player.queue_free()
		status.text = "Warte auf Mitspieler (UDP %s)." % PORT
