extends "res://car_games/car_game.gd"
## Grundgerüst der Minispiele an den Schaltkästen der Sicherheitsgeräte. Drei Fehler, dann schlägt das Gerät an.
## level: 0 (leichtes Haus) bis 1 (schwerstes). finished(false) heißt: verpatzt.

signal slipped()

const RED := Color("#ff5a4d")
const CYAN := Color("#6fd6ff")
const LIVES := 3

var level := 0.5
var mistakes := 0


func _init() -> void:
	super()
	var style: StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	style.border_color = RED
	add_theme_stylebox_override("panel",style)
	(get_child(0).get_node("Titel") as Label).add_theme_color_override("font_color",Color("#ffb3a8"))
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOOD
	fill.set_corner_radius_all(4)
	meter.add_theme_stylebox_override("fill",fill)


func open(host: Node) -> void:
	mistakes = 0
	super(host)


## Ein Fehler. true = es war der letzte.
func miss(line: String) -> bool:
	if done:
		return true
	mistakes += 1
	bad(line)
	slipped.emit()
	if mistakes<LIVES:
		return false
	done = true
	say("Zu viele Fehler. Das Gerät schlägt an!")
	sound(&"heist_keypad_error",-4.0)
	get_tree().create_timer(0.7).timeout.connect(func(): finished.emit(false))
	return true


func solved(line: String) -> void:
	if done:
		return
	done = true
	meter.value = 1.0
	say(line)
	flash(GOOD)
	sound(&"heist_skill_done",-7.0)
	get_tree().create_timer(0.6).timeout.connect(func(): finished.emit(true))


func _paint_frame() -> void:
	super()
	# Übrige Versuche oben rechts.
	for i in LIVES:
		var at := Vector2(canvas.size.x-18-i*20,16)
		canvas.draw_circle(at,7,Color("#101518"))
		canvas.draw_circle(at,5,GOOD if i<LIVES-mistakes else Color("#5a2a28"))


func clicked(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
