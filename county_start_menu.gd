extends PanelContainer

var saves := OptionButton.new()
var resume: Button
var _manage := Button.new()
var message := Label.new()
const Big := preload("res://menu_button.gd")
const Profiles := preload("res://county_profiles.gd")
var _world: Node
var _selector := MenuButton.new()
var _editor := ConfirmationDialog.new()
var _display_name := LineEdit.new()
var _choices := {}
var _editing := false
var _preview := SubViewport.new()
var _model: Node3D
var _preview_line := Label.new()


func build(world: Node) -> void:
	_world = world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color("#192626")
	add_theme_stylebox_override("panel",backdrop)
	var picture := preload("res://menu_backdrop.gd").new()
	add_child(picture)
	var center := CenterContainer.new()
	add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	center.add_child(stack)
	var title := Label.new()
	title.text = "COUNTY HEAT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",58)
	title.add_theme_color_override("font_color",Color("#ffe3b0"))
	title.add_theme_color_override("font_outline_color",Color("#3a1020"))
	title.add_theme_constant_override("outline_size",14)
	stack.add_child(title)
	resume = Big.make(&"play","Fortsetzen","Letzter Spielstand, oder unten einen anderen wählen",world.continue_checkpoint)
	stack.add_child(resume)
	saves.custom_minimum_size.y = 34
	saves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves.clip_text = true
	var shelf := HBoxContainer.new()
	stack.add_child(shelf)
	shelf.add_child(saves)
	_manage.text = "Verwalten"
	_manage.pressed.connect(func(): world.save_list.open())
	shelf.add_child(_manage)
	stack.add_child(Big.make(&"new","Neues Spiel","Mit leeren Taschen von vorn anfangen",world.new_checkpoint))
	stack.add_child(Big.make(&"crew","Online-Koop","Raum erstellen oder mit Raumcode beitreten",world.open_lobby.bind("online")))
	stack.add_child(Big.make(&"crew","Lokaler Koop","Über IP-Adresse: gleiches Netz oder Hamachi",world.open_lobby.bind("lokal")))
	stack.add_child(Big.make(&"person","Charakter","Aussehen und Namen ändern",func(): edit_profile(true)))
	stack.add_child(Big.make(&"gear","Einstellungen","Grafik, Ton und Tasten",world._show_panel.bind(world.settings_menu)))
	stack.add_child(Big.make(&"exit","Spiel beenden","",get_tree().quit,true))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(message)
	var version := Label.new()
	version.text = "Version "+preload("res://game_version.gd").number()
	version.add_theme_font_size_override("font_size",14)
	version.add_theme_color_override("font_color",Color(1,0.95,0.85,0.75))
	add_child(version)
	version.set_as_top_level(true)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 16.0
	version.offset_top = -32.0
	version.offset_bottom = -12.0
	add_child(_selector)
	_selector.set_as_top_level(true)
	_selector.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_selector.offset_left = -212.0
	_selector.offset_right = -24.0
	_selector.offset_top = 18.0
	_selector.get_popup().id_pressed.connect(_select_profile)
	get_parent().add_child(_editor)
	_editor.title = "Charakter erstellen"
	_editor.get_ok_button().text = "Profil speichern"
	_editor.confirmed.connect(_save_profile)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",18)
	_editor.add_child(columns)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(220,330)
	frame.stretch = true
	columns.add_child(frame)
	frame.add_child(_preview)
	_preview.own_world_3d = true
	_preview.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var camera := Camera3D.new()
	camera.position = Vector3(1.7,1.10,-3.3)
	camera.fov = 34.0
	_preview.add_child(camera)
	camera.look_at(Vector3(0,0.08,0))
	camera.make_current()
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-28,148,0)
	_preview.add_child(lamp)
	var fields := VBoxContainer.new()
	columns.add_child(fields)
	fields.add_child(_preview_line)
	_display_name.max_length = 28
	_display_name.placeholder_text = "Profilname"
	fields.add_child(_display_name)
	var labels := {"skin":"Hautton","hair":"Haarfarbe","eyes":"Augenfarbe","face":"Gesicht","cut":"Frisur","build":"Körperbau","boxers":"Boxershorts"}
	var grid := GridContainer.new()
	grid.columns = 2
	fields.add_child(grid)
	for key in Profiles.EDITABLE+["boxers"]:
		var label := Label.new()
		label.text = labels[key]
		grid.add_child(label)
		var choice := OptionButton.new()
		for value in Profiles.BOXERS if key=="boxers" else Profiles.CHOICES[key]:
			choice.add_item(value[0] if key=="boxers" else value)
		grid.add_child(choice)
		_choices[key] = choice
		choice.item_selected.connect(func(_index): _update_preview())
	refresh()
	if world.profiles.current().is_empty():
		edit_profile.call_deferred()


