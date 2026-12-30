extends PanelContainer
## Einstellungen zum Sprachchat. Die Zeilen entstehen aus OPTIONS in voice_chat.gd.

signal back_requested

const GREEN := Color("#6fd08c")
var chat: Node
var _rows: VBoxContainer
var _fields := {}
var _crew := VBoxContainer.new()
var _peers := []
var _test := CheckButton.new()
var _level := Control.new()
var _note := Label.new()


func setup(voice: Node) -> void:
	chat = voice
	hide()
	anchor_bottom = 1.0
	offset_left = 18
	offset_top = 18
	offset_right = 618
	offset_bottom = -18
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color("#141b1ff2")
	back_style.set_corner_radius_all(6)
	back_style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",back_style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	add_child(stack)
	var title := Label.new()
	title.text = "Sprachchat in der Nähe"
	title.add_theme_font_size_override("font_size",22)
	stack.add_child(title)
	var mixes := HBoxContainer.new()
	stack.add_child(mixes)
	for name_text: String in chat.PRESETS:
		var button := Button.new()
		button.text = name_text
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func(): chat.use_preset(name_text))
		mixes.add_child(button)
	_test.text = "Test: mich selbst hören (am besten mit Kopfhörern)"
	_test.toggled.connect(func(on: bool): chat.set_testing(on))
	stack.add_child(_test)
	_level.custom_minimum_size = Vector2(0,34)
	_level.draw.connect(_paint_level)
	stack.add_child(_level)
	_note.add_theme_font_size_override("font_size",13)
	_note.modulate = Color("#c3ced2")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation",6)
	scroll.add_child(_rows)
	_rows.add_child(_crew)
	var section := ""
	for key: String in chat.OPTIONS:
		var row: Array = chat.OPTIONS[key]
		if row[1]!=section:
			section = row[1]
			_heading(section)
		_field(key,row)
	var actions := HBoxContainer.new()
	stack.add_child(actions)
	var back := Button.new()
	back.text = "Zurück"
	back.pressed.connect(func(): back_requested.emit())
	actions.add_child(back)
	var reset := Button.new()
	reset.text = "Alles auf Standard"
	reset.pressed.connect(func(): chat.reset_options())
	actions.add_child(reset)
	chat.changed.connect(_refresh)
	visibility_changed.connect(func():
		if visible:
			_fill_devices()
			_refresh()
		else:
			_test.button_pressed = false)
	_refresh()


func _heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",GREEN)
	_rows.add_child(label)


func _field(key: String, row: Array) -> void:
	if row[3]=="bool":
		var box := CheckButton.new()
		box.text = row[2]
		box.toggled.connect(func(on: bool): chat.set_option(key,on))
		_rows.add_child(box)
		_fields[key] = {"box":box}
		return
	var label := Label.new()
	label.text = row[2]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(label)
	if row[3]=="range":
		var slider := HSlider.new()
		slider.min_value = row[4]
		slider.max_value = row[5]
		slider.step = row[6]
		slider.custom_minimum_size.y = 20
		slider.value_changed.connect(func(value: float): chat.set_option(key,value))
		_rows.add_child(slider)
		_fields[key] = {"slider":slider,"label":label}
		return
	var choice := OptionButton.new()
	choice.fit_to_longest_item = false
	choice.clip_text = true
	if row[3]=="pick":
		for text in row[4]:
			choice.add_item(text)
	choice.item_selected.connect(func(index: int): chat.set_option(key,choice.get_item_text(index) if row[3]=="device" else index))
	_rows.add_child(choice)
	_fields[key] = {"choice":choice}


func _fill_devices() -> void:
	var choice: OptionButton = _fields.device.choice
	choice.clear()
	for device in AudioServer.get_input_device_list():
		choice.add_item(device)


func _refresh() -> void:
	for key: String in _fields:
		var row: Array = chat.OPTIONS[key]
		var field: Dictionary = _fields[key]
		var value: Variant = chat.settings[key]
		if field.has("box"):
			field.box.set_pressed_no_signal(value)
		elif field.has("slider"):
			field.slider.set_value_no_signal(value)
			var digits := 0 if float(row[6])>=1.0 else 1 if float(row[6])>=0.1 else 2
			field.label.text = "%s: %s %s" % [row[2],String.num(value,digits).replace(".",","),row[7]]
		elif row[3]=="pick":
			field.choice.select(value)
		else:
			for i in field.choice.item_count:
				if field.choice.get_item_text(i)==value:
					field.choice.select(i)
	_level.queue_redraw()


func _process(_delta: float) -> void:
	if not visible or not chat:
		return
	_level.queue_redraw()
	var peers := Array(multiplayer.get_peers()).filter(func(peer): return chat._body(peer)!=null)
	if peers!=_peers:
		_peers = peers
		_fill_crew()
	var key := preload("res://keybindings.gd").display_name(&"voice_talk")
	_note.text = "Sprechtaste: [%s], änderbar unter Tastenbelegung. " % key+("Das Mikrofon läuft gerade." if chat._mic else "Das Mikrofon ist aus. Es läuft nur mit Mitspielern oder im Test.")


## Je Mitspieler eigene Lautstärke und stumm.
func _fill_crew() -> void:
	for child in _crew.get_children():
		child.queue_free()
	if _peers.is_empty():
		return
	var title := Label.new()
	title.text = "Mitspieler"
	title.add_theme_font_size_override("font_size",19)
	title.add_theme_color_override("font_color",GREEN)
	_crew.add_child(title)
	for peer: int in _peers:
		var entry: Dictionary = chat.person(peer)
		var line := HBoxContainer.new()
		_crew.add_child(line)
		var label := Label.new()
		label.custom_minimum_size.x = 190
		label.clip_text = true
		line.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 300
		slider.step = 5
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value = entry.volume
		line.add_child(slider)
		var mute := CheckButton.new()
		mute.text = "Stumm"
		mute.button_pressed = entry.mute
		line.add_child(mute)
		var store := func(_value: Variant = null) -> void:
			chat.set_person(peer,slider.value,mute.button_pressed)
			label.text = "%s: %d %%" % [chat.display_name(peer),slider.value]
		label.text = "%s: %d %%" % [chat.display_name(peer),slider.value]
		slider.value_changed.connect(store)
		mute.toggled.connect(store)


func _paint_level() -> void:
	var size_now := _level.size
	var font := ThemeDB.fallback_font
	var place := func(db: float) -> float: return clampf((db+70.0)/70.0,0.0,1.0)*size_now.x
	_level.draw_rect(Rect2(0,0,size_now.x,14),Color(0,0,0,0.5))
	if chat._mic:
		_level.draw_rect(Rect2(0,0,place.call(chat.level_db),14),GREEN if chat.level_db<chat.settings.noise_db or not chat.settings.noise else Color("#ff5a4d"))
	for mark in [[chat.settings.open_db,"Automatik",chat.settings.mode==chat.TALK_AUTO],[chat.settings.noise_db,"zu laut",chat.settings.noise]]:
		if mark[2]:
			var x: float = place.call(mark[0])
			_level.draw_line(Vector2(x,-2),Vector2(x,17),Color.WHITE,2.0)
			_level.draw_string(font,Vector2(clampf(x-26,0,size_now.x-60),30),mark[1],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#dfe7ea"))
