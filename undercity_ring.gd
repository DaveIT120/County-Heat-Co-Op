extends Node3D
## Der Boxring der Unterstadt: Eine Doppeltür trennt ihn vom Markt. Wer kämpfen will, geht durch die Tür: Es läuft
## eine kurze Szene (Tür auf, Einlauf durch die Menge, der Gegner, die Glocke), danach steht man im Ring und kommt
## aus dem Faustkampf-Modus (county_brawl.gd) erst wieder heraus, wenn einer liegt.

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Sounds := preload("res://field_audio.gd")
const Voices := preload("res://voice_bank.gd")
const FULL := 10.2
const SHORT := 3.6
const STAND := 0.92
const DOOR := Vector3(0,0,-24.4)
const RING := Vector3(0,0,-32)
const CALLS := ["Ruhe da hinten! Neues Frischfleisch für den Ring!","Runde zwei! Legt eure Wetten nach!","Runde drei! Jetzt wird es hässlich."]
const WON := "Aus! Der Neue steht noch!"

var world: Node3D
var time := -1.0
var _length := FULL
var _round := 0
var _boxer: Node3D
var _caller: Node3D
var _root: Node3D
var _leaves: Array[Node3D] = []
var _barrier: CollisionShape3D
var _open_until := 0.0
var _front: CollisionShape3D
var _name := ""
var _swing := 0.0
var _me: Node3D
var _camera := Camera3D.new()
var _layer := CanvasLayer.new()
var _shade := ColorRect.new()
var _title := Label.new()
var _under := Label.new()
var _done := {}
var _crowd := AudioStreamPlayer3D.new()
var _shout := AudioStreamPlayer.new()
var _bell := AudioStreamPlayer.new()


func setup(owner: Node3D) -> void:
	world = owner
	name = "Ring"
	_camera.near = 0.05
	add_child(_camera)
	_layer.layer = 31
	add_child(_layer)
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
	_shade.color = Color.TRANSPARENT
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for label: Label in [_title,_under]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color",Color("#0b0b0c"))
		label.add_theme_constant_override("outline_size",12)
		_layer.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_title.add_theme_font_size_override("font_size",58)
	_title.add_theme_color_override("font_color",Color("#ffcf5c"))
	_title.offset_top = -210
	_under.add_theme_font_size_override("font_size",22)
	_under.add_theme_color_override("font_color",Color("#fff2d8"))
	_under.offset_top = -112
	_layer.hide()
	_crowd.stream = preload("res://assets/audio/ring_crowd.ogg")
	_crowd.stream.loop = true
	_crowd.bus = &"Effects"
	_crowd.max_distance = 42.0
	_crowd.unit_size = 7.0
	_shout.stream = preload("res://assets/audio/ring_cheer.ogg")
	_bell.stream = preload("res://assets/audio/ring_bell.ogg")
	for source in [_shout,_bell]:
		source.bus = &"Effects"
	add_child(_shout)
	add_child(_bell)


## Wand mit Doppeltür zwischen Markt und Halle; wall ist die Bauhilfe aus county_undercity._build().
func build(root: Node3D, rock: Array, glow: Array, wall: Callable) -> void:
	_root = root
	root.add_child(_crowd)
	_crowd.position = RING+Vector3.UP*2.0
	var brick := Color("#4a3a38")
	for side in [-1,1]:
		wall.call(DOOR+Vector3(side*3.75,5,0),Vector3(4.9,11,0.6),brick)
		rock.append([DOOR+Vector3(side*1.40,1.55,0.05),Vector3(0.24,3.1,0.8),Color("#2c2322")])
		glow.append([DOOR+Vector3(side*1.75,2.25,0.36),Vector3(0.16,0.30,0.12),Color("#ff5c3a")])
	wall.call(DOOR+Vector3(0,6.8,0),Vector3(2.8,7.4,0.6),brick)
	rock.append([DOOR+Vector3(0,3.15,0.05),Vector3(3.1,0.26,0.86),Color("#2c2322")])
	for i in 9:
		glow.append([DOOR+Vector3(-1.4+i*0.35,3.42,0.38),Vector3(0.09,0.09,0.09),Color("#ffd07a")])
	# Reihen für die Zuschauer
	for side in [-1,1]:
		for row in 2:
			wall.call(RING+Vector3(side*(6.4+row*1.2),0.22+row*0.28,0.4),Vector3(1.1,0.44+row*0.56,8.6),Color("#4e3c2d").darkened(row*0.12))
	for side in [-1,1]:
		var hinge := Props.pivot(root,DOOR+Vector3(side*1.28,0,0))
		var paint := Props.material("#6b221d")
		var iron := Props.material("#1f2224")
		Props.box(hinge,Vector3(1.26,2.96,0.11),Vector3(-side*0.64,1.5,0),paint)
		for y in [0.55,1.5,2.45]:
			Props.box(hinge,Vector3(1.20,0.10,0.15),Vector3(-side*0.64,y,0),iron)
		Props.box(hinge,Vector3(0.07,0.46,0.24),Vector3(-side*1.12,1.25,0),Props.material("#c9a24a"))
		_leaves.append(hinge)
	var body := StaticBody3D.new()
	root.add_child(body)
	_barrier = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6,3.0,0.3)
	_barrier.shape = box
	_barrier.position = DOOR+Vector3.UP*1.5
	body.add_child(_barrier)
	# Seile halten: Aus dem Ring kommt man nur über das Ende des Kampfes.
	for spec in [[Vector3(4.0,1.0,0),Vector3(0.12,1.8,8.0)],[Vector3(-4.0,1.0,0),Vector3(0.12,1.8,8.0)],[Vector3(0,1.0,-4.0),Vector3(8.0,1.8,0.12)]]:
		var rope := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		rope.shape = shape
		rope.position = RING+spec[0]
		body.add_child(rope)
	# Vorn geht das Seil erst zu, wenn gekämpft wird.
	_front = CollisionShape3D.new()
	var gate := BoxShape3D.new()
	gate.size = Vector3(8.0,1.8,0.12)
	_front.shape = gate
	_front.position = RING+Vector3(0,1.0,4.0)
	_front.disabled = true
	body.add_child(_front)
	for h in [0.75,1.12,1.5]:
		Props.box(_front,Vector3(8.0,0.05,0.05),Vector3(0,h-1.0,0),Props.material("#c9473b"))
	_front.hide()


