extends Control
## Lackierwerkstatt für Autos und Waffen: Modell groß vor unscharfem Hintergrund wie beim Ansehen im Inventar.
## Links die Teile, rechts der Farbmischer mit Rot, Grün, Blau, Hexcode und Palette. Ein Klick auf das Modell
## wählt das Teil. Jede Änderung ist sofort zu sehen, bezahlt wird beim Fertigwerden.

signal finished(job: Dictionary)
signal closed
## Kleidung fertig: Grundfarbe als Hex ("" = ab Werk) und der Rest wie bei Waffen.
signal styled(id: StringName, base: String, job: Dictionary)
## Geklauten Wagen kaufen.
signal buy_wanted

const Kit := preload("res://paint_kit.gd")
const Pictures := preload("res://item_pictures.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Weapons := preload("res://weapon_models.gd")
const Mods := preload("res://car_mods.gd")
const Icon := preload("res://inventory_icon.gd")
const BLUR := preload("res://customize_blur.gdshader")
const INK := Color("#b9f2c6")
const DIM := Color("#7fae8c")
const Coat := preload("res://crew_coat.gd")
const Outfits := preload("res://outfit_catalog.gd")
const CLOTH_SCOPES := ["Nur dieses Teil","Ganzes Stück"]
const CAR_SCOPES := ["Nur dieser Bereich","Links und rechts","Ganze Karosserie","Alles"]
const GUN_SCOPES := ["Nur dieses Teil","Gleiches Material","Ganze Baugruppe","Ganze Waffe"]
const MIRROR := {4:5,5:4,6:7,7:6,8:9,9:8}

var car: Node3D
var weapon: StringName
## Kleidungsstück und die Figur, die es trägt.
var cloth: StringName
var _figure: Node3D
var _figure_outfit := {}
var _figure_dyes := {}
## 0 Farbe, 1 Muster, 2 Aufkleber
var layer := 0
## Schlüssel des gewählten Aufklebers (Kit.STICKER+n) und das Motiv, das der nächste Klick aufklebt (-1 = keins).
var sticker := -1
var stamp := -1
var _layers: Array[Button] = []
var _color_box: VBoxContainer
var _pattern_box: VBoxContainer
var _sticker_box: VBoxContainer
var _motifs: GridContainer
var _prints: VBoxContainer
var _size: HSlider
var _angle: HSlider
var _print_size: HSlider
var _print_angle: HSlider
var _swatches: Array[Button] = []
var _roots: Array[Node3D] = []
## Übliche Größe von Muster und Aufkleber in Metern.
var _unit := 0.04
var price := 0
var job := {}
var selected := 0
var scope := 0
var _start := {}
## Anbauteile (nur bei Autos): {Platz: Teil}
var mods := {}
var gear: Node
var tuning := false
var slot := &"spoiler"
var _mount_price := 0
var _mods_start := {}
var _stand: Node3D
var _tabs: HBoxContainer
var _buy: Button
var _mixer: Control
var _shelf: Control
var _parts: VBoxContainer
var _view: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _title: Label
var _list: VBoxContainer
var _picked: Label
var _sliders: Array[HSlider] = []
var _numbers: Array[Label] = []
var _hex: LineEdit
var _chip: ColorRect
var _scopes: OptionButton
var _done: Button
## {node, key, src} – key: Bereich oder Teilnummer, -1 = nicht lackierbar.
var _entries: Array[Dictionary] = []
var _names := {}
var _groups := {}
var _stock := {}
var _keys: Array[int] = []
var _turn := Vector2.ZERO
var _zoom := 1.0
var _zoom_goal := 1.0
var _fit := 1.0
var _drag := false
var _moved := 0.0
var _dirty := false
var _filling := false
var _glows: Array[MeshInstance3D] = []
var _glow_skin: StandardMaterial3D
var _glow_left := 0.0
var _solid := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	var blur := ShaderMaterial.new()
	blur.shader = BLUR
	back.material = blur
	add_child(back)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.color = Color(0.02,0.04,0.04,0.50)
	add_child(shade)
	var frame := SubViewportContainer.new()
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.stretch = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(_view)
	Pictures.light(_view)
	_stage = Node3D.new()
	_view.add_child(_stage)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	_camera.near = 0.02
	_view.add_child(_camera)
	_glow_skin = StandardMaterial3D.new()
	_glow_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_skin.albedo_color = Color(INK,0.0)
	_glow_skin.grow = true
	_glow_skin.grow_amount = 0.0012
	_glow_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_title = _label(self,30,INK)
	_title.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_title.offset_top = 18
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_list()
	_build_mixer()
	_build_shelf()
	var hint := _label(self,14,DIM)
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	hint.offset_top = -36
	hint.offset_bottom = -12
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "Klick: Teil wählen     Ziehen: Drehen     Mausrad: Zoom     Esc: Abbrechen"
	hide()


func _label(parent: Node, size_of: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_color_override("font_outline_color",Color(0,0,0,0.6))
	label.add_theme_constant_override("outline_size",4)
	parent.add_child(label)
	return label


func _panel(right: bool, width: float) -> PanelContainer:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03,0.07,0.06,0.72)
	style.border_color = Color(INK,0.55)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel",style)
	add_child(box)
	box.anchor_left = 1.0 if right else 0.0
	box.anchor_right = box.anchor_left
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_left = -width-20 if right else 20.0
	box.offset_right = -20.0 if right else width+20
	box.offset_top = 70
	box.offset_bottom = -52
	return box


func _build_list() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel(false,236).add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",3)
	scroll.add_child(_list)


func _build_mixer() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mixer = _panel(true,272)
	_mixer.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",7)
	scroll.add_child(column)
	_picked = _label(column,18,INK)
	_picked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picked.custom_minimum_size.x = 230
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	column.move_child(tabs,0)
	for i in 3:
		var tab := _button(tabs,["Farbe","Muster","Aufkleber"][i],show_layer.bind(i))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_layers.append(tab)
	_scopes = OptionButton.new()
	_scopes.item_selected.connect(func(index: int): scope = index)
	column.add_child(_scopes)
	_build_patterns(column)
	_build_stickers(column)
	var whole := column
	_color_box = VBoxContainer.new()
	_color_box.add_theme_constant_override("separation",7)
	whole.add_child(_color_box)
	column = _color_box
	_chip = ColorRect.new()
	_chip.custom_minimum_size.y = 30
	column.add_child(_chip)
	for i in 3:
		var row := HBoxContainer.new()
		column.add_child(row)
		var caption := _label(row,14,[Color("#ff8f86"),Color("#8df29a"),Color("#8fb8ff")][i])
		caption.text = ["R","G","B"][i]
		caption.custom_minimum_size.x = 16
		var slider := HSlider.new()
		slider.max_value = 255
		slider.step = 1
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.value_changed.connect(_slid)
		row.add_child(slider)
		_sliders.append(slider)
		var number := _label(row,14,INK)
		number.custom_minimum_size.x = 32
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_numbers.append(number)
	var code := HBoxContainer.new()
	column.add_child(code)
	_label(code,14,INK).text = "Hex"
	_hex = LineEdit.new()
	_hex.max_length = 9
	_hex.placeholder_text = "#ff8800"
	_hex.size_flags_horizontal = SIZE_EXPAND_FILL
	_hex.text_changed.connect(_typed)
	_hex.text_submitted.connect(func(_text: String): _hex.release_focus())
	code.add_child(_hex)
	var paste := _button(code,"Einfügen",func(): _import(DisplayServer.clipboard_get()))
	paste.tooltip_text = "Hexcode aus der Zwischenablage übernehmen"
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	column.add_child(grid)
	for value: String in Kit.SWATCHES:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(34,24)
		swatch.focus_mode = FOCUS_NONE
		swatch.tooltip_text = value
		for state in ["normal","hover","pressed"]:
			var face := StyleBoxFlat.new()
			face.bg_color = Color(value)
			face.border_color = INK if state!="normal" else Color(0,0,0,0.5)
			face.set_border_width_all(2 if state!="normal" else 1)
			face.set_corner_radius_all(3)
			swatch.add_theme_stylebox_override(state,face)
		swatch.pressed.connect(func(): choose(Color(value)))
		grid.add_child(swatch)
	column = whole
	_button(column,"Dieses Teil zurücksetzen",reset_selected)
	_button(column,"Standardfarben",reset_all)
	_done = _button(column,"",_finish)
	_done.add_theme_color_override("font_color",Color("#ffd75e"))
	_button(column,"Abbrechen",func(): closed.emit())


func _slider(parent: Node, caption: String, low: float, high: float, changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _label(row,14,INK)
	label.text = caption
	label.custom_minimum_size.x = 54
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float):
		if not _filling:
			changed.call(value))
	row.add_child(slider)
	return slider


