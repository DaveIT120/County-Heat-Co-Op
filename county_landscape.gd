extends Node3D

const HALF_WIDTH := 2048
const STEP := 32
const TILE := 256
const LEVEL_CENTER := Rect2(-705,-505,1410,1010)
const CLEARINGS := [Vector2.ZERO, Vector2(510, -620), Vector2(-810, 410), Vector2(1200, 980)]
var hills := FastNoiseLite.new()
var roads := preload("res://county_roads.gd").new()
var road_texture: ImageTexture
var map_relief: ImageTexture
var station: Node3D
var _fallen_saplings: Dictionary = {}
var _parking_cuts := {}
var _rail_tree_cells := {}


func _ready() -> void:
	hills.seed = 4319
	hills.frequency = 0.0015
	hills.fractal_octaves = 3
	roads.name = "CountyRoads"
	add_child(roads)
	roads.build()
	var city := preload("res://county_city.gd").new()
	city.name = "City"
	add_child(city)
	city.build(self, roads)
	var streets := preload("res://city_street_furniture.gd").new()
	streets.name = "StreetFurniture"
	add_child(streets)
	streets.build(roads)
	station = preload("res://county_station.gd").new()
	station.name = "Hauptbahnhof"
	add_child(station)
	station.build_hall(self)
	_build_ground()
	preload("res://county_road_meshes.gd").new().build(self, roads)
	_reserve_road_tunnel_verges()
	_grow_woodland()



func _reserve_road_tunnel_verges() -> void:
	for road in roads.paved_routes:
		if road.urban:
			continue
		var curve: Curve2D = road.curve
		var length := curve.get_baked_length()
		var start := curve.sample_baked(0)
		var end := curve.sample_baked(length)
		if maxf(absf(start.x),absf(start.y))>=2035:
			reserve_rail_verge(start,curve.sample_baked(64.0),float(road.radius)+4.0)
		if maxf(absf(end.x),absf(end.y))>=2035:
			reserve_rail_verge(end,curve.sample_baked(length-64.0),float(road.radius)+4.0)


func _height(x: float, z: float) -> float:
	var distance_to_clearing := INF
	for clearing: Vector2 in CLEARINGS:
		distance_to_clearing = minf(distance_to_clearing, Vector2(x, z).distance_to(clearing))
	var p := Vector2(x, z)
	var distance_to_grade := INF
	# A level town centre leaves walkable shop entrances on both sides of the trunk road.
	distance_to_grade = p.distance_to(p.clamp(roads.CITY_BOUNDS.position, roads.CITY_BOUNDS.end))
	for span: Rect2 in roads.SPANS:
		distance_to_grade = minf(distance_to_grade, p.distance_to(p.clamp(span.position, span.end)))
	for site: Rect2 in roads.SITES.values():
		distance_to_grade = minf(distance_to_grade, p.distance_to(p.clamp(site.position, site.end)))
	return (63.0 + 60.0 * hills.get_noise_2d(x, z)) * smoothstep(85.0, 450.0, distance_to_clearing) * smoothstep(48, 350, distance_to_grade)


func _build_ground() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := 2 * HALF_WIDTH / STEP + 1
	var vertices := PackedVector3Array()
	for row in stride:
		for col in stride:
			var x := col * STEP - HALF_WIDTH
			var z := row * STEP - HALF_WIDTH
			var point := Vector3(x,_height(x,z),z)
			vertices.append(point)
			surface.add_vertex(point)
	var next := vertices.size()
	for row in stride-1:
		for col in stride-1:
			var i := row * stride + col
			var cuts: Array = _parking_cuts.get(Vector2i(col,row),[])
			var index_order := [i,i+1,i+stride,i+1,i+stride+1,i+stride]
			if cuts.is_empty():
				for index in index_order:
					surface.add_index(index)
				continue
			for triangle in [0,3]:
				var polygon := PackedVector3Array()
				for offset in 3:
					polygon.append(vertices[index_order[triangle+offset]])
				for piece in _cut_terrain(polygon,cuts):
					for vertex in piece:
						surface.add_vertex(vertex)
					for j in range(1,piece.size()-1):
						surface.add_index(next)
						surface.add_index(next+j)
						surface.add_index(next+j+1)
					next += piece.size()
	surface.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = surface.commit()
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://county_ground.gdshader")
	road_texture = ImageTexture.create_from_image(roads.atlas)
	var relief := Image.create(256,256,false,Image.FORMAT_R8)
	for z in relief.get_height():
		for x in relief.get_width():
			var altitude := _height(x*16.0 - HALF_WIDTH, z*16.0 - HALF_WIDTH)
			relief.set_pixel(x,z,Color(clampf(altitude / 115.0,0.0,1.0),0,0))
	map_relief = ImageTexture.create_from_image(relief)
	grass.set_shader_parameter("road_atlas", road_texture)
	ground.material_override = grass
	add_child(ground)
	ground.create_trimesh_collision()


