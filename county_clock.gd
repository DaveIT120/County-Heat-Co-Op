extends Node

const RATE := 1.0
const START := 480.0
const DAY := 1440.0
const TrafficCycle := 30.0
var minutes := START
var _sync := 0.0
var _render := 0.0
var sunlight: DirectionalLight3D
var atmosphere: Environment


func _ready() -> void:
	sunlight = get_parent().get_node("Sun")
	atmosphere = get_parent().get_node("Environment").environment.duplicate()
	atmosphere.sky = atmosphere.sky.duplicate()
	atmosphere.sky.sky_material = atmosphere.sky.sky_material.duplicate()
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
	return (minutes - START) / RATE


func signal_phase() -> float:
	return fposmod(seconds(), TrafficCycle)


func walk_signal() -> bool:
	var phase := signal_phase()
	return phase >= 22.0 and phase < 28.0


func cars_may_cross(east_west: bool) -> bool:
	var phase := signal_phase()
	return phase < 9.0 if east_west else phase >= 11.0 and phase < 20.0


func _process(delta: float) -> void:
	minutes += delta * RATE
	_render += delta
	if _render >= 0.12:
		_render = 0.0
		_render_sky()
	if multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_sync += delta
		if _sync > 2.0:
			_sync = 0.0
			sync_clock.rpc(minutes)


@rpc("authority", "call_remote", "reliable")
func sync_clock(value: float) -> void:
	minutes = value
	_render_sky()


func _render_sky() -> void:
	var angle := TAU*(fposmod(minutes, DAY)/DAY - 0.25)
	var altitude := sin(angle)
	var daylight := smoothstep(-0.15, 0.30, altitude)
	var twilight := (1.0 - smoothstep(0.0, 0.42, absf(altitude))) * 0.85
	var sky := atmosphere.sky.sky_material as ProceduralSkyMaterial
	var horizon := Color("#121f38").lerp(Color("#becdd0"), daylight).lerp(Color("#c37860"), twilight)
	sky.sky_top_color = Color("#091121").lerp(Color("#5487b4"), daylight)
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	atmosphere.fog_light_color = horizon
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#5d75a5").lerp(Color("#e6eced"), daylight)
	atmosphere.ambient_light_energy = lerpf(0.30, 0.47, daylight)
	sunlight.light_color = Color.WHITE.lerp(Color("#ffac75"), twilight)
	sunlight.light_energy = daylight * smoothstep(-0.03, 0.26, altitude) * 0.85
	sunlight.rotation = Vector3(-maxf(0.06, absf(asin(altitude))), angle + 0.6, 0)
