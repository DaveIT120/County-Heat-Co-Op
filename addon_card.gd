extends PanelContainer
## Hauptmenü unten rechts: Zusatz für den YouTube-Fernseher einmal installieren (web_addon.gd). Läuft weiter, wenn man
## inzwischen spielt. Installiert steht dort nur noch ein kurzer Vermerk.

const Addon := preload("res://web_addon.gd")
var _text := Label.new()
var _bar := ProgressBar.new()
var _go := Button.new()
var _off := Button.new()
var _asked := false
var _sure := false


func _ready() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#101a1ee6")
	plate.set_corner_radius_all(10)
	plate.set_content_margin_all(12)
	plate.border_color = Color("#3a5a55")
	plate.set_border_width_all(1)
	add_theme_stylebox_override("panel",plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	add_child(column)
	var title := Label.new()
	title.text = "YouTube-Fernseher"
	title.add_theme_font_size_override("font_size",17)
	title.add_theme_color_override("font_color",Color("#e8cf8f"))
	column.add_child(title)
	_text.add_theme_font_size_override("font_size",13)
	_text.add_theme_color_override("font_color",Color("#d9e4df"))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 268
	column.add_child(_text)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	column.add_child(_bar)
	var row := HBoxContainer.new()
	column.add_child(row)
	for button: Button in [_go,_off]:
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(0,32)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
	_go.pressed.connect(_press)
	_off.text = "Entfernen"
	_off.pressed.connect(func():
		if _sure:
			Addon.get_one(get_tree()).remove()
		_sure = not _sure)
	set_as_top_level(true)
	refresh()


func _press() -> void:
	var core: Node = Addon.get_one(get_tree())
	if core.state==Addon.FETCH:
		core.cancel()
	elif not _asked:
		_asked = true
	else:
		_asked = false
		core.fetch()
	refresh()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	var core: Node = Addon.get_one(get_tree())
	visible = Addon.system()!=""
	_bar.visible = core.state in [Addon.FETCH,Addon.CHECK,Addon.UNPACK]
	_bar.value = core.progress()
	_go.visible = core.state in [Addon.MISSING,Addon.FAILED,Addon.FETCH]
	_off.visible = core.state==Addon.READY and not is_instance_valid(core.core)
	match core.state:
		Addon.READY:
			_text.text = "Installiert. Videos laufen direkt auf dem Fernseher in deinem Haus."
			_off.text = "Wirklich entfernen?" if _sure else "Entfernen"
		Addon.FETCH:
			_text.text = "Lädt: %d von %d MB. Du kannst schon spielen." % [core.progress()*Addon.BYTES/1.0e6,Addon.BYTES/1.0e6]
			_go.text = "Abbrechen"
		Addon.CHECK: _text.text = "Prüft die Datei … %d %%" % (core.progress()*100.0)
		Addon.UNPACK: _text.text = "Packt aus. Das dauert ein bis zwei Minuten."
		_:
			_text.text = core.note if core.state==Addon.FAILED and not _asked else "Einmaliger Download von 980 MB (gdCEF, ein Browser fürs Spiel, von der GitHub-Seite des Entwicklers). Belegt danach %s." % ("0,4 GB" if Addon.system()=="windows" else "1,5 GB") if _asked else "Spielt YouTube direkt auf dem Fernseher in deinem Haus. Einmal installieren, danach nie wieder etwas laden."
			_go.text = "Jetzt herunterladen" if _asked else "Installieren"
	reset_size()
	position = get_viewport().get_visible_rect().size-size-Vector2(18,18)