func register_parking_cut(pose: Transform3D, opening: Rect2) -> void:
	var along := Vector2(pose.basis.x.x,pose.basis.x.z)
	var depth := Vector2(pose.basis.z.x,pose.basis.z.z)
	var origin := Vector2(pose.origin.x,pose.origin.z)
	var x := origin.dot(along)
	var z := origin.dot(depth)
	var cut := PackedVector3Array([
		Vector3(along.x,along.y,x+opening.end.x),Vector3(-along.x,-along.y,-x-opening.position.x),
		Vector3(depth.x,depth.y,z+opening.end.y),Vector3(-depth.x,-depth.y,-z-opening.position.y)])
	var minimum := Vector2(INF,INF)
	var maximum := Vector2(-INF,-INF)
	for corner in [opening.position,opening.end,Vector2(opening.position.x,opening.end.y),Vector2(opening.end.x,opening.position.y)]:
		var point: Vector2 = origin+along*corner.x+depth*corner.y
		minimum = minimum.min(point)
		maximum = maximum.max(point)
	var low := Vector2i(((minimum+Vector2.ONE*HALF_WIDTH)/STEP).floor())
	var high := Vector2i(((maximum+Vector2.ONE*HALF_WIDTH)/STEP).floor())
	for row in range(low.y,high.y+1):
		for col in range(low.x,high.x+1):
			var cell := Vector2i(col,row)
			if not _parking_cuts.has(cell):
				_parking_cuts[cell] = []
			_parking_cuts[cell].append(cut)



