extends "res://security_games/security_game.gd"
## Stolperdraht: Draht unter gleicher Spannung halten, während die Zange zudrückt.

var pull := 0.0
var speed := 0.0
var cut := 0.0
var keys := {}
var calm := 1.0


func _init() -> void:
	super()
	title = "Draht durchtrennen"


func _begin() -> void:
	pull = 0.0
	speed = 0.0
	cut = 0.0
	calm = 0.8
	keys.clear()
	say("Halt die Spannung in der Mitte, bis die Zange durch ist.")
	hint.text = "[A] lockern   [D] spannen"


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		keys[event.keycode] = event.pressed


func _tick(delta: float) -> void:
	calm = maxf(0.0,calm-delta)
	var hand := float(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false))-float(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
	# Der Draht will immer weiter in die Richtung, in die er schon zieht.
	if calm<=0.0:
		speed += (pull*(0.9+level*0.5)+sin(time*1.7)*0.35+hand*2.6)*delta
		speed *= exp(-1.6*delta)
		pull += speed*delta*2.0
	if absf(pull)<0.42:
		cut += delta/3.6
		if int(cut*9.0)!=int((cut-delta/3.6)*9.0):
			sound(&"heist_grate_bolt",-22.0,1.8)
	meter.value = cut
	if absf(pull)>=1.0:
		pull = 0.0
		speed = 0.0
		calm = 0.8
		cut = maxf(0.0,cut-0.2)
		miss("Die Dosen klappern! Ruhiger.")
	elif cut>=1.0:
		burst(Vector2(300,150),Color("#d8dfe2"),14,160.0)
		solved("Durch. Und kein Mucks.")


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size,Color("#3a3228"))
	var sag := -pull*46.0
	var shake := sin(time*40.0)*maxf(0.0,absf(pull)-0.4)*6.0
	var middle := Vector2(300,150+sag+shake)
	for x in [50.0,550.0]:
		c.draw_rect(Rect2(x-12,70,24,190),Color("#7a5b35"))
	var gap := 0.0 if cut<1.0 else 40.0
	c.draw_line(Vector2(50,150),middle-Vector2(gap,-gap),Color("#d8dfe2"),3.0,true)
	c.draw_line(middle+Vector2(gap,gap),Vector2(550,150),Color("#d8dfe2"),3.0,true)
	for i in 3:
		var can := Vector2(470+i*24,170+sag*0.3+sin(time*30.0+i)*shake)
		c.draw_rect(Rect2(can,Vector2(18,26)),Color("#a7473a") if i%2 else Color("#b9bec0"))
	# Zange
	var open := lerpf(0.55,0.04,cut)
	for side in [-1.0,1.0]:
		var way := Vector2.UP.rotated(side*open)
		c.draw_line(middle+Vector2(0,22),middle+Vector2(0,22)+way*34.0,METAL,9.0)
		c.draw_line(middle+Vector2(0,22),middle+Vector2(0,22)-way.rotated(-side*0.1)*92.0,Color("#c2432f"),12.0)
	# Anzeige
	var bar := Rect2(110,286,380,14)
	c.draw_rect(bar,Color("#5a2a28"))
	c.draw_rect(Rect2(300-190*0.42,286,380*0.42,14),GOOD.darkened(0.25))
	c.draw_rect(Rect2(300+pull*190-4,280,8,26),Color.WHITE)
