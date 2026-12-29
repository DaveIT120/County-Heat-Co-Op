extends "res://security_games/security_game.gd"
## Wachdrohne: Funk übernommen, jetzt sanft auf der Ladeplatte landen.

var at := Vector2(120,60)
var speed := Vector2.ZERO
var keys := {}
var pad := 400.0
var wind := 0.0


func _init() -> void:
	super()
	title = "Drohne landen"


func _begin() -> void:
	pad = randf_range(330.0,500.0)
	wind = randf_range(-1.0,1.0)
	_restart()
	say("Du hast die Steuerung. Setz sie langsam auf die Ladeplatte.")
	hint.text = "[Leertaste] oder Maus halten: Schub · [A]/[D] neigen"


func _restart() -> void:
	at = Vector2(100,70)
	speed = Vector2(30,0)


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		keys[event.keycode] = event.pressed
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		keys[KEY_SPACE] = event.pressed


func half() -> float:
	return 58.0-level*14.0


func _tick(delta: float) -> void:
	var tilt := float(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false))-float(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
	speed.x += (tilt*150.0+wind*level*26.0)*delta
	speed.y += (95.0-(235.0 if keys.get(KEY_SPACE,false) else 0.0))*delta
	speed.x *= exp(-0.5*delta)
	at += speed*delta
	at.x = clampf(at.x,30.0,570.0)
	if at.x in [30.0,570.0]:
		speed.x = 0.0
	if at.y<30.0:
		at.y = 30.0
		speed.y = maxf(0.0,speed.y)
	meter.value = clampf(1.0-absf(at.x-pad)/300.0,0.0,1.0)*clampf(at.y/262.0,0.0,1.0)
	if at.y>=262.0:
		if absf(at.x-pad)<half() and speed.y<92.0 and absf(speed.x)<70.0:
			at.y = 262.0
			solved("Gelandet. Rotoren aus.")
		else:
			burst(at,ORANGE,22,220.0)
			var why := "Zu schnell!" if absf(at.x-pad)<half() else "Neben der Platte!"
			_restart()
			miss(why)


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#10202a"))
	for i in 7:
		c.draw_line(Vector2(0,i*46),Vector2(size.x,i*46),Color(0.5,0.8,1,0.06),1.0)
		c.draw_line(Vector2(i*100,0),Vector2(i*100,size.y),Color(0.5,0.8,1,0.06),1.0)
	c.draw_rect(Rect2(0,282,size.x,40),Color("#263238"))
	c.draw_rect(Rect2(pad-half(),274,half()*2,10),GOOD if fmod(time,0.8)<0.5 else GOOD.darkened(0.3))
	label(c,Vector2(pad,304),"LADEN",GOOD,14)
	var tilt := clampf(speed.x/240.0,-0.4,0.4)
	var side := Vector2.RIGHT.rotated(tilt)
	c.draw_line(at-side*34,at+side*34,Color("#8fa0a8"),5.0)
	c.draw_line(at-side*14+Vector2(0,5),at+side*14+Vector2(0,5),Color("#dfe6e9"),16.0)
	c.draw_circle(at+Vector2(0,13),5,RED)
	for end: float in [-34.0,34.0]:
		var hub := at+side*end-Vector2(0,6)
		var blade := 20.0*absf(sin(time*31.0+end))+4.0
		c.draw_line(hub-side*blade,hub+side*blade,Color(0.8,0.9,1,0.7),3.0)
		if keys.get(KEY_SPACE,false):
			c.draw_line(hub+Vector2(0,14),hub+Vector2(0,34+sin(time*40.0)*6.0),Color(0.6,0.85,1,0.3),9.0)
	var fall := speed.y
	label(c,Vector2(70,30),"Sinken %d" % int(maxf(fall,0.0)),RED if fall>=92.0 else GOOD,15)
