extends CanvasLayer
## Bauen auf dem eigenen Grundstück: freie Kamera, Fadenkreuz, Werkzeuge auf den Zahlentasten und ein Katalog auf Tab.
## Rechnet alles am eigenen Rechner aus und schickt nur fertige Änderungen an plots.gd.

const Parts := preload("res://plot_parts.gd")
const Kits := preload("res://plot_kits.gd")
const Paint := preload("res://paint_kit.gd")
const Sounds := preload("res://field_audio.gd")
const TOOLS := [["build","Bauen"],["paint","Malen"],["stick","Aufkleber"],["move","Versetzen"],["copy","Kopieren"],["dig","Graben"],["cut","Abreißen"]]
const GRIDS := [0.5,0.25,1.0,0.0]
const REACH := 90.0
const EXTRA := {"room":["Raum (4 Wände)",0],"cellar":["Keller mit Decke",2]}
const GOLD := Color("#e8cf8f")

var plots: Node3D
var world: Node3D
var key := ""
var site: Node3D
var tool := "build"
var kind := "wall"
var level := 0
var grid := 0.5
var yaw := 0.0
var lift := 0.0
var depth := 7
var sizes := {}
var looks := {}
var brush: Array = [1,Color("#e8e0cf"),0,Color("#30353a"),1.0]
var sticker := [0,1.0,0.0]
var _start := Vector3.INF
var _ghost := {}
var _ghost_ok := false
var _aim := {}
var _held := {}
var _held_id := -1
var _stamp := {}
var _undo: Array = []
var _camera: Camera3D
var _view: MeshInstance3D
var _marker: MeshInstance3D
var _grid_view: MeshInstance3D
var _good: StandardMaterial3D
var _bad: StandardMaterial3D
var _shown := ""
var _turn := Vector2.ZERO
var _bar: Label
var _top: Label
var _tip: Label
var _cross: Label
var _tools: HBoxContainer
var _panel: PanelContainer
var _page: VBoxContainer
var _side: VBoxContainer
var _group := 0
var _note_time := 0.0
var _name: LineEdit
var _copies := 1
var _was_third := false


func setup(owner: Node3D) -> void:
	plots = owner
	world = owner.world
	layer = 9
	hide()


func active() -> bool:
	return key!=""


func enter(at: String) -> void:
	var player := _me()
	if active() or not player or not plots.may_build(multiplayer.get_unique_id(),at):
		return
	key = at
	site = plots.sites[at]
	_undo.clear()
	if not _camera:
		_make()
	show()
	_was_third = player.third_person
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.hud.hide()
	world.minimap.hide()
	world.hint.hide()
	_turn = Vector2(player.facing_heading(),-0.25)
	_camera.global_position = player.global_position+Vector3.UP*3.2
	_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	level = maxi(0,site.floor_for(player.global_position-Vector3.UP*0.7)) if site.to_local(player.global_position).y>-1.0 else -1
	_choose("build")


func leave() -> void:
	if not active():
		return
	key = ""
	hide()
	_panel.hide()
	_view.hide()
	_marker.hide()
	_grid_view.hide()
	_reset()
	var player := _me()
	if player:
		player.input_enabled = world._active_panel==null
		player.hud.show()
		player.camera.make_current()
		player._sync_cameras()
	world.minimap.visible = true
	world.hint.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _reset() -> void:
	_start = Vector3.INF
	_held = {}
	_held_id = -1
	_stamp = {}
	_shown = ""


func changed(at: String) -> void:
	if active() and at==key:
		_write()


func note(text: String) -> void:
	if active():
		_tip.text = text
		_note_time = 3.2
	else:
		var player := _me()
		if player and player.gear:
			player.gear.notice(text)


# ---------------------------------------------------------------- Aufbau der Oberfläche

func _make() -> void:
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.far = 1600.0
	_camera.near = 0.05
	plots.add_child(_camera)
	_good = _tint(Color(0.35,1.0,0.65,0.42))
	_bad = _tint(Color(1.0,0.32,0.26,0.45))
	_view = MeshInstance3D.new()
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plots.add_child(_view)
	_marker = MeshInstance3D.new()
	_marker.mesh = BoxMesh.new()
	_marker.material_override = _tint(Color(1.0,0.85,0.35,0.24))
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plots.add_child(_marker)
	_grid_view = MeshInstance3D.new()
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-12,13):
		for turned in [false,true]:
			for end in [-1.0,1.0]:
				for far in [false,true]:
					var at := Vector2(i,12.0*end if far else 0.0)
					lines.surface_set_color(Color(0.6,1.0,0.85,0.0 if far else (0.75 if i%2==0 else 0.35)*(1.0-absf(i)/12.0)))
					lines.surface_add_vertex(Vector3(at.y,0,at.x) if turned else Vector3(at.x,0,at.y))
	lines.surface_end()
	_grid_view.mesh = lines
	var ink := _tint(Color.WHITE)
	ink.vertex_color_use_as_albedo = true
	_grid_view.material_override = ink
	_grid_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plots.add_child(_grid_view)
	_top = _label(22,GOLD)
	_top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_top.offset_top = 14
	_cross = _label(24,Color.WHITE)
	_cross.text = "+"
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cross.grow_vertical = Control.GROW_DIRECTION_BOTH
	_tip = _label(19,Color("#ffe9b8"))
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.offset_top = 40
	_bar = _label(15,Color("#dfe8ea"))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -14
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation",6)
	add_child(_tools)
	_tools.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tools.offset_top = 50
	for i in TOOLS.size():
		var label := _label(15,Color.WHITE,_tools)
		label.text = "%d %s" % [i+1,TOOLS[i][1]]
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel",_plate(Color(0.05,0.08,0.09,0.95),16))
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(1000,590)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation",18)
	_panel.add_child(split)
	for i in 2:
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_stretch_ratio = 1.25 if i==0 else 1.0
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		split.add_child(scroll)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",7)
		scroll.add_child(column)
		if i==0:
			_page = column
		else:
			_side = column
	_panel.hide()


static func _tint(tint: Color) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = tint
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	return skin


static func _plate(tint: Color, margin: int) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = tint
	plate.set_corner_radius_all(6)
	plate.set_content_margin_all(margin)
	return plate


