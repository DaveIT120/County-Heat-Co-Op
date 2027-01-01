extends Control
## Gestorben in der Anlage: sofort noch einmal oder zurück nach County Heat. Bis zur Wahl bleibt man liegen.
const WAIT := 0.9

var world: Node3D
var facility: Node3D
var _since := 0.0
var _choice := ""
var _fate := Label.new()
var _retry := Button.new()
var _home := Button.new()


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Nochmal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.0,0.0,0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation",14)
	add_child(box)
	_fate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fate.add_theme_font_size_override("font_size",26)
	_fate.add_theme_color_override("font_color",Color("#e8e4da"))
	_fate.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
	_fate.add_theme_constant_override("outline_size",7)
	box.add_child(_fate)
	for entry: Array in [[_retry,"Nochmal","nochmal"],[_home,"Zurück nach County Heat","heim"]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.custom_minimum_size = Vector2(420,62)
		button.add_theme_font_size_override("font_size",24)
		button.pressed.connect(choose.bind(entry[2]))
		box.add_child(button)
	hide()


## Liegt der eigene Spieler tot in der Anlage und hat noch nicht gewählt?
func holds(player: CharacterBody3D) -> bool:
	return _choice=="" and player.health<=0 and facility.contains(player.global_position) and not world.train_view


func tick(player: CharacterBody3D, delta: float) -> void:
	if player.health>0:
		_since = 0.0
		if _choice!="heim":
			_choice = ""
		if visible:
			# Ein Mitspieler hat ihn aufgeweckt.
			world._show_panel(null)
		return
	if not holds(player):
		return
	_since += delta
	if _since>=WAIT and not visible and world._active_panel==null:
		_fate.text = facility.horror.DEATHS.pick_random() % facility.horror.number
		world._show_panel(self)
		_retry.grab_focus()


func choose(what: String) -> void:
	var player: CharacterBody3D = facility._me()
	if not player or not holds(player):
		return
	_choice = what
	world._show_panel(null)
	player._respawn_after = 0.0


## Von player.gd beim Aufstehen gefragt. true: Es geht in der Anlage weiter.
func restart(player: CharacterBody3D) -> bool:
	var again := _choice=="nochmal"
	if again:
		_choice = ""
		facility.retry(player)
	return again


## Wer selbst gehen wollte, braucht keinen Nachruf mehr.
func went_home() -> bool:
	var left := _choice=="heim"
	_choice = ""
	return left
