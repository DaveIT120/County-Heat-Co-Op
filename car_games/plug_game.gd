extends "res://car_games/car_game.gd"
## Zündkerze: alte herausdrehen, Elektrodenabstand einstellen, neue mit Gefühl einschrauben.

var stage := 0
var turns := 0.0
var gap := 1.6
var shown_gap := 1.6
var last := 0
var last_time := -1.0
var spin := 0.0
var fire := 0.0
const OUT := 8
const GOAL := 0.80


func _init() -> void:
	super()
	title = "Zündkerze wechseln"


func _begin() -> void:
	stage = 0
	turns = 0.0
	gap = [1.45,1.6,0.35,0.25].pick_random()
	shown_gap = gap
	last = 0
	last_time = -1.0
	fire = 0.0
	say("Die alte Kerze ist schwarz wie die Nacht. Raus damit.")
	hint.text = "[A] und [D] im Wechsel: Kerze herausdrehen · nicht hetzen"


func _ratchet(side: int) -> bool:
	if side==0 or side==last:
		return false
	var fast := time-last_time<0.09
	last = side
	last_time = time
	spin += 0.52
	if fast:
		bad("Abgerutscht. Gleichmäßig drehen.")
		turns = maxf(0.0,turns-1.0)
		return false
	sound(&"heist_ratchet",-9.0,0.9+turns*0.03)
	return true


func _input_game(event: InputEvent) -> void:
	var side := sideways(event)
	match stage:
		0:
			if _ratchet(side):
				turns += 1.0
				burst(Vector2(150,190),Color("#3a3a3a"),4,70.0)
				meter.value = turns/OUT*0.33
				if turns>=OUT:
					stage = 1
					good(Vector2(150,150))
					say("Jetzt die neue. Der Abstand der Elektrode muss stimmen: 0,8 Millimeter.")
					hint.text = "[A] enger · [D] weiter · [Leertaste] prüfen"
		1:
			if side!=0:
				gap = clampf(gap+side*0.05,0.1,1.9)
				sound(&"heist_ratchet",-16.0,1.7)
			elif pressed(event):
				if absf(gap-GOAL)<0.026:
					stage = 2
					turns = 0.0
					last = 0
					meter.value = 0.66
					good(Vector2(300,170))
					say("0,8. Perfekt. Einschrauben, bis der Zeiger im grünen Bereich steht.")
					hint.text = "[A] und [D] im Wechsel: eindrehen · [Leertaste] fertig, wenn der Zeiger grün steht"
				else:
					bad("%.2f mm. Zu %s." % [gap,"weit" if gap>GOAL else "eng"])
		2:
			if _ratchet(side):
				turns += 1.0
				if turns>10.0:
					turns = 5.0
					bad("Zu fest! Fast das Gewinde ruiniert. Wieder etwas gelöst.")
			elif pressed(event):
				if turns>=8.0 and turns<=9.0:
					fire = 1.0
					burst(Vector2(150,215),Color("#8fd8ff"),26,260.0,60.0)
					win("Funke da. Der Motor hustet nicht mehr.")
				else:
					bad("Noch zu locker." if turns<8.0 else "Zu fest.")


func _tick(delta: float) -> void:
	shown_gap = lerpf(shown_gap,gap,minf(1.0,delta*14.0))


