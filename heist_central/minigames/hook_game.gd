extends "res://heist_central/minigames/minigame.gd"
## Seilrutsche (Weg D): Enterhaken auf das Turmgesims schießen. Das Fadenkreuz schwankt im Wind
## (Maus führt nach), der grüne Ring am Gesims wandert leicht. [Leertaste] oder Linksklick schießt,
## sobald das Fadenkreuz im Ring liegt. Drei Treffer: Haken sitzt, Seil gespannt, Rolle eingehakt.
## Ein Fehlschuss kostet nur Zeit (der Haken wird wieder eingeholt).

const HITS := 3
var hits := 0
var aim := Vector2(300,170)
var target := Vector2(300,110)
var wind := Vector2.ZERO
var reload := 0.0
var shot_from := Vector2.ZERO
var shot_to := Vector2.ZERO
var shot_time := -1.0
var shot_hit := false
var steps := ["Haken setzen","Seil spannen","Rolle einhaken"]


func _init() -> void:
	super()
	title = "Seilrutsche · Enterhaken"


func _begin() -> void:
	hits = 0
	aim = Vector2(300,190)
	target = Vector2(300,104)
	reload = 0.0
	shot_time = -1.0
	say("Vesper: Ziel aufs Gesims. Der Wind hier oben ist ehrlicher als die Leute da unten.")
	hint.text = "Maus: zielen · [Leertaste] / Linksklick: schießen, wenn das Kreuz im grünen Ring liegt"


func _ring_radius() -> float:
	return 26.0-float(hits)*3.0


func _input_game(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		aim += event.relative*0.9
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_fire()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_E]:
		_fire()


func _fire() -> void:
	if reload>0.0 or done:
		return
	reload = 0.75
	shot_from = Vector2(canvas.size.x*0.5,canvas.size.y-8)
	shot_to = aim
	shot_time = time
	shot_hit = aim.distance_to(target)<=_ring_radius()
	if shot_hit:
		hits += 1
		meter.value = float(hits)/HITS
		sound(&"heist_skill_hit",-6.0,0.9+0.08*hits)
		burst(aim,Color("#d8d2c2"),14,170.0,260.0,0.7)
		flash(GOOD,0.25)
		if hits>=HITS:
			win("Vesper: Sitzt. Einhaken, abstoßen, nicht nach unten schauen.")
		else:
			say("Vesper: %s – gut. Weiter." % steps[hits-1])
			target = Vector2(randf_range(220,380),randf_range(92,128))
	else:
		sound(&"heist_skill_miss",-8.0)
		flash(DANGER,0.4)
		say("Vesper: Daneben. Einholen, neu zielen.")


func _tick(delta: float) -> void:
	reload = maxf(0.0,reload-delta)
	# Wind: weiche Böen, die das Fadenkreuz versetzen; nach jedem Treffer etwas stärker.
	var gust := Vector2(sin(time*1.3)+0.5*sin(time*3.1+1.2),0.55*cos(time*1.7)+0.35*sin(time*2.6))
	wind = gust*(14.0+float(hits)*6.0)
	aim += wind*delta
	aim = aim.clamp(Vector2(20,20),canvas.size-Vector2(20,20))
	target.x += sin(time*0.9)*delta*10.0


func _paint(c: Control,size: Vector2) -> void:
	# Nachthimmel mit Mond, Turmsilhouette, Gesims.
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1424"))
	c.draw_circle(Vector2(size.x*0.82,size.y*0.18),26.0,Color("#e8e4d0"))
	c.draw_circle(Vector2(size.x*0.82-8,size.y*0.18-5),24.0,Color("#0d1424"))
	for i in 24:
		var star := Vector2(fposmod(i*97.0,size.x),fposmod(i*53.0,size.y*0.45))
		c.draw_circle(star,1.0,Color(1,1,1,0.4+0.3*sin(time*2.0+i)))
	var tower := Rect2(size.x*0.5-70,96,140,size.y-96)
	c.draw_rect(tower,Color("#2a2620"))
	c.draw_rect(Rect2(tower.position.x-12,tower.position.y-10,tower.size.x+24,16),Color("#3b352b"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(tower.position.x-6,tower.position.y-10),
		Vector2(tower.get_center().x,30),Vector2(tower.end.x+6,tower.position.y-10)]),Color("#4b5150"))
	c.draw_circle(Vector2(tower.get_center().x,tower.position.y+60),30.0,Color("#d9d2bd"))
	var hand := float(time*0.1)
	c.draw_line(Vector2(tower.get_center().x,tower.position.y+60),Vector2(tower.get_center().x,tower.position.y+60)+Vector2(sin(hand),-cos(hand))*22,Color("#2b2b2b"),3.0)
	# Bereits gesetzte Haken/Seile.
	for i in hits:
		var hook := Vector2(tower.position.x+30+i*40,tower.position.y-4)
		c.draw_line(Vector2(size.x*0.5,size.y),hook,Color("#9a8f7a"),2.0)
		c.draw_circle(hook,4.0,Color("#c9a24b"))
	# Zielring.
	var r := _ring_radius()
	var inside := aim.distance_to(target)<=r
	c.draw_arc(target,r,0,TAU,40,GOOD if inside else Color(0.43,0.82,0.55,0.7),3.0,true)
	c.draw_arc(target,r*0.35,0,TAU,20,Color(0.43,0.82,0.55,0.4),1.5,true)
	# Fliegender Haken.
	if shot_time>=0.0 and time-shot_time<0.35:
		var t := (time-shot_time)/0.35
		var tip := shot_from.lerp(shot_to,t)
		c.draw_line(shot_from,tip,Color("#9a8f7a"),2.0)
		c.draw_circle(tip,5.0,Color("#c9a24b"))
	# Fadenkreuz.
	var col := GOOD if inside else PAPER
	if reload>0.0:
		col = Color(col,0.45)
	c.draw_arc(aim,12.0,0,TAU,24,col,2.0,true)
	for d in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]:
		c.draw_line(aim+d*6,aim+d*18,col,2.0)
	label(c,Vector2(size.x*0.5,size.y-12),"%s  (%d/%d)" % [steps[mini(hits,HITS-1)],hits,HITS],BRASS,16)
