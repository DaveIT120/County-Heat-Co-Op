extends Node3D
## Gesicht von Direktor Kranich: blockig, aber voll animiert.
## Gleiche Schnittstelle wie crew_face.gd (set_mood, tick, talk, blink_now, blinking, mood), damit
## crew_model, Zwischensequenzen und pose_track ihn wie jede andere Figur ansteuern.
##
## - Augen: Lider oben/unten mit stufenloser Öffnung, Blinzeln, Blicksprünge (Sakkaden), Blick zum Ziel.
##   Hinter dem Monokel (linkes Auge) ist die Iris vergrößert.
## - Brauen: je zwei Segmente plus Büschel, gefedert; heben sich bei betonten Silben.
## - Mund: Ober-/Unterlippe, Mundhöhle, obere und untere Zahnreihe, Zunge, Mundwinkel, Kinnplatte,
##   die beim Öffnen mit dem Unterkiefer nach unten geht. Sprechen über Viseme (A, E, I, O, U, F, L, M),
##   ausgelöst von Silbenanfängen in der Lautstärke (talk = Voice.level()).
## - Schnurrbart: zwei gezwirbelte Hälften, die mit der Oberlippe mitgehen und bei Häme zucken.
## - Wangen, Nasolabialfalten, Stirn- und Zornesfalten reagieren auf Stimmung und Mundöffnung.

const Props := preload("res://prop_mesh.gd")
const Z := -0.1102

var mood: StringName = &"neutral"
var detail := {}
## Sprechen: 0..1, jedes Bild von außen setzen (Lautstärke der Stimme). Klingt ab, wenn niemand nachlegt.
var talk := 0.0
## Weltpunkt, den die Augen suchen (INF = geradeaus mit Sakkaden).
var look_at_point := Vector3.INF

var _random := RandomNumberGenerator.new()
var _time := 0.0
# Augen
var _eyes: Array[Dictionary] = []
var _open_top := 0.2
var _open_bottom := 0.0
var _blink := 0.0
var _blink_wait := 1.6
var _blink_left := 0.0
var _saccade := Vector2.ZERO
var _saccade_wait := 0.8
var _gaze := Vector2.ZERO
# Brauen und Falten
var _brows: Array[Dictionary] = []
var _brow_inner := 0.0
var _brow_outer := 0.0
var _brow_emphasis := 0.0
var _forehead: Array[MeshInstance3D] = []
var _frown: Array[MeshInstance3D] = []
var _folds: Array[MeshInstance3D] = []
var _cheeks: Array[MeshInstance3D] = []
# Mund
var _mouth: Node3D
var _upper_lip: MeshInstance3D
var _lower_lip: MeshInstance3D
var _cavity: MeshInstance3D
var _upper_teeth: MeshInstance3D
var _lower_teeth: MeshInstance3D
var _tongue: MeshInstance3D
var _chin: MeshInstance3D
var _corners: Array[MeshInstance3D] = []
var _moustache: Array[Node3D] = []
var _gap := 0.0
var _width := 1.0
var _tuck := 0.0
var _tongue_up := 0.0
var _corner := 0.0
var _viseme := &"M"
var _viseme_hold := 0.0
var _level := 0.0
var _last_level := 0.0
var _peak := 0.0
var _smirk := 0.0
var _smirk_wait := 3.0
var _twitch := 0.0
var _twitch_wait := 2.0
# Stimmungsziele
var _target := {}

const VISEMES := {
	&"A":[1.00,1.00,0.0,0.0], &"E":[1.16,0.55,0.0,0.0], &"I":[1.24,0.30,0.0,0.0], &"O":[0.72,0.88,0.0,0.0],
	&"U":[0.58,0.45,0.0,0.0], &"F":[1.02,0.20,1.0,0.0], &"L":[0.96,0.62,0.0,1.0], &"M":[1.04,0.0,0.0,0.0],
}
const SYLLABLES := [&"A",&"A",&"E",&"E",&"I",&"O",&"O",&"U",&"F",&"L"]
const MOODS := {
	# Lid oben, Lid unten, Braue innen, Braue außen, Mundwinkel, Grundöffnung, Wange
	&"neutral":[0.22,0.04,-0.004,0.003,0.0,0.0,0.0],
	&"smile":[0.30,0.34,0.003,0.006,1.0,0.16,1.0],
	&"angry":[0.36,0.26,-0.013,0.008,-0.8,0.12,0.5],
	&"fear":[0.0,0.0,0.012,0.004,-0.3,0.45,0.0],
	&"pain":[0.55,0.38,0.010,-0.006,-1.0,0.35,0.6],
	&"sleep":[1.0,0.0,0.0,-0.002,0.0,0.0,0.0],
	&"dead":[1.0,0.0,0.002,-0.004,-0.2,0.25,0.0],
}


