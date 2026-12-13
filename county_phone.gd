extends Control

const Bindings := preload("res://keybindings.gd")
const CountyMap := preload("res://county_map.gd")

var world: Node3D
var _panel := PanelContainer.new()
var _stack := VBoxContainer.new()
var _app := VBoxContainer.new()
var _map: CountyMap
var _summary := Label.new()
var _departure := Label.new()
var _departure_refresh := 0.0
var _app_button := Button.new()
var _home_button := Button.new()
var _route := {}
var _destination := Vector2.INF
var _owned_marker := Vector2.INF


func _ready() -> void:
	add_child(_panel)
	var border := StyleBoxFlat.new()
	border.bg_color = Color("#192931")
	border.border_color = Color("#719495")
	border.set_border_width_all(3)
	border.set_corner_radius_all(23)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		border.set_content_margin(edge,13)
	_panel.add_theme_stylebox_override("panel",border)
	_panel.add_child(_stack)
	_stack.add_theme_constant_override("separation",7)
	var nav := HBoxContainer.new()
	_stack.add_child(nav)
	_app_button.text = "Öffentlicher Verkehr"
	_app_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_app_button.pressed.connect(_show_app)
	nav.add_child(_app_button)
	_home_button.text = "Apps"
	_home_button.hide()
	_home_button.pressed.connect(_show_home)
	nav.add_child(_home_button)
	var close := Button.new()
	close.text = "Wegstecken [%s]" % Bindings.display_name(&"phone")
	close.pressed.connect(world._show_panel.bind(null))
	nav.add_child(close)
	_stack.add_child(_app)
	_app.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_app.hide()
	_map = CountyMap.new()
	_map.world = world
	_map.configure_transit()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(0,262)
	_map.destination_picked.connect(_choose_destination)
	_map.destination_cleared.connect(_clear_destination)
	_app.add_child(_map)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_color_override("font_color",Color("#bde0dc"))
	_app.add_child(_summary)
	_app.add_child(_departure)
	resized.connect(_layout)
	_show_home()
	hide()


func _layout() -> void:
	var width := minf(880.0,size.x-34.0) if _app.visible else 325.0
	var height := minf(710.0,size.y-28.0) if _app.visible else 60.0
	_panel.size = Vector2(width,height)
	_panel.position = (size-_panel.size)*0.50


func _show_home() -> void:
	_home_button.hide()
	_app.hide()
	_app_button.disabled = false
	_layout()


func _show_app() -> void:
	_home_button.show()
	_app.show()
	_app_button.disabled = true
	_map.center_on_player()
	if _destination.is_finite():
		_choose_destination(_destination)
	else:
		_departure.text = ""
		_summary.text = "Haltestelle anklicken oder Ziel direkt auf der Karte setzen."
	_layout()


func _choose_destination(at: Vector2) -> void:
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	_destination = at
	var stop: Dictionary = world.transit.nearest_stop(at,21.0)
	var name_value: String = stop.get("name","")
	var from := Vector2(player.global_position.x,player.global_position.z)
	_route = world.transit.connection(from,at,name_value)
	if _route.is_empty():
		if _owned_marker.is_finite() and world.waypoints.marker.distance_squared_to(_owned_marker)<1.0:
			world.waypoints.clear()
		_owned_marker = Vector2.INF
		_map.show_itinerary({})
		_departure.text = ""
		_summary.text = "Von hier gibt es keine passende Verbindung zum Marker."
		return
	var guide: Dictionary = world.transit.itinerary_paths(_route,from,at)
	_map.show_itinerary(guide)
	var extra := " · Umstieg am Hauptbahnhof auf "+str(_route.transfer) if _route.has("transfer") else ""
	var walking := roundi(float(guide.walking))
	var added := walking-roundi(float(_route.walk)+float(_route.last_walk))
	var minutes := maxi(1,ceili((float(_route.seconds)+float(maxi(0,added))/1.35)/60.0))
	_summary.text = "%s · Einstieg %s%s
ca. %d min · %d m gesamt · %d m zu Fuß · etwa %d s Wartezeit" % [
		_route.code,_route.board_name,extra,minutes,_route.meters+maxi(0,added),walking,_route.wait]
	_refresh_departure()
	_owned_marker = _route.board_at
	world.waypoints.place(_owned_marker)


func _clear_destination() -> void:
	if _owned_marker.is_finite() and world.waypoints.marker.distance_squared_to(_owned_marker)<1.0:
		world.waypoints.clear()
	_owned_marker = Vector2.INF
	_destination = Vector2.INF
	_route.clear()
	_departure.text = ""
	_map.show_itinerary({})
	_summary.text = "Haltestelle anklicken oder Ziel direkt auf der Karte setzen."


func _process(delta: float) -> void:
	if not visible or not _app.visible or _route.is_empty():
		return
	_departure_refresh -= delta
	if _departure_refresh<=0.0:
		_departure_refresh = 0.8
		_refresh_departure()


func _refresh_departure() -> void:
	var schedule: String = world.transit.departure_info(world.transit.lines[_route.line],_route.board)
	if _route.has("next"):
		var transfer: Dictionary = _route.next
		var text: String = world.transit.departure_info(world.transit.lines[transfer.line],transfer.board)
		if not text.is_empty():
			schedule = (schedule+"
" if not schedule.is_empty() else "")+str(transfer.code)+" · "+text
	_departure.text = schedule
