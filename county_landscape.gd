extends Node3D

const HALF_WIDTH := 2048
const Airbase := preload("res://county_military_base.gd")
const Plots := preload("res://plots.gd")
const HEIST_LAYOUT := "res://heist_central/central_layout.gd"
var heist_layout: Script
const STEP := 32
const TILE := 256
const LEVEL_CENTER := Rect2(-705,-505,1410,1010)
const CLEARINGS := [Vector2.ZERO, Vector2(510, -620), Vector2(-810, 410), Vector2(1200, 980)]
const Field := preload("res://field_site.gd")
## Schießstand samt Rand für Baumkronen.
const RANGE := Rect2(Field.RANGE_CENTER.x-Field.RANGE_SIZE.x*0.5-4.0,Field.RANGE_CENTER.y-Field.RANGE_SIZE.y*0.5-4.0,Field.RANGE_SIZE.x+8.0,Field.RANGE_SIZE.y+8.0)
var hills := FastNoiseLite.new()
var roads := preload("res://county_roads.gd").new()
var road_texture: ImageTexture
var map_relief: ImageTexture
var station: Node3D
var _fallen_saplings: Dictionary = {}
var _parking_cuts := {}
var _rail_tree_cells := {}
const ROAD_GRADE := 0.145
const GRADE_CELL := 96.0
const GRADE_BLEND := 54.0
var _grade_cells := {}
var _height_cache := {}
var _grade_weights := {}


func _ready() -> void:
	hills.seed = 4319
	hills.frequency = 0.0015
	hills.fractal_octaves = 3
	roads.name = "CountyRoads"
	add_child(roads)
	if ResourceLoader.exists(HEIST_LAYOUT):
		heist_layout = load(HEIST_LAYOUT)
	roads.build(heist_layout)
	_shape_terrain()
	var city := preload("res://county_city.gd").new()
	city.name = "City"
	add_child(city)
	city.build(self, roads)
	# Die alten Häuser suchten ihren Platz auf dem alten Gelände, damit kein Spielstand sein Haus verliert.
	_kuro_flat = true
	var before := city.stash_sites.map(func(site): return _ground_y(site.position.x,site.position.z))
	_shape_terrain()
	for i in city.stash_sites.size():
		_settle(city.stash_sites[i],before[i])
	roads.stamp_towns()
	city.build_kurogane(roads)
	var streets := preload("res://city_street_furniture.gd").new()
	streets.name = "StreetFurniture"
	add_child(streets)
	streets.build(roads)
	station = preload("res://county_station.gd").new()
	station.name = "Hauptbahnhof"
	add_child(station)
	station.build_hall(self)
	if heist_layout:
		register_parking_cut(Transform3D.IDENTITY,heist_layout.BUILDING.grow(-0.02))
		register_parking_cut(Transform3D.IDENTITY,heist_layout.DRAIN_ENTRANCE)
	# The concrete slab supplies the surface and collision inside the fence.
	register_parking_cut(Transform3D.IDENTITY, Airbase.SITE)
	# Grundstücke bringen ihren eigenen Boden mit, der sich ausheben lässt.
	Plots.cut_terrain(self)

	_build_ground()
	preload("res://county_road_meshes.gd").new().build(self, roads)
	_reserve_road_tunnel_verges()
	_grow_woodland()



var _kuro_flat := false


## Liegt ein Lagerhaus jetzt an einem Hang, den die Stadt flacher gemacht hat, rückt es mit seinem Vorplatz hinterher.
func _settle(site: Node3D, before: float) -> void:
	var pad: Vector3 = site.get_meta("stash_pad")
	var ground := _ground_y(site.position.x,site.position.z)
	if absf(ground-before)<0.6:
		return
	var face := site.global_basis.z
	var foot := Vector2(site.position.x+face.x*42.0,site.position.z+face.z*42.0)
	var level := _ground_y(foot.x,foot.y)
	site.position.y = level+pad.z
	site.set_meta("stash_pad",Vector3(level+pad.z,pad.y,pad.z))
	for at: Vector2 in _height_cache:
		var far := at.distance_to(Vector2(site.position.x,site.position.z))
		if far<120.0:
			_height_cache[at] = lerpf(level,_height_cache[at],smoothstep(62.0,120.0,far))


func _shape_terrain() -> void:
	_grade_cells.clear()
	_height_cache.clear()
	_grade_weights.clear()
	_build_road_grades()
	_limit_road_terrain()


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


