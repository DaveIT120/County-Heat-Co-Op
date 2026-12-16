extends "res://heist_central/minigames/minigame.gd"
## Maulwurf warten: Kühlmittel nachpumpen. Leertaste (oder Maustaste) gedrückt halten pumpt,
## loslassen lässt den Druck fallen. Die Nadel im wandernden grünen Feld halten, bis der Tank
## voll ist. Überdruck im roten Bereich: Dampfstoß, ein Teil läuft wieder raus.

var pressure := 0.2
var velocity := 0.0
var fill := 0.0
var pumping := false
var pump := 0.0
var band := 0.55


func _init() -> void:
	super()
	title = "Maulwurf warten"


func _begin() -> void:
	pressure = 0.15
	velocity = 0.0
	fill = 0.0
	say("Vesper: Kühlmittel, nicht Gebete. Und nicht zu viel Druck, er ist alt.")
	hint.text = "[Leertaste] oder linke Maustaste halten = pumpen · Nadel im grünen Feld halten"


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_SPACE and not event.echo:
		pumping = event.pressed
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		pumping = event.pressed


func _tick(delta: float) -> void:
	band = 0.55+sin(time*0.55)*0.18
	velocity += (0.9 if pumping else -0.55)*delta
	velocity *= 0.92
	pressure = clampf(pressure+velocity*delta*2.2,0.0,1.0)
	pump = move_toward(pump,1.0 if pumping else 0.0,delta*(6.0 if pumping else 3.0))
	if pumping and fposmod(time,0.35)<delta:
		sound(&"heist_pump",-10.0,0.9+pressure*0.3)
	if absf(pressure-band)<0.08:
		fill = minf(1.0,fill+delta*0.22)
		if fposmod(time,0.2)<delta:
			burst(Vector2(470,260-fill*150),Color("#6fd0e8"),2,40.0,60.0,0.4)
	if pressure>0.93:
		pressure = 0.55
		velocity = -1.2
		fill = maxf(0.0,fill-0.18)
		flash(Color.WHITE,0.7)
		burst(Vector2(250,90),Color(0.9,0.95,1.0,0.8),30,220.0,-80.0,1.0)
		sound(&"heist_steam",-4.0)
		say("Vesper: Sachte! Er ist alt, nicht taub.")
	meter.value = fill
	if fill>=1.0:
		win("Vesper: Läuft wieder. Hört ihr das? Das ist Fortschritt.")


func _paint(c: Control,size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#1f2224"))
	# Manometer.
	var center := Vector2(220,175)
	c.draw_circle(center,120,Color("#2e2a23"))
	c.draw_circle(center,108,PAPER)
	var start := PI*0.8
	var sweep := PI*1.4
	c.draw_arc(center,92,start+sweep*(band-0.08),start+sweep*(band+0.08),24,GOOD,16.0)
	c.draw_arc(center,92,start+sweep*0.93,start+sweep,12,DANGER,16.0)
	for i in 11:
		var a := start+sweep*i/10.0
		c.draw_line(center+Vector2(cos(a),sin(a))*78,center+Vector2(cos(a),sin(a))*100,INK,2.0)
	var needle := start+sweep*pressure
	c.draw_line(center,center+Vector2(cos(needle),sin(needle))*96,DANGER.darkened(0.2),4.0)
	c.draw_circle(center,10,INK)
	label(c,center+Vector2(0,60),"bar",INK,14)
	# Tank mit Füllstand.
	var tank := Rect2(440,90,70,180)
	c.draw_rect(tank,Color("#3a3f42"))
	c.draw_rect(Rect2(tank.position.x+6,tank.end.y-6-(tank.size.y-12)*fill,tank.size.x-12,(tank.size.y-12)*fill),Color("#3fa7c4"))
	c.draw_rect(tank,Color("#9aa3a8"),false,3.0)
	label(c,Vector2(475,290),"Kühlmittel",PAPER,13)
	# Handpumpe.
	var base := Vector2(370,280)
	var handle := base+Vector2(0,-110+pump*60)
	c.draw_rect(Rect2(base-Vector2(14,80),Vector2(28,80)),Color("#6b6f72"))
	c.draw_line(base+Vector2(0,-80),handle,Color("#b9bdc0"),6.0)
	c.draw_line(handle-Vector2(30,0),handle+Vector2(30,0),Color("#7a2a22"),10.0)
	c.draw_line(base+Vector2(14,-20),Vector2(440,250),Color("#2c2f31"),6.0)
