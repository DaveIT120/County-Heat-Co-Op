extends "res://security_games/security_game.gd"
## Kamera: ein leeres Bild aufnehmen und als Schleife einspielen. Nur aufnehmen, solange niemand durchs Bild läuft.

const NEED := 2.4
var tape := 0.0
var holding := false
var walkers: Array[Dictionary] = []
var wait := 0.9
var grace := 0.0


func _init() -> void:
	super()
	title = "Standbild einspielen"


func _begin() -> void:
	tape = 0.0
	holding = false
	walkers.clear()
	wait = 1.0
	say("Nimm ein leeres Bild auf. Läuft jemand hinein, sofort loslassen.")
	hint.text = "[Leertaste] oder Maus halten: aufnehmen"


func _input_game(event: InputEvent) -> void:
	if pressed(event):
		holding = true
	elif released(event):
		holding = false


## Jemand im Bildausschnitt?
func seen() -> bool:
	return walkers.any(func(man): return man.x>150.0 and man.x<450.0)


func _tick(delta: float) -> void:
	wait -= delta
	if wait<=0.0:
		var way := 1.0 if randf()<0.5 else -1.0
		walkers.append({"x":300.0-way*260.0,"way":way,"pace":randf_range(190.0,250.0)+level*70.0,"tint":Color.from_hsv(randf(),0.35,0.55)})
		wait = randf_range(2.3,3.2)-level*0.5
	for man in walkers:
		man.x += man.way*man.pace*delta
	walkers = walkers.filter(func(man): return man.x>30.0 and man.x<570.0)
	grace = maxf(0.0,grace-delta)
	if holding:
		if seen():
			holding = false
			tape = maxf(0.0,tape-0.5)
			grace = 0.5
			miss("Da ist jemand im Bild. So merkt es jeder!")
		elif grace<=0.0:
			tape += delta
			if int(tape*6.0)!=int((tape-delta)*6.0):
				sound(&"heist_keypad_beep",-20.0,1.6)
	meter.value = tape/NEED
	if tape>=NEED:
		solved("Die Schleife läuft. Die Kamera sieht nur noch ein leeres Zimmer.")


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1113"))
	# Außenrand: hier sieht man die Leute schon kommen.
	c.draw_rect(Rect2(30,40,540,240),Color("#1a2226"))
	var screen := Rect2(150,40,300,240)
	c.draw_rect(screen,Color("#33443f"))
	c.draw_rect(Rect2(150,210,300,70),Color("#273431"))
	c.draw_rect(Rect2(190,120,60,90),Color("#22302c"))
	c.draw_rect(Rect2(340,150,80,60),Color("#2a3a35"))
	for man in walkers:
		var at := Vector2(man.x,232)
		var tint: Color = man.tint if man.x>150.0 and man.x<450.0 else man.tint.darkened(0.55)
		var swing := sin(time*11.0)*9.0
		c.draw_line(at,at+Vector2(swing,30),tint.darkened(0.3),7.0)
		c.draw_line(at,at+Vector2(-swing,30),tint.darkened(0.3),7.0)
		c.draw_rect(Rect2(at-Vector2(11,42),Vector2(22,44)),tint)
		c.draw_circle(at-Vector2(0,53),10,Color("#c79a78") if tint==man.tint else Color("#5d4a3c"))
	for i in 24:
		c.draw_line(Vector2(150,40+i*10),Vector2(450,40+i*10),Color(0,0,0,0.13),2.0)
	c.draw_rect(screen,RED if seen() else GOOD,false,3.0)
	if holding and fmod(time,0.6)<0.4:
		c.draw_circle(Vector2(170,60),7,RED)
		label(c,Vector2(202,66),"REC",RED,15)
	# Bandspulen
	for x in [62.0,538.0]:
		c.draw_circle(Vector2(x,262),26,Color("#0b0e10"))
		for k in 3:
			c.draw_line(Vector2(x,262),Vector2(x,262)+Vector2.from_angle(tape*6.0+k*TAU/3.0)*22.0,METAL,4.0)
	label(c,Vector2(300,304),"Aufnahme %.1f / %.1f s" % [minf(tape,NEED),NEED],Color("#cfe0da"),15)
