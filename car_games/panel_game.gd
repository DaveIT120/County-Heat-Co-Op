extends "res://car_games/car_game.gd"
## Karosserie: drei Dellen im Takt ausbeulen, dann vier Schrauben mit dem Akkuschrauber anziehen.

const DENTS := [Vector2(175,120),Vector2(330,205),Vector2(455,115)]
const SCREWS := [Vector2(70,70),Vector2(530,70),Vector2(530,262),Vector2(70,262)]
var stage := 0
var depth := [1.0,1.0,1.0]
var tight := [0.0,0.0,0.0,0.0]
var at := 0
var ring := 1.0
var hammer := 0.0
var holding := false
var spin := 0.0
var low := 0.62


func _init() -> void:
	super()
	title = "Karosserie richten"


func _begin() -> void:
	stage = 0
	depth = [1.0,1.0,1.0]
	tight = [0.0,0.0,0.0,0.0]
	at = 0
	ring = 1.0
	holding = false
	say("Drei Dellen im Blech. Schlag zu, wenn der Ring auf der Delle liegt.")
	hint.text = "[Leertaste] oder Klick: Hammerschlag, wenn der Ring grün wird"


func _on_mark() -> bool:
	return ring>0.16 and ring<0.40


func _input_game(event: InputEvent) -> void:
	if stage==0:
		if pressed(event):
			hammer = 1.0
			if _on_mark():
				depth[at] = maxf(0.0,depth[at]-0.5)
				good(DENTS[at])
				sound(&"heist_grate_bolt",-5.0,1.25)
				if depth[at]<=0.0:
					at += 1
					meter.value = at*0.14
					if at>=3:
						stage = 1
						at = 0
						say("Glatt wie neu. Jetzt die Schrauben: halten und im grünen Bereich loslassen.")
						hint.text = "[Leertaste] oder Maus halten: schrauben · loslassen im grünen Bereich"
			else:
				bad("Daneben. Das gibt höchstens eine neue Delle.")
			ring = 1.0
	elif pressed(event):
		holding = true
	elif released(event) and holding:
		holding = false
		if tight[at]>=low and tight[at]<=low+0.22:
			good(SCREWS[at])
			at += 1
			low = randf_range(0.50,0.68)
			meter.value = 0.42+at*0.145
			if at>=4:
				win("Sitzt, wackelt nicht, hat keine Luft.")
		elif tight[at]>low+0.22:
			tight[at] = 0.25
			bad("Überdreht! Ein Stück zurück und noch einmal.")
		else:
			say("Noch zu locker.")


func _tick(delta: float) -> void:
	hammer = maxf(0.0,hammer-delta*5.0)
	if stage==0:
		ring -= delta*(0.80+at*0.10)
		if ring<=0.02:
			ring = 1.0
	elif holding and at<4:
		tight[at] = minf(1.0,tight[at]+delta*(0.45+tight[at]*0.55))
		spin += delta*22.0
		_quiet -= delta
		if _quiet<=0.0:
			_quiet = 0.09
			sound(&"heist_ratchet",-14.0,0.8+tight[at]*0.8)
			burst(SCREWS[at],Color("#e8c27a"),2,90.0)
		if tight[at]>=1.0:
			holding = false
			tight[at] = 0.25
			bad("Überdreht! Ein Stück zurück und noch einmal.")


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size,Color("#20282c"))
	# Kotflügel als Blechtafel mit Glanz.
	var panel := Rect2(40,42,520,248)
	c.draw_rect(panel,Color("#9a3a30"))
	c.draw_rect(Rect2(40,42,520,60),Color("#b34a3e"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(120,42),Vector2(190,42),Vector2(90,290),Vector2(40,290),Vector2(40,240)]),Color(1,1,1,0.07))
	c.draw_line(Vector2(40,200),Vector2(560,186),Color("#7c2c25"),3.0)
	for i in 3:
		var place: Vector2 = DENTS[i]
		if depth[i]>0.0:
			var size_of: float = 34.0*depth[i]
			c.draw_circle(place,size_of+6,Color("#7f2b24"))
			c.draw_circle(place+Vector2(2,3),size_of,Color("#5f1f1a"))
			c.draw_arc(place,size_of+3,0.4,2.6,18,Color("#d0766a"),3.0,true)
		else:
			c.draw_line(place+Vector2(-12,-10),place+Vector2(14,-14),Color(1,1,1,0.30),3.0)
	for i in 4:
		var turned := spin if stage==1 and i==at else i*0.7
		draw_bolt(c,SCREWS[i],13.0,turned,GOOD.darkened(0.25) if stage==1 and i<at else METAL)
	if stage==0 and at<3 and not done:
		var place: Vector2 = DENTS[at]
		c.draw_arc(place,14+ring*88,0,TAU,40,GOOD if _on_mark() else PAPER,4.0,true)
		c.draw_arc(place,14+0.28*88,0,TAU,40,Color(GOOD,0.35),2.0,true)
		var angle := -0.9+hammer*1.0
		var grip := place+Vector2(110,-70)
		var head := place+Vector2(12,-10)+Vector2.from_angle(angle)*44*(1.0-hammer)
		c.draw_line(grip,head,Color("#8a5a34"),10.0,true)
		c.draw_line(head-Vector2(16,12),head+Vector2(14,10),Color("#cdd4d8"),20.0)
	elif stage==1 and at<4 and not done:
		var screw: Vector2 = SCREWS[at]
		c.draw_arc(screw,20,0,TAU,30,Color(ORANGE,0.6+0.4*sin(time*7.0)),2.5,true)
		var away := (size*0.5-screw).normalized()
		c.draw_line(screw+away*12,screw+away*44,Color("#dfe5e8"),5.0)
		c.draw_line(screw+away*44,screw+away*104,Color("#e0a02c"),30.0)
		c.draw_line(screw+away*92,screw+away*92+away.orthogonal()*46,Color("#2b3236"),22.0)
		dial(c,Vector2(300,170),58,tight[at],low,low+0.22)
	steps(c,size,["Ausbeulen","Festschrauben"],stage)