func reserve_rail_verge(from: Vector2, to: Vector2, radius: float) -> void:
	var bounds := Rect2(from.min(to),from.max(to)-from.min(to)).grow(radius)
	var low := Vector2i((bounds.position/STEP).floor())
	var high := Vector2i((bounds.end/STEP).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			if not _rail_tree_cells.has(cell):
				_rail_tree_cells[cell] = []
			_rail_tree_cells[cell].append([from,to,radius*radius])


func _blocks_woodland(point: Vector2) -> bool:
	var cell := Vector2i((point/STEP).floor())
	for verge in _rail_tree_cells.get(cell,[]):
		var nearest := Geometry2D.get_closest_point_to_segment(point,verge[0],verge[1])
		if nearest.distance_squared_to(point)<float(verge[2]):
			return true
	return false


func _cut_terrain(triangle: PackedVector3Array, cuts: Array) -> Array[PackedVector3Array]:
	var pieces: Array[PackedVector3Array] = [triangle]
	for cut in cuts:
		var kept: Array[PackedVector3Array] = []
		for piece in pieces:
			var inside := piece
			for plane in cut:
				var outside := _halfplane(inside,-plane)
				if outside.size() >= 3:
					kept.append(outside)
				inside = _halfplane(inside,plane)
				if inside.size() < 3:
					break
		pieces = kept
		if pieces.is_empty():
			break
	return pieces


func _halfplane(points: PackedVector3Array, plane: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var previous := points[-1]
	var previous_distance := plane.x*previous.x+plane.y*previous.z-plane.z
	for point in points:
		var distance := plane.x*point.x+plane.y*point.z-plane.z
		if (previous_distance < 0.0) != (distance < 0.0):
			var boundary := previous.lerp(point,previous_distance/(previous_distance-distance))
			if result.is_empty() or boundary.distance_squared_to(result[-1]) > 0.0000001:
				result.append(boundary)
		if distance <= 0.0 and (result.is_empty() or point.distance_squared_to(result[-1]) > 0.0000001):
			result.append(point)
		previous = point
		previous_distance = distance
	if result.size() >= 2 and result[0].distance_squared_to(result[-1]) < 0.0000001:
		result.remove_at(result.size()-1)
	return result


# Sample the same two triangles as the collision mesh, including on steep hills.
func _ground_y(x: float, z: float) -> float:
	if LEVEL_CENTER.has_point(Vector2(x,z)):
		return 0.0
	var x0 := floorf(x / STEP) * STEP
	var z0 := floorf(z / STEP) * STEP
	var u := (x - x0) / STEP
	var v := (z - z0) / STEP
	var east := _height(x0 + STEP, z0)
	var south := _height(x0, z0 + STEP)
	if u + v <= 1.0:
		return (1.0 - u - v) * _height(x0, z0) + u * east + v * south
	return (u + v - 1.0) * _height(x0 + STEP, z0 + STEP) + (1.0 - v) * east + (1.0 - u) * south


func _tree_part(bottom: float, top: float, height: float, color: Color) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 0
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	return mesh


func _grow_woodland() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81973
	var trunk := _tree_part(0.38, 0.28, 4.0, Color("#6a4e38"))
	var branches := _tree_part(2.6, 0, 6.8, Color("#315942"))
	var crown := _tree_part(1.9, 0, 5.2, Color("#467451"))
	var bark_collision := CylinderShape3D.new()
	bark_collision.radius = 0.38
	bark_collision.height = 4.0
	for z in range(-HALF_WIDTH, HALF_WIDTH, TILE):
		for x in range(-HALF_WIDTH, HALF_WIDTH, TILE):
			var grove := StaticBody3D.new()
			grove.name = "Grove_%d_%d" % [x, z]
			grove.position = Vector3(x, 0, z)
			var stems: Array[Transform3D] = []
			var boughs: Array[Transform3D] = []
			var tops: Array[Transform3D] = []
			var saplings := StaticBody3D.new()
			saplings.name = "Saplings"
			saplings.set_meta("saplings", true)
			var sapling_poses: Array[Array] = []
			for attempt in 34:
				var point := Vector2(x + rng.randf_range(4, TILE - 4), z + rng.randf_range(4, TILE - 4))
				var trail_x := 42 * sin(point.y * 0.005) + 10 * sin(point.y * 0.019)
				if absf(point.x - trail_x) < 8 or _in_clearing(point) or roads.reserved(point) or station.reserves_landscape(point) or _blocks_woodland(point):
					continue
				var s := rng.randf_range(0.78, 1.65)
				var small := s < 1.02
				if small:
					s *= 0.45
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * s)
				var base := Vector3(point.x - x, _ground_y(point.x, point.y), point.y - z)
				var stem := Transform3D(basis, base + Vector3.UP * 1.95 * s)
				var bough := Transform3D(basis, base + Vector3.UP * 5.6 * s)
				var top := Transform3D(basis, base + Vector3.UP * 8.0 * s)
				if small:
					var owner_id := saplings.create_shape_owner(saplings)
					saplings.shape_owner_set_transform(owner_id, stem)
					saplings.shape_owner_add_shape(owner_id, bark_collision)
					sapling_poses.append([base, stem, bough, top])
					continue
				stems.append(stem)
				boughs.append(bough)
				tops.append(top)
				var owner_id := grove.create_shape_owner(grove)
				grove.shape_owner_set_transform(owner_id, stem)
				grove.shape_owner_add_shape(owner_id, bark_collision)
			add_child(grove)
			_batch(grove, trunk, stems)
			_batch(grove, branches, boughs)
			_batch(grove, crown, tops)
			if sapling_poses.is_empty():
				saplings.free()
				continue
			grove.add_child(saplings)
			saplings.set_meta("poses", sapling_poses)
			for index in range(3):
				var transforms: Array[Transform3D] = []
				for poses in sapling_poses:
					transforms.append(poses[index + 1])
				_batch(saplings, [trunk, branches, crown][index], transforms)


func fell_sapling(path: NodePath, owner_id: int, direction: Vector3, animated := true) -> bool:
	var key := "%s:%d" % [path, owner_id]
	if _fallen_saplings.has(key):
		return false
	var body := get_node_or_null(path) as StaticBody3D
	if body == null or not body.has_meta("saplings"):
		return false
	var poses: Array = body.get_meta("poses")
	if owner_id < 0 or owner_id >= poses.size():
		return false
	var axis := Vector3.UP.cross(direction).normalized()
	var tween: Tween
	body.call_deferred("shape_owner_set_disabled", owner_id, true)
	if animated:
		tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_method(_tilt_sapling.bind(body, owner_id, axis), 0.0, deg_to_rad(83.0), 0.44)
	else:
		_tilt_sapling(deg_to_rad(83.0), body, owner_id, axis)
	_fallen_saplings[key] = {"path": path, "owner": owner_id, "direction": direction, "tween": tween}
	return true


func _tilt_sapling(angle: float, body: StaticBody3D, index: int, axis: Vector3) -> void:
	var poses: Array = body.get_meta("poses")[index]
	var base: Vector3 = poses[0]
	var turn := Basis(axis, angle)
	for part in range(3):
		var mesh := body.get_child(part) as MultiMeshInstance3D
		var original: Transform3D = poses[part + 1]
		mesh.multimesh.set_instance_transform(index, Transform3D(turn * original.basis, base + turn * (original.origin - base)))


func fallen_saplings() -> Array:
	return _fallen_saplings.values()


func reset_saplings() -> void:
	for record in _fallen_saplings.values():
		if record.tween != null:
			record.tween.kill()
		var body := get_node(record.path) as StaticBody3D
		body.call_deferred("shape_owner_set_disabled", record.owner, false)
		_tilt_sapling(0.0, body, record.owner, Vector3.RIGHT)
	_fallen_saplings.clear()


func _in_clearing(point: Vector2) -> bool:
	for clearing: Vector2 in CLEARINGS:
		if point.distance_to(clearing) < (20.0 if clearing == Vector2.ZERO else 78.0):
			return true
	return false


func _batch(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.visibility_range_end = 1100
	parent.add_child(instance)
