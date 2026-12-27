extends "res://car_games/car_game.gd"
## Motor mit dem Kran einsetzen: Laufkatze mit A/D fahren, Pendeln abwarten, mit Leertaste ablassen. Zuerst muss
## der alte raus, dann der neue rein.

const SLOT := 330.0
const TOP := 62.0
const FLOOR := 214.0
var stage := 0
var trolley := 120.0
var swing := 0.0
var swing_speed := 0.0
var rope := 40.0
var move := 0
var lowering := false
var keys := {}
var bump := 0.0


func _init() -> void:
	super()
	title = "Motor tauschen"


func _begin() -> void:
	stage = 0
	trolley = 120.0
	swing = 0.0
	swing_speed = 0.0
	rope = 40.0
	keys.clear()
	lowering = false
	say("Haken über den alten Motor fahren und ablassen.")
	hint.text = "[A]/[D] halten: Kran fahren · [Leertaste] oder Maus halten: ablassen"


func _load_at() -> Vector2:
	return Vector2(trolley,TOP)+Vector2(sin(swing),cos(swing))*rope


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.keycode in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT]:
		keys[event.keycode] = event.pressed
	elif pressed(event):
		lowering = true
	elif released(event):
		lowering = false


func _tick(delta: float) -> void:
	move = int(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false))-int(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
	var before := trolley
	trolley = clampf(trolley+move*delta*150.0,70.0,530.0)
	var pull := (trolley-before)/maxf(delta,0.001)
	bump = maxf(0.0,bump-delta)
	# Pendel: Fahren stößt an, der Rest schwingt langsam aus.
	swing_speed += (-sin(swing)*9.0-swing_speed*1.05-(pull-get_meta("pull",0.0))*0.011)*delta*1.6-(pull-get_meta("pull",0.0))*0.0024
	set_meta("pull",pull)
	swing = clampf(swing+swing_speed*delta,-0.7,0.7)
	var heavy := stage in [1,2]
	var limit := FLOOR-TOP-(34.0 if heavy else 60.0)
	if lowering and bump<=0.0:
		rope = minf(rope+delta*(58.0 if heavy else 96.0),limit)
	elif not lowering:
		rope = maxf(40.0,rope-delta*70.0)
	_quiet -= delta
	if (lowering and rope<limit or move!=0) and _quiet<=0.0:
		_quiet = 0.12
		sound(&"heist_ratchet",-17.0,0.7)
	var at := _load_at()
	match stage:
		0:
			if rope>=limit-1.0:
				if absf(at.x-SLOT)<26.0:
					stage = 1
					good(at)
					meter.value = 0.3
					say("Hängt. Anheben und den Schrott links abstellen.")
				else:
					bump = 0.5
					lowering = false
					rope -= 24.0
					bad("Der Haken greift ins Leere.")
		1:
			if rope<92.0 and trolley<150.0 and not lowering:
				stage = 2
				good(at)
				sound(&"heist_grate_off",-8.0)
				meter.value = 0.55
				say("Weg damit. Der neue hängt schon. Ausrichten, ausschwingen lassen, ablassen.")
		2:
			if rope>=limit-26.0 and absf(at.x-SLOT)>15.0:
				rope = limit-60.0
				bump = 0.6
				lowering = false
				swing_speed += signf(at.x-SLOT)*0.5
				burst(at+Vector2(0,30),Color("#ffd27a"),18,220.0)
				bad("Angeeckt! Erst ausrichten und das Pendeln abwarten.")
			elif rope>=limit-1.0:
				trolley = SLOT
				swing = 0.0
				burst(Vector2(SLOT,FLOOR),Color("#ffd27a"),24,200.0)
				win("Passt auf den Millimeter. Fast.")


func _motor(c: Control, at: Vector2, tilt: float, fresh: bool) -> void:
	c.draw_set_transform(at,tilt)
	var block := rarity.lerp(Color("#8d979c"),0.55) if fresh else Color("#5b4a3e")
	c.draw_rect(Rect2(-58,-26,116,56),block)
	c.draw_rect(Rect2(-50,-42,44,18),block.lightened(0.18))
	c.draw_rect(Rect2(6,-42,44,18),block.lightened(0.18))
	for i in 4:
		c.draw_rect(Rect2(-54+i*30,-18,18,30),block.darkened(0.25))
	c.draw_circle(Vector2(-40,18),14,Color("#30393e"))
	c.draw_circle(Vector2(-40,18),6,Color("#c3cbd0"))
	c.draw_circle(Vector2(0,20),10,Color("#30393e"))
	c.draw_rect(Rect2(-66,6,10,10),Color("#2c3337"))
	c.draw_rect(Rect2(56,6,10,10),Color("#2c3337"))
	if not fresh:
		c.draw_circle(Vector2(24,2),11,Color("#2a211b"))
		c.draw_circle(Vector2(-12,10),7,Color("#2a211b"))
	c.draw_set_transform(Vector2.ZERO)


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#27323a"))
	for i in 9:
		c.draw_line(Vector2(i*75,50),Vector2(i*75,280),Color("#2e3a42"),3.0)
	c.draw_rect(Rect2(0,276,size.x,44),Color("#3b4348"))
	# Auto im Schnitt mit Motorraum.
	var body := Color("#8d2f2a")
	c.draw_colored_polygon(PackedVector2Array([Vector2(210,170),Vector2(256,164),Vector2(256,250),Vector2(196,250),Vector2(196,196)]),body)
	c.draw_colored_polygon(PackedVector2Array([Vector2(404,160),Vector2(436,150),Vector2(480,96),Vector2(600,92),Vector2(600,250),Vector2(404,250)]),body)
	c.draw_colored_polygon(PackedVector2Array([Vector2(450,148),Vector2(488,104),Vector2(600,100),Vector2(600,148)]),Color("#7fa6b5"))
	c.draw_rect(Rect2(196,246,404,12),Color("#1c2226"))
	c.draw_line(Vector2(404,160),Vector2(372,72),body.lightened(0.15),7.0)
	for x in [262.0,548.0]:
		c.draw_circle(Vector2(x,262),30,Color("#15181a"))
		c.draw_circle(Vector2(x,262),15,Color("#9aa6ac"))
	for x in [272.0,388.0]:
		c.draw_rect(Rect2(x-7,224,14,22),Color("#c3cbd0"))
	if stage==0:
		_motor(c,Vector2(SLOT,FLOOR),0.0,false)
	if stage>=2:
		_motor(c,Vector2(62,248),0.25,false)
	# Kran.
	c.draw_rect(Rect2(0,44,size.x,11),Color("#e0a02c"))
	for i in 20:
		c.draw_line(Vector2(i*32,44),Vector2(i*32+16,55),Color("#2b2f31"),5.0)
	var at := _load_at() if not done else Vector2(SLOT,FLOOR-34)
	c.draw_rect(Rect2(trolley-22,40,44,24),Color("#5b676d"))
	c.draw_line(Vector2(trolley,TOP),at,Color("#cfd6da"),3.0)
	c.draw_arc(at+Vector2(0,7),8,-0.8,PI*1.1,14,Color("#e8e2d0"),4.0,true)
	if stage in [1,2] or done:
		for side in [-1,1]:
			c.draw_line(at,at+Vector2(side*42,20).rotated(-swing),Color("#8d979c"),2.0)
		_motor(c,at+Vector2(0,34).rotated(-swing),-swing*0.8 if not done else 0.0,stage==2 or done)
	if not done:
		var aim := SLOT if stage!=1 else 100.0
		var fine := absf(at.x-aim)<(15.0 if stage==2 else 26.0)
		c.draw_dashed_line(Vector2(aim,64),Vector2(aim,238),Color(GOOD if fine else ORANGE,0.7),2.0,8.0)
	steps(c,size,["Alten einhaken","Rausheben","Neuen einsetzen"],mini(stage,2))
