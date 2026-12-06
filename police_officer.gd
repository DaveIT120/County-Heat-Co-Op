extends StaticBody3D

const Crew := preload("res://crew_model.gd")
const Props := preload("res://prop_mesh.gd")

@export var primary_weapon: StringName = &"light_carbine"
@export var sidearm: StringName = &"pistol"
var model: Crew
var fallen_direction := Vector3.ZERO
var health := 100
var _upright: Basis
var _fall: Tween


func _ready() -> void:
	_upright = basis
	Props.solid_box(self, Vector3(0.52, 1.77, 0.39), Vector3(0, 0.89, 0))
	model = Crew.new()
	add_child(model)
	model.position.y = 0.875
	model.build(Color("#354b66"), true)
	model.set_outfit({&"vest": &"patrol_vest"})
	model.holster_sidearm(sidearm)
	var label := Label3D.new()
	label.text = "COUNTY POLICE"
	label.font_size = 34
	label.pixel_size = 0.0021
	label.outline_size = 5
	label.position.y = 1.98
	label.rotation.y = PI
	add_child(label)


func _process(delta: float) -> void:
	model.animate(delta, Vector2.ZERO, true, -0.37, 0.0, 0.0, 1, 0.0, primary_weapon)


func knock_down(direction: Vector3, animated := true) -> bool:
	if not fallen_direction.is_zero_approx():
		return false
	fallen_direction = direction
	set_deferred("collision_layer", 0)
	set_process(false)
	var axis := Vector3.UP.cross(direction).normalized()
	if animated:
		_fall = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fall.tween_method(_tilt.bind(axis), 0.0, PI * 0.5, 0.38)
	else:
		_tilt(PI * 0.5, axis)
	return true


func reset_pose() -> void:
	if _fall != null:
		_fall.kill()
	fallen_direction = Vector3.ZERO
	basis = _upright
	set_deferred("collision_layer", 1)
	set_process(true)
	health = 100


func _tilt(angle: float, axis: Vector3) -> void:
	basis = Basis(axis, angle) * _upright