func _build_patterns(column: Container) -> void:
	_pattern_box = VBoxContainer.new()
	_pattern_box.add_theme_constant_override("separation",7)
	column.add_child(_pattern_box)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	_pattern_box.add_child(grid)
	for kind in Kit.PATTERNS.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(54,40)
		button.focus_mode = FOCUS_NONE
		button.tooltip_text = Kit.PATTERNS[kind]
		button.pressed.connect(choose_pattern.bind(kind))
		grid.add_child(button)
		var face := ColorRect.new()
		face.mouse_filter = MOUSE_FILTER_IGNORE
		face.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,3)
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://pattern_swatch.gdshader")
		skin.set_shader_parameter("kind",kind)
		face.material = skin
		button.add_child(face)
		_swatches.append(button)
	_size = _slider(_pattern_box,"Größe",-2.3,2.3,func(value: float): _change_pattern(1,_unit*exp(value)))
	_angle = _slider(_pattern_box,"Drehen",0.0,360.0,func(value: float): _change_pattern(2,deg_to_rad(value)))
	_label(_pattern_box,13,DIM).text = "Farbe des Musters:"


func _build_stickers(column: Container) -> void:
	_sticker_box = VBoxContainer.new()
	_sticker_box.add_theme_constant_override("separation",7)
	column.add_child(_sticker_box)
	_motifs = GridContainer.new()
	_motifs.columns = 6
	_motifs.add_theme_constant_override("h_separation",3)
	_motifs.add_theme_constant_override("v_separation",3)
	_sticker_box.add_child(_motifs)
	var sheet: Texture2D = load(Kit.SHEET)
	var edge := sheet.get_size()/Vector2(6,4)
	for motif in Kit.STICKERS.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(37,37)
		button.focus_mode = FOCUS_NONE
		button.expand_icon = true
		button.tooltip_text = Kit.STICKERS[motif]
		var picture := AtlasTexture.new()
		picture.atlas = sheet
		picture.region = Rect2(Vector2(motif%6,motif/6)*edge,edge)
		button.icon = picture
		button.pressed.connect(func():
			stamp = -1 if stamp==motif else motif
			sticker = -1
			_fill_stickers())
		_motifs.add_child(button)
	_prints = VBoxContainer.new()
	_prints.add_theme_constant_override("separation",3)
	_sticker_box.add_child(_prints)
	_print_size = _slider(_sticker_box,"Größe",-1.8,2.0,func(value: float): _change_sticker(3,_unit*1.4*exp(value)))
	_print_angle = _slider(_sticker_box,"Drehen",0.0,360.0,func(value: float): _change_sticker(4,deg_to_rad(value)))


