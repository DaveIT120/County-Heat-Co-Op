extends Control
## Würfelstube Zum Glatzkopf: kurze Szene auf eigener kleiner Bühne. Gen zeigt den Becher, schüttelt, setzt ihn auf den Tisch,
## wartet, hebt an, und die Kamera zeigt die Würfel. Leertaste springt direkt zum Ergebnis, noch einmal schließt.
## Der Host hat vorher gewürfelt (kuro_life.gd); hier wird nur gezeigt. Die Welt draußen wird solange nicht gezeichnet.

signal finished(good: bool)

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Sounds := preload("res://field_audio.gd")
const Voices := preload("res://voice_bank.gd")
const Extras := preload("res://attachment_models.gd")
## Sprachausgabe Englisch (tools/voices/figures_en.json), Untertitel Deutsch.
const LINES := {"show":["Zwei Würfel, ein Becher. Nichts im Ärmel.","Schau genau hin, mein Freund."],"ask":["Gerade … oder ungerade?"],
	"even":["Gerade! Cho!"],"odd":["Ungerade! Han!"],"win":["Heute mag dich der Becher.","Du hast gute Ohren."],"lose":["Das Haus dankt.","Der Becher lügt nie."]}
const LOOK := {"skin":0,"cut":2,"beard":4,"brow":3,"build":4,"ink":1,"jewel":6,"extra":4,"face":4,"hair":1,"style":0,"detail_seed":77}
const SHAKE := 1.7
const SLAM := 3.35
const ASK := 4.0
const LIFT := 5.5
const SHOWN := 6.2
const END := 10.5

var dice := [1,1]
var stake := 50
var guess := true
var _time := 0.0
var _even := true
var _good := false
var _done := false
var _said := {}
var _stage: SubViewport
var _cam: Camera3D
var _gen: Node3D
var _cup: Node3D
var _lamp: Node3D
var _cubes: Array[Node3D] = []
var _paper := Control.new()
var _font: Font
var _line := ""
var _was_3d := false
var _mouth := AudioStreamPlayer.new()


static func bald_gen(parent: Node) -> Node3D:
	var gen := Crew.new()
	gen.npc_render = true
	parent.add_child(gen)
	gen.build(Color("#7a1f26"),false,"",LOOK)
	return gen


func open(host: Node) -> void:
	_font = host._font
	_even = (int(dice[0])+int(dice[1]))%2==0
	_good = _even==guess
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_stage)
	_build()
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_paint)
	add_child(_paper)
	_mouth.bus = Voices.BUS if AudioServer.get_bus_index(Voices.BUS)>=0 else &"Master"
	add_child(_mouth)
	_was_3d = get_viewport().disable_3d
	get_viewport().disable_3d = true
	_pose()


func _exit_tree() -> void:
	if get_viewport():
		get_viewport().disable_3d = _was_3d


func handle(event: InputEvent) -> void:
	var press: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_E,KEY_F] \
		or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	if press:
		skip()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		handle(event)


## Erst zum Ergebnis, dann hinaus.
func skip() -> void:
	if _time<SHOWN:
		_time = SHOWN
		_mouth.stop()
		for key in ["show","shake","slam","ask"]:
			_said[key] = true
		_pose()
	elif _time>SHOWN+0.35:
		_end()


func _end() -> void:
	if not _done:
		_done = true
		finished.emit(_good)


# ---------------------------------------------------------------- Bühne