func showing() -> bool:
	return time>=0.0


## Tür kurz aufhalten (zum Zuschauen oder Gehen).
func pass_through() -> void:
	_open_until = world.clock.seconds()+5.0
	Sounds.play_effect(world,&"heist_van_slide",-14.0,0.9)


## Szene für den eigenen Spieler. boxer: die Figur des Gegners im Ring.
func play(number: int, boxer: Node3D, caller: Node3D, title: String) -> void:
	var player := _player()
	if not player or not is_instance_valid(_root):
		return
	time = 0.0
	_round = number
	_length = FULL if number==0 else SHORT
	_done = {}
	_boxer = boxer
	_caller = caller
	_name = title
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	if player.gear.equipped:
		player.gear.set_equipped(false)
	player.gear.hold_item(&"")
	player.gear.select_slot(4)
	_me = Crew.new()
	_root.add_child(_me)
	_me.build(preload("res://county_profiles.gd").color(player.appearance,"skin") if player.appearance.has("boxers") else Color("#8d6a4a"),false,"",player.appearance)
	_me.set_outfit(player.gear.outfit,player.gear.dyes)
	_me.batter(player.model.gash,player.model.bruise,player.model.bloody_fists)
	_me.expression = &"grim"
	var usual: Camera3D = player.third_person_camera
	_camera.cull_mask = usual.cull_mask
	_camera.far = usual.far
	_camera.environment = usual.environment
	_layer.show()
	_shade.color = Color.BLACK
	player.hud.hide()
	player.model.hide()
	world.minimap.hide()
	world.hint.hide()
	player._transit_prompt.show_text("")
	player.gear._prompt.hide()
	player.gear.rig._surface.hide()
	world.set_scope_only(true)
	_film()
	_camera.make_current()


func _player() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func finish() -> void:
	if time<0.0:
		return
	time = -1.0
	_layer.hide()
	if is_instance_valid(_me):
		_me.queue_free()
	_me = null
	var player := _player()
	if not player:
		return
	_camera.clear_current(false)
	player.teleport_on_foot(_root.to_global(RING+Vector3(0,1.15,1.5)))
	player._view_yaw = _root.global_rotation.y
	player.rotation.y = player._view_yaw
	player.camera.rotation.x = 0.0
	player.hud.show()
	world.hint.show()
	world.set_scope_only(false)
	player._set_third_person(player.third_person)
	player._sync_cameras()
	player.gear.rig._surface.show()
	player.input_enabled = world._active_panel==null


func cheer(strong := true) -> void:
	_shout.volume_db = -5.0 if strong else -11.0
	_shout.play()


func ring_bell() -> void:
	_bell.volume_db = -7.0
	_bell.play()


func _unhandled_input(event: InputEvent) -> void:
	if showing() and time>0.5 and event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		time = maxf(time,_length-0.35)


