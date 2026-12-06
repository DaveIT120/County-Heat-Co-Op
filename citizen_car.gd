extends "res://field_car.gd"

const PAINT := ["#58747c", "#875956", "#a4a59b", "#58654a", "#514f64", "#997953"]
var lamps: Array[MeshInstance3D] = []
var roof_lights: Array[MeshInstance3D] = []
var siren: AudioStreamPlayer3D
var siren_on := false
var emergency := ""
static var siren_stream: AudioStreamWAV


func _ready() -> void:
	traffic_mode = true
	super._ready()
	var amber := Props.material("#ff9a32")
	amber.emission_enabled = true
	amber.emission = Color("#ff9a32")
	for side in [-1,1]:
		for end in [-1,1]:
			var lamp := Props.box(self,Vector3(0.14,0.13,0.05),Vector3(side*0.79,0.66,end*2.00),amber)
			lamp.hide()
			lamps.append(lamp)


func build(serial: int, police := false, medical := false) -> void:
	body_color = Color("#d9dedb" if police or medical else PAINT[posmod(serial,PAINT.size())])
	_refresh_damage_effect()
	if not police and not medical:
		_build_distance_model(serial)
		return
	emergency = "medical" if medical else "police"
	add_to_group("county_emergency_car")
	var badge := Props.material("#b53e39" if medical else "#334a7b")
	for side in [-1,1]:
		Props.box(self,Vector3(0.024,0.17,2.25),Vector3(side*0.908,0.65,0),badge)
		var beacon := Props.material("#dc423a" if side < 0 and not medical else "#4276ef")
		beacon.emission_enabled = true
		beacon.emission = beacon.albedo_color
		roof_lights.append(Props.box(self,Vector3(0.35,0.15,0.30),Vector3(side*0.20,1.58,0.24),beacon))
	siren = AudioStreamPlayer3D.new()
	if siren_stream == null:
		siren_stream = _siren_sample()
	siren.stream = siren_stream
	siren.max_distance = 215
	siren.unit_size = 24
	siren.volume_db = -12
	add_child(siren)
	_build_distance_model(serial)


func _build_distance_model(serial: int) -> void:
	_limit_detail(self)
	var proxy := preload("res://sedan_proxy.gd").new()
	proxy.build(serial)
	proxy.visibility_range_begin = 79.0
	proxy.visibility_range_end = 220.0
	proxy.set_meta("vehicle_distance_model",true)
	add_child(proxy)


func _limit_detail(node: Node) -> void:
	if node is GeometryInstance3D:
		node.visibility_range_end = 79.0
	for child in node.get_children():
		_limit_detail(child)


func blink(turn: int, seconds: float) -> void:
	var lit := fposmod(seconds,0.66) < 0.33
	for index in lamps.size():
		lamps[index].visible = lit and turn == (-1 if index < 2 else 1)
	for index in roof_lights.size():
		roof_lights[index].visible = siren_on and lit == (index == 0)


static func _siren_sample() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var wave := PackedByteArray()
	wave.resize(64000)
	var phase := 0.0
	for i in 32000:
		phase += TAU * (680.0 + 300.0 * sin(TAU*i/32000.0)) / 16000.0
		wave.encode_s16(i*2,int(15600.0*sin(phase)))
	stream.data = wave
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 32000
	return stream
