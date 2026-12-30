extends "res://car_games/car_game.gd"
## Karaoke: Silben laufen auf vier Bahnen nach links. Im Kreis die passende Taste drücken (A S W D oder Pfeile),
## lange Töne halten. Ergebnis 0 bis 100 Punkte.

signal scored(points: int)

const KEYS := [[KEY_S,KEY_DOWN,"S ↓"],[KEY_A,KEY_LEFT,"A ←"],[KEY_D,KEY_RIGHT,"D →"],[KEY_W,KEY_UP,"W ↑"]]
const TINTS := [Color("#5dffb0"),Color("#4fd8ff"),Color("#ffd23e"),Color("#ff4fd0")]
const GOOD_GAP := 0.075
const OK_GAP := 0.16
const SPEED := 230.0
const CHEERS := ["Sauber!","Goldkehle!","Der Saal bebt!","Mehr davon!"]

var song := {}
var _notes: Array = []
var _player := AudioStreamPlayer.new()
var _sum := 0.0
var _combo := 0
var _best := 0
var _word := ""
var _word_time := 0.0
var _down := [false,false,false,false]
var _clock := 0.0


func _init() -> void:
	super()
	title = "Karaoke"
	_player.bus = &"Effects"
	add_child(_player)


func _begin() -> void:
	title = song.title
	(get_child(0).get_node("Titel") as Label).text = "♪  %s" % song.title
	_notes = song.notes.map(func(note): return {"at":float(note[0]),"lane":int(note[1]),"hold":float(note[2]),"state":0,"held":0.0})
	_player.stream = load("res://assets/audio/music/%s.ogg" % song.file)
	_player.volume_db = -4.0
	_player.play()
	_clock = 0.0
	say("Drück im Kreis die Taste der Bahn. Lange Balken halten.")
	hint.text = "[A] [S] [W] [D] oder Pfeiltasten   ·   [ESC] aufhören"


func _judge(note: Dictionary, share: float, word: String) -> void:
	note.state = 1 if share>0.0 else -1
	_sum += share
	_combo = _combo+1 if share>0.0 else 0
	_best = maxi(_best,_combo)
	_word = word
	_word_time = 0.55
	if share>0.0:
		burst(Vector2(120,_y(note.lane)),TINTS[note.lane],8 if share<1.0 else 16,170.0)
		if _combo>0 and _combo%12==0:
			say(CHEERS.pick_random())
	else:
		flash(DANGER,0.12)


func _y(lane: int) -> float:
	return 268.0-lane*62.0


func _tick(delta: float) -> void:
	_word_time -= delta
	# Die Musik gibt den Takt vor; dazwischen läuft die eigene Uhr weiter.
	_clock += delta
	if _player.playing:
		var heard := _player.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
		if absf(heard-_clock)>0.04 and heard>0.0:
			_clock = lerpf(_clock,heard,0.25)
	for note in _notes:
		if note.state==0 and _clock-note.at>OK_GAP:
			_judge(note,0.0,"Daneben")
		elif note.state==1 and note.hold>0.0 and _clock<note.at+note.hold and _down[note.lane]:
			note.held += delta
	meter.value = clampf(_clock/float(song.secs),0.0,1.0)
	if _clock>=float(song.secs)-0.3 and not done:
		done = true
		scored.emit(points())
		finished.emit(points()>=50)


func points() -> int:
	var sum := _sum
	var most := 0.0
	for note in _notes:
		most += 1.6 if note.hold>0.0 else 1.0
		if note.hold>0.0:
			sum += 0.6*clampf(note.held/(note.hold*0.85),0.0,1.0)
	return roundi(100.0*sum/maxf(1.0,most))


func _input_game(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	for lane in 4:
		if event.keycode in KEYS[lane] or event.physical_keycode in KEYS[lane]:
			_down[lane] = event.pressed
			if event.pressed:
				_hit(lane)


func _hit(lane: int) -> void:
	for note in _notes:
		if note.state==0 and note.lane==lane:
			var gap := absf(_clock-note.at)
			if gap<OK_GAP:
				_judge(note,1.0 if gap<GOOD_GAP else 0.6,"Perfekt!" if gap<GOOD_GAP else "Gut")
			return


func _paint(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("#1a0f24"))
	for i in 9:
		var glow := 0.05+0.05*sin(time*2.0+i*1.7)
		c.draw_circle(Vector2(size.x*(i+0.5)/9.0,24+10*sin(i*2.1)),46,Color(TINTS[i%4],glow))
	for lane in 4:
		var y := _y(lane)
		c.draw_rect(Rect2(0,y-22,size.x,44),Color(TINTS[lane],0.16 if _down[lane] else 0.06))
		c.draw_circle(Vector2(120,y),21,Color(TINTS[lane],0.35 if _down[lane] else 0.14))
		c.draw_arc(Vector2(120,y),21,0,TAU,28,TINTS[lane],3.0,true)
		label(c,Vector2(46,y+6),KEYS[lane][2],TINTS[lane],18)
	for note in _notes:
		var x: float = 120.0+(note.at-_clock)*SPEED
		if x>size.x+30.0 or x+note.hold*SPEED<20.0 or note.state!=0 and note.hold<=0.0:
			continue
		var tint: Color = TINTS[note.lane] if note.state>=0 else Color("#6a5a70")
		if note.hold>0.0:
			var from := maxf(x,120.0) if note.state==1 else x
			c.draw_rect(Rect2(from,_y(note.lane)-8,maxf(0.0,x+note.hold*SPEED-from),16),Color(tint,0.65))
		if note.state==0:
			c.draw_circle(Vector2(x,_y(note.lane)),15,tint)
			c.draw_circle(Vector2(x-4,_y(note.lane)-5),4,Color(1,1,1,0.7))
	label(c,Vector2(size.x-84,28),"%d Punkte" % points(),Color("#fff1d6"),20)
	if _combo>3:
		label(c,Vector2(size.x*0.5,34),"%d in Folge" % _combo,Color("#ffd23e"),22)
	if _word_time>0.0:
		label(c,Vector2(200,_y(3)-34),_word,Color("#ffffff") if _word!="Daneben" else DANGER,20)