func _label(size_of: int, tint: Color, parent: Node = null) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",size_of)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else self).add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable, on := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 32
	button.pressed.connect(action)
	if on:
		button.add_theme_color_override("font_color",GOLD)
		button.add_theme_stylebox_override("normal",_plate(Color("#3b4a3f"),6))
	parent.add_child(button)
	return button


func _head(parent: Node, text: String) -> void:
	var label := _label(16,GOLD,parent)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_fill()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_shown = ""


func _fill() -> void:
	for column in [_page,_side]:
		for child in column.get_children():
			child.queue_free()
	_head(_page,"BAUTEILE")
	var tabs := HFlowContainer.new()
	_page.add_child(tabs)
	for i in Parts.GROUPS.size():
		_button(tabs,Parts.GROUPS[i],func(): _group = i; _fill(),i==_group)
	var list := HFlowContainer.new()
	list.add_theme_constant_override("h_separation",6)
	list.add_theme_constant_override("v_separation",6)
	_page.add_child(list)
	for id: String in EXTRA:
		if EXTRA[id][1]==_group:
			_button(list,EXTRA[id][0],_pick.bind(id),kind==id)
	if _group==1:
		for id: String in Parts.OPENINGS:
			_button(list,"%s · $%d" % [Parts.OPENINGS[id].name,Parts.OPENINGS[id].price],_pick.bind(id),kind==id)
	for id: String in Parts.KINDS:
		if Parts.KINDS[id].group==_group:
			_button(list,"%s · $%d%s" % [Parts.KINDS[id].name,int(Parts.KINDS[id].price),{"front":"/m²","top":"/m²","tall":"/m","long":"/m","bulk":"/m³"}.get(Parts.KINDS[id].unit,"")],_pick.bind(id),kind==id)
	_page.add_child(HSeparator.new())
	_head(_page,"FERTIGE BAUPLÄNE")
	var plans := HFlowContainer.new()
	_page.add_child(plans)
	for id: String in Kits.KITS:
		var row: Array = Kits.KITS[id]
		var small: bool = site.plot.size<int(row[2])
		var button := _button(plans,"%s · $%s" % [row[0],site._thousands(plan_cost(Kits.make(id,site.plot.size)))] if not small else "%s (ab %d m)" % [row[0],row[2]],_raise.bind(id))
		button.disabled = small
		button.tooltip_text = row[1]
	_head(_page,"DEINE BAUPLÄNE")
	var own := HFlowContainer.new()
	_page.add_child(own)
	for title in Kits.saved():
		_button(own,title,_grab_plan.bind(title))
	var row := HBoxContainer.new()
	_page.add_child(row)
	_name = LineEdit.new()
	_name.placeholder_text = "Name für das, was hier steht"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_name)
	_button(row,"Speichern",_store_plan)
	_page.add_child(HSeparator.new())
	_head(_page,"ALLES ZUSAMMEN")
	var acts := HFlowContainer.new()
	_page.add_child(acts)
	_button(acts,"Rückgängig (Z)",undo)
	_button(acts,"Diese Etage nach oben kopieren",_stack)
	var count := SpinBox.new()
	count.min_value = 1
	count.max_value = 50
	count.value = _copies
	count.suffix = "×"
	count.value_changed.connect(func(value: float): _copies = int(value))
	acts.add_child(count)
	_button(acts,"Alles abreißen",_wipe)
	var crew := CheckButton.new()
	crew.text = "Mitspieler dürfen hier bauen"
	crew.focus_mode = Control.FOCUS_NONE
	crew.button_pressed = plots.data[key].crew
	crew.disabled = not world.furniture.can_order(multiplayer.get_unique_id(),key)
	crew.toggled.connect(func(on: bool): plots.change(key,"crew",[on]))
	_page.add_child(crew)
	_button(_page,"Bauen beenden (Esc)",leave)
	_fill_side()


func _fill_side() -> void:
	if tool=="build" and (Parts.KINDS.has(kind) or Parts.OPENINGS.has(kind)):
		_head(_side,Parts.name_of(kind).to_upper())
		var size := size_of(kind)
		var row: Dictionary = Parts.KINDS.get(kind,{"low":Vector3(0.3,0.3,0),"high":Vector3(30,20,0),"mode":"hole"})
		var names := ["Breite","Höhe","Tiefe"]
		for i in 3:
			if row.mode=="line" and i==0 or row.mode=="area" and i!=1 or is_equal_approx(row.low[i],row.high[i]) or row.mode=="hole" and i==2:
				continue
			_number(names[i] if row.mode!="line" or i!=2 else "Dicke",size[i],row.low[i],minf(row.high[i],60.0 if kind!="elevator" else 192.0),func(value: float):
				var next := size_of(kind)
				next[i] = value
				sizes[kind] = next
				_shown = "")
		if kind=="elevator":
			_label(13,Color("#b9c6c9"),_side).text = "%d Etagen, je 3,2 m. Schneidet sich selbst durch jede Decke." % Parts.lift_stops(size.y)
	if tool=="stick" or tool=="paint":
		pass
	_head(_side,"OBERFLÄCHE")
	var stuff := HFlowContainer.new()
	_side.add_child(stuff)
	var look := _look()
	for i in Parts.MATERIALS.size():
		_button(stuff,Parts.MATERIALS[i],func(): _set_look(0,i),int(look[0])==i)
	_colors("Farbe",1)
	_head(_side,"MUSTER")
	var ways := HFlowContainer.new()
	_side.add_child(ways)
	for i in Paint.PATTERNS.size():
		_button(ways,Paint.PATTERNS[i],func(): _set_look(2,i),int(look[2])==i)
	if int(look[2])>0:
		_colors("Musterfarbe",3)
		_number("Größe",float(look[4]),0.05,8.0,func(value: float): _look()[4] = value; _shown = "")
	_head(_side,"AUFKLEBER")
	var prints := HFlowContainer.new()
	_side.add_child(prints)
	var sheet: Texture2D = load(Paint.SHEET)
	for i in Paint.STICKERS.size():
		var icon := AtlasTexture.new()
		icon.atlas = sheet
		icon.region = Rect2((i%6)*160,int(i/6)*160,160,160)
		var button := _button(prints,"",func(): sticker[0] = i; _choose("stick"); _toggle_panel(),tool=="stick" and int(sticker[0])==i)
		button.icon = icon
		button.expand_icon = true
		button.custom_minimum_size = Vector2(46,46)
		button.tooltip_text = Paint.STICKERS[i]


