extends Control
## Figur gestalten: links die Bereiche, in der Mitte die Figur zum Drehen und Heranzoomen, rechts die Auswahl mit Bildchen.
## Für den eigenen Charakter (Startmenü) und für angeheuerte Leute (mit Kleidung und fertigen Köpfen).

const Crew := preload("res://crew_model.gd")
const Looks := preload("res://looks.gd")
const Profiles := preload("res://county_profiles.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Pictures := preload("res://item_pictures.gd")
const PAGES := [["face","Gesicht"],["hair","Haare"],["beard","Bart"],["skin","Narben und Tattoos"],["style","Schminke und Schmuck"],["body","Körper"],["wear","Kleidung"],["ready","Fertige Köpfe"]]
const GOLD := Color("#e8cf8f")

## Fertig: {"name", "look", "outfit", "dyes"}
signal saved(result: Dictionary)
signal closed

var look := {}
var outfit := {}
var dyes := {}
var staff := false
## Roboter oder Auftraggeber: Kopf bleibt, nur Kleidung, Ausrüstung und Farbe ändern sich.
var fixed := ""
var _page := "face"
var _title := Label.new()
var _name := LineEdit.new()
var _note := Label.new()
var _tabs := VBoxContainer.new()
var _list := VBoxContainer.new()
var _stand := Node3D.new()
var _camera := Camera3D.new()
var _model: Node3D
var _turn := 0.35
var _zoom := 0.0
var _drag := false
var _slot := &"shirt"
var _stale := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color(0.06,0.09,0.10,0.97)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		frame.add_theme_constant_override("margin_"+side,18)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	frame.add_child(column)
	_title.add_theme_font_size_override("font_size",26)
	_title.add_theme_color_override("font_color",GOLD)
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",16)
	column.add_child(row)
	_tabs.custom_minimum_size.x = 190
	row.add_child(_tabs)
	var glass := SubViewportContainer.new()
	glass.stretch = true
	glass.size_flags_horizontal = SIZE_EXPAND_FILL
	glass.size_flags_stretch_ratio = 0.95
	glass.gui_input.connect(_rotate)
	glass.mouse_default_cursor_shape = CURSOR_DRAG
	row.add_child(glass)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	glass.add_child(view)
	Pictures.light(view)
	view.add_child(_stand)
	_camera.fov = 26.0
	view.add_child(_camera)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",6)
	scroll.add_child(_list)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	column.add_child(foot)
	_name.placeholder_text = "Name"
	_name.max_length = 28
	_name.custom_minimum_size = Vector2(240,38)
	foot.add_child(_name)
	_button(foot,"Zufall (Mann)",func(): _shuffle(false))
	_button(foot,"Zufall (Frau)",func(): _shuffle(true))
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_note.add_theme_color_override("font_color",Color("#ffb38a"))
	foot.add_child(_note)
	_button(foot,"Abbrechen",func(): hide(); closed.emit())
	_button(foot,"Speichern",_save)
	hide()


func open(title: String, name_of: String, appearance: Dictionary, for_staff := false, clothes := {}, tones := {}) -> void:
	staff = for_staff
	look = appearance.duplicate(true)
	outfit = clothes.duplicate()
	dyes = tones.duplicate()
	if not look.has("merchant"):
		look.merge(Looks.clean(look),true)
	_title.text = title
	_name.text = name_of
	_note.text = ""
	_turn = 0.35
	_zoom = 0.75
	_page = "face" if fixed=="" else "ready"
	show()
	_fill()
	_rebuild()


func _button(parent: Node, text: String, action: Callable, on := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 36
	if on:
		button.add_theme_color_override("font_color",GOLD)
		button.add_theme_stylebox_override("normal",_plate(Color("#3b4a3f")))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


static func _plate(tint: Color) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = tint
	plate.set_corner_radius_all(5)
	plate.set_content_margin_all(5)
	return plate


func _head(text: String) -> void:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_color_override("font_color",GOLD)
	_list.add_child(label)


func _grid() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",5)
	flow.add_theme_constant_override("v_separation",5)
	_list.add_child(flow)
	return flow


func _show(page: String) -> void:
	_page = page
	_zoom = 0.0 if page in ["body","wear"] else 0.75
	if page=="wear" and look.has("merchant") and look.get("sets",[]).size()>1:
		_note.text = "Mit fertigem Körper trägt die Figur dessen Kleidung."
	_fill()
	_aim()


func _fill() -> void:
	for box in [_tabs,_list]:
		for child in box.get_children():
			child.queue_free()
	for entry in PAGES:
		if entry[0] in ["wear","ready"] and not staff or fixed!="" and entry[0]!="ready":
			continue
		_button(_tabs,entry[1] if fixed=="" else "Ausstattung",_show.bind(entry[0]),_page==entry[0]).alignment = HORIZONTAL_ALIGNMENT_LEFT
	if look.has("merchant") and _page not in ["ready","wear"]:
		_head("Fertiger Kopf")
		var hint := Label.new()
		hint.text = "Diese Figur trägt einen fertigen Kopf. Nur Haut- und Haarfarbe lassen sich ändern."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(hint)
		_button(_list,"Eigenes Gesicht gestalten",func(): _own_face(); _changed())
		_color("skin")
		_color("hair")
		return
	match _page:
		"face":
			_color("skin")
			for field in ["face","skinmark"]:
				_shape(field)
			_color("eyes")
			for field in ["eye","brow","mouth"]:
				_shape(field)
			_pieces("nose")
		"hair":
			_color("hair")
			_color("hair2")
			_pieces("cut")
		"beard":
			_pieces("beard")
		"skin":
			for field in ["mark","tattoo","ink"]:
				_pieces(field)
		"style":
			for field in ["makeup","jewel","extra"]:
				_pieces(field)
		"body":
			_shape("build")
			if not staff:
				_head("Boxershorts")
				var flow := _grid()
				for i in Profiles.BOXERS.size():
					_button(flow,Profiles.BOXERS[i][0],func(): look.boxers = i; _changed(),int(look.get("boxers",0))==i)
		"wear":
			_clothes()
		"ready":
			_ready_made()


func _changed() -> void:
	_fill()
	_rebuild()


func _pieces(field: String) -> void:
	_head(Looks.FIELDS[field][0])
	var flow := _grid()
	var list: Array = Looks.FIELDS[field][1]
	for i in list.size():
		var button := _button(flow,"" if list[i][1]!="" else list[i][0],func(): look[field] = i; _changed(),int(look.get(field,0))==i)
		button.tooltip_text = list[i][0]
		if list[i][1]!="":
			button.icon = Looks.icon(list[i][1])
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size = Vector2(78,78)


func _shape(field: String) -> void:
	_head(Looks.SHAPES[field][0])
	var flow := _grid()
	for i in Looks.SHAPES[field][1].size():
		_button(flow,Looks.SHAPES[field][1][i],func(): look[field] = i; _changed(),int(look.get(field,0))==i)


func _swatches(list: Array, current: Color, action: Callable) -> void:
	var flow := _grid()
	for code: String in list:
		var dab := Button.new()
		dab.custom_minimum_size = Vector2(34,30)
		dab.focus_mode = FOCUS_NONE
		var plate := _plate(Color(code))
		if Color(code).is_equal_approx(current):
			plate.set_border_width_all(3)
			plate.border_color = Color.WHITE
		for state in ["normal","hover","pressed"]:
			dab.add_theme_stylebox_override(state,plate)
		dab.pressed.connect(action.bind(Color(code)))
		flow.add_child(dab)
	var mixer := ColorPickerButton.new()
	mixer.color = current
	mixer.custom_minimum_size = Vector2(76,30)
	mixer.tooltip_text = "Eigene Farbe mischen"
	mixer.popup_closed.connect(func(): action.call(Color(mixer.color,1.0)))
	flow.add_child(mixer)


func _color(field: String) -> void:
	_head(Looks.COLORS[field][0])
	var now := Color(look.get("tints",{}).get(field,"#8a8a8a")) if look.has("merchant") else Looks.hue(look,"hair2",Color("#392a24")) if field=="hair2" else Profiles.color(look,field)
	_swatches(Looks.COLORS[field][1],now,func(tint: Color):
		if look.has("merchant"):
			look.tints[field] = "#"+tint.to_html(false)
		else:
			look[field+"_c"] = "#"+tint.to_html(false)
		_changed())


func _own_face() -> void:
	var tints: Dictionary = look.get("tints",{})
	look = Looks.clean({"cut":3,"skin_c":tints.get("skin","#d8a27a"),"hair_c":tints.get("hair","#392a24")})


func _clothes() -> void:
	if look.has("merchant"):
		_button(_list,"Fertigen Körper ausziehen",func(): _own_face(); _changed())
		return
	var slots := _grid()
	for slot: StringName in [&"shirt",&"pants",&"shoes",&"headwear",&"eyewear",&"gloves",&"vest",&"mask",&"watch"]:
		_button(slots,Outfits.SLOTS.get(slot,str(slot)),func(): _slot = slot; _fill(),_slot==slot)
	var worn: StringName = outfit.get(_slot,&"")
	if worn!=&"" and Outfits.item(worn).has("color"):
		_head("Farbe")
		_swatches(preload("res://paint_kit.gd").SWATCHES,Outfits.color(worn,dyes),func(tint: Color): dyes[worn] = tint; _changed())
	_head(Outfits.SLOTS.get(_slot,""))
	var flow := _grid()
	_button(flow,"Nichts",func(): outfit.erase(_slot); _changed(),worn==&"")
	for id: StringName in Outfits.ITEMS:
		var row: Dictionary = Outfits.ITEMS[id]
		if row.get("slot",&"")==_slot and not row.get("rags",false):
			_button(flow,row.name,func(): outfit[_slot] = id; _changed(),worn==id)


func _ready_made() -> void:
	var sets: Array = look.get("sets",[])
	if fixed!="":
		_fixed_parts(sets)
		return
	_head("Köpfe")
	var flow := _grid()
	_button(flow,"Eigenes Gesicht",func(): _own_face(); _changed(),not look.has("merchant"))
	for id: String in Looks.HEADS:
		var button := _button(flow,"",func(): _mix(0,id),id in sets)
		button.icon = Looks.icon(id)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(78,78)
		button.tooltip_text = Looks.HEAD_NAMES.get(id,id)
	if not look.has("merchant"):
		return
	_head("Körper")
	var bodies := _grid()
	for id: String in Looks.BODIES:
		if id!="":
			_button(bodies,Looks.BODIES[id],func(): _mix(1,id),id in sets)
	_head("Ausrüstung")
	var gears := _grid()
	for id: String in Looks.GEARS:
		_button(gears,Looks.GEARS[id],func(): _mix(2,id),id in sets or id=="" and sets.size()<3)
	_head("Stofffarbe")
	_swatches(preload("res://paint_kit.gd").SWATCHES,Color(look.tints.get("gang","#9c2a30")),func(tint: Color):
		look.tints.gang = "#"+tint.to_html(false)
		look.tints.dark = "#"+tint.darkened(0.55).to_html(false)
		_changed())


## Körper, Ausrüstung und Farbe bei festem Kopf.
func _fixed_parts(sets: Array) -> void:
	var body := ""
	var gear := ""
	for entry: String in sets:
		if Looks.BODIES.has(entry):
			body = entry
		elif Looks.GEARS.has(entry):
			gear = entry
	var wear := func(next_body: String, next_gear: String) -> void:
		look.sets = [fixed] if next_body=="" else [fixed+":Kopf",next_body]
		if next_gear!="":
			look.sets.append(next_gear)
		_changed()
	if not Looks.ROBOTS.has(fixed):
		_head("Kleidung")
		var bodies := _grid()
		for id: String in Looks.BODIES:
			_button(bodies,Looks.BODIES[id],func(): wear.call(id,gear),id==body)
	_head("Ausrüstung")
	var gears := _grid()
	for id: String in Looks.GEARS:
		_button(gears,Looks.GEARS[id],func(): wear.call(body,id),id==gear)
	if Looks.ROBOTS.has(fixed) or body!="":
		_head("Lackierung" if Looks.ROBOTS.has(fixed) else "Stofffarbe")
		_swatches(preload("res://paint_kit.gd").SWATCHES,Color(look.tints.get("gang","#9c2a30")),func(tint: Color):
			look.tints.gang = "#"+tint.to_html(false)
			if not Looks.ROBOTS.has(fixed):
				look.tints.dark = "#"+tint.darkened(0.55).to_html(false)
			_changed())


func _mix(place: int, id: String) -> void:
	if not look.has("merchant"):
		var skin := "#"+Profiles.color(look,"skin").to_html(false)
		var hair := "#"+Profiles.color(look,"hair").to_html(false)
		look = {"merchant":&"mix","cut":2,"sets":["h_klappe","b_anzug"],"tints":{"skin":skin,"hair":hair,"eyes":"#4a3426","gang":"#23272c","dark":"#101214"}}
	var sets: Array = look.sets.duplicate()
	if place==2:
		sets = sets.slice(0,2)+([id] if id!="" else [])
	else:
		sets[place] = id
	look.sets = sets
	_changed()


func _shuffle(woman: bool) -> void:
	if fixed!="":
		look.tints.gang = str(preload("res://paint_kit.gd").SWATCHES.pick_random())
		_changed()
		return
	var boxers := int(look.get("boxers",0))
	look = Looks.random(woman)
	if not staff:
		look.boxers = boxers
	_changed()


func _rebuild() -> void:
	if is_instance_valid(_model):
		_model.queue_free()
	_model = Crew.new()
	_stand.add_child(_model)
	var shown := look.duplicate(true)
	if not shown.has("merchant"):
		shown.boxers = int(shown.get("boxers",3))
	_model.build(Profiles.color(shown,"skin"),false,"",shown)
	_model.set_outfit(outfit if staff else {},dyes)
	_aim()


func _aim() -> void:
	_stand.rotation.y = _turn
	var height := lerpf(-0.02,0.60,_zoom)
	var far := lerpf(4.5,1.35,_zoom)
	_camera.position = Vector3(0,height+0.03,-far)
	_camera.look_at_from_position(_camera.position,Vector3(0,height,0))


func _rotate(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			_drag = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom = clampf(_zoom+(0.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.12),0.0,1.0)
			_aim()
	elif event is InputEventMouseMotion and _drag:
		_turn += event.relative.x*0.011
		_aim()


func _save() -> void:
	if _name.text.strip_edges().is_empty():
		_note.text = "Gib noch einen Namen ein."
		return
	hide()
	saved.emit({"name":_name.text.strip_edges(),"look":look.duplicate(true),"outfit":outfit.duplicate(),"dyes":dyes.duplicate()})
	closed.emit()


## Escape schließt ohne zu speichern.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		closed.emit()
		get_viewport().set_input_as_handled()
