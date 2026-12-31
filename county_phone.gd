extends Control

const Bindings := preload("res://keybindings.gd")
const CountyMap := preload("res://county_map.gd")
const Browser := preload("res://county_phone_web.gd")
const INK := Color("#eef7f3")
const MUTED := Color("#a5c1bb")
const MINT := Color("#a0eed0")
const SCREEN := Color("#132a2e")

var world: Node3D
var _panel := PanelContainer.new()
var _stack := VBoxContainer.new()
var _page_area := MarginContainer.new()
var _home := VBoxContainer.new()
var _app := VBoxContainer.new()
var _contacts := VBoxContainer.new()
var _map: CountyMap
var _summary := Label.new()
var _departure := Label.new()
var _clock := Label.new()
var _availability := Label.new()
var _call_status := Label.new()
var _taxi_status := Label.new()
var _call_button: Button
var _home_button: Button
var _back_button: Button
var _store := VBoxContainer.new()
var _web := Browser.new()
var _delivery_map: CountyMap
var _purchase := Button.new()
## Einkaufswagen: {Möbel: Anzahl}
var _cart := {}
var _department := "Möbel"
var _departments := HBoxContainer.new()
var _section := ""
var _shelf := VBoxContainer.new()
var _sections := HFlowContainer.new()
var _clear_cart := Button.new()
var _tracking := Label.new()
var _track_refresh := 0.0
var _store_key := ""
## Besondere Figuren mit Zuneigung und Aufträgen: phone_people.gd
var _people := preload("res://phone_people.gd").new()
var _services := VBoxContainer.new()
var _route := {}
var _destination := Vector2.INF
var _owned_marker := Vector2.INF
var _page := &"home"
var _refresh := 0.0


