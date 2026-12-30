extends Node3D
## Blut und Tod des Spielers. Wer getroffen wird, hat Flecken am Körper und tropft eine Weile. Stirbt der eigene
## Spieler, zeigt die Kamera, wie er fällt; dann wird es schwarz: „K. I. A“ in Rot, nach dem Taser „Arrested“
## in Hellblau. Blut und Teile rechnet jeder Rechner selbst, gemeldet wird nur die Leiche (county_population.gd).

const Gore := preload("res://county_gore.gd")
## So lange liegt der eigene Spieler, bis er wieder aufwacht (player.gd).
const DEATH_TIME := 6.4
const WATCH := 3.5
const DRIP_TIME := 11.0

var world: Node3D
var _cam := Camera3D.new()
var _layer := CanvasLayer.new()
var _shade := ColorRect.new()
var _title := Label.new()
var _under := Label.new()
var _corpse: Node3D
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _watching := -1.0
var _tween: Tween
## peer -> {until, next, at}
var _drips := {}
## Figuren mit abgeschossenem Arm.
var _bleeding: Array = []
var _spurt := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	_cam.top_level = true
	add_child(_cam)
	_layer.layer = 6
	add_child(_layer)
	for node: Control in [_shade,_title,_under]:
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(node)
	_shade.color = Color(0,0,0,0)
	_shade.hide()
	for label: Label in [_title,_under]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size",96)
	_under.add_theme_font_size_override("font_size",20)
	_under.add_theme_color_override("font_color",Color("#c8d2d6"))
	_under.offset_top = 170


func reset_session() -> void:
	_drips.clear()
	_bleeding.clear()
	if _watching>=0.0:
		_leave()
	if _tween:
		_tween.kill()
	_shade.hide()
	_title.text = ""
	_under.text = ""


# ---------------------------------------------------------------- Treffer

## Eine Kugel hat an dieser Stelle Fleisch getroffen (field_site.gd, auf jedem Rechner).
func touched(at: Vector3, power: int) -> void:
	for player in world.players.get_children():
		var offset: Vector3 = at-player.global_position
		if absf(offset.y)>1.2 or offset.slide(Vector3.UP).length()>0.65:
			continue
		if player.model:
			player.model.stain(0.07+power*0.07)
		_drips[player.get_multiplayer_authority()] = {"until":Time.get_ticks_msec()+int(DRIP_TIME*1000.0),"next":0,"at":Vector3.INF}
		return


func bleed_out(actor: Node3D) -> void:
	if actor not in _bleeding:
		_bleeding.append(actor)


## Es spritzt aus der Schulter, darunter eine Spur; nach ein paar Sekunden bricht er zusammen (Host).
func _tick_bleeding(delta: float) -> void:
	_spurt -= delta
	var spurting := _spurt<=0.0
	if spurting:
		_spurt = 0.24
	for i in range(_bleeding.size()-1,-1,-1):
		var actor = _bleeding[i]
		if not is_instance_valid(actor) or actor.health<=0 or not actor.is_inside_tree():
			_bleeding.remove_at(i)
			continue
		if spurting and actor.visible:
			var side := -0.27 if (actor.lost_arms&Gore.ARM[0])!=0 else 0.27
			var at: Vector3 = actor.to_global(Vector3(side,1.22,0))
			world.gore._spray(at,actor.global_basis.x*signf(side)+Vector3.UP*0.5,7,1.9)
			world.gore.pool(actor.global_position+Vector3(randf_range(-0.2,0.2),0.1,randf_range(-0.2,0.2)),0.19,2.0)
		if multiplayer.is_server() and world.clock.seconds()>actor.bleed_until and actor.execution_pose.x<0.0:
			actor.wound = actor.lost_arms|1<<8
			actor.fatal_point = Vector3.INF
			actor.wound_power = 0
			actor.wound_point = Vector3.INF
			actor.suffer(9999,actor.global_position+actor.global_basis.z,actor.last_attacker,0.3)
			if actor.last_attacker>0:
				world.crime.force_mask(actor.last_attacker)
				world.crime.killed(actor.last_attacker,actor.uniform,actor.global_position)


func _process(delta: float) -> void:
	var own: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id())) if world.in_game else null
	if own and own.health<=0:
		own.wake_clock(delta)
	if _watching>=0.0:
		_film(delta)
	if not _bleeding.is_empty():
		_tick_bleeding(delta)
	if _drips.is_empty():
		return
	var now := Time.get_ticks_msec()
	for peer in _drips.keys():
		var drip: Dictionary = _drips[peer]
		var player := world.players.get_node_or_null(str(peer)) as Node3D
		if not player or now>int(drip.until):
			_drips.erase(peer)
			continue
		if now<int(drip.next) or player.car_pose>0.03:
			continue
		var feet := player.global_position-Vector3.UP*0.75
		# Tropfenspur: nur, wo er weitergeht; steht er, wächst eine kleine Lache.
		var gone: bool = not (drip.at as Vector3).is_finite() or feet.distance_to(drip.at)>0.55
		drip.next = now+(320 if gone else 1500)
		drip.at = feet
		world.gore.pool(feet+Vector3(randf_range(-0.12,0.12),0,randf_range(-0.12,0.12)),0.13 if gone else 0.24,2.0)


## Verband, Erholung oder neues Leben: kein Blut mehr.
func clean(player: Node3D) -> void:
	_drips.erase(player.get_multiplayer_authority())
	if player.model:
		player.model.stain(-1.0)


