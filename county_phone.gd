extends Control

const Bindings := preload("res://keybindings.gd")
const MapShader := preload("res://county_map.gdshader")
const INK := Color("#20333c")
const LIGHT := Color("#f5f6ef")
const WIDTH := 395.0
const SPAN := 760.0

var world: Node3D
var _panel := PanelContainer.new()
var _map := TextureRect.new()
var _overlay := Control.new()
var _status := Label.new()
var _stops := ItemList.new()
var _tabs := OptionButton.new()
var _active := 0
var _tick := 0.0


func _ready() -> void:
	add_child(_panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#192931")
	style.border_color = Color("#547279")
	style.set_border_width_all(2)
	style.set_corner_radius_all(26)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		style.set_content_margin(edge,16)
	_panel.add_theme_stylebox_override("panel",style)
	_panel.custom_minimum_size = Vector2(WIDTH,0)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	_panel.add_child(stack)
	var heading := Label.new()
	heading.text = "Liniennetz"
	heading.add_theme_font_size_override("font_size",24)
	stack.add_child(heading)
	_status.add_theme_color_override("font_color",Color("#abd7da"))
	stack.add_child(_status)
	_map.custom_minimum_size = Vector2(0,218)
	_map.texture = world.get_node("Landscape").road_texture
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var material := ShaderMaterial.new()
	material.shader = MapShader
	material.set_shader_parameter("relief",world.get_node("Landscape").map_relief)
	material.set_shader_parameter("center_m",Vector2(70,50))
	material.set_shader_parameter("span_m",SPAN)
	_map.material = material
	stack.add_child(_map)
	_map.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_map)
	stack.add_child(_tabs)
	for line in world.transit.lines:
		_tabs.add_item("%s   %s" % [line.code,line.title])
	_tabs.item_selected.connect(_change_line)
	_stops.custom_minimum_size.y = 165
	_stops.mouse_filter = Control.MOUSE_FILTER_STOP
	stack.add_child(_stops)
	var close := Button.new()
	close.text = "Handy schließen  [%s]" % Bindings.display_name(&"phone")
	close.pressed.connect(world._show_panel.bind(null))
	stack.add_child(close)
	resized.connect(_layout)
	_layout()
	hide()


func _layout() -> void:
	_panel.position = Vector2((size.x - WIDTH) * 0.5, maxf(8, (size.y - 545.0) * 0.5))


func _change_line(index: int) -> void:
	_active = index
	_tick = 0.0


func _process(delta: float) -> void:
	if not visible or world.transit.lines.is_empty():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var line: Dictionary = world.transit.lines[_active]
	_status.text = "%s  ·  %d $ pro Fahrt  ·  %s" % ["Straßenbahn" if line.tram else "Bus",world.transit.FARE,world.transit.stop_name(line)]
	var scroll := _stops.get_v_scroll_bar().value
	_stops.clear()
	for i in line.stops.size():
		var stop: Dictionary = line.stops[i]
		var eta: int = world.transit.eta(line,i)
		_stops.add_item("%s   ·   %s" % [stop.name,"Jetzt" if eta == 0 else "~ %d s" % eta])
	_stops.get_v_scroll_bar().value = scroll
	_overlay.queue_redraw()


func _project(point: Vector2) -> Vector2:
	return _overlay.size * (Vector2.ONE * 0.5 + (point - Vector2(70,50)) / SPAN)


func _draw_map() -> void:
	if world.transit.lines.is_empty() or minf(_overlay.size.x,_overlay.size.y) < 15.0:
		return
	for line in world.transit.lines:
		var color: Color = line.car.map_color
		var thick := 3.5 if line.code == world.transit.lines[_active].code else 2.0
		var points := PackedVector2Array()
		for point in line.route:
			points.append(_project(point.at))
		points.append(points[0])
		_overlay.draw_polyline(points,color,thick,true)
		for stop in line.stops:
			var at := _project(stop.at)
			_overlay.draw_circle(at,4.0,INK,true,-1,true)
			_overlay.draw_circle(at,2.7,LIGHT,true,-1,true)
		var pin := _project(line.display)
		_overlay.draw_circle(pin,8.0,INK,true,-1,true)
		_overlay.draw_circle(pin,6.2,color,true,-1,true)
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		var at := _project(Vector2(player.global_position.x,player.global_position.z))
		if Rect2(Vector2.ZERO,_overlay.size).grow(-7).has_point(at):
			_overlay.draw_circle(at,5.0,Color("#2967d0"),true,-1,true)
			_overlay.draw_arc(at,6.0,0,TAU,24,LIGHT,1.5,true)
