extends "res://car_games/car_game.gd"
## Kraftstoffleitung: Rohrstücke drehen, bis der Weg vom Tank zum Motor dicht ist. Dann fließt der Sprit.

const COLS := 6
const ROWS := 3
const CELL := 74.0
const ORIGIN := Vector2(78,66)
## Öffnungen als Bits: oben 1, rechts 2, unten 4, links 8.
const STEP := {1:Vector2i(0,-1),2:Vector2i(1,0),4:Vector2i(0,1),8:Vector2i(-1,0)}
var tiles := {}
var turned := {}
var cursor := Vector2i.ZERO
var start_row := 1
var end_row := 1
var flow: Array[Vector2i] = []
var filled := 0.0


func _init() -> void:
	super()
	title = "Kraftstoffleitung verlegen"


func _begin() -> void:
	tiles.clear()
	turned.clear()
	filled = 0.0
	cursor = Vector2i.ZERO
	start_row = randi()%ROWS
	var cell := Vector2i(0,start_row)
	var from := 8
	# Zufälliger Weg nach rechts mit Schlenkern, der Rest wird aufgefüllt.
	while true:
		var moves := [2]
		if from!=1 and cell.y>0:
			moves.append_array([1])
		if from!=4 and cell.y<ROWS-1:
			moves.append_array([4])
		var go: int = moves.pick_random()
		tiles[cell] = from|go
		if go==2 and cell.x==COLS-1:
			end_row = cell.y
			break
		cell += STEP[go]
		from = _opposite(go)
	for x in COLS:
		for y in ROWS:
			var spot := Vector2i(x,y)
			if not tiles.has(spot):
				tiles[spot] = [5,3,3,7].pick_random()
			for i in randi_range(1,3):
				tiles[spot] = _rotate(tiles[spot])
			turned[spot] = 0.0
	_trace()
	if _open():
		tiles[Vector2i(0,start_row)] = _rotate(tiles[Vector2i(0,start_row)])
		_trace()
	say("Vom Tank zum Motor. Ohne Lücke, sonst riecht es bald nach Ärger.")
	hint.text = "Klick auf ein Rohr: drehen · oder [W][A][S][D] wählen und [Leertaste] drehen"


static func _opposite(side: int) -> int:
	return {1:4,2:8,4:1,8:2}[side]


static func _rotate(bits: int) -> int:
	return ((bits<<1)&15)|(bits>>3)


## Benzin vom Tank aus verfolgen.
func _trace() -> void:
	flow.clear()
	var queue: Array[Vector2i] = []
	var first := Vector2i(0,start_row)
	if tiles[first]&8:
		queue.append(first)
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell in flow:
			continue
		flow.append(cell)
		for side: int in STEP:
			var next: Vector2i = cell+STEP[side]
			if tiles[cell]&side and tiles.has(next) and tiles[next]&_opposite(side) and next not in flow:
				queue.append(next)


func _open() -> bool:
	var last := Vector2i(COLS-1,end_row)
	return last in flow and (tiles[last]&2)!=0


func _turn(cell: Vector2i) -> void:
	if not tiles.has(cell):
		return
	tiles[cell] = _rotate(tiles[cell])
	turned[cell] = -PI*0.5
	sound(&"heist_ratchet",-9.0,1.1)
	_trace()
	meter.value = minf(0.9,float(flow.size())/(COLS+2.0))
	if _open():
		burst(ORIGIN+Vector2(COLS*CELL,(end_row+0.5)*CELL),Color("#ffb347"),20,200.0)
		win("Dicht. Riecht nur noch ein bisschen nach Tankstelle.")


func _input_game(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var spot := (local_mouse(event)-ORIGIN)/CELL
		if spot.x>=0 and spot.y>=0 and spot.x<COLS and spot.y<ROWS:
			cursor = Vector2i(spot)
			if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				_turn(cursor)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A,KEY_LEFT: cursor.x = maxi(0,cursor.x-1)
			KEY_D,KEY_RIGHT: cursor.x = mini(COLS-1,cursor.x+1)
			KEY_W,KEY_UP: cursor.y = maxi(0,cursor.y-1)
			KEY_S,KEY_DOWN: cursor.y = mini(ROWS-1,cursor.y+1)
			KEY_SPACE: _turn(cursor)


func _tick(delta: float) -> void:
	for cell in turned:
		turned[cell] = lerpf(turned[cell],0.0,minf(1.0,delta*16.0))
	# Am offenen Ende tropft es.
	_quiet -= delta
	if _quiet<=0.0 and not flow.is_empty():
		_quiet = 0.16
		var cell: Vector2i = flow.back()
		particles.append({"p":ORIGIN+(Vector2(cell)+Vector2(0.5,0.6))*CELL,"v":Vector2(randf_range(-8,8),20),"c":Color("#ffb347"),"t":0.6,"g":260.0,"s":2.5})


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	var left := ORIGIN+Vector2(0,(start_row+0.5)*CELL)
	var right := ORIGIN+Vector2(COLS*CELL,(end_row+0.5)*CELL)
	c.draw_rect(Rect2(6,left.y-42,56,84),Color("#a83c30"))
	c.draw_rect(Rect2(12,left.y-36,44,72),Color("#c95244"))
	label(c,Vector2(34,left.y+5),"TANK",PAPER,13)
	c.draw_line(Vector2(60,left.y),left,Color("#ffb347"),13.0)
	c.draw_rect(Rect2(right.x+12,right.y-42,60,84),Color("#4b575d"))
	for i in 4:
		c.draw_rect(Rect2(right.x+16+i*14,right.y-50,8,12),Color("#8d9aa0"))
	label(c,Vector2(right.x+42,right.y+5),"MOTOR",PAPER,12)
	c.draw_line(right,right+Vector2(14,0),Color("#ffb347") if done else Color("#7a868c"),13.0)
	for cell: Vector2i in tiles:
		var box := Rect2(ORIGIN+Vector2(cell)*CELL,Vector2.ONE*(CELL-4))
		c.draw_rect(box,Color("#1a2125"))
		c.draw_rect(box,Color("#2f3a40"),false,1.5)
		var middle := box.get_center()
		var wet := cell in flow
		for layer in 3:
			var tint := [Color("#4f5b61"),Color("#9ba8ae"),Color("#ffb347")][layer] as Color
			if layer==2 and not wet:
				continue
			for side: int in STEP:
				if tiles[cell]&side:
					var way := Vector2(STEP[side]).rotated(turned[cell])
					c.draw_line(middle,middle+way*(CELL*0.5-3),tint,[22.0,16.0,8.0][layer])
			c.draw_circle(middle,[11.0,8.0,4.0][layer],tint)
	if not done:
		c.draw_rect(Rect2(ORIGIN+Vector2(cursor)*CELL,Vector2.ONE*(CELL-4)),ORANGE,false,3.0)
	label(c,Vector2(size.x*0.5,34),"Tank → Motor",ORANGE,16)
