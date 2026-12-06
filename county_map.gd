extends Control

const MapShader := preload("res://county_map.gdshader")
const Bindings := preload("res://keybindings.gd")
const WORLD_SPAN := 4096.0
const NEAR_SPAN := 240.0
const FIELD := preload("res://field_site.gd")
const Roads := preload("res://county_roads.gd")
const PANEL_COLOR := Color("#121b20fa")
const Ink := Color("#e6ebe2")
const Accent := Color("#f6c371")
const Ally := Color("#85cfec")

# Common shops appear at neighbourhood zoom; robbery targets stay visible county-wide.
const POIS := {
	"police":["Polizei","★",Color("#94b7ff")],
	"jeweler":["Juwelier","J",Color("#8be1ce")],
	"bank":["Bank","B",Color("#ebc97e")],
	"fuel":["Tankstelle","T",Color("#f5a889")],
	"parking":["Parkhaus","P",Color("#afb9ff")],
	"cafe":["Café","C",Color("#dda6ae")],
	"market":["Supermarkt","M",Color("#b7db84")],
	"garage":["Werkstatt","W",Color("#b3bfc4")],
	"hotel":["Luxushotel","H",Color("#efd6b5")]
}
var landmarks := {}
var world: Node3D
var expanded := false
var _surface: TextureRect
var _overlay: Control
var _canvas: ShaderMaterial
var _center := Vector2.ZERO
var _span := WORLD_SPAN
var _panning := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	_surface = TextureRect.new()
	_surface.texture = world.get_node("Landscape").road_texture
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas = ShaderMaterial.new()
	_canvas.shader = MapShader
	_surface.material = _canvas
	add_child(_surface)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	for building in world.get_node("Landscape/City").get_children():
		var kind: String = building.get_meta("kind","")
		if POIS.has(kind):
			if not landmarks.has(kind):
				landmarks[kind] = PackedVector2Array()
			landmarks[kind].append(_xz(building.global_position))
	resized.connect(_layout_square)
	_layout_square()


func _layout_square() -> void:
	var square := _square()
	_surface.position = square.position
	_surface.size = square.size
	queue_redraw()


func _square() -> Rect2:
	var side := maxf(1.0, minf(size.x - (68 if expanded else 12), size.y - (102 if expanded else 12)))
	var center := size * 0.5 + Vector2(0, 7.0 if expanded else 0.0)
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		_panning = false
		return
	var player := _local_player()
	if not expanded and player != null:
		_center = _xz(player.global_position)
		_span = NEAR_SPAN
	_canvas.set_shader_parameter("center_m", _center)
	_canvas.set_shader_parameter("span_m", _span)
	_overlay.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_COLOR)


func _draw_overlay() -> void:
	var chart := _square()
	_overlay.draw_rect(chart, Color("#6a7c7c"), false, 1.0)
	_text(chart.position + Vector2(9, 20), "N", 14, Ink)
	_draw_landmarks(chart)
	var player := _local_player()
	for peer in world.players.get_children():
		if peer != player:
			_marker(chart, _xz(peer.global_position), Ally, "Mitspieler" if expanded else "")
	var car: Node3D = world.field_site.car
	if is_instance_valid(car):
		var car_color := Color("#8ee0ad") if not car.wrecked else Color("#dc916c")
		_marker(chart, _xz(car.global_position), car_color, "")
	_marker(chart, FIELD.RANGE_CENTER, Color("#f3a978"), "Schießstand" if expanded else "")
	if expanded:
		for site in Roads.SITES.values():
			_marker(chart, site.get_center(), Color("#9cb5b6"), "")
		for id in world.crime.robbed_until:
			var abandoned := world.city.get_node_or_null(NodePath(id)) as Node3D
			if abandoned and world.crime.remaining(abandoned)>0.0:
				_marker(chart,_xz(abandoned.global_position),Color("#a3a8a6"),"")
		_text(Vector2(24, 31), "Landkreiskarte", 23, Ink)
		_text(Vector2(24, size.y - 16), "%s Schließen   ·   Mausrad Zoom   ·   Ziehen Verschieben   ·   %s Beutepool" % [Bindings.display_name(&"world_map"),Bindings.display_name(&"property_info")], 13, Ink)
		var building := pointed_property()
		if building:
			var status: String = world.crime.timer_text(building) if world.crime.remaining(building)>0.0 else "%.1f / 10" % building.profile.difficulty
			_text(Vector2(24,55),"%s  ·  %s" % [building.profile.title,status],14,Color("#a3a8a6") if world.crime.remaining(building)>0.0 else Accent)
		if size.x - chart.end.x > 146.0:
			_legend(chart.end.x + 23.0, chart.position.y + 21.0)
	if player != null:
		var forward := Vector3.FORWARD.rotated(Vector3.UP, player.facing_heading())
		_marker(chart, _xz(player.global_position), Accent, "Du" if expanded else "", _xz(forward))
	var bar_m := 500.0 if _span > 1300.0 else 100.0 if expanded else 50.0
	var pixels := chart.size.x * bar_m / _span
	var start := chart.end - Vector2(13.0 + pixels, 12.0)
	_overlay.draw_line(start, start + Vector2(pixels, 0), Ink, 2.0)
	_text(start - Vector2(0, 5), "%d m" % roundi(bar_m), 10, Ink)


