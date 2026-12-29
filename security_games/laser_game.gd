extends "res://security_games/security_game.gd"
## Laser: den Strahl über Spiegel zurück in den eigenen Empfänger lenken. Anklicken dreht einen Spiegel.
## Trifft der Strahl eine Meldediode zu lange, zählt das als Fehler.

const COLS := 8
const ROWS := 5
const CELL := 54.0
const LEFT := Vector2(84,24)
const DIRS: Array[Vector2i] = [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
var mirrors := {}
var answer := {}
var diodes: Array[Vector2i] = []
var start := Vector2i(-1,2)
var goal := Vector2i(COLS,2)
var ray: Array[Vector2] = []
var end := Vector2i.ZERO
var burn := 0.0
var held := 0.0
var cursor := Vector2i.ZERO


func _init() -> void:
	super()
	title = "Strahl umlenken"


func _begin() -> void:
	for _try in 200:
		if _build():
			break
	burn = -1.5
	held = 0.0
	cursor = mirrors.keys()[0]
	say("Lenk den Strahl in den grünen Empfänger. Nicht auf den roten Dioden stehen lassen.")
	hint.text = "Spiegel anklicken, oder [A]/[D] wählen und [Leertaste] drehen"
	_trace()


## Zufälliger Weg von links nach rechts; an jeder Ecke steht ein Spiegel.
func _build() -> bool:
	mirrors.clear()
	answer.clear()
	diodes.clear()
	start = Vector2i(-1,randi()%ROWS)
	goal = Vector2i(COLS,randi()%ROWS)
	var used := {}
	var row := start.y
	var column := randi_range(0,1)
	var corners := []
	var turns := 2 if level<0.45 else 3
	for i in turns:
		var next := goal.y if i==turns-1 else randi()%ROWS
		if next==row:
			return false
		corners.append([Vector2i(column,row),signi(next-row),true])
		corners.append([Vector2i(column,next),signi(next-row),false])
		row = next
		column += randi_range(2,3)
	if corners[-1][0].x>=COLS:
		return false
	for corner in corners:
		# "\" lenkt von rechts nach unten, "/" von rechts nach oben (und umgekehrt).
		answer[corner[0]] = corner[1]>0
		mirrors[corner[0]] = randf()<0.5
	for corner in answer:
		mirrors[corner] = answer[corner]
	var path := _cells()
	for i in 3+int(level*2.0):
		var spot := Vector2i(randi_range(1,COLS-1),randi()%ROWS)
		if spot not in path and spot not in diodes:
			diodes.append(spot)
	for corner in answer:
		mirrors[corner] = randf()<0.5
	_trace()
	if end==goal:
		mirrors[answer.keys()[0]] = not mirrors[answer.keys()[0]]
	return true


func _cells() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var at := start
	var way := Vector2i(1,0)
	for i in 60:
		at += way
		found.append(at)
		if at.x<0 or at.x>=COLS or at.y<0 or at.y>=ROWS or at in diodes:
			break
		if mirrors.has(at):
			way = Vector2i(way.y,way.x) if mirrors[at] else Vector2i(-way.y,-way.x)
	return found


func _center(cell: Vector2i) -> Vector2:
	return LEFT+(Vector2(cell)+Vector2(0.5,0.5))*CELL


func _trace() -> void:
	ray = [_center(start)]
	var cells := _cells()
	for cell in cells:
		ray.append(_center(cell))
	end = cells[-1]


func _input_game(event: InputEvent) -> void:
	var way := sideways(event)
	var list: Array = mirrors.keys()
	if way!=0:
		cursor = list[posmod(list.find(cursor)+way,list.size())]
	elif clicked(event):
		var at := local_mouse(event)
		for cell in list:
			if _center(cell).distance_to(at)<CELL*0.55:
				cursor = cell
				turn(cell)
				return
	elif event is InputEventKey and pressed(event):
		turn(cursor)


func turn(cell: Vector2i) -> void:
	mirrors[cell] = not mirrors[cell]
	sound(&"heist_grate_bolt",-16.0,1.5)
	burst(_center(cell),RED,5,70.0,0.0,0.3)
	_trace()


func _tick(delta: float) -> void:
	if end==goal:
		held += delta
		meter.value = held/0.5
		if held>=0.5:
			solved("Der Empfänger ist zufrieden. Der Strahl ist überbrückt.")
		return
	held = 0.0
	if end in diodes:
		burn += delta
		if burn>1.6-level*0.4:
			burn = -0.8
			miss("Der Strahl steht auf einer Meldediode!")
	else:
		burn = minf(burn,0.0)
	meter.value = 0.0


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0c0f12"))
	for x in COLS:
		for y in ROWS:
			c.draw_rect(Rect2(LEFT+Vector2(x,y)*CELL,Vector2(CELL-2,CELL-2)),Color("#161c20"))
	var from := _center(start)
	c.draw_rect(Rect2(from-Vector2(26,16),Vector2(48,32)),Color("#59666c"))
	c.draw_rect(Rect2(from+Vector2(14,-6),Vector2(12,12)),RED)
	var to := _center(goal)
	c.draw_rect(Rect2(to-Vector2(22,16),Vector2(48,32)),Color("#59666c"))
	c.draw_circle(to-Vector2(12,0),8,GOOD if end==goal else Color("#2c6b45"))
	for cell in diodes:
		var hot := end==cell
		c.draw_circle(_center(cell),15,Color("#3a1c1c"))
		c.draw_circle(_center(cell),9.0+(clampf(burn,0.0,1.6)*5.0 if hot else 0.0),RED if hot else Color("#7d2f2b"))
	var line := PackedVector2Array(ray)
	c.draw_polyline(line,Color(1,0.2,0.2,0.22),11.0)
	c.draw_polyline(line,Color("#ff6a5e"),3.0)
	for cell in mirrors:
		var at := _center(cell)
		if cell==cursor:
			c.draw_rect(Rect2(at-Vector2(25,25),Vector2(50,50)),ORANGE,false,2.0)
		var way := Vector2(1,1) if mirrors[cell] else Vector2(1,-1)
		c.draw_line(at-way*17.0,at+way*17.0,Color("#2d5f73"),9.0,true)
		c.draw_line(at-way*17.0,at+way*17.0,Color("#c7f0ff"),3.0,true)
