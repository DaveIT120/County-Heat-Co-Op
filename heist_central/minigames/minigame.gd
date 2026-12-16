extends PanelContainer
## Grundgerüst der Uhrwerk-Minispiele: Fenster im Stil eines Messingrahmens, Funkzeile von Vesper
## (mit Stimme), Zeichenfläche für die animierte Szene, Hinweiszeile und Fortschritt.
## Jedes Spiel erbt davon und überschreibt _begin, _tick, _paint und _input_game.
## Ergebnis meldet es über finished(success) – der Host prüft und schließt die Aktion ab.

signal finished(success: bool)
signal noise()

const Voice := preload("res://voice_bank.gd")
const Sounds := preload("res://field_audio.gd")
const BRASS := Color("#c9a24b")
const INK := Color("#14110f")
const PAPER := Color("#e9dfc8")
const STEEL := Color("#8b9196")
const DANGER := Color("#d8432f")
const GOOD := Color("#6fd08c")

var title := ""
var canvas := Control.new()
var radio := Label.new()
var hint := Label.new()
var meter := ProgressBar.new()
var voice_host: Node
var time := 0.0
var done := false
var _flash := 0.0
var _flash_color := Color.WHITE
var _shake := 0.0
var particles: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(640,500)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b1714f2")
	style.border_color = BRASS
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	add_child(column)
	var heading := Label.new()
	heading.name = "Titel"
	heading.add_theme_font_size_override("font_size",24)
	heading.add_theme_color_override("font_color",BRASS)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	radio.add_theme_font_size_override("font_size",16)
	radio.add_theme_color_override("font_color",Color("#f0d9a8"))
	radio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio.custom_minimum_size = Vector2(0,40)
	column.add_child(radio)
	canvas.custom_minimum_size = Vector2(600,320)
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_paint_frame)
	column.add_child(canvas)
	meter.custom_minimum_size = Vector2(0,10)
	meter.show_percentage = false
	meter.max_value = 1.0
	column.add_child(meter)
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_color_override("font_color",Color("#cfc6b6"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)


func open(host: Node) -> void:
	voice_host = host
	(get_child(0).get_node("Titel") as Label).text = title
	time = 0.0
	done = false
	particles.clear()
	meter.value = 0.0
	_begin()
	show()


## Vesper (oder wer spricht) über Funk – Text oben, KI-Stimme dazu.
func say(line: String) -> void:
	radio.text = line
	if is_instance_valid(voice_host):
		Voice.say_line(voice_host,line)


func flash(color: Color,shake := 0.0) -> void:
	_flash = 1.0
	_flash_color = color
	_shake = maxf(_shake,shake)


func burst(at: Vector2,color: Color,count := 12,speed := 160.0,gravity := 320.0,life := 0.8) -> void:
	for i in count:
		var angle := randf()*TAU
		particles.append({"p":at,"v":Vector2(cos(angle),sin(angle))*speed*randf_range(0.4,1.0)+Vector2(0,-speed*0.3),
			"c":color,"t":life*randf_range(0.6,1.0),"g":gravity,"s":randf_range(1.5,3.5)})


func sound(id: StringName,volume := -8.0,pitch := 1.0) -> void:
	Sounds.play_effect(self,id,volume,pitch)


func win(line := "") -> void:
	if done:
		return
	done = true
	meter.value = 1.0
	if not line.is_empty():
		say(line)
	flash(GOOD)
	sound(&"heist_skill_done",-6.0)
	get_tree().create_timer(1.1).timeout.connect(func(): finished.emit(true))


func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	_flash = maxf(0.0,_flash-delta*2.5)
	_shake = maxf(0.0,_shake-delta*3.0)
	for particle in particles:
		particle.v += Vector2(0,particle.g)*delta
		particle.p += particle.v*delta
		particle.t -= delta
	particles = particles.filter(func(item): return item.t>0.0)
	if not done:
		_tick(delta)
	canvas.queue_redraw()


func _paint_frame() -> void:
	var size := canvas.size
	var offset := Vector2(randf_range(-1,1),randf_range(-1,1))*_shake*8.0
	canvas.draw_set_transform(offset)
	canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("#0f0d0c"))
	_paint(canvas,size)
	for particle in particles:
		var color: Color = particle.c
		color.a = clampf(particle.t*2.0,0,1)
		canvas.draw_circle(particle.p,particle.s,color)
	canvas.draw_set_transform(Vector2.ZERO)
	if _flash>0.0:
		var color := _flash_color
		color.a = _flash*0.35
		canvas.draw_rect(Rect2(Vector2.ZERO,size),color)


## Mausposition relativ zur Zeichenfläche.
func local_mouse(event: InputEvent) -> Vector2:
	if event is InputEventMouse:
		return event.position-canvas.get_global_rect().position
	return canvas.get_local_mouse_position()


func handle(event: InputEvent) -> void:
	if done:
		return
	_input_game(event)


# --- Von den einzelnen Spielen überschrieben ---------------------------------------------------
func _begin() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _paint(_c: Control,_size: Vector2) -> void:
	pass


func _input_game(_event: InputEvent) -> void:
	pass


## Gemeinsame Zeichenhilfen
static func draw_bolt(c: Control,at: Vector2,radius: float,angle: float,color: Color) -> void:
	var points := PackedVector2Array()
	for i in 6:
		var a := angle+i*TAU/6
		points.append(at+Vector2(cos(a),sin(a))*radius)
	c.draw_colored_polygon(points,color)
	points.append(points[0])
	c.draw_polyline(points,color.darkened(0.45),2.0,true)
	c.draw_line(at+Vector2(cos(angle),sin(angle))*radius*0.55,at-Vector2(cos(angle),sin(angle))*radius*0.55,color.darkened(0.6),3.0)


static func label(c: Control,at: Vector2,text: String,color := Color.WHITE,size := 16,center := true) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	c.draw_string(font,at-Vector2(width*0.5 if center else 0.0,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
