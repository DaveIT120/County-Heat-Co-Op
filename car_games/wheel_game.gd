extends "res://car_games/car_game.gd"
## Radwechsel: fünf Muttern über Kreuz lösen, neues Rad auf die Bolzen drehen, Muttern über Kreuz anziehen.

const STAR := [0,2,4,1,3]
const HUB := Vector2(300,170)
var stage := 0
var at := 0
var nuts := [1.0,1.0,1.0,1.0,1.0]
var turn := 0.0
var drift := 0.0
var slide := 0.0
var holding := false
var torque := 0.0
var spin := 0.0
var target := -1
var keys := {}


func _init() -> void:
	super()
	title = "Rad wechseln"


func _begin() -> void:
	stage = 0
	at = 0
	nuts = [1.0,1.0,1.0,1.0,1.0]
	slide = 0.0
	torque = 0.0
	holding = false
	target = -1
	keys.clear()
	say("Immer über Kreuz, sonst eiert es. Fang bei der orangen Mutter an.")
	hint.text = "Orange Mutter anklicken und halten: lösen · oder [Leertaste] halten"


func _nut(index: int) -> Vector2:
	return HUB+Vector2.from_angle(-PI*0.5+index*TAU/5.0)*46.0


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.keycode in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT]:
		keys[event.keycode] = event.pressed
	if stage==1:
		if pressed(event) and slide<=0.0:
			var off := fposmod(turn+TAU/10.0,TAU/5.0)-TAU/10.0
			if absf(off)<0.075:
				turn -= off
				stage = 2
				at = 0
				nuts = [0.0,0.0,0.0,0.0,0.0]
				good(HUB)
				sound(&"heist_grate_bolt",-5.0,0.8)
				meter.value = 0.6
				say("Sitzt. Muttern wieder über Kreuz anziehen und im grünen Bereich loslassen.")
				hint.text = "Orange Mutter anklicken und halten · loslassen, wenn der Zeiger grün steht"
			else:
				bad("Die Löcher treffen die Bolzen nicht.")
		return
	if pressed(event):
		if event is InputEventMouseButton:
			var spot := local_mouse(event)
			target = -1
			for i in 5:
				if spot.distance_to(_nut(i))<21.0:
					target = i
			if target<0:
				return
			if target!=STAR[at]:
				bad("Falsche Reihenfolge. Immer die gegenüber.")
				return
		target = STAR[at]
		holding = true
		torque = 0.0
	elif released(event) and holding:
		holding = false
		if stage==2:
			if torque>=0.60 and torque<=0.82:
				nuts[target] = 1.0
				_next()
			else:
				bad("Zu locker, das Rad überholt dich noch." if torque<0.60 else "Zu fest. Noch einmal lösen.")
				torque = 0.0


func _next() -> void:
	good(_nut(target))
	at += 1
	holding = false
	torque = 0.0
	meter.value = at*0.09 if stage==0 else 0.6+at*0.08
	if at>=5:
		if stage==0:
			stage = 1
			slide = 1.0
			turn = randf_range(0.25,1.0)
			say("Alter Reifen runter, neuer drauf. Dreh ihn, bis die Löcher auf den Bolzen liegen.")
			hint.text = "[A]/[D] halten: Rad drehen · [Leertaste] oder Klick: aufsetzen"
			sound(&"heist_grate_off",-7.0)
		else:
			win("Fünf von fünf. Mehr als die meisten hier haben.")


func _tick(delta: float) -> void:
	slide = maxf(0.0,slide-delta*0.75)
	if stage==1:
		var move := int(keys.get(KEY_D,false) or keys.get(KEY_RIGHT,false))-int(keys.get(KEY_A,false) or keys.get(KEY_LEFT,false))
		drift = lerpf(drift,move*0.85,minf(1.0,delta*7.0))
		turn += (drift+sin(time*1.7)*0.10)*delta
	elif holding:
		spin += delta*26.0
		_quiet -= delta
		if _quiet<=0.0:
			_quiet = 0.07
			sound(&"heist_ratchet",-13.0,0.7+torque)
			burst(_nut(target),Color("#ffd27a"),2,110.0)
		if stage==0:
			nuts[target] = maxf(0.0,nuts[target]-delta*1.9)
			if nuts[target]<=0.0:
				_next()
		else:
			torque += delta*(0.55+torque*0.6)
			if torque>=1.0:
				holding = false
				torque = 0.0
				bad("Überdreht! Gewinde schonen, noch einmal.")


