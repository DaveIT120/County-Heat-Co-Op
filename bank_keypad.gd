extends PanelContainer

signal submitted(action: StringName, digits: String)
signal closed
var target: StringName
var entry := LineEdit.new()
var message := Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var column := VBoxContainer.new()
	add_child(column)
	message.text = "Tresor · vierstelligen Code eingeben"
	column.add_child(message)
	entry.max_length = 4
	entry.placeholder_text = "0000"
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(entry)
	entry.text_submitted.connect(func(_value): submit())
	var confirm := Button.new()
	confirm.text = "Entriegeln"
	confirm.pressed.connect(submit)
	column.add_child(confirm)
	var back := Button.new()
	back.text = "Abbrechen"
	back.pressed.connect(func(): closed.emit())
	column.add_child(back)
	hide()


func begin(action: StringName, title := "Tresor · vierstelligen Code eingeben") -> void:
	target = action
	entry.clear()
	message.text = title
	entry.grab_focus()


func submit() -> void:
	if entry.text.length()==4 and entry.text.is_valid_int() and entry.text.substr(0,1) not in ["+","-"]:
		submitted.emit(target,entry.text)
	else:
		message.text = "Vier Ziffern eingeben."
