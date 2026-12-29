extends "res://security_games/security_game.gd"
## Bewegungsmelder: die Hand mit dem Klebeband nur bewegen, solange das Auge zu ist.

var hand := 0.0
var pace := 0.0
var holding := false
var eye := 0.0
var phase := 1.0
var watching := false


func _init() -> void:
	super()
	title = "Stillhalten"


func _begin() -> void:
	hand = 0.0
	pace = 0.0
	holding = false
	watching = false
	phase = 1.3
	eye = 0.0
	say("Beweg dich nur, wenn das Auge zu ist. Es zuckt, bevor es aufgeht.")
	hint.text = "[Leertaste] oder Maus halten: Hand nach vorn"


func _input_game(event: InputEvent) -> void:
	if pressed(event):
		holding = true
	elif released(event):
		holding = false


func _tick(delta: float) -> void:
	phase -= delta
	if phase<=0.0:
		watching = not watching
		phase = randf_range(0.7,1.2) if watching else randf_range(1.1,2.0)-level*0.3
	eye = move_toward(eye,1.0 if watching else 0.0,delta*9.0)
	pace = move_toward(pace,1.0 if holding else 0.0,delta*(3.0 if holding else 7.0))
	hand += pace*delta/2.6
	meter.value = hand
	if hand>=1.0:
		solved("Klebeband drauf. Es sieht nur noch schwarz.")
	elif eye>0.85 and pace>0.12:
		holding = false
		pace = 0.0
		hand = maxf(0.0,hand-0.22)
		miss("Es hat die Bewegung gesehen!")


func warning() -> bool:
	return not watching and phase<0.42


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	var at := Vector2(470,150)
	c.draw_rect(Rect2(at-Vector2(70,100),Vector2(140,200)),Color("#e6e6e0"))
	c.draw_rect(Rect2(at-Vector2(70,100),Vector2(140,200)),Color("#9aa4a6"),false,3.0)
	var twitch := sin(time*50.0)*3.0 if warning() else 0.0
	c.draw_circle(at,48,Color("#20282b"))
	c.draw_circle(at+Vector2(twitch,0),40,RED.lerp(Color("#5a1f1c"),1.0-eye))
	c.draw_circle(at+Vector2(twitch,0),16,Color("#160606"))
	# Lider
	var lid := 46.0*(1.0-eye*0.95)+(sin(time*50.0)*4.0 if warning() else 0.0)
	c.draw_rect(Rect2(at-Vector2(50,50),Vector2(100,lid)),Color("#c9cbc4"))
	c.draw_rect(Rect2(at+Vector2(-50,50-lid),Vector2(100,lid)),Color("#bfc2ba"))
	if watching or eye>0.4:
		c.draw_colored_polygon(PackedVector2Array([at+Vector2(-40,0),Vector2(20,60),Vector2(20,260)]),Color(1,0.25,0.2,0.12*eye))
	# Hand mit Klebeband
	var tip := Vector2(lerpf(70,420,hand),176+sin(time*9.0)*3.0*pace)
	c.draw_line(Vector2(-20,300),tip,Color("#5a4632"),34.0)
	c.draw_circle(tip,22,Color("#c79a78"))
	c.draw_rect(Rect2(tip+Vector2(8,-26),Vector2(24,40)),Color("#2b2f31"))
	label(c,Vector2(150,40),"STILL!" if watching else "Achtung …" if warning() else "Los",RED if watching else ORANGE if warning() else GOOD,24)
