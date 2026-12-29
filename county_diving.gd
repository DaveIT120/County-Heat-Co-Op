extends Node3D
## Schwimmen und Tauchen: Luft, Ertrinken, trübe Sicht, dumpfer Ton, Blasen. Wie man sich im Wasser bewegt, steht in
## player.gd (_swim). Jeder Rechner kümmert sich um den eigenen Spieler; Haltung und Blasen der anderen ergeben sich aus
## ihrem Ort.

const Outfits := preload("res://outfit_catalog.gd")
const Sounds := preload("res://field_audio.gd")
## Sekunden mit einem Atemzug, ohne Flasche.
const BREATH := 30.0
const LOW_AIR := 9.0
const DROWN_EVERY := 1.1
const DROWN := 9
## So lange braucht eine leere Flasche an der Luft, bis sie wieder voll ist.
const REFILL := 40.0

var world: Node3D
var breath := BREATH
var _tanks := {}
var _drown := 0.0
var _under := false
var _sheet: MeshInstance3D
var _paint: ShaderMaterial
var _hum: AudioStreamPlayer
var _muffle := -1
var _clear := 0.0
var _choke := 0.0
var _warned := false
var _bubbles := {}
var _next_bubble := {}
var _treasure_at := -1.0


func setup(owner: Node3D) -> void:
	world = owner


func reset_session() -> void:
	breath = BREATH
	_tanks.clear()
	_treasure_at = -1.0
	_show(false)


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


static func goggles(outfit: Dictionary) -> bool:
	return Outfits.item(outfit.get(&"eyewear",&"")).has("dive") or Outfits.item(outfit.get(&"headwear",&"")).get("boss",&"")==&"taucher"


## Sekunden Luft in der Flasche auf dem Rücken, voll.
static func tank_size(outfit: Dictionary) -> float:
	return float(Outfits.item(outfit.get(&"vest",&"")).get("air",0))


func tank_left(outfit: Dictionary) -> float:
	return float(_tanks.get(outfit.get(&"vest",&""),tank_size(outfit)))


## Oberfläche des Wassers an diesem Ort oder -INF.
func surface_at(point: Vector3) -> float:
	for water in get_tree().get_nodes_in_group("swimming_pool"):
		if water.overlaps(point):
			return water.global_position.y+water.surface
	return -INF


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	var me := _me()
	if not me:
		return
	if me.car_pose>0.03 or me.transit_seat.x>=0:
		me.swimming = false
		me.head_under = false
	_breathe(me,delta)
	for player in world.players.get_children():
		_blow(player,delta)
	if multiplayer.is_server():
		_fill_grotto()


func _breathe(me: CharacterBody3D, delta: float) -> void:
	var outfit: Dictionary = me.gear.outfit
	var size := tank_size(outfit)
	var tank: StringName = outfit.get(&"vest",&"")
	if not me.head_under or me.health<=0:
		if me.health>0 and breath<LOW_AIR and _warned:
			Sounds.play_effect(me,&"stroke",-4.0,1.5)
		_warned = false
		_drown = 0.0
		breath = minf(BREATH,breath+delta*(BREATH if me.health<=0 else 9.0))
		for id in _tanks.keys():
			_tanks[id] = minf(float(Outfits.item(id).air),float(_tanks[id])+float(Outfits.item(id).air)*delta/REFILL)
		me.hud.set_air(breath/BREATH if breath<BREATH-0.1 else -1.0,ceili(breath))
		return
	# Schnelles Schwimmen kostet mehr Luft.
	var use := delta*(1.7 if me.swim_fast else 1.0)*(0.0 if me.godmode else 1.0)
	var left := tank_left(outfit)
	if size>0.0 and left>0.0:
		left = maxf(0.0,left-use)
		_tanks[tank] = left
		breath = minf(BREATH,breath+delta*9.0)
		me.hud.set_air(left/size,ceili(left),true)
		if left<=0.0:
			me.gear.notice("Die Luftflasche ist leer. Auftauchen!")
		return
	breath = maxf(0.0,breath-use)
	me.hud.set_air(breath/BREATH,ceili(breath))
	if breath<LOW_AIR and not _warned:
		_warned = true
		me.gear.notice("Luft wird knapp. Auftauchen!")
	if breath>0.0:
		_drown = 0.0
		return
	_drown += delta
	if _drown>=DROWN_EVERY:
		_drown -= DROWN_EVERY
		Sounds.play_effect(me,&"bubbles",2.0,randf_range(0.7,0.9))
		me.apply_damage(DROWN,me.global_position+Vector3.UP)


