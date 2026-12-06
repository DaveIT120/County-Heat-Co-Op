extends StaticBody3D

const SHOT_LAYER := 8
var index := 0
var health := 100.0
var part: StringName = &"tires"
var rubber: MeshInstance3D


func set_health(value: float) -> void:
	health = clampf(value, 0.0, 100.0)
	if rubber != null:
		rubber.scale = Vector3(0.66, 0.79, 0.66) if health <= 0.0 else Vector3.ONE
