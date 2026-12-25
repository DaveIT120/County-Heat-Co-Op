extends Node

const RATE := 1.0
const START := 480.0
const DAY := 1440.0
const TrafficCycle := 30.0
const LOCAL_LIGHT_LIMIT := 9
var minutes := START
var _elapsed := 0.0
var _sync := 0.0
var _render := 0.0
var sunlight: DirectionalLight3D
var atmosphere: Environment
var night := false
## 0 = Tag, 1 = Nacht; Grundwert des Umgebungslichts im Freien (county_lighting.gd dämpft ihn in Häusern).
var darkness := 0.0
var moonlit := false
var outdoor_ambient := 0.47
## Anteil des Mondlichts an der Kamera: unter einem Dach fast null, denn weder Decken noch Schatten
## sind dort immer da. Unter 0,08 Energie entfällt auch der Schatten.
var sheltered_moon := 1.0
var _sky: ShaderMaterial
var _lighting_tick := 0.0
var _active_lights: Array[Light3D] = []
var crowded_combat := false
var _crowd_until := 0.0


func _ready() -> void:
	sunlight = get_parent().get_node("Sun")
	atmosphere = get_parent().get_node("Environment").environment.duplicate()
	atmosphere.sky = atmosphere.sky.duplicate()
	atmosphere.sky.radiance_size = Sky.RADIANCE_SIZE_64
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://county_sky.gdshader")
	atmosphere.sky.sky_material = _sky
	sunlight.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sunlight.directional_shadow_max_distance = 38.0
	get_parent().get_node("Environment").environment = atmosphere
	_render_sky()


func day_index() -> int:
	return floori(minutes / DAY)


func layout_epoch() -> int:
	return maxi(0,floori((minutes - START) / (2.0 * DAY)))


func label() -> String:
	var minute := floori(fposmod(minutes, DAY))
	return "Tag %d   %02d:%02d" % [day_index()+1, minute/60, minute%60]


func seconds() -> float:
	return _elapsed


func signal_phase() -> float:
	return fposmod(seconds(), TrafficCycle)


func walk_signal() -> bool:
	var phase := signal_phase()
	return phase >= 22.0 and phase < 28.0


func cars_may_cross(east_west: bool) -> bool:
	var phase := signal_phase()
	return phase < 9.0 if east_west else phase >= 11.0 and phase < 20.0


func _process(delta: float) -> void:
	_elapsed += delta
	var heist: Node3D = get_parent().get("heist")
	if not is_instance_valid(heist) or not heist.night_required() or fposmod(minutes,DAY)<270.0 or fposmod(minutes,DAY)>=1320.0:
		minutes += delta * RATE
	_render += delta
	if _render>=0.60:
		_render = 0.0
		_update_combat_budget()
		_render_sky()
	_lighting_tick += delta
	if _lighting_tick >= 0.45:
		_lighting_tick = 0.0
		_select_local_lights()
	if multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_sync += delta
		if _sync > 2.0:
			_sync = 0.0
			sync_clock.rpc(minutes,_elapsed)


@rpc("authority", "call_remote", "reliable")
func sync_clock(value: float, elapsed := 0.0) -> void:
	_elapsed = elapsed
	minutes = value
	_render_sky()


@rpc("any_peer","call_remote","reliable")
func set_period(period: String) -> void:
	if not multiplayer.is_server() or period not in ["day","night"]:
		return
	var heist: Node3D = get_parent().get("heist")
	if period=="day" and is_instance_valid(heist) and heist.night_required():
		return
	minutes = day_index()*DAY + (720.0 if period == "day" else 1320.0)
	_render_sky()
	if not multiplayer.get_peers().is_empty():
		sync_clock.rpc(minutes,_elapsed)