func _build() -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color("#0c0608")
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("#ffb890")
	air.environment.ambient_light_energy = 0.30
	_stage.add_child(air)
	var key := SpotLight3D.new()
	key.light_color = Color("#ffd2a0")
	key.light_energy = 1.7
	key.spot_range = 5.0
	key.spot_angle = 38.0
	key.shadow_enabled = true
	_stage.add_child(key)
	key.look_at_from_position(Vector3(0.55,1.9,0.75),Vector3(0,0.05,-0.15))
	var rim := OmniLight3D.new()
	rim.light_color = Color("#ff4a38")
	rim.light_energy = 0.8
	rim.omni_range = 3.2
	rim.position = Vector3(-1.3,1.0,-1.1)
	_stage.add_child(rim)
	var room := Node3D.new()
	_stage.add_child(room)
	# Tisch: dunkles Holz, darauf das weiße Tuch der Würfelstuben.
	Props.box(room,Vector3(1.9,0.07,0.86),Vector3(0,-0.045,0.06),Props.material("#3a2016",0.0,0.45))
	Props.box(room,Vector3(1.8,0.80,0.05),Vector3(0,-0.48,0.44),Props.material("#27140e",0.0,0.6))
	Props.box(room,Vector3(1.10,0.006,0.66),Vector3(0,-0.007,0.05),Props.material("#b9ad95",0.0,0.95))
	for side in [-1,1]:
		Props.box(room,Vector3(0.012,0.008,0.66),Vector3(side*0.53,-0.006,0.05),Props.material("#b3202c",0.0,0.9))
	# Rückwand: Schiebetüren aus Papier, Balken, Schriftrolle.
	var paper := Props.material("#cdb892",0.0,0.95)
	paper.emission_enabled = true
	paper.emission = Color("#ff9a55")
	paper.emission_energy_multiplier = 0.05
	Props.box(room,Vector3(4.6,2.4,0.04),Vector3(0,0.45,-1.75),paper)
	var wood := Props.material("#2c1710",0.0,0.6)
	for i in 9:
		Props.box(room,Vector3(0.10 if i%4==0 else 0.03,2.4,0.05),Vector3(-2.2+i*0.55,0.45,-1.72),wood)
	for i in 5:
		Props.box(room,Vector3(4.6,0.03 if i%4!=0 else 0.10,0.05),Vector3(0,-0.60+i*0.55,-1.715),wood)
	var scroll := Label3D.new()
	scroll.text = "丁\n半"
	scroll.font = _font
	scroll.font_size = 150
	scroll.pixel_size = 0.0022
	scroll.modulate = Color("#1c0f0d")
	scroll.outline_size = 0
	scroll.position = Vector3(0.92,0.78,-1.66)
	Props.box(room,Vector3(0.50,1.05,0.02),Vector3(0.92,0.78,-1.68),Props.material("#efe4cc",0.0,0.95))
	room.add_child(scroll)
	# Laternen; die vordere schaukelt.
	for spot: Vector3 in [Vector3(-0.95,1.12,-1.15),Vector3(1.55,1.25,-1.25)]:
		_lantern(room,spot)
	_lamp = _lantern(room,Vector3(-0.62,1.02,-0.70))
	# Einsatz neben dem Tuch
	for i in 3 if stake>=1000 else 2 if stake>=250 else 1:
		var wad := Props.box(room,Vector3(0.115,0.016,0.052),Vector3(0.36+i*0.012,0.002+i*0.017,0.21-i*0.006),Props.material("#6f9a6a",0.0,0.9))
		wad.rotation.y = 0.3-i*0.22
		var band := Props.box(room,Vector3(0.026,0.0175,0.0535),wad.position,Props.material("#e7dfc8"))
		band.rotation = wad.rotation
	_gen = bald_gen(_stage)
	_gen.position = Vector3(0,-0.11,-0.43)
	_gen.rotation.y = PI
	_cup = Node3D.new()
	_stage.add_child(_cup)
	var bamboo := MeshInstance3D.new()
	var shape := Extras.Shape.new()
	# Becher, Öffnung nach -Z: außen gerippt, innen hohl.
	shape.lathe([[0.0,0.0],[0.0,0.048],[-0.012,0.053],[-0.028,0.053],[-0.031,0.050],[-0.060,0.053],[-0.063,0.056],[-0.072,0.056],[-0.075,0.053],[-0.108,0.057],[-0.112,0.060],[-0.120,0.060],[-0.120,0.054],[-0.012,0.046],[-0.012,0.0]],20)
	bamboo.mesh = shape.finish()
	bamboo.material_override = Props.material("#a06a34",0.0,0.6)
	bamboo.rotation.x = -PI*0.5
	bamboo.position.y = 0.120
	_cup.add_child(bamboo)
	for i in 2:
		var cube := _die()
		_stage.add_child(cube)
		_cubes.append(cube)
	_cam = Camera3D.new()
	_cam.near = 0.02
	_stage.add_child(_cam)
	_cam.make_current()


