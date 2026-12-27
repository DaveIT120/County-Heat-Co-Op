extends "res://heist_central/minigames/minigame.gd"
## Sicherheitstechnik abschalten: Sicherungskasten mit sechs Schaltern. Die Kontrolllampen
## blinken eine Reihenfolge vor, die Schalter in genau dieser Reihenfolge umlegen.
## Zwei Runden (3, dann 4 Schritte). Ein Fehler: Kasten brummt, Runde von vorn.

var sequence: Array = []
var round_index := 0
var entered := 0
var showing := 0.0
const ROUNDS := 2
const FIRST_LENGTH := 3
const STEP_TIME := 0.8
var levers := [0.0,0.0,0.0,0.0,0.0,0.0]
var lamp := -1
var plate := "ZENTRALAMT · SICHERHEITSTECHNIK · STROMKREIS 7"


func _init() -> void:
	super()
	title = "Sicherheitstechnik abschalten"


func _begin() -> void:
	round_index = 0
	say("Vesper: Merk dir die Reihenfolge. Das Amt liebt Reihenfolgen.")
	_new_round()


func _new_round() -> void:
	sequence.clear()
	for i in FIRST_LENGTH+round_index:
		var pick := randi()%6
		# Keine direkte Wiederholung: zweimal derselbe Schalter hintereinander ist schwer zu sehen.
		while not sequence.is_empty() and pick==sequence[-1]:
			pick = randi()%6
		sequence.append(pick)
	entered = 0
	showing = 0.0
	for i in 6:
		levers[i] = 0.0
	hint.text = "Runde %d/%d · Lampen beobachten …" % [round_index+1,ROUNDS]


func _slot(i: int) -> Vector2:
	return Vector2(110+i*80,190)


func _tick(delta: float) -> void:
	if showing>=0.0:
		showing += delta
		var step := int(showing/STEP_TIME)
		lamp = sequence[step] if step<sequence.size() and fposmod(showing,STEP_TIME)<STEP_TIME*0.7 else -1
		if lamp>=0 and fposmod(showing,STEP_TIME)<delta:
			sound(&"heist_keypad_beep",-10.0,0.8+lamp*0.12)
		if step>=sequence.size():
			showing = -1.0
			lamp = -1
			hint.text = "Runde %d/%d · Schalter in derselben Reihenfolge umlegen (anklicken)" % [round_index+1,ROUNDS]
	for i in 6:
		levers[i] = move_toward(levers[i],0.0,delta*1.2) if levers[i]<0.99 else levers[i]


func _input_game(event: InputEvent) -> void:
	if showing>=0.0 or not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		return
	var at := local_mouse(event)
	for i in 6:
		if Rect2(_slot(i)-Vector2(28,70),Vector2(56,140)).has_point(at):
			if sequence[entered]==i:
				levers[i] = 0.98
				entered += 1
				sound(&"heist_breaker",-6.0,0.9+0.05*entered)
				meter.value = (round_index+float(entered)/sequence.size())/float(ROUNDS)
				if entered>=sequence.size():
					round_index += 1
					if round_index>=ROUNDS:
						win("Vesper: Dunkel. Herrlich. So mag ich Behörden.")
					else:
						say("Vesper: Weiter. Letzte Reihe, dann ist es dunkel.")
						get_tree().create_timer(0.8).timeout.connect(_new_round)
			else:
				flash(Color("#9fd0ff"),1.0)
				burst(_slot(i)+Vector2(0,-40),Color("#cfe8ff"),20,240.0,180.0,0.5)
				sound(&"heist_keypad_error",-5.0)
				say("Vesper: Falsch. Noch mal, und diesmal mit Gedächtnis.")
				get_tree().create_timer(0.6).timeout.connect(_new_round)
				showing = 99.0
			return


func _paint(c: Control,size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#2a2d2f"))
	var box := Rect2(50,40,size.x-100,size.y-70)
	c.draw_rect(box,Color("#5d6366"))
	c.draw_rect(box.grow(-8),Color("#484d50"))
	label(c,Vector2(size.x*0.5,66),plate,Color("#e7d58a"),13)
	for i in 6:
		var at := _slot(i)
		var glow := lamp==i
		c.draw_circle(at+Vector2(0,-92),13,Color("#ffcf4a") if glow else Color("#5a4a20"))
		if glow:
			c.draw_circle(at+Vector2(0,-92),24,Color(1,0.85,0.3,0.25))
		c.draw_rect(Rect2(at-Vector2(22,60),Vector2(44,120)),Color("#2b2e30"))
		var down: float = levers[i]
		var knob := at+Vector2(0,-38+76*down)
		c.draw_line(at,knob,Color("#bfc4c6"),8.0)
		c.draw_rect(Rect2(knob-Vector2(18,11),Vector2(36,22)),Color("#c23a28") if down<0.5 else Color("#3f8a4a"))
		label(c,at+Vector2(0,82),"F%d" % (i+1),Color("#d9d2bf"),14)
	for k in sequence.size():
		var done_step := k<entered and showing<0.0
		c.draw_circle(Vector2(size.x*0.5-(sequence.size()-1)*14+k*28,size.y-18),7,GOOD if done_step else Color("#6d6f70"))