func _render_sky() -> void:
	var angle := TAU*(fposmod(minutes, DAY)/DAY - 0.25)
	var altitude := sin(angle)
	var daylight := smoothstep(-0.15, 0.30, altitude)
	var twilight := (1.0 - smoothstep(0.0, 0.42, absf(altitude))) * 0.85
	var horizon := Color("#121f38").lerp(Color("#becdd0"), daylight).lerp(Color("#c37860"), twilight)
	_sky.set_shader_parameter("sky_top",Color("#091121").lerp(Color("#5487b4"),daylight))
	_sky.set_shader_parameter("horizon",horizon)
	_sky.set_shader_parameter("daylight",daylight)
	var azimuth := angle + 0.6
	var source := Vector3(sin(azimuth)*cos(asin(altitude)),altitude,cos(azimuth)*cos(asin(altitude)))
	_sky.set_shader_parameter("sun_direction",source)
	_sky.set_shader_parameter("sun_visibility",smoothstep(-0.02,0.12,altitude))
	_sky.set_shader_parameter("moon_direction",-source)
	_sky.set_shader_parameter("moon_visibility",smoothstep(-0.02,0.14,-altitude))
	atmosphere.fog_light_color = horizon
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#5d75a5").lerp(Color("#e6eced"), daylight)
	darkness = 1.0-smoothstep(-0.10,0.12,altitude)
	outdoor_ambient = lerpf(0.36, 0.47, daylight)
	if not get_parent().get("in_game"):
		atmosphere.ambient_light_energy = outdoor_ambient
	# Sonne und Mond sind dasselbe Licht: Nachts kostet es damit genau so viel wie am Tag.
	moonlit = altitude<-0.03
	if moonlit:
		sunlight.light_color = Color("#a9c1f2")
		sunlight.light_energy = smoothstep(0.03,0.24,-altitude)*0.42*sheltered_moon
	else:
		sunlight.light_color = Color.WHITE.lerp(Color("#ffac75"), twilight)
		sunlight.light_energy = daylight * smoothstep(-0.03, 0.26, altitude) * 0.85
	sunlight.shadow_opacity = 0.86 if moonlit else 1.0
	# Der Nebel verdeckt sonst Mond und Sterne.
	atmosphere.fog_sky_affect = lerpf(1.0,0.22,darkness)
	sunlight.shadow_enabled = sunlight.light_energy>0.08 and not crowded_combat
	var from := -source if moonlit else source
	if from.y > 0.0:
		sunlight.look_at(sunlight.global_position-from,Vector3.FORWARD if from.y > 0.98 else Vector3.UP)
	var next_night := altitude < 0.06
	if next_night != night:
		night = next_night
		for node in get_tree().get_nodes_in_group("county_night_light"):
			if not node is Light3D:
				node.visible = night
		_select_local_lights()


func _update_combat_budget() -> void:
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	var armed := []
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
		if actor.uniform and actor.health>0 and not is_instance_valid(actor.seated_car):
			var distance := view.global_position.distance_squared_to(actor.global_position)
			if distance<68.0*68.0:
				armed.append([distance,actor])
	if armed.size()>=7:
		_crowd_until = _elapsed+2.4
	var crowded := _elapsed<_crowd_until
	if crowded!=crowded_combat:
		crowded_combat = crowded
		for vehicle in get_tree().get_nodes_in_group("county_vehicle"):
			if vehicle.has_method("combat_detail"):
				vehicle.combat_detail(crowded)


func _select_local_lights() -> void:
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var candidates := []
	if night:
		for node in get_tree().get_nodes_in_group("county_night_light"):
			if node is Light3D:
				var distance := view.global_position.distance_squared_to(node.global_position)
				if distance<56.0*56.0 and absf(view.global_position.y-node.global_position.y)<5.0:
					candidates.append([distance,node])
	if view.global_position.y < 0.45:
		for node in get_tree().get_nodes_in_group("county_garage_light"):
			var distance: float = view.global_position.distance_squared_to(node.global_position)
			if distance < 31.0*31.0:
				candidates.append([distance,node])
	candidates.sort_custom(func(a,b): return a[0]<b[0])
	var selected: Array[Light3D] = []
	for candidate in candidates.slice(0,LOCAL_LIGHT_LIMIT):
		var light: Light3D = candidate[1]
		light.show()
		selected.append(light)
	for light in _active_lights:
		if is_instance_valid(light) and not selected.has(light):
			light.hide()
	_active_lights = selected
