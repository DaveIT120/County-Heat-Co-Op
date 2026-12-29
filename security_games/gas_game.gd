extends "res://security_games/security_game.gd"
## Gasdüse: immer die Flasche mit dem höchsten Druck zuerst zudrehen, sonst platzt die Leitung.

var bottles: Array[Dictionary] = []


func _init() -> void:
	super()
	title = "Gasflaschen zudrehen"


func _begin() -> void:
	bottles.clear()
	var values := []
	for i in 5:
		values.append(0.22+i*0.155+randf_range(-0.03,0.03))
	values.shuffle()
	for value in values:
		bottles.append({"value":value,"show":0.0,"shut":false,"sway":randf()*TAU,"tint":Color.from_hsv(randf_range(0.18,0.34),0.55,0.45)})
	say("Dreh immer die Flasche mit dem höchsten Druck zuerst zu.")
	hint.text = "Flasche anklicken oder [1] bis [5]"


func highest() -> int:
	var best := -1
	for i in bottles.size():
		if not bottles[i].shut and (best<0 or bottles[i].value>bottles[best].value):
			best = i
	return best


func close(i: int) -> void:
	if i<0 or i>=bottles.size() or bottles[i].shut:
		return
	if i!=highest():
		burst(Vector2(_x(i),92),Color("#b7e05a"),22,200.0,-40.0,0.9)
		miss("Eine andere hat mehr Druck!")
		return
	bottles[i].shut = true
	good(Vector2(_x(i),92))
	var shut := bottles.filter(func(bottle): return bottle.shut).size()
	meter.value = shut/5.0
	# Der Druck verteilt sich neu, also noch einmal hinschauen.
	var values := []
	for bottle in bottles:
		if not bottle.shut:
			values.append(bottle.value)
	values.shuffle()
	for bottle in bottles:
		if not bottle.shut:
			bottle.value = values.pop_back()
	if shut==5:
		solved("Alle zu. Die Düse bleibt trocken.")


func _x(i: int) -> float:
	return 84+i*108.0


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_5:
		close(event.keycode-KEY_1)
	elif clicked(event):
		for i in 5:
			if absf(local_mouse(event).x-_x(i))<48.0:
				close(i)
				return


func _tick(delta: float) -> void:
	for bottle in bottles:
		bottle.show = lerpf(bottle.show,0.0 if bottle.shut else bottle.value+sin(time*3.0+bottle.sway)*(0.012+level*0.022),1.0-exp(-7.0*delta))


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size,Color("#2a3126"))
	c.draw_line(Vector2(40,28),Vector2(560,28),Color("#6b7650"),14.0)
	for i in bottles.size():
		var bottle: Dictionary = bottles[i]
		var x := _x(i)
		var tint: Color = bottle.tint.darkened(0.45) if bottle.shut else bottle.tint
		c.draw_line(Vector2(x,28),Vector2(x,100),Color("#6b7650"),9.0)
		c.draw_rect(Rect2(x-34,190,68,116),tint)
		c.draw_circle(Vector2(x,190),34,tint)
		c.draw_rect(Rect2(x-10,142,20,20),METAL.darkened(0.2))
		dial(c,Vector2(x,92),34,bottle.show,0.0,0.0)
		var turn := PI*0.5 if bottle.shut else 0.0
		c.draw_line(Vector2(x,150)-Vector2.from_angle(turn)*22,Vector2(x,150)+Vector2.from_angle(turn)*22,GOOD if bottle.shut else RED,9.0)
		label(c,Vector2(x,250),str(i+1),Color.WHITE,24)
