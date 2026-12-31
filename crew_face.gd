extends Node3D
## Gesichtszüge für Crew-Figuren: Pupillen, Lider mit Blinzeln, Stimmungen (Brauen und Mund) und,
## wenn ein Detail-Seed gesetzt ist, zufällige Merkmale wie Bart, Sommersprossen, Falten oder
## Augen- und Nasenform. Die Grundblöcke aus crew_model._build_face bleiben unverändert, damit
## andere Skripte (z. B. bar_cast/cast_style.gd) sie weiterhin über ihre Maße finden.

const Props := preload("res://prop_mesh.gd")

const EYE_WHITE := Vector3(0.044, 0.019, 0.006)
const IRIS := Vector3(0.016, 0.019, 0.007)
const BROW := Vector3(0.049, 0.009, 0.009)
const MOUTH := Vector3(0.061, 0.008, 0.007)
const NOSE := Vector3(0.037, 0.041, 0.036)
const MOODS := [&"neutral", &"smile", &"angry", &"fear", &"pain", &"sleep", &"dead", &"grim", &"hurt"]
## Barttypen: 0 keiner, 1 Stoppeln, 2 Schnurrbart, 3 Vollbart, 4 Kinnbart.
const BEARD_ODDS := [0.52, 0.14, 0.12, 0.13, 0.09]

var mood: StringName = &"neutral"
var detail := {}
var _lids: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _whites: Array[Node3D] = []
var _irises: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _shines: Array[Node3D] = []
var _mouth: Node3D
var _corners_up: Array[Node3D] = []
var _corners_down: Array[Node3D] = []
var _open: Node3D
var _lower_lip: Node3D
var _teeth: Node3D
var _mouth_y := 0.091
var _mood_amount := 0.0
var _shape := 0.0
var _shape_target := 0.0
var _shape_wait := 0.0
var _last_level := 0.0
var _brow_base := 1.0
var _brow_lift := 0.0
var _blink_wait := 2.0
var _blink_left := 0.0
var _shown: StringName = &""
var _random := RandomNumberGenerator.new()
## Sprechen: 0..1, jedes Bild von außen setzen (Lautstärke der Stimme). Klingt ab, wenn niemand nachlegt.
var talk := 0.0
var _talk_open := 0.0
var _mood_open := false


## head: der Kopf-Pivot von crew_model. skin/hair: Farben. seed < 0 → keine Zufallsmerkmale.
func setup(head: Node3D, skin: Color, hair: Color, seed_value: int, overrides := {}) -> void:
	name = "FaceDetail"
	head.add_child(self)
	for child in head.get_children():
		var mesh := child as MeshInstance3D
		if not mesh or not mesh.mesh is BoxMesh:
			continue
		var size: Vector3 = (mesh.mesh as BoxMesh).size
		if size.is_equal_approx(EYE_WHITE):
			_whites.append(mesh)
		elif size.is_equal_approx(IRIS):
			_irises.append(mesh)
		elif size.is_equal_approx(BROW):
			_brows.append(mesh)
		elif size.is_equal_approx(MOUTH):
			_mouth = mesh
	_random.seed = seed_value if seed_value>=0 else 1
	if seed_value>=0:
		detail = _roll(seed_value)
		detail.merge(overrides, true)
	_build(skin, hair)
	_blink_wait = 1.0+float(posmod(seed_value, 37))*0.09
	set_mood(&"neutral")


