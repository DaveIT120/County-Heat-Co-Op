extends MeshInstance3D

func _process(_delta: float) -> void:
	global_position = get_parent().global_position + Vector3.UP*0.36
