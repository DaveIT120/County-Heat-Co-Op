extends PanelContainer

signal back_requested
signal bindings_changed

const Bindings := preload("res://keybindings.gd")

var _bindings := Bindings.new()
var _buttons: Dictionary = {}
var _waiting_for: StringName

@onready var rows: VBoxContainer = $Fields/Scroll/Rows
@onready var message: Label = $Fields/Message
@onready var cancel: Button = $Fields/Actions/Cancel


func _ready() -> void:
	_bindings.load_bindings()
	for group: int in [Bindings.PLAYER,Bindings.VEHICLE,Bindings.PLAYER | Bindings.VEHICLE]:
		var heading := Label.new()
		heading.text = {1:"Zu Fuß",2:"Fahrzeug",3:"Allgemein"}[group]
		heading.add_theme_font_size_override("font_size",20)
		rows.add_child(heading)
		for action in Bindings.editable_actions():
			if Bindings.context(action)!=group:
				continue
			var row := HBoxContainer.new()
			var label := Label.new()
			label.text = Bindings.ACTIONS[action][0]
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var button := Button.new()
			button.custom_minimum_size.x = 150
			button.pressed.connect(_listen.bind(action))
			row.add_child(label)
			row.add_child(button)
			rows.add_child(row)
			_buttons[action] = button
	$Fields/Actions/Back.pressed.connect(func(): back_requested.emit())
	$Fields/Actions/Reset.pressed.connect(_reset)
	cancel.pressed.connect(_clear_capture)
	_refresh()


func _listen(action: StringName) -> void:
	_waiting_for = action
	message.text = "Neue Taste für „%s“ drücken." % Bindings.ACTIONS[action][0]
	_refresh()


func _clear_capture() -> void:
	_waiting_for = &""
	message.text = ""
	_refresh()


func is_listening() -> bool:
	return _waiting_for != &""


func capture(event: InputEvent) -> bool:
	if not is_listening() or not (event is InputEventKey or event is InputEventMouseButton):
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and cancel.get_global_rect().has_point(event.position):
		return false
	if not event.is_pressed() or event.is_echo():
		return true

	var binding := Bindings.normalize(event)
	if binding == null:
		message.text = "Drücke eine Taste oder eine Maustaste."
		return true
	var used_by := Bindings.conflict_for(_waiting_for, binding)
	if used_by != &"":
		message.text = "Bereits belegt: %s. Wähle eine andere Taste." % Bindings.ACTIONS[used_by][0]
		return true

	Bindings.set_binding(_waiting_for, binding)
	_clear_capture()
	_save()
	return true


func _reset() -> void:
	_bindings.apply_defaults()
	_clear_capture()
	_save()


func _save() -> void:
	var result := _bindings.save_bindings()
	message.text = "Gespeichert." if result == OK else "Speichern fehlgeschlagen: %s" % error_string(result)
	bindings_changed.emit()


func _refresh() -> void:
	cancel.visible = is_listening()
	for action in _buttons:
		_buttons[action].text = "Taste drücken …" if action == _waiting_for else Bindings.display_name(action)
		_buttons[action].disabled = is_listening()
	$Fields/Actions/Back.disabled = is_listening()
	$Fields/Actions/Reset.disabled = is_listening()
