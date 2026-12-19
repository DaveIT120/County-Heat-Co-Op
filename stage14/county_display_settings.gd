extends RefCounted
## Anzeige-Einstellung im Einstellungsmenü: Randloses Vollbild (Standard), Vollbild (exklusiv) oder
## Fenster. Wird in user://county_display.cfg gespeichert und beim Start angewendet.
## Exklusives Vollbild kann unter Windows ein paar FPS bringen, weil das Bild am Desktop-Compositor
## vorbei direkt auf den Bildschirm geht; randlos ist dafür beim Alt-Tab angenehmer.

const FILE := "user://county_display.cfg"
const MODES := ["borderless", "fullscreen", "windowed"]
const NAMES := {"borderless": "Randloses Vollbild", "fullscreen": "Vollbild (exklusiv)", "windowed": "Fenster"}


static func setup(fields: VBoxContainer) -> void:
	var saved := ConfigFile.new()
	saved.load(FILE)
	var mode := String(saved.get_value("display", "mode", "borderless"))
	if not mode in MODES:
		mode = "borderless"
	var title := Label.new()
	title.text = "Anzeige"
	fields.add_child(title)
	fields.move_child(title, 1)
	var choice := OptionButton.new()
	for index in MODES.size():
		choice.add_item(NAMES[MODES[index]], index)
	choice.select(MODES.find(mode))
	choice.custom_minimum_size = Vector2(220, 0)
	fields.add_child(choice)
	fields.move_child(choice, 2)
	choice.item_selected.connect(func(index: int) -> void:
		saved.set_value("display", "mode", MODES[index])
		saved.save(FILE)
		apply(MODES[index]))
	apply(mode)


static func apply(mode: String) -> void:
	# Im Headless-Betrieb (Tests, Server) gibt es kein Fenster.
	if DisplayServer.get_name() == "headless":
		return
	match mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"windowed":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var screen := DisplayServer.window_get_current_screen()
			var area := DisplayServer.screen_get_usable_rect(screen)
			var size := Vector2i(int(area.size.x * 0.8), int(area.size.y * 0.8))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(area.position + (area.size - size) / 2)
		_:
			# In Godot 4 ist WINDOW_MODE_FULLSCREEN das randlose Vollbild.
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
