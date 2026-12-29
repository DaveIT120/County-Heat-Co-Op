extends HBoxContainer
## Fahrzeugansicht, aufgebaut wie der Kleiderschrank: links der Wagen (drehbar), in der Mitte alle Plätze mit dem,
## was verbaut ist, rechts passende Teile. Im Inventar liegen rechts die eigenen Teile: in den Platz ziehen oder
## doppelklicken = selbst einbauen (Minispiel). In der Werkstatt stehen dort Preise und der Mechaniker baut ein.

const Catalog := preload("res://weapon_catalog.gd")
const Parts := preload("res://vehicle_parts.gd")
const Mods := preload("res://car_mods.gd")
const Icon := preload("res://inventory_icon.gd")
const Pictures := preload("res://item_pictures.gd")
const Trunk := preload("res://car_trunk.gd")
const SYSTEMS := [[&"engine","Motor"],[&"ignition","Zündung"],[&"line","Leitung"],[&"body","Karosserie"],[&"windshield","Frontscheibe"],[&"windows","Scheiben"]]
const SHELF := [&"fasteners",&"spark_plug",&"drive_belt",&"fuel_line",&"engine_block",&"fuel_can",&"tires",&"windshield",&"windows"]

var gear: Node
var car: Node3D
## Werkstatt-Tafel, &"" = einfach nur ansehen.
var shop: StringName
var notice: Callable
## Neben dem Inventar: ohne eigene dritte Spalte, die Teile stehen unter dem Wagen.
var compact := false
var picked := ""
var _model: Node3D
var _camera: Camera3D
var _stats: Label
var _slots: GridContainer
var _side: VBoxContainer
var _turn := Vector2(PI*1.17,0.28)
var _drag := false
var _state := ""
var _tick := 0.0


## Welches Auto gemeint ist: das, in dem man sitzt, sonst das nächste.
static func nearest(player: CharacterBody3D) -> Node3D:
	if is_instance_valid(player.vehicle) and player.vehicle.get("installed_parts")!=null:
		return player.vehicle
	var best: Node3D = null
	var reach := 6.0*6.0
	for other: Node3D in player.get_tree().get_nodes_in_group("county_vehicle"):
		if other.get("installed_parts")==null or other.is_in_group("player_helicopter") or other.is_in_group("two_wheeler") or other.is_in_group("player_tank") or not other.visible:
			continue
		var gap := other.global_position.distance_squared_to(player.global_position)
		if gap<reach:
			reach = gap
			best = other
	return best


func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",14)
	if not is_instance_valid(car):
		_say("Kein Auto in der Nähe. Stell dich neben einen Wagen oder setz dich hinein." if shop==&"" else "Stell dein Auto in die gelb markierte Bucht. Einzelne Teile kannst du auch so mitnehmen.")
		if shop!=&"":
			_side = VBoxContainer.new()
			_side.size_flags_horizontal = SIZE_EXPAND_FILL
			add_child(_side)
			_fill_side()
		return
	_build_view()
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation",5)
	add_child(middle)
	_heading(middle,"Verbaut")
	_slots = GridContainer.new()
	_slots.columns = 2
	_slots.add_theme_constant_override("h_separation",6)
	_slots.add_theme_constant_override("v_separation",6)
	middle.add_child(_slots)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation",5)
	if compact:
		get_child(0).add_child(_side)
	else:
		add_child(_side)
	_refresh()


