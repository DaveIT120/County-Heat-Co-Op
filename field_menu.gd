extends PanelContainer

signal close_requested

const Inventory := preload("res://field_inventory.gd")
const Pistol := preload("res://pistol_spec.gd")

var gear: Node
var customizing := false
var _content: VBoxContainer
var _error: Label


func _ready() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#152123f7")
	panel.border_color = Color("#827451")
	panel.border_width_left = 2
	panel.corner_radius_top_right = 7
	panel.corner_radius_bottom_right = 7
	add_theme_stylebox_override("panel", panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 15)
	add_child(margin)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 7)
	margin.add_child(_content)


func open(next_gear: Node, weapon_mode: bool) -> void:
	gear = next_gear
	customizing = weapon_mode
	gear.changed.connect(_populate)
	_populate()


func close() -> void:
	if is_instance_valid(gear) and gear.changed.is_connected(_populate):
		gear.changed.disconnect(_populate)
	if is_instance_valid(gear) and customizing:
		gear.close_customization()
	gear = null
	customizing = false


func _populate() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_label(_content, "Pistol customization" if customizing else "Field inventory", 24)
	if customizing:
		_label(_content, "COUNTY PISTOL   ·   %d / %d" % [gear.loaded, gear.magazine_capacity()], 14)
		_part(&"sight", "Sight / visor", "Tighter shot spread")
		_part(&"magazine", "Magazine type", "18 rounds instead of 12")
		_part(&"barrel", "Barrel", "Reduced view kick")
	else:
		_label(_content, "%d / %d slots used" % [gear.inventory.slots.size(), Inventory.CAPACITY], 14)
		for index in range(Inventory.CAPACITY):
			_inventory_row(index)
	_error = _label(_content, "", 13)
	var back := Button.new()
	back.text = "Done"
	back.pressed.connect(func(): close_requested.emit())
	_content.add_child(back)


func _inventory_row(index: int) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 31
	_content.add_child(row)
	if index >= gear.inventory.slots.size():
		_label(row, "Empty slot", 15)
		return
	var data: Dictionary = gear.inventory.slots[index]
	var item: StringName = data.item
	var label := _label(row, "%s  ×%d" % [Inventory.ITEMS[item].name, data.quantity], 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := Button.new()
	if item == &"pistol":
		button.text = "Stow" if gear.equipped else "Equip"
		button.pressed.connect(gear.set_equipped.bind(not gear.equipped))
	else:
		button.text = "Discard"
		button.pressed.connect(gear.discard.bind(index))
	row.add_child(button)


func _part(id: StringName, title: String, description: String) -> void:
	var row := VBoxContainer.new()
	var item: StringName = Pistol.PARTS[id]
	_content.add_child(row)
	_label(row, title, 17)
	var button := Button.new()
	var installed: bool = gear.attachments[id]
	button.text = ("Remove " if installed else "Install ") + Inventory.ITEMS[item].name
	button.pressed.connect(_change_part.bind(id))
	row.add_child(button)
	_label(row, description, 13)


func _change_part(id: StringName) -> void:
	var message: String = gear.change_part(id)
	_error.text = message


func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
