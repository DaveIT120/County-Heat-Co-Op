extends "res://car_games/car_game.gd"
## Scheibe einkleben: alte Splitter wegklicken, Kleber einmal ringsum ziehen, Scheibe mittig einsetzen und andrücken.

const FRAME := Rect2(150,70,300,180)
var stage := 0
var shards: Array = []
var glue := 0.0
var bead: PackedVector2Array = []
var pulling := false
var cursor := Vector2.ZERO
var held := false
var pane := Vector2(520,250)
var presses := [false,false,false,false]


func _init() -> void:
	super()
	title = "Scheibe einsetzen"


func _begin() -> void:
	stage = 0
	shards.clear()
	for i in 7:
		var side := i%4
		var t := randf_range(0.12,0.88)
		shards.append(_edge((side+t)/4.0))
	glue = 0.0
	bead.clear()
	held = false
	pane = Vector2(525,255)
	presses = [false,false,false,false]
	say("Erst die Reste raus. Handschuhe an, das ist scharf.")
	hint.text = "Splitter anklicken"


## Punkt auf dem Rahmen, 0 bis 1 im Uhrzeigersinn ab oben links.
func _edge(t: float) -> Vector2:
	var side := int(fposmod(t,1.0)*4.0)
	var part := fposmod(t,1.0)*4.0-side
	var corners := [FRAME.position,Vector2(FRAME.end.x,FRAME.position.y),FRAME.end,Vector2(FRAME.position.x,FRAME.end.y)]
	return corners[side].lerp(corners[(side+1)%4],part)


func _input_game(event: InputEvent) -> void:
	var mouse := local_mouse(event)
	if event is InputEventMouse:
		cursor = mouse
	match stage:
		0:
			if event is InputEventMouseButton and event.pressed:
				for shard in shards:
					if shard.distance_to(mouse)<24.0:
						shards.erase(shard)
						good(shard)
						sound(&"coin_impact",-8.0,1.8)
						break
				meter.value = 0.25*(1.0-shards.size()/7.0)
				if shards.is_empty():
					stage = 1
					say("Jetzt Kleber: gleichmäßig einmal ringsum, nicht absetzen und nicht hetzen.")
					hint.text = "Maus halten und dem orangen Punkt auf dem Rahmen folgen"
		1:
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				pulling = event.pressed and mouse.distance_to(_edge(glue))<30.0
		2:
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					held = mouse.distance_to(pane)<120.0
				elif held:
					held = false
					if pane.distance_to(FRAME.get_center())<9.0:
						pane = FRAME.get_center()
						stage = 3
						good(pane)
						sound(&"heist_plug",-7.0)
						say("Sitzt. An allen vier Ecken fest andrücken.")
						hint.text = "Alle vier Ecken anklicken"
					else:
						bad("Schief! So pfeift es ab Tempo 80.")
			elif event is InputEventMouseMotion and held:
				pane = mouse
		3:
			if event is InputEventMouseButton and event.pressed:
				for i in 4:
					if not presses[i] and mouse.distance_to(_edge(i/4.0))<34.0:
						presses[i] = true
						good(_edge(i/4.0))
				meter.value = 0.8+0.05*presses.count(true)
				if presses.count(false)==0:
					win("Dicht. Sogar der Regen klopft jetzt an.")


func _tick(delta: float) -> void:
	if stage!=1 or not pulling:
		return
	var mouse := cursor
	var target := _edge(glue)
	if mouse.distance_to(target)>46.0:
		pulling = false
		bad("Abgerissen. Am orangen Punkt weiterziehen.")
		return
	if mouse.distance_to(target)<20.0:
		glue += delta*0.26
		if bead.is_empty() or bead[-1].distance_to(target)>5.0:
			bead.append(target)
		meter.value = 0.25+0.45*glue
	if glue>=1.0:
		stage = 2
		pulling = false
		good(target)
		say("Schöne Raupe. Scheibe nehmen und genau in den Rahmen setzen.")
		hint.text = "Scheibe ziehen und loslassen, wenn sie passt"


func _paint(c: Control, size: Vector2) -> void:
	sheet(c,size)
	steps(c,size,["Reste","Kleber","Scheibe","Andrücken"],stage)
	c.draw_rect(FRAME.grow(16),Color("#8d2f2a"))
	c.draw_rect(FRAME.grow(4),Color("#161a1c"))
	c.draw_rect(FRAME,Color("#39444a"))
	if bead.size()>1:
		c.draw_polyline(bead,Color("#0b0c0d"),9.0,true)
		c.draw_polyline(bead,Color("#3a3f42"),3.0,true)
	for shard in shards:
		c.draw_colored_polygon(PackedVector2Array([shard+Vector2(-14,6),shard+Vector2(-2,-15),shard+Vector2(13,8)]),Color(0.72,0.88,0.95,0.85))
	if stage==1:
		var at := _edge(glue)
		c.draw_circle(at,10,ORANGE)
		c.draw_arc(at,17+sin(time*6.0)*2.0,0,TAU,24,ORANGE,2.0,true)
	if stage>=2:
		var box := Rect2(pane-FRAME.size*0.5,FRAME.size)
		c.draw_rect(box,Color(0.55,0.78,0.88,0.42))
		c.draw_rect(box,Color("#cfeaf5"),false,2.0)
		c.draw_line(box.position+Vector2(40,20),box.position+Vector2(90,110),Color(1,1,1,0.35),5.0,true)
		label(c,box.position+Vector2(22,box.size.y-10),"L%d" % int(spec.get("rarity",1)),rarity,15)
	if stage==3:
		for i in 4:
			c.draw_arc(_edge(i/4.0),18,0,TAU,24,GOOD if presses[i] else ORANGE,3.0,true)