func _colors(caption: String, field: int) -> void:
	var row := HBoxContainer.new()
	_side.add_child(row)
	var label := _label(14,Color("#dfe8ea"),row)
	label.text = caption
	var mixer := ColorPickerButton.new()
	mixer.color = _look()[field]
	mixer.custom_minimum_size = Vector2(90,30)
	mixer.color_changed.connect(func(tint: Color): _look()[field] = Color(tint,1.0); _shown = "")
	row.add_child(mixer)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",3)
	flow.add_theme_constant_override("v_separation",3)
	_side.add_child(flow)
	for code: String in Paint.SWATCHES+["#e8e0cf","#c9b28c","#9a4f3a","#a77b52","#6f8c4d","#8d8a83"]:
		var dab := Button.new()
		dab.custom_minimum_size = Vector2(26,24)
		dab.focus_mode = Control.FOCUS_NONE
		var plate := _plate(Color(code),2)
		for state in ["normal","hover","pressed"]:
			dab.add_theme_stylebox_override(state,plate)
		dab.pressed.connect(func(): _set_look(field,Color(code)))
		flow.add_child(dab)


func _number(caption: String, value: float, low: float, high: float, action: Callable) -> void:
	var row := HBoxContainer.new()
	_side.add_child(row)
	var label := _label(14,Color("#dfe8ea"),row)
	label.text = caption
	label.custom_minimum_size.x = 64
	var slide := HSlider.new()
	slide.min_value = low
	slide.max_value = high
	slide.step = 0.05
	slide.value = value
	slide.exp_edit = low>0.0
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slide)
	var shown := SpinBox.new()
	shown.min_value = low
	shown.max_value = high
	shown.step = 0.05
	shown.value = value
	shown.suffix = "m"
	row.add_child(shown)
	slide.value_changed.connect(func(next: float): shown.set_value_no_signal(next); action.call(next))
	shown.value_changed.connect(func(next: float): slide.set_value_no_signal(next); action.call(next))


func _pick(id: String) -> void:
	kind = id
	_choose("build")
	if _panel.visible:
		_toggle_panel()


func _choose(next: String) -> void:
	tool = next
	_reset()
	for i in TOOLS.size():
		_tools.get_child(i).add_theme_color_override("font_color",GOLD if TOOLS[i][0]==tool else Color("#9fb0b5"))
	_write()


## Beim Bauen gilt die Oberfläche des Bauteils, sonst der Pinsel.
func _look() -> Array:
	if tool!="build" or not Parts.KINDS.has(kind):
		return brush
	if not looks.has(kind):
		looks[kind] = Parts.look_of(kind)
	return looks[kind]


func _set_look(field: int, value: Variant) -> void:
	_look()[field] = value
	_shown = ""
	for child in _side.get_children():
		child.queue_free()
	_fill_side()


func size_of(id: String) -> Vector3:
	if sizes.has(id):
		return sizes[id]
	if Parts.OPENINGS.has(id):
		return Vector3(Parts.OPENINGS[id].size.x,Parts.OPENINGS[id].size.y,0)
	return Parts.KINDS[id].size if Parts.KINDS.has(id) else Vector3(4,3.0,0.2)


# ---------------------------------------------------------------- Eingaben

func handle(event: InputEvent) -> bool:
	if not active():
		return false
	if event is InputEventMouseMotion:
		if not _panel.visible:
			_turn.x -= event.relative.x*0.0026
			_turn.y = clampf(_turn.y-event.relative.y*0.0026,-1.55,1.55)
		return true
	if _panel.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode in [KEY_TAB,KEY_ESCAPE]) or event.is_action_pressed("pause_menu"):
			_toggle_panel()
			return true
		return event is InputEventKey
	if event is InputEventMouseButton:
		if event.pressed:
			var way := 1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else 0
			if way!=0:
				_wheel(way,event.shift_pressed,event.ctrl_pressed)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				click(event.shift_pressed)
			elif event.button_index==MOUSE_BUTTON_RIGHT:
				_back()
		return true
	if event.is_action_pressed("pause_menu"):
		if not _back():
			leave()
		return true
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_TAB:
				if not event.echo:
					_toggle_panel()
			KEY_R: yaw = wrapf(yaw+(-1 if event.shift_pressed else 1)*(PI/2 if tool=="copy" else PI/12.0),-PI,PI)
			KEY_G:
				grid = GRIDS[(GRIDS.find(grid)+1)%GRIDS.size()]
			KEY_E,KEY_PAGEUP:
				level = mini(level+1,60)
				lift = 0.0
			KEY_Q,KEY_PAGEDOWN:
				level = maxi(level-1,-4)
				lift = 0.0
			KEY_UP: lift += 0.1
			KEY_DOWN: lift -= 0.1
			KEY_Z: undo()
			KEY_F: _pipette()
			KEY_X: _choose("cut")
			_:
				if event.keycode>=KEY_1 and event.keycode<KEY_1+TOOLS.size():
					_choose(TOOLS[event.keycode-KEY_1][0])
		_write()
	return true


func _wheel(way: int, wide: bool, deep: bool) -> void:
	if tool=="dig":
		depth = clampi(depth+way,0,28)
	elif tool=="stick":
		if wide:
			sticker[2] = wrapf(sticker[2]+way*PI/12.0,-PI,PI)
		else:
			sticker[1] = clampf(sticker[1]*(1.12 if way>0 else 0.89),0.1,12.0)
	elif tool=="copy":
		yaw = wrapf(yaw+way*PI*0.5,-PI,PI)
	elif tool=="build" and (Parts.KINDS.has(kind) or Parts.OPENINGS.has(kind)):
		var size := size_of(kind)
		var row: Dictionary = Parts.KINDS.get(kind,{"mode":"hole","low":Vector3(0.3,0.3,0),"high":Vector3(30,20,0)})
		var field := 2 if deep else 0 if wide else 1
		if row.mode=="spot" and not wide and not deep:
			yaw = wrapf(yaw+way*PI/12.0,-PI,PI)
		else:
			var step := Parts.LEVEL if kind=="elevator" and field==1 else 0.05 if size[field]<0.5 else 0.1 if size[field]<4.0 else 0.5
			size[field] = clampf(snappedf(size[field]+way*step,0.05 if kind!="elevator" else 0.1),row.low[field],row.high[field])
			sizes[kind] = size
	elif tool=="move":
		yaw = wrapf(yaw+way*PI/12.0,-PI,PI)
	_write()


