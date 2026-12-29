extends "res://security_games/security_game.gd"
## Rundumkamera: die Kuppel rundherum abkleben. Der Streifen läuft im Kreis; jedes Feld nur einmal treffen.

const FIELDS := 6
var covered: Array[bool] = []
var angle := 0.0
var way := 1.0


func _init() -> void:
	super()
	title = "Kuppel abkleben"


func _begin() -> void:
	covered.clear()
	for i in FIELDS:
		covered.append(false)
	angle = randf()*TAU
	way = 1.0
	say("Kleb jedes Feld einmal ab. Doppelt kleben wirft Schatten.")
	hint.text = "[Leertaste] oder Klick, wenn der Streifen über einem offenen Feld steht"


func field() -> int:
	return int(fposmod(angle,TAU)/TAU*FIELDS)


func _tick(delta: float) -> void:
	angle += way*delta*(2.3+level*0.9+covered.count(true)*0.22)
	meter.value = float(covered.count(true))/FIELDS


func _input_game(event: InputEvent) -> void:
	if not pressed(event):
		return
	var spot := field()
	if covered[spot]:
		miss("Dort klebt schon etwas.")
		return
	covered[spot] = true
	way = -way
	good(Vector2(300,160)+Vector2.from_angle((spot+0.5)/FIELDS*TAU)*92.0)
	if false not in covered:
		solved("Rundherum schwarz.")


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	var at := Vector2(300,160)
	c.draw_circle(at,142,Color("#d9dddd"))
	c.draw_circle(at,128,Color("#15191c"))
	for i in FIELDS:
		var from := i*TAU/FIELDS+0.03
		var points := PackedVector2Array()
		for k in 9:
			points.append(at+Vector2.from_angle(from+(TAU/FIELDS-0.06)*k/8.0)*122.0)
		for k in 9:
			points.append(at+Vector2.from_angle(from+(TAU/FIELDS-0.06)*(8-k)/8.0)*52.0)
		c.draw_colored_polygon(points,Color("#6b5f45") if covered[i] else Color("#5a2422") if i!=field() else Color("#94423c"))
	c.draw_circle(at,44,Color("#0a0c0d"))
	c.draw_circle(at,20.0,RED if false in covered else Color("#2a1212"))
	c.draw_circle(at+Vector2(-7,-7),5,Color(1,1,1,0.5))
	var tip := Vector2.from_angle(angle)
	c.draw_line(at+tip*46.0,at+tip*138.0,Color("#e8d9a8"),12.0)
	c.draw_line(at+tip*46.0,at+tip*138.0,Color("#fff6d8"),3.0)