func _ready() -> void:
	add_child(_panel)
	var border := _surface(Color("#0c171c"),27,13)
	border.border_color = Color("#628681")
	border.set_border_width_all(3)
	border.shadow_color = Color(0.0,0.0,0.0,0.55)
	border.shadow_size = 12
	_panel.add_theme_stylebox_override("panel",border)
	_panel.add_child(_stack)
	_stack.add_theme_constant_override("separation",10)

	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation",8)
	_stack.add_child(status)
	_label_style(_clock,INK,16)
	status.add_child(_clock)
	var spacing := Control.new()
	spacing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(spacing)
	var close := _button("×",world._show_panel.bind(null),32)
	close.tooltip_text = "Wegstecken [%s]" % Bindings.display_name(&"phone")
	close.custom_minimum_size.x = 34
	status.add_child(close)

	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel",_surface(SCREEN,18,14))
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.add_child(screen)
	screen.add_child(_page_area)
	_page_area.add_child(_home)
	_page_area.add_child(_app)
	_page_area.add_child(_contacts)
	_page_area.add_child(_store)
	_page_area.add_child(_web)
	_build_home()
	_build_maps()
	_build_contacts()
	_build_store()

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation",8)
	_stack.add_child(nav)
	_back_button = _button("‹  Zurück",go_back,40)
	_home_button = _button("⌂  Home",_show_home,40)
	for button in [_back_button,_home_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav.add_child(button)

	resized.connect(_layout)
	visibility_changed.connect(_refresh_status)
	_show_home()
	hide()


func _build_home() -> void:
	_home.add_theme_constant_override("separation",20)
	var title := Label.new()
	title.text = "Apps"
	_label_style(title,INK,29)
	_home.add_child(title)
	var apps := HBoxContainer.new()
	apps.add_theme_constant_override("separation",11)
	_home.add_child(apps)
	_app_tile(apps,"Karten",Color("#327d71"),&"maps",_show_app)
	_app_tile(apps,"Kontakte",Color("#675085"),&"contacts",_show_contacts)
	_app_tile(apps,"Shop",Color("#8a6a3c"),&"store",_show_store)
	var more := HBoxContainer.new()
	_home.add_child(more)
	_app_tile(more,"Garage",Color("#b4562c"),&"car",func(): world.car_manager.open())
	_app_tile(more,"Web",Color("#4b6f9b"),&"web",_show_web)
	_app_tile(more,"Estates",Color("#986234"),&"store",_show_estates)
	_app_tile(more,"Leute",Color("#8a3f5c"),&"contacts",func(): world.open_people())
	_app_tile(more,"Licht",Color("#b98a2e"),&"light",_toggle_light)


func _build_maps() -> void:
	_app.add_theme_constant_override("separation",9)
	var title := Label.new()
	title.text = "Karten"
	_label_style(title,INK,24)
	_app.add_child(title)
	_map = CountyMap.new()
	_map.world = world
	_map.configure_transit()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(0,200)
	_map.destination_picked.connect(_choose_destination)
	_map.destination_cleared.connect(_clear_destination)
	_app.add_child(_map)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_style(_summary,MUTED,14)
	_app.add_child(_summary)
	_label_style(_departure,MINT,14)
	_app.add_child(_departure)


func _build_store() -> void:
	_store.add_theme_constant_override("separation",9)
	var title := Label.new()
	title.text = "Shop & Lieferung"
	_label_style(title,INK,24)
	_store.add_child(title)
	_tracking.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_style(_tracking,MUTED,14)
	_store.add_child(_tracking)
	_store.add_child(_departments)
	_departments.add_theme_constant_override("separation",6)
	_store.add_child(_sections)
	_sections.add_theme_constant_override("h_separation",6)
	_sections.add_theme_constant_override("v_separation",6)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.7
	_store.add_child(scroll)
	_shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shelf.add_theme_constant_override("separation",5)
	scroll.add_child(_shelf)
	var checkout := HBoxContainer.new()
	checkout.add_theme_constant_override("separation",8)
	_store.add_child(checkout)
	_purchase = _button("",_order_cart,40)
	_purchase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checkout.add_child(_purchase)
	_clear_cart = _button("Leeren",func():
		_cart.clear()
		_fill_shelf(),40)
	checkout.add_child(_clear_cart)
	_delivery_map = CountyMap.new()
	_delivery_map.world = world
	_delivery_map.configure_delivery()
	_delivery_map.custom_minimum_size = Vector2(0,120)
	_delivery_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_store.add_child(_delivery_map)
	_fill_shelf()


const LOADOUTS := "Loadouts"
const AIRCRAFT := "Luftfahrt"


func _fill_shelf() -> void:
	var stock: Dictionary = world.furniture.catalog().get(_department,{})
	var sections: Array[String] = []
	for item in stock:
		if stock[item][3] not in sections:
			sections.append(stock[item][3])
	if _section not in sections and not sections.is_empty():
		_section = sections[0]
	for box in [_departments,_sections,_shelf]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for part: String in world.furniture.catalog().keys()+[LOADOUTS,AIRCRAFT]:
		var filled := 0
		for item in _cart:
			if world.furniture.catalog().get(part,{}).has(item):
				filled += _cart[item]
		var choose := _button(part+(" (%d)" % filled if filled>0 else ""),func():
			_department = part
			_fill_shelf(),36)
		choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choose.disabled = part==_department
		_departments.add_child(choose)
	if _department==LOADOUTS:
		_fill_loadouts()
		return
	if _department==AIRCRAFT:
		_fill_aircraft()
		return
	for section in sections:
		var inside := 0
		for item in _cart:
			if stock.has(item) and stock[item][3]==section:
				inside += _cart[item]
		var button := _button(section+(" (%d)" % inside if inside>0 else ""),func():
			_section = section
			_fill_shelf(),30)
		button.add_theme_font_size_override("font_size",13)
		button.disabled = section==_section
		_sections.add_child(button)
	for item: String in stock:
		if stock[item][3]!=_section:
			continue
		var row := HBoxContainer.new()
		_shelf.add_child(row)
		var title := Label.new()
		var reason: String = world.furniture.blocked(multiplayer.get_unique_id(),item)
		title.text = "%s · %s" % ["????" if reason.begins_with("erst ") else stock[item][0],"$%d" % stock[item][1] if reason.is_empty() else reason]
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.tooltip_text = title.text
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label_style(title,INK if reason.is_empty() else MUTED,15)
		row.add_child(title)
		var less := _button("−",_change_cart.bind(item,-1),30)
		less.custom_minimum_size.x = 36
		less.disabled = not _cart.has(item)
		row.add_child(less)
		var count := Label.new()
		count.text = str(_cart.get(item,0))
		count.custom_minimum_size.x = 26
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label_style(count,MINT if _cart.has(item) else MUTED,16)
		row.add_child(count)
		var more := _button("+",_change_cart.bind(item,1),30)
		more.custom_minimum_size.x = 36
		more.disabled = not reason.is_empty()
		row.add_child(more)


var _loadout_name := LineEdit.new()


## Gespeicherte Loadouts: ein Paket mit allem, dazu der Knopf, das jetzige zu speichern.
func _fill_loadouts() -> void:
	var peer := multiplayer.get_unique_id()
	var list: Array = world.loadouts.mine()
	var note := Label.new()
	note.text = "Speichert Kleidung mit allen Farben und Mustern und die Waffen aus Platz 1–4. Bestellt kommt alles in einem Paket, beim Aufheben trägst du es sofort."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_style(note,MUTED,13)
	_shelf.add_child(note)
	var fresh := HBoxContainer.new()
	_shelf.add_child(fresh)
	_loadout_name = LineEdit.new()
	_loadout_name.placeholder_text = "Name, z. B. Nachtschicht"
	_loadout_name.max_length = 24
	_loadout_name.keep_editing_on_text_submit = true
	_loadout_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fresh.add_child(_loadout_name)
	var keep := _button("Jetziges speichern",func():
		world.loadouts.save(_loadout_name.text if _loadout_name.text.strip_edges()!="" else "Loadout %d" % (world.loadouts.mine().size()+1))
		_fill_shelf.call_deferred(),34)
	keep.disabled = list.size()>=world.loadouts.MOST
	fresh.add_child(keep)
	var key: String = _store_key if not _store_key.is_empty() else _address()
	for index in list.size():
		var kit: Dictionary = world.loadouts.clean(list[index])
		var cost: int = world.loadouts.price(kit)
		var card := VBoxContainer.new()
		_shelf.add_child(card)
		var title := Label.new()
		title.text = "%s · $%d" % [kit.name,cost]
		_label_style(title,INK,16)
		card.add_child(title)
		var parts := Label.new()
		parts.text = ", ".join(world.loadouts.bill(kit).map(func(row): return row[0]))
		parts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label_style(parts,MUTED,12)
		card.add_child(parts)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		card.add_child(row)
		var buy := _button("Nach Hause bestellen",func():
			world.loadouts.order(key,index)
			_fill_shelf.call_deferred()
			_update_tracking(),34)
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy.disabled = key.is_empty() or int(world.market.account(peer).money)<cost or world.furniture.orders_of(key).size()>=world.furniture.MAX_ORDERS
		row.add_child(buy)
		row.add_child(_button("Überschreiben",func():
			world.loadouts.save(kit.name,index)
			_fill_shelf.call_deferred(),34))
		row.add_child(_button("Löschen",func():
			world.loadouts.remove(index)
			_fill_shelf.call_deferred(),34))
		card.add_child(HSeparator.new())


## Hubschrauber: ab einer Stufe zu kaufen, kommen sofort vor einem herunter.
func _fill_aircraft() -> void:
	var peer := multiplayer.get_unique_id()
	var kits := preload("res://aircraft_kits.gd").KINDS
	for role: String in kits:
		var kit: Dictionary = kits[role]
		var open: bool = world.market.level(peer)>=int(kit.level)
		var title := Label.new()
		title.text = "%s · $%d" % [kit.name,kit.price]
		_label_style(title,INK if open else MUTED,16)
		_shelf.add_child(title)
		var text := Label.new()
		text.text = kit.text
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label_style(text,MUTED,12)
		_shelf.add_child(text)
		var buy := _button("Kaufen" if open else "Ab Stufe %d" % kit.level,func():
			world.population.fleet.order_helicopter(role)
			_fill_shelf.call_deferred(),34)
		buy.disabled = not open or int(world.market.account(peer).money)<int(kit.price)
		_shelf.add_child(buy)


func _change_cart(item: String, change: int) -> void:
	var total := 0
	for other in _cart:
		total += _cart[other]
	if change>0 and total>=40:
		return
	_cart[item] = int(_cart.get(item,0))+change
	if _cart[item]<=0:
		_cart.erase(item)
	_fill_shelf()
	_update_tracking()


func _build_contacts() -> void:
	_contacts.add_theme_constant_override("separation",12)
	var title := Label.new()
	title.text = "Kontakte"
	_label_style(title,INK,24)
	_contacts.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_contacts.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",12)
	scroll.add_child(column)
	_people.setup(world,self)
	_people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_people)
	_services.add_theme_constant_override("separation",12)
	column.add_child(_services)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",_surface(Color("#213b41"),14,12))
	_services.add_child(card)
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation",8)
	card.add_child(fields)
	var name_label := Label.new()
	name_label.text = "Schwarzmarkthändler"
	_label_style(name_label,INK,18)
	fields.add_child(name_label)
	_label_style(_availability,MUTED,14)
	fields.add_child(_availability)
	_call_button = _button("Anrufen",_dial,42)
	fields.add_child(_call_button)
	_call_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_style(_call_status,MINT,15)
	_services.add_child(_call_status)
	var taxi_card := PanelContainer.new()
	taxi_card.add_theme_stylebox_override("panel",_surface(Color("#213b41"),14,12))
	_services.add_child(taxi_card)
	var taxi_fields := VBoxContainer.new()
	taxi_card.add_child(taxi_fields)
	var taxi_name := Label.new()
	taxi_name.text = "County Taxi"
	_label_style(taxi_name,INK,18)
	taxi_fields.add_child(taxi_name)
	taxi_fields.add_child(_button("Taxi rufen",world.taxi.call_taxi,38))
	_taxi_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_style(_taxi_status,MINT,14)
	taxi_fields.add_child(_taxi_status)