func _blow(player: CharacterBody3D, delta: float) -> void:
	var peer := player.get_multiplayer_authority()
	if not player.head_under:
		if _bubbles.has(peer):
			_bubbles[peer].hide()
		return
	_next_bubble[peer] = float(_next_bubble.get(peer,0.4))-delta
	if _next_bubble[peer]>0.0:
		return
	_next_bubble[peer] = randf_range(2.6,4.2)
	if not is_instance_valid(_bubbles.get(peer)):
		_bubbles[peer] = _make_bubbles(player)
	_bubbles[peer].show()
	_bubbles[peer].restart()
	if player.is_multiplayer_authority():
		Sounds.play_effect(player,&"bubbles",-13.0,randf_range(0.85,1.15))


static func _make_bubbles(player: Node3D) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.one_shot = true
	cloud.emitting = false
	cloud.amount = 14
	cloud.lifetime = 2.2
	cloud.explosiveness = 0.75
	cloud.local_coords = false
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 10
	ball.rings = 5
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color(0.62,0.86,0.89,0.55)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material = skin
	cloud.mesh = ball
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.07
	cloud.direction = Vector3.UP
	cloud.spread = 24.0
	cloud.gravity = Vector3(0,0.7,0)
	cloud.initial_velocity_min = 0.35
	cloud.initial_velocity_max = 0.85
	cloud.scale_amount_min = 0.006
	cloud.scale_amount_max = 0.022
	cloud.position = Vector3(0.10,0.42,-0.55)
	player.add_child(cloud)
	return cloud


# ---------------------------------------------------------------- Sicht und Ton

func _process(delta: float) -> void:
	if not world or not world.in_game:
		_show(false)
		return
	var me := _me()
	var camera := get_viewport().get_camera_3d()
	if not me or not camera or me._pool==null and not _under:
		_show(false)
		return
	var top := surface_at(camera.global_position)
	var under := camera.global_position.y<top-0.02 and world._active_panel==null
	_show(under)
	if not under:
		_clear = float(goggles(me.gear.outfit))
		return
	if _sheet.get_parent()!=camera:
		_sheet.reparent(camera,false) if _sheet.get_parent() else camera.add_child(_sheet)
		_sheet.transform = Transform3D(Basis.IDENTITY,Vector3(0,0,-1))
	_clear = move_toward(_clear,float(goggles(me.gear.outfit)),delta*2.0)
	var air := breath if tank_left(me.gear.outfit)<=0.0 else BREATH
	_choke = move_toward(_choke,clampf(1.0-air/LOW_AIR,0.0,0.92) if me.health>0 else 0.0,delta)
	_paint.set_shader_parameter("clear",_clear)
	_paint.set_shader_parameter("surface_y",top)
	_paint.set_shader_parameter("deep",smoothstep(0.5,16.0,top-camera.global_position.y))
	_paint.set_shader_parameter("choke",_choke)


func _show(active: bool) -> void:
	if active==_under:
		return
	_under = active
	if active and not _sheet:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://underwater.gdshader")
		_paint.render_priority = 100
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_sheet = MeshInstance3D.new()
		_sheet.mesh = quad
		_sheet.material_override = _paint
		_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sheet.extra_cull_margin = 16384.0
		_sheet.ignore_occlusion_culling = true
		_hum = AudioStreamPlayer.new()
		_hum.stream = Sounds.track(&"under_water")
		_hum.volume_db = -9.0
		add_child(_hum)
	if is_instance_valid(_sheet):
		_sheet.visible = active
	if _hum:
		_hum.playing = active
	_deafen(active)


## Unter Wasser klingt alles dumpf.
func _deafen(active: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Effects")
	if bus<0:
		return
	if _muffle<0:
		if not active:
			return
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = 620.0
		filter.resonance = 0.4
		_muffle = AudioServer.get_bus_effect_count(bus)
		AudioServer.add_bus_effect(bus,filter)
	AudioServer.set_bus_effect_enabled(bus,_muffle,active)


func _exit_tree() -> void:
	_deafen(false)


# ---------------------------------------------------------------- Grotte unter dem Schmugglerkai

## Host: Wer in der Grotte auftaucht, findet etwas; danach dauert es eine Weile, bis wieder etwas da liegt.
func _fill_grotto() -> void:
	var under: Node3D = world.undercity
	if Engine.get_physics_frames()%30!=0:
		return
	var now := Time.get_ticks_msec()*0.001
	if _treasure_at>=0.0 and now-_treasure_at<1500.0:
		return
	for player in world.players.get_children():
		if player.health>0 and under.in_grotto(player.global_position):
			_treasure_at = now
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var haul := [[&"gold_ingot",1],[&"cash_bundle",3],[&"gold_watch",1]]
			var watch := Outfits.find_watch(rng,0.8,1)
			if watch!=&"":
				haul.append([watch,1])
			for i in haul.size():
				world.field_site.spawn_collectible(haul[i][0],haul[i][1],{},under.grotto_shelf()+Vector3((i-1.5)*0.55,0.15,rng.randf_range(-0.2,0.2)))
			return
