extends PanelContainer

var saves := OptionButton.new()
var resume := Button.new()
var message := Label.new()


func build(world: Node) -> void:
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
	refresh()


func refresh() -> void:
	saves.clear()
	for file in preload("res://county_checkpoint.gd").files():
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
