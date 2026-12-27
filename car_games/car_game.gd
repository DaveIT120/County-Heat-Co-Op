extends "res://heist_central/minigames/minigame.gd"
## Grundgerüst der Einbau-Minispiele am Auto. Gleiche Technik wie bei den Uhrwerk-Minispielen (gezeichnete Szene,
## Funken, Fortschritt), aber im Werkstatt-Look und ohne Funkstimme. Bedienung immer mit Leertaste/A/D oder Maus.

const ORANGE := Color("#ff9a3c")
const METAL := Color("#aeb7bc")
const DARK := Color("#1a2024")

var item: StringName
var spec := {}
var rarity := Color.WHITE
## Schwächere Geräusche nicht jedes Bild wiederholen.
var _quiet := 0.0


func _init() -> void:
	super()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141b1ff5")
	style.border_color = ORANGE
	style.set_border_width_all(2)
	style.border_width_top = 7
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)
	radio.add_theme_color_override("font_color",Color("#d6e0e4"))
	radio.custom_minimum_size.y = 24
	var fill := StyleBoxFlat.new()
	fill.bg_color = ORANGE
	fill.set_corner_radius_all(4)
	meter.add_theme_stylebox_override("fill",fill)


func say(line: String) -> void:
	radio.text = line


func good(at: Vector2) -> void:
	burst(at,GOOD,12,150.0)
	flash(GOOD,0.12)
	sound(&"heist_skill_hit",-8.0)


func bad(line: String) -> void:
	flash(DANGER,0.45)
	sound(&"heist_skill_miss",-9.0)
	say(line)


func pressed(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE \
		or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT


func released(event: InputEvent) -> bool:
	return event is InputEventKey and not event.pressed and event.keycode==KEY_SPACE \
		or event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT


## A = -1, D = 1, sonst 0. Pfeiltasten gehen auch.
static func sideways(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_A,KEY_LEFT]:
			return -1
		if event.keycode in [KEY_D,KEY_RIGHT]:
			return 1
	return 0


## Drehmoment-Anzeige: Bogen mit grünem Bereich und Nadel, value 0 bis 1.
func dial(c: Control, at: Vector2, radius: float, value: float, low: float, high: float) -> void:
	var from := PI*0.80
	var span := PI*1.40
	c.draw_circle(at,radius+9,Color("#0c1013"))
	c.draw_arc(at,radius,from,from+span,48,Color("#3a464c"),9.0,true)
	c.draw_arc(at,radius,from+span*low,from+span*high,20,GOOD,9.0,true)
	c.draw_arc(at,radius,from+span*high,from+span,20,DANGER,9.0,true)
	for i in 11:
		var a := from+span*i/10.0
		c.draw_line(at+Vector2.from_angle(a)*(radius-14),at+Vector2.from_angle(a)*(radius-8),METAL,1.5)
	var needle := Vector2.from_angle(from+span*clampf(value,0.0,1.0))
	c.draw_line(at-needle*8,at+needle*(radius-6),ORANGE,3.0,true)
	c.draw_circle(at,6,METAL)


## Blech mit Nieten als Hintergrund.
func sheet(c: Control, size: Vector2, tint := Color("#2b3439")) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),tint)
	for i in 14:
		c.draw_line(Vector2(0,i*25+6),Vector2(size.x,i*25+2),Color(1,1,1,0.018),1.0)
	for x in [14.0,size.x-14.0]:
		for y in [14.0,size.y*0.5,size.y-14.0]:
			c.draw_circle(Vector2(x,y),4,Color("#465259"))
			c.draw_circle(Vector2(x-1,y-1),1.6,Color("#93a1a8"))


func steps(c: Control, size: Vector2, names: Array, at: int) -> void:
	var wide := size.x/names.size()
	c.draw_rect(Rect2(0,0,size.x,30),Color(0.05,0.07,0.08,0.82))
	for i in names.size():
		var tint := GOOD if i<at else ORANGE if i==at else Color("#5a676e")
		c.draw_rect(Rect2(i*wide+8,6,wide-16,3),tint)
		label(c,Vector2((i+0.5)*wide,24),names[i],tint,13)