func _say(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 300
	add_child(label)


static func _heading(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_color_override("font_color",Color("#e4d6b0"))
	parent.add_child(label)


func _build_view() -> void:
	var column := VBoxContainer.new()
	add_child(column)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(236,250)
	frame.stretch = true
	frame.gui_input.connect(_rotate)
	frame.mouse_default_cursor_shape = CURSOR_DRAG
	column.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.gui_disable_input = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(view)
	Pictures.light(view)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 4.7
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	view.add_child(_camera)
	_model = Node3D.new()
	view.add_child(_model)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size",13)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.custom_minimum_size.x = 230
	column.add_child(_stats)
	_aim()


func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_turn.x -= event.relative.x*0.011
		_turn.y = clampf(_turn.y+event.relative.y*0.009,-0.2,1.35)
		_aim()


func _aim() -> void:
	var look := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(look,Vector3(0,0.85,0)+look.z*9.0)


func _copy(node: Node3D, pose: Transform3D) -> void:
	if node is MeshInstance3D and node.mesh and not node.has_meta("vehicle_distance_model") and not node.mesh is ImmediateMesh:
		var mesh := MeshInstance3D.new()
		mesh.mesh = node.mesh
		mesh.material_override = node.material_override
		mesh.transform = pose
		_model.add_child(mesh)
	for child in node.get_children():
		if child is Node3D and child.visible and child not in [car._damage_fx,car._driver_figure,car._driver_hands,car._driver_arms]:
			_copy(child,pose*child.transform)


func _snapshot() -> String:
	return str([car.storage_level,car.condition.round(),roundi(car.fuel),car.tire_health,car.installed_parts,car._wheel_parts(),car.mods,car.body_color,car.paint_job,car.wrecked,car.glass.hurt,car.in_service,gear.inventory.slots.size()])


func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.3
	if shop!=&"" and not is_instance_valid(car):
		if is_instance_valid(gear.site.get_parent().market.workshop_car(shop)):
			notice.call("",true)
		return
	if _model==null:
		return
	if not is_instance_valid(car) or shop!=&"" and gear.site.get_parent().market.workshop_car(shop)!=car:
		notice.call("",true)
	elif _snapshot()!=_state:
		_refresh()


func _refresh() -> void:
	_state = _snapshot()
	for child in _model.get_children():
		_model.remove_child(child)
		child.queue_free()
	_copy(car,Transform3D.IDENTITY)
	var kind: String = car.model_title()
	_stats.text = "%s\nTank %d %%  ·  Drift +%d %%  ·  Haltbarkeit +%d %%%s" % [kind,roundi(car.fuel),roundi(car._drift_bonus*100),roundi(car._durability*100),"\nAusgebrannt" if car.wrecked else "\nBrennt!" if car.burning else ""]
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for row in SYSTEMS:
		_slot(str(row[0]),row[1],car.installed_parts.get(row[0],&""),car._service_value(row[0]))
	if car.get("pedal")==null:
		var boot: Vector2i = Trunk.room_of(car.civilian_style,car.storage_level.x,false)
		var glove: Vector2i = Trunk.room_of(car.civilian_style,car.storage_level.y,true)
		_slot("trunk","Kofferraum",&"",-1.0,car.storage_level.x,boot.x*boot.y)
		_slot("glove","Handschuhfach",&"",-1.0,car.storage_level.y,glove.x*glove.y)
	for wheel in car.wheel_entities:
		_slot("wheel%d" % wheel.index,car.WHEEL_NAMES[wheel.index],wheel.part,wheel.health)
	for place: StringName in Mods.SLOTS:
		_slot("mod_%s" % place,Mods.SLOTS[place],car.mods.get(place,&""),-1.0)
	_fill_side()


func _slot(key: String, head: String, item: StringName, health: float, level := 0, cells := 0) -> void:
	var box := Slot.new()
	box.level = level
	box.cells = cells
	box.panel = self
	box.key = key
	box.head = head
	box.item = item
	box.health = health
	_slots.add_child(box)


## Passt dieses Teil in den Platz?
func fits(key: String, item: StringName) -> bool:
	if not Parts.is_part(item):
		return false
	var system: StringName = Parts.item(item).system
	return key.begins_with("wheel") if system==&"tires" else key==str(system)


func _fill_side() -> void:
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()
	var market: Node = gear.site.get_parent().market
	if shop!=&"":
		_heading(_side,"Mechaniker · $%d dabei" % market.account(multiplayer.get_unique_id()).money)
		if is_instance_valid(car):
			_order("Alles reparieren",{"service":&"repair"})
			_order("Tuning Stufe 3 rundum",{"service":&"tune"})
			_expand("Kofferraum","trunk",car.storage_level.x,false)
			_expand("Handschuhfach","glove",car.storage_level.y,true)
	else:
		_heading(_side,"Teile im Inventar")
	var any := false
	for entry in gear.inventory.slots:
		if not Parts.is_part(entry.item) and not Mods.is_mod(entry.item):
			continue
		any = true
		var card := Card.new()
		card.panel = self
		card.item = entry.item
		card.count = entry.quantity
		_side.add_child(card)
	if not any and shop==&"":
		_hint("Keine Fahrzeugteile dabei. Es gibt sie in der Werkstatt.")
	if shop!=&"":
		if any and is_instance_valid(car):
			_hint("Eigene Teile: Doppelklick, der Mechaniker baut sie für $%d ein." % market.LABOR)
		_heading(_side,"Teile kaufen")
		for id: StringName in SHELF:
			var row := HBoxContainer.new()
			_side.add_child(row)
			var icon := Icon.new()
			icon.item = id
			row.add_child(icon)
			var label := Label.new()
			label.text = "%s · $%d" % [Parts.PARTS[id][Parts.NAME],market.WORKSHOP_PRICES[id]]
			label.add_theme_font_size_override("font_size",13)
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			var lines := VBoxContainer.new()
			lines.size_flags_horizontal = SIZE_EXPAND_FILL
			lines.add_theme_constant_override("separation",0)
			row.add_child(lines)
			lines.add_child(label)
			var choice := HBoxContainer.new()
			lines.add_child(choice)
			if is_instance_valid(car):
				_small(choice,"Einbauen",_install.bind(id))
			_small(choice,"Mitnehmen",_send.bind({"service":id,"install":false}))
	else:
		_hint("In den passenden Platz ziehen oder doppelklicken: selbst einbauen. An der offenen Motorhaube, Reifen direkt am Rad.\nAnbauteile kommen nur in der Mod-Garage „Lack & Chrom“ dran.")


func _hint(text: String) -> void:
	var tip := Label.new()
	tip.text = text
	tip.add_theme_font_size_override("font_size",12)
	tip.add_theme_color_override("font_color",Color("#8fa3a5"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 200
	_side.add_child(tip)


func _small(parent: Container, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size",12)
	button.pressed.connect(action)
	parent.add_child(button)


## Nächste Ausbaustufe des Laderaums.
func _expand(title: String, key: String, level: int, small: bool) -> void:
	if car.get("pedal")!=null:
		return
	if level>=Trunk.TOP:
		_hint("%s voll ausgebaut (Stufe %d)." % [title,level])
		return
	var room: Vector2i = Trunk.room_of(car.civilian_style,level+1,small)
	_order("%s Stufe %d · %d Felder" % [title,level+1,room.x*room.y],{"service":StringName("%s_l%d" % [key,level+1])})


func _order(text: String, order: Dictionary) -> void:
	var market: Node = gear.site.get_parent().market
	var button := Button.new()
	button.text = "%s · $%d" % [text,market.workshop_cost(order)]
	button.focus_mode = FOCUS_NONE
	var reason: String = car.workshop_error(order.service)
	button.disabled = not reason.is_empty() or car.in_service
	button.tooltip_text = reason
	button.pressed.connect(_send.bind(order))
	_side.add_child(button)


## Rad: das angeklickte, sonst das schlechteste.
func _wheel_for(key := "") -> int:
	if key.is_empty():
		key = picked
	if key.begins_with("wheel"):
		return int(key.trim_prefix("wheel"))
	var worst := 0
	for wheel in car.wheel_entities:
		if wheel.health<car.wheel_entities[worst].health:
			worst = wheel.index
	return worst


func _install(id: StringName) -> void:
	_send({"service":id,"wheel":_wheel_for() if Parts.base_id(id)==&"tires" else -1})


func _send(order: Dictionary) -> void:
	var market: Node = gear.site.get_parent().market
	if order.get("install",true):
		var reason: String = car.workshop_error(order.service,int(order.get("wheel",-1)))
		if not reason.is_empty():
			notice.call(reason,false)
			return
		if market.account(multiplayer.get_unique_id()).money<market.workshop_cost(order):
			notice.call("Nicht genug Geld.",false)
			return
	market.order_workshop(shop,order)


## Eigenes Teil einsetzen: selbst (Minispiel) oder vom Mechaniker.
func use(item: StringName, key := "") -> void:
	if Mods.is_mod(item):
		notice.call("Anbauteile kommen in der Mod-Garage „Lack & Chrom“ dran.",false)
		return
	var tire := Parts.base_id(item)==&"tires"
	var wheel := _wheel_for(key) if tire else -1
	if shop!=&"":
		if is_instance_valid(car):
			_send({"service":item,"own":true,"wheel":wheel})
		return
	var player: CharacterBody3D = gear.player
	if player.car_pose>0.03:
		notice.call("Steig dafür aus.",false)
		return
	if not tire and not car.hood_open and car._can_service(player):
		# Haube gleich mit aufmachen.
		car.request_control(&"car_hood")
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree() or not is_instance_valid(car):
			return
	if tire and key.is_empty() and not picked.begins_with("wheel"):
		wheel = car.nearest_wheel(player.global_position)
	gear.site.focused_car = car
	var error: String = gear.request_vehicle_service(item,wheel)
	if not error.is_empty() and is_inside_tree():
		notice.call("Geh an die Motorhaube." if error.begins_with("Am abgestellten") else error,false)


## Ein Platz am Wagen.
class Slot extends PanelContainer:
	var panel: Node
	var key := ""
	var head := ""
	var item: StringName
	var health := -1.0
	## Laderaum: Ausbaustufe und Felder.
	var level := 0
	var cells := 0
	var _style := StyleBoxFlat.new()

	func _ready() -> void:
		custom_minimum_size = Vector2(152,52)
		mouse_filter = MOUSE_FILTER_STOP
		var tint: Color = Catalog.rarity_color(int(Catalog.item(item).rarity)) if item!=&"" else Catalog.rarity_color(level) if level>1 else Color("#3f5254")
		_style.bg_color = Color("#2b3a3d") if panel.picked==key else Color("#1f2a2d")
		_style.border_color = tint
		_style.set_border_width_all(2)
		_style.set_corner_radius_all(6)
		_style.content_margin_left = 5
		_style.content_margin_right = 5
		add_theme_stylebox_override("panel",_style)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",5)
		add_child(row)
		var icon := Icon.new()
		icon.item = item
		icon.custom_minimum_size = Vector2(44,32)
		icon.self_modulate.a = 1.0 if item!=&"" else 0.0
		icon.visible = level==0
		row.add_child(icon)
		var words := VBoxContainer.new()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation",-1)
		row.add_child(words)
		var top := Label.new()
		top.text = head
		top.add_theme_font_size_override("font_size",12)
		top.add_theme_color_override("font_color",Color("#93a5a7"))
		words.add_child(top)
		var name_of := Label.new()
		name_of.text = "Stufe %d · %s" % [Parts.level_of(item),Parts.PARTS[Parts.base_id(item)][Parts.NAME]] if Parts.is_part(item) else str(Catalog.item(item).name) if item!=&"" else "Stufe %d · %d Felder" % [level,cells] if level>0 else "Serie"
		name_of.clip_text = true
		name_of.add_theme_font_size_override("font_size",12)
		name_of.add_theme_color_override("font_color",tint if item!=&"" or level>1 else Color("#6f8082"))
		words.add_child(name_of)
		if health>=0.0:
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.value = health
			bar.custom_minimum_size.y = 5
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color("#6fe09e") if health>60 else Color("#ffc14d") if health>25 else Color("#ff6658")
			bar.add_theme_stylebox_override("fill",fill)
			words.add_child(bar)
			tooltip_text = "%s\n%s\nZustand %d %%" % [head,name_of.text,ceili(health)]
		else:
			tooltip_text = "%s\n%s" % [head,Catalog.item(item).description if item!=&"" else "In der Werkstatt in fünf Stufen ausbaubar." if level>0 else "Anbauteile findest du in der Stadt, angebracht werden sie in der Mod-Garage."]

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			panel.picked = key
			for other: Slot in get_parent().get_children():
				other._style.bg_color = Color("#2b3a3d") if other==self else Color("#1f2a2d")

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("kind")=="car_part" and panel.fits(key,data.item)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		panel.use(data.item,key)


## Ein Teil aus dem Inventar.
class Card extends PanelContainer:
	var panel: Node
	var item: StringName
	var count := 1

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = CURSOR_DRAG
		var spec := Catalog.item(item)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#263235")
		style.border_color = Catalog.rarity_color(int(spec.rarity))
		style.border_width_left = 3
		style.set_corner_radius_all(5)
		style.content_margin_left = 6
		style.content_margin_right = 6
		add_theme_stylebox_override("panel",style)
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(row)
		var icon := Icon.new()
		icon.item = item
		row.add_child(icon)
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.clip_text = true
		label.text = str(spec.name)+("  ×%d" % count if count>1 else "")
		label.add_theme_font_size_override("font_size",13)
		row.add_child(label)
		tooltip_text = str(spec.description)

	func _get_drag_data(_at: Vector2) -> Variant:
		var icon := Icon.new()
		icon.item = item
		icon.custom_minimum_size = Vector2(70,46)
		icon.size = icon.custom_minimum_size
		set_drag_preview(icon)
		return {"kind":"car_part","item":item}

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.double_click and event.button_index==MOUSE_BUTTON_LEFT:
			panel.use(item)
