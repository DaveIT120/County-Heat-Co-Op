extends Node3D
## Anfang des Spiels: Man wacht im Müllcontainer auf, kriecht in die Gasse, ein Mann im Mantel legt Geld zwischen dich und
## einen anderen Penner, ihr schlagt euch darum (Einführung in county_brawl.gd). Danach wird es schwarz, während man das
## eigene Gesicht sieht, und man wacht im Bett der ersten Bude auf (county_starter.gd). Leertaste überspringt.
## Spielt nur bei einem neuen Spiel allein; /intro zeigt es noch einmal.

const Crew := preload("res://crew_model.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Voices := preload("res://voice_bank.gd")
const Storage := preload("res://county_body_storage.gd")
const Outfits := preload("res://outfit_catalog.gd")
const PRIZE := 1000
const STAND := 0.84
## Wie stark der erste Gegner ist
const RIVAL := 62.0
const LINES := {"hallo":"Guten Abend, die Herren.","geld":"Tausend Dollar. Für den, der gleich noch steht.","ende":"Beeindruckend. Ich behalte dich im Auge.",
	"meins":"Das Geld gehört mir, Kumpel!","liegen":"Bleib liegen!"}

var world: Node3D
## "" | alley | fight | down | win | bed
var phase := ""
var time := 0.0
var _camera := Camera3D.new()
var _layer := CanvasLayer.new()
var _shade := ColorRect.new()
var _bars: Array[ColorRect] = []
var _text := Label.new()
var _hint := Label.new()
var _stage: Node3D
var _me: Node3D
var _foe: Node3D
var _man: Node3D
var _lid: Node3D
var _cash: Node3D
var _trash: Array = []
var _rival := -1
var _done := {}
var _last := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "Intro"
	_camera.fov = 52.0
	add_child(_camera)
	_layer.layer = 31
	add_child(_layer)
	_shade.color = Color(0,0,0,0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 58
		else:
			bar.offset_top = -58
		_bars.append(bar)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size",22)
	_text.add_theme_color_override("font_color",Color("#fff2d8"))
	_text.add_theme_color_override("font_outline_color",Color("#0b0b0c"))
	_text.add_theme_constant_override("outline_size",7)
	_layer.add_child(_text)
	_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_top = -112
	_text.offset_bottom = -72
	_hint.text = "[Leertaste] Überspringen"
	_hint.add_theme_font_size_override("font_size",15)
	_hint.add_theme_color_override("font_color",Color("#9aa7ac"))
	_layer.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.offset_top = -42
	_hint.offset_right = -24
	_layer.hide()
	world.brawl.won.connect(_won)
	world.brawl.lost.connect(_lost)


## Geldbündel in der rechten Faust (am Unterarm).
const IN_HAND := Transform3D(Basis(Vector3(0,0,0.85),Vector3(0,0.85,0),Vector3(-0.85,0,0)),Vector3(0.0,-0.36,-0.02))


func reset_session() -> void:
	_clear()
	phase = ""
	_layer.hide()


## Läuft gerade eine Szene, in der man nur zuschaut?
func showing() -> bool:
	return phase in ["alley","down","win","bed"]


func _player() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


# ---------------------------------------------------------------- Aufbau

## Stelle an einer Hauswand, vor der in beide Richtungen Platz ist: {pose}. In Wandrichtung ist +x, von der Wand weg +z.
func _find_place() -> Transform3D:
	var town: Node3D = world.city.infill
	var start := Vector2(-47.5,15.6)
	# Am liebsten eine richtige Gasse mit einer Wand gegenüber, sonst irgendein freier Platz an einer Mauer.
	for narrow in [true,false]:
		var pose := _search(town,start,narrow)
		if pose.origin.is_finite():
			return pose
	return Transform3D(Basis.IDENTITY,Vector3.INF)


func _search(town: Node3D, start: Vector2, narrow: bool) -> Transform3D:
	var best := INF
	var pose := Transform3D(Basis.IDENTITY,Vector3.INF)
	for spot in town.spots:
		var at := Vector2(float(spot[0]),float(spot[1]))
		var gap := at.distance_squared_to(start)
		if gap>=best or float(spot[3])<2.6 or not world.population.car_barred(Vector3(at.x,0.1,at.y)):
			continue
		var out := Vector2(sin(float(spot[2])),cos(float(spot[2])))
		var along := Vector2(out.y,-out.x)
		if narrow and (town.clear(at+out*0.7,at+out*5.5) or town.clear(at+out*0.7+along*3.0,at+out*5.5+along*3.0)):
			continue
		var free := true
		for row in [0.7,1.5,2.2]:
			free = free and town.clear(at+out*row-along*1.6,at+out*row+along*(8.4 if row>2.0 else 5.4))
		if free:
			best = gap
			pose = Transform3D(Basis(Vector3.UP,float(spot[2])),Vector3(at.x,world.population._ground(at).y,at.y))
	return pose


func start() -> void:
	var player := _player()
	var place := _find_place()
	if not player or player.appearance.is_empty() or not place.origin.is_finite():
		return
	_clear()
	world.extras.brains[&"intro"] = func(record, delta): world.extras.stand(record,delta,"Wartet",false)
	phase = "alley"
	time = 0.0
	_done = {}
	world._show_panel(null)
	player.gear.set_equipped(false)
	player.gear.select_slot(4)
	_last = {"minutes":world.clock.minutes}
	world.clock.sync_clock(floorf(world.clock.minutes/1440.0)*1440.0+1295.0,world.clock.seconds())
	_stage = Node3D.new()
	add_child(_stage)
	_stage.global_transform = place
	player.teleport_on_foot(place*Vector3(1.6,0.95,1.45))
	player.input_enabled = false
	# Müllcontainer
	var box: Node3D = Storage.build(_stage,"dumpster","intro",Vector3(0,0,0.66),0.0)
	box.remove_from_group("body_container")
	_lid = box.get_meta("lid")
	var colours := ["#1c1f22","#23272b","#17191b","#3a4a5a","#b98a4a","#7a5a3a","#8a2f2f","#c9c4b4"]
	for i in 17:
		var bag: bool = i<9
		var at := Vector3(-0.72+0.18*(i%9),0.62+0.10*(i%3)+(0.12 if not bag else 0.0),0.36+0.21*(i%4))
		var size := Vector3(0.36,0.28,0.32) if bag else Vector3(0.17,0.11,0.13)
		var piece := Props.box(_stage,size,at,Props.material(colours[i%3] if bag else colours[3+i%5]))
		piece.rotation = Vector3(0.2*(i%3),0.7*i,0.25*(i%2))
		_trash.append({"node":piece,"home":at,"turn":piece.rotation})
	for i in 6:
		var litter := Props.box(_stage,Vector3(0.30,0.24,0.28) if i<3 else Vector3(0.12,0.02,0.16),Vector3([1.25,1.42,-1.35,0.6,2.2,-0.8][i],0.12 if i<3 else 0.02,[0.45,0.86,0.6,1.5,1.9,1.7][i]),Props.material(["#1c1f22","#23272b","#1c1f22","#d8d2c0","#b98a4a","#d8d2c0"][i]))
		litter.rotation.y = i*0.8
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffcf94")
	lamp.light_energy = 1.6
	lamp.omni_range = 9.0
	lamp.shadow_enabled = false
	lamp.position = Vector3(2.4,3.3,1.2)
	_stage.add_child(lamp)
	var rim := OmniLight3D.new()
	rim.light_color = Color("#7f9dd6")
	rim.light_energy = 0.7
	rim.omni_range = 11.0
	rim.position = Vector3(7.0,2.8,2.2)
	_stage.add_child(rim)
	# Figuren
	_me = _figure(player.appearance,player.gear.outfit,player.gear.dyes)
	# Reste auf dem Kopf
	var peel := Props.pivot(_me._head,Vector3(0.02,0.372,0.0))
	Props.box(peel,Vector3(0.05,0.03,0.05),Vector3.ZERO,Props.material("#d9b93a"))
	for i in 4:
		var strip := Props.box(peel,Vector3(0.026,0.012,0.13),Vector3(sin(i*PI*0.5),0,cos(i*PI*0.5))*0.075+Vector3.DOWN*0.012,Props.material("#e6c84a"))
		strip.rotation = Vector3(0.35,i*PI*0.5,0)
	_me.set_meta("peel",peel)
	_foe = _figure({"skin":2,"hair":4,"eyes":0,"face":1,"cut":1,"build":1,"shirt":5,"pants":3,"shoes":0,"style":1},{&"shirt":&"olive_tee",&"headwear":&"beanie",&"pants":&"dark_jeans"})
	_man = _figure({"skin":1,"hair":1,"eyes":1,"face":1,"cut":1,"build":1,"shirt":5,"pants":1,"shoes":0,"style":2},{&"shirt":&"leather_jacket",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"headwear":&"fedora",&"gloves":&"leather_gloves"})
	_man.expression = &"grim"
	_harden(_man)
	_foe.expression = &"hurt"
	_me.expression = &"hurt"
	# Langer Mantel
	for side in [-1,1]:
		# Schöße an den Oberschenkeln, damit sie beim Bücken mitgehen
		Props.box(_man._thighs[0 if side<0 else 1],Vector3(0.215,0.44,0.27),Vector3(side*0.012,-0.215,0.008),Props.material("#1c1a1b"))
		Props.box(_man._shins[0 if side<0 else 1],Vector3(0.205,0.17,0.25),Vector3(side*0.012,-0.075,0.006),Props.material("#1c1a1b"))
	_man.position = Vector3(9.4,STAND,2.25)
	_cash = Props.pivot(_stage,Vector3(2.8,0.02,1.42))
	for i in 7:
		var bundle := Props.box(_cash,Vector3(0.17,0.035,0.09),Vector3((i%2)*0.012,0.018+i*0.036,0),Props.material("#7fa06a" if i%2 else "#8fb07a"))
		bundle.rotation.y = 0.12*sin(i*2.3)
		Props.box(bundle,Vector3(0.035,0.037,0.092),Vector3.ZERO,Props.material("#efe6cf"))
	_cash.hide()
	_view(true)
	_film(0.0)


func _figure(look: Dictionary, outfit: Dictionary, dyes := {}) -> Node3D:
	var body := Crew.new()
	_stage.add_child(body)
	body.build(preload("res://county_profiles.gd").color(look,"skin" if look.has("boxers") else "shirt"),false,"",look)
	body.set_outfit(outfit,dyes)
	return body


## Hartes Gesicht: Zornesfalten, tiefe Falten um den Mund, eingefallene Wangen, Narbe.
func _harden(body: Node3D) -> void:
	var skin: Color = preload("res://county_profiles.gd").color({"skin":1},"skin")
	var fold := Props.material(skin.darkened(0.42).to_html())
	var hollow := Props.material(skin.darkened(0.20).to_html())
	for side in [-1.0,1.0]:
		var frown := Props.box(body._head,Vector3(0.0035,0.021,0.003),Vector3(side*0.0085,0.207,-0.1105),fold)
		frown.rotation.z = side*0.18
		var mouth := Props.box(body._head,Vector3(0.0040,0.045,0.003),Vector3(side*0.0400,0.107,-0.1112),fold)
		mouth.rotation.z = side*0.34
		var corner := Props.box(body._head,Vector3(0.0040,0.016,0.004),Vector3(side*0.0350,0.080,-0.1135),fold)
		corner.rotation.z = side*0.16
		Props.box(body._head,Vector3(0.026,0.040,0.002),Vector3(side*0.088,0.108,-0.1100),hollow)
		Props.box(body._head,Vector3(0.046,0.005,0.002),Vector3(side*0.051,0.161,-0.1105),hollow)
	var scar := Props.box(body._head,Vector3(0.0045,0.062,0.003),Vector3(-0.074,0.170,-0.1115),Props.material(skin.lightened(0.28).to_html()))
	scar.rotation.z = -0.22


func _view(on: bool) -> void:
	var player := _player()
	if on:
		var usual: Camera3D = player.third_person_camera
		_camera.cull_mask = usual.cull_mask
		_camera.far = usual.far
		_camera.environment = usual.environment
		_camera.near = 0.04
		_camera.make_current()
		_layer.show()
		for bar in _bars:
			bar.show()
		_hint.show()
		player.hud.hide()
		player.model.hide()
		world.minimap.hide()
		world.hint.hide()
		player._transit_prompt.show_text("")
		player.gear._prompt.hide()
		player.gear.rig._surface.hide()
		world.set_scope_only(true)
	else:
		player.hud.show()
		world.minimap.show()
		world.hint.show()
		world.set_scope_only(false)
		player._set_third_person(player.third_person)
		player.gear.rig._surface.show()


func _clear() -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	_trash.clear()
	if _rival>=0:
		world.extras.remove(_rival)
	_rival = -1
	_text.text = ""


# ---------------------------------------------------------------- Ablauf

func _unhandled_input(event: InputEvent) -> void:
	if showing() and event.is_action_pressed("jump") and time>0.6 and phase!="bed" and not _done.has("skip"):
		get_viewport().set_input_as_handled()
		_done.skip = true
		if phase=="win":
			time = maxf(time,8.2)
		else:
			_bed()


func _process(delta: float) -> void:
	if phase=="":
		return
	time += delta
	if showing() and world.minimap.visible and _hint.visible:
		world.minimap.hide()
		world.hint.hide()
	match phase:
		"alley": _alley(delta)
		"fight": _spectate(delta)
		"down":
			_shade.color = Color(0,0,0,smoothstep(0.0,0.5,time)*(1.0-smoothstep(1.5,2.2,time)))
			_say("Steh auf …" if time>0.6 and time<1.9 else "")
			if time>1.4 and not _done.has("again"):
				_done.again = true
				var player := _player()
				player.health = 100
				player._reset_body_health()
				player.hud.health = 100
				_place_fighters()
				_view(false)
			if time>2.2:
				_fight()
		"win": _win(delta)
		"bed": _wake(delta)


func _once(key: String, at: float) -> bool:
	if time<at or _done.has(key):
		return false
	_done[key] = true
	return true


func _say(text: String) -> void:
	if _text.text!=text:
		_text.text = text


func _speak(who: Node3D, voice: String, line: String) -> void:
	Voices.staged = true
	Voices.speak(who,voice,LINES[line])
	Voices.staged = false


## Bewegung einer Figur zwischen zwei Punkten der Bühne, mit Laufanimation in Blickrichtung.
func _walk(body: Node3D, from: Vector3, to: Vector3, share: float, delta: float, service := Vector2(-1,0), item := &"") -> void:
	var before := body.position
	body.position = from.lerp(to,clampf(share,0.0,1.0))
	var moved := (body.position-before).slide(Vector3.UP)
	if moved.length()>0.0005:
		body.rotation.y = lerp_angle(body.rotation.y,atan2(-moved.x,-moved.z),1.0-exp(-8.0*delta))
	var speed := moved.length()/maxf(delta,0.001)
	body.animate(delta,Vector2(0,-speed),true,0.0,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,service,item)


func _turn(body: Node3D, toward: Vector3, delta: float) -> void:
	var way := toward-body.position
	body.rotation.y = lerp_angle(body.rotation.y,atan2(-way.x,-way.z),1.0-exp(-6.0*delta))


func _alley(delta: float) -> void:
	_shade.color = Color(0,0,0,1.0-smoothstep(0.3,1.9,time))
	# Der Deckel klappert, dann geht er auf und der Müll fliegt.
	var rattle := maxf(0.0,sin(time*26.0))*0.05*(smoothstep(1.3,1.5,time)*(1.0-smoothstep(1.8,1.95,time))+smoothstep(2.3,2.45,time)*(1.0-smoothstep(2.85,3.0,time)))
	_lid.rotation.x = -rattle-1.75*smoothstep(3.0,3.35,time)
	for bump in [["klapp1",1.4],["klapp2",2.4]]:
		if _once(bump[0],bump[1]):
			Sounds.play_at(self,&"latch",_stage.to_global(Vector3(0,1,0.6)),16.0,-8.0,0.7)
	if _once("auf",3.05):
		Sounds.play_at(self,&"heist_van_slide",_stage.to_global(Vector3(0,1,0.6)),18.0,-6.0,1.3)
	for i in _trash.size():
		var piece: Dictionary = _trash[i]
		var burst := clampf((time-3.05-0.03*(i%5))/1.1,0.0,1.0)
		var node: Node3D = piece.node
		if burst>0.0 and i%2==0:
			var side := 1.0 if i%4==0 else -1.0
			var goal := Vector3(side*(1.15+0.09*i),0.10,0.7+0.12*(i%7))
			node.position = (piece.home as Vector3).lerp(goal,burst)+Vector3.UP*(4.0*burst*(1.0-burst))*0.75
			node.rotation = piece.turn+Vector3(5.0,3.0,2.0)*burst
	# Ich
	var rise := smoothstep(3.3,4.7,time)
	var tip := smoothstep(5.1,6.3,time)
	var crawl := smoothstep(6.5,8.9,time)
	var up := smoothstep(9.0,10.4,time)
	if time<6.4:
		_me.prone = 0.0
		_me.animate(delta,Vector2.ZERO,true,-0.25+0.35*rise,0.35*sin(time*1.7)*rise,0.0)
		_me.visible = time>2.9
		_me.rotation = Vector3(0,PI,0)
		var stand := Vector3(0,lerpf(0.05,0.92,rise),0.66)
		if tip<=0.0:
			_me.position = stand
			for i in 2:
				_me._reach_hand(i,_me._torso.to_local(_stage.to_global(Vector3(0.30 if i==0 else -0.30,1.24,1.17))),smoothstep(0.35,0.75,rise))
		else:
			# Kopfüber über den Rand: erst kippen, dann rutschen
			var lean := Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-1.75*smoothstep(0.0,0.75,tip))
			var over := Vector3(0,1.18,1.12).lerp(Vector3(0.1,0.26,2.0),smoothstep(0.55,1.0,tip))
			_me.transform = Transform3D(lean,stand.lerp(over,smoothstep(0.0,0.55,tip)))
			for i in 2:
				_me._reach_hand(i,Vector3(-0.22 if i==0 else 0.22,0.86,-0.18),smoothstep(0.1,0.5,tip))
	else:
		_me.prone = 1.0-up
		_me.position = Vector3(0.1,STAND,2.0).lerp(Vector3(1.6,STAND,1.45),crawl)
		_me.rotation = Vector3(0,lerp_angle(PI,-PI*0.5,smoothstep(6.4,7.3,time)),0)
		_me.animate(delta,Vector2(0,-1.0 if crawl>0.02 and crawl<0.98 else 0.0),true,0.15 if up<0.5 else 0.0,0.0,0.0)
		if up>0.0 and up<1.0:
			_me._torso.rotation.x -= 0.5*sin(up*PI)
	if _once("plumps",6.15):
		Sounds.play_at(self,&"land",_stage.to_global(Vector3(0,0.3,1.9)),16.0,-3.0,0.8)
	if _once("schale",9.6) and is_instance_valid(_me.get_meta("peel")):
		_me.get_meta("peel").queue_free()
	# Der andere sitzt an der Wand, bis das Geld daliegt.
	var stood := smoothstep(14.6,16.0,time)
	var sit := Vector3(4.25,0.40,0.42)
	var ready := Vector3(4.15,STAND,1.40)
	_foe.position = sit.lerp(ready,stood)
	_foe.rotation.y = lerp_angle(PI,PI*0.5,stood)
	_foe.animate(delta,Vector2.ZERO,true,0.25*(1.0-stood),0.25*sin(time*0.9)*(1.0-stood),0.0,0,0.0,&"",0.0,-1.0,Vector3(0,0,0.85*smoothstep(19.6,20.4,time)))
	if stood<1.0:
		for i in 2:
			_foe._thighs[i].rotation.x = lerpf(1.50+0.12*i,_foe._thighs[i].rotation.x,stood)
			_foe._shins[i].rotation.x = lerpf(-0.95-0.30*i,_foe._shins[i].rotation.x,stood)
	# Der Mann im Mantel
	if time>9.2 and time<13.6:
		_walk(_man,Vector3(9.4,STAND,2.25),Vector3(2.88,STAND,2.04),(time-9.4)/4.1,delta)
		if floori(time*1.9)!=floori((time-delta)*1.9) and time<13.4:
			Sounds.play_at(self,&"walk",_man.global_position,20.0,-7.0,0.85)
	elif time>=13.6 and time<18.9:
		_turn(_man,Vector3(2.8,0,1.0),delta)
		var bend := clampf((time-13.7)/2.5,0.0,1.0)
		_man.animate(delta,Vector2.ZERO,true,-0.10,0.45*(smoothstep(16.9,17.3,time)-smoothstep(18.1,18.5,time)),0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(bend,-10) if bend>0.0 and bend<1.0 else Vector2(-1,0))
	elif time>=18.9:
		_walk(_man,Vector3(2.88,STAND,2.04),Vector3(6.9,STAND,2.30),(time-18.9)/2.6,delta)
	else:
		_man.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
	# Das Bündel hat er von Anfang an in der Hand und legt es genau dort ab, wo die Hand hinkommt.
	if _once("griff",9.0):
		_cash.reparent(_man._forearms[1])
		_cash.transform = IN_HAND
		_cash.show()
	if time>9.2 and time<14.70:
		var bent := sin(PI*clampf((time-13.7)/2.5*1.25,0.0,1.0))
		_man._reach_hand(1,Vector3(0.17,0.25,-0.34),1.0-smoothstep(0.0,0.5,bent))
	if time>=14.70 and time<15.1:
		if _cash.get_parent()!=_stage:
			_cash.reparent(_stage)
			_cash.set_meta("from",_cash.transform)
		var from: Transform3D = _cash.get_meta("from")
		var down := Transform3D(Basis(Vector3.UP,0.12),Vector3(from.origin.x,0.02,from.origin.z))
		_cash.transform = Transform3D(from.basis.orthonormalized().slerp(down.basis,smoothstep(14.70,14.88,time)),from.origin.lerp(down.origin,smoothstep(14.70,14.88,time)))
	if _once("geld",14.84):
		Sounds.play_at(self,&"cloth",_cash.global_position,14.0,-2.0,0.9)
	if _once("hallo",12.6): _speak(_man,"fremder","hallo")
	if _once("preis",16.1): _speak(_man,"fremder","geld")
	if _once("meins",20.0): _speak(_foe,"drunk","meins")
	_say(LINES.hallo if time>12.6 and time<14.5 else LINES.geld if time>16.1 and time<19.6 else LINES.meins if time>20.0 and time<22.0 else "")
	_film(time)
	if time>=22.1:
		_place_fighters()
		_view(false)
		_fight()


## Kamera der ersten Szene, in Metern der Bühne.
func _film(t: float) -> void:
	var from := Vector3(2.1,1.35,3.0)
	var at := Vector3(0.0,0.95,0.7)
	if t<6.35:
		var share := smoothstep(0.0,6.3,t)
		from = Vector3(2.3,1.45,2.55).lerp(Vector3(1.75,1.20,2.50),share)
		at = Vector3(0,0.85+0.35*smoothstep(3.3,4.6,t)-0.5*smoothstep(5.4,6.3,t),0.75)
	elif t<10.6:
		from = Vector3(3.6,0.42,2.05).lerp(Vector3(3.3,0.75,2.2),smoothstep(6.4,10.6,t))
		at = Vector3(0.9,0.35,1.6).lerp(Vector3(1.6,1.25,1.45),smoothstep(8.6,10.4,t))
	elif t<13.7:
		from = Vector3(0.75,1.72,0.62)
		at = Vector3(6.0,1.05,2.1).lerp(Vector3(4.2,1.0,1.8),smoothstep(10.6,13.6,t))
	elif t<19.7:
		from = Vector3(3.75,0.34,0.55).lerp(Vector3(3.95,0.50,0.62),smoothstep(13.7,19.6,t))
		at = Vector3(2.75,0.55,1.9).lerp(Vector3(2.8,1.35,2.25),smoothstep(15.4,16.4,t))
	else:
		from = Vector3(2.35,1.52,1.62).lerp(Vector3(2.75,1.50,1.55),smoothstep(19.7,22.0,t))
		at = Vector3(4.15,1.38,1.40)
	_camera.look_at_from_position(_stage.to_global(from),_stage.to_global(at))


func _place_fighters() -> void:
	var player := _player()
	_me.hide()
	_foe.hide()
	player.teleport_on_foot(_stage.to_global(Vector3(1.7,0.95,1.42)))
	player._view_yaw = _stage.global_rotation.y-PI*0.5
	player.rotation.y = player._view_yaw
	var at := _stage.to_global(Vector3(3.9,0.02,1.42))
	if _rival<0:
		var look := {"seed":4,"name":"Straßenpenner","title":"will das Geld","voice":"drunk","health":100,"reach":60.0,
			"appearance":{"skin":2,"hair":4,"eyes":0,"face":1,"cut":1,"build":1,"shirt":5,"pants":3,"shoes":0,"style":1},"outfit":{&"shirt":&"olive_tee",&"headwear":&"beanie",&"pants":&"dark_jeans"},"meta":{}}
		_rival = int(world.extras.spawn(&"intro",at,_stage.global_rotation.y+PI*0.5,look).get("id",-1))
	elif world.extras.all.has(_rival):
		world.extras.all[_rival].actor.global_position = at


## Unsichtbare Wände um die Gasse: Bis der Kampf vorbei ist, kommt keiner weg.
var _fence: StaticBody3D


func _fence_in(on: bool) -> void:
	if is_instance_valid(_fence):
		_fence.queue_free()
		_fence = null
	if not on or not is_instance_valid(_stage):
		return
	_fence = StaticBody3D.new()
	_fence.name = "Kampfplatz"
	_stage.add_child(_fence)
	for wall in [[Vector3(-2.4,3.5,2.5),Vector3(0.4,9.0,9.0)],[Vector3(8.9,3.5,2.5),Vector3(0.4,9.0,9.0)],[Vector3(3.25,3.5,5.9),Vector3(11.7,9.0,0.4)],[Vector3(3.25,3.5,-0.35),Vector3(11.7,9.0,0.4)]]:
		Props.solid_box(_fence,wall[1],wall[0])


func _fight() -> void:
	phase = "fight"
	_fence_in(true)
	time = 0.0
	_done = {}
	_shade.color = Color(0,0,0,0)
	for bar in _bars:
		bar.hide()
	_hint.hide()
	_say("")
	var player := _player()
	player.input_enabled = world._active_panel==null
	var record: Dictionary = world.extras.all.get(_rival,{})
	if record.is_empty():
		_bed()
		return
	world.brawl._begin(player.get_multiplayer_authority(),world.get_path_to(record.actor),RIVAL,0.30,true)
	if world.brawl.mine():
		world.brawl.fights[player.get_multiplayer_authority()].lesson = 0


## Der Mann im Mantel schaut zu. Läuft der Kampf aus irgendeinem Grund nicht mehr, geht es trotzdem weiter.
func _spectate(delta: float) -> void:
	_turn(_man,Vector3(2.8,0,1.4),delta)
	_man.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
	var player := _player()
	if time>1.0 and not world.brawl.mine() and player:
		var record: Dictionary = world.extras.all.get(_rival,{})
		if record.is_empty() or record.actor.ko!=0 or record.actor.health<=0:
			_won(player.get_multiplayer_authority())
		else:
			_fight()


func _lost(peer: int) -> void:
	if phase!="fight" or peer!=multiplayer.get_unique_id():
		return
	phase = "down"
	time = 0.0
	_done = {}
	_player().input_enabled = false


func _won(peer: int) -> void:
	if phase!="fight" or peer!=multiplayer.get_unique_id():
		return
	phase = "win"
	_fence_in(false)
	time = 0.0
	_done = {}
	_player().input_enabled = false


## Gegner liegt. Geld nehmen, das eigene Gesicht, schwarz.
func _win(delta: float) -> void:
	if time<1.3:
		return
	if _once("szene",1.3):
		_view(true)
		_me.show()
		_me.set_outfit(_player().gear.outfit,_player().gear.dyes)
		_me.batter(maxf(_player().model.gash,0.86),0.85,0.7)
		_me.stain(0.20)
		_player().model.batter(0.86,0.85,0.7)
		_me.position = Vector3(_cash.position.x-0.60,STAND,_cash.position.z-0.10)
		_me.rotation.y = -PI*0.5
	var t := time-1.3
	var bend := clampf((t-0.4)/2.1,0.0,1.0)
	_me.expression = &"hurt"
	_me.animate(delta,Vector2.ZERO,true,-0.35*smoothstep(2.4,3.0,t)*(1.0-smoothstep(4.9,5.6,t)),0.10*sin(t*5.0)*smoothstep(4.6,5.0,t)*(1.0-smoothstep(5.6,6.4,t)),0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(bend,-10) if bend>0.0 and bend<1.0 else Vector2(-1,0))
	if _once("nehmen",2.60):
		_cash.reparent(_me._forearms[1])
		_cash.transform = IN_HAND
		Sounds.play_at(self,&"cloth",_me.global_position,14.0,-2.0,1.1)
	if t>2.3:
		_me._reach_hand(1,Vector3(0.10,0.30,-0.34),smoothstep(2.3,2.9,t))
	# Mit dem Handrücken unter der Nase her, dann das Blut an der Hand ansehen
	var wipe := smoothstep(2.9,3.4,t)*(1.0-smoothstep(5.3,6.0,t))
	if wipe>0.0:
		var look := smoothstep(3.9,4.4,t)
		_me._reach_hand(0,Vector3(-0.02-0.10*smoothstep(3.4,3.9,t),0.60,-0.24).lerp(Vector3(-0.13,0.40,-0.36),look),wipe)
	if _once("lob",4.4): _speak(_man,"fremder","ende")
	_say(LINES.ende if time>4.4 and time<7.4 else "")
	# Immer näher an das eigene Gesicht, während es dunkel wird
	var close := smoothstep(2.2,7.6,t)
	var face: Vector3 = _stage.to_local(_me._head.to_global(Vector3(0,0.13,0)))
	_camera.look_at_from_position(_stage.to_global(Vector3(3.75,1.05,1.95).lerp(face+Vector3(0.72,0.02,0.10),close)),_stage.to_global(Vector3(2.4,0.9,1.42).lerp(face,smoothstep(1.6,3.0,t))))
	_camera.fov = lerpf(50.0,42.0,close)
	_shade.color = Color(0,0,0,smoothstep(4.6,7.6,t))
	if t>8.3:
		_bed()


# ---------------------------------------------------------------- Aufwachen

func _bed() -> void:
	var player := _player()
	if world.brawl.mine():
		world.brawl._clear(player.get_multiplayer_authority())
	_clear()
	phase = "bed"
	time = 0.0
	_done = {}
	_shade.color = Color.BLACK
	player.input_enabled = false
	player.health = 100
	player._reset_body_health()
	player.hud.health = 100
	# Am nächsten Morgen
	world.clock.sync_clock(floorf(float(_last.get("minutes",480.0))/1440.0+1.0)*1440.0+480.0,world.clock.seconds())
	if not world.starter.wake(player):
		_finish()
		return
	_stage = Node3D.new()
	add_child(_stage)
	_stage.global_transform = world.starter.bed(str(player.appearance.id))
	_me = _figure(player.appearance,{},{})
	# Gewaschen, aber das Auge bleibt blau
	_me.batter(0.0,0.75)
	player.model.stain(-1.0)
	player.model.batter(0.0,0.75)
	_view(true)


func _wake(delta: float) -> void:
	_shade.color = Color(0,0,0,1.0-smoothstep(0.8,3.0,time)+smoothstep(8.4,8.9,time))
	if not is_instance_valid(_me):
		_finish()
		return
	var sit := smoothstep(5.0,6.6,time)
	_me.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0)
	var lying := Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,PI*0.5),Vector3(0,0.70+sin(time*1.7)*0.005,-0.02))
	var seated := Transform3D(Basis(Vector3.UP,PI),Vector3(0,0.68,-0.30))
	_me.transform = lying.interpolate_with(seated,sit)
	if sit>0.0:
		for i in 2:
			_me._thighs[i].rotation.x = 1.52*sit
			_me._shins[i].rotation.x = -0.12*sit
			_me._reach_hand(i,Vector3(-0.12 if i==0 else 0.12,0.62,-0.17),sin(clampf((time-6.6)/1.4,0.0,1.0)*PI))
	if is_instance_valid(_me.face):
		_me.face.set_mood(&"sleep" if time<4.2 else &"hurt")
	_me.expression = &"sleep" if time<4.2 else &"hurt"
	var turn := smoothstep(0.0,8.5,time)
	_camera.fov = 58.0
	_camera.look_at_from_position(_stage.to_global(Vector3(1.75,1.45,0.55).lerp(Vector3(1.55,1.30,0.95),turn)),_stage.to_global(Vector3(0.0,0.78,-0.55).lerp(Vector3(0.0,1.10,-0.25),sit)))
	_say("Am nächsten Morgen" if time>1.0 and time<3.8 else "")
	if time>=8.9:
		_finish()


func _finish() -> void:
	var player := _player()
	_clear()
	phase = ""
	_view(false)
	_layer.hide()
	player.input_enabled = world._active_panel==null
	world.starter.wake(player)
	world.market.reward(player.get_multiplayer_authority(),PRIZE,0,"Aus der Gasse")
	player.gear.notice("Deine erste eigene Bude. Das Radio spielt drei Sender, /home bringt dich zurück.")
	world.save_checkpoint(true)
