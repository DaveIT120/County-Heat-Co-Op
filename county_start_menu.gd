extends PanelContainer

var saves := OptionButton.new()
var resume := Button.new()
var message := Label.new()
const Profiles := preload("res://county_profiles.gd")
var _world: Node
var _selector := MenuButton.new()
var _editor := ConfirmationDialog.new()
var _display_name := LineEdit.new()
var _choices := {}


func build(world: Node) -> void:
	_world = world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color("#192626")
	add_theme_stylebox_override("panel",backdrop)
	var center := CenterContainer.new()
	add_child(center)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 320
	stack.add_theme_constant_override("separation",10)
	center.add_child(stack)
	var title := Label.new()
	title.text = "COUNTY HEAT"
	title.add_theme_font_size_override("font_size",46)
	stack.add_child(title)
	stack.add_child(saves)
	stack.add_child(resume)
	resume.text = "Fortsetzen"
	resume.pressed.connect(world.continue_checkpoint)
	_button(stack,"Neuer Spielstand",world.new_checkpoint)
	_button(stack,"Multiplayer",world.open_lobby)
	_button(stack,"Optionen",world._show_panel.bind(world.settings_menu))
	_button(stack,"Spiel beenden",get_tree().quit)
	stack.add_child(message)
	add_child(_selector)
	_selector.set_as_top_level(true)
	_selector.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_selector.offset_left = -212.0
	_selector.offset_right = -24.0
	_selector.offset_top = 18.0
	_selector.get_popup().id_pressed.connect(_select_profile)
	add_child(_editor)
	_editor.title = "Charakter erstellen"
	_editor.get_ok_button().text = "Profil speichern"
	_editor.confirmed.connect(_save_profile)
	var fields := VBoxContainer.new()
	_editor.add_child(fields)
	_display_name.max_length = 28
	_display_name.placeholder_text = "Profilname"
	fields.add_child(_display_name)
	var labels := {"skin":"Hautton","hair":"Haarfarbe","eyes":"Augenfarbe","shirt":"Oberteil","pants":"Hose",
		"shoes":"Schuhe","face":"Gesicht","cut":"Frisur","build":"Körperbau","style":"Schnitt"}
	var grid := GridContainer.new()
	grid.columns = 2
	fields.add_child(grid)
	for key in Profiles.CHOICES:
		var label := Label.new()
		label.text = labels[key]
		grid.add_child(label)
		var choice := OptionButton.new()
		for value in Profiles.CHOICES[key]:
			choice.add_item(value)
		grid.add_child(choice)
		_choices[key] = choice
	refresh()
	if world.profiles.current().is_empty():
		edit_profile.call_deferred()


func edit_profile() -> void:
	_display_name.clear()
	_editor.popup_centered(Vector2i(380,470))


func _select_profile(index: int) -> void:
	if index==0:
		edit_profile()
	else:
		var id: String = _selector.get_popup().get_item_metadata(index)
		var result: Error = _world.profiles.activate(id)
		if result!=OK:
			message.text = "Profil konnte nicht gewechselt werden."
		refresh()


func _save_profile() -> void:
	if _display_name.text.strip_edges().is_empty():
		message.text = "Gib einen Profilnamen ein."
		_editor.popup_centered.call_deferred(Vector2i(380,470))
		return
	var values := {}
	for key in _choices:
		values[key] = _choices[key].selected
	var result: Error = _world.profiles.create(_display_name.text,values)
	message.text = "" if result==OK else "Profil konnte nicht gespeichert werden."
	refresh()


func refresh() -> void:
	var profiles = _world.profiles
	_selector.text = str(profiles.current().get("name","Profil wählen"))+"  ▾"
	var menu := _selector.get_popup()
	menu.clear()
	menu.add_item("Neues Profil",0)
	for id in profiles.entries:
		var entry: Dictionary = profiles.entries[id]
		var index := menu.item_count
		menu.add_item(entry.name,index)
		menu.set_item_metadata(index,id)
	saves.clear()
	for file in preload("res://county_checkpoint.gd").files(profiles.active_id):
		saves.add_item(file.get_slice("_",0).replace("T","  "))
		saves.set_item_metadata(saves.item_count-1,file)
	resume.disabled = saves.item_count==0
	saves.visible = not resume.disabled


func selected_file() -> String:
	return "" if saves.selected<0 else saves.get_item_metadata(saves.selected)


func _button(stack: Control, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	stack.add_child(button)
	button.pressed.connect(action)
