extends "res://security_games/security_game.gd"
## Druckplatte: genau das Gewicht auflegen, bei dem die Feder stehen bleibt.

var weights: Array[int] = []
var placed: Array[bool] = []
var target := 0
var needle := 0.0


func _init() -> void:
	super()
	title = "Gegengewicht"


func _begin() -> void:
	weights.clear()
	placed.clear()
	var count := 5 if level<0.5 else 6
	while weights.size()<count:
		var value := randi_range(2,19)
		if value not in weights:
			weights.append(value)
	for i in count:
		placed.append(false)
	var pick := range(count)
	pick.shuffle()
	target = 0
	for i in 3:
		target += weights[pick[i]]
	needle = 0.0
	say("Leg genau %d kg auf. Ist es zu viel, klickt die Platte." % target)
	hint.text = "Gewichte anklicken oder [1] bis [%d]" % count


func total() -> int:
	var sum := 0
	for i in weights.size():
		sum += weights[i] if placed[i] else 0
	return sum


func toggle(i: int) -> void:
	if i<0 or i>=weights.size():
		return
	placed[i] = not placed[i]
	sound(&"heist_grate_bolt",-14.0,0.7 if placed[i] else 1.0)
	if total()==target:
		solved("Die Feder steht still. Du kannst darüberlaufen.")
	elif total()>target:
		placed[i] = false
		miss("Zu schwer! Nimm etwas herunter.")
	meter.value = clampf(float(total())/target,0.0,1.0)


func _slot(i: int) -> Vector2:
	return Vector2(300+(i-(weights.size()-1)*0.5)*84.0,264)


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_9:
		toggle(event.keycode-KEY_1)
	elif clicked(event):
		var at := local_mouse(event)
		for i in weights.size():
			if Rect2(_slot(i)-Vector2(36,44),Vector2(72,88)).has_point(at):
				toggle(i)
				return


func _tick(delta: float) -> void:
	needle = lerpf(needle,float(total()),1.0-exp(-8.0*delta))


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	dial(c,Vector2(130,110),66,needle/(target*1.4),1.0/1.4-0.03,1.0/1.4+0.03)
	label(c,Vector2(130,196),"%d / %d kg" % [total(),target],Color.WHITE,20)
	var sink := minf(needle/target,1.0)*16.0
	c.draw_rect(Rect2(260,170+sink,290,16),Color("#4a5257"))
	c.draw_rect(Rect2(260,170+sink,290,4),Color("#ffb13b"))
	c.draw_rect(Rect2(250,206,310,10),Color("#23292c"))
	var x := 276.0
	for i in weights.size():
		var at := _slot(i)
		if placed[i]:
			var wide := 26.0+weights[i]*1.4
			_iron(c,Rect2(x,170+sink-18-weights[i]*2.2,wide,18+weights[i]*2.2),weights[i])
			x += wide+4
			c.draw_rect(Rect2(at-Vector2(34,30),Vector2(68,70)),Color(1,1,1,0.05),false,2.0)
		else:
			_iron(c,Rect2(at-Vector2(28,12+weights[i]),Vector2(56,30+weights[i])),weights[i])
		label(c,at+Vector2(0,38),str(i+1),Color("#7f8d94"),13)


func _iron(c: Control, rect: Rect2, kilo: int) -> void:
	c.draw_rect(rect,Color("#30383c"))
	c.draw_rect(rect,Color("#7d8a90"),false,2.0)
	c.draw_rect(Rect2(rect.get_center().x-6,rect.position.y-7,12,7),Color("#7d8a90"))
	label(c,rect.get_center()+Vector2(0,6),str(kilo),Color.WHITE,16)