func _build_road_grades() -> void:
	for route in roads.paved_routes:
		if route.urban:
			continue
		var curve: Curve2D = route.curve
		var count := maxi(2,ceili(curve.get_baked_length()/12.0))
		var spacing := curve.get_baked_length()/count
		var points := PackedVector2Array()
		var natural := PackedFloat32Array()
		for i in range(count+1):
			var at := curve.sample_baked(i*spacing)
			points.append(at)
			natural.append(_natural_height(at.x,at.y))
		var levels := PackedFloat32Array()
		for i in points.size():
			var height_sum := 0.0
			var weight_sum := 0.0
			for j in range(maxi(0,i-4),mini(i+5,points.size())):
				var weight := 5.0-absf(i-j)
				height_sum += natural[j]*weight
				weight_sum += weight
			levels.append(minf(natural[i]+1.8,height_sum/weight_sum) if natural[i]>0.05 else natural[i])
		var max_rise := spacing*ROAD_GRADE
		for i in range(1,levels.size()):
			levels[i] = minf(levels[i],levels[i-1]+max_rise)
		for i in range(levels.size()-2,-1,-1):
			levels[i] = minf(levels[i],levels[i+1]+max_rise)
		var width: float = float(route.radius)+STEP*1.35
		var pad := Vector2.ONE*(width+GRADE_BLEND)
		for i in count:
			var a := points[i]
			var b := points[i+1]
			var low := Vector2i(((a.min(b)-pad)/GRADE_CELL).floor())
			var high := Vector2i(((a.max(b)+pad)/GRADE_CELL).floor())
			var section := [a,b,levels[i],levels[i+1],width]
			for z in range(low.y,high.y+1):
				for x in range(low.x,high.x+1):
					var cell := Vector2i(x,z)
					if not _grade_cells.has(cell):
						_grade_cells[cell] = []
					_grade_cells[cell].append(section)


func _limit_road_terrain() -> void:
	var size := floori(2.0*HALF_WIDTH/STEP)+1
	for z in size:
		for x in size:
			_height(x*STEP-HALF_WIDTH,z*STEP-HALF_WIDTH)
	var toward := [Vector2(-STEP,0),Vector2(0,-STEP),Vector2(-STEP,-STEP),Vector2(STEP,-STEP)]
	# Compare the same grid vertices that the terrain collision triangles use.
	for pass_number in 6:
		var direction := 1 if pass_number%2==0 else -1
		var first := 0 if direction>0 else size-1
		var end := size if direction>0 else -1
		for z in range(first,end,direction):
			for x in range(first,end,direction):
				var at := Vector2(x*STEP-HALF_WIDTH,z*STEP-HALF_WIDTH)
				if not _grade_weights.has(at):
					continue
				for offset in toward:
					var neighbor: Vector2 = at+offset*direction
					if not _grade_weights.has(neighbor):
						continue
					var weight := minf(_grade_weights[at],_grade_weights[neighbor])
					var max_rise: float = lerpf(0.52,ROAD_GRADE,weight)*offset.length()
					_height_cache[at] = minf(_height_cache[at],_height_cache[neighbor]+max_rise)


func _height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	if Airbase.SITE.grow(35).has_point(p):
		return Airbase.FLOOR
	if heist_layout and heist_layout.SITE.grow(30).has_point(p):
		return heist_layout.FLOOR
	if _height_cache.has(p):
		return _height_cache[p]
	var height := _natural_height(x,z)
	var closest := INF
	var grade := height
	var width := 0.0
	for section in _grade_cells.get(Vector2i((p/GRADE_CELL).floor()),[]):
		var a: Vector2 = section[0]
		var b: Vector2 = section[1]
		var point := Geometry2D.get_closest_point_to_segment(p,a,b)
		var distance := p.distance_squared_to(point)
		if distance<closest:
			closest = distance
			grade = lerpf(section[2],section[3],a.distance_to(point)/maxf(0.01,a.distance_to(b)))
			width = section[4]
	var weight := 1.0-smoothstep(width,width+GRADE_BLEND,sqrt(closest))
	if weight>0.0:
		_grade_weights[p] = weight
		if height>0.01:
			height = lerpf(height,grade,weight)
	_height_cache[p] = height
	return height


func _natural_height(x: float, z: float) -> float:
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
	var height := (63.0+60.0*hills.get_noise_2d(x,z))*smoothstep(85.0,450.0,distance_to_clearing)*smoothstep(48,350,distance_to_grade)*(smoothstep(62,140,roads.town_gap(p)) if _kuro_flat else 1.0)
	var pad := Airbase.SITE.grow(35)
	var from_pad := p.distance_to(p.clamp(pad.position,pad.end))
	height = lerpf(Airbase.FLOOR,height,smoothstep(0.0,105.0,from_pad))
	if heist_layout:
		var yard: Rect2 = heist_layout.SITE.grow(30)
		var distance := p.distance_to(p.clamp(yard.position,yard.end))
		height = lerpf(heist_layout.FLOOR,height,smoothstep(0.0,90.0,distance))
		var hill_distance := p.distance_to(heist_layout.HILL)
		height += maxf(0.0,heist_layout.FLOOR+21.0-height)*(1.0-smoothstep(0.0,45.0,hill_distance))
	return height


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
			var altitude := _ground_y(x*16.0 - HALF_WIDTH, z*16.0 - HALF_WIDTH)
			relief.set_pixel(x,z,Color(clampf(altitude / 115.0,0.0,1.0),0,0))
	map_relief = ImageTexture.create_from_image(relief)
	grass.set_shader_parameter("road_atlas", road_texture)
	preload("res://city_infill.gd").pave(grass)
	if heist_layout:
		var yard: Rect2 = heist_layout.SITE
		grass.set_shader_parameter("mown_bounds",Vector4(yard.position.x,yard.position.y,yard.end.x,yard.end.y))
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
	# Die flache Stadtmitte gilt nicht am Rand des Uhrwerk-Geländes: dort hebt das Plateau das
	# Gelände (siehe _height) – sonst lägen Straßenbelag, Karte und Van unter dem sichtbaren Boden.
	if _kuro_flat and roads.town_gap(Vector2(x,z))<15.0:
		return 0.0
	if LEVEL_CENTER.has_point(Vector2(x,z)) and not (heist_layout and heist_layout.SITE.grow(125).has_point(Vector2(x,z))):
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