## true: Es gab etwas abzubrechen.
func _back() -> bool:
	if _start.is_finite() or not _held.is_empty() or not _stamp.is_empty():
		_reset()
		_write()
		return true
	return false


func click(whole := false) -> void:
	match tool:
		"build": _click_build()
		"paint": _click_paint(whole)
		"stick": _click_stick()
		"move": _click_move()
		"copy": _click_copy()
		"dig": _click_dig()
		"cut": _click_cut()
	_write()


# ---------------------------------------------------------------- Zielen

func _process(delta: float) -> void:
	if not active():
		return
	var player := _me()
	if not player or player.health<=0 or not world.in_game or world._active_panel!=null or not plots.may_build(multiplayer.get_unique_id(),key):
		leave()
		return
	_camera.basis = Basis.from_euler(Vector3(_turn.y,_turn.x,0))
	if not _panel.visible:
		var pace := 9.0*(3.2 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		var way := Vector3(Input.get_axis("move_left","move_right"),0,Input.get_axis("move_forward","move_back"))
		var rise := float(Input.is_key_pressed(KEY_SPACE))-float(Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL))
		var push := _camera.basis*way+Vector3.UP*rise
		_camera.global_position += push.limit_length(1.0)*pace*delta
		var local: Vector3 = site.to_local(_camera.global_position)
		var most: float = site.half+45.0
		local = Vector3(clampf(local.x,-most,most),clampf(local.y,-13.8,215.0),clampf(local.z,-most,most))
		_camera.global_position = site.to_global(local)
	_note_time -= delta
	_look_at_things()
	if _note_time<=0.0:
		_tip.text = _hint()


func plane_y() -> float:
	return Kits.level_y(level)+lift


## Punkt am Fadenkreuz: auf der Arbeitsebene, auf Gebautem oder auf dem Boden.
func _look_at_things() -> void:
	var from := _camera.global_position
	var ahead := -_camera.global_basis.z
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+ahead*REACH,1,[_me().get_rid()]))
	_aim = {"id":site.part_hit(hit),"hit":hit}
	if not hit.is_empty():
		_aim.local = site.to_local(hit.position)
		_aim.normal = site.global_basis.inverse()*hit.normal
	var a: Vector3 = site.to_local(from)
	var b: Vector3 = site.global_basis.inverse()*ahead
	var y := plane_y()
	_aim.plane = Vector3.INF
	if absf(b.y)>0.01 and (y-a.y)/b.y>0.0:
		var reach := minf((y-a.y)/b.y,REACH)
		_aim.plane = a+b*reach
		_aim.plane.y = y
	_grid_view.visible = _aim.plane.is_finite() and grid>0.0 and tool in ["build","copy","move"]
	if _grid_view.visible:
		var middle := _snap(_aim.plane)
		_grid_view.global_transform = Transform3D(site.global_basis.scaled_local(Vector3.ONE*grid),site.to_global(Vector3(middle.x,y+0.02,middle.z)))
	_make_ghost()


func _snap(at: Vector3) -> Vector3:
	var limit: float = site.half
	var out := at
	if grid>0.0:
		out.x = snappedf(at.x,grid)
		out.z = snappedf(at.z,grid)
	out.x = clampf(out.x,-limit,limit)
	out.z = clampf(out.z,-limit,limit)
	return out


func _make_ghost() -> void:
	_ghost = {}
	_marker.hide()
	var list := []
	match tool:
		"build": list = _plan_build()
		"move": list = [_place_held()] if not _held.is_empty() else []
		"copy": list = _plan_copy()
		"dig": _mark_dig()
	if tool in ["paint","stick","cut","move"] and _held.is_empty() and _aim.id>=0 and site.parts.has(_aim.id):
		var box := Parts.bounds(site.parts[_aim.id]).grow(0.03)
		if tool=="cut":
			var n := _aimed_hole()
			if n>=0:
				var part: Dictionary = site.parts[_aim.id]
				var hole: Array = part.holes[n]
				_mark(site.global_transform*Parts.pose(part)*Transform3D(Basis.IDENTITY,Vector3(hole[1],hole[2]+hole[4]*0.5,0)),Vector3(hole[3],hole[4],part.size.z+0.12),Color(1.0,0.3,0.2,0.4))
				box = AABB()
		if box.size!=Vector3.ZERO:
			var part: Dictionary = site.parts[_aim.id]
			_mark(site.global_transform*Parts.pose(part)*Transform3D(Basis.IDENTITY,Vector3.UP*part.size.y*0.5),part.size+Vector3.ONE*0.05,Color(1.0,0.3,0.2,0.30) if tool=="cut" else Color(1.0,0.85,0.35,0.16))
	if list.is_empty() or list[0].is_empty():
		_view.hide()
		_shown = ""
		return
	_ghost = {"parts":list}
	_ghost_ok = list.all(func(part): return Parts.fits(part,site.half))
	var code := str(list.hash())+str(_ghost_ok)
	_view.show()
	_view.global_transform = site.global_transform
	if code==_shown:
		return
	_shown = code
	var batch := Parts.Batch.new()
	for part in list.slice(0,260):
		Parts.build(batch,part,0,[],[],{})
	var mesh := ArrayMesh.new()
	for entry: Array in batch.mesh_arrays():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,entry[1],[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if entry[0]=="solid" else 0)
	_view.mesh = mesh
	_view.material_override = _good if _ghost_ok else _bad


func _mark(pose: Transform3D, size: Vector3, tint: Color) -> void:
	_marker.show()
	_marker.global_transform = pose
	(_marker.mesh as BoxMesh).size = size
	(_marker.material_override as StandardMaterial3D).albedo_color = tint


