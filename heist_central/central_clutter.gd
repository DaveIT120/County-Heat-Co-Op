extends RefCounted

const P := preload("res://prop_mesh.gd")

static func papers(room: Node3D,area: Rect2,height: float,seed_value: String,colors: Array,exclude: Array[Rect2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_value)
	var placed := 0
	for attempt in 100:
		if placed>=16:
			break
		var point := area.position+Vector2(rng.randf()*area.size.x,rng.randf()*area.size.y)
		var blocked := false
		for rect in exclude:
			if rect.has_point(point):
				blocked = true
				break
		if blocked:
			continue
		var paper := P.box(room,Vector3(0.21,0.004,0.30),Vector3(point.x,height+0.005+rng.randf()*0.003,point.y),colors[placed%colors.size()])
		paper.rotation.y = rng.randf_range(-0.44,0.44)
		placed += 1
