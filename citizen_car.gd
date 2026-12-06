extends AnimatableBody3D

const Props := preload("res://prop_mesh.gd")
const PAINT := ["#58747c", "#875956", "#a4a59b", "#58654a", "#514f64", "#997953"]
static var cube := BoxMesh.new()
static var wheel_mesh := CylinderMesh.new()
static var surfaces := {}
var lamps: Array[MeshInstance3D] = []
var roof_lights: Array[MeshInstance3D] = []
var siren: AudioStreamPlayer3D


func build(serial: int, police := false) -> void:
	sync_to_physics = false
	var paint: String = "#d9dedb" if police else PAINT[posmod(serial, PAINT.size())]
	_box(Vector3(1.82,0.58,4.0), Vector3.UP*0.57, paint)
	_box(Vector3(1.63,0.52,1.97), Vector3(0,1.04,0.30), "#3c5861")
	_box(Vector3(1.66,0.12,2.0), Vector3(0,1.33,0.30), paint)
	for z in [-1.22, 1.24]:
		for side in [-1,1]:
			var tire := Props.piece(self, wheel_mesh, Vector3(side*0.89,0.31,z), _surface("#252929"))
			tire.rotation.z = PI/2.0
			tire.scale = Vector3(0.64,0.13,0.64)
	for side in [-1,1]:
		_box(Vector3(0.33,0.16,0.11),Vector3(side*0.62,0.67,-1.99),"#eee6bd")
		_box(Vector3(0.28,0.16,0.11),Vector3(side*0.64,0.64,1.99),"#933b35")
		lamps.append(_box(Vector3(0.12,0.16,0.12),Vector3(side*0.84,0.64,1.99),"#764922"))
		lamps.append(_box(Vector3(0.12,0.16,0.12),Vector3(side*0.84,0.67,-1.99),"#764922"))
	if police:
		for side in [-1,1]:
			_box(Vector3(0.03,0.25,2.58),Vector3(side*0.92,0.60,0),"#334a7b")
			roof_lights.append(_box(Vector3(0.35,0.18,0.30),Vector3(side*0.20,1.46,0.30),"#dc423a" if side < 0 else "#425cdd",true))
		siren = AudioStreamPlayer3D.new()
		siren.stream = _siren_sample()
		siren.max_distance = 215
		siren.unit_size = 24
		siren.volume_db = -12
		add_child(siren)
	Props.solid_box(self, Vector3(1.82,1.30,4.0), Vector3.UP*0.67)


func _box(size_x: Vector3, at: Vector3, tint: String, glow := false) -> MeshInstance3D:
	var mesh := Props.piece(self, cube, at, _surface(tint, glow))
	mesh.scale = size_x
	return mesh


func _surface(tint: String, glow := false) -> StandardMaterial3D:
	var key := tint + str(glow)
	if not surfaces.has(key):
		var mat := Props.material(tint, 0.3)
		mat.emission_enabled = glow
		mat.emission = Color(tint)
		surfaces[key] = mat
	return surfaces[key]


func blink(turn: int, seconds: float) -> void:
	var lit := fposmod(seconds, 0.66) < 0.33
	for index in lamps.size():
		lamps[index].material_override = _surface("#ff9a32", true) if lit and turn == (-1 if index < 2 else 1) else _surface("#764922")
	for index in roof_lights.size():
		roof_lights[index].visible = lit == (index == 0)


static func _siren_sample() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var wave := PackedByteArray()
	wave.resize(64000)
	var phase := 0.0
	for i in 32000:
		phase += TAU * (680.0 + 300.0 * sin(TAU*i/32000.0)) / 16000.0
		wave.encode_s16(i*2, int(15600.0*sin(phase)))
	stream.data = wave
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 32000
	return stream
