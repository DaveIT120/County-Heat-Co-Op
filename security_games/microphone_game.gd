extends "res://security_games/security_game.gd"
## Geräuschmelder: Schrauben nur lösen, wenn draußen etwas lauter ist als das Knacken.

const NOW := 170.0
var peaks: Array[Dictionary] = []
var screws := 0
var last := 0.0


func _init() -> void:
	super()
	title = "Im Lärm verstecken"


func _begin() -> void:
	peaks.clear()
	last = NOW+190.0
	screws = 0
	say("Jede Schraube knackt. Dreh nur, wenn es draußen lauter ist.")
	hint.text = "[Leertaste] genau dann, wenn ein Berg über die Linie läuft"
	for i in 3:
		_add()


func _add() -> void:
	# Mal ein Lastwagen, mal nur ein Vogel: Kleine Berge reichen nicht.
	peaks.append({"x":last,"high":0.38 if peaks.size()%3==1 and randf()<0.7 else 1.0,"wide":46.0-level*10.0})
	last += randf_range(120.0,170.0)


func loudness(x: float) -> float:
	var value := 0.10+0.03*sin(x*0.11+time*2.0)
	for peak in peaks:
		value = maxf(value,peak.high*exp(-pow((x-peak.x)/peak.wide,2.0)))
	return value


func _tick(delta: float) -> void:
	var move := (120.0+level*50.0)*delta
	last -= move
	for peak in peaks:
		peak.x -= move
	peaks = peaks.filter(func(peak): return peak.x>-90.0)
	while last<700.0:
		_add()
	meter.value = screws/4.0


func _input_game(event: InputEvent) -> void:
	if not pressed(event):
		return
	if loudness(NOW)>0.6:
		screws += 1
		good(Vector2(NOW,200-loudness(NOW)*130))
		for peak in peaks:
			if absf(peak.x-NOW)<60.0:
				# Ein Berg, eine Schraube.
				peak.high = 0.3
		if screws>=4:
			solved("Vier Schrauben, und niemand hat etwas gehört.")
	else:
		miss("Das Knacken war lauter als alles andere!")


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0c1512"))
	c.draw_rect(Rect2(0,200-0.6*130,size.x,1.5),Color("#4b6a5b"))
	var line := PackedVector2Array()
	for i in 101:
		var x := i*6.0
		var high := loudness(x)*130.0
		line.append(Vector2(x,200-high))
		c.draw_line(Vector2(x,200),Vector2(x,200-high),GOOD.darkened(0.45) if high>78.0 else Color("#24453a"),4.0)
	c.draw_polyline(line,GOOD,2.5,true)
	c.draw_line(Vector2(NOW,40),Vector2(NOW,210),ORANGE,3.0)
	c.draw_circle(Vector2(NOW,36),6,ORANGE)
	c.draw_rect(Rect2(200,228,200,80),Color("#d7dcdd"))
	c.draw_circle(Vector2(300,268),26,Color("#2c3337"))
	for i in 4:
		var at := Vector2(214 if i%2==0 else 386,240 if i<2 else 296)
		if i>=screws:
			draw_bolt(c,at,8,time*0.0+i,Color("#8b9196"))
		else:
			c.draw_circle(at,6,Color("#111517"))