## Was ein tödlicher Treffer mit dem Spieler macht. local: Ort am Körper ab den Füßen.
static func fatal(power: int, local: Vector3, distance: float) -> int:
	if power<=0:
		return 0
	var parts := Gore.fatal_parts(power,local)
	if power>=2 and distance<5.0 and (parts&(Gore.HEAD|Gore.TORSO))==0:
		# Aus nächster Nähe zerreißt es ihn.
		parts |= Gore.HEAD if randf()<0.5 else Gore.TORSO
	return parts


# ---------------------------------------------------------------- Der eigene Tod

func fallen(corpse: Node3D, push: Vector3) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or player.health>0:
		return
	_corpse = corpse
	_watching = 0.0
	var usual: Camera3D = player.third_person_camera
	_cam.cull_mask = usual.cull_mask
	_cam.far = usual.far
	_cam.near = 0.05
	_cam.environment = usual.environment
	_cam.fov = 54.0
	_aim = player.global_position+Vector3.UP*0.1
	_eye = _spot(_aim,push)
	_cam.look_at_from_position(_eye,_aim)
	_cam.make_current()
	player.hud.hide()
	player.gear._prompt.hide()
	player.gear.rig._surface.hide()
	world.execution._bars.show()
	world.set_scope_only(true)
	curtain("K. I. A",Color("#ff1414"),"",WATCH,0.7,DEATH_TIME-WATCH-0.7)


## Freie Stelle, seitlich vor ihm, von der aus man ihn stehen und liegen sieht.
func _spot(middle: Vector3, push: Vector3) -> Vector3:
	var way := push.slide(Vector3.UP).normalized() if push.slide(Vector3.UP).length()>0.1 else Vector3.BACK
	var space := get_world_3d().direct_space_state
	var best := middle+way*2.6+Vector3.UP*0.6
	var top := -INF
	for distance: float in [3.4,2.7,2.0,1.4]:
		for angle: float in [55.0,-55.0,95.0,-95.0,20.0,-20.0,140.0,-140.0,180.0]:
			for height: float in [0.35,1.1]:
				var spot := middle+way.rotated(Vector3.UP,deg_to_rad(angle))*distance+Vector3.UP*height
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(middle,spot+middle.direction_to(spot)*0.25,1)).is_empty():
					continue
				var floor_seen := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot,middle+way*0.8-Vector3.UP*0.6,1)).is_empty()
				var score := distance*1.2+float(floor_seen)*3.0-absf(absf(angle)-60.0)*0.008+height*0.25
				if score>top:
					top = score
					best = spot
	return best


func _film(delta: float) -> void:
	_watching += delta
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or player.health>0:
		_leave()
		return
	if is_instance_valid(_corpse):
		_aim = _aim.lerp(_corpse.resting_place()+Vector3.UP*0.12,1.0-exp(-5.0*delta))
	var share := clampf(_watching/WATCH,0.0,1.0)
	var spot := _eye.lerp(_aim+Vector3.UP*0.5,share*share*0.22)
	_cam.look_at_from_position(spot,_aim)
	var shock := exp(-_watching*5.0)*0.05
	_cam.position += _cam.basis*Vector3(sin(_watching*63.0),cos(_watching*51.0),0)*shock
	_cam.rotate_object_local(Vector3.BACK,sin(_watching*0.7)*0.05)
	_cam.fov = 54.0-7.0*share
	if not _cam.current and world._active_panel==null:
		_cam.make_current()


func _leave() -> void:
	_watching = -1.0
	_corpse = null
	world.execution._bars.hide()
	world.set_scope_only(false)
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.hud.show()
		player._set_third_person(player.third_person)


## Aufgeweckt, bevor es vorbei war: Vorhang auf, Blick zurück.
func lift() -> void:
	if _tween:
		_tween.kill()
	_title.modulate.a = 0.0
	_under.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_shade,"color:a",0.0,0.5)
	_tween.tween_callback(_shade.hide)
	if _watching>=0.0:
		_leave()


## Schwarzer Vorhang mit einem Wort. after: Sekunden bis zum Abblenden, hold: so lange bleibt es stehen.
func curtain(word: String, tint: Color, below := "", after := 0.0, fade := 0.7, hold := 2.2) -> void:
	if _tween:
		_tween.kill()
	_title.text = word
	_title.add_theme_color_override("font_color",tint)
	_title.add_theme_color_override("font_shadow_color",Color(tint,0.35))
	_title.add_theme_constant_override("shadow_outline_size",18)
	_under.text = below
	_title.modulate.a = 0.0
	_under.modulate.a = 0.0
	_shade.color = Color(0,0,0,0.0 if fade>0.0 else 1.0)
	_shade.show()
	_tween = create_tween()
	if after>0.0:
		_tween.tween_interval(after)
	if fade>0.0:
		_tween.tween_property(_shade,"color:a",1.0,fade)
	_tween.tween_property(_title,"modulate:a",1.0,0.35)
	_tween.parallel().tween_property(_under,"modulate:a",1.0,0.6)
	_tween.tween_interval(maxf(0.0,hold-0.35))
	_tween.tween_property(_title,"modulate:a",0.0,0.45)
	_tween.parallel().tween_property(_under,"modulate:a",0.0,0.45)
	_tween.parallel().tween_property(_shade,"color:a",0.0,0.9)
	_tween.tween_callback(_shade.hide)
