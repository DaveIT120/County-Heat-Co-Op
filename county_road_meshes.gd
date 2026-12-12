extends RefCounted

const Props := preload("res://prop_mesh.gd")
const ROAD_HEIGHT := 0.075
const PAINT_HEIGHT := ROAD_HEIGHT + 0.012
const WHITE := Color("#e9e6d9")
const YELLOW := Color("#eab746")

var _land: Node3D
var _roads: Node3D
var _tiles := {}
var _level_city: Rect2
var _marking_city: Rect2
var _asphalt := Props.material("#41484a", 0.0, 0.98)


func build(land: Node3D, roads: Node3D) -> void:
	_land = land
	_roads = roads
	_level_city = roads.CITY_BOUNDS.grow(15.0)
	_marking_city = roads.CITY_BOUNDS.grow(20.0)
	for route in roads.paved_routes:
		_pave(route.curve, route.radius, route.urban)
	for crossing in roads.crossings:
		_crossing(crossing)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.91
	var root := Node3D.new()
	root.name = "RoadGeometry"
	land.add_child(root)
	for tile in _tiles.values():
		_commit(root, tile.road, _asphalt, "Asphalt", true)
		_commit(root, tile.paint, paint, "Markings", false)


func _pave(curve: Curve2D, width: float, urban: bool) -> void:
	var length := curve.get_baked_length()
	var step := 2.0
	var distance := 0.0
	while distance < length - 0.01:
		var end := minf(distance + step, length)
		var a := curve.sample_baked(distance)
		var b := curve.sample_baked(end)
		var mid := (a + b) * 0.5
		var forward := a.direction_to(b)
		var normal_a := curve.sample_baked(maxf(0.0, distance - 1.0)).direction_to(curve.sample_baked(minf(length, distance + 1.0))).orthogonal() * -1.0
		var normal_b := curve.sample_baked(maxf(0.0, end - 1.0)).direction_to(curve.sample_baked(minf(length, end + 1.0))).orthogonal() * -1.0
		if not forward.is_zero_approx():
			var tile := _tile(mid)
			# Short cross-section intervals keep the asphalt on the terrain on sloped roads.
			var strips := ceili(width / 2.0)
			for i in range(-strips, strips):
				var low := width * float(i) / strips
				var high := width * float(i + 1) / strips
				_strip(tile.road, a, b, normal_a, normal_b, low, high, ROAD_HEIGHT)
			if not _near_crossing(mid) and not _on_bridge_ramp(mid, forward):
				if int(distance) % 12 < 4:
					_strip(tile.paint, a, b, normal_a, normal_b, -0.07, 0.07, PAINT_HEIGHT, YELLOW)
				if width >= 7.0 or not urban:
					for side in [-1, 1]:
						var edge := (width - 0.4) * float(side)
						_strip(tile.paint, a, b, normal_a, normal_b, edge - 0.06, edge + 0.06, PAINT_HEIGHT, WHITE)
		distance = end


func _near_crossing(at: Vector2) -> bool:
	if not _marking_city.has_point(at):
		return false
	var colour: Color = _roads.atlas.get_pixelv(Vector2i(at + Vector2.ONE * _roads.HALF).clamp(Vector2i.ZERO, _roads.atlas.get_size() - Vector2i.ONE))
	if colour.r > 0.9 and colour.b > 0.9:
		return true
	for centre: Vector2 in _roads.travel.intersections:
		if at.distance_squared_to(centre) < 18.0 * 18.0:
			return true
	return false


func _on_bridge_ramp(at: Vector2, forward: Vector2) -> bool:
	for span: Rect2 in _roads.SPANS:
		if span.has_point(at) and (absf(forward.x) > absf(forward.y)) == (span.size.x > span.size.y):
			return true
	return false


func _crossing(data: Dictionary) -> void:
	var centre: Vector2 = data.centre
	var axis: Vector2 = data.along
	for side in [-1, 1]:
		var outward := axis * float(side)
		var normal := (-outward).orthogonal() * -1.0
		var cross: Vector2 = centre + outward * float(data.offset)
		for index in range(-int(data.width) + 2, int(data.width) - 1, 2):
			_strip(_tile(cross).paint, cross + outward * 1.65, cross - outward * 1.65, normal, normal, index - 0.55, index + 0.55, PAINT_HEIGHT, WHITE)
		var stop := centre + outward * float(_roads.STOP_LINE_OFFSET)
		_strip(_tile(stop).paint, stop + outward * 0.23, stop - outward * 0.23, normal, normal, 0.14, float(data.width) - 0.25, PAINT_HEIGHT, WHITE)


func _tile(at: Vector2) -> Dictionary:
	var key := Vector2i((at / 128.0).floor())
	if not _tiles.has(key):
		var road := SurfaceTool.new()
		var paint := SurfaceTool.new()
		road.begin(Mesh.PRIMITIVE_TRIANGLES)
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tiles[key] = {"road": road, "paint": paint}
	return _tiles[key]


func _strip(surface: SurfaceTool, a: Vector2, b: Vector2, na: Vector2, nb: Vector2, low: float, high: float, height: float, color := Color.WHITE) -> void:
	var first := _point(a + na * low, height)
	var second := _point(b + nb * low, height)
	var third := _point(a + na * high, height)
	var fourth := _point(b + nb * high, height)
	surface.set_color(color)
	for point in [first, second, third, second, fourth, third]:
		surface.add_vertex(point)


func _point(at: Vector2, height: float) -> Vector3:
	var terrain: float = 0.0 if _level_city.has_point(at) else _land._ground_y(at.x, at.y)
	return Vector3(at.x, terrain + height, at.y)


func _commit(parent: Node3D, surface: SurfaceTool, material: Material, label: String, solid: bool) -> void:
	var arrays := surface.commit_to_arrays()
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return
	surface.generate_normals()
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance, true)
	if solid:
		instance.create_trimesh_collision()
