extends "res://heist_central/minigames/minigame.gd"
## Zaun durchschneiden: Maschendraht, ein Scheinwerferkegel wandert darüber. Die markierten
## Drähte mit gedrückter Maustaste durchkneifen – aber nur im Schatten. Erwischt der Kegel die
## Zange zweimal, gibt es Alarmstufe 1. Geschnittene Drähte schnellen auseinander,
## am Ende klappt das Zaunstück auf.

const CUT_TIME := 0.45
var wires: Array = []
var cutting := -1
var hold := 0.0
var spotted := 0
var beam := Vector2.ZERO
var beam_radius := 92.0
var flap := 0.0
var inner := false


func _init() -> void:
	super()
	title = "Zaun durchschneiden"


func setup_inner(value: bool) -> void:
	inner = value
	title = "Innenzaun durchschneiden" if value else "Außenzaun durchschneiden"


func _begin() -> void:
	wires.clear()
	# Ein Loch im Maschendraht: acht Drähte rund um eine Öffnung.
	var center := Vector2(300,170)
	for i in 8:
		var a := i*TAU/8+PI/8
		var mid := center+Vector2(cos(a)*95,sin(a)*70)
		var along := Vector2(-sin(a),cos(a))*28
		wires.append({"a":mid-along,"b":mid+along,"cut":false,"spring":0.0})
	spotted = 0
	flap = 0.0
	say("Vesper: Nur im Schatten schneiden. Der Scheinwerfer hat keine Geduld." if not inner else "Vesper: Zweiter Zaun. Gleiche Regeln, weniger Ausreden.")
	hint.text = "Markierte Drähte mit gedrückter linker Maustaste schneiden · nicht im Licht"


func _beam_at(t: float) -> Vector2:
	return Vector2(300+sin(t*0.9)*250,170+sin(t*1.7+0.6)*95)


func _tick(delta: float) -> void:
	beam = _beam_at(time*(1.25 if inner else 1.0))
	for wire in wires:
		if wire.cut:
			wire.spring = minf(1.0,wire.spring+delta*4.0)
	if cutting>=0:
		var wire: Dictionary = wires[cutting]
		var spot: Vector2 = (wire.a+wire.b)*0.5
		if spot.distance_to(beam)<beam_radius:
			cutting = -1
			hold = 0.0
			spotted += 1
			flash(Color("#fff3b0"),0.8)
			sound(&"heist_camera_spot",-4.0)
			if spotted>=2:
				noise.emit()
				say("Vesper: Licht! Runter! … Zu spät, sie haben was gesehen.")
				spotted = 0
			else:
				say("Vesper: Licht! Runter!")
			return
		hold += delta
		if hold>=CUT_TIME:
			wire.cut = true
			cutting = -1
			hold = 0.0
			sound(&"heist_wire_cut",-5.0,randf_range(0.9,1.1))
			burst(spot,Color("#c9ced1"),8,140.0,200.0,0.5)
			var left := wires.filter(func(item): return not item.cut).size()
			meter.value = 1.0-float(left)/wires.size()
			if left==0:
				win("Vesper: Sauber. Wie beim Friseur.")


func _input_game(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			var at := local_mouse(event)
			for i in wires.size():
				var wire: Dictionary = wires[i]
				if not wire.cut and Geometry2D.get_closest_point_to_segment(at,wire.a,wire.b).distance_to(at)<16.0:
					cutting = i
					hold = 0.0
					return
		else:
			cutting = -1
			hold = 0.0


func _paint(c: Control,size: Vector2) -> void:
	if done:
		flap = minf(1.0,flap+0.015)
	# Nachthimmel, Gras, Gebäudesilhouette.
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1420"))
	c.draw_rect(Rect2(0,size.y*0.72,size.x,size.y),Color("#16251a"))
	c.draw_rect(Rect2(380,40,200,200),Color("#1a2130"))
	for i in 4:
		c.draw_rect(Rect2(400+i*44,70,22,30),Color("#3a3520") if (i+int(time))%3!=0 else Color("#6b5d2a"))
	# Scheinwerferkegel (weicher Kreis).
	for r in [beam_radius*1.4,beam_radius*1.15,beam_radius]:
		c.draw_circle(beam,r,Color(1,0.96,0.75,0.06))
	c.draw_circle(beam,beam_radius*0.7,Color(1,0.97,0.8,0.08))
	# Maschendraht.
	var mesh := Color("#7d858a")
	var hole := Vector2(300,170)
	for i in range(-12,13):
		var x := 300+i*26.0
		var a := Vector2(x-170,-10)
		var b := Vector2(x+170,350)
		c.draw_line(a,b,mesh,1.5)
		c.draw_line(Vector2(x+170,-10),Vector2(x-170,350),mesh,1.5)
	# Ausgeschnittenes Stück klappt auf.
	if flap>0.0:
		c.draw_colored_polygon(_ellipse(hole,Vector2(95,70)*(1.0-flap*0.15),24),Color("#0d1420"))
		c.draw_polyline(_ellipse(hole+Vector2(flap*120,flap*60),Vector2(95,70)*(1.0-flap*0.6),24),mesh,2.0)
	for i in wires.size():
		var wire: Dictionary = wires[i]
		if wire.cut:
			var mid: Vector2 = (wire.a+wire.b)*0.5
			var spring: float = wire.spring
			c.draw_line(wire.a,mid.lerp(wire.a,0.25+spring*0.2)+Vector2(0,spring*6),Color("#c9ced1"),3.0)
			c.draw_line(wire.b,mid.lerp(wire.b,0.25+spring*0.2)-Vector2(0,spring*6),Color("#c9ced1"),3.0)
		else:
			var glow := 0.5+0.5*sin(time*5.0+i)
			c.draw_line(wire.a,wire.b,Color(DANGER,0.55+0.4*glow),5.0)
			c.draw_line(wire.a,wire.b,Color("#dfe3e5"),2.0)
	# Bolzenschneider an der Maus.
	var at := c.get_local_mouse_position()
	var close := 0.0 if cutting<0 else clampf(hold/CUT_TIME,0,1)
	for side in [-1,1]:
		var jaw := at+Vector2(side*(14-close*10),-10)
		c.draw_line(at+Vector2(side*22,60),at+Vector2(side*6,6),Color("#b23a2b"),9.0)
		c.draw_line(at+Vector2(side*6,6),jaw,Color("#bfc3c5"),6.0)
	if cutting>=0:
		c.draw_arc(at,30,-PI*0.5,-PI*0.5+TAU*close,32,GOOD,4.0)
	label(c,Vector2(size.x-90,24),"Entdeckt: %d/2" % spotted,DANGER if spotted>0 else Color("#8f8a80"),15)


func _ellipse(center: Vector2,radius: Vector2,steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in steps+1:
		var a := i*TAU/steps
		points.append(center+Vector2(cos(a)*radius.x,sin(a)*radius.y))
	return points
