extends "res://car_games/car_game.gd"
## Schlagkäfig: zehn Bälle, jeder anders schnell. Mit der Maus (oder A/D) zielen, im richtigen Moment schlagen.

signal scored(points: int)

const BALLS := 10
const PLATE := Vector2(300,236)

var _ball := 0
var _hits := 0
var _far := 0
var _phase := "wait"
var _since := 0.0
var _secs := 1.0
var _curve := 0.0
var _target := 0.0
var _aim := 0.0
var _swing := 9.0
var _fly := Vector2.ZERO
var _fly_from := Vector2.ZERO
var _word := ""


func _init() -> void:
	super()
	title = "Schlagkäfig Volltreffer"


func _begin() -> void:
	say("Trainer Homura: ‚Nicht denken. Schlagen.‘")
	hint.text = "Maus oder [A]/[D]: Höhe zielen   ·   Linksklick oder [LEER]: schlagen"
	_next()


func _next() -> void:
	if _ball>=BALLS:
		done = true
		scored.emit(_hits)
		finished.emit(_hits>=5)
		return
	_ball += 1
	_phase = "wait"
	_since = 0.0
	_secs = randf_range(1.15,1.45)-_ball*0.06
	_curve = randf_range(-46.0,46.0)
	_target = randf_range(-52.0,52.0)
	meter.value = (_ball-1)/float(BALLS)


func _at(share: float) -> Vector2:
	var s := share*share*(1.4-0.4*share)
	return Vector2(lerpf(300,PLATE.x,s)+sin(share*PI)*_curve,lerpf(96,PLATE.y+_target,s))


func _tick(delta: float) -> void:
	_since += delta
	_swing += delta
	_aim = clampf(_aim+(Input.get_axis("move_left","move_right"))*170.0*delta,-62.0,62.0)
	match _phase:
		"wait":
			if _since>0.8:
				_phase = "ball"
				_since = 0.0
				sound(&"swish",-12.0,1.4)
		"ball":
			if _since>_secs+0.16:
				_word = "Vorbei"
				_phase = "miss"
				_since = 0.0
				sound(&"object_impact",-16.0,0.7)
		"hit":
			_fly += Vector2(0,330)*delta
			_fly_from += _fly*delta
			if _since>1.0:
				_next()
		"miss":
			if _since>0.7:
				_next()


func _swing_now() -> void:
	if _swing<0.45:
		return
	_swing = 0.0
	sound(&"swish",-8.0)
	if _phase!="ball":
		return
	var gap := _since-_secs
	var high := absf(_aim-_target)
	if absf(gap)<0.115 and high<27.0:
		var clean := 1.0-maxf(absf(gap)/0.115,high/27.0)
		_hits += 1
		_phase = "hit"
		_since = 0.0
		_fly_from = _at(1.0)
		_fly = Vector2(gap*2600.0,-330.0-clean*330.0)
		_word = "VOLLTREFFER!" if clean>0.55 else "Getroffen"
		_far = maxi(_far,roundi(60.0+clean*95.0))
		burst(_fly_from,Color("#ffd23e"),24 if clean>0.55 else 10,260.0)
		flash(Color("#fff1d6"),0.3 if clean>0.55 else 0.1)
		sound(&"object_impact",-4.0,1.5+clean*0.4)
	else:
		_word = "Zu früh" if gap<-0.115 else "Zu spät" if gap>0.115 else "Zu hoch" if _aim<_target else "Zu tief"


func _input_game(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_aim = clampf(_aim+event.relative.y*0.45,-62.0,62.0)
	elif pressed(event):
		_swing_now()


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#12201c"))
	for i in 15:
		c.draw_line(Vector2(i*44,0),Vector2(i*44-60,size.y),Color("#2c463c"),1.0)
		c.draw_line(Vector2(i*44-60,0),Vector2(i*44,size.y),Color("#2c463c"),1.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(280,120),Vector2(320,120),Vector2(470,size.y),Vector2(130,size.y)]),Color("#2f5a3c"))
	c.draw_rect(Rect2(272,72,56,48),METAL)
	c.draw_circle(Vector2(300,96),13,DARK)
	c.draw_rect(Rect2(PLATE.x-34,PLATE.y-64,68,128),Color(1,1,1,0.05))
	c.draw_rect(Rect2(PLATE.x-34,PLATE.y-64,68,128),Color(1,1,1,0.25),false,1.5)
	c.draw_line(Vector2(PLATE.x-44,PLATE.y+_aim),Vector2(PLATE.x+44,PLATE.y+_aim),Color("#ffd23e",0.8),2.0)
	if _phase=="ball":
		var share := _since/_secs
		c.draw_circle(_at(share),3.0+15.0*share*share,Color.WHITE)
		c.draw_arc(_at(share),2.0+10.0*share*share,0.4,2.2,8,Color("#d0342c"),2.0)
	elif _phase=="hit":
		c.draw_circle(_fly_from,maxf(3.0,15.0-_since*12.0),Color.WHITE)
	var turn := clampf(_swing/0.16,0.0,1.0)
	var hand := Vector2(PLATE.x+104,PLATE.y+_aim+18)
	var way := Vector2.from_angle(lerpf(-1.9,-3.3,turn) if _swing<0.45 else -1.9)
	c.draw_line(hand,hand+way*112.0,Color("#c98a4a"),11.0,true)
	c.draw_line(hand,hand+way*34.0,Color("#6a4526"),8.0,true)
	label(c,Vector2(78,28),"Ball %d / %d" % [mini(_ball,BALLS),BALLS],Color("#fff1d6"),18)
	label(c,Vector2(size.x-78,28),"%d Treffer" % _hits,Color("#ffd23e"),18)
	if _word!="" and _phase in ["hit","miss"]:
		label(c,Vector2(size.x*0.5,52),_word,Color("#ffd23e") if _phase=="hit" else DANGER,28)
