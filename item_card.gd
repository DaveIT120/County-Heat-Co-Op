extends PanelContainer
## Kachel für Enzyklopädie und Waffenladen: Bild (oder schwarzer Umriss), Name und zwei Zeilen darunter.

signal pressed

const Pictures := preload("res://item_pictures.gd")
const Catalog := preload("res://weapon_catalog.gd")
const WIDTH := 146.0

var item: StringName
var hidden_shape := false
var edge := Color.WHITE
var _picture: TextureRect
var _style: StyleBoxFlat


## fill: Farbe des Feldes unter dem Bild (Stand in der Enzyklopädie), durchsichtig = keins.
func build(id: StringName, title: String, note: String, border: Color, shadow := false, extra := "", fill := Color.TRANSPARENT) -> void:
	item = id
	hidden_shape = shadow
	edge = border
	custom_minimum_size = Vector2(WIDTH,148)
	mouse_filter = MOUSE_FILTER_PASS
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_style = StyleBoxFlat.new()
	_style.bg_color = Color("#1b272bee")
	_style.border_color = edge
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(5)
	_style.set_content_margin_all(7)
	add_theme_stylebox_override("panel",_style)
	mouse_entered.connect(func(): _style.bg_color = Color("#2a3a3fee"))
	mouse_exited.connect(func(): _style.bg_color = Color("#1b272bee"))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",2)
	add_child(column)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(WIDTH-14,64)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	if shadow:
		# Nur der Umriss: alles schwarz, mit hellem Schein dahinter, damit er sich abhebt.
		_picture.modulate = Color(0,0,0,1)
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color("#46565c")
		glow.set_corner_radius_all(4)
		var plate := Panel.new()
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel",glow)
		plate.custom_minimum_size = Vector2(WIDTH-14,64)
		column.add_child(plate)
		plate.add_child(_picture)
		_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	else:
		column.add_child(_picture)
	var ink := Color("#f0efe6")
	var quiet := edge if not shadow else Color("#a9b6b9")
	if fill.a>0.0:
		var field := PanelContainer.new()
		field.name = "Stand"
		field.mouse_filter = MOUSE_FILTER_IGNORE
		var paint := StyleBoxFlat.new()
		paint.bg_color = fill
		paint.set_corner_radius_all(4)
		paint.set_content_margin_all(4)
		field.add_theme_stylebox_override("panel",paint)
		column.add_child(field)
		column = VBoxContainer.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation",0)
		field.add_child(column)
		ink = Color("#111a1c") if fill.get_luminance()>0.45 else Color("#f0efe6")
		quiet = ink
	_line(column,title,13,ink,1 if fill.a>0.0 else 2)
	_line(column,note,11,quiet,2 if fill.a>0.0 else 1)
	if not extra.is_empty():
		_line(column,extra,12,Color("#ffd75e"),1)


func _line(parent: Node, text: String, size_of: int, tint: Color, rows: int) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = rows
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(WIDTH-22,ceilf(size_of*1.4+4.0)*rows)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	parent.add_child(label)


func _ready() -> void:
	var pictures: Node = Pictures.instance(get_tree())
	pictures.ready_for.connect(_arrived)
	_picture.texture = pictures.picture(item)


func _arrived(id: StringName) -> void:
	if id==item:
		_picture.texture = Pictures.instance(get_tree()).picture(item)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		pressed.emit()
		accept_event()


## Statt des Umrisses nur ein Fragezeichen.
func riddle() -> void:
	_picture.modulate = Color.TRANSPARENT
	var mark := Label.new()
	mark.text = "?"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.add_theme_font_size_override("font_size",44)
	mark.add_theme_color_override("font_color",Color("#1b272b"))
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.get_parent().add_child(mark)
	mark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Nicht einmal der Umriss.
## Abzeichen in der Ecke; ohne die Figur dahinter groß in der Mitte
func badge(picture: Texture2D, small: bool) -> void:
	if not small:
		_picture.texture = picture
		_picture.modulate = Color.WHITE
		hidden_shape = false
		item = &""
		return
	var mark := TextureRect.new()
	mark.texture = picture
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.size = Vector2(38,38)
	mark.position = Vector2(-2,0)
	_picture.add_child(mark)


func hide_picture() -> void:
	_picture.self_modulate.a = 0.0