func edit_profile(existing := false) -> void:
	_editing = existing and not _world.profiles.current().is_empty()
	var profile: Dictionary = _world.profiles.current() if _editing else {}
	_display_name.text = str(profile.get("name",""))
	_editor.title = "Charakter anpassen" if _editing else "Charakter erstellen"
	_preview_line.text = ""
	for key in _choices:
		_choices[key].select(int(profile.get(key,0)))
	_update_preview()
	_editor.popup_centered(Vector2i(620,450))


func _appearance_values() -> Dictionary:
	var values := {}
	for key in _choices:
		values[key] = _choices[key].selected
	return values


func _update_preview() -> void:
	if is_instance_valid(_model):
		_preview.remove_child(_model)
		_model.queue_free()
	var choices := _appearance_values()
	_model = preload("res://crew_model.gd").new()
	_preview.add_child(_model)
	_model.build(Profiles.color(choices,"skin"),false,"",choices)
	_model.set_outfit({})


func _select_profile(index: int) -> void:
	if index==0:
		edit_profile()
	elif index==1 and not _world.profiles.current().is_empty():
		edit_profile(true)
	else:
		var id: String = _selector.get_popup().get_item_metadata(index)
		var result: Error = _world.profiles.activate(id)
		if result!=OK:
			message.text = "Profil konnte nicht gewechselt werden."
		refresh()


func _save_profile() -> void:
	if _display_name.text.strip_edges().is_empty():
		_preview_line.text = "Gib einen Profilnamen ein."
		_editor.popup_centered.call_deferred(Vector2i(620,450))
		return
	var values := _appearance_values()
	var result: Error = _world.profiles.revise(_display_name.text,values) if _editing else _world.profiles.create(_display_name.text,values)
	if result==OK and (_editing or _world.in_game):
		_world.apply_current_appearance()
	message.text = "" if result==OK else "Profil konnte nicht gespeichert werden."
	refresh()


func refresh() -> void:
	var profiles = _world.profiles
	_selector.text = str(profiles.current().get("name","Profil wählen"))+"  ▾"
	var menu := _selector.get_popup()
	menu.clear()
	menu.add_item("Neues Profil",0)
	if not profiles.current().is_empty():
		menu.add_item("Aktiven Charakter anpassen",1)
	for id in profiles.entries:
		var entry: Dictionary = profiles.entries[id]
		var index := menu.item_count
		menu.add_item(entry.name,index)
		menu.set_item_metadata(index,id)
	saves.clear()
	for file in preload("res://county_checkpoint.gd").files(profiles.active_id):
		saves.add_item(_world.save_label(file) if _world.has_method("save_label") else file.get_slice("_",0).replace("T","  "))
		saves.set_item_metadata(saves.item_count-1,file)
	resume.disabled = saves.item_count==0
	saves.visible = not resume.disabled
	_manage.visible = saves.visible


func selected_file() -> String:
	return "" if saves.selected<0 else saves.get_item_metadata(saves.selected)
