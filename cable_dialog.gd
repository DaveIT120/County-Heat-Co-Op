extends PanelContainer

signal linked(left: int, right: int)
signal cancelled

const NAMES := ["Rot","Blau","Gelb","Grün"]
const COLORS := [Color("#ff716d"),Color("#70b7ff"),Color("#ffdc6a"),Color("#78dfa3")]
var ends: Array[Button] = []
var selected := -1
var pending := false
var pairs := {}
var board := Control.new()


func _ready() -> void:
	offset_left = 22
	offset_top = 150
	var body := VBoxContainer.new()
	add_child(body)
	var title := Label.new()
	title.text = "Zündung kurzschließen"
	title.add_theme_font_size_override("font_size",22)
	body.add_child(title)
	var help := Label.new()
	help.text = "Kabel von links auf die passende Farbe rechts ziehen."
	body.add_child(help)
	board.custom_minimum_size = Vector2(365,168)
	body.add_child(board)
	board.draw.connect(_draw_links)
	for i in 8:
		var button := Button.new()
		button.position = Vector2(8 if i<4 else 260,5+40*(i%4))
		button.size = Vector2(95,34)
		board.add_child(button)
		if i<4:
			button.set_drag_forwarding(_drag.bind(i),Callable(),Callable())
		else:
			button.set_drag_forwarding(Callable(),_can_drop.bind(i-4),_drop.bind(i-4))
		ends.append(button)
	var back := Button.new()
	back.text = "Abbrechen"
	body.add_child(back)
	back.pressed.connect(func(): cancelled.emit())
	hide()


func begin(order: Array) -> void:
	pairs.clear()
	pending = false
	selected = -1
	for i in 8:
		var color: int = i if i<4 else order[i-4]
		ends[i].text = NAMES[color]
		ends[i].modulate = COLORS[color]
		ends[i].disabled = false
	board.queue_redraw()


func _drag(_at: Vector2,left: int) -> Variant:
	if pending or ends[left].disabled:
		return null
	selected = left
	var preview := Label.new()
	preview.text = "●"
	preview.modulate = COLORS[left]
	ends[left].set_drag_preview(preview)
	board.queue_redraw()
	return self


func _can_drop(_at: Vector2,data: Variant,right: int) -> bool:
	return data==self and selected>=0 and not pending and not ends[right+4].disabled


func _drop(at: Vector2,data: Variant,right: int) -> void:
	if _can_drop(at,data,right):
		pending = true
		linked.emit(selected,right)


func _notification(what: int) -> void:
	if what==NOTIFICATION_DRAG_END:
		selected = -1
		board.queue_redraw()


func _process(_delta: float) -> void:
	if visible and selected>=0:
		board.queue_redraw()


func accept(left: int, right: int) -> void:
	pending = false
	pairs[left] = right
	ends[left].disabled = true
	ends[4+right].disabled = true
	selected = -1
	board.queue_redraw()


func _draw_links() -> void:
	for left: int in pairs:
		board.draw_line(Vector2(102,22+left*40),Vector2(260,22+int(pairs[left])*40),COLORS[left],4,true)
	if selected>=0:
		board.draw_line(Vector2(102,22+selected*40),board.get_local_mouse_position(),COLORS[selected],4,true)
