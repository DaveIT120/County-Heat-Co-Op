extends "res://heist_central/minigames/minigame.gd"
## Sicherung überbrücken (Kamera/Laser): Oszilloskop. Die eigene Kurve (Bernstein) mit A/D in der
## Frequenz und mit W/S in der Phase auf das Signal (Grün) legen. Passt es, 1,2 s halten –
## dann sieht das Gerät nur noch eine Schleife von gestern.

var target_freq := 3.0
var target_phase := 0.0
var freq := 1.0
var phase := 0.0
var locked := 0.0
var held := {}


func _init() -> void:
	super()
	title = "Sicherung überbrücken"


func _begin() -> void:
	target_freq = randf_range(2.0,5.5)
	target_phase = randf_range(0.0,TAU)
	freq = 1.2 if target_freq>3.0 else 6.4
	phase = fposmod(target_phase+PI,TAU)
	locked = 0.0
	say("Vesper: Gleiche Frequenz, gleiche Phase, dann sieht die Kamera nur Gestern.")
	hint.text = "[A]/[D] Frequenz · [W]/[S] Phase · Kurven deckungsgleich halten"


func _input_game(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		held[event.keycode] = event.pressed


func _error() -> float:
	return absf(freq-target_freq)*0.6+absf(angle_difference(phase,target_phase))*0.5


func _tick(delta: float) -> void:
	var df := float(held.get(KEY_D,false))-float(held.get(KEY_A,false))
	var dp := float(held.get(KEY_W,false))-float(held.get(KEY_S,false))
	freq = clampf(freq+df*delta*1.4,0.5,7.0)
	phase = fposmod(phase+dp*delta*1.8,TAU)
	# Das Signal driftet leicht – man muss nachführen.
	target_phase = fposmod(target_phase+sin(time*0.7)*delta*0.25,TAU)
	var error := _error()
	if error<0.32:
		locked += delta
		if int(locked*5)!=int((locked-delta)*5):
			sound(&"heist_tune",-12.0,1.0+locked*0.5)
	else:
		locked = maxf(0.0,locked-delta*1.5)
	meter.value = clampf(locked/1.2,0,1)
	if locked>=1.2:
		win("Vesper: Schleife läuft. Winkt ruhig, es sieht euch keiner.")


func _paint(c: Control,size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#0b1410"))
	var screen := Rect2(30,20,size.x-60,size.y-60)
	c.draw_rect(screen,Color("#0f2219"))
	for i in 11:
		var x := screen.position.x+i*screen.size.x/10
		c.draw_line(Vector2(x,screen.position.y),Vector2(x,screen.end.y),Color("#1d3a2b"),1.0)
	for i in 7:
		var y := screen.position.y+i*screen.size.y/6
		c.draw_line(Vector2(screen.position.x,y),Vector2(screen.end.x,y),Color("#1d3a2b"),1.0)
	var mid := screen.get_center().y
	var signal_line := PackedVector2Array()
	var mine := PackedVector2Array()
	for k in 161:
		var t := k/160.0
		var x := screen.position.x+t*screen.size.x
		var noise_value := sin(t*90.0+time*20.0)*3.0
		signal_line.append(Vector2(x,mid+sin(t*TAU*target_freq+target_phase)*80.0+noise_value))
		mine.append(Vector2(x,mid+sin(t*TAU*freq+phase)*80.0))
	c.draw_polyline(signal_line,Color(0.4,1.0,0.55,0.25),7.0)
	c.draw_polyline(signal_line,Color("#6fff8f"),2.0)
	c.draw_polyline(mine,Color(1.0,0.7,0.2,0.25),7.0)
	c.draw_polyline(mine,Color("#ffb347"),2.0)
	# Abtaststrahl.
	var scan := screen.position.x+fposmod(time*0.6,1.0)*screen.size.x
	c.draw_line(Vector2(scan,screen.position.y),Vector2(scan,screen.end.y),Color(0.6,1,0.7,0.15),6.0)
	var match_value := clampf(1.0-_error()/1.6,0,1)
	label(c,Vector2(size.x*0.5,size.y-12),"Übereinstimmung %d %%" % int(match_value*100),GOOD if _error()<0.32 else Color("#b9c4bd"),16)
	c.draw_rect(Rect2(screen.position-Vector2(4,4),screen.size+Vector2(8,8)),Color("#3a4640"),false,4.0)