func _tire(c: Control, at_point: Vector2, angle: float, fresh: bool, holes: bool) -> void:
	c.draw_circle(at_point,128,Color("#121416"))
	c.draw_arc(at_point,118,0,TAU,64,Color("#24282b"),10.0,true)
	for i in 30:
		var way := Vector2.from_angle(angle+i*TAU/30.0)
		c.draw_line(at_point+way*121,at_point+way*129,Color("#2f3538") if fresh else Color("#1b1e20"),6.0)
	c.draw_circle(at_point,86,rarity.lerp(Color("#c3cbd0"),0.6) if fresh else Color("#7a7068"))
	c.draw_circle(at_point,76,Color("#5b666c") if fresh else Color("#4f4841"))
	for i in 5:
		var way := Vector2.from_angle(angle-PI*0.5+(i+0.5)*TAU/5.0)
		c.draw_line(at_point+way*20,at_point+way*82,Color("#d5dcdf") if fresh else Color("#8a8078"),19.0)
	c.draw_circle(at_point,62,Color("#aab4b9") if fresh else Color("#80766c"))
	if holes:
		for i in 5:
			c.draw_circle(at_point+Vector2.from_angle(angle-PI*0.5+i*TAU/5.0)*46.0,11,Color("#101315"))
	c.draw_circle(at_point,17,Color("#e2e8ea") if fresh else Color("#5e564e"))


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#8d2f2a"))
	c.draw_rect(Rect2(0,0,size.x,40),Color("#a33c34"))
	c.draw_rect(Rect2(0,272,size.x,48),Color("#33393d"))
	c.draw_circle(HUB,152,Color("#15181a"))
	c.draw_circle(HUB,84,Color("#6d777c"))
	c.draw_arc(HUB,70,0,TAU,48,Color("#8b969b"),14.0,true)
	c.draw_rect(Rect2(HUB+Vector2(52,-52),Vector2(40,92)),Color("#c8502a"))
	for i in 5:
		c.draw_circle(_nut(i),7,Color("#dfe5e8"))
	var gone := HUB+Vector2(-520*(1.0-slide),40*sin((1.0-slide)*PI))
	if stage==0:
		_tire(c,HUB,0.0,false,false)
	elif stage==1:
		if slide>0.0:
			_tire(c,gone,-(1.0-slide)*5.0,false,true)
			_tire(c,HUB+Vector2(520*slide,0),turn+slide*5.0,true,true)
		else:
			_tire(c,HUB,turn,true,true)
			for i in 5:
				c.draw_circle(_nut(i),5,ORANGE)
	else:
		_tire(c,HUB,turn,true,false)
	if stage!=1:
		for i in 5:
			var place := _nut(i)
			var gap: float = 1.0-nuts[i] if stage==0 else 0.0
			var there: bool = nuts[i]>0.0 or stage==2
			if there:
				draw_bolt(c,place+Vector2(0,gap*8),12.0+gap*4.0,spin if holding and i==target else 0.0,GOOD.darkened(0.2) if stage==2 and nuts[i]>=1.0 else METAL)
			if at<5 and i==STAR[at] and not done:
				c.draw_arc(place,20,0,TAU,30,Color(ORANGE,0.6+0.4*sin(time*7.0)),3.0,true)
		if holding and target>=0:
			var place := _nut(target)
			c.draw_line(place,place+Vector2(74,58),Color("#dfe5e8"),12.0)
			c.draw_line(place+Vector2(60,46),place+Vector2(150,118),Color("#2d6f8f"),38.0)
			c.draw_line(place+Vector2(140,92),place+Vector2(120,170),Color("#22282b"),24.0)
	if stage==2 and not done:
		dial(c,Vector2(516,104),50,torque,0.60,0.82)
	steps(c,size,["Lösen","Aufsetzen","Anziehen"],stage)
