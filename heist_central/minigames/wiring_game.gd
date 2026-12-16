extends "res://heist_central/minigames/minigame.gd"
## Sprengladung verdrahten: Vespers Schaltplan liegt als Zettel daneben (jedes Mal anders).
## Vier Drahtenden mit der Maus auf die richtigen Klemmen ziehen. Falsche Klemme: Funken und
## Rückschlag. Danach Schutzkappe hoch und den Zünder 1,5 s gedrückt halten – Countdown.

const COLORS := [Color("#d8432f"),Color("#3f7fd8"),Color("#e2c33a"),Color("#4fb05a")]
const NAMES := ["Rot","Blau","Gelb","Grün"]
var plan: Array = []
var links := {}
var dragging := -1
var cap := 0.0
var arming := 0.0
var pressing := false


func _init() -> void:
	super()
	title = "Sprengladung verdrahten"


func _begin() -> void:
	plan = [0,1,2,3]
	plan.shuffle()
	links.clear()
	cap = 0.0
	arming = 0.0
	say("Vesper: Halte dich an den Schaltplan auf dem Zettel. Nicht improvisieren.")
	hint.text = "Drahtenden auf die Klemmen ziehen, wie auf dem Zettel"


func _source(i: int) -> Vector2:
	return Vector2(70,70+i*62)


func _terminal(i: int) -> Vector2:
	return Vector2(380,70+i*62)


func _button() -> Vector2:
	return Vector2(510,250)


func _input_game(event: InputEvent) -> void:
	var at := local_mouse(event)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			if links.size()==4:
				if cap<1.0 and at.distance_to(_button()+Vector2(0,-38))<40.0:
					cap = 1.0
					sound(&"heist_skill_hit",-8.0,1.3)
					hint.text = "Zünder gedrückt halten …"
				elif cap>=1.0 and at.distance_to(_button())<34.0:
					pressing = true
				return
			for i in 4:
				if not links.has(i) and at.distance_to(_source(i)+Vector2(40,0))<22.0:
					dragging = i
					return
		else:
			pressing = false
			if dragging>=0:
				for t in 4:
					if at.distance_to(_terminal(t))<24.0 and not links.values().has(t):
						if plan[dragging]==t:
							links[dragging] = t
							sound(&"heist_plug",-5.0,0.9+0.1*links.size())
							burst(_terminal(t),COLORS[dragging],6,80.0)
							meter.value = links.size()/5.0
							if links.size()==4:
								say("Vesper: Kappe hoch, Daumen drauf. Und dann lauf.")
								hint.text = "Schutzkappe anklicken, dann den roten Knopf gedrückt halten"
						else:
							flash(Color("#ffd27a"),0.9)
							burst(_terminal(t),Color("#ffd27a"),22,260.0,260.0,0.6)
							sound(&"heist_skill_miss",-4.0,1.4)
							say("Vesper: Falsche Klemme! Willst du uns alle in die Statistik bringen?")
						break
				dragging = -1


func _tick(delta: float) -> void:
	if pressing and cap>=1.0:
		arming += delta
		meter.value = 0.8+0.2*clampf(arming/1.5,0,1)
		if int(arming*4.0)!=int((arming-delta)*4.0):
			sound(&"heist_keypad_beep",-8.0,1.0+arming*0.4)
		if arming>=1.5:
			win("Vesper: Drei. Zwei. Glocke.")
	elif arming>0.0 and not pressing:
		arming = maxf(0.0,arming-delta*2.0)


func _paint(c: Control,size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#262421"))
	# Ladung: Kasten mit Klemmleiste.
	c.draw_rect(Rect2(330,40,110,250),Color("#4a3a2a"))
	c.draw_rect(Rect2(336,46,98,238),Color("#5a4632"),false,2.0)
	label(c,Vector2(385,300),"LADUNG",Color("#c9a24b"),13)
	for t in 4:
		c.draw_circle(_terminal(t),14,Color("#b8b2a2"))
		c.draw_circle(_terminal(t),7,Color("#3b3732"))
		label(c,_terminal(t)+Vector2(32,6),str(t+1),PAPER,18)
	# Zünder mit Drahtspulen.
	c.draw_rect(Rect2(30,40,60,250),Color("#2f3336"))
	for i in 4:
		c.draw_circle(_source(i),12,COLORS[i])
		var end := _source(i)+Vector2(40,0)
		if links.has(i):
			_wire(c,_source(i),_terminal(links[i]),COLORS[i])
		elif dragging==i:
			_wire(c,_source(i),c.get_local_mouse_position(),COLORS[i])
		else:
			_wire(c,_source(i),end+Vector2(0,sin(time*2.0+i)*3),COLORS[i])
			c.draw_circle(end,6,Color("#d6c7a0"))
	# Zettel mit Schaltplan.
	var paper := Rect2(480,30,110,150)
	c.draw_set_transform(paper.position+paper.size*0.5,0.06,Vector2.ONE)
	c.draw_rect(Rect2(-paper.size*0.5,paper.size),PAPER)
	label(c,Vector2(0,-50),"Plan",INK,15)
	for i in 4:
		label(c,Vector2(-38,-22+i*22),"%s → %d" % [NAMES[i],plan[i]+1],COLORS[i].darkened(0.35),14,false)
	c.draw_set_transform(Vector2.ZERO)
	# Zündknopf mit Schutzkappe.
	var button := _button()
	c.draw_circle(button,36,Color("#1d1d1d"))
	c.draw_circle(button,26,Color("#c0281c") if not pressing else Color("#ff5a3c"))
	var lid := button+Vector2(0,-38*cap)
	c.draw_rect(Rect2(lid-Vector2(34,10+30*(1.0-cap)),Vector2(68,20+30*(1.0-cap))),Color(0.8,0.75,0.2,0.75))
	if arming>0.0:
		label(c,button+Vector2(0,-56),str(3-mini(2,int(arming/0.5))),Color("#ffdf8a"),28)


func _wire(c: Control,a: Vector2,b: Vector2,color: Color) -> void:
	var points := PackedVector2Array()
	for k in 17:
		var t := k/16.0
		var p := a.lerp(b,t)+Vector2(0,sin(t*PI)*28.0)
		points.append(p)
	c.draw_polyline(points,color.darkened(0.3),6.0,true)
	c.draw_polyline(points,color,3.0,true)
