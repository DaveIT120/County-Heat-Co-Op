extends Control
## Lackierwerkstatt für Autos und Waffen: Modell groß vor unscharfem Hintergrund wie beim Ansehen im Inventar.
## Links die Teile, rechts der Farbmischer mit Rot, Grün, Blau, Hexcode und Palette. Ein Klick auf das Modell
## wählt das Teil. Jede Änderung ist sofort zu sehen, bezahlt wird beim Fertigwerden.

signal finished(job: Dictionary)
signal closed

const Kit := preload("res://paint_kit.gd")
const Pictures := preload("res://item_pictures.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Weapons := preload("res://weapon_models.gd")
const BLUR := preload("res://customize_blur.gdshader")
const INK := Color("#b9f2c6")
const DIM := Color("#7fae8c")
const CAR_SCOPES := ["Nur dieser Bereich","Links und rechts","Ganze Karosserie","Alles"]
const GUN_SCOPES := ["Nur dieses Teil","Gleiches Material","Ganze Baugruppe","Ganze Waffe"]
const MIRROR := {4:5,5:4,6:7,7:6,8:9,9:8}

var car: Node3D
var weapon: StringName
var price := 0
var job := {}
var selected := 0
var scope := 0
var _start := {}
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
var _glow: MeshInstance3D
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
	_panel(true,272).add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",7)
	scroll.add_child(column)
	_picked = _label(column,18,INK)
	_picked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picked.custom_minimum_size.x = 230
	_scopes = OptionButton.new()
	_scopes.item_selected.connect(func(index: int): scope = index)
	column.add_child(_scopes)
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
	_button(column,"Dieses Teil zurücksetzen",reset_selected)
	_button(column,"Standardfarben",reset_all)
	_done = _button(column,"",_finish)
	_done.add_theme_color_override("font_color",Color("#ffd75e"))
	_button(column,"Abbrechen",func(): closed.emit())


func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


# ---------------------------------------------------------------- Öffnen

func open_car(vehicle: Node3D, cost: int) -> void:
	_clear()
	car = vehicle
	price = cost
	_start = car.paint_job.duplicate()
	job = _start.duplicate()
	_title.text = "Lackierung · %s" % preload("res://citizen_car.gd").MODEL_NAMES.get(car.civilian_style,"Limousine")
	var stand := Node3D.new()
	_stage.add_child(stand)
	_copy_car(car,Transform3D.IDENTITY,stand)
	for zone in Kit.ZONES.size():
		if _entries.any(func(entry): return entry.key==zone or entry.key==-2 and zone in entry.zones):
			_keys.append(zone)
			_names[zone] = Kit.ZONES[zone]
			_stock[zone] = _car_stock(zone)
	_begin(stand,Vector2(PI*1.18,0.30),CAR_SCOPES)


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
		var pieces := Kit.pieces(root)
		for index in pieces.size():
			var part := pieces[index]
			if not part.is_visible_in_tree():
				continue
			_entries.append({"node":part,"key":index,"base":part.material_override})
			if root==model.root:
				var group: String = Weapons.piece_name(model,part)
				count[group] = int(count.get(group,0))+1
				_keys.append(index)
				_names[index] = "%s %d" % [group,count[group]]
				_groups[index] = group
				_stock[index] = Color((part.material_override as StandardMaterial3D).albedo_color,1.0)
	_begin(stand,Pictures.angle(AABB(Vector3.ZERO,Vector3.ONE),id),GUN_SCOPES)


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
		var entry := {"node":copy,"key":car.paint_zone(node),"src":node}
		if node==car._civilian_shell:
			entry.key = -2
			entry.zones = car.CivilianBody.shape(car.civilian_style).zones
		_entries.append(entry)
	for child in node.get_children():
		if child is Node3D and (child as Node3D).visible and child not in [car._damage_fx,car._driver_hands,car._driver_arms,car._driver_figure]:
			_copy_car(child,pose*child.transform,stand)


func _begin(stand: Node3D, look: Vector2, scopes: Array) -> void:
	var box := Pictures.measure(stand)
	stand.position = -box.get_center()
	_turn = look
	var half := tan(deg_to_rad(_camera.fov*0.5))
	var screen := get_viewport_rect().size
	_fit = maxf(box.size.length()*0.5/sin(deg_to_rad(_camera.fov*0.5))*0.92,maxf(box.size.x,box.size.z)*0.5/(half*(screen.x/screen.y)*maxf(0.42,(screen.x-560.0)/screen.x)))
	_zoom = 1.3
	_zoom_goal = 1.0
	_scopes.clear()
	for caption: String in scopes:
		_scopes.add_item(caption)
	scope = 0
	for key in _keys:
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
	_recolor()
	select(_keys[0] if not _keys.is_empty() else 0)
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
	_glow = null
	_entries.clear()
	_names.clear()
	_groups.clear()
	_stock.clear()
	_keys.clear()
	_solid.clear()
	car = null
	weapon = &""


## Fenster zu, ohne zu bezahlen: Der Wagen sieht wieder aus wie vorher.
func leave() -> void:
	if is_instance_valid(car) and car.paint_job!=_start:
		car.set_paint_job(_start)
	_clear()


func _finish() -> void:
	var result := job.duplicate()
	if is_instance_valid(car):
		car.set_paint_job(_start)
	finished.emit(result)


# ---------------------------------------------------------------- Farbe

func color_of(key: int) -> Color:
	return job.get(key,_stock.get(key,Color.WHITE))


func select(key: int) -> void:
	if key not in _keys:
		return
	selected = key
	_picked.text = _names[key]
	_show_color(color_of(key),true)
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
	else:
		match scope:
			1: result.assign(_keys.filter(func(key): return _stock[key]==_stock[selected]))
			2: result.assign(_keys.filter(func(key): return _groups[key]==_groups[selected]))
			3: result.assign(_keys)
	return result


func choose(tint: Color) -> void:
	tint = Color8(tint.r8,tint.g8,tint.b8)
	for key in targets():
		job[key] = tint
	_show_color(tint,true)
	_dirty = true


func reset_selected() -> void:
	for key in targets():
		job.erase(key)
	_show_color(color_of(selected),true)
	_dirty = true


func reset_all() -> void:
	job.clear()
	_show_color(color_of(selected),true)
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
		for key in targets():
			job[key] = tint
		_show_color(tint,false)
		_dirty = true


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
	else:
		for entry in _entries:
			entry.node.material_override = Kit.tint(entry.base,job[entry.key]) if job.has(entry.key) else entry.base
	for row: Button in _list.get_children():
		var tint := color_of(row.get_meta("key"))
		if row.get_meta("tint",Color.TRANSPARENT)!=tint:
			row.set_meta("tint",tint)
			row.icon = _dot(Color(tint,1.0))
	var changed := job!=_start
	_done.text = "Fertig · $%d" % price if changed else "Fertig"


# ---------------------------------------------------------------- Ansicht

func _show_glow() -> void:
	if is_instance_valid(_glow):
		_glow.queue_free()
	_glow = null
	for entry in _entries:
		entry.node.material_overlay = null
		if entry.key==selected:
			entry.node.material_overlay = _glow_skin
		elif entry.key==-2 and selected in entry.zones:
			# Nur die Flächen dieses Bereichs aufleuchten lassen.
			var points: PackedVector3Array = entry.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = entry.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for face in entry.zones.size():
				if entry.zones[face]==selected:
					for corner in 3:
						tool.set_normal(normals[face*3+corner])
						tool.add_vertex(points[face*3+corner])
			_glow = MeshInstance3D.new()
			_glow.mesh = tool.commit()
			_glow.material_override = _glow_skin
			entry.node.add_child(_glow)
	_glow_left = 0.9


func _place() -> void:
	var turned := Basis.from_euler(Vector3(-_turn.y,_turn.x,0))
	_camera.transform = Transform3D(turned,turned.z*_fit*_zoom)


func _process(delta: float) -> void:
	if not visible:
		return
	if _entries.is_empty():
		return
	if weapon==&"" and not is_instance_valid(car):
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
	var from := _camera.project_ray_origin(at)
	var direction := _camera.project_ray_normal(at)
	var nearest := INF
	var found := -1
	for entry in _entries:
		var node: MeshInstance3D = entry.node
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
		if distance<nearest and key>=0:
			nearest = distance
			found = key
	if found>=0:
		select(found)
	return found