func _toggle_light() -> void:
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.gear:
		player.gear.toggle_phone_light()


func _app_tile(parent: Container, title: String, tint: Color, icon: StringName, choose: Callable) -> void:
	var tile := _button("",choose,106)
	tile.tooltip_text = title
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)
	var graphic := Control.new()
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.add_child(graphic)
	graphic.resized.connect(graphic.queue_redraw)
	graphic.draw.connect(func(): _draw_app_icon(graphic,graphic.size*Vector2(0.5,0.39),tint,icon))
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -34
	label.offset_bottom = -7
	_label_style(label,INK,15)
	tile.add_child(label)


func _draw_app_icon(canvas: Control, at: Vector2, tint: Color, icon: StringName) -> void:
	canvas.draw_circle(at,24.0,tint,true,-1,true)
	if icon==&"light":
		canvas.draw_rect(Rect2(at+Vector2(-4,-1),Vector2(8,13)),INK)
		canvas.draw_rect(Rect2(at+Vector2(-7,-6),Vector2(14,5)),INK)
		for ray in [Vector2(-9,-13),Vector2(0,-16),Vector2(9,-13)]:
			canvas.draw_line(at+ray*0.62,at+ray,INK,2.0,true)
		return
	if icon==&"car":
		canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(-13,3),at+Vector2(-11,-2),at+Vector2(-6,-3),at+Vector2(-3,-8),at+Vector2(5,-8),at+Vector2(8,-3),at+Vector2(13,-1),at+Vector2(13,5),at+Vector2(-13,5)]),INK)
		for x in [-7,7]:
			canvas.draw_circle(at+Vector2(x,6),4.0,tint,true,-1,true)
			canvas.draw_circle(at+Vector2(x,6),2.6,INK,true,-1,true)
		return
	if icon==&"maps":
		var shape := PackedVector2Array([Vector2(-12,-7),Vector2(-4,-10),Vector2(4,-6),Vector2(12,-10),
			Vector2(12,7),Vector2(4,10),Vector2(-4,6),Vector2(-12,10),Vector2(-12,-7)])
		for index in shape.size():
			shape[index] += at
		canvas.draw_polyline(shape,INK,1.8,true)
		for x in [-4,4]:
			var y := 2.0 if x>0 else -2.0
			canvas.draw_line(at+Vector2(x,y-8),at+Vector2(x,y+8),INK,1.7,true)
	elif icon==&"web":
		canvas.draw_circle(at,12.0,INK,false,1.8,true)
		canvas.draw_line(at-Vector2(12,0),at+Vector2(12,0),INK,1.5,true)
		for edge in [-1,1]:
			var arc := PackedVector2Array()
			for index in 13:
				var angle := PI*index/12.0
				arc.append(at+Vector2(edge*sin(angle)*5.5,-cos(angle)*12.0))
			canvas.draw_polyline(arc,INK,1.5,true)
	elif icon==&"store":
		canvas.draw_rect(Rect2(at+Vector2(-11,-6),Vector2(22,16)),INK,false,1.8,true)
		canvas.draw_line(at+Vector2(-11,-6),at+Vector2(0,-12),INK,1.8,true)
		canvas.draw_line(at+Vector2(0,-12),at+Vector2(11,-6),INK,1.8,true)
		canvas.draw_line(at+Vector2(0,-6),at+Vector2(0,10),INK,1.6,true)
	else:
		canvas.draw_circle(at+Vector2(0,-5),4.3,INK,true,-1,true)
		canvas.draw_arc(at+Vector2(0,12),9.0,PI,TAU,16,INK,2.1,true)


