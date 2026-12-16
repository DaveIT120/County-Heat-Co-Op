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
var _pressed := false
const BAND := 0.10


func _init() -> void:
	super()
	title = "Maulwurf warten"


func _begin() -> void:
	pressure = 0.15
	velocity = 0.0
	fill = 0.0
	say("Vesper: Kühlmittel, nicht Gebete. Und nicht zu viel Druck, er ist alt.")
	hint.text = "[Leertaste], [W] oder linke Maustaste halten = pumpen, loslassen = Druck ablassen · Nadel im hellgrünen Feld halten"


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode in [KEY_SPACE,KEY_W,KEY_UP] and not event.echo:
		_pressed = event.pressed
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_pressed = event.pressed


func _tick(delta: float) -> void:
	# Zustand zusätzlich abfragen: Geht ein Loslassen-Ereignis verloren (Fokuswechsel, Klick außerhalb),
	# bleibt die Pumpe sonst ewig gedrückt und der Kessel bläst nur noch ab.
	if is_inside_tree() and DisplayServer.get_name()!="headless":
		_pressed = _pressed and (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W)
			or Input.is_physical_key_pressed(KEY_UP) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	pumping = _pressed
	band = 0.55+sin(time*0.45)*0.15
	# Bildratenunabhängig: Druckänderung folgt dem Pumpen weich (kein Überschwingen bei 144 Hz).
	velocity = lerpf(velocity,0.55 if pumping else -0.35,1.0-exp(-6.0*delta))
	pressure = clampf(pressure+velocity*delta,0.0,1.0)
	pump = move_toward(pump,1.0 if pumping else 0.0,delta*(6.0 if pumping else 3.0))
	if pumping and fposmod(time,0.35)<delta:
		sound(&"heist_pump",-10.0,0.9+pressure*0.3)
	var off := absf(pressure-band)
	if off<BAND:
		fill = minf(1.0,fill+delta*0.25)
		if fposmod(time,0.2)<delta:
			burst(Vector2(470,260-fill*150),Color("#6fd0e8"),2,40.0,60.0,0.4)
	elif off<BAND*1.8:
		fill = minf(1.0,fill+delta*0.07)
	if pressure>0.93:
		pressure = 0.6
		velocity = -0.6
		fill = maxf(0.0,fill-0.12)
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
	var hit := absf(pressure-band)<BAND
	c.draw_arc(center,92,start+sweep*(band-BAND*1.8),start+sweep*(band+BAND*1.8),24,GOOD.darkened(0.55),16.0)
	c.draw_arc(center,92,start+sweep*(band-BAND),start+sweep*(band+BAND),24,GOOD.lightened(0.25) if hit else GOOD,18.0 if hit else 16.0)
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
