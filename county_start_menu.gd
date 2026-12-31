extends PanelContainer

var saves := OptionButton.new()
var resume: Button
var _manage := Button.new()
var message := Label.new()
const Big := preload("res://menu_button.gd")
const Profiles := preload("res://county_profiles.gd")
var _world: Node
var _selector := MenuButton.new()
var _editor := preload("res://look_editor.gd").new()
var _editing := false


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
	add_child(preload("res://addon_card.gd").new())
	add_child(_selector)
	_selector.set_as_top_level(true)
	_selector.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_selector.offset_left = -212.0
	_selector.offset_right = -24.0
	_selector.offset_top = 18.0
	_selector.get_popup().id_pressed.connect(_select_profile)
	# Über allem, auch über dem Startmenü.
	var top := CanvasLayer.new()
	top.layer = 60
	get_parent().add_child(top)
	top.add_child(_editor)
	_editor.saved.connect(_save_profile)
	refresh()
	if world.profiles.current().is_empty():
		edit_profile.call_deferred()


func edit_profile(existing := false) -> void:
	_editing = existing and not _world.profiles.current().is_empty()
	var profile: Dictionary = _world.profiles.current() if _editing else {}
	_editor.open("Charakter anpassen" if _editing else "Charakter erstellen",str(profile.get("name","")),profile)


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


func _save_profile(entry: Dictionary) -> void:
	var result: Error = _world.profiles.revise(entry.name,entry.look) if _editing else _world.profiles.create(entry.name,entry.look)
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