## Was ein Klick jetzt bauen würde.
func _plan_build() -> Array:
	if Parts.OPENINGS.has(kind):
		return _plan_hole()
	var at: Vector3 = _aim.plane
	if EXTRA.has(kind):
		if not at.is_finite():
			return []
		at = _snap(at)
		var from := _start if _start.is_finite() else at
		var area := Rect2(minf(from.x,at.x),minf(from.z,at.z),absf(from.x-at.x),absf(from.z-at.z))
		if area.size.x<0.8 or area.size.y<0.8:
			return [Parts.fresh("post",at,0.0,Vector3(0.2,3.0,0.2),Parts.look_of("wall"))]
		if kind=="cellar":
			var top := Kits.level_y(level)
			return Kits.ring(area,top-Parts.LEVEL,Kits.CONCRETE)+[Kits.slab(area,top-Parts.LEVEL,Kits.CONCRETE),Kits.slab(area,top,Kits.OAK)]
		var high := size_of("wall")
		return Kits.ring(area,plane_y(),_wall_look(),{},high.y,"wall",high.z)
	var row: Dictionary = Parts.KINDS[kind]
	var size := size_of(kind)
	var look: Array = _look().duplicate()
	if kind=="duct":
		return _plan_duct(at,look)
	match row.mode:
		"line":
			if not at.is_finite():
				return []
			at = _snap(at)
			var from := _start if _start.is_finite() else at
			var span := Vector2(at.x-from.x,at.z-from.z)
			if span.length()<row.low.x:
				return [Parts.fresh(kind,at,yaw,Vector3(row.low.x,size.y,size.z),look)]
			var y := plane_y()+(size.y*0.0 if kind!="beam" else Parts.LEVEL-Parts.SLAB-size.y)
			return [Parts.fresh(kind,Vector3((from.x+at.x)*0.5,y,(from.z+at.z)*0.5),atan2(-span.y,span.x),Vector3(minf(span.length(),row.high.x),size.y,size.z),look)]
		"area":
			if not at.is_finite():
				return []
			at = _snap(at)
			var from := _start if _start.is_finite() else at
			var wide := maxf(absf(from.x-at.x),row.low.x)
			var deep := maxf(absf(from.z-at.z),row.low.z)
			var y := plane_y()
			if kind in ["slab","slab_glass"]:
				y -= size.y
			elif kind=="path":
				y = plane_y()-Kits.FLOOR if level==0 else plane_y()
			elif kind=="pool":
				y -= size.y+Kits.FLOOR-0.03
			elif kind=="bed" and level==0:
				y -= Kits.FLOOR
			return [Parts.fresh(kind,Vector3((from.x+at.x)*0.5,y,(from.z+at.z)*0.5),0.0,Vector3(wide,size.y,deep),look)]
	return [_rest(Parts.fresh(kind,Vector3.ZERO,yaw,size,look))]


func _wall_look() -> Array:
	if not looks.has("wall"):
		looks["wall"] = Parts.look_of("wall")
	return looks["wall"].duplicate()


## Einzelstück: steht auf, hängt unter oder klebt an dem, was man anschaut, sonst auf der Arbeitsebene.
func _rest(part: Dictionary) -> Dictionary:
	var size: Vector3 = part.size
	if _aim.has("local") and not _aim.hit.is_empty() and lift==0.0:
		var at: Vector3 = _aim.local
		var normal: Vector3 = _aim.normal
		if normal.y>0.7:
			part.at = _snap(at)
			part.at.y = at.y
		elif normal.y<-0.7:
			part.at = _snap(at)
			part.at.y = at.y-size.y
		else:
			part.yaw = atan2(normal.x,normal.z)
			part.at = at+normal*size.z*0.5
			part.at.y = maxf(at.y-size.y*0.5,-14.0)
			if part.k in ["stairs","ramp","elevator","slot","gate","rollup","post","pillar","box","drum","cone","wedge","tree","palm","lantern","fountain","helipad"]:
				# Alles Stehende bleibt auf der Arbeitsebene und dreht sich nicht mit.
				part.yaw = yaw
				part.at = _snap(at+normal*maxf(size.x,size.z)*0.5)
				part.at.y = plane_y()
		return part
	if not _aim.plane.is_finite():
		return {}
	part.at = _snap(_aim.plane)
	if part.k in ["lamp"]:
		part.at.y += Parts.LEVEL-Parts.SLAB-size.y
	return part


func _plan_duct(at: Vector3, look: Array) -> Array:
	if not at.is_finite():
		return []
	var cell := Vector3i(roundi(at.x/Parts.DUCT),level*3+roundi(lift/0.1),roundi(at.z/Parts.DUCT))
	var from := Vector3i(_start) if _start.is_finite() else cell
	var list := []
	# Erst entlang x, dann entlang z, dann nach oben oder unten.
	var here := from
	var goals := [Vector3i(cell.x,from.y,from.z),Vector3i(cell.x,from.y,cell.z),cell]
	list.append(here)
	for goal: Vector3i in goals:
		while here!=goal and list.size()<120:
			here += Vector3i(signi(goal.x-here.x),0 if goal.x!=here.x else signi(goal.y-here.y) if goal.z==here.z else 0,0 if goal.x!=here.x else signi(goal.z-here.z))
			list.append(here)
	return list.map(func(spot: Vector3i): return Parts.fresh("duct",Vector3(spot)*Parts.DUCT,0.0,Vector3.ONE*Parts.DUCT,look))


## Öffnung in der angeschauten Wand.
func _plan_hole() -> Array:
	var id: int = _aim.id
	if id<0 or not site.parts.has(id) or not site.parts[id].k in ["wall","halfwall","glasswall"]:
		return []
	var part: Dictionary = site.parts[id].duplicate(true)
	var size := size_of(kind)
	var local: Vector3 = Parts.pose(part).affine_inverse()*_aim.local
	var x := snappedf(local.x,maxf(0.05,grid*0.5)) if grid>0.0 else local.x
	var high := minf(size.y,part.size.y)
	var wide := minf(size.x,part.size.x)
	x = clampf(x,-part.size.x*0.5+wide*0.5,part.size.x*0.5-wide*0.5)
	var sill: float = Parts.OPENINGS[kind].sill
	var free: bool = not Parts.OPENINGS[kind].has("leaf") and kind!="arch"
	var y := clampf(snappedf(local.y-high*0.5,0.1) if free and (absf(local.y-high*0.5-sill)>0.45 or lift!=0.0) else sill,0.0,part.size.y-high)
	var hole := [kind,x,y,wide,high,false]
	_ghost_hole = [id,hole]
	var frame := Parts.fresh("box",Parts.pose(part)*Vector3(x,y,0),part.yaw,Vector3(wide,high,part.size.z+0.1),Parts.look_of("wall"))
	return [frame]


var _ghost_hole := []


# ---------------------------------------------------------------- Klicks

