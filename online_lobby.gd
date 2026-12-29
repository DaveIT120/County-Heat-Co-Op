extends VBoxContainer
## Oberer Teil des Koop-Menüs: Umschalter „Online-Koop / Lokaler Koop“ und alles rund um den Raumcode (online_rooms.gd).

var mode := "online"
var world: Node
var _tabs := {}
var _box := VBoxContainer.new()
var _enter := HBoxContainer.new()
var _code := LineEdit.new()
var _create := Button.new()
var _join := Button.new()
var _own := HBoxContainer.new()
var _own_code := Label.new()
var _listed := CheckButton.new()
var _search := Button.new()
var _list := VBoxContainer.new()
var _title: Label
var _note := Label.new()


func setup(owner: Node, fields: VBoxContainer) -> void:
	world = owner
	name = "OnlineLobby"
	fields.add_child(self)
	fields.move_child(self,1)
	_title = fields.get_node("Title")
	add_theme_constant_override("separation",8)
	var panel: PanelContainer = world.menu
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#10181bf4")
	plate.border_color = Color("#ff9a3c")
	plate.border_width_top = 5
	plate.set_corner_radius_all(12)
	plate.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel",plate)
	panel.theme = preload("res://county_save_list.gd").look()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	fields.custom_minimum_size.x = 480
	_title.add_theme_font_size_override("font_size",26)
	_title.add_theme_color_override("font_color",Color("#ffe3b0"))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_font_size_override("font_size",13)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	for key in ["online","lokal"]:
		var tab := Button.new()
		tab.text = "Online-Koop" if key=="online" else "Lokaler Koop"
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 36
		tab.pressed.connect(show_mode.bind(key))
		tabs.add_child(tab)
		_tabs[key] = tab
	add_child(_note)
	add_child(_box)
	_box.add_theme_constant_override("separation",8)
	_create.text = "Raum erstellen"
	_create.custom_minimum_size.y = 40
	_create.pressed.connect(func(): world.online.create())
	_box.add_child(_create)
	_box.add_child(_enter)
	_code.placeholder_text = "Raumcode, z. B. K7QM-P2XD"
	_code.max_length = 12
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.text_submitted.connect(func(_text): world.online.join(_code.text))
	_enter.add_child(_code)
	_join.text = "Beitreten"
	_join.pressed.connect(func(): world.online.join(_code.text))
	_enter.add_child(_join)
	_box.add_child(_own)
	_own_code.add_theme_font_size_override("font_size",30)
	_own_code.add_theme_color_override("font_color",Color("#ffc27a"))
	_own_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_own.add_child(_own_code)
	var copy := Button.new()
	copy.text = "Code kopieren"
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(world.online.pretty())
		copy.text = "Kopiert")
	_own.add_child(copy)
	_listed.text = "Öffentlich: in der Raumliste zeigen"
	_listed.tooltip_text = "Dann kann jeder beitreten, auch Fremde. Ohne Haken nur, wer den Code hat."
	_listed.toggled.connect(func(on): world.online.set_listed(on))
	_box.add_child(_listed)
	_search.text = "Öffentliche Räume suchen"
	_search.pressed.connect(func():
		world.online.browse(true)
		refresh())
	_box.add_child(_search)
	_box.add_child(_list)
	world.online.changed.connect(refresh)


func show_mode(on := "") -> void:
	if on!="":
		mode = on
	# Läuft schon eine Sitzung, gilt deren Art.
	if world.online.state!=world.online.IDLE:
		mode = "online"
	elif world.multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		mode = "lokal"
	refresh()


func refresh() -> void:
	if not world or not _title:
		return
	var rooms: Node = world.online
	var here := mode=="online"
	var idle: bool = rooms.state==rooms.IDLE
	var session: bool = world.multiplayer.multiplayer_peer is ENetMultiplayerPeer
	_title.text = "Online-Koop" if here else "Lokaler Koop"
	for key in _tabs:
		_tabs[key].set_pressed_no_signal(key==mode)
		_tabs[key].disabled = key!=mode and (session or not idle)
	_box.visible = here
	_create.visible = idle and not session
	_enter.visible = _create.visible
	_own.visible = rooms.state==rooms.HOSTING and session
	_own_code.text = rooms.pretty()
	_listed.visible = _create.visible or _own.visible
	_listed.set_pressed_no_signal(rooms.listed)
	_search.visible = _create.visible and not rooms._browsing
	_list.visible = _create.visible and rooms._browsing
	_note.visible = not session and idle
	_note.text = ("Einer erstellt einen Raum und schickt den Code, die anderen treten damit bei. Kein Hamachi nötig." if here else "Für Rechner im selben Netz oder über Hamachi: Der Host gibt seine IP-Adresse weiter.")
	if world.in_game:
		_note.text += " Dein laufendes Spiel wird dafür geöffnet, wie es ist."
	# Den Spielstand sucht man nur vor dem Start aus.
	world.lobby_save.visible = not world.in_game and (not session or multiplayer.is_server())
	world.groups.open_button.visible = world.in_game and session
	world.local_ips.visible = not here
	world.address.visible = not here
	world.host_button.visible = not here
	world.join_button.visible = not here
	world.leave_button.visible = session or not idle
	world.leave_button.disabled = not world.leave_button.visible
	world.leave_button.text = "Raum schließen" if rooms.state==rooms.HOSTING else "Abbrechen" if not session else "Verlassen"
	_center.call_deferred()
	if _list.visible:
		_fill()


## Auf die nötige Größe zusammenziehen und mittig bleiben.
func _center() -> void:
	world.menu.offset_left = 0
	world.menu.offset_top = 0
	world.menu.offset_right = 0
	world.menu.offset_bottom = 0


func _fill() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var mine: String = preload("res://game_version.gd").number()
	var shown := 0
	for room in world.online.rooms.values():
		shown += 1
		if shown>8:
			break
		var row := Button.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text = "%s   ·   %d / %d   ·   %s" % [room.name,room.players,room.most,room.version]
		row.disabled = room.version!=mine or room.players>=room.most
		row.tooltip_text = "Andere Version" if room.version!=mine else "Voll" if row.disabled else ""
		row.pressed.connect(func(): world.online.join(room.code))
		_list.add_child(row)
	if shown==0:
		var none := Label.new()
		none.text = "Keine öffentlichen Räume offen. Die Liste aktualisiert sich von selbst."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(none)
