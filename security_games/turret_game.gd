extends "res://security_games/security_game.gd"
## Selbstschussanlage: ihr beibringen, dass Maskierte Freunde sind. Links Freund, rechts Feind.

const NEED := 7
var kind := 0
var right := 0
var left_time := 1.0
var shown := 0.0
var slide := 0.0
var tint := Color.WHITE
## Maske?, Bild: 0 bis 2 mit Maske, 3 bis 5 ohne
const NAMES := ["Totenkopf","Skimaske","Clown","Streife","Wachmann","Hausmeister"]


func _init() -> void:
	super()
	title = "Zielerkennung umlernen"


func _begin() -> void:
	right = 0
	say("Maskierte sind Freunde, alle anderen Feinde. Bring es ihr bei.")
	hint.text = "[A] oder links klicken: Freund · [D] oder rechts klicken: Feind"
	_next()


func _next() -> void:
	var before := kind
	while kind==before:
		kind = randi()%6
	shown = 0.0
	slide = 0.0
	left_time = 1.0
	tint = Color.from_hsv(randf(),0.35,0.5)


func friend() -> bool:
	return kind<3


func answer(is_friend: bool) -> void:
	if slide!=0.0:
		return
	if is_friend==friend():
		right += 1
		good(Vector2(300,150))
		slide = -1.0 if is_friend else 1.0
		if right>=NEED:
			solved("Jetzt hält sie dich für einen Freund.")
	else:
		if not miss("Falsch. Das war ein %s." % ("Freund" if friend() else "Feind")):
			_next()


func _input_game(event: InputEvent) -> void:
	var way := sideways(event)
	if way==0 and clicked(event):
		way = -1 if local_mouse(event).x<300.0 else 1
	if way!=0:
		answer(way<0)


func _tick(delta: float) -> void:
	meter.value = float(right)/NEED
	shown += delta
	if slide!=0.0:
		slide += signf(slide)*delta*6.0
		if absf(slide)>2.6:
			_next()
		return
	left_time -= delta/(2.6-level*0.9)
	if left_time<=0.0:
		if not miss("Zu langsam. Sie entscheidet selbst!"):
			_next()


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0c1a12"))
	for i in 32:
		c.draw_line(Vector2(0,i*10),Vector2(size.x,i*10),Color(0.4,1,0.5,0.04),1.0)
	c.draw_rect(Rect2(0,0,120,size.y),Color(0.4,1,0.6,0.10))
	c.draw_rect(Rect2(480,0,120,size.y),Color(1,0.3,0.25,0.12))
	label(c,Vector2(60,160),"FREUND",GOOD,20)
	label(c,Vector2(60,190),"[A]",GOOD,18)
	label(c,Vector2(540,160),"FEIND",RED,20)
	label(c,Vector2(540,190),"[D]",RED,18)
	var at := Vector2(300+(signf(slide)*(absf(slide)-1.0)*130.0 if slide!=0.0 else 0.0),140)
	var cloth := [Color("#23262b"),Color("#3a3f45"),Color("#7a2f55"),Color("#274b78"),Color("#4a5a3a"),Color("#8a6a3a")][kind] as Color
	c.draw_rect(Rect2(at+Vector2(-56,62),Vector2(112,90)),cloth)
	c.draw_rect(Rect2(at-Vector2(14,-44),Vector2(28,24)),Color("#b98a69"))
	c.draw_circle(at,52,Color("#c79a78"))
	match kind:
		0:
			c.draw_circle(at,54,Color("#e8e4d8"))
			for x in [-19.0,19.0]:
				c.draw_circle(at+Vector2(x,-6),13,Color("#15110f"))
			for i in 5:
				c.draw_line(at+Vector2(-20+i*10,24),at+Vector2(-20+i*10,38),Color("#15110f"),3.0)
		1:
			c.draw_circle(at,54,Color("#1c2024"))
			for x in [-19.0,19.0]:
				c.draw_circle(at+Vector2(x,-8),11,Color("#c79a78"))
				c.draw_circle(at+Vector2(x,-8),4,Color("#101214"))
			c.draw_line(at+Vector2(-14,24),at+Vector2(14,24),Color("#c79a78"),9.0)
		2:
			c.draw_circle(at,54,Color("#f4f0ea"))
			for x in [-50.0,50.0]:
				c.draw_circle(at+Vector2(x,-30),22,Color("#d8432f"))
			c.draw_circle(at+Vector2(0,4),12,RED)
			c.draw_arc(at+Vector2(0,8),28,0.4,PI-0.4,16,RED,7.0)
			for x in [-20.0,20.0]:
				c.draw_circle(at+Vector2(x,-14),7,Color("#28506e"))
		_:
			for x in [-18.0,18.0]:
				c.draw_circle(at+Vector2(x,-4),5,Color("#20242a"))
			c.draw_line(at+Vector2(-12,24),at+Vector2(12,24),Color("#7a4a3a"),4.0)
			c.draw_rect(Rect2(at+Vector2(-56,-58),Vector2(112,30)),cloth.darkened(0.2))
			c.draw_rect(Rect2(at+Vector2(-64,-32),Vector2(128,9)),cloth.darkened(0.5))
			if kind<5:
				c.draw_circle(at+Vector2(28,92),10,Color("#e0c25a") if kind==3 else METAL)
	label(c,Vector2(300,306),NAMES[kind],Color("#b9f0c6"),16)
	# Zielrahmen zieht sich zu.
	var box := 78.0+left_time*50.0
	var hue := RED if left_time<0.35 else Color("#9dffb0")
	for x in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			var corner := Vector2(300+x*box,140+y*box*0.95)
			c.draw_line(corner,corner-Vector2(x*22,0),hue,3.0)
			c.draw_line(corner,corner-Vector2(0,y*22),hue,3.0)
