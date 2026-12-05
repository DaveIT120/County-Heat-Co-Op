extends PanelContainer

signal close_requested

const Inventory := preload("res://field_inventory.gd")
const Catalog := preload("res://weapon_catalog.gd")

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
	_label(_content, "Weapon customization" if customizing else "Field inventory", 24)
	if customizing:
		var spec := Catalog.weapon(gear.weapon_id)
		_label(_content, "%s   ·   %d / %d" % [spec.name, gear.loaded, gear.magazine_capacity()], 14)
		_label(_content, Catalog.AMMO[spec.ammo][0], 13)
		for slot in Catalog.SLOT_NAMES:
			_part(slot)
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
	var label := _label(row, "%s  ×%d" % [Catalog.item(item).name, data.quantity], 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := Button.new()
	if Catalog.WEAPONS.has(item):
		if gear.equipped and gear.weapon_id == item:
			button.text = "Stow"
			button.pressed.connect(gear.set_equipped.bind(false))
		else:
			button.text = "Equip"
			button.pressed.connect(gear.equip_weapon.bind(item))
		var put_back := Button.new()
		put_back.text = "Return"
		put_back.pressed.connect(gear.discard.bind(index))
		row.add_child(put_back)
	else:
		button.text = "Discard"
		button.pressed.connect(gear.discard.bind(index))
	row.add_child(button)


func _part(id: StringName) -> void:
	var row := VBoxContainer.new()
	_content.add_child(row)
	_label(row, Catalog.SLOT_NAMES[id], 17)
	var installed: StringName = gear.attachments[id]
	var options := Catalog.choices(gear.weapon_id, id)
	if options.is_empty():
		_label(row, "Fixed", 13)
		return
	if installed != &"":
		var remove := Button.new()
		remove.text = "Remove " + Catalog.item(installed).name
		remove.pressed.connect(_change_part.bind(id, &""))
		row.add_child(remove)
	for choice in options:
		if choice == installed:
			continue
		var button := Button.new()
		var available: bool = gear.inventory.count(choice) > 0
		button.text = ("Install " if available else "Missing: ") + Catalog.item(choice).name
		button.disabled = not available
		button.pressed.connect(_change_part.bind(id, choice))
		row.add_child(button)


func _change_part(id: StringName, part: StringName) -> void:
	var message: String = gear.change_part(id, part)
	_error.text = message


func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
