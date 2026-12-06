extends Node3D

const Props := preload("res://prop_mesh.gd")
var _flames: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _flash: MeshInstance3D
var _light: OmniLight3D
var _burning := false
var _wrecked := false
var _burst := 1.0
var _phase := 0.0


func _ready() -> void:
	var flame := Props.material("#fc791d")
	flame.emission_enabled = true
	flame.emission = Color("#ff5e20")
	flame.emission_energy_multiplier = 1.32
	var soot := Props.material("#35353b")
	for index in range(5):
		var offset := (index - 2.0) * 0.14
		_flames.append(Props.taper(self, 0.015, 0.18, 0.54, 0.75, Vector3(offset, 0.2, 0), flame))
	for index in range(6):
		_smoke.append(Props.ellipsoid(self, Vector3.ONE * 0.20, Vector3(0, 0.32 + index * 0.29, 0), soot))
	var flash_skin := Props.material("#ffc95c")
	flash_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash = Props.ellipsoid(self, Vector3.ONE, Vector3.ZERO, flash_skin)
	_light = OmniLight3D.new()
	_light.light_color = Color("#fa7239")
	_light.omni_range = 5.0
	_light.position.y = 0.68
	add_child(_light)
	set_state(false, false)


func set_state(burning: bool, wrecked: bool) -> void:
	_burning = burning
	_wrecked = wrecked
	if not burning and not wrecked:
		_burst = 1.0
	visible = burning or wrecked
	set_process(visible)


func blast() -> void:
	_burst = 0.0
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	_phase += delta
	_burst = minf(1.0, _burst + delta * 1.5)
	for index in _flames.size():
		var flame := _flames[index]
		flame.visible = _burning
		var pulse := sin(_phase * 16.0 + index * 1.4)
		flame.scale.y = 1.0 + pulse * 0.30
		flame.rotation.z = pulse * 0.26
	for index in _smoke.size():
		var smoke := _smoke[index]
		var rise := fposmod(_phase * 0.48 + float(index) / _smoke.size(), 1.0)
		smoke.visible = _burning or _wrecked
		smoke.position = Vector3(sin(rise * 4.6) * 0.62, 0.30 + rise * 2.54, 0.22 * rise)
		smoke.scale = Vector3.ONE * (0.13 + rise * 0.38)
	_flash.visible = _burst < 1.0
	_flash.scale = Vector3.ONE * lerpf(0.27, 2.95, _burst)
	var skin := _flash.material_override as StandardMaterial3D
	skin.albedo_color.a = pow(1.0 - _burst, 1.8)
	_light.light_energy = (1.7 + sin(_phase * 16.0) * 0.45 if _burning else 0.0) + (1.0 - _burst) * 7.0
