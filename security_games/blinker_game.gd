extends "res://security_games/security_game.gd"
## Taktlaser: den Takt des Geräts mitklopfen, dann bleibt es in der Pause hängen.

const LINE := 130.0
var beats: Array[Dictionary] = []
var hits := 0


func _init() -> void:
	super()
	title = "Takt übernehmen"


func pace() -> float:
	return 190.0+level*70.0


func _begin() -> void:
	beats.clear()
	hits = 0
	var x := 420.0
	for i in 60:
		beats.append({"x":x,"hit":false})
		x += [95.0,95.0,150.0,60.0+level*0.0+20.0][randi()%4]*(1.0+level*0.25)
	say("Klopf mit, wenn ein Puls die Linie trifft. Sieben brauchst du.")
	hint.text = "[Leertaste] oder Klick im Takt"


func _tick(delta: float) -> void:
	for beat in beats:
		beat.x -= pace()*delta
		if not beat.hit and beat.x<LINE-38.0:
			beat.hit = true
			hits = maxi(0,hits-1)
			if miss("Einen verpasst."):
				return
	beats = beats.filter(func(beat): return beat.x>-40.0)
	meter.value = hits/7.0


func _input_game(event: InputEvent) -> void:
	if not pressed(event):
		return
	for beat in beats:
		if not beat.hit and absf(beat.x-LINE)<34.0:
			beat.hit = true
			hits += 1
			good(Vector2(LINE,160))
			if hits>=7:
				solved("Es hält deinen Takt für den eigenen und bleibt aus.")
			return
	miss("Daneben.")


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0e0f14"))
	for y in [70.0,130.0,190.0,250.0]:
		c.draw_line(Vector2(0,y),Vector2(size.x,y),Color(1,0.25,0.2,0.16+0.10*sin(time*8.0)),3.0)
	c.draw_rect(Rect2(LINE-34,50,68,220),Color(0.45,1,0.6,0.10))
	c.draw_line(Vector2(LINE,44),Vector2(LINE,276),GOOD,4.0)
	for beat in beats:
		if beat.x>size.x+30.0:
			break
		var tint := Color("#3c4a42") if beat.hit else RED
		c.draw_line(Vector2(beat.x,78),Vector2(beat.x,242),Color(tint,0.3),16.0)
		c.draw_line(Vector2(beat.x,78),Vector2(beat.x,242),tint,5.0)
	for i in 7:
		c.draw_circle(Vector2(210+i*30,298),8,GOOD if i<hits else Color("#2d3438"))
