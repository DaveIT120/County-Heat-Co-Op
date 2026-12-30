extends "res://car_games/car_game.gd"
## Greifautomat: erst nach rechts fahren, dann nach hinten, loslassen, hoffen.

signal scored(points: int)

const Data := preload("res://kuro_data.gd")
const TINTS := ["#8a6a52","#e8604a","#f4efe2","#ffffff","#d99a4a","#8f9aa4","#5fae5a","#d8392f","#ffc93a","#7fc4e8"]

var _toys: Array = []
var _claw := Vector2(60,70)
var _phase := "x"
var _drop := 0.0
var _got := -1
var _tries := 3
var _grip := 0.0


func _init() -> void:
	super()
	title = "Greifautomat"


func _begin() -> void:
	say("Bitto: ‚Die Kralle ist ehrlich. Meistens.‘")
	hint.text = "[LEER] oder Maustaste halten: fahren, loslassen: anhalten. Erst zur Seite, dann nach hinten."
	var kinds := range(Data.PLUSH.size())
	kinds.shuffle()
	for i in 7:
		_toys.append({"kind":kinds[i],"at":Vector2(120+i*66+randf_range(-10,10),randf_range(0.15,0.85)),"gone":false})
	_reset()


func _reset() -> void:
	_claw = Vector2(56,0.0)
	_phase = "x"
	_drop = 0.0
	_got = -1
	_grip = 0.0
	meter.value = 1.0-_tries/3.0


var _hold := false


func _tick(delta: float) -> void:
	match _phase:
		"x":
			if _hold:
				_claw.x = minf(560.0,_claw.x+150.0*delta)
		"z":
			if _hold:
				_claw.y = minf(1.0,_claw.y+0.55*delta)
		"down":
			_drop = minf(1.0,_drop+delta*1.5)
			if _drop>=1.0:
				_grip = 1.0
				for i in _toys.size():
					var toy: Dictionary = _toys[i]
					var off := Vector2((toy.at.x-_claw.x)/30.0,(toy.at.y-_claw.y)/0.20)
					if not toy.gone and off.length()<1.0:
						# Je genauer, desto fester sitzt es.
						_got = i
						toy.firm = 1.0-off.length()*0.75
				sound(&"latch",-8.0,1.5)
				_phase = "up"
		"up":
			_drop -= delta*0.9
			if _got>=0 and _drop<0.55 and not _toys[_got].has("sure"):
				_toys[_got].sure = randf()<0.35+float(_toys[_got].firm)*0.65
				if not _toys[_got].sure:
					_toys[_got].erase("sure")
					_got = -1
					bad("Abgerutscht!")
			if _drop<=0.0:
				_phase = "home"
		"home":
			_claw = Vector2(maxf(30.0,_claw.x-260.0*delta),maxf(0.0,_claw.y-delta))
			if _claw.x<=30.0:
				if _got>=0:
					done = true
					burst(Vector2(40,250),Color("#ffd23e"),30,240.0)
					sound(&"unlock",-6.0)
					scored.emit(int(_toys[_got].kind))
					finished.emit(true)
					return
				_tries -= 1
				if _tries<=0:
					done = true
					scored.emit(-1)
					finished.emit(false)
				else:
					say("Noch %d Versuche." % _tries if _tries>1 else "Letzter Versuch!")
					_reset()


func _input_game(event: InputEvent) -> void:
	if pressed(event):
		_hold = true
	elif released(event) and _hold:
		_hold = false
		if _phase=="x" and _claw.x>70.0:
			_phase = "z"
		elif _phase=="z" and _claw.y>0.03:
			_phase = "down"


func _spot(at: Vector2) -> Vector2:
	return Vector2(lerpf(at.x,300+(at.x-300)*0.72,at.y),lerpf(272,176,at.y))


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#2a1c4a"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,size.y),Vector2(size.x,size.y),Vector2(516,164),Vector2(84,164)]),Color("#4a3a86"))
	c.draw_rect(Rect2(12,232,60,76),Color("#120d1c"))
	label(c,Vector2(42,226),"Ausgabe",Color("#cfc0ff"),12)
	var order := range(_toys.size())
	order.sort_custom(func(a,b): return _toys[a].at.y>_toys[b].at.y)
	for i in order:
		if i!=_got or _phase in ["x","z","down"]:
			_toy(c,_spot(_toys[i].at),lerpf(1.0,0.72,_toys[i].at.y),int(_toys[i].kind))
	var foot := _spot(_claw)
	var y := lerpf(74.0,foot.y-30.0,clampf(_drop,0.0,1.0))
	c.draw_circle(foot,9,Color(0,0,0,0.35))
	c.draw_line(Vector2(0,40),Vector2(size.x,40),METAL,5)
	c.draw_line(Vector2(foot.x,40),Vector2(foot.x,y),METAL,3)
	c.draw_circle(Vector2(foot.x,y),11,Color("#ffd23e"))
	for side in [-1,0,1]:
		var open := lerpf(22.0,9.0,_grip)
		c.draw_polyline(PackedVector2Array([Vector2(foot.x,y),Vector2(foot.x+side*open,y+14),Vector2(foot.x+side*open*0.6,y+30)]),METAL,4.0,true)
	if _got>=0 and _phase in ["up","home"]:
		_toy(c,Vector2(foot.x,y+44),0.95,int(_toys[_got].kind))
	for i in 3:
		c.draw_circle(Vector2(size.x-28-i*22,20),7,Color("#ffd23e") if i<_tries else Color("#4a3f5a"))


func _toy(c: Control, at: Vector2, big: float, kind: int) -> void:
	var tint := Color(TINTS[kind])
	c.draw_circle(at+Vector2(0,-14)*big,19*big,tint)
	for side in [-1,1]:
		c.draw_circle(at+Vector2(side*14,-30)*big,8*big,tint.darkened(0.12))
	c.draw_circle(at+Vector2(0,-9)*big,10*big,tint.lightened(0.35))
	for side in [-1,1]:
		c.draw_circle(at+Vector2(side*7,-19)*big,2.6*big,Color("#1a1416"))
	c.draw_circle(at+Vector2(0,-12)*big,2.2*big,Color("#1a1416"))