## head: Kopf-Pivot von crew_model. skin: Hautfarbe des Blender-Kopfs, damit Lider und Kinn passen.
func setup(head: Node3D, skin: Color) -> void:
	name = "KranichFace"
	set_meta("keep_live",true)
	head.add_child(self)
	_random.seed = 30517
	var skin_mat := Props.material(skin.to_html())
	var skin_shadow := Props.material(skin.darkened(0.09).to_html())
	var crease := Props.material(skin.darkened(0.34).to_html())
	var white := Props.material("#efe7d6")
	var iris := Props.material("#56737f",0.1,0.3)
	var pupil := Props.material("#0d0b0c")
	var shine := Props.material("#ffffff")
	var hair := Props.material("#c2bdb4",0.0,0.85)
	var hair_dark := Props.material("#8f8a82",0.0,0.85)
	var lips := Props.material("#8d4a43")
	var dark := Props.material("#1a0707",0.0,1.0)
	var teeth := Props.material("#ece4cf")
	var tongue := Props.material("#9a4546")
	var cheek := Props.material(skin.lerp(Color("#c8615a"),0.12).to_html())
	# Augen
	for side in [-1.0,1.0]:
		var x: float = side*0.05
		Props.box(self,Vector3(0.060,0.036,0.002),Vector3(x,0.178,Z+0.0004),skin_shadow)
		Props.box(self,Vector3(0.047,0.025,0.003),Vector3(x,0.177,Z-0.0012),white)
		var magnify: float = 1.28 if side<0 else 1.0
		var eye_iris := Props.box(self,Vector3(0.019,0.022,0.003)*Vector3(magnify,magnify,1),Vector3(x,0.177,Z-0.0030),iris)
		var eye_pupil := Props.box(self,Vector3(0.009,0.010,0.002)*Vector3(magnify,magnify,1),Vector3(x,0.177,Z-0.0046),pupil)
		var eye_shine := Props.box(self,Vector3(0.004,0.004,0.002),Vector3(x+0.004,0.181,Z-0.0058),shine)
		var top := Props.box(self,Vector3(0.050,0.026,0.004),Vector3(x,0.189,Z-0.0070),skin_mat)
		var bottom := Props.box(self,Vector3(0.050,0.026,0.004),Vector3(x,0.165,Z-0.0066),skin_mat)
		var lash := Props.box(self,Vector3(0.052,0.004,0.005),Vector3(x,0.189,Z-0.0074),crease)
		Props.box(self,Vector3(0.040,0.003,0.002),Vector3(x,0.161,Z-0.0006),crease)
		_eyes.append({"x":x,"iris":eye_iris,"pupil":eye_pupil,"shine":eye_shine,"top":top,"bottom":bottom,"lash":lash,"magnify":magnify})
		# Brauen: inneres und äußeres Segment, Büschel darüber
		var brow := Node3D.new()
		brow.position = Vector3(x,0.204,Z-0.006)
		add_child(brow)
		var inner := Props.box(brow,Vector3(0.030,0.013,0.012),Vector3(-side*0.012,0,0),hair)
		var outer := Props.box(brow,Vector3(0.030,0.012,0.011),Vector3(side*0.016,0,0),hair)
		var tuft := Props.box(brow,Vector3(0.012,0.010,0.010),Vector3(side*0.027,0.006,0.001),hair_dark)
		_brows.append({"node":brow,"inner":inner,"outer":outer,"tuft":tuft,"side":side})
		# Wangen und Falten
		_cheeks.append(Props.box(self,Vector3(0.036,0.020,0.003),Vector3(side*0.072,0.137,Z-0.0006),cheek))
		var fold := Props.box(self,Vector3(0.0035,0.026,0.003),Vector3(side*0.031,0.120,Z-0.0012),crease)
		fold.rotation.z = side*0.42
		_folds.append(fold)
		var frown := Props.box(self,Vector3(0.003,0.018,0.002),Vector3(side*0.007,0.205,Z-0.0006),crease)
		_frown.append(frown)
	for i in 3:
		_forehead.append(Props.box(self,Vector3(0.09-i*0.012,0.0025,0.002),Vector3(0,0.228+i*0.011,Z-0.0006),crease))
	# Mund
	_mouth = Node3D.new()
	_mouth.position = Vector3(0,0.083,Z)
	add_child(_mouth)
	_cavity = Props.box(_mouth,Vector3(0.056,0.01,0.002),Vector3(0,0,-0.0008),dark)
	_upper_teeth = Props.box(_mouth,Vector3(0.044,0.007,0.002),Vector3(0,0,-0.0018),teeth)
	_lower_teeth = Props.box(_mouth,Vector3(0.038,0.006,0.002),Vector3(0,0,-0.0016),teeth)
	_tongue = Props.box(_mouth,Vector3(0.030,0.007,0.002),Vector3(0,0,-0.0013),tongue)
	_chin = Props.box(_mouth,Vector3(0.10,0.034,0.004),Vector3(0,-0.026,-0.0022),skin_mat)
	Props.box(_chin,Vector3(0.010,0.008,0.002),Vector3(0,-0.006,-0.002),skin_shadow)
	_upper_lip = Props.box(_mouth,Vector3(0.060,0.009,0.006),Vector3(0,0.004,-0.0035),lips)
	_lower_lip = Props.box(_mouth,Vector3(0.054,0.010,0.006),Vector3(0,-0.004,-0.0035),lips)
	for side in [-1.0,1.0]:
		_corners.append(Props.box(_mouth,Vector3(0.010,0.008,0.006),Vector3(side*0.031,0,-0.0036),lips))
	# Schnurrbart: zwei gezwirbelte Hälften, Drehpunkt unter der Nase
	for side in [-1.0,1.0]:
		var half := Node3D.new()
		half.position = Vector3(side*0.004,0.101,Z-0.009)
		add_child(half)
		Props.box(half,Vector3(0.036,0.016,0.012),Vector3(side*0.018,0,0),hair)
		var mid := Props.box(half,Vector3(0.030,0.012,0.010),Vector3(side*0.045,-0.004,0.001),hair)
		mid.rotation.z = side*0.18
		var curl := Props.box(half,Vector3(0.012,0.024,0.009),Vector3(side*0.064,0.006,0.001),hair)
		curl.rotation.z = -side*0.35
		Props.box(half,Vector3(0.012,0.008,0.008),Vector3(side*0.058,0.019,0.001),hair_dark)
		_moustache.append(half)
	set_mood(&"neutral")
	_open_top = MOODS[&"neutral"][0]


