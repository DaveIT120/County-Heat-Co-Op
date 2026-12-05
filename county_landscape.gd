extends Node3D

const HALF_WIDTH := 2048
const STEP := 32
const TILE := 256
const BLOCK := Vector2(96, 80)
const BLOCK_COUNT := Vector2i(8, 6)
const CITY_HALF := Vector2(BLOCK_COUNT) * BLOCK * 0.5
const HALF_ROAD := 6.0
const SIDEWALK := 3.0
const CLEARINGS := [Vector2.ZERO, Vector2(510, -620), Vector2(-810, 410), Vector2(1200, 980)]
var hills := FastNoiseLite.new()


func _ready() -> void:
	hills.seed = 4319
	hills.frequency = 0.0015
	hills.fractal_octaves = 3
	_build_ground()
	_build_city()
	_grow_woodland()


func _height(x: float, z: float) -> float:
	var distance_to_clearing := INF
	for clearing: Vector2 in CLEARINGS:
		distance_to_clearing = minf(distance_to_clearing, Vector2(x, z).distance_to(clearing))
	var outskirts := (Vector2(x, z).abs() - CITY_HALF).max(Vector2.ZERO).length()
	var height := (63.0 + 60.0 * hills.get_noise_2d(x, z)) * smoothstep(85.0, 450.0, distance_to_clearing)
	return height * smoothstep(2 * STEP, 240.0, outskirts)


func _build_ground() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := 2 * HALF_WIDTH / STEP + 1
	for row in stride:
		for col in stride:
			var x := col * STEP - HALF_WIDTH
			var z := row * STEP - HALF_WIDTH
			surface.add_vertex(Vector3(x, _height(x, z), z))
			if row + 1 < stride and col + 1 < stride:
				var i := row * stride + col
				for index in [i, i + 1, i + stride, i + 1, i + stride + 1, i + stride]:
					surface.add_index(index)
	surface.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = surface.commit()
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://county_ground.gdshader")
	grass.set_shader_parameter("city_half", CITY_HALF)
	grass.set_shader_parameter("block_size", BLOCK)
	grass.set_shader_parameter("half_road", HALF_ROAD)
	grass.set_shader_parameter("sidewalk", SIDEWALK)
	ground.material_override = grass
	add_child(ground)
	ground.create_trimesh_collision()


func _build_city() -> void:
	var lots := Node3D.new()
	lots.name = "BuildingLots"
	add_child(lots)
	var posts: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var lamp_body := StaticBody3D.new()
	lamp_body.name = "Streetlights"
	add_child(lamp_body)
	var pole := CylinderShape3D.new()
	pole.radius = 0.15
	pole.height = 6.0
	var lot_size := BLOCK - Vector2.ONE * (HALF_ROAD + SIDEWALK + 3.0) * 2.0
	for row in BLOCK_COUNT.y:
		for col in BLOCK_COUNT.x:
			var corner := Vector2(col, row) * BLOCK - CITY_HALF
			var center := corner + BLOCK * 0.5
			var lot := Marker3D.new()
			lot.name = "Lot_%02d_%02d" % [row + 1, col + 1]
			lot.position = Vector3(center.x, 0, center.y)
			lot.set_meta("footprint_metres", lot_size)
			lots.add_child(lot)
			for offset in [Vector2(8, 14), BLOCK - Vector2(8, 14)]:
				var point: Vector2 = corner + offset
				posts.append(Transform3D(Basis.IDENTITY, Vector3(point.x, 3.0, point.y)))
				var owner_id := lamp_body.create_shape_owner(lamp_body)
				lamp_body.shape_owner_set_transform(owner_id, posts.back())
				lamp_body.shape_owner_add_shape(owner_id, pole)
				lights.append(Transform3D(Basis.IDENTITY, Vector3(point.x, 6.05, point.y)))
	_batch(lamp_body, _tapered_mesh(0.15, 0.12, 6.0, Color("#455057")), posts)
	_batch(lamp_body, _tapered_mesh(0.65, 0.48, 0.28, Color("#ffe4ac")), lights)


# Sample the same two triangles as the collision mesh, including on steep hills.
func _ground_y(x: float, z: float) -> float:
	var x0 := floorf(x / STEP) * STEP
	var z0 := floorf(z / STEP) * STEP
	var u := (x - x0) / STEP
	var v := (z - z0) / STEP
	var east := _height(x0 + STEP, z0)
	var south := _height(x0, z0 + STEP)
	if u + v <= 1.0:
		return (1.0 - u - v) * _height(x0, z0) + u * east + v * south
	return (u + v - 1.0) * _height(x0 + STEP, z0 + STEP) + (1.0 - v) * east + (1.0 - u) * south


func _tapered_mesh(bottom: float, top: float, height: float, color: Color) -> CylinderMesh:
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
	var trunk := _tapered_mesh(0.38, 0.28, 4.0, Color("#6a4e38"))
	var branches := _tapered_mesh(2.6, 0, 6.8, Color("#315942"))
	var crown := _tapered_mesh(1.9, 0, 5.2, Color("#467451"))
	var bark_collision := CylinderShape3D.new()
	bark_collision.radius = 0.38
	bark_collision.height = 4.0
	for z in range(-HALF_WIDTH, HALF_WIDTH, TILE):
		for x in range(-HALF_WIDTH, HALF_WIDTH, TILE):
			var grove := StaticBody3D.new()
			grove.position = Vector3(x, 0, z)
			var stems: Array[Transform3D] = []
			var boughs: Array[Transform3D] = []
			var tops: Array[Transform3D] = []
			for attempt in 34:
				var point := Vector2(x + rng.randf_range(4, TILE - 4), z + rng.randf_range(4, TILE - 4))
				var trail_x := 42 * sin(point.y * 0.005) + 10 * sin(point.y * 0.019)
				if absf(point.x - trail_x) < 8 or _in_clearing(point):
					continue
				var s := rng.randf_range(0.78, 1.65)
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * s)
				var base := Vector3(point.x - x, _ground_y(point.x, point.y), point.y - z)
				var stem := Transform3D(basis, base + Vector3.UP * 1.95 * s)
				stems.append(stem)
				boughs.append(Transform3D(basis, base + Vector3.UP * 5.6 * s))
				tops.append(Transform3D(basis, base + Vector3.UP * 8.0 * s))
				var owner_id := grove.create_shape_owner(grove)
				grove.shape_owner_set_transform(owner_id, stem)
				grove.shape_owner_add_shape(owner_id, bark_collision)
			add_child(grove)
			_batch(grove, trunk, stems)
			_batch(grove, branches, boughs)
			_batch(grove, crown, tops)


func _in_clearing(point: Vector2) -> bool:
	if Rect2(-CITY_HALF, CITY_HALF * 2).grow(HALF_ROAD + SIDEWALK + 6.0).has_point(point):
		return true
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
	instance.visibility_range_end = 1450
	parent.add_child(instance)
