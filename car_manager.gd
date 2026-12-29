extends PanelContainer
## Eigene Autos verwalten: ansehen, rufen, auf der Karte markieren, umbenennen, instand setzen, verkaufen.
## Was ein Wagen gerade macht, weiß nur der Host; er schickt beim Öffnen eine Liste (county_garage_fleet.gd).

const Sedan := preload("res://citizen_car.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Parts := preload("res://vehicle_parts.gd")
const Trunk := preload("res://car_trunk.gd")
const Mods := preload("res://car_mods.gd")
const Pictures := preload("res://item_pictures.gd")

var world: Node3D
var cars: Array = []
var selected := ""
var _list: VBoxContainer
var _view: SubViewport
var _stand: Node3D
var _camera: Camera3D
var _name: LineEdit
var _facts: Label
var _actions: HFlowContainer
var _note: Label
var _shown := ""
var _turn := Vector2(PI*1.17,0.26)
var _drag := false
var _asking := false


func setup(host: Node3D) -> void:
	world = host
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#121b1ef7")
	style.border_color = Color("#ff9a3c")
	style.border_width_top = 5
	style.set_corner_radius_all(8)
	style.set_content_margin_all(18)
	add_theme_stylebox_override("panel",style)
	set_anchors_and_offsets_preset(PRESET_CENTER)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := _label(head,"Meine Garage",26,Color("#ffd39a"))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(head,"Schließen",func(): world._show_panel(null))
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",16)
	column.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 250
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",6)
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",8)
	row.add_child(right)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(420,190)
	frame.mouse_default_cursor_shape = CURSOR_DRAG
	frame.gui_input.connect(_rotate)
	right.add_child(frame)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(_view)
	Pictures.light(_view)
	_stand = Node3D.new()
	_view.add_child(_stand)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_view.add_child(_camera)
	_name = LineEdit.new()
	_name.max_length = 24
	_name.tooltip_text = "Anklicken und tippen: dem Wagen einen eigenen Namen geben"
	_name.text_submitted.connect(func(text: String):
		_name.release_focus()
		_do("name",text))
	right.add_child(_name)
	_facts = _label(right,"",14,Color("#cfd9dc"))
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override("h_separation",8)
	right.add_child(_actions)
	_note = _label(column,"",13,Color("#ffcf70"))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hide()


func _label(parent: Node, text: String, size_of: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func open() -> void:
	var screen := get_viewport_rect().size
	size = Vector2(minf(860,screen.x-40),minf(560,screen.y-50))
	position = (screen-size)*0.5
	_asking = false
	_note.text = ""
	world._show_panel(self)
	refresh()


func refresh() -> void:
	world.population.fleet.ask_garage()


func receive(list: Array, note := "") -> void:
	cars = list
	if not note.is_empty():
		_note.text = note
	if not cars.any(func(entry): return entry.id==selected):
		selected = str(cars[0].id) if not cars.is_empty() else ""
	_fill()


func current() -> Dictionary:
	for entry in cars:
		if entry.id==selected:
			return entry
	return {}


func _fill() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for entry in cars:
		var button := _button(_list,"%s\n%s" % [entry.name,_where(entry)],func():
			selected = str(entry.id)
			_asking = false
			_note.text = ""
			_fill())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 50
		button.clip_text = true
		button.disabled = entry.id==selected
	if cars.is_empty():
		var none := _label(_list,"Du besitzt noch kein Auto.\n\nKauf eins im Autohaus. Oder bring einen geklauten Wagen in die Mod-Garage „Lack & Chrom“ und kauf ihn dort für 10 % Aufschlag. Dann gehört er dir, und niemand sucht ihn mehr.",14,Color("#a9b6b9"))
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var car := current()
	_name.visible = not car.is_empty()
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if car.is_empty():
		_facts.text = ""
		_model({})
		return
	_name.text = str(car.name)
	var state: Dictionary = car.state
	var lines := PackedStringArray(["%s  ·  Wert $%d  ·  %s" % [preload("res://aircraft_kits.gd").KINDS.get(car.style,{}).get("name",Sedan.MODEL_NAMES.get(car.style,"Limousine")),car.price,_where(car)]])
	if not state.is_empty():
		var tires: Vector4 = state.tires
		lines.append("Karosserie %d %%  ·  Motor %d %%  ·  Zündung %d %%  ·  Leitung %d %%  ·  Reifen %d %%  ·  Tank %d %%" % [ceili(state.condition.x),ceili(state.condition.y),ceili(state.condition.z),ceili(state.condition.w),ceili((tires.x+tires.y+tires.z+tires.w)/4.0),ceili(state.fuel)])
		var fitted := PackedStringArray()
		for id in state.parts.values():
			if Parts.level_of(id)>1:
				fitted.append(Parts.item(id).name)
		for id in state.get("mods",{}).values():
			fitted.append(Catalog.item(id).name)
		var room: Vector2i = state.get("room",Vector2i.ONE)
		var boot := Trunk.room_of(car.style,room.x,false)
		var glove := Trunk.room_of(car.style,room.y,true)
		lines.append("Kofferraum Stufe %d: %d Felder  ·  Handschuhfach Stufe %d: %d Felder" % [room.x,boot.x*boot.y,room.y,glove.x*glove.y])
		lines.append("Verbaut: "+(", ".join(fitted) if not fitted.is_empty() else "alles Serie"))
	_facts.text = "\n".join(lines)
	_model(car)
	if car.wrecked:
		_button(_actions,"Wieder aufbauen · $%d" % car.rebuild,_do.bind("rebuild"))
	else:
		_button(_actions,"Herbringen lassen",_do.bind("call")).disabled = car.busy
		_button(_actions,"Auf der Karte markieren",_mark)
	_button(_actions,"Wirklich verkaufen? · $%d" % car.sell if _asking else "Verkaufen · $%d" % car.sell,_sell).disabled = car.busy


func _where(entry: Dictionary) -> String:
	if entry.wrecked:
		return "Schrott"
	if entry.busy:
		return "Unterwegs"
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	return "Steht %d m entfernt" % roundi(player.global_position.distance_to(entry.at)) if player else "Geparkt"


func _sell() -> void:
	if not _asking:
		_asking = true
		_fill()
	else:
		_asking = false
		_do("sell")


func _mark() -> void:
	var at: Vector3 = current().at
	world.waypoints.place(Vector2(at.x,at.z))
	_note.text = "Markiert. Der Weg steht auf der Karte."


func _do(action: String, text := "") -> void:
	if selected.is_empty():
		return
	if action=="call":
		world._show_panel(null)
	world.population.fleet.manage(selected,action,text)


## Echter Wagen in einer eigenen kleinen Welt, ohne Physik und ohne dass die Stadt ihn bemerkt.
func _model(entry: Dictionary) -> void:
	var key := str([entry.get("id"),entry.get("state")])
	if key==_shown:
		return
	_shown = key
	for child in _stand.get_children():
		_stand.remove_child(child)
		child.queue_free()
	if entry.is_empty():
		return
	if preload("res://aircraft_kits.gd").KINDS.has(entry.style):
		var craft := Node3D.new()
		_stand.add_child(craft)
		preload("res://aircraft_kits.gd").show_model(craft,entry.style)
		craft.scale = Vector3.ONE*0.62
		_aim()
		return
	var car := Sedan.new()
	car.civilian_style = entry.style
	car.process_mode = Node.PROCESS_MODE_DISABLED
	_stand.add_child(car)
	car.collision_layer = 0
	car.collision_mask = 0
	for group in car.get_groups():
		car.remove_from_group(group)
	car.build(int(entry.seed))
	if not entry.state.is_empty():
		car.set_body_paint(entry.state.paint)
		car.set_paint_job(entry.state.paint_job)
		car.set_mods(entry.state.get("mods",{}))
	car._condition_display.hide()
	_aim()


func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_turn.x -= event.relative.x*0.010
		_turn.y = clampf(_turn.y+event.relative.y*0.008,-0.1,1.3)
		_aim()


func _aim() -> void:
	var look := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(look,Vector3(0,0.85,0.1)+look.z*8.4)


func _process(delta: float) -> void:
	if visible and not _drag and _stand.get_child_count()>0:
		_turn.x += delta*0.25
		_aim()