func _roll(seed_value: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value*7919+17
	var pick := random.randf()
	var beard := 0
	for i in BEARD_ODDS.size():
		pick -= BEARD_ODDS[i]
		if pick<=0.0:
			beard = i
			break
	return {
		"beard": beard,
		"eye_height": random.randf_range(0.85, 1.25),
		"eye_gap": random.randf_range(-0.004, 0.005),
		"nose": random.randf_range(0.85, 1.28),
		"mouth": random.randf_range(0.82, 1.18),
		"brow": random.randf_range(1.0, 1.8),
		"brow_tilt": random.randf_range(-0.12, 0.10),
		"freckles": random.randf()<0.08,
		"mole": random.randf()<0.10,
		"blush": random.randf()<0.10,
		"cheer": random.randf()<0.35,
	}


func _build(skin: Color, hair: Color) -> void:
	var lid := Props.material(skin.darkened(0.06).to_html())
	var pupil := Props.material("#151214")
	var shine := Props.material("#ffffff")
	var lips: Material = _mouth.material_override if is_instance_valid(_mouth) else Props.material("#844e43")
	var dark_lip := Props.material("#3a1d1c")
	var grey := hair.v>0.62 and hair.s<0.12
	# Augenform und Abstand
	var height: float = detail.get("eye_height", 1.0)
	var gap: float = detail.get("eye_gap", 0.0)
	for eye in _whites+_irises:
		eye.scale.y = height
		eye.position.x += signf(eye.position.x)*gap
	for iris in _irises:
		var side := signf(iris.position.x)
		_pupils.append(Props.box(self, Vector3(0.008, 0.009*height, 0.003), Vector3(iris.position.x, 0.177, -0.1215), pupil))
		_shines.append(Props.box(self, Vector3(0.004, 0.004, 0.002), Vector3(iris.position.x+side*0.003+0.002, 0.182, -0.1235), shine))
		var lid_node := Props.box(self, Vector3(0.048, 0.021*height+0.002, 0.004), Vector3(iris.position.x, 0.178, -0.1185), lid)
		lid_node.hide()
		_lids.append(lid_node)
	# Brauen: Dicke, Grundneigung, graue Brauen bei grauem Haar
	_brow_base = detail.get("brow", 1.0)
	for brow in _brows:
		brow.scale.y = _brow_base
		if grey:
			brow.material_override = Props.material(hair.darkened(0.1).to_html())
	# Nase
	for child in get_parent().get_children():
		var mesh := child as MeshInstance3D
		if mesh and mesh.mesh is BoxMesh and (mesh.mesh as BoxMesh).size.is_equal_approx(NOSE):
			mesh.scale = Vector3(1.0, 1.0, 1.0)*float(detail.get("nose", 1.0))
			mesh.position.z = -0.124-(float(detail.get("nose", 1.0))-1.0)*0.012
	# Mund: Breite, Mundwinkel für Lächeln und Wut/Trauer, offener Mund
	if is_instance_valid(_mouth):
		_mouth.scale.x = detail.get("mouth", 1.0)
	for side in [-1.0, 1.0]:
		var up := Props.box(self, Vector3(0.013, 0.008, 0.006), Vector3(side*0.031, 0.095, -0.1155), lips)
		up.rotation.z = side*0.5
		_corners_up.append(up)
		var down := Props.box(self, Vector3(0.013, 0.008, 0.006), Vector3(side*0.031, 0.087, -0.1155), lips)
		down.rotation.z = -side*0.5
		_corners_down.append(down)
	# Offener Mund: Mundhöhle zwischen Ober- und Unterlippe, oben eine Zahnreihe. Alles wird in
	# _pose_mouth auf die aktuelle Öffnung gestreckt, sodass es immer EIN Mund bleibt.
	_open = Props.box(self, Vector3(0.05, 0.01, 0.003), Vector3(0, 0.085, -0.1142), dark_lip)
	_teeth = Props.box(self, Vector3(0.04, 0.004, 0.002), Vector3(0, 0.088, -0.1148), Props.material("#efe9de"))
	_lower_lip = Props.box(self, MOUTH, Vector3(0, 0.085, -0.1155), lips)
	for part in [_open, _teeth, _lower_lip]:
		part.hide()
	if detail.is_empty():
		return
	# Bart in Haarfarbe
	var beard_color := Props.material(hair.to_html())
	var stubble := Props.material(skin.lerp(hair, 0.38).to_html())
	match int(detail.beard):
		1:
			Props.box(self, Vector3(0.176, 0.07, 0.004), Vector3(0, 0.055, -0.1135), stubble)
			Props.box(self, Vector3(0.07, 0.016, 0.004), Vector3(0, 0.104, -0.1125), stubble)
		2:
			Props.box(self, Vector3(0.074, 0.016, 0.010), Vector3(0, 0.104, -0.117), beard_color)
		3:
			Props.box(self, Vector3(0.17, 0.05, 0.012), Vector3(0, 0.050, -0.1135), beard_color)
			Props.box(self, Vector3(0.11, 0.016, 0.010), Vector3(0, 0.020, -0.105), beard_color)
			for side in [-1.0, 1.0]:
				Props.box(self, Vector3(0.022, 0.10, 0.16), Vector3(side*0.098, 0.085, -0.02), beard_color)
			Props.box(self, Vector3(0.074, 0.016, 0.010), Vector3(0, 0.104, -0.117), beard_color)
		4:
			Props.box(self, Vector3(0.042, 0.05, 0.012), Vector3(0, 0.058, -0.116), beard_color)
			Props.box(self, Vector3(0.064, 0.013, 0.010), Vector3(0, 0.104, -0.117), beard_color)
	var mark := Props.material(skin.darkened(0.28).to_html())
	if detail.freckles:
		for i in 8:
			var side := -1.0 if i<4 else 1.0
			Props.box(self, Vector3(0.006, 0.006, 0.002), Vector3(side*(0.052+_random.randf_range(-0.018, 0.022)), 0.140+_random.randf_range(-0.012, 0.014), -0.1112), mark)
	if detail.mole:
		Props.box(self, Vector3(0.008, 0.008, 0.003), Vector3(_random.randf_range(-0.07, 0.07), _random.randf_range(0.08, 0.15), -0.1115), mark)
	if detail.blush:
		for side in [-1.0, 1.0]:
			Props.box(self, Vector3(0.030, 0.014, 0.003), Vector3(side*0.072, 0.138, -0.1112), Props.material(skin.lerp(Color("#d2655f"), 0.35).to_html()))
	if grey:
		var line := Props.material(skin.darkened(0.22).to_html())
		for side in [-1.0, 1.0]:
			for i in 2:
				var crease := Props.box(self, Vector3(0.014, 0.003, 0.002), Vector3(side*0.082, 0.176+i*0.007, -0.1112), line)
				crease.rotation.z = side*(0.3-i*0.5)
			Props.box(self, Vector3(0.030, 0.003, 0.002), Vector3(side*0.03, 0.222, -0.1112), line)


## Stimmung setzen: neutral, smile, angry, fear, pain, sleep, dead.
func set_mood(next: StringName) -> void:
	if next==&"neutral" and bool(detail.get("cheer", false)):
		next = &"smile"
	mood = next
	if next==_shown:
		return
	_shown = next
	var tilt: float = detail.get("brow_tilt", 0.0)
	var brow_angle := 0.09-tilt
	_brow_lift = 0.0
	var brow_scale := _brow_base
	var corner_up := false
	var corner_down := false
	var open := false
	var mouth_up := 0.0
	match next:
		&"smile":
			corner_up = true
			brow_angle += 0.04
		&"angry":
			brow_angle = -0.42
			_brow_lift = -0.007
			corner_down = true
			brow_scale *= 1.15
		&"fear":
			brow_angle = 0.40
			_brow_lift = 0.012
			open = true
			mouth_up = 0.009
		&"pain":
			brow_angle = 0.36
			_brow_lift = 0.004
			corner_down = true
			open = true
			mouth_up = 0.006
		&"grim":
			# Todernst: Brauen tief und fast gerade, Mund ein Strich
			brow_angle = -0.24
			_brow_lift = -0.0095
			brow_scale *= 1.45
		&"hurt":
			# Angeschlagen und bedient
			brow_angle = -0.16
			_brow_lift = -0.0065
			corner_down = true
		&"dead":
			brow_angle = 0.12
			open = true
			mouth_up = 0.005
	for brow in _brows:
		var side := signf(brow.position.x)
		brow.rotation.z = -side*brow_angle
		brow.position.y = 0.201+_brow_lift
		brow.scale.y = brow_scale
		if brow.has_meta("cell"):
			# Bei Passanten steckt das Gesicht in einem MultiMesh: dort die Braue mitbewegen.
			var cell: Array = brow.get_meta("cell")
			cell[0].set_instance_transform(cell[1],cell[2]*brow.transform*cell[3])
	for eye in _whites+_irises:
		eye.scale.y = float(detail.get("eye_height",1.0))*(0.62 if next==&"grim" else 0.74 if next==&"hurt" else 1.0)
	for corner in _corners_up:
		corner.visible = corner_up
	for corner in _corners_down:
		corner.visible = corner_down
	_mood_open = open
	_mood_amount = 0.45 if next==&"fear" else (0.3 if open else 0.0)
	_mouth_y = 0.091+mouth_up*0.3
	_pose_mouth(_mood_amount, 0.5 if next==&"fear" else 0.0)
	var closed := next in [&"sleep", &"dead"]
	_set_eyes_closed(closed)
	if next==&"fear":
		for pupil in _pupils:
			pupil.scale = Vector3(0.7, 0.7, 1.0)
	else:
		for pupil in _pupils:
			pupil.scale = Vector3.ONE


## Jeden Frame aufrufen: blinzeln, außer die Augen sind ohnehin zu.
func tick(delta: float) -> void:
	_tick_talk(delta)
	if mood in [&"sleep", &"dead"]:
		return
	if _blink_left>0.0:
		_blink_left -= delta
		if _blink_left<=0.0:
			_set_eyes_closed(false)
		return
	_blink_wait -= delta
	if _blink_wait<=0.0:
		_blink_left = 0.11
		_blink_wait = _random.randf_range(2.2, 5.8)
		if _random.randf()<0.18:
			_blink_wait = 0.28
		_set_eyes_closed(true)


## Sprechen: Der Mund öffnet sich mit der Lautstärke (Silben). Die Oberlippe hebt sich leicht,
## die Unterlippe sinkt, dazwischen wird die Mundhöhle sichtbar. Die Form wechselt bei jeder neuen
## Silbe zwischen breit („i/e“), mittel („a“) und rund („o/u“), damit es nicht nur auf und zu klappt.
func _tick_talk(delta: float) -> void:
	var target := clampf(talk,0.0,1.0) if mood not in [&"sleep", &"dead"] else 0.0
	_talk_open = lerpf(_talk_open,target,clampf(delta*24.0,0.0,1.0))
	talk = move_toward(talk,0.0,delta*5.0)
	if not is_instance_valid(_open) or not is_instance_valid(_mouth):
		return
	# Neue Silbe = Lautstärke steigt nach einer Senke wieder an.
	_shape_wait -= delta
	if target>_last_level+0.12 and _shape_wait<=0.0:
		_shape_target = [-0.8, 0.0, 0.25, 0.9, -0.3][_random.randi()%5]
		_shape_wait = 0.09
	_last_level = target
	_shape = lerpf(_shape,_shape_target,clampf(delta*18.0,0.0,1.0))
	var amount := maxf(_mood_amount,_talk_open)
	_pose_mouth(amount,_shape if _talk_open>_mood_amount else (0.5 if mood==&"fear" else 0.0))


## amount 0..1 = wie weit offen; shape -1 breit … +1 rund.
func _pose_mouth(amount: float, shape: float) -> void:
	if not is_instance_valid(_mouth) or not is_instance_valid(_open):
		return
	var width: float = detail.get("mouth", 1.0)
	var gap := amount*0.028*(1.0+maxf(shape,0.0)*0.25)
	var squeeze := 1.0-maxf(shape,0.0)*0.38+maxf(-shape,0.0)*0.08
	var lips_width := width*squeeze*(1.0-amount*0.08)
	_mouth.scale = Vector3(lips_width, 1.0, 1.0)
	_mouth.position.y = _mouth_y+gap*0.22
	var open := gap>0.0025
	_lower_lip.visible = open
	_open.visible = open
	_teeth.visible = open and gap>0.007 and shape<0.6
	for corner in _corners_up+_corners_down:
		corner.position.x = signf(corner.position.x)*0.031*lips_width
	if not open:
		return
	var low := _mouth_y-gap*0.78
	_lower_lip.position.y = low
	_lower_lip.scale = Vector3(lips_width*(0.86 if shape>0.3 else 0.94), 1.15, 1.0)
	var top := _mouth_y+gap*0.22-0.004
	var bottom := low+0.004
	_open.position.y = (top+bottom)*0.5
	_open.scale = Vector3(lips_width*(0.62+0.16*(1.0-maxf(shape,0.0))), maxf(top-bottom,0.001)/0.01, 1.0)
	_teeth.position.y = top-0.002
	_teeth.scale = Vector3(lips_width*0.72, 1.0, 1.0)


func _set_eyes_closed(closed: bool) -> void:
	for lid in _lids:
		lid.visible = closed
	for dot in _pupils+_shines:
		dot.visible = not closed


func blinking() -> bool:
	return _blink_left>0.0
