extends PanelContainer

signal confirmed(index: int)
signal cancelled

const COLOR_NAMES := ["Rot","Blau","Grün","Sand","Anthrazit","Silber"]

var _swatches: GridContainer
var _buy: Button
var _selected := -1


func _ready() -> void:
	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Lackfarbe wählen"
	title.add_theme_font_size_override("font_size",22)
	column.add_child(title)
	_swatches = GridContainer.new()
	_swatches.columns = 3
	_swatches.add_theme_constant_override("h_separation",8)
	_swatches.add_theme_constant_override("v_separation",8)
	column.add_child(_swatches)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(actions)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.pressed.connect(func(): cancelled.emit())
	actions.add_child(cancel)
	_buy = Button.new()
	_buy.pressed.connect(func(): confirmed.emit(_selected))
	actions.add_child(_buy)
	hide()


func offer(colors: PackedColorArray, current: Color, price: int) -> void:
	_selected = -1
	for previous in _swatches.get_children():
		_swatches.remove_child(previous)
		previous.queue_free()
	var group := ButtonGroup.new()
	for index in colors.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(102,58)
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.text = COLOR_NAMES[index]
		swatch.alignment = HORIZONTAL_ALIGNMENT_CENTER
		swatch.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		swatch.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var image := Image.create_empty(68,18,false,Image.FORMAT_RGBA8)
		image.fill(colors[index])
		swatch.icon = ImageTexture.create_from_image(image)
		var is_current := colors[index].is_equal_approx(current)
		swatch.disabled = is_current
		if is_current:
			swatch.tooltip_text = "Aktuelle Lackfarbe"
		_swatches.add_child(swatch)
		swatch.pressed.connect(_select.bind(index))
	_buy.text = "Lackieren · $%d" % price
	_buy.disabled = true


func _select(index: int) -> void:
	_selected = index
	_buy.disabled = false

