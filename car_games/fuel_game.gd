extends "res://car_games/car_game.gd"
## Tanken aus dem Kanister: Trichter treffen und gefühlvoll kippen. Zu schnell läuft der Trichter über. Was daneben
## geht, fehlt am Ende: Der Tank ist so voll, wie man getroffen hat. Wer sauber gießt, schafft 100 %.

var pour := 0.0
var can_x := 300.0
var funnel_x := 300.0
var bowl := 0.0
var tank := 0.0
## Tankstand vorher und Rest im Kanister, beides als Anteil vom vollen Tank.
var start := 0.0
var can := 1.0
var full_can := 1.0
var spilled := 0.0
var holding := false
var keys := {}
var gulp := 0.0


func _init() -> void:
	super()
	title = "Tank auffüllen"


func _begin() -> void:
	pour = 0.0
	bowl = 0.0
	tank = start
	full_can = (1.0-start)*(1.15+0.14*int(spec.get("rarity",1)))+0.02
	can = full_can
	spilled = 0.0
	holding = false
	can_x = 230.0
	keys.clear()
	say("Der Trichter wackelt. Was daneben geht, fehlt nachher im Tank.")
	hint.text = "[Leertaste] oder Maustaste halten: kippen · Maus oder [A]/[D]: Kanister bewegen"


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.keycode in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT]:
		keys[event.keycode] = event.pressed
	elif event is InputEventMouseMotion:
		can_x = clampf(can_x+event.relative.x*0.8,90.0,510.0)
	elif pressed(event):
		holding = true
	elif released(event):
		holding = false


func _tick(delta: float) -> void:
	var move := int(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false))-int(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
	can_x = clampf(can_x+move*delta*230.0,90.0,510.0)
	funnel_x = 300.0+sin(time*0.8)*70.0+sin(time*1.9+1.0)*22.0
	pour = move_toward(pour,1.0 if holding and can>0.0 else 0.0,delta*(0.75 if holding else 2.4))
	var flow := maxf(0.0,pour-0.28)/0.72
	var hit := absf(can_x-funnel_x)<34.0
	if can<=0.0:
		flow = 0.0
	can = maxf(0.0,can-flow*delta*0.50)
	if flow>0.0:
		_quiet -= delta
		if hit:
			bowl += flow*delta*0.62
			if _quiet<=0.0:
				_quiet = 0.20
				sound(&"heist_ratchet",-22.0,0.5+tank*0.7)
		else:
			spilled += flow*delta
			particles.append({"p":Vector2(can_x,236),"v":Vector2(randf_range(-70,70),-60),"c":Color("#ffb347"),"t":0.5,"g":420.0,"s":2.5})
	var drain := minf(bowl,delta*0.27)
	bowl -= drain
	tank += drain*0.80
	if bowl>1.0:
		spilled += bowl-1.0+delta*0.5
		bowl = 1.0
		particles.append({"p":Vector2(funnel_x+randf_range(-34,34),176),"v":Vector2(randf_range(-60,60),-50),"c":Color("#ffb347"),"t":0.6,"g":420.0,"s":2.8})
	if spilled>0.9:
		spilled = 0.0
		bad("Mehr daneben als drin. Und bitte niemand rauchen.")
	tank = minf(tank,1.0)
	meter.value = tank
	if tank>=0.995:
		tank = 1.0
		win("Randvoll. 100 Prozent.")
	elif can<=0.0 and bowl<=0.001:
		win("Kanister leer. Der Tank ist jetzt zu %d %% voll." % roundi(tank*100))


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size,Color("#8d2f2a"))
	c.draw_rect(Rect2(0,216,size.x,104),Color("#742620"))
	c.draw_line(Vector2(0,214),Vector2(size.x,214),Color("#c0584e"),4.0)
	c.draw_circle(Vector2(300,266),38,Color("#1b1f22"))
	c.draw_circle(Vector2(300,266),30,Color("#0b0d0e"))
	# Trichter mit Füllstand.
	var top := 168.0
	var rim := [Vector2(funnel_x-42,top),Vector2(funnel_x+42,top)]
	if bowl>0.01:
		var width := lerpf(9.0,38.0,bowl)
		c.draw_colored_polygon(PackedVector2Array([Vector2(funnel_x-width,228-bowl*56),Vector2(funnel_x+width,228-bowl*56),Vector2(funnel_x+8,229),Vector2(funnel_x-8,229)]),Color("#ffb347"))
	c.draw_polyline(PackedVector2Array([rim[0],Vector2(funnel_x-9,230),Vector2(lerpf(funnel_x,300,0.7)-6,262)]),Color("#dfe5e8"),5.0,true)
	c.draw_polyline(PackedVector2Array([rim[1],Vector2(funnel_x+9,230),Vector2(lerpf(funnel_x,300,0.7)+6,262)]),Color("#dfe5e8"),5.0,true)
	var ready := absf(can_x-funnel_x)<34.0
	c.draw_line(rim[0],rim[1],GOOD if ready else ORANGE,3.0)
	# Kanister, dreht um die Tülle.
	var tilt := -pour*1.25
	var spout := Vector2(can_x,86)
	c.draw_set_transform(spout,tilt)
	c.draw_line(Vector2.ZERO,Vector2(26,22),Color("#22282b"),12.0,true)
	c.draw_rect(Rect2(24,8,118,92),Color("#3f6b3a"))
	c.draw_rect(Rect2(24,8,118,14),Color("#56894f"))
	c.draw_line(Vector2(38,32),Vector2(128,88),Color("#2f5230"),5.0)
	c.draw_line(Vector2(128,32),Vector2(38,88),Color("#2f5230"),5.0)
	for i in 3:
		c.draw_rect(Rect2(52+i*24,-4,14,12),Color("#2f5230"))
	c.draw_set_transform(Vector2.ZERO)
	var flow := maxf(0.0,pour-0.28)/0.72
	if flow>0.0 and not done:
		var end := 172.0 if ready else 236.0
		c.draw_line(spout+Vector2(0,2),Vector2(can_x-3,end),Color("#ffb347"),3.0+flow*9.0,true)
	# Tankanzeige.
	c.draw_rect(Rect2(548,60,26,190),Color("#0c1013"))
	c.draw_rect(Rect2(551,247-184*tank,20,184*tank),Color("#ffb347"))
	c.draw_rect(Rect2(548,60,26,190),METAL,false,2.0)
	label(c,Vector2(561,52),"%d%%" % roundi(tank*100),PAPER,14)
	label(c,Vector2(70,38),"Im Kanister",Color("#ffd9c9"),13)
	c.draw_rect(Rect2(22,46,96,8),Color("#0c1013"))
	c.draw_rect(Rect2(22,46,96*clampf(can/full_can,0,1),8),Color("#ffb347") if can>full_can*0.25 else DANGER)
