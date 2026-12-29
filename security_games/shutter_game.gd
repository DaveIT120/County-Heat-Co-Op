extends "res://security_games/security_game.gd"
## Rollgitter: die Notkurbel abwechselnd mit A und D drehen. Hakt die Sperre, mit der Leertaste lösen.

var high := 0.0
var last := 0
var stuck := false
var until := 0.0
var angle := 0.0


func _init() -> void:
	super()
	title = "Notkurbel"


func _begin() -> void:
	high = 0.0
	last = 0
	stuck = false
	until = 0.24
	angle = 0.0
	say("Kurble das Gitter von Hand aus. Hakt die Sperre, erst lösen.")
	hint.text = "[A] und [D] im Wechsel · [Leertaste] löst die Sperre"


func _input_game(event: InputEvent) -> void:
	var way := sideways(event)
	if way==0 and clicked(event):
		# Mit der Maus: linke und rechte Hälfte.
		way = -1 if local_mouse(event).x<300.0 else 1
		if stuck:
			way = 0
			_free()
			return
	if way!=0:
		if stuck:
			high = maxf(0.0,high-0.06)
			miss("Es hakt! Erst die Sperre lösen.")
		elif way!=last:
			last = way
			high += 0.058
			angle += PI*0.5
			sound(&"heist_grate_bolt",-15.0,0.8+high*0.4)
			if high>=until:
				stuck = true
				until = high+randf_range(0.16,0.28)-level*0.03
				sound(&"heist_grate_off",-14.0,1.4)
	elif event is InputEventKey and pressed(event):
		if stuck:
			_free()
		else:
			miss("Die Sperre war gar nicht zu.")


func _free() -> void:
	stuck = false
	good(Vector2(430,170))


func _tick(delta: float) -> void:
	# Ohne Kurbeln rutscht es langsam zurück.
	if not stuck:
		high = maxf(0.0,high-delta*(0.03+level*0.03))
	meter.value = high
	if high>=1.0:
		solved("Der Motor ist ausgehängt.")


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	c.draw_rect(Rect2(60,40,220,250),Color("#0f1417"))
	var low := 280.0-220.0*high
	c.draw_rect(Rect2(50,30,240,30),Color("#59636a"))
	var y := low
	while y>60.0:
		c.draw_rect(Rect2(66,y-8,208,8),Color("#a5afb3"))
		y -= 20.0
	for i in 7:
		c.draw_line(Vector2(78+i*30.6,60),Vector2(78+i*30.6,low),Color("#7f8b90"),3.0)
	var at := Vector2(430,170)
	c.draw_circle(at,78,Color("#23292c"))
	for i in 14:
		var tooth := Vector2.from_angle(angle*0.5+i*TAU/14)
		c.draw_line(at+tooth*66,at+tooth*86,Color("#8b9196"),11.0)
	c.draw_circle(at,68,Color("#4a5459"))
	var hand := at+Vector2.from_angle(angle)*56
	c.draw_line(at,hand,Color("#d9dddd"),12.0)
	c.draw_circle(hand,13,Color("#c2432f"))
	var pawl := at+Vector2(0,-112)
	c.draw_line(pawl,pawl+Vector2(-6 if stuck else -34,34),RED if stuck else GOOD,12.0)
	c.draw_circle(pawl,9,METAL)
	label(c,Vector2(430,300),"SPERRE! [Leertaste]" if stuck else "[A]" if last>0 else "[D]",RED if stuck else Color.WHITE,20)