func _plug(c: Control, at: Vector2, size_of: float, sooty: bool, width_of_gap: float) -> void:
	var s := size_of
	var steel := Color("#5a5450") if sooty else Color("#cfd6da")
	c.draw_rect(Rect2(at+Vector2(-5,-104)*s,Vector2(10,16)*s),steel)
	c.draw_rect(Rect2(at+Vector2(-13,-90)*s,Vector2(26,52)*s),Color("#b9ab98") if sooty else Color("#f6f3ea"))
	for i in 4:
		c.draw_rect(Rect2(at+Vector2(-15,-84+i*11)*s,Vector2(30,4)*s),Color("#988a78") if sooty else Color("#dcd6c8"))
	var hex := PackedVector2Array()
	for p in [Vector2(-22,-38),Vector2(22,-38),Vector2(24,-30),Vector2(24,-18),Vector2(20,-12),Vector2(-20,-12),Vector2(-24,-18),Vector2(-24,-30)]:
		hex.append(at+p*s)
	c.draw_colored_polygon(hex,steel)
	c.draw_line(at+Vector2(-8,-38)*s,at+Vector2(-8,-12)*s,steel.darkened(0.3),2.0)
	c.draw_line(at+Vector2(9,-38)*s,at+Vector2(9,-12)*s,steel.darkened(0.3),2.0)
	c.draw_rect(Rect2(at+Vector2(-14,-12)*s,Vector2(28,44)*s),steel.darkened(0.12))
	for i in 7:
		c.draw_line(at+Vector2(-15,-8+i*6)*s,at+Vector2(15,-5+i*6)*s,steel.darkened(0.45),2.0)
	c.draw_rect(Rect2(at+Vector2(-3,32)*s,Vector2(6,9)*s),Color("#3a3632") if sooty else Color("#e6c36a"))
	# Masseelektrode als Haken darunter.
	var hook := at+Vector2(0,41+width_of_gap*10.0)*s
	c.draw_line(at+Vector2(12,32)*s,Vector2(at.x+12*s,hook.y),steel.darkened(0.2),5.0*s)
	c.draw_line(Vector2(at.x+14*s,hook.y+2*s),hook+Vector2(-6,2)*s,steel.darkened(0.2),5.0*s)


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	if stage==1:
		_plug(c,Vector2(250,196),1.45,false,shown_gap)
		var y := 196+41*1.45
		c.draw_line(Vector2(255,y),Vector2(400,y),Color(PAPER,0.6),1.5)
		c.draw_line(Vector2(255,y+shown_gap*14.5),Vector2(400,y+shown_gap*14.5),Color(PAPER,0.6),1.5)
		var fine := absf(gap-GOAL)<0.026
		c.draw_rect(Rect2(410,190,150,62),Color("#0c1013"))
		c.draw_rect(Rect2(410,190,150,62),GOOD if fine else ORANGE,false,2.0)
		label(c,Vector2(485,232),"%.2f mm" % shown_gap,GOOD if fine else PAPER,26)
		label(c,Vector2(485,180),"Soll 0.80 mm",METAL,14)
	else:
		# Zylinderkopf im Schnitt.
		c.draw_rect(Rect2(30,178,540,130),Color("#6f7a80"))
		for i in 13:
			c.draw_rect(Rect2(40+i*42,150,26,28),Color("#5d686e"))
		for i in 4:
			var x := 150+i*110
			c.draw_rect(Rect2(x-17,150,34,100),Color("#15191c"))
			c.draw_rect(Rect2(x-46,246,92,62),Color("#15191c"))
			c.draw_rect(Rect2(x-44,268,88,40),Color("#a8b2b7"))
			if i>0:
				_plug(c,Vector2(x,190),0.82,false,0.8)
				c.draw_arc(Vector2(x+34,60),58,PI*0.62,PI*1.0,14,Color("#c8362c"),7.0,true)
		var lift: float = turns*7.0 if stage==0 else (10.0-minf(turns,10.0))*7.0
		_plug(c,Vector2(150,190-lift),0.82,stage==0,0.8)
		var head := Vector2(150,92-lift)
		var swing := sin(spin*6.0)*0.35
		var arm := Vector2.from_angle(-0.25+swing)*120
		c.draw_line(head+Vector2(0,40),head,Color("#dfe5e8"),20.0)
		c.draw_line(head,head+arm,Color("#c3cbd0"),11.0,true)
		c.draw_line(head+arm*0.62,head+arm,Color("#b5322a"),17.0,true)
		if stage==2:
			dial(c,Vector2(500,96),46,turns/12.0,7.6/12.0,9.4/12.0)
		if done and fire>0.0:
			for i in 4:
				var x := 150+i*110
				if int(time*14.0)%4==i:
					c.draw_circle(Vector2(x,258),22,Color("#ffb347"))
					c.draw_circle(Vector2(x,254),12,Color("#fff1c0"))
	steps(c,size,["Alte raus","Abstand","Neue rein"],stage)