func _send(puts: Dictionary, cuts: Array = [], digs: Array = [], quiet := false) -> void:
	var back := {"put":{},"cut":[],"dig":[]}
	for id in cuts:
		if site.parts.has(id):
			back.put[id] = site.parts[id].duplicate(true)
	for id in puts:
		if site.parts.has(id):
			back.put[id] = site.parts[id].duplicate(true)
		else:
			back.cut.append(id)
	for entry: Array in digs:
		var area: Rect2i = entry[0]
		var before := []
		for z in range(maxi(0,area.position.y),mini(site.cells,area.end.y)):
			for x in range(maxi(0,area.position.x),mini(site.cells,area.end.x)):
				before.append([Rect2i(x,z,1,1),int(site.pit[z*site.cells+x])])
		back.dig.append_array(before)
	var due := 0
	if not puts.is_empty():
		due += plots.cost(key,"put",[puts])
	for entry: Array in digs:
		due += plots.cost(key,"dig",entry)
	if due>int(world.market.account(multiplayer.get_unique_id()).money):
		note("Dafür fehlt dir Geld: $%s." % site._thousands(due))
		return
	if not cuts.is_empty():
		plots.change(key,"cut",[cuts])
	for entry: Array in digs:
		plots.change(key,"dig",entry)
	if not puts.is_empty():
		plots.change(key,"put",[puts])
	if not quiet:
		_undo.append(back)
		if _undo.size()>60:
			_undo.pop_front()
	Sounds.play_effect(self,&"heist_ratchet",-18.0,1.2)


func undo() -> void:
	if _undo.is_empty():
		note("Nichts mehr rückgängig zu machen.")
		return
	var back: Dictionary = _undo.pop_back()
	var digs: Array = back.dig
	if digs.size()>1 and digs.all(func(entry): return entry[1]==digs[0][1]):
		var area: Rect2i = digs[0][0]
		for entry in digs:
			area = area.merge(entry[0])
		digs = [[area,digs[0][1]]]
	_send(back.put,back.cut,digs,true)


static func _number_for() -> int:
	return randi_range(1,2147483000)


func _click_build() -> void:
	if Parts.OPENINGS.has(kind):
		if not _ghost.is_empty() and not _ghost_hole.is_empty() and site.parts.has(_ghost_hole[0]):
			var part: Dictionary = site.parts[_ghost_hole[0]].duplicate(true)
			var hole: Array = _ghost_hole[1]
			var mine := Rect2(hole[1]-hole[3]*0.5,hole[2],hole[3],hole[4])
			for other: Array in part.get("holes",[]):
				if Rect2(other[1]-other[3]*0.5,other[2],other[3],other[4]).grow(-0.02).intersects(mine):
					note("Hier ist schon eine Öffnung.")
					return
			part.holes = part.get("holes",[])+[hole]
			_send({_ghost_hole[0]:part})
		return
	var mode: String = Parts.KINDS[kind].mode if Parts.KINDS.has(kind) else "area"
	if mode!="spot" and not _start.is_finite():
		if _aim.plane.is_finite():
			_start = Vector3(Vector3i(roundi(_aim.plane.x/Parts.DUCT),level*3+roundi(lift/0.1),roundi(_aim.plane.z/Parts.DUCT))) if kind=="duct" else _snap(_aim.plane)
		return
	if _ghost.is_empty():
		return
	if not _ghost_ok:
		note("Das ragt über dein Grundstück hinaus.")
		return
	var puts := {}
	for part: Dictionary in _ghost.parts:
		if part.k=="duct" and site._ducts.has(Parts.duct_cell(part.at)):
			continue
		puts[_number_for()] = part.duplicate(true)
	var digs := []
	if kind in ["pool","cellar"] or level<0 and kind=="slab":
		for part: Dictionary in _ghost.parts:
			if part.k in ["pool","slab"] and part.at.y<-0.3:
				digs.append([_cells(part),ceili(-part.at.y*2.0)])
				break
	var end := _snap(_aim.plane) if _aim.plane.is_finite() else Vector3.INF
	_send(puts,[],digs.filter(func(entry): return _needs_dig(entry)))
	# Linien gehen am Ende gleich weiter.
	_start = end if mode=="line" and kind!="duct" else Vector3.INF


func _cells(part: Dictionary) -> Rect2i:
	var box := Parts.bounds(part)
	var low: Vector2i = site.index_of(Vector2(box.position.x+0.05,box.position.z+0.05))
	var high: Vector2i = site.index_of(Vector2(box.end.x-0.05,box.end.z-0.05))
	return Rect2i(low,high-low+Vector2i.ONE)


func _needs_dig(entry: Array) -> bool:
	var area: Rect2i = entry[0]
	for z in range(maxi(0,area.position.y),mini(site.cells,area.end.y)):
		for x in range(maxi(0,area.position.x),mini(site.cells,area.end.x)):
			if site.pit[z*site.cells+x]<entry[1]:
				return true
	return false


func _side_of(part: Dictionary) -> int:
	var normal: Vector3 = Parts.pose(part).basis.inverse()*_aim.normal
	if absf(normal.y)>0.7:
		return 2 if normal.y>0 else 3
	if absf(normal.x)>absf(normal.z):
		return 4 if normal.x>0 else 5
	return 0 if normal.z>0 else 1


func _click_paint(whole: bool) -> void:
	if _aim.id<0:
		if not _aim.hit.is_empty() and _aim.hit.collider.has_meta("plot_ground"):
			plots.change(key,"lawn",[brush.duplicate()])
		return
	var part: Dictionary = site.parts[_aim.id].duplicate(true)
	if whole or not part.k in ["wall","halfwall","slab","path","box","post","beam","roof_shed","wedge","elevator","sign","helipad"]:
		part.look = brush.duplicate()
		part.erase("looks")
	else:
		var sides: Dictionary = part.get("looks",{})
		sides[_side_of(part)] = brush.duplicate()
		part.looks = sides
	_send({_aim.id:part})


func _click_stick() -> void:
	if _aim.id<0:
		return
	var part: Dictionary = site.parts[_aim.id].duplicate(true)
	var list: Array = part.get("stick",[])
	if list.size()>=12:
		note("Mehr als zwölf Aufkleber passen nicht auf ein Teil.")
		return
	var side := _side_of(part)
	var spot: Vector3 = Parts.side_pose(part.size,side).affine_inverse()*(Parts.pose(part).affine_inverse()*_aim.local)
	list.append([int(sticker[0]),side,spot.x,spot.y,float(sticker[1]),float(sticker[2])])
	part.stick = list
	_send({_aim.id:part})


