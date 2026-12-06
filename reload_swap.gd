extends RefCounted

const RELEASE := 0.32
const DRAW := 0.54
const INSERT := 0.84


static func pull(progress: float) -> float:
	return smoothstep(0.16, RELEASE, progress)


static func pocket(progress: float) -> float:
	return smoothstep(RELEASE, DRAW, progress) * (1.0 - smoothstep(DRAW, INSERT, progress))


static func new_magazine(mount: Node3D, parent: Node3D) -> Node3D:
	var visual := mount.duplicate() as Node3D
	parent.add_child(visual)
	visual.show()
	return visual