func _lantern(parent: Node3D, at: Vector3) -> Node3D:
	var hang := Props.pivot(parent,at+Vector3.UP*0.5)
	var glow := Props.material("#ff5a3a")
	glow.emission_enabled = true
	glow.emission = Color("#ff4a22")
	glow.emission_energy_multiplier = 1.5
	Props.ellipsoid(hang,Vector3(0.135,0.17,0.135),Vector3(0,-0.5,0),glow)
	for y in [-0.335,-0.665]:
		Props.cylinder(hang,0.07,0.03,Vector3(0,y,0),Props.material("#1a0f0c"))
	Props.cylinder(hang,0.004,0.9,Vector3(0,0.1,0),Props.material("#1a0f0c"))
	return hang


## Würfel mit echten Augen: die Eins groß und rot, wie in Japan. Gegenseiten ergeben sieben.
func _die() -> Node3D:
	const EDGE := 0.034
	var cube := Node3D.new()
	Props.box(cube,Vector3.ONE*EDGE,Vector3.ZERO,Props.material("#e2dccd",0.0,0.35))
	var red := Props.material("#c2182a",0.0,0.5)
	var ink := Props.material("#17120f",0.0,0.5)
	for value in 6:
		var turn := _face(value+1)
		for spot: Vector2 in [[Vector2.ZERO],[Vector2(-1,-1),Vector2(1,1)],[Vector2(-1,-1),Vector2.ZERO,Vector2(1,1)],[Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-1)],
			[Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2.ZERO],[Vector2(-1,-1),Vector2(-1,0),Vector2(-1,1),Vector2(1,-1),Vector2(1,0),Vector2(1,1)]][value]:
			var dot := Props.cylinder(cube,EDGE*(0.17 if value==0 else 0.095),0.0008,Vector3.ZERO,red if value==0 else ink)
			dot.transform = Transform3D(turn,turn*Vector3(spot.x*EDGE*0.27,EDGE*0.5+0.0002,spot.y*EDGE*0.27))
	return cube


## Drehung, die die Fläche mit dieser Augenzahl von oben auf ihren Platz am Würfel bringt.
static func _face(value: int) -> Basis:
	match value:
		1: return Basis.IDENTITY
		6: return Basis(Vector3.RIGHT,PI)
		2: return Basis(Vector3.RIGHT,PI*0.5)
		5: return Basis(Vector3.RIGHT,-PI*0.5)
		3: return Basis(Vector3.BACK,-PI*0.5)
	return Basis(Vector3.BACK,PI*0.5)


# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	if _done:
		return
	_time += delta
	_cue("show",0.25,func(): _speak("show"))
	_cue("shake",SHAKE,func(): Sounds.play_effect(self,&"dice_shake",-3.0,1.0))
	_cue("slam",SLAM,func(): Sounds.play_effect(self,&"dice_slam",0.0,1.0))
	_cue("ask",ASK,func(): _speak("ask"))
	_cue("lift",LIFT,func(): Sounds.play_effect(self,&"dice_lift",-3.0,1.0))
	_cue("call",SHOWN,func(): _speak("even" if _even else "odd"))
	_cue("result",SHOWN+0.55,func(): Sounds.play_effect(self,&"pan_gong",-9.0,1.15 if _good else 0.62))
	_cue("end",SHOWN+1.75,func(): _speak("win" if _good else "lose"))
	_pose()
	_paper.queue_redraw()
	if _time>END:
		_end()


func _cue(key: String, at: float, act: Callable) -> void:
	if _time>=at and not _said.has(key):
		_said[key] = true
		act.call()


func _speak(key: String) -> void:
	_line = LINES[key].pick_random()
	Voices.speak_flat(_mouth,"glatzkopf",_line)