func _click_move() -> void:
	if _held.is_empty():
		if _aim.id>=0 and site.parts.has(_aim.id):
			_held = site.parts[_aim.id].duplicate(true)
			_held_id = _aim.id
			yaw = _held.yaw
		return
	if _ghost.is_empty() or not _ghost_ok:
		note("Das passt so nicht aufs Grundstück.")
		return
	_send({_held_id:_ghost.parts[0].duplicate(true)})
	_reset()


func _place_held() -> Dictionary:
	var part := _held.duplicate(true)
	part.yaw = yaw
	if part.k in ["wall","halfwall","glasswall","slab","slab_glass","path","fence","planks","railing","hedge","beam","neon","bed","pool","roof_gable","roof_shed","roof_hip"]:
		if not _aim.plane.is_finite():
			return {}
		var at := _snap(_aim.plane)
		part.at = Vector3(at.x,_held.at.y-Kits.level_y(site_level(_held.at.y))+plane_y(),at.z)
		return part
	if part.k=="duct":
		if not _aim.plane.is_finite():
			return {}
		part.yaw = 0.0
		part.at = Vector3(roundi(_aim.plane.x/Parts.DUCT),level*3+roundi(lift/0.1),roundi(_aim.plane.z/Parts.DUCT))*Parts.DUCT
		return part
	return _rest(part)


static func site_level(y: float) -> int:
	return floori((y+0.3)/Parts.LEVEL)


## Zwei Ecken fassen alles auf dieser Etage dazwischen, danach stempelt jeder Klick es hin.
func _click_copy() -> void:
	if not _stamp.is_empty():
		if _ghost.is_empty() or not _ghost_ok:
			note("Das ragt über dein Grundstück hinaus.")
			return
		var puts := {}
		for part: Dictionary in _ghost.parts:
			puts[_number_for()] = part.duplicate(true)
		_send(puts)
		return
	if not _aim.plane.is_finite():
		return
	var at := _snap(_aim.plane)
	if not _start.is_finite():
		_start = at
		return
	var area := Rect2(Vector2(_start.x,_start.z),Vector2.ZERO).expand(Vector2(at.x,at.z)).grow(0.15)
	var found := []
	for part: Dictionary in _on_level(level):
		var box := Parts.bounds(part)
		if area.encloses(Rect2(box.position.x+0.1,box.position.z+0.1,maxf(0.0,box.size.x-0.2),maxf(0.0,box.size.z-0.2))):
			found.append(part.duplicate(true))
	_start = Vector3.INF
	if found.is_empty():
		note("Zwischen den beiden Ecken steht auf dieser Etage nichts.")
		return
	_hold(found,Vector3(area.get_center().x,plane_y(),area.get_center().y))
	note("%d Teile in der Hand. Klick setzt sie ab." % found.size())


func _hold(list: Array, middle: Vector3) -> void:
	middle = _snap(middle)
	for part: Dictionary in list:
		part.at -= middle
	_stamp = {"parts":list}
	yaw = 0.0


func _on_level(which: int) -> Array:
	return site.parts.values().filter(func(part): return site_level(part.at.y)==which)


func _plan_copy() -> Array:
	if _stamp.is_empty():
		if _start.is_finite() and _aim.plane.is_finite():
			var at := _snap(_aim.plane)
			var middle := (at+_start)*0.5
			_mark(site.global_transform*Transform3D(Basis.IDENTITY,middle+Vector3.UP*1.5),Vector3(absf(at.x-_start.x)+0.1,3.2,absf(at.z-_start.z)+0.1),Color(0.4,0.8,1.0,0.18))
		return []
	if not _aim.plane.is_finite():
		return []
	var at := _snap(_aim.plane)
	var turn := Basis(Vector3.UP,yaw)
	return _stamp.parts.map(func(raw: Dictionary):
		var part := raw.duplicate(true)
		part.at = at+turn*raw.at
		part.yaw = wrapf(raw.yaw+yaw,-PI,PI)
		return part)


func _mark_dig() -> void:
	var at: Vector3 = _aim.plane
	if _aim.has("local") and not _aim.hit.is_empty() and _aim.hit.collider.has_meta("plot_ground"):
		at = _aim.local
	if not at.is_finite():
		return
	var cell: Vector2i = site.index_of(Vector2(at.x,at.z)).clamp(Vector2i.ZERO,Vector2i.ONE*(site.cells-1))
	var from := Vector2i(int(_start.x),int(_start.z)) if _start.is_finite() else cell
	var area := Rect2i(cell.min(from),(cell-from).abs()+Vector2i.ONE)
	_ghost_dig = area
	var size := Vector2(area.size)*2.0
	var middle: Vector2 = (Vector2(area.position)*2.0+size*0.5)-Vector2.ONE*site.half
	var high := maxf(0.1,depth*0.5)
	_mark(site.global_transform*Transform3D(Basis.IDENTITY,Vector3(middle.x,-high*0.5+0.06,middle.y)),Vector3(size.x,high,size.y),Color(0.9,0.6,0.25,0.35))


var _ghost_dig := Rect2i()


func _click_dig() -> void:
	if not _marker.visible:
		return
	if not _start.is_finite():
		_start = Vector3(_ghost_dig.position.x,0,_ghost_dig.position.y)
		return
	_send({},[],[[_ghost_dig,depth]])
	_start = Vector3.INF


func _aimed_hole() -> int:
	if _aim.id<0 or not site.parts.has(_aim.id):
		return -1
	var part: Dictionary = site.parts[_aim.id]
	var local: Vector3 = Parts.pose(part).affine_inverse()*_aim.local
	var holes: Array = part.get("holes",[])
	for n in holes.size():
		if Rect2(holes[n][1]-holes[n][3]*0.5,holes[n][2],holes[n][3],holes[n][4]).grow(0.12).has_point(Vector2(local.x,local.y)):
			return n
	return -1


func _click_cut() -> void:
	if _aim.id<0 or not site.parts.has(_aim.id):
		return
	var n := _aimed_hole()
	if n>=0:
		var part: Dictionary = site.parts[_aim.id].duplicate(true)
		part.holes.remove_at(n)
		if part.holes.is_empty():
			part.erase("holes")
		_send({_aim.id:part})
		return
	_send({},[_aim.id])