func _draw_landmarks(chart: Rect2) -> void:
	var hover := ""
	var cursor := get_local_mouse_position()
	# Draw stations last so the badge remains visible in a cluster.
	var kinds := POIS.keys()
	kinds.reverse()
	for kind in kinds:
		if _span > 850 and kind in ["cafe","market","garage"]:
			continue
		var style: Array = POIS[kind]
		for location: Vector2 in landmarks.get(kind,[]):
			var point := chart.get_center() + (location-_center)*chart.size.x/_span
			if not chart.grow(-10).has_point(point):
				continue
			_overlay.draw_circle(point,8,PANEL_COLOR)
			_overlay.draw_arc(point,7.5,0,TAU,24,style[2],1.2,true)
			_overlay.draw_string(ThemeDB.fallback_font,point+Vector2(-7,4.5),style[1],HORIZONTAL_ALIGNMENT_CENTER,14,12,style[2])
			if expanded and point.distance_to(cursor)<10:
				hover = style[0]
	if not hover.is_empty():
		var pos := cursor.clamp(chart.position+Vector2(4,24),chart.end-Vector2(88,4))
		_overlay.draw_rect(Rect2(pos+Vector2(5,-23),Vector2(82,20)),PANEL_COLOR)
		_text(pos+Vector2(10,-8),hover,12,Ink)


func _marker(chart: Rect2, position_m: Vector2, color: Color, label: String, forward := Vector2.ZERO) -> void:
	var point := chart.get_center() + (position_m - _center) * chart.size.x / _span
	if not chart.grow(-8.0).has_point(point):
		return
	if forward.is_zero_approx():
		_overlay.draw_circle(point, 5, PANEL_COLOR)
		_overlay.draw_circle(point, 3, color)
	else:
		var flank := forward.orthogonal()
		_overlay.draw_colored_polygon(PackedVector2Array([point + forward * 9.0,
			point - forward * 5.0 + flank * 5.0, point - forward * 2.0, point - forward * 5.0 - flank * 5.0]), color)
	if not label.is_empty() and point.x < chart.end.x - 75.0 and point.y > chart.position.y + 24.0:
		_text(point + Vector2(8, -8), label, 12, color)


func _text(at: Vector2, caption: String, font_size: int, color: Color) -> void:
	_overlay.draw_string(ThemeDB.fallback_font, at + Vector2.ONE, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PANEL_COLOR)
	_overlay.draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _legend(left: float, top: float) -> void:
	var labels := ["Du", "Mitspieler", "Sedan", "Schießstand"]
	var colors := [Accent, Ally, Color("#8ee0ad"), Color("#f3a978")]
	for style: Array in POIS.values():
		labels.append("%s   %s" % [style[1],style[0]])
		colors.append(style[2])
	for index in labels.size():
		var at := Vector2(left, top + index * 22)
		_overlay.draw_circle(at - Vector2(0, 4), 3.5, colors[index])
		_text(at + Vector2(11, 0), labels[index], 13, Ink)


func _gui_input(event: InputEvent) -> void:
	if not expanded:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_panning = event.pressed and _square().has_point(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _square().has_point(event.position):
			var old_span := _span
			_span = clampf(_span * (0.73 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.37), 160.0, WORLD_SPAN)
			var relative: Vector2 = (event.position - _square().get_center()) / _square().size
			_center += relative * (old_span - _span)
			_limit_center()
		accept_event()
	elif event is InputEventMouseMotion and _panning:
		_center -= event.relative * _span / _square().size.x
		_limit_center()
		accept_event()


func _limit_center() -> void:
	var edge := Vector2.ONE * ((WORLD_SPAN - _span) * 0.5)
	_center = _center.clamp(-edge, edge)


func pointed_property() -> Node3D:
	var cursor := get_local_mouse_position()
	var chart := _square()
	if not chart.has_point(cursor):
		return null
	var point := _center + (cursor-chart.get_center()) * _span / chart.size.x
	return world.city.nearest_building(Vector3(point.x,0,point.y),clampf(_span/chart.size.x*6.0,5.0,34.0))


func _local_player() -> Node3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id()))


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