## Stimmung: neutral, smile, angry, fear, pain, sleep, dead.
func set_mood(next: StringName) -> void:
	if not MOODS.has(next):
		next = &"neutral"
	mood = next
	_target = {"top":MOODS[next][0],"bottom":MOODS[next][1],"inner":MOODS[next][2],"outer":MOODS[next][3],
		"corner":MOODS[next][4],"gap":MOODS[next][5],"cheek":MOODS[next][6]}


func blink_now() -> void:
	if _blink_left<=0.0:
		_blink_left = 0.14


func blinking() -> bool:
	return _blink_left>0.0


## Jeden Frame aufrufen.
func tick(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta,0.1)
	_time += delta
	var asleep := mood in [&"sleep",&"dead"]
	_tick_blink(delta,asleep)
	_tick_gaze(delta,asleep)
	_tick_speech(delta,asleep)
	_pose(delta)


func _tick_blink(delta: float,asleep: bool) -> void:
	if asleep:
		_blink = 0.0
		return
	_blink_wait -= delta
	if _blink_wait<=0.0:
		blink_now()
		_blink_wait = _random.randf_range(2.0,5.2)
		if _random.randf()<0.2:
			_blink_wait = 0.3
	if _blink_left>0.0:
		_blink_left -= delta
		# Zu in 45 ms, halten, auf in 80 ms.
		var t := 0.14-_blink_left
		_blink = clampf(t/0.045,0.0,1.0) if t<0.06 else clampf(1.0-(t-0.06)/0.08,0.0,1.0)
	else:
		_blink = 0.0