func _button(title: String, callback: Callable, height: float) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = height
	button.pressed.connect(callback)
	button.add_theme_font_size_override("font_size",15)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",MINT)
	button.add_theme_stylebox_override("normal",_surface(Color("#263f47"),12,7))
	button.add_theme_stylebox_override("hover",_surface(Color("#335860"),12,7))
	button.add_theme_stylebox_override("pressed",_surface(Color("#3a6e68"),12,7))
	button.add_theme_stylebox_override("disabled",_surface(Color("#202f37"),12,7))
	return button


func _surface(color: Color, radius: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		style.set_content_margin(edge,margin)
	return style


func _label_style(label: Label, color: Color, points: int) -> void:
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",points)


func _layout() -> void:
	var wide := _page in [&"maps",&"store",&"web",&"contacts"]
	var width := minf(600.0 if wide else 350.0,maxf(170.0,size.x-28.0))
	var height := minf(685.0 if wide else 530.0,maxf(200.0,size.y-28.0))
	_panel.size = Vector2(width,height)
	_panel.position = (size-_panel.size)*0.5


func _switch_page(page: StringName) -> void:
	_page = page
	_home.visible = page==&"home"
	_app.visible = page==&"maps"
	_contacts.visible = page==&"contacts"
	_store.visible = page==&"store"
	_web.visible = page==&"web"
	_home_button.disabled = page==&"home"
	_layout()
	_refresh_status()


func go_back() -> void:
	if _page==&"store" and not _store_key.is_empty():
		_switch_page(&"web")
		_web.refresh()
		return
	if _page==&"web" and _web.go_back():
		return
	if _page==&"contacts" and _people.person!="":
		open_person("")
		return
	if _page==&"home":
		world._show_panel(null)
	else:
		_show_home()


func _show_home() -> void:
	_switch_page(&"home")


func _show_app() -> void:
	_switch_page(&"maps")
	_map.center_on_player()
	if _destination.is_finite():
		_choose_destination(_destination)
	else:
		_departure.text = ""
		_summary.text = "Haltestelle anklicken oder Ziel direkt auf der Karte setzen."


func _show_contacts() -> void:
	_switch_page(&"contacts")
	open_person("")


func open_person(id: String) -> void:
	if _page!=&"contacts":
		_switch_page(&"contacts")
	_people.open(id)
	_services.visible = id==""


func refresh_people() -> void:
	if _page==&"contacts":
		_people.refresh()
		_services.visible = _people.person==""


func _show_web() -> void:
	if _web.world == null:
		_web.setup(world,self)
	_switch_page(&"web")
	_web.open()


func refresh_estates() -> void:
	if _page==&"web":
		_web.refresh()


func _show_estates() -> void:
	_show_web()
	_web.open_estates()


func _show_store(address := "") -> void:
	_store_key = address
	_switch_page(&"store")
	_fill_shelf()
	_delivery_map.center_on_player()
	_update_tracking()


func _order_cart() -> void:
	var key: String = _store_key if not _store_key.is_empty() else _address()
	if not key.is_empty() and not _cart.is_empty():
		world.furniture.order(key,_cart.duplicate())
		_cart.clear()
		_fill_shelf()
	_update_tracking()


## Wohin geliefert wird: gewählte Adresse, das Haus, in dem man steht, sonst das erste eigene.
func _address() -> String:
	var peer := multiplayer.get_unique_id()
	if world.furniture.can_order(peer,_store_key):
		return _store_key
	var here: String = world.furniture.home_for(peer)
	if not here.is_empty():
		return here
	for key in world.property_owners:
		if world.furniture.can_order(peer,key):
			return key
	return ""


func _update_tracking() -> void:
	var key := _address()
	var status: Dictionary = world.furniture.delivery_status(key)
	var count := 0
	for item in _cart:
		count += _cart[item]
	var cost: int = world.furniture.cart_price(_cart)
	_purchase.text = "Einkaufswagen ist leer" if count==0 else "%d Teile bestellen · $%d" % [count,cost]
	_purchase.disabled = key.is_empty() or count==0 or world.market.account(multiplayer.get_unique_id()).money<cost or world.furniture.orders_of(key).size()>=world.furniture.MAX_ORDERS
	_clear_cart.disabled = count==0
	_delivery_map.visible = not status.is_empty() and status.orders>0 and status.seconds>0
	_delivery_map.update_delivery(status if not status.is_empty() and status.orders>0 else {})
	if key.is_empty():
		_tracking.text = "Kauf zuerst ein Haus (App „Estates“), dann liefern wir dorthin."
		return
	var lines := PackedStringArray(["Lieferung an "+str(world.property_owners[key].get("title",world.city.estate_listings[key].profile.title if world.city.estate_listings.has(key) else key))])
	if not status.is_empty():
		if status.orders>0:
			lines.append("%d Pakete %s%s" % [status.count,"kommen in ca. %d s" % status.seconds if status.seconds>0 else "werden gerade gebracht"," · %d Lieferungen unterwegs" % status.orders if status.orders>1 else ""])
		if status.parcels>0:
			lines.append("%d Pakete liegen vor der Tür" % status.parcels)
	_tracking.text = "\n".join(lines)


func _dial() -> void:
	_call_status.text = "Verbindung wird aufgebaut …"
	world.market.call_shady_dealer()


func show_taxi_status(message: String) -> void:
	_taxi_status.text = message


func show_call_status(message: String) -> void:
	_call_status.text = message


func _refresh_status() -> void:
	var minute := floori(fposmod(world.clock.minutes,1440.0))
	_clock.text = "%02d:%02d" % [minute/60,minute%60]
	var available: bool = world.market.dealer_available()
	_availability.text = "Erreichbar · 22:00–05:00" if available else "Nicht erreichbar · 22:00–05:00"
	_call_button.disabled = not available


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
	if not visible:
		return
	if _page==&"store":
		_track_refresh -= delta
		if _track_refresh<=0.0:
			_track_refresh = 0.35
			_update_tracking()
	_refresh -= delta
	if _refresh<=0.0:
		_refresh = 0.5
		_refresh_status()
		refresh_estates()
		refresh_people()
		if _page==&"maps" and not _route.is_empty():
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
