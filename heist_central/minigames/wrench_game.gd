extends "res://heist_central/minigames/minigame.gd"
## Kanalgitter abschrauben: vier rostige Bolzen. Die Ratsche mit A und D im Wechsel drehen –
## zu hastig rutscht sie ab. Festgerostete Bolzen erst mit der Leertaste lockerklopfen.
## Jeder Bolzen fällt heraus, am Ende kippt das Gitter zur Seite.

const TURNS := 7
var bolts: Array = []
var current := 0
var last_key := ""
var last_press := -1.0
var wrench_angle := 0.0
var grate_fall := 0.0


func _init() -> void:
	super()
	title = "Kanalgitter abschrauben"


func _begin() -> void:
	bolts.clear()
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var stuck := randi()%4
	for i in 4:
		bolts.append({"dir":corners[i],"turns":0,"rust":3 if i==stuck else 0,"angle":randf()*TAU,"out":0.0,"done":false})
	current = 0
	grate_fall = 0.0
	say("Vesper: Vier Bolzen. Linksherum, wie das Leben. Und nicht hetzen.")
	_update_hint()


func _update_hint() -> void:
	if current>=4:
		hint.text = "Gitter ist frei."
	elif bolts[current].rust>0:
		hint.text = "Bolzen %d sitzt fest – [Leertaste] Rost losklopfen (%d×)" % [current+1,bolts[current].rust]
	else:
		hint.text = "Bolzen %d · [A] und [D] im Wechsel drehen · ruhig bleiben" % (current+1)


func _input_game(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or current>=4:
		return
	var bolt: Dictionary = bolts[current]
	if event.keycode==KEY_SPACE:
		if bolt.rust>0:
			bolt.rust -= 1
			flash(Color("#b05a2a"),0.6)
			burst(_bolt_pos(current,canvas.size),Color("#a5552a"),14,190.0)
			sound(&"heist_grate_bolt",-4.0,0.7)
			if bolt.rust==0:
				say("Vesper: Na also. Rost ist auch nur Angst vor Bewegung.")
			_update_hint()
		return
	var key := "A" if event.keycode==KEY_A else ("D" if event.keycode==KEY_D else "")
	if key.is_empty():
		return
	if bolt.rust>0:
		say("Vesper: Der klemmt. Klopf ihn locker.")
		sound(&"heist_skill_miss",-10.0)
		return
	if key==last_key:
		return
	var gap := time-last_press
	last_key = key
	last_press = time
	if gap<0.11:
		# Zu schnell: Ratsche rutscht ab, ein Schritt zurück.
		bolt.turns = maxi(0,bolt.turns-1)
		flash(DANGER,0.4)
		sound(&"heist_skill_miss",-9.0,1.2)
		hint.text = "Abgerutscht! Gleichmäßig drehen."
		return
	bolt.turns += 1
	bolt.angle -= TAU/12.0
	wrench_angle = -0.55 if key=="A" else 0.35
	sound(&"heist_ratchet",-8.0,0.9+0.04*bolt.turns)
	burst(_bolt_pos(current,canvas.size),Color("#7d6a55"),3,60.0)
	if bolt.turns>=TURNS:
		bolt.done = true
		sound(&"heist_skill_hit",-6.0)
		current += 1
		meter.value = float(current)/4.0
		if current==2:
			say("Vesper: Halbzeit. Nicht pfeifen.")
		if current>=4:
			win("Vesper: Gut. Und jetzt rein da, bevor jemand fragt.")
			sound(&"heist_grate_off",-4.0)
	_update_hint()


func _tick(delta: float) -> void:
	wrench_angle = lerpf(wrench_angle,0.0,delta*6.0)
	for bolt in bolts:
		if bolt.done:
			bolt.out = minf(1.0,bolt.out+delta*1.6)


func _bolt_pos(index: int,size: Vector2) -> Vector2:
	var center := size*0.5+Vector2(0,10)
	var dir: Vector2 = bolts[index].dir
	return center+dir*Vector2(150,105)


func _paint(c: Control,size: Vector2) -> void:
	if done:
		grate_fall = minf(1.0,grate_fall+0.02)
	var center := size*0.5+Vector2(0,10)
	# Betonkopf und dunkles Rohr dahinter.
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#3e3c37"))
	for i in 9:
		c.draw_line(Vector2(0,30+i*36),Vector2(size.x,24+i*36),Color("#34322e"),2.0)
	c.draw_circle(center,150,Color("#2b2a27"))
	c.draw_circle(center,132,Color("#070808"))
	# Wasser-Rinnsal.
	var water := PackedVector2Array()
	for i in 21:
		var x := center.x-120+i*12
		water.append(Vector2(x,center.y+118+sin(time*4.0+i*0.7)*2.0))
	c.draw_polyline(water,Color("#4f7377"),4.0)
	# Gitter (kippt am Ende nach rechts weg).
	var tilt := grate_fall*1.25
	var origin := center+Vector2(190,130)
	var xf := Transform2D(tilt,origin)*Transform2D(0.0,-origin)
	c.draw_set_transform_matrix(xf)
	var frame := Rect2(center-Vector2(185,130),Vector2(370,260))
	c.draw_rect(frame,Color("#2d2f2f"),false,10.0)
	for i in 9:
		var x := frame.position.x+22+i*41
		c.draw_rect(Rect2(x,frame.position.y,9,frame.size.y),Color("#3c403f"))
		c.draw_rect(Rect2(x+1,frame.position.y,3,frame.size.y),Color("#5c6260"))
	for y in [frame.position.y+60,frame.position.y+200]:
		c.draw_rect(Rect2(frame.position.x,y,frame.size.x,10),Color("#3c403f"))
	for i in bolts.size():
		var bolt: Dictionary = bolts[i]
		var at := _bolt_pos(i,size)+Vector2(0,bolt.out*260.0)
		var color := Color("#8f8473") if bolt.rust==0 else Color("#9a5a33")
		if bolt.out<1.0:
			draw_bolt(c,at,17.0,bolt.angle,color)
			if i==current and not done:
				c.draw_arc(at,26,0,TAU,40,Color(BRASS,0.5+0.5*sin(time*6.0)),2.0)
				var progress := float(bolt.turns)/TURNS
				c.draw_arc(at,32,-PI*0.5,-PI*0.5+TAU*progress,40,GOOD,4.0)
	c.draw_set_transform(Vector2.ZERO)
	# Ratsche am aktiven Bolzen.
	if current<4 and not done:
		var at := _bolt_pos(current,size)
		var angle: float = bolts[current].angle+wrench_angle+PI*0.75
		var tip := at+Vector2(cos(angle),sin(angle))*120.0
		c.draw_line(at,tip,Color("#b9bcbd"),14.0)
		c.draw_line(at,tip,Color("#e6e8e9"),4.0)
		c.draw_circle(at,20,Color("#c7cacb"))
		c.draw_circle(at,11,Color("#5b5f61"))
		c.draw_line(tip-Vector2(cos(angle),sin(angle))*40.0,tip,Color("#7a2a22"),18.0)