func _tick_gaze(delta: float,asleep: bool) -> void:
	_saccade_wait -= delta
	if _saccade_wait<=0.0:
		_saccade_wait = _random.randf_range(0.35,1.9)
		_saccade = Vector2(_random.randf_range(-1,1),_random.randf_range(-0.6,0.6))*(0.35 if look_at_point.is_finite() else 1.0)
	var aim := Vector2.ZERO
	if look_at_point.is_finite():
		var local := to_local(look_at_point)
		aim = Vector2(clampf(local.x*1.6,-1,1),clampf((local.y-0.18)*1.8,-1,1))
	var goal := (aim+_saccade*0.45).limit_length(1.0)
	# Sakkaden springen fast sofort.
	_gaze = _gaze.lerp(goal,clampf(delta*32.0,0.0,1.0))
	if asleep:
		_gaze = Vector2.ZERO


func _tick_speech(delta: float,asleep: bool) -> void:
	var level := 0.0 if asleep else clampf(talk,0.0,1.0)
	talk = move_toward(talk,0.0,delta*5.0)
	_level = lerpf(_level,level,clampf(delta*26.0,0.0,1.0))
	_viseme_hold -= delta
	# Silbenanfang: Lautstärke steigt nach einer Senke wieder an.
	if level>_last_level+0.10 and _viseme_hold<=0.0:
		_viseme = SYLLABLES[_random.randi()%SYLLABLES.size()]
		_viseme_hold = 0.085
		_brow_emphasis = maxf(_brow_emphasis,clampf(level-0.35,0.0,0.6))
	elif level<0.12 and _last_level>=0.12 and _random.randf()<0.55:
		_viseme = &"M"
		_viseme_hold = 0.05
	_last_level = level
	_peak = maxf(_peak-delta*1.4,level)
	_brow_emphasis = move_toward(_brow_emphasis,0.0,delta*1.8)
	# Idle-Mimik: hämisches Grinsen einer Seite, Schnurrbartzucken.
	_smirk_wait -= delta
	if _smirk_wait<=0.0:
		_smirk_wait = _random.randf_range(3.5,8.0)
		_smirk = 1.0 if mood in [&"neutral",&"smile",&"angry"] and _level<0.05 else 0.0
	_smirk = move_toward(_smirk,0.0,delta*0.45)
	_twitch_wait -= delta
	if _twitch_wait<=0.0:
		_twitch_wait = _random.randf_range(1.6,4.5)
		_twitch = 1.0
	_twitch = move_toward(_twitch,0.0,delta*7.0)