func _pipette() -> void:
	if _aim.id>=0 and site.parts.has(_aim.id):
		var part: Dictionary = site.parts[_aim.id]
		if part.k=="duct":
			# Bei Schächten öffnet F die angeschaute Seite.
			var next := part.duplicate(true)
			next.open = int(next.get("open",0))^(1<<_side_of(part))
			_send({_aim.id:next})
			return
		brush = part.get("looks",{}).get(_side_of(part),part.look).duplicate()
		if part.k==kind:
			looks[kind] = brush.duplicate()
		note("Oberfläche übernommen: %s" % Parts.MATERIALS[brush[0]])


# ---------------------------------------------------------------- Ganze Pläne

func plan_cost(plan: Dictionary) -> int:
	var total := 0
	for part in plan.parts:
		total += Parts.price(part)
	for entry in plan.digs:
		total += int(entry[0].get_area()/4.0*ceili(float(entry[1])*2.0)*30)
	return total


func _raise(id: String) -> void:
	raise(Kits.make(id,site.plot.size))
	_toggle_panel()


## Einen Plan genau in die Mitte des Grundstücks stellen.
func raise(plan: Dictionary) -> void:
	var puts := {}
	for part: Dictionary in plan.parts:
		if Parts.fits(part,site.half):
			puts[_number_for()] = part
	var digs := []
	for entry: Array in plan.digs:
		var area: Rect2 = entry[0]
		var low: Vector2i = site.index_of(area.position+Vector2.ONE*0.05)
		var high: Vector2i = site.index_of(area.end-Vector2.ONE*0.05)
		digs.append([Rect2i(low,high-low+Vector2i.ONE),ceili(float(entry[1])*2.0)])
	_send(puts,[],digs)


func _grab_plan(title: String) -> void:
	var plan := Kits.fetch(title,site.half)
	if plan.parts.is_empty():
		note("Der Plan ließ sich nicht öffnen.")
		return
	_choose("copy")
	_stamp = {"parts":plan.parts}
	yaw = 0.0
	_toggle_panel()


func _store_plan() -> void:
	var list: Array = site.parts.values().map(func(part): return part.duplicate(true))
	var title := Kits.store(_name.text,{"parts":list})
	note("Gespeichert: %s" % title if title!="" else "Gib dem Plan einen Namen und bau vorher etwas.")
	if title!="":
		_fill()


## Alles auf der gewählten Etage, so oft wie eingestellt, darüber stapeln.
func _stack() -> void:
	var found := _on_level(level).filter(func(part): return part.k!="elevator")
	var puts := {}
	for n in range(1,_copies+1):
		for part: Dictionary in found:
			var copy: Dictionary = part.duplicate(true)
			copy.at.y += n*Parts.LEVEL
			if Parts.fits(copy,site.half):
				puts[_number_for()] = copy
	if puts.is_empty():
		note("Auf Etage %d steht nichts zum Kopieren." % level)
	elif site.parts.size()+puts.size()>Parts.MOST:
		note("Das wären zu viele Teile (höchstens %d)." % Parts.MOST)
	else:
		_send(puts)
		_toggle_panel()


var _sure := false

func _wipe() -> void:
	if not _sure:
		_sure = true
		note("Nochmal drücken: Alles wird abgerissen, das Geld bekommst du zurück.")
		get_tree().create_timer(4.0).timeout.connect(func(): _sure = false)
		return
	_sure = false
	_send({},site.parts.keys(),[[Rect2i(0,0,site.cells,site.cells),0]])


# ---------------------------------------------------------------- Texte

func _write() -> void:
	if not active():
		return
	_top.text = "%s   ·   Etage %d%s   ·   $%s   ·   %d Teile" % [world.property_owners.get(key,{}).get("title",site.profile.title),level,(" (%+.1f m)" % lift) if absf(lift)>0.01 else "",site._thousands(int(world.market.account(multiplayer.get_unique_id()).money)),site.parts.size()]
	var help: String = {
		"build":"[Klick] Setzen   [Mausrad] Drehen/Höhe   [Umschalt/Strg + Rad] Breite/Dicke   [R] Drehen   [Rechtsklick] Abbrechen",
		"paint":"[Klick] Diese Seite   [Umschalt + Klick] Ganzes Teil   [F] Farbe aufnehmen   Rasen lässt sich auch malen",
		"stick":"[Klick] Aufkleben   [Mausrad] Größe   [Umschalt + Rad] Drehen",
		"move":"[Klick] Anfassen und absetzen   [Mausrad] Drehen   [Rechtsklick] Stehen lassen",
		"copy":"[Klick] Zwei Ecken, dann absetzen   [Mausrad] Drehen   [Rechtsklick] Weglegen",
		"dig":"[Klick] Zwei Ecken   [Mausrad] Tiefe %.1f m (0 = zuschütten)" % (depth*0.5),
		"cut":"[Klick] Abreißen, das Geld kommt zurück. Fenster und Türen einzeln",
	}[tool]
	_bar.text = help+"\n[WASD] Fliegen   [Leertaste/C] Hoch/Runter   [E/Q] Etage   [Pfeile] Feinhöhe   [G] Raster %s   [Tab] Katalog   [Z] Rückgängig   [Esc] Fertig" % ("aus" if grid==0.0 else "%.2f m" % grid)


func _hint() -> String:
	if not _ghost.is_empty() and tool in ["build","copy"]:
		var due := 0
		if Parts.OPENINGS.has(kind) and tool=="build":
			due = Parts.OPENINGS[kind].price
		else:
			for part in _ghost.parts:
				due += Parts.price(part)
		var size: Vector3 = _ghost.parts[0].size
		return "%s   %.2f × %.2f × %.2f m   $%s" % [EXTRA[kind][0] if EXTRA.has(kind) else Parts.name_of(kind),size.x,size.y,size.z,site._thousands(due)] if tool=="build" else "%d Teile   $%s" % [_ghost.parts.size(),site._thousands(due)]
	if tool=="build" and Parts.OPENINGS.has(kind):
		return "%s: Schau eine Wand an" % Parts.name_of(kind)
	if tool=="dig":
		return "%d × %d m, %.1f m tief" % [_ghost_dig.size.x*2,_ghost_dig.size.y*2,depth*0.5]
	return ""
