extends Control
## Teil selbst einbauen: öffnet das passende Minispiel (car_games/) und meldet, wenn es geschafft ist.

signal completed(item: StringName)
signal cancelled
## Tanken abgebrochen: Was schon drin ist, bleibt drin.
signal stopped_early(item: StringName, level: float)

const Catalog := preload("res://weapon_catalog.gd")
const Parts := preload("res://vehicle_parts.gd")
const Car := preload("res://field_car.gd")
const GAMES := {
	&"fasteners":"res://car_games/panel_game.gd",&"spark_plug":"res://car_games/plug_game.gd",
	&"drive_belt":"res://car_games/belt_game.gd",&"fuel_line":"res://car_games/pipe_game.gd",
	&"engine_block":"res://car_games/engine_game.gd",&"fuel_can":"res://car_games/fuel_game.gd",
	&"tires":"res://car_games/wheel_game.gd",&"windshield":"res://car_games/glass_game.gd",&"windows":"res://car_games/glass_game.gd",
}

var item: StringName
var gear: Node
var game: Control
var _title: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.color = Color(0.01,0.02,0.03,0.45)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	_title = Label.new()
	_title.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_title.offset_top = -44
	_title.offset_bottom = -16
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size",15)
	_title.add_theme_constant_override("outline_size",5)
	_title.add_theme_color_override("font_outline_color",Color.BLACK)
	add_child(_title)
	hide()
	set_process(false)


func begin(next_gear: Node, part: StringName) -> void:
	_drop_game()
	gear = next_gear
	item = part
	var spec := Parts.item(item)
	_title.text = "%s · %s%s     [Esc] Abbrechen" % [spec.name,Catalog.RARITY_NAMES[int(spec.rarity)-1],
		" · "+Car.WHEEL_NAMES[gear.service_wheel] if gear.service_wheel>=0 else ""]
	_title.add_theme_color_override("font_color",Catalog.rarity_color(spec.rarity))
	game = load(GAMES[Parts.base_id(item)]).new()
	game.item = item
	game.spec = spec
	if Parts.base_id(item)==&"fuel_can" and is_instance_valid(gear.get("service_car")):
		game.start = clampf(gear.service_car.fuel/100.0,0.0,0.97)
	game.rarity = Catalog.rarity_color(spec.rarity)
	add_child(game)
	game.mouse_filter = MOUSE_FILTER_IGNORE
	game.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_KEEP_SIZE)
	game.position = (get_viewport_rect().size-game.custom_minimum_size)*0.5
	var current := game
	game.finished.connect(func(success: bool):
		if success and is_instance_valid(current) and game==current and visible:
			completed.emit(item))
	game.open(self)
	set_process(true)


## Tankstand nach dem Minispiel in Prozent, -1 bei allen anderen Teilen.
func fuel_level() -> float:
	return game.tank*100.0 if is_instance_valid(game) and Parts.base_id(item)==&"fuel_can" else -1.0


func close() -> void:
	set_process(false)
	if is_instance_valid(game) and not game.done and Parts.base_id(item)==&"fuel_can" and fuel_level()>game.start*100.0+1.0:
		stopped_early.emit(item,fuel_level())
	_drop_game()
	if is_instance_valid(gear):
		gear.end_service_pose()
	gear = null
	item = &""


func _drop_game() -> void:
	if is_instance_valid(game):
		game.queue_free()
	game = null


func _process(_delta: float) -> void:
	if is_instance_valid(gear) and is_instance_valid(game):
		# Die Figur schraubt sichtbar mit, auch für die anderen.
		gear.service_pose = Vector2(clampf(0.08+0.84*game.meter.value+0.06*sin(game.time*5.0),0.0,1.0),Parts.motion_style(item))


func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(game) or event.is_action_pressed("pause_menu"):
		return
	game.handle(event)
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
