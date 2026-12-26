extends Node3D

const Props := preload("res://prop_mesh.gd")
## So lange bleibt das hintere Ende sichtbar an der Mündung, erst dann zieht es nach.
const MUZZLE_HOLD := 0.055
const TRAIL_FADE := 0.115

var from: Vector3
var to: Vector3
var start_gap := 0.18
var _elapsed := 0.0
var _flight := 0.08
var _distance := 0.0
var _direction := Vector3.FORWARD
var _beam: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	_material = Props.material("#ffd078")
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam = Props.cylinder(self, 0.023, 1.0, Vector3.ZERO, _material)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.hide()
	set_process(false)


func restart(start: Vector3, finish: Vector3, gap: float) -> void:
	from = start
	to = finish
	start_gap = gap
	_distance = start.distance_to(finish)
	if _distance<0.12:
		return
	_elapsed = 0.0
	_direction = start.direction_to(finish)
	_flight = clampf(_distance/500.0,0.045,0.20)
	_beam.basis = Basis(Quaternion(Vector3.UP,_direction))
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(_beam):
		return
	_elapsed += delta
	var fade := clampf((_elapsed - _flight) / TRAIL_FADE, 0.0, 1.0)
	if fade >= 1.0:
		_beam.hide()
		set_process(false)
		return
	var head := _distance * clampf(_elapsed / _flight, 0.0, 1.0)
	var tail := maxf(minf(start_gap, head), _distance * clampf((_elapsed - MUZZLE_HOLD) / _flight, 0.0, 1.0) * 0.96)
	_beam.visible = head - tail > 0.035
	_beam.global_position = from + _direction * (head + tail) * 0.5
	_beam.scale.y = maxf(0.01, head - tail)
	_material.albedo_color = Color(1.0, 0.81, 0.44, 1.0 - fade)
