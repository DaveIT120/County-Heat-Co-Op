extends PanelContainer
## Spielstände ansehen, laden, umbenennen und löschen, im Hauptmenü und in der Pause. Fragt auch nach dem Namen beim ersten Speichern.

const Checkpoint := preload("res://county_checkpoint.gd")
var _world: Node
var _rows := VBoxContainer.new()
var _title := Label.new()
var _naming := ConfirmationDialog.new()
var _name := LineEdit.new()
var _done := Callable()
var _sure := ""


## Knöpfe, die sich vom dunklen Kasten abheben. Auch für das Koop-Menü.
static func look() -> Theme:
	var skin := Theme.new()
	for entry in [["normal","#2b3c41"],["hover","#3d545a"],["pressed","#a35a1c"],["disabled","#1c272a"],["focus","#00000000"]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(entry[1])
		box.set_corner_radius_all(5)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 5
		box.content_margin_bottom = 5
		if entry[0]=="focus":
			box.border_color = Color("#ff9a3c")
			box.set_border_width_all(2)
			box.draw_center = false
		for kind in ["Button","OptionButton"]:
			skin.set_stylebox(entry[0],kind,box)
	var field := StyleBoxFlat.new()
	field.bg_color = Color("#0b1113")
	field.border_color = Color("#51686f")
	field.set_border_width_all(1)
	field.set_corner_radius_all(5)
	field.set_content_margin_all(7)
	skin.set_stylebox("normal","LineEdit",field)
	return skin


func setup(world: Node) -> void:
	_world = world
	name = "SaveList"
	hide()
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	set_offsets_preset(Control.PRESET_CENTER)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#10181bf4")
	plate.border_color = Color("#ff9a3c")
	plate.border_width_top = 5
	plate.set_corner_radius_all(12)
	plate.set_content_margin_all(16)
	add_theme_stylebox_override("panel",plate)
	theme = look()
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	add_child(stack)
	_title.text = "Spielstände"
	_title.add_theme_font_size_override("font_size",26)
	_title.add_theme_color_override("font_color",Color("#ffe3b0"))
	stack.add_child(_title)
	var hint := Label.new()
	hint.text = "Alle 15 Minuten wird von selbst gespeichert: eine Kopie zu deinem letzten Speicherpunkt, die sich selbst überschreibt."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size",13)
	stack.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720,380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation",6)
	scroll.add_child(_rows)
	var back := Button.new()
	back.text = "Zurück"
	back.custom_minimum_size.y = 38
	back.pressed.connect(func(): world._settings_back())
	stack.add_child(back)
	get_parent().add_child(_naming)
	_naming.get_ok_button().text = "Speichern"
	_naming.get_cancel_button().text = "Abbrechen"
	_naming.confirmed.connect(_named)
	_name.max_length = 40
	_name.custom_minimum_size.x = 340
	_name.select_all_on_focus = true
	_naming.add_child(_name)
	_naming.register_text_enter(_name)


func open() -> void:
	_sure = ""
	refresh()
	_world._show_panel(self)


func ask_name(title: String, preset: String, done: Callable, button := "Speichern") -> void:
	_done = done
	_naming.title = title
	_naming.get_ok_button().text = button
	_name.text = preset
	_naming.popup_centered(Vector2i(380,110))
	_name.grab_focus()
	_name.select_all()


func _named() -> void:
	var text := _name.text.strip_edges()
	if text.is_empty():
		text = "Mein Spielstand"
	var call := _done
	_done = Callable()
	if call.is_valid():
		call.call(text.left(40))


func _button(row: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 34
	button.pressed.connect(action)
	row.add_child(button)
	return button


func refresh() -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	var guest := not multiplayer.is_server()
	var alone := multiplayer.get_peers().is_empty()
	var files := Checkpoint.files(_world.profiles.active_id)
	if _world.in_game and not guest:
		var now := HBoxContainer.new()
		_rows.add_child(now)
		var label := Label.new()
		label.text = "Du spielst gerade: "+_world.run_name
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.add_theme_color_override("font_color",Color("#ffc27a"))
		now.add_child(label)
		_button(now,"Umbenennen",func():
			ask_name("Spielstand umbenennen",_world.run_name,func(title: String):
				_world.rename_run(title)
				_after(),"Umbenennen"))
	if files.is_empty():
		var none := Label.new()
		none.text = "Noch keine Spielstände."
		_rows.add_child(none)
	for file in files:
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var label := Label.new()
		label.text = _world.save_label(file)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		if Checkpoint.head(file).get("auto",false):
			label.modulate = Color(1,1,1,0.7)
		row.add_child(label)
		var load_button := _button(row,"Laden",func(): _world._load_run_file(file))
		load_button.disabled = guest or not alone
		load_button.tooltip_text = "Mit Mitspielern über die Lobby laden" if load_button.disabled else ""
		_button(row,"Umbenennen",func():
			ask_name("Spielstand umbenennen",str(Checkpoint.head(file).get("run_name","")),func(title: String):
				if file==_world.save_base:
					_world.rename_run(title)
				else:
					Checkpoint.rename(file,title)
				_after(),"Umbenennen"))
		var drop := _button(row,"Wirklich?" if _sure==file else "Löschen",func():
			# Erst der zweite Druck löscht.
			if _sure==file:
				_sure = ""
				Checkpoint.remove(file)
			else:
				_sure = file
			_after())
		drop.custom_minimum_size.x = 92
		if _sure==file:
			drop.modulate = Color("#ff7a66")


func _after() -> void:
	refresh.call_deferred()
	_world.home.refresh()
