extends "res://security_games/security_game.gd"
## Sirene: dem richtigen Draht vom Akku bis zur Hupe folgen und nur ihn kappen.

const TINTS := ["#e8574a","#e9c24a","#58b7f0","#6fd08c","#d987e0"]
var order: Array = []
var hot := 0
var picked := 0
var round_index := 0
var curves: Array[PackedVector2Array] = []
var snipped := -1
var pause := 0.0


func _init() -> void:
	super()
	title = "Der Draht zur Hupe"


func _begin() -> void:
	round_index = 0
	pause = 0.0
	hint.text = "Unten anklicken, oder [1] bis [%d]" % count()
	_new_round()


func count() -> int:
	return 4 if level<0.5 else 5


func _new_round() -> void:
	order = range(count())
	order.shuffle()
	# order[oben] = unten
	hot = randi()%count()
	snipped = -1
	curves.clear()
	for i in count():
		var from := Vector2(_x(i),52)
		var to := Vector2(_x(order[i]),236)
		var line := PackedVector2Array()
		var a := from+Vector2(randf_range(-190,190),74)
		var b := to+Vector2(randf_range(-190,190),-74)
		for k in 33:
			line.append(from.bezier_interpolate(a,b,to,k/32.0))
		curves.append(line)
	say("Kasten %d von 2: Welcher Draht hängt oben am Akku? Kapp ihn unten." % (round_index+1))


func _x(i: int) -> float:
	return 300+(i-(count()-1)*0.5)*108.0


func choose(bottom: int) -> void:
	if snipped>=0 or bottom<0 or bottom>=count():
		return
	if order[hot]!=bottom:
		miss("Falscher Draht!")
		return
	snipped = hot
	round_index += 1
	meter.value = round_index/2.0
	good(Vector2(_x(bottom),236))
	if round_index>=2:
		solved("Die Hupe ist stumm.")
	else:
		pause = 0.6


func _tick(delta: float) -> void:
	if pause>0.0:
		pause -= delta
		if pause<=0.0:
			_new_round()


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_9:
		choose(event.keycode-KEY_1)
	elif clicked(event):
		var at := local_mouse(event)
		for i in count():
			if absf(at.x-_x(i))<46.0 and at.y>196.0:
				choose(i)
				return


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size,Color("#33292a"))
	for i in count():
		var tint := Color("#8c9499") if level>0.75 else Color(TINTS[i])
		c.draw_polyline(curves[i],Color(0,0,0,0.5),11.0,true)
		c.draw_polyline(curves[i],tint.darkened(0.6) if snipped==i else tint,6.0,true)
	for i in count():
		var top := Vector2(_x(i),40)
		c.draw_rect(Rect2(top-Vector2(20,16),Vector2(40,28)),Color("#20272a"))
		if i==hot:
			var beat := 0.6+0.4*sin(time*7.0)
			c.draw_rect(Rect2(top-Vector2(24,20),Vector2(48,36)),Color(1,0.75,0.2,beat),false,4.0)
			label(c,top+Vector2(0,5),"AKKU",ORANGE,13)
		var low := Vector2(_x(i),256)
		c.draw_rect(Rect2(low-Vector2(30,22),Vector2(60,44)),Color("#20272a"))
		c.draw_circle(low+Vector2(0,-6),9,Color("#4a555b"))
		label(c,low+Vector2(0,18),str(i+1),Color("#cfd8dc"),15)
	c.draw_rect(Rect2(200,288,200,24),Color("#c9382f"))
	label(c,Vector2(300,306),"HUPE",Color.WHITE,15)