func _pose(delta: float) -> void:
	var k := clampf(delta*16.0,0.0,1.0)
	var soft := clampf(delta*9.0,0.0,1.0)
	_open_top = lerpf(_open_top,float(_target.top),soft)
	_open_bottom = lerpf(_open_bottom,float(_target.bottom),soft)
	_brow_inner = lerpf(_brow_inner,float(_target.inner)+_brow_emphasis*0.010,k)
	_brow_outer = lerpf(_brow_outer,float(_target.outer)+_brow_emphasis*0.006,k)
	_corner = lerpf(_corner,float(_target.corner),soft)
	# Mund aus Visem + Lautstärke + Grundöffnung der Stimmung
	var shape: Array = VISEMES[_viseme] if _level>0.04 else VISEMES[&"M"]
	var speech_gap := _level*0.034*float(shape[1])
	var goal_gap := maxf(speech_gap,float(_target.gap)*0.022)
	var goal_width := lerpf(1.0,float(shape[0]),clampf(_level*3.0,0.0,1.0))
	_gap = lerpf(_gap,goal_gap,clampf(delta*30.0,0.0,1.0))
	_width = lerpf(_width,goal_width,clampf(delta*22.0,0.0,1.0))
	_tuck = lerpf(_tuck,float(shape[2]) if _level>0.04 else 0.0,k)
	_tongue_up = lerpf(_tongue_up,float(shape[3]) if _level>0.04 else 0.0,k)
	# Augen
	var close_top := clampf(maxf(_open_top,_blink),0.0,1.0)
	var close_bottom := clampf(_open_bottom*(1.0-_blink),0.0,1.0)
	for eye in _eyes:
		var top: MeshInstance3D = eye.top
		var bottom: MeshInstance3D = eye.bottom
		var x: float = eye.x
		var height_top := 0.026*close_top
		top.scale.y = maxf(close_top,0.02)
		top.position.y = 0.1895-height_top*0.5+0.0015
		eye.lash.position.y = 0.1895-height_top
		var height_bottom := 0.026*close_bottom*0.45
		bottom.scale.y = maxf(close_bottom*0.45,0.02)
		bottom.position.y = 0.1645+height_bottom*0.5
		var m: float = eye.magnify
		var offset := Vector3(_gaze.x*0.0075,_gaze.y*0.0045,0)
		eye.iris.position = Vector3(x,0.177,Z-0.0030)+offset
		eye.pupil.position = Vector3(x,0.177,Z-0.0046)+offset*1.05
		eye.shine.position = Vector3(x+0.004*m,0.181,Z-0.0058)+offset
		var shut := close_top>0.9
		eye.pupil.visible = not shut
		eye.shine.visible = not shut
		eye.iris.visible = not shut
	if mood==&"fear":
		for eye in _eyes:
			eye.pupil.scale = Vector3(0.65,0.65,1)
	else:
		for eye in _eyes:
			eye.pupil.scale = Vector3.ONE
	# Brauen: innen tiefer = Zorn, innen höher = Angst/Schmerz; Monokelseite hebt sich etwas.
	for brow in _brows:
		var side: float = brow.side
		var node: Node3D = brow.node
		var monocle := 0.003 if side<0 else 0.0
		node.position.y = 0.204+(_brow_inner+_brow_outer)*0.5+monocle
		node.rotation.z = side*(_brow_outer-_brow_inner)*9.0
		brow.inner.position.y = _brow_inner*0.4
	var anger := clampf(-_brow_inner/0.013,0.0,1.0)
	var lift := clampf((_brow_inner+_brow_outer)/0.016,0.0,1.0)
	for line in _frown:
		line.scale.y = maxf(anger,0.01)
		line.visible = anger>0.5
	for i in _forehead.size():
		_forehead[i].visible = lift>0.15+i*0.2
		_forehead[i].position.y = 0.228+i*0.011+lift*0.004
	# Wangen und Falten
	var cheek_up := float(_target.cheek)
	for i in _cheeks.size():
		_cheeks[i].position.y = lerpf(_cheeks[i].position.y,0.137+cheek_up*0.007,soft)
	for fold in _folds:
		fold.scale.y = 0.6+cheek_up*0.6+_gap*8.0
	# Mund
	var width := 0.060*_width
	var open := _gap>0.0018
	var smile := _corner+(_smirk*0.6)
	_upper_lip.scale.x = _width
	_upper_lip.position.y = 0.004+_gap*0.28
	_lower_lip.scale.x = _width*0.92
	_lower_lip.position.y = -0.004-_gap*0.72+_tuck*0.005
	_lower_lip.position.z = -0.0035+_tuck*0.002
	_cavity.visible = open
	var top_y := _upper_lip.position.y-0.004
	var bottom_y := _lower_lip.position.y+0.005
	_cavity.scale = Vector3(_width*0.9,maxf(top_y-bottom_y,0.0005)/0.01,1)
	_cavity.position.y = (top_y+bottom_y)*0.5
	# Beim Grinsen (smile) blitzt die obere Zahnreihe schon bei kleiner Öffnung.
	_upper_teeth.visible = open and (_gap>0.006 or _tuck>0.5 or mood==&"smile") and _width>0.7
	_upper_teeth.position.y = top_y-0.003
	_upper_teeth.scale.x = _width*0.85
	_lower_teeth.visible = open and _gap>0.012
	_lower_teeth.position.y = bottom_y+0.003
	_lower_teeth.scale.x = _width*0.8
	_tongue.visible = open and _gap>0.008
	_tongue.position.y = lerpf(bottom_y+0.004,top_y-0.006,_tongue_up*0.8)
	_chin.position.y = -0.026-_gap*0.72
	for i in _corners.size():
		var side := -1.0 if i==0 else 1.0
		var lift_corner := smile*0.0065
		if side<0:
			lift_corner += _smirk*0.004
		_corners[i].position = Vector3(side*width*0.52,lift_corner-_gap*0.25,-0.0036)
		_corners[i].rotation.z = side*clampf(smile,-1,1)*0.55
		_corners[i].visible = absf(smile)>0.1 or open
	# Schnurrbart folgt der Oberlippe, Spitzen heben sich beim Lächeln, zucken gelegentlich.
	for i in _moustache.size():
		var side := -1.0 if i==0 else 1.0
		var half := _moustache[i]
		var twitch := _twitch*0.08*(1.0 if i==0 else 0.4)
		half.position.y = 0.101+_gap*0.3+smile*0.002
		half.rotation.z = side*(smile*0.16+twitch+(_width-1.0)*0.25)
		half.scale.x = lerpf(1.0,_width,0.4)
