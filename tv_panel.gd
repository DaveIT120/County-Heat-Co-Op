extends PanelContainer
## Fernbedienung für den Fernseher zu Hause: an/aus, YouTube-Adresse eingeben, weiter/zurück/Pause, Lautstärke.
## Zeigt den echten Player groß, damit man dort klicken kann (Zustimmung, Werbung überspringen).

const Addon := preload("res://web_addon.gd")
const INK := Color("#eef7f3")
const MUTED := Color("#a5c1bb")
const GOLD := Color("#e8cf8f")

var world: Node3D
var tv: Node3D
var key := ""
var id := 0
var at := Vector3.ZERO
var link := LineEdit.new()
var _title := Label.new()
var _info := Label.new()
var _hint := Label.new()
var _bar := ProgressBar.new()
var _load: Button
var _pause: Button
var _power: Button
var _steps: HBoxContainer
var _asked := false


func setup(host: Node3D) -> void:
	world = host
	tv = host.web_tv
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#101a1ef7")
	plate.set_corner_radius_all(10)
	plate.set_content_margin_all(16)
	plate.border_color = Color("#3a5a55")
	plate.set_border_width_all(2)
	add_theme_stylebox_override("panel",plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	add_child(column)
	var top := _row(column)
	_text(top,_title,22,GOLD)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	_button(top,"×",func(): world._show_panel(null)).custom_minimum_size.x = 40
	tv.face.mouse_filter = Control.MOUSE_FILTER_STOP
	tv.face.gui_input.connect(func(event): tv.mouse(event,Vector2(tv.SIZE)/tv.face.size))
	column.add_child(tv.face)
	_text(column,_info,15,INK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = tv.SIZE.x
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 14
	column.add_child(_bar)
	_load = _button(column,"",_fetch)
	var entry := _row(column)
	link.placeholder_text = "YouTube-Adresse (Video oder Playlist) einfügen"
	link.size_flags_horizontal = SIZE_EXPAND_FILL
	link.max_length = 400
	link.custom_minimum_size.y = 38
	link.text_submitted.connect(func(_text_in): _choose_link())
	entry.add_child(link)
	_button(entry,"Einfügen",func(): link.text = DisplayServer.clipboard_get().strip_edges().left(400))
	_button(entry,"Abspielen",_choose_link)
	_steps = _row(column)
	_button(_steps,"⏮ Zurück",func(): _order("prev"))
	_pause = _button(_steps,"Pause",func(): _order("pause" if _tube().get("play",false) else "play"))
	_button(_steps,"Weiter ⏭",func(): _order("next"))
	var last := _row(column)
	_power = _button(last,"",func(): _order("off" if _entry().get("on",false) else "normal"))
	_button(last,"Normales Programm",func(): _order("normal"))
	var loud := Label.new()
	_text(last,loud,15,MUTED)
	loud.text = "Lautstärke"
	var slide := HSlider.new()
	slide.max_value = 1.0
	slide.step = 0.05
	slide.value = float(Addon.setting("laut",0.7))
	slide.size_flags_horizontal = SIZE_EXPAND_FILL
	slide.size_flags_vertical = SIZE_SHRINK_CENTER
	slide.focus_mode = FOCUS_NONE
	slide.value_changed.connect(func(value): tv.loudness(value))
	slide.drag_ended.connect(func(_moved): Addon.keep("laut",slide.value))
	last.add_child(slide)
	_text(column,_hint,13,MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = tv.SIZE.x
	hide()


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	return row


func _text(parent: Node, label: Label, big: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size",big)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)


func _button(parent: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(110,38)
	button.pressed.connect(act)
	parent.add_child(button)
	return button


func open(house: String, number: int, place: Vector3) -> void:
	key = house
	id = number
	at = place
	_asked = false
	world._show_panel(self)
	_refresh()


func _entry() -> Dictionary:
	return world.home_use.find_entry(key,id)


func _tube() -> Dictionary:
	return _entry().get("tube",{})


func _order(what: String, data := {}) -> void:
	tv.order(key,id,what,data)


func _choose_link() -> void:
	var found: Dictionary = tv.parse(link.text)
	link.release_focus()
	if found.is_empty():
		_hint.text = "Das ist keine YouTube-Adresse. Kopiere sie im Browser oben aus der Adresszeile oder über „Teilen“."
		return
	Addon.keep("startet",false)
	_order("set",found)
	link.text = ""


func _fetch() -> void:
	var core: Node = tv.addon()
	if core.state==Addon.READY:
		Addon.keep("startet",false)
	elif core.state==Addon.FETCH:
		core.cancel()
	elif not _asked:
		_asked = true
	else:
		_asked = false
		core.fetch()
	_refresh()


func _process(_delta: float) -> void:
	if not visible:
		return
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0 or player.global_position.distance_to(at)>6.0 or _entry().is_empty():
		world._show_panel(null)
		return
	_refresh()


func _refresh() -> void:
	var core: Node = tv.addon()
	var tube := _tube()
	var on: bool = _entry().get("on",false)
	var live: bool = is_instance_valid(tv.view) and int(tv.here.get("id",0))==id and tv.here.get("key","")==key
	_title.text = "Fernseher" if tube.is_empty() or not on else str(tube.title) if str(tube.title)!="" else "YouTube"
	tv.face.visible = live
	_power.text = "Ausschalten" if on else "Einschalten"
	_steps.visible = on and not tube.is_empty()
	_pause.text = "Pause" if tube.get("play",false) else "Weiter abspielen"
	_bar.visible = core.state in [Addon.FETCH,Addon.CHECK,Addon.UNPACK]
	_bar.value = core.progress()
	_load.visible = core.state in [Addon.MISSING,Addon.FAILED,Addon.FETCH] and Addon.system()!="" or core.state==Addon.READY and core.distrusted()
	match core.state:
		Addon.READY:
			_info.text = "Beim letzten Mal ist das Spiel gleich nach dem Einschalten von YouTube beendet worden." if core.distrusted() else tv.trouble if tv.trouble!="" else ("" if live and tv.page.get("ready",false) else "YouTube wird geladen …" if live else "")
			_load.text = "Trotzdem noch einmal versuchen"
		Addon.FETCH:
			_info.text = "Lädt: %d von %d MB. Du kannst weiterspielen." % [core.progress()*Addon.BYTES/1.0e6,Addon.BYTES/1.0e6]
			_load.text = "Abbrechen"
		Addon.CHECK: _info.text = "Prüft die Datei … %d %%" % (core.progress()*100.0)
		Addon.UNPACK: _info.text = "Packt aus. Das dauert ein bis zwei Minuten."
		_:
			_info.text = "YouTube geht auf diesem System nicht." if Addon.system()=="" else core.note if core.state==Addon.FAILED else "Für YouTube braucht das Spiel einmalig eine Browser-Erweiterung (gdCEF, von der GitHub-Seite des Entwicklers). Download 980 MB, danach belegt sie auf dem Steam Deck etwa 1,5 GB, unter Windows 0,4 GB. Jeder Spieler lädt sie selbst."
			_load.text = "Jetzt 980 MB herunterladen" if _asked else "Erweiterung holen"
	_info.visible = _info.text!=""
	if link.text=="" and _hint.text=="":
		_hint.text = "Alle im Raum sehen dasselbe. YouTube zeigt eigene Werbung, dafür kannst du im Bild klicken. Gehst du weg, hält das Video an."
	reset_size()
	position = ((get_viewport().get_visible_rect().size-size)*0.5).max(Vector2(8,8))


func handle(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		world._show_panel(null)
