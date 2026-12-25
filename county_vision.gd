extends RefCounted

const HALF_ANGLE := 0.53
## Reichweite der Polizeikegel, solange der Flucht-Countdown läuft.
const ESCAPE_REACH := 26.0
const RED := Color(0.94,0.12,0.15,0.24)


static func outline(at: Vector3, direction: Vector3, reach: float, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> PackedVector3Array:
	var points := PackedVector3Array([at])
	var flat := direction.slide(Vector3.UP).normalized()
	for i in 7:
		var ray_direction := flat.rotated(Vector3.UP,lerpf(-HALF_ANGLE,HALF_ANGLE,i/6.0))
		var end := at+ray_direction*reach
		if space!=null:
			var hit := _sight_ray(at+Vector3.UP*0.9,end+Vector3.UP*0.9,space,exclude)
			if not hit.is_empty():
				end = hit.position-Vector3.UP*0.9
		points.append(end)
	return points


static func sees(origin: Vector3, facing: Vector3, at: Vector3, reach: float, space: PhysicsDirectSpaceState3D, exclude: Array[RID], vertical_limit := 2.7) -> bool:
	var offset := at-origin
	var flat := offset.slide(Vector3.UP)
	if flat.length_squared()>reach*reach or absf(offset.y)>vertical_limit:
		return false
	if flat.length_squared()>0.03 and flat.normalized().dot(facing.slide(Vector3.UP).normalized())<cos(HALF_ANGLE):
		return false
	return _sight_ray(origin,at,space,exclude).is_empty()


static func _sight_ray(origin: Vector3, target: Vector3, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(origin,target,1,exclude)
	var ignored := exclude
	for _pane in 4:
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or not hit.collider.is_in_group("county_security_glass"):
			return hit
		ignored = ignored.duplicate()
		ignored.append(hit.rid)
		ray.exclude = ignored
	return space.intersect_ray(ray)
