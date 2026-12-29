extends "res://security_games/security_game.gd"
## Nebelkanone: den Tank langsam ablassen. Zu wenig dauert, zu viel zischt.

var tank := 1.0
var pressure := 0.2
var holding := false
var band := 0.55
var rest := 0.0


func _init() -> void:
	super()
	title = "Tank ablassen"


func _begin() -> void:
	tank = 1.0
	pressure = 0.2
	band = 0.55
	holding = false
	rest = 0.0
	say("Halt den Zeiger im grünen Bereich, bis der Tank leer ist.")
	hint.text = "[Leertaste] oder Maus halten: Ventil auf. Loslassen: zu"


func _input_game(event: InputEvent) -> void:
	if pressed(event):
		holding = true
	elif released(event):
		holding = false


func width() -> float:
	return 0.15-level*0.04


func _tick(delta: float) -> void:
	rest = maxf(0.0,rest-delta)
	band = 0.52+0.17*sin(time*0.9)
	pressure = clampf(pressure+((0.75+level*0.2) if holding and rest<=0.0 else -0.62)*delta,0.0,1.0)
	if absf(pressure-band)<width():
		tank -= delta/3.8
		if fmod(time,0.25)<delta:
			burst(Vector2(424,176),Color(0.8,0.85,0.88,0.7),3,60.0,-60.0,0.9)
	if pressure>0.93:
		pressure = 0.3
		rest = 0.5
		tank = minf(1.0,tank+0.15)
		burst(Vector2(424,176),Color(0.85,0.9,0.92),30,260.0,-40.0,1.2)
		miss("Das hat laut gezischt!")
	meter.value = 1.0-tank
	if tank<=0.0:
		solved("Der Tank ist leer. Es kommt nur noch Luft.")


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	dial(c,Vector2(160,160),100,pressure,band-width(),band+width())
	label(c,Vector2(160,300),"Druck",Color("#aeb7bc"),15)
	c.draw_rect(Rect2(450,60,100,220),Color("#12181b"))
	c.draw_rect(Rect2(456,66+208*(1.0-tank),88,208*tank),Color("#b9c8cf"))
	for i in 5:
		c.draw_line(Vector2(450,76+i*46),Vector2(466,76+i*46),METAL,2.0)
	c.draw_rect(Rect2(400,164,52,24),METAL.darkened(0.3))
	var turn := pressure*4.0
	c.draw_circle(Vector2(360,176),36,Color("#a23a30"))
	c.draw_circle(Vector2(360,176),26,Color("#2b3439"))
	for i in 4:
		c.draw_line(Vector2(360,176),Vector2(360,176)+Vector2.from_angle(turn+i*PI*0.5)*32.0,Color("#c4483c"),7.0)