func _pose() -> void:
	var t := _time
	var shake := smoothstep(SHAKE-0.15,SHAKE+0.1,t)*(1.0-smoothstep(SLAM-0.30,SLAM-0.15,t))
	var down := smoothstep(SLAM-0.22,SLAM,t)
	var up := smoothstep(LIFT,LIFT+0.65,t)
	var bump := exp(-maxf(0.0,t-SLAM)*9.0)*sin(maxf(0.0,t-SLAM)*70.0)*0.010 if t>=SLAM and t<SLAM+0.7 else 0.0
	# Becher: erst offen gezeigt, geschüttelt mit der Hand darauf, umgedreht auf den Tisch, zum Schluss weg.
	var hold := Vector3(-0.10,0.27,-0.06)
	var wild := Vector3(sin(t*46.0)*0.030,absf(sin(t*23.0))*0.050,cos(t*39.0)*0.018)*shake
	var rest := Vector3.ZERO
	var away := Vector3(-0.27,0.17,-0.10)
	var place := (hold+wild).lerp(rest,down)
	if up>0.0:
		place = rest.lerp(away,up)+Vector3.UP*sin(up*PI)*0.09
	_cup.position = place
	# Der Becher steht mit der Öffnung nach unten auf dem Tisch; vorher zeigt sie nach oben zum Betrachter.
	var tip := lerpf(PI*0.80+sin(t*41.0)*0.16*shake,0.0,down)
	_cup.rotation = Vector3(tip if up<=0.0 else 0.35*up,0,0.55*up)
	if down<0.98:
		_cup.position += _cup.basis*Vector3(0,-0.06,0)
	var grip := _cup.position+_cup.basis*Vector3(0,0.085 if down>0.5 else 0.055,-0.02 if down>0.5 else 0.0)
	_gen.animate(0.016,Vector2.ZERO,true,-0.20+0.10*down,sin(t*0.9)*0.05,0.0)
	_reach(1,grip+Vector3(-0.035,0.0,-0.035))
	# Die Linke zeigt die Würfel, legt sich dann über den Becher und bleibt am Ende flach auf dem Tisch.
	var cover := smoothstep(SHAKE-0.45,SHAKE-0.1,t)*(1.0-down)
	var left := Vector3(0.16,0.20,0.0).lerp(grip+Vector3(0.055,0.05,0.0),cover).lerp(Vector3(0.25,0.04,-0.06),down)
	_reach(0,left)
	_gen._head.rotation.x = -0.22+0.16*smoothstep(ASK,ASK+0.3,t)-0.20*up
	if t>SHOWN+0.8:
		_gen._head.rotation.x += absf(sin((t-SHOWN)*7.0))*0.07 if not _good else 0.0
		_gen._head.rotation.z = 0.0 if not _good else sin((t-SHOWN)*2.0)*0.10
	var closed := smoothstep(SHAKE-0.45,SHAKE-0.2,t)
	for i in 2:
		var cube := _cubes[i]
		var lying := Transform3D(Basis(Vector3.UP,[0.42,-0.75][i])*_face(int(dice[i])).inverse(),Vector3([-0.023,0.024][i],0.017,[0.006,-0.010][i]))
		if t<SHAKE:
			# In der offenen Hand, dann in den Becher.
			var palm := left+Vector3([-0.018,0.020][i],0.045,0.012+i*0.006)
			cube.transform = Transform3D(Basis(Vector3.UP,0.4+i)*Basis(Vector3.RIGHT,0.2),palm.lerp(_cup.position+_cup.basis*Vector3(0,0.06,0),closed))
			cube.visible = closed<0.97
		else:
			cube.transform = lying
			cube.visible = t>=SLAM
	_lamp.rotation.z = sin(t*1.5)*0.06+bump*2.0
	_shoot(t,bump)


func _reach(side: int, at: Vector3) -> void:
	_gen._reach_hand(side,(_gen.transform.affine_inverse()*at),1.0)