func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


# ---------------------------------------------------------------- Öffnen

func open_car(vehicle: Node3D, cost: int, owner_gear: Node = null, mounting := 0) -> void:
	_clear()
	car = vehicle
	price = cost
	gear = owner_gear
	_mount_price = mounting
	mods = car.mods.duplicate()
	_mods_start = mods.duplicate()
	_tabs.visible = gear!=null
	_buy.hide()
	_start = car.paint_job.duplicate(true)
	job = _start.duplicate(true)
	_title.text = "Lackierung · %s" % preload("res://citizen_car.gd").MODEL_NAMES.get(car.civilian_style,"Limousine")
	_stand = Node3D.new()
	_stage.add_child(_stand)
	_read_car()
	_begin(_stand,Vector2(PI*1.18,0.30),CAR_SCOPES)
	_show_mode(false)


func _read_car() -> void:
	_entries.clear()
	_solid.clear()
	_keys.clear()
	_copy_car(car,Transform3D.IDENTITY,_stand)
	for zone in Kit.ZONES.size():
		if _entries.any(func(entry): return entry.key==zone or entry.key==-2 and zone in entry.zones):
			_keys.append(zone)
			_names[zone] = Kit.ZONES[zone]
			_stock[zone] = _car_stock(zone)


# ---------------------------------------------------------------- Anbauteile

func _build_shelf() -> void:
	_tabs = HBoxContainer.new()
	add_child(_tabs)
	_tabs.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_tabs.grow_horizontal = GROW_DIRECTION_BOTH
	_tabs.offset_top = 62
	_tabs.add_theme_constant_override("separation",10)
	_button(_tabs,"Lackierung",_show_mode.bind(false))
	_button(_tabs,"Anbauteile",_show_mode.bind(true))
	_buy = _button(_tabs,"",func(): buy_wanted.emit())
	_buy.add_theme_color_override("font_color",Color("#ffd75e"))
	_tabs.hide()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shelf = _panel(true,272)
	_shelf.add_child(scroll)
	_parts = VBoxContainer.new()
	_parts.size_flags_horizontal = SIZE_EXPAND_FILL
	_parts.add_theme_constant_override("separation",6)
	scroll.add_child(_parts)
	_shelf.hide()


func _show_mode(value: bool) -> void:
	tuning = value
	_mixer.visible = not value
	_shelf.visible = value
	_tabs.get_child(0).disabled = not value
	_tabs.get_child(1).disabled = value
	_fill_list()
	if value:
		_fill_shelf()
	elif not _keys.is_empty():
		select(selected if selected in _keys else _keys[0])


## Linke Spalte: Bereiche zum Lackieren oder Plätze für Anbauteile.
func _fill_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if not tuning:
		for key: int in _keys:
			var row := Button.new()
			row.focus_mode = FOCUS_NONE
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.text = _names[key]
			row.clip_text = true
			row.add_theme_font_size_override("font_size",13)
			row.expand_icon = false
			row.icon = _dot(color_of(key))
			row.pressed.connect(select.bind(key))
			row.set_meta("key",key)
			_list.add_child(row)
		return
	for place: StringName in Mods.SLOTS:
		var id: StringName = mods.get(place,&"")
		var box := _card(id,Mods.SLOTS[place],str(Catalog.item(id).name) if id!=&"" else "Serie",place==slot)
		box.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				choose_slot(place))
		_list.add_child(box)


