extends PanelContainer

signal linked(left: int, right: int)
signal cancelled

const NAMES := ["Rot","Blau","Gelb","Grün"]
const COLORS := [Color("#ff716d"),Color("#70b7ff"),Color("#ffdc6a"),Color("#78dfa3")]
var ends: Array[Button] = []
var socket_colors := [0,1,2,3]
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
	board.custom_minimum_size = Vector2(365,196)
	body.add_child(board)
	board.draw.connect(_draw_links)
	for i in 8:
		var button := Button.new()
		button.position = Vector2(8 if i<4 else 258,19+42*(i%4))
		button.size = Vector2(99,36)
		button.flat = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		button.mouse_entered.connect(board.queue_redraw)
		button.mouse_exited.connect(board.queue_redraw)
		button.focus_entered.connect(board.queue_redraw)
		button.focus_exited.connect(board.queue_redraw)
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
	socket_colors = order.duplicate()
	pairs.clear()
	pending = false
	selected = -1
	for i in 8:
		var color: int = i if i<4 else order[i-4]
		ends[i].tooltip_text = NAMES[color]
		ends[i].disabled = false
	board.queue_redraw()


func _drag(_at: Vector2,left: int) -> Variant:
	if pending or ends[left].disabled:
		return null
	selected = left
	var preview := Control.new()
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
	var plate := Rect2(Vector2.ZERO,board.size)
	board.draw_rect(plate,Color("#151d22"))
	board.draw_rect(plate.grow(-1),Color("#59656a"),false,2)
	for x in [9.0,plate.end.x-9]:
		for y in [9.0,plate.end.y-9]:
			board.draw_circle(Vector2(x,y),3.7,Color("#667075"))
			board.draw_line(Vector2(x-2,y+1),Vector2(x+2,y-1),Color("#232a2c"),1.5,true)
	for i in 4:
		var y := 37.0+i*42
		var left := Vector2(94,y)
		var right := Vector2(271,y)
		board.draw_rect(Rect2(10,y-16,43,32),Color("#29343b"))
		board.draw_rect(Rect2(303,y-16,52,32),Color("#29343b"))
		_wire(Vector2(17,y+5),left,COLORS[i],4)
		_wire(right,Vector2(348,y-4),COLORS[socket_colors[i]],-4)
		_terminal(left,i,true)
		_terminal(right,i,false)
	for left: int in pairs:
		_wire(Vector2(94,37+left*42),Vector2(271,37+int(pairs[left])*42),COLORS[left],11)
	if selected>=0:
		_wire(Vector2(94,37+selected*42),board.get_local_mouse_position(),COLORS[selected],16)


func _wire(start: Vector2, end: Vector2, color: Color, sag: float) -> void:
	var points := PackedVector2Array()
	var span := (end.x-start.x)*0.46
	for step in 19:
		points.append(start.bezier_interpolate(start+Vector2(span,sag),end+Vector2(-span,sag),end,step/18.0))
	board.draw_polyline(points,Color("#0c1114"),9,true)
	board.draw_polyline(points,color.darkened(0.38),6,true)
	board.draw_polyline(points,color,3,true)


func _terminal(at: Vector2, row: int, source: bool) -> void:
	var button := ends[row if source else row+4]
	var color_id: int = row if source else socket_colors[row]
	var side := -1.0 if source else 1.0
	var grip := at+Vector2(side*9,0)
	board.draw_circle(at,10,Color("#171a1b"))
	board.draw_circle(at,7,Color("#d4ad75"))
	board.draw_circle(at,4,Color("#aa7542") if source else Color("#30302a"))
	board.draw_rect(Rect2(grip.x-7,grip.y-6,14,12),COLORS[color_id].darkened(0.27))
	# Stripe count also identifies each pair without relying on hue.
	for stripe in color_id+1:
		var x := at.x+side*(20+stripe*4)
		board.draw_line(Vector2(x,at.y-3),Vector2(x,at.y+4),Color("#dce3db"),2,true)
	if button.disabled:
		board.draw_circle(at+Vector2(side*40,-10),3,Color("#80dca0"))
	elif button.is_hovered() or button.has_focus():
		board.draw_arc(at,12,0,TAU,24,Color("#f0e2b9"),1.5,true)
