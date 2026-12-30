extends HBoxContainer
## Baulager: alles, was man bestellt und aufgesammelt hat, ohne Platzgrenze. Links die Liste („Stuhl  5×“),
## rechts das Möbel groß und drehbar. „Aufbauen“ startet den Baumodus (county_furniture.gd).

const Pictures := preload("res://item_pictures.gd")
const Props := preload("res://prop_mesh.gd")

static var picked := ""
var furniture: Node3D
var key := ""
## Steht der Spieler im Haus? Nur dort wird gebaut.
var inside := false
var started: Callable
## Leer, wenn sich das Haus nicht umbauen lässt.
var remodel: Callable
var _stand: Node3D
var _camera: Camera3D
var _turn := Vector2(0.6,0.35)
var _far := 3.0
var _drag := false


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",18)
	var stock: Dictionary = furniture.stock_of(key) if not key.is_empty() else {}
	if not stock.has(picked):
		picked = str(stock.keys()[0]) if not stock.is_empty() else ""
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	left.add_theme_constant_override("separation",3)
	add_child(left)
	if inside and furniture.world.plots.sites.has(key):
		var plot := Button.new()
		plot.text = "Grundstück bebauen: Wände, Etagen, Keller …"
		plot.focus_mode = FOCUS_NONE
		plot.custom_minimum_size.y = 44
		plot.pressed.connect(func():
			furniture.world._show_panel(null)
			furniture.world.plots.editor.enter(key))
		left.add_child(plot)
	if remodel.is_valid():
		var plan := Button.new()
		plan.text = "Grundriss umbauen"
		plan.focus_mode = FOCUS_NONE
		plan.custom_minimum_size.y = 36
		plan.pressed.connect(remodel)
		left.add_child(plan)
	var mode := Button.new()
	mode.text = "Baumodus starten" if inside else "Baumodus nur in deinem Haus"
	mode.tooltip_text = "Stehende Möbel versetzen, drehen und einlagern"
	mode.disabled = not inside
	mode.focus_mode = FOCUS_NONE
	mode.custom_minimum_size.y = 40
	mode.pressed.connect(func(): started.call("*"))
	left.add_child(mode)
	var groups := {}
	for item: String in stock:
		var section: String = furniture.STOCK[item][3]
		if not groups.has(section):
			groups[section] = []
		groups[section].append(item)
	for section: String in groups:
		_text(left,section.to_upper(),12,Color("#7fae8c"))
		for item: String in groups[section]:
			var row := Button.new()
			row.focus_mode = FOCUS_NONE
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.text = "%s   %d×" % [furniture.STOCK[item][0],stock[item]]
			row.toggle_mode = true
			row.button_pressed = item==picked
			row.pressed.connect(_pick.bind(item))
			row.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.double_click:
					picked = item
					_start())
			left.add_child(row)
	if stock.is_empty():
		var none := _text(left,"Hier ist noch nichts.\n\nBestell Möbel in der Handy-App „Möbel“. Die Pakete landen vor deiner Tür. Heb sie auf, dann liegen sie hier." if not key.is_empty() else "Du hast noch kein eigenes Haus. Häuser gibt es in der Handy-App „Estates“.",14,Color("#a9b6b9"))
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size.x = 290
		return
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(right)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(380,215)
	frame.mouse_default_cursor_shape = CURSOR_DRAG
	frame.gui_input.connect(_rotate)
	right.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(view)
	Pictures.light(view)
	_stand = Node3D.new()
	view.add_child(_stand)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	view.add_child(_camera)
	var row: Array = furniture.STOCK[picked]
	var dims: Vector3 = row[2]
	furniture._build(_stand,picked,Props.material("#81604b"),Props.material("#726271"))
	_stand.position.y = -dims.y*0.5
	_far = maxf(dims.length()*0.5/sin(deg_to_rad(15.0)),0.9)*1.02
	_aim()
	_text(right,str(row[0]),21,Color("#e4d6b0"))
	_text(right,"%d Stück  ·  %d × %d cm, %d cm hoch  ·  Neupreis $%d" % [stock[picked],roundi(dims.x*100),roundi(dims.z*100),roundi(dims.y*100),row[1]],13,Color("#cfd9dc"))
	var start := Button.new()
	start.text = "Aufbauen" if inside else "Aufbauen geht nur in deinem Haus"
	start.disabled = not inside
	start.focus_mode = FOCUS_NONE
	start.custom_minimum_size.y = 40
	start.pressed.connect(_start)
	right.add_child(start)


func _text(parent: Node, text: String, size_of: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _pick(item: String) -> void:
	picked = item
	started.call("")


func _start() -> void:
	if inside:
		started.call(picked)


func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_turn.x -= event.relative.x*0.012
		_turn.y = clampf(_turn.y+event.relative.y*0.010,-0.3,1.4)
		_aim()


func _aim() -> void:
	var look := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(look,look.z*_far)


func _process(delta: float) -> void:
	if is_instance_valid(_camera) and not _drag:
		_turn.x += delta*0.45
		_aim()