func _card(id: StringName, head: String, text: String, picked: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	box.custom_minimum_size.y = 50
	var tint: Color = Catalog.rarity_color(int(Catalog.item(id).rarity)) if id!=&"" else Color(INK,0.35)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10,0.17,0.15,0.95) if picked else Color(0.05,0.10,0.09,0.85)
	style.border_color = INK if picked else tint
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(5)
	box.add_theme_stylebox_override("panel",style)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(row)
	var icon := Icon.new()
	icon.item = id
	icon.custom_minimum_size = Vector2(62,40)
	icon.self_modulate.a = 1.0 if id!=&"" else 0.0
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",-3)
	row.add_child(words)
	_label(words,12,DIM).text = head
	var name_of := _label(words,14,tint if id!=&"" else DIM)
	name_of.text = text
	name_of.clip_text = true
	return box


func choose_slot(place: StringName) -> void:
	slot = place
	_fill_list()
	_fill_shelf()


## Was für einen Platz da ist: im Inventar oder schon am Wagen.
func available(place: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if _mods_start.has(place):
		result.append(_mods_start[place])
	if gear:
		for entry in gear.inventory.slots:
			if Mods.slot_of(entry.item)==place and entry.item not in result:
				result.append(entry.item)
	return result


func _fill_shelf() -> void:
	for child in _parts.get_children():
		_parts.remove_child(child)
		child.queue_free()
	_label(_parts,18,INK).text = Mods.SLOTS[slot]
	var now: StringName = mods.get(slot,&"")
	var none := _card(&"","Ohne Anbauteil","Serie",now==&"")
	none.gui_input.connect(_clicked.bind(&""))
	_parts.add_child(none)
	var list := available(slot)
	for id in list:
		var mine: bool = _mods_start.get(slot,&"")==id
		var card := _card(id,"Am Wagen" if mine else "Aus dem Inventar · Einbau $%d" % _mount_price,Catalog.item(id).name,now==id)
		card.gui_input.connect(_clicked.bind(id))
		_parts.add_child(card)
	var about := _label(_parts,13,DIM)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 230
	about.text = str(Mods.ITEMS[now][Mods.TEXT]) if now!=&"" else "Klick auf ein Teil zeigt es sofort am Wagen." if not list.is_empty() else "Für diesen Platz hast du noch nichts.\n\nAnbauteile liegen in Werkstätten, Autohäusern, Tankstellen und Verstecken. Oder du bringst einen getunten Wagen her und baust seine ab."
	var ready := _button(_parts,_done.text,_finish)
	ready.add_theme_color_override("font_color",Color("#ffd75e"))
	_button(_parts,"Abbrechen",func(): closed.emit())


func _clicked(event: InputEvent, id: StringName) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		fit_part(id)


func fit_part(id: StringName) -> void:
	if id==&"":
		mods.erase(slot)
	elif Mods.slot_of(id)==slot and id in available(slot):
		mods[slot] = id
	car.set_mods(mods)
	for child in _stand.get_children():
		_stand.remove_child(child)
		child.queue_free()
	_glows.clear()
	_read_car()
	_recolor()
	_fill_list()
	_fill_shelf()


func total() -> int:
	var sum := price if job!=_start else 0
	for place: StringName in mods:
		if mods[place]!=_mods_start.get(place,&""):
			sum += _mount_price
	return sum


func open_gun(id: StringName, parts: Dictionary, paint: Dictionary, cost: int) -> void:
	_clear()
	weapon = id
	price = cost
	_start = paint.duplicate()
	job = _start.duplicate()
	_title.text = "Lackierung · %s" % Catalog.item(id).name
	var stand := Node3D.new()
	_stage.add_child(stand)
	var model: Dictionary = Weapons.build_set(stand,id,{},parts)
	var count := {}
	for root: Node3D in [model.root,model.get("twin")]:
		if root==null:
			continue
		_roots.append(root)
		var pieces := Kit.pieces(root)
		for index in pieces.size():
			var part := pieces[index]
			if not part.is_visible_in_tree():
				continue
			_entries.append({"node":part,"key":index,"base":part.material_override,"rest":Kit.rest_of(part,root)})
			if root==model.root:
				var group: String = Weapons.piece_name(model,part)
				count[group] = int(count.get(group,0))+1
				_keys.append(index)
				_names[index] = "%s %d" % [group,count[group]]
				_groups[index] = group
				_stock[index] = Color((part.material_override as StandardMaterial3D).albedo_color,1.0)
	_begin(stand,Pictures.angle(AABB(Vector3.ZERO,Vector3.ONE),id),GUN_SCOPES)


## Kleidungsstück an der eigenen Figur. base: Grundfarbe, die das Stück gerade hat.
func open_cloth(id: StringName, player: Node, cost: int) -> void:
	_clear()
	cloth = id
	price = cost
	var gear_of: Node = player.gear
	_start = Coat.design(gear_of.dyes,id).duplicate(true)
	job = _start.duplicate(true)
	_title.text = "Gestalten · %s" % Outfits.item(id).name
	var slot_of: StringName = Outfits.item(id).slot
	_figure_outfit = gear_of.outfit.duplicate()
	_figure_outfit[slot_of] = id
	# Was das Stück verdecken würde, legt die Figur solange ab.
	if slot_of==&"shirt":
		_figure_outfit[&"vest"] = &""
	if slot_of in [&"eyewear",&"mask"]:
		_figure_outfit[&"headwear"] = &""
	_figure_dyes = gear_of.dyes.duplicate(true)
	_figure = preload("res://crew_model.gd").new()
	_stage.add_child(_figure)
	_figure.build(player.jacket_color,false,"",player.appearance)
	_figure.set_masked(slot_of==&"mask")
	_dress_figure()
	var focus := AABB()
	for entry in _entries:
		if entry.garment:
			var box: AABB = entry.node.global_transform*(entry.node.mesh as Mesh).get_aabb()
			focus = box if focus.size==Vector3.ZERO else focus.merge(box)
	_begin(_figure,Vector2(PI*1.12,0.10),CLOTH_SCOPES,focus)


func _dress_figure() -> void:
	_figure_dyes[Coat.key(cloth)] = job
	_figure.set_outfit(_figure_outfit,_figure_dyes)
	var slot_of: StringName = Outfits.item(cloth).slot
	_entries.clear()
	_keys.clear()
	_solid.clear()
	var mine := {}
	for part in Coat.parts(_figure,slot_of):
		mine[part.node] = part
		for place: int in part.places:
			var piece: int = part.places[place]
			if piece not in _keys:
				_keys.append(piece)
				_names[piece] = Coat.piece_name(slot_of,piece)
				var base: Color = Outfits.color(cloth,_figure_dyes)
				if part.single and (part.node as MeshInstance3D).material_override is StandardMaterial3D:
					base = (part.node.material_override as StandardMaterial3D).albedo_color
				elif part.single and part.node.has_meta("char_source"):
					base = (part.node.get_meta("char_source") as StandardMaterial3D).albedo_color
				elif slot_of==&"shoes" and piece==2:
					base = Color(Outfits.item(cloth).get("sole","#d2c8a9"))
				_stock[piece] = Color(base,1.0)
	_keys.sort()
	for node: MeshInstance3D in _figure.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not node.mesh:
			continue
		if not mine.has(node):
			_entries.append({"node":node,"key":-1,"rest":Transform3D.IDENTITY,"garment":false})
		elif mine[node].single:
			_entries.append({"node":node,"key":mine[node].places[0],"rest":mine[node].rest,"garment":true})
		else:
			# Farbplatz je Fläche, wie bei der Karosserie.
			var arrays: Array = node.mesh.surface_get_arrays(0)
			var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var corners: Variant = arrays[Mesh.ARRAY_INDEX]
			var zones := PackedInt32Array()
			for face in (corners.size() if corners else tints.size())/3:
				zones.append(int(mine[node].places.get(int(tints[corners[face*3] if corners else face*3].r*255.0+0.5),-1)))
			_entries.append({"node":node,"key":-2,"zones":zones,"rest":mine[node].rest,"garment":true})


func _car_stock(zone: int) -> Color:
	var kept: Dictionary = car.paint_job
	car.paint_job = {}
	var result: Color = car.zone_color(zone)
	car.paint_job = kept
	return result


func _copy_car(node: Node3D, pose: Transform3D, stand: Node3D) -> void:
	if node is MeshInstance3D and node.mesh and not node.has_meta("vehicle_distance_model") and not node.mesh is ImmediateMesh:
		var copy := MeshInstance3D.new()
		copy.mesh = node.mesh
		copy.material_override = node.material_override
		stand.add_child(copy)
		copy.transform = pose
		var entry := {"node":copy,"key":car.paint_zone(node),"src":node,"rest":node.get_meta("coat_rest",pose)}
		if node==car._civilian_shell:
			entry.key = -2
			entry.zones = car.CivilianBody.shape(car.civilian_style).zones
		_entries.append(entry)
	for child in node.get_children():
		if child is Node3D and (child as Node3D).visible and child not in [car._damage_fx,car._driver_hands,car._driver_arms,car._driver_figure]:
			_copy_car(child,pose*child.transform,stand)


func _begin(stand: Node3D, look: Vector2, scopes: Array, focus := AABB()) -> void:
	var box := focus if focus.size!=Vector3.ZERO else Pictures.measure(stand)
	stand.position = -box.get_center()
	_unit = 0.42 if is_instance_valid(car) else 0.035 if weapon!=&"" else clampf(box.size.length()*0.16,0.018,0.11)
	sticker = -1
	stamp = -1
	_turn = look
	var half := tan(deg_to_rad(_camera.fov*0.5))
	var screen := get_viewport_rect().size
	_fit = maxf(box.size.length()*0.5/sin(deg_to_rad(_camera.fov*0.5))*0.92,maxf(box.size.x,box.size.z)*0.5/(half*(screen.x/screen.y)*maxf(0.42,(screen.x-560.0)/screen.x)))
	if cloth!=&"":
		_fit *= 1.35
	_zoom = 1.3
	_zoom_goal = 1.0
	_scopes.clear()
	for caption: String in scopes:
		_scopes.add_item(caption)
	scope = 0
	tuning = false
	_mixer.show()
	_shelf.hide()
	_fill_list()
	_recolor()
	select(_keys[0] if not _keys.is_empty() else 0)
	show_layer(0)
	_place()


func _dot(tint: Color) -> Texture2D:
	var image := Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
	image.fill(tint)
	return ImageTexture.create_from_image(image)


func _clear() -> void:
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_glows.clear()
	_roots.clear()
	cloth = &""
	_figure = null
	_entries.clear()
	_names.clear()
	_groups.clear()
	_stock.clear()
	_keys.clear()
	_solid.clear()
	car = null
	weapon = &""
	gear = null
	mods = {}
	_mods_start = {}
	_tabs.hide()


## Fenster zu, ohne zu bezahlen: Der Wagen sieht wieder aus wie vorher.
func leave() -> void:
	if is_instance_valid(car) and car.paint_job!=_start:
		car.set_paint_job(_start)
	if is_instance_valid(car) and car.mods!=_mods_start:
		car.set_mods(_mods_start)
	_clear()


func _finish() -> void:
	var result := job.duplicate(true)
	if cloth!=&"":
		_finish_cloth(result)
		return
	if is_instance_valid(car):
		car.set_paint_job(_start)
		car.set_mods(_mods_start)
	finished.emit(result)


# ---------------------------------------------------------------- Farbe

func color_of(key: int) -> Color:
	return job.get(key,_stock.get(key,Color.WHITE))


## Farbe, die der Mischer gerade bearbeitet: das Teil oder sein Muster.
func _mixed() -> Color:
	if layer==1:
		var look: Array = job.get(Kit.PATTERN+selected,[])
		return look[3] if not look.is_empty() else _ink
	return color_of(selected)


var _ink := Color("#f0c23a")


func show_layer(value: int) -> void:
	layer = value
	stamp = -1
	for i in 3:
		_layers[i].disabled = i==layer
	_color_box.visible = layer<2
	_pattern_box.visible = layer==1
	_sticker_box.visible = layer==2
	_scopes.visible = layer<2
	_fill_layer()


## Regler und Rahmen passend zum gewählten Teil.
func _fill_layer() -> void:
	_picked.text = str(_names.get(selected,"")) if layer<2 else "Motiv wählen, dann auf das Modell klicken"
	if layer==2:
		_fill_stickers()
		return
	_show_color(_mixed(),true)
	if layer==1:
		var look: Array = job.get(Kit.PATTERN+selected,[])
		_filling = true
		_size.value = log(float(look[1])/_unit) if not look.is_empty() else 0.0
		_angle.value = rad_to_deg(float(look[2])) if not look.is_empty() else 0.0
		_filling = false
		_show_swatches()


func _show_swatches() -> void:
	var look: Array = job.get(Kit.PATTERN+selected,[])
	var kind: int = look[0] if not look.is_empty() else 0
	for i in _swatches.size():
		_swatches[i].modulate = Color.WHITE if i==kind else Color(1,1,1,0.62)
		var skin: ShaderMaterial = _swatches[i].get_child(0).material
		skin.set_shader_parameter("base",color_of(selected))
		skin.set_shader_parameter("ink",_mixed())


func choose_pattern(kind: int) -> void:
	for key in targets():
		if kind==0:
			job.erase(Kit.PATTERN+key)
			continue
		var look: Array = job.get(Kit.PATTERN+key,[kind,_unit*(8.0 if kind==15 else 1.0),0.0,_mixed()]).duplicate()
		look[0] = kind
		job[Kit.PATTERN+key] = look
	_dirty = true
	_fill_layer()


func _change_pattern(field: int, value: Variant) -> void:
	for key in targets():
		if job.has(Kit.PATTERN+key):
			var look: Array = job[Kit.PATTERN+key].duplicate()
			look[field] = value
			job[Kit.PATTERN+key] = look
	_dirty = true


# ---------------------------------------------------------------- Aufkleber

func _fill_stickers() -> void:
	for i in _motifs.get_child_count():
		(_motifs.get_child(i) as Button).modulate = Color(1.0,1.0,1.0) if stamp in [-1,i] else Color(1,1,1,0.4)
	for child in _prints.get_children():
		_prints.remove_child(child)
		child.queue_free()
	var list := Kit.stickers(job)
	_label(_prints,13,DIM).text = "Aufgeklebt: %d von %d" % [list.size(),Kit.MOST]
	for key: int in list:
		var row := HBoxContainer.new()
		_prints.add_child(row)
		var name_of := _button(row,Kit.STICKERS[job[key][0]],func():
			sticker = key
			stamp = -1
			_fill_stickers())
		name_of.size_flags_horizontal = SIZE_EXPAND_FILL
		name_of.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_of.disabled = key==sticker
		_button(row,"✕",func():
			job.erase(key)
			sticker = -1
			_dirty = true
			_fill_stickers())
	var held: bool = job.has(sticker)
	_print_size.get_parent().visible = held
	_print_angle.get_parent().visible = held
	if held:
		_picked.text = "%s: Klick auf das Modell verschiebt ihn" % Kit.STICKERS[job[sticker][0]]
		_filling = true
		_print_size.value = log(float(job[sticker][3])/(_unit*1.4))
		_print_angle.value = rad_to_deg(float(job[sticker][4]))
		_filling = false
	else:
		_picked.text = "Motiv wählen, dann auf das Modell klicken" if stamp<0 else "%s: jetzt auf das Modell klicken" % Kit.STICKERS[stamp]


func _change_sticker(field: int, value: Variant) -> void:
	if job.has(sticker):
		var print: Array = job[sticker].duplicate()
		print[field] = value
		job[sticker] = print
		_dirty = true


## Klick im Aufkleber-Modus: neues Motiv aufkleben oder das gewählte versetzen.
func stick(at: Vector2) -> bool:
	var hit := _aim(at)
	if hit.is_empty() or int(hit.key)<0:
		return false
	var rest: Transform3D = hit.entry.rest
	var spot: Vector3 = rest*(hit.at as Vector3)
	var out: Vector3 = (rest.basis.inverse().transposed()*(hit.normal as Vector3)).normalized()
	if stamp>=0:
		for n in Kit.MOST:
			if not job.has(Kit.STICKER+n):
				job[Kit.STICKER+n] = [stamp,spot,out,_unit*1.4,0.0,-1]
				sticker = Kit.STICKER+n
				stamp = -1
				_dirty = true
				_fill_stickers()
				return true
		return false
	if not job.has(sticker):
		return false
	var print: Array = job[sticker].duplicate()
	print[1] = spot
	print[2] = out
	job[sticker] = print
	_dirty = true
	return true


## Hat jedes Teil dieselbe Farbe und sonst nichts, reicht die Grundfarbe; der Stoff bleibt dann sichtbar.
func _finish_cloth(result: Dictionary) -> void:
	var id := StringName(String(cloth))
	var base := str(_figure_dyes.get(cloth,""))
	var main := _keys.filter(func(key): return not (Coat.NAMES.has(Outfits.item(cloth).slot) and key==Coat.NAMES[Outfits.item(cloth).slot].size()-1 and Outfits.item(cloth).slot in [&"shirt",&"shoes"]))
	if not main.is_empty() and main.all(func(key): return result.has(key) and result[key]==result[main[0]]):
		base = (result[main[0]] as Color).to_html(false)
		for key in main:
			result.erase(key)
	styled.emit(id,base,result)


func select(key: int) -> void:
	if key not in _keys:
		return
	selected = key
	_fill_layer()
	_show_glow()


## Alle Teile, die mit der gewählten Reichweite gefärbt werden.
func targets() -> Array[int]:
	var result: Array[int] = [selected]
	if is_instance_valid(car):
		match scope:
			1:
				if MIRROR.has(selected) and MIRROR[selected] in _keys:
					result.append(MIRROR[selected])
			2: result.assign(_keys.filter(func(key): return key in Kit.BODY))
			3: result.assign(_keys.filter(func(key): return key!=Kit.Zone.GLASS))
	elif cloth!=&"":
		if scope==1:
			result.assign(_keys)
	else:
		match scope:
			1: result.assign(_keys.filter(func(key): return _stock[key]==_stock[selected]))
			2: result.assign(_keys.filter(func(key): return _groups[key]==_groups[selected]))
			3: result.assign(_keys)
	return result


func choose(tint: Color) -> void:
	tint = Color8(tint.r8,tint.g8,tint.b8)
	_mix(tint)
	_show_color(tint,true)


func _mix(tint: Color) -> void:
	if layer==1:
		_ink = tint
		_change_pattern(3,tint)
	else:
		for key in targets():
			job[key] = tint
	_dirty = true


func reset_selected() -> void:
	for key in targets():
		if layer!=1:
			job.erase(key)
		job.erase(Kit.PATTERN+key)
	_fill_layer()
	_dirty = true


func reset_all() -> void:
	job.clear()
	sticker = -1
	if cloth!=&"":
		_figure_dyes.erase(cloth)
		_dress_figure()
	_fill_layer()
	_dirty = true


func _show_color(tint: Color, write_code: bool) -> void:
	_filling = true
	for i in 3:
		_sliders[i].value = [tint.r8,tint.g8,tint.b8][i]
		_numbers[i].text = str([tint.r8,tint.g8,tint.b8][i])
	if write_code:
		_hex.text = "#"+tint.to_html(false)
	_hex.remove_theme_color_override("font_color")
	_chip.color = Color(tint,1.0)
	_filling = false


func _slid(_value: float) -> void:
	if not _filling:
		choose(Color8(int(_sliders[0].value),int(_sliders[1].value),int(_sliders[2].value)))


func _typed(text: String) -> void:
	var tint: Variant = Kit.hex(text)
	if tint==null:
		_hex.add_theme_color_override("font_color",Color("#ff8f86"))
		return
	if text.strip_edges().trim_prefix("#").length()==6:
		_mix(tint)
		_show_color(tint,false)


func _import(text: String) -> void:
	var tint: Variant = Kit.hex(text)
	if tint!=null:
		choose(tint)
	else:
		_hex.text = text.left(9)
		_hex.add_theme_color_override("font_color",Color("#ff8f86"))


func _recolor() -> void:
	_dirty = false
	if is_instance_valid(car):
		car.set_paint_job(job)
		for entry in _entries:
			if is_instance_valid(entry.src):
				entry.node.mesh = entry.src.mesh
				entry.node.material_override = entry.src.material_override
				entry.node.material_overlay = entry.src.material_overlay
	elif cloth!=&"":
		if is_instance_valid(_figure):
			_figure_dyes[Coat.key(cloth)] = job
			Coat.apply(_figure,_figure_outfit,_figure_dyes)
	else:
		for entry in _entries:
			entry.node.material_override = Kit.tint(entry.base,job[entry.key]) if job.has(entry.key) else entry.base
		for root in _roots:
			Kit.dress(root,job)
	if layer==1:
		_show_swatches()
	for row: Control in _list.get_children():
		if not row is Button:
			continue
		var tint := color_of(row.get_meta("key"))
		if row.get_meta("tint",Color.TRANSPARENT)!=tint:
			row.set_meta("tint",tint)
			row.icon = _dot(Color(tint,1.0))
	var cost := total()
	_done.text = "Fertig · $%d" % cost if cost>0 else "Fertig"


# ---------------------------------------------------------------- Ansicht

func _show_glow() -> void:
	if tuning:
		return
	for old in _glows:
		if is_instance_valid(old):
			old.queue_free()
	_glows.clear()
	for entry in _entries:
		if entry.key==selected:
			_shine(entry.node,entry.node.mesh)
		elif entry.key==-2 and selected in entry.zones:
			# Nur die Flächen dieses Bereichs aufleuchten lassen.
			var arrays: Array = entry.node.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var order: Variant = arrays[Mesh.ARRAY_INDEX]
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for face in entry.zones.size():
				if entry.zones[face]==selected:
					for corner in 3:
						var index: int = order[face*3+corner] if order else face*3+corner
						tool.set_normal(normals[index])
						tool.add_vertex(points[index])
			_shine(entry.node,tool.commit())
	_glow_left = 0.9


func _shine(node: Node3D, mesh: Mesh) -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = mesh
	glow.material_override = _glow_skin
	node.add_child(glow)
	_glows.append(glow)


func _place() -> void:
	var turned := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(turned,turned.z*_fit*_zoom)


func _process(delta: float) -> void:
	if not visible:
		return
	if _entries.is_empty():
		return
	if weapon==&"" and cloth==&"" and not is_instance_valid(car):
		closed.emit()
		return
	if _dirty:
		_recolor()
	_zoom = lerpf(_zoom,_zoom_goal,1.0-exp(-9.0*delta))
	_glow_left = maxf(0.0,_glow_left-delta)
	_glow_skin.albedo_color = Color(INK,0.55*absf(sin(_glow_left*7.0))*minf(1.0,_glow_left*2.0))
	_place()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				_moved = 0.0
				_hex.release_focus()
			elif _drag and _moved<6.0:
				if layer==2 and not tuning:
					stick(event.position)
				else:
					pick(event.position)
			_drag = event.pressed
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
			_zoom_goal = clampf(_zoom_goal-0.12,0.35,1.6)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_goal = clampf(_zoom_goal+0.12,0.35,1.6)
	elif event is InputEventMouseMotion and _drag:
		_moved += event.relative.length()
		_turn.x -= event.relative.x*0.008
		_turn.y = clampf(_turn.y+event.relative.y*0.008,-1.45,1.45)
	accept_event()


## Teil unter dem Mauszeiger wählen.
func pick(at: Vector2) -> int:
	var hit := _aim(at)
	var found: int = hit.get("key",-1)
	if found>=0 and not tuning:
		select(found)
	return found


## Vorderstes Teil unter der Maus: {key, entry, at, normal}, Ort und Richtung im Raum des Teils.
func _aim(at: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(at)
	var direction := _camera.project_ray_normal(at)
	var nearest := INF
	var found := {}
	for entry in _entries:
		var node: MeshInstance3D = entry.node
		if not is_instance_valid(node):
			continue
		var into := node.global_transform.affine_inverse()
		var solid: TriangleMesh = _solid.get(node)
		if not solid:
			solid = node.mesh.generate_triangle_mesh()
			_solid[node] = solid
		if not solid:
			continue
		var hit := solid.intersect_ray(into*from,(into.basis*direction).normalized())
		if hit.is_empty():
			continue
		var distance := from.distance_to(node.global_transform*hit.position)
		var key: int = entry.zones[hit.face_index] if entry.key==-2 else entry.key
		if distance<nearest and (key>=0 or cloth!=&""):
			nearest = distance
			var out: Vector3 = hit.normal
			found = {"key":key,"entry":entry,"at":hit.position,"normal":out if out.dot(into.basis*direction)<0.0 else -out}
	return found