func _once(key: String, at: float) -> bool:
	if time<at or _done.has(key):
		return false
	_done[key] = true
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(_root):
		return
	var watching: bool = _player()!=null and world.undercity.contains(_player().global_position)
	if watching!=_crowd.playing:
		_crowd.playing = watching
	var busy: bool = not world.undercity.bout.is_empty()
	if _front.visible!=(busy and not showing()):
		_front.visible = busy and not showing()
		_front.disabled = not _front.visible
	_crowd.volume_db = lerpf(_crowd.volume_db,-6.0 if busy else -19.0,1.0-exp(-1.5*delta))
	# Tür: für die Szene, fürs Zuschauen und Gehen.
	var open: bool = showing() and _round==0 and time>0.8 and time<4.6 or world.clock.seconds()<_open_until
	_swing = move_toward(_swing,1.0 if open else 0.0,delta*(0.9 if open else 1.6))
	for i in _leaves.size():
		_leaves[i].rotation.y = (1.0 if i==0 else -1.0)*1.75*smoothstep(0.0,1.0,_swing)
	_barrier.disabled = _swing>0.45
	if not showing():
		return
	time += delta
	if is_instance_valid(_boxer):
		_boxer.nameplate.hide()
	if not is_instance_valid(_me) or not is_instance_valid(_boxer) or not _player() or _player().health<=0:
		finish()
		return
	_play(delta)
	_film()
	if time>=_length:
		ring_bell()
		cheer()
		finish()


func _play(delta: float) -> void:
	var shift := 0.0 if _round==0 else 5.4
	var t := time+shift
	if _round==0:
		if _once("latch",0.7):
			Sounds.play_effect(world,&"heist_van_slide",-7.0,0.75)
		if _once("jubel",1.7):
			cheer()
	if _once("ruf",3.2 if _round==0 else 0.3) and is_instance_valid(_caller):
		Voices.staged = true
		Voices.speak(_caller,"bande_2",CALLS[_round])
		Voices.staged = false
	if _once("jubel2",(7.0-shift)):
		cheer(false)
	# Einlauf
	var from := DOOR+Vector3(0.15,STAND,3.4)
	var to := RING+Vector3(0,STAND+0.2,1.5)
	var share := clampf((t-0.5)/6.2,0.0,1.0)
	var at := from.lerp(to,share)
	at.y = STAND+0.2*smoothstep(0.86,0.93,share)
	_me.position = at
	_me.rotation.y = 0.0
	var walking := share>0.0 and share<1.0
	_me.animate(delta,Vector2(0,-1.75 if walking else 0.0),true,-0.05,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3(0,0,0.0 if t<6.9 else smoothstep(6.9,7.5,t)*0.82))
	_shade.color = Color(0,0,0,maxf(1.0-smoothstep(0.0,0.5,time),smoothstep(_length-0.35,_length-0.05,time)*0.9))
	_title.text = ""
	_under.text = CALLS[_round] if t>(3.2 if _round==0 else 5.6) and t<(5.6 if _round==0 else 8.0) else ""
	if t>6.0 and t<8.2:
		_title.text = _name.to_upper() if t<7.6 else ""
	if t>=8.0:
		_title.text = "RUNDE %d" % (_round+1)
	_title.modulate.a = 1.0


## Kamera in Metern der Unterstadt.
func _film() -> void:
	var t := time+(0.0 if _round==0 else 5.4)
	var from: Vector3
	var at: Vector3
	_camera.fov = 52.0
	if t<2.7:
		# Von hinten auf die Tür zu, dahinter das Licht des Rings
		var share := smoothstep(0.0,2.7,t)
		from = _me.position+Vector3(0.75-0.3*share,0.62,2.6-0.6*share)
		at = DOOR+Vector3(0,1.55,-2.0)
	elif t<5.4:
		# Tief von vorn: Er kommt durch die Menge
		var share := smoothstep(2.7,5.4,t)
		from = Vector3(-1.5+0.7*share,0.75+0.25*share,_me.position.z-3.4+0.7*share)
		at = _me.position+Vector3(0,0.35,0)
		_camera.fov = 46.0
	elif t<7.8:
		# Der Gegner
		var share := smoothstep(5.4,7.8,t)
		var foe: Vector3 = _root.to_local(_boxer.global_position)
		from = foe+Vector3(1.7-3.0*share,0.55+0.75*share,2.3)
		at = foe+Vector3(0,1.25,0)
		_camera.fov = 44.0
	else:
		# Gegenüber
		var share := smoothstep(7.8,10.0,t)
		var foe: Vector3 = _root.to_local(_boxer.global_position)
		var middle := (foe+Vector3.UP*1.2+_me.position+Vector3.UP*0.3)*0.5
		from = middle+Vector3(5.0-0.9*share,0.5,0.7)
		at = middle
	_camera.look_at_from_position(_root.to_global(from),_root.to_global(at))