## Setzt die Baumteile (Mesh, Höhe) zu einem Mesh mit einer Oberfläche zusammen; die Farben stehen
## in den Vertices.
func _tree_mesh(parts: Array) -> ArrayMesh:
	var result := SurfaceTool.new()
	result.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var piece: CylinderMesh = part[0]
		var arrays := piece.get_mesh_arrays()
		result.set_color((piece.material as StandardMaterial3D).albedo_color)
		for index in arrays[Mesh.ARRAY_INDEX]:
			result.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
			result.add_vertex(arrays[Mesh.ARRAY_VERTEX][index] + Vector3.UP * float(part[1]))
	result.index()
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.vertex_color_is_srgb = true
	result.set_material(surface)
	return result.commit()


func _grow_woodland() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81973
	var trunk := _tree_part(0.38, 0.28, 4.0, Color("#6a4e38"))
	var branches := _tree_part(2.6, 0, 6.8, Color("#315942"))
	var crown := _tree_part(1.9, 0, 5.2, Color("#467451"))
	# Stamm, Äste und Krone sind ein Mesh mit Vertexfarben: ein Draw Call je Hain statt drei.
	var tree := _tree_mesh([[trunk,1.95],[branches,5.6],[crown,8.0]])
	var bark_collision := CylinderShape3D.new()
	bark_collision.radius = 0.38
	bark_collision.height = 4.0
	for z in range(-HALF_WIDTH, HALF_WIDTH, TILE):
		for x in range(-HALF_WIDTH, HALF_WIDTH, TILE):
			var grove := StaticBody3D.new()
			grove.name = "Grove_%d_%d" % [x, z]
			grove.position = Vector3(x, 0, z)
			var bases: Array[Transform3D] = []
			var saplings := StaticBody3D.new()
			saplings.name = "Saplings"
			saplings.set_meta("saplings", true)
			var sapling_poses: Array[Transform3D] = []
			for attempt in 34:
				var point := Vector2(x + rng.randf_range(4, TILE - 4), z + rng.randf_range(4, TILE - 4))
				var trail_x := 42 * sin(point.y * 0.005) + 10 * sin(point.y * 0.019)
				if absf(point.x - trail_x) < 8 or _in_clearing(point) or roads.reserved(point) or station.reserves_landscape(point) or Airbase.SITE.grow(8).has_point(point) or RANGE.has_point(point) or _blocks_woodland(point):
					continue
				if heist_layout and heist_layout.SITE.grow(8).has_point(point):
					continue
				var s := rng.randf_range(0.78, 1.65)
				var small := s < 1.02
				if small:
					s *= 0.45
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * s)
				var base := Vector3(point.x - x, _ground_y(point.x, point.y), point.y - z)
				var stem := Transform3D(basis, base + Vector3.UP * 1.95 * s)
				if Plots.reserved(point):
					continue
				if small:
					var owner_id := saplings.create_shape_owner(saplings)
					saplings.shape_owner_set_transform(owner_id, stem)
					saplings.shape_owner_add_shape(owner_id, bark_collision)
					sapling_poses.append(Transform3D(basis, base))
					continue
				bases.append(Transform3D(basis, base))
				var owner_id := grove.create_shape_owner(grove)
				grove.shape_owner_set_transform(owner_id, stem)
				grove.shape_owner_add_shape(owner_id, bark_collision)
			add_child(grove)
			_batch(grove, tree, bases)
			if sapling_poses.is_empty():
				saplings.free()
				continue
			grove.add_child(saplings)
			saplings.set_meta("poses", sapling_poses)
			_batch(saplings, tree, sapling_poses)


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
	var original: Transform3D = body.get_meta("poses")[index]
	var mesh := body.get_child(0) as MultiMeshInstance3D
	mesh.multimesh.set_instance_transform(index, Transform3D(Basis(axis, angle) * original.basis, original.origin))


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