## Kamerafahrt: halbnah, Becher, Tischkante, von oben auf die Würfel.
func _shoot(t: float, bump: float) -> void:
	if t<SHAKE:
		var k := smoothstep(0.0,SHAKE,t)
		_see(Vector3(lerpf(0.62,0.40,k),0.50,lerpf(1.10,0.92,k)),Vector3(0,0.36,-0.25),42.0)
	elif t<SLAM-0.12:
		var k := (t-SHAKE)/(SLAM-SHAKE)
		_see(Vector3(-0.42+0.12*k,0.40,0.78-0.10*k),Vector3(-0.02,0.31,-0.15),46.0)
	elif t<LIFT-0.15:
		# Flach über dem Tuch: vorn der Becher, dahinter das Gesicht.
		var k := smoothstep(SLAM,LIFT,t)
		_see(Vector3(0.16-0.10*k,0.10+bump,0.66-0.08*k),Vector3(0.0,0.255+bump,-0.35),54.0)
	else:
		var k := smoothstep(LIFT-0.15,SHOWN+0.2,t)
		var drift := maxf(0.0,t-SHOWN)*0.006
		_see(Vector3(0.10,0.30,0.42).lerp(Vector3(0.02+drift,0.225-drift,0.155),k),Vector3(0.0,0.02,0.0),lerpf(40.0,38.0,k))


func _see(from: Vector3, at: Vector3, angle: float) -> void:
	_cam.fov = angle
	_cam.look_at_from_position(from,at)


# ---------------------------------------------------------------- Schrift

func _paint() -> void:
	var area := _paper.size
	var bar := area.y*0.105
	for y in [0.0,area.y-bar]:
		_paper.draw_rect(Rect2(0,y,area.x,bar),Color.BLACK)
	var small := roundi(area.y*0.026)
	_write("Dein Tipp: %s   ·   Einsatz $%d" % ["GERADE" if guess else "UNGERADE",stake],Vector2(area.x*0.03,bar*0.62),small,Color("#ffd9a0"),false)
	_write("[Leertaste] Weiter" if _time>=SHOWN else "[Leertaste] Überspringen",Vector2(area.x*0.97,bar*0.62),small,Color("#c9b7a8"),false,true)
	if _line!="" and _time<SHOWN+4.2:
		_write("Glatzkopf-Gen: ‚%s‘" % _line,Vector2(area.x*0.5,area.y-bar*0.40),roundi(area.y*0.031),Color("#fff1d6"),true)
	if _time<SHOWN:
		return
	var t := _time-SHOWN
	var pop := smoothstep(0.25,0.42,t)
	if pop<=0.0:
		return
	var tint := Color("#ff5a4a") if _even else Color("#5fb8ff")
	var big := roundi(area.y*0.30*(1.0+0.7*(1.0-pop)))
	_write("丁" if _even else "半",Vector2(area.x*0.155,area.y*0.56),big,Color(tint,pop),true)
	_write("GERADE" if _even else "UNGERADE",Vector2(area.x*0.155,area.y*0.665),roundi(area.y*0.050),Color(tint,pop),true)
	_write("%d + %d = %d" % [dice[0],dice[1],dice[0]+dice[1]],Vector2(area.x*0.845,area.y*0.44),roundi(area.y*0.085),Color(1,0.96,0.88,pop),true)
	var gain := smoothstep(0.75,0.95,t)
	if gain>0.0:
		_write("GEWONNEN" if _good else "VERLOREN",Vector2(area.x*0.845,area.y*0.55),roundi(area.y*0.052),Color(Color("#ffd23a") if _good else Color("#b9b0aa"),gain),true)
		_write("+$%d" % stake if _good else "−$%d" % stake,Vector2(area.x*0.845,area.y*0.645),roundi(area.y*0.075),Color(Color("#7ddf7a") if _good else Color("#ff6a5a"),gain),true)


func _write(text: String, at: Vector2, size: int, tint: Color, middle: bool, right := false) -> void:
	var wide := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	at.x -= wide*0.5 if middle else wide if right else 0.0
	_paper.draw_string_outline(_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,maxi(4,size/7),Color(0.05,0.02,0.02,tint.a*0.9))
	_paper.draw_string(_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
