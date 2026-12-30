extends "res://car_games/car_game.gd"
## Boxautomat: Anlauf aufladen, im grünen Bereich loslassen. Drei Schläge, der beste zählt (bis 999).

signal scored(points: int)

var _power := 0.0
var _way := 1.0
var _hold := false
var _tries := 3
var _best := 0
var _shown := 0.0
var _last := 0
var _bag := 0.0


func _init() -> void:
	super()
	title = "Boxautomat „Kawumm 3000“"


func _begin() -> void:
	say("Halten, bis die Nadel ganz oben zittert, dann loslassen.")
	hint.text = "[LEER] oder Maustaste halten und loslassen"


func _tick(delta: float) -> void:
	_bag = move_toward(_bag,0.0,delta*1.3)
	_shown = move_toward(_shown,float(_last),delta*900.0)
	if _hold:
		_power += _way*delta*(0.75+(3-_tries)*0.28)*(1.0+_power)
		if _power>=1.0 or _power<=0.0:
			_way = -_way
			_power = clampf(_power,0.0,1.0)
	elif _tries<=0 and _bag<=0.0 and _shown>=float(_last)-1.0 and not done:
		done = true
		scored.emit(_best)
		finished.emit(_best>=600)


func _input_game(event: InputEvent) -> void:
	if pressed(event) and _tries>0 and _bag<=0.0:
		_hold = true
		_power = 0.0
		_way = 1.0
	elif released(event) and _hold:
		_hold = false
		_tries -= 1
		_bag = 1.0
		_shown = 0.0
		_last = mini(999,roundi(pow(_power,1.7)*985.0)+randi_range(0,14))
		_best = maxi(_best,_last)
		meter.value = 1.0-_tries/3.0
		sound(&"object_impact",-3.0,0.7+_power*0.5)
		flash(Color("#ffd23e"),_power*0.8)
		burst(Vector2(200,170),Color("#ff8a2e"),roundi(8+_power*30),160.0+_power*240.0)
		say("Der Automat weint." if _last>900 else "Solide." if _last>600 else "Der Automat hat gegähnt.")


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#2a1216"))
	c.draw_rect(Rect2(110,18,180,284),Color("#b3202c"))
	c.draw_rect(Rect2(122,30,156,62),Color("#120a0c"))
	label(c,Vector2(200,78),"%03d" % roundi(_shown),Color("#ff4a3a"),46)
	var swing := sin(minf(_bag,1.0)*PI)*70.0
	c.draw_line(Vector2(200,96),Vector2(200+swing*0.4,140),METAL,5)
	c.draw_circle(Vector2(200+swing,176),38,Color("#d8483c"))
	c.draw_circle(Vector2(190+swing,164),12,Color("#ff8a7a"))
	dial(c,Vector2(450,180),92,_power,0.86,0.97)
	label(c,Vector2(450,238),"Wucht",Color("#fff1d6"),17)
	label(c,Vector2(450,40),"Bestwert %d" % _best,Color("#ffd23e"),20)
	for i in 3:
		c.draw_circle(Vector2(426+i*24,62),7,Color("#ffd23e") if i<_tries else Color("#4a3034"))
