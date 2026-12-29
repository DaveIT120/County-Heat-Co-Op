extends "res://security_games/security_game.gd"
## Stromgitter: den Strom zur Erde leiten. Leitungsstücke nur drehen, wenn gerade kein Strom fließt.

const COLS := 6
const ROWS := 3
const CELL := 72.0
const LEFT := Vector2(84,58)
## Offene Seiten: rechts 1, unten 2, links 4, oben 8
var tiles := {}
var fed := {}
var answer := {}
var cursor := Vector2i.ZERO
var goal := 0


func _init() -> void:
	super()
	title = "Strom erden"


func _begin() -> void:
	tiles.clear()
	var row := randi()%ROWS
	var source := row
	var open := {}
	for x in COLS:
		var next := randi()%ROWS if x%2==1 else row
		var at := Vector2i(x,row)
		open[at] = int(open.get(at,0))|4
		while at.y!=next:
			var step := Vector2i(0,signi(next-at.y))
			open[at] = open[at]|(2 if step.y>0 else 8)
			at += step
			open[at] = int(open.get(at,0))|(8 if step.y>0 else 2)
		open[at] = open[at]|1
		row = next
	goal = row
	set_meta("source",source)
	answer = open.duplicate()
	for x in COLS:
		for y in ROWS:
			var at := Vector2i(x,y)
			var shape: int = open.get(at,[5,3][randi()%2])
			for i in randi()%4:
				shape = _turned(shape)
			tiles[at] = shape
	cursor = Vector2i(0,source)
	_flow()
	if fed.has(Vector2i(COLS,goal)):
		tiles[Vector2i(0,source)] = _turned(tiles[Vector2i(0,source)])
		_flow()
	say("Verbinde links mit der Erde rechts. Fass nur in der Strompause an.")
	hint.text = "Stück anklicken, oder [WASD] wählen und [Leertaste] drehen"


static func _turned(shape: int) -> int:
	return (shape<<1)&15|shape>>3


func live() -> bool:
	return fposmod(time,2.6)>1.9-level*0.25


func _flow() -> void:
	fed.clear()
	var open: Array[Vector2i] = []
	var first := Vector2i(0,int(get_meta("source")))
	if tiles[first]&4:
		open.append(first)
		fed[first] = true
	while not open.is_empty():
		var at: Vector2i = open.pop_front()
		for side in 4:
			if not tiles[at]&(1<<side):
				continue
			var next: Vector2i = at+[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)][side]
			if next==Vector2i(COLS,goal):
				fed[next] = true
			elif tiles.has(next) and not fed.has(next) and tiles[next]&(1<<((side+2)%4)):
				fed[next] = true
				open.append(next)


func turn(at: Vector2i) -> void:
	if not tiles.has(at):
		return
	cursor = at
	if live():
		burst(_center(at),CYAN,24,240.0,120.0,0.5)
		sound(&"prod_zap",-8.0,1.2)
		miss("Autsch! Nur in der Pause anfassen.")
		return
	tiles[at] = _turned(tiles[at])
	sound(&"heist_grate_bolt",-16.0,1.3)
	_flow()
	meter.value = float(fed.size())/(COLS+2)
	if fed.has(Vector2i(COLS,goal)):
		solved("Der Strom fließt in die Erde.")


func _center(at: Vector2i) -> Vector2:
	return LEFT+(Vector2(at)+Vector2(0.5,0.5))*CELL


func _input_game(event: InputEvent) -> void:
	if clicked(event):
		var at := (local_mouse(event)-LEFT)/CELL
		turn(Vector2i(floori(at.x),floori(at.y)))
	elif event is InputEventKey and event.pressed and not event.echo:
		var step := Vector2i(int(event.keycode in [KEY_D,KEY_RIGHT])-int(event.keycode in [KEY_A,KEY_LEFT]),int(event.keycode in [KEY_S,KEY_DOWN])-int(event.keycode in [KEY_W,KEY_UP]))
		if step!=Vector2i.ZERO:
			cursor = (cursor+step).clamp(Vector2i.ZERO,Vector2i(COLS-1,ROWS-1))
		elif event.keycode==KEY_SPACE:
			turn(cursor)


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#11181c"))
	var on := live()
	for at in tiles:
		var middle := _center(at)
		c.draw_rect(Rect2(middle-Vector2(34,34),Vector2(68,68)),Color("#20292e"))
		var tint := (CYAN if on else GOOD) if fed.has(at) else Color("#7b6a3e")
		for side in 4:
			if tiles[at]&(1<<side):
				c.draw_line(middle,middle+Vector2.from_angle(side*PI*0.5)*34.0,tint,12.0)
		c.draw_circle(middle,8,tint)
		if at==cursor:
			c.draw_rect(Rect2(middle-Vector2(34,34),Vector2(68,68)),ORANGE,false,2.0)
	var from := _center(Vector2i(-1,int(get_meta("source"))))
	c.draw_rect(Rect2(from+Vector2(-22,-20),Vector2(58,40)),Color("#8a3b30"))
	label(c,from+Vector2(6,6),"230 V",Color.WHITE,13)
	var to := _center(Vector2i(COLS,goal))
	c.draw_line(to-Vector2(36,0),to-Vector2(8,0),GOOD,8.0)
	for i in 3:
		c.draw_line(to+Vector2(-6+i*9,-18+i*6),to+Vector2(-6+i*9,18-i*6),GOOD,4.0)
	# Ampel
	var left := fposmod(time,2.6)/(1.9-level*0.25)
	c.draw_rect(Rect2(170,20,260,16),Color("#0a0e10"))
	if on:
		c.draw_rect(Rect2(170,20,260,16),CYAN)
		label(c,Vector2(300,33),"STROM! Finger weg",Color("#06222c"),13)
	else:
		c.draw_rect(Rect2(170,20,260*(1.0-left),16),GOOD.darkened(0.3))
		label(c,Vector2(300,33),"Pause",Color.WHITE,13)
