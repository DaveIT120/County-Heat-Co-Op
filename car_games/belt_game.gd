extends "res://car_games/car_game.gd"
## Keilriemen: mit der Maus über die Rollen legen (in der gezeigten Reihenfolge), danach Spannung halten.

const WHEELS := [[Vector2(150,235),44.0,"Kurbel"],[Vector2(120,95),30.0,"Lichtm."],[Vector2(292,75),24.0,"Umlenk"],[Vector2(470,110),40.0,"Wasser"],[Vector2(415,250),28.0,"Spanner"]]
var stage := 0
var laid := 1
var dragging := false
var mouse := Vector2(150,235)
var tension := 0.2
var held := 0.0
var steady := 0.0
var holding := false
var run := 0.0


func _init() -> void:
	super()
	title = "Keilriemen auflegen"


func _begin() -> void:
	stage = 0
	laid = 1
	dragging = false
	mouse = WHEELS[0][0]
	tension = 0.2
	steady = 0.0
	run = 0.0
	say("Fünf Rollen, ein Riemen. Immer der Reihe nach.")
	hint.text = "Maustaste halten und den Riemen über die Rollen ziehen · oder [Leertaste], wenn die Marke auf der nächsten Rolle oben steht"


func _spot(index: int) -> float:
	return fposmod(time*0.55+index*0.21,1.0)


func _lay() -> void:
	good(WHEELS[laid%5][0])
	sound(&"heist_ratchet",-8.0,1.0+laid*0.06)
	laid += 1
	meter.value = laid*0.1
	if laid>=6:
		stage = 1
		dragging = false
		holding = false
		say("Liegt. Jetzt spannen: Zeiger drei Sekunden im grünen Bereich halten.")
		hint.text = "[Leertaste] oder Maus halten: spannen · loslassen: nachlassen"


func _input_game(event: InputEvent) -> void:
	if stage==1:
		if pressed(event):
			holding = true
		elif released(event):
			holding = false
		return
	if event is InputEventMouseMotion:
		mouse = local_mouse(event)
		if dragging:
			var goal: Array = WHEELS[laid%5]
			if mouse.distance_to(goal[0])<goal[1]+12.0:
				_lay()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		mouse = local_mouse(event)
		if event.pressed:
			var from: Array = WHEELS[laid-1]
			dragging = mouse.distance_to(from[0])<from[1]+34.0
			if not dragging:
				say("Nimm den Riemen an der letzten Rolle auf (orange).")
		elif dragging:
			dragging = false
			say("Losgelassen. An der orangen Rolle wieder aufnehmen.")
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		if _spot(laid)<0.20 or _spot(laid)>0.93:
			_lay()
		else:
			bad("Daneben. Warte, bis die Marke oben steht.")


func _tick(delta: float) -> void:
	if stage==1:
		tension = clampf(tension+delta*(0.62 if holding else -0.44),0.0,1.0)
		run += delta*(4.0+tension*16.0)
		if tension>0.52 and tension<0.74:
			steady += delta
			meter.value = 0.6+minf(steady/3.0,1.0)*0.4
			if steady>=3.0:
				win("Läuft rund und quietscht nicht. Selten in dieser Stadt.")
		elif tension>0.90:
			steady = maxf(0.0,steady-delta*2.0)
			_shake = maxf(_shake,0.25)
		else:
			steady = maxf(0.0,steady-delta*0.4)
		_quiet -= delta
		if _quiet<=0.0:
			_quiet = 0.22
			sound(&"heist_ratchet",-20.0,0.6+tension)


func _belt(count: int) -> PackedVector2Array:
	# Tangenten außen herum: für jede Rolle den Bogen auf der Außenseite.
	var line := PackedVector2Array()
	var middle := Vector2(290,160)
	for i in count:
		var wheel: Array = WHEELS[i%5]
		var out: float = (wheel[0]-middle).angle()
		var before: float = (wheel[0]-WHEELS[posmod(i-1,5)][0]).angle()-PI*0.5
		var after: float = (WHEELS[(i+1)%5][0]-wheel[0]).angle()-PI*0.5
		before = out+clampf(angle_difference(out,before),-1.5,1.5)
		after = out+clampf(angle_difference(out,after),-1.5,1.5)
		for k in 7:
			line.append(wheel[0]+Vector2.from_angle(lerp_angle(before,after,k/6.0))*(wheel[1]+3.0))
	return line


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	c.draw_colored_polygon(PackedVector2Array([Vector2(60,50),Vector2(540,40),Vector2(552,300),Vector2(48,308)]),Color("#39444a"))
	for i in 5:
		var wheel: Array = WHEELS[i]
		var at: Vector2 = wheel[0]
		var r: float = wheel[1]
		c.draw_circle(at+Vector2(3,4),r+4,Color(0,0,0,0.35))
		c.draw_circle(at,r+4,Color("#59656b"))
		c.draw_circle(at,r-3,Color("#9aa6ac"))
		for k in 5:
			var a := k*TAU/5+run*30.0/r
			c.draw_circle(at+Vector2.from_angle(a)*r*0.55,r*0.15,Color("#3b464c"))
		draw_bolt(c,at,r*0.24,run*30.0/r,Color("#d5dcdf"))
		label(c,at+Vector2(0,r+22),"%d · %s" % [i+1,wheel[2]],Color("#93a1a8"),12)
	var belt := _belt(5 if stage==1 or done else laid)
	if stage==1 or done:
		belt.append(belt[0])
		var wave := maxf(0.0,0.5-tension)*9.0
		for i in belt.size():
			belt[i] += Vector2(0,sin(time*22.0+i*1.1)*wave)
	elif dragging:
		belt.append(mouse)
	if belt.size()>1:
		c.draw_polyline(belt,Color("#0d0f10"),11.0,true)
		c.draw_polyline(belt,Color("#3a4145"),4.0,true)
	if stage==0 and not done:
		var from: Array = WHEELS[laid-1]
		var goal: Array = WHEELS[laid%5]
		c.draw_arc(from[0],from[1]+12,0,TAU,40,ORANGE,3.0,true)
		c.draw_arc(goal[0],goal[1]+12,0,TAU,40,Color(GOOD,0.5+0.5*sin(time*6.0)),3.0,true)
		var mark := Vector2.from_angle(-PI*0.5+_spot(laid)*TAU)
		c.draw_circle(goal[0]+mark*(goal[1]+12),6.0,GOOD if _spot(laid)<0.20 or _spot(laid)>0.93 else PAPER)
	elif stage==1:
		dial(c,Vector2(296,190),50,tension,0.52,0.74)
	steps(c,size,["Auflegen","Spannen"],stage)
