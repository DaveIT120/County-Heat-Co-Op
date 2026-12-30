extends RefCounted

const Props := preload("res://prop_mesh.gd")
const ROAD_HEIGHT := 0.075
const WALK_HEIGHT := 0.225
const WALK_WIDTH := 2.65
const CURB_BEVEL := 0.62
const PAINT_HEIGHT := ROAD_HEIGHT + 0.012
const WHITE := Color("#e9e6d9")
const YELLOW := Color("#eab746")

var _land: Node3D
var _roads: Node3D
var _tiles := {}
var _bus_cells := {}
var _street_cells := {}
var _crossing_cells := {}
var _junction_cells := {}
## Dieses Straßenstück liegt ganz in der Stadt, also auf Höhe null (spart die Prüfung je Punkt).
var _inside := false
var _asphalt := Props.material("#41484a", 0.0, 0.98)
var _gravel := Props.material("#8a826f",0.0,0.98)
var _walk_surface: StandardMaterial3D


func build(land: Node3D, roads: Node3D) -> void:
	_land = land
	_roads = roads
	_walk_surface = _asphalt.duplicate()
	_walk_surface.albedo_color = Color("#89877e")
	_index_street_edges()
	for centre: Vector2 in roads.travel.intersections:
		_index(_junction_cells,centre,centre,18.0,centre)
	for crossing in roads.crossings:
		for side in [-1,1]:
			var at: Vector2 = crossing.centre+crossing.along*float(crossing.offset)*side
			var normal: Vector2 = crossing.along.orthogonal()
			for edge in [-1.0,1.0]:
				var curb := at+normal*float(crossing.width)*float(edge)
				_index(_crossing_cells,curb,curb,5.6,curb)
	for bay in roads.bus_bays.values():
		var origin: Vector2i = Vector2i((bay.center/64.0).floor())
		for x in range(origin.x-1,origin.x+2):
			for z in range(origin.y-1,origin.y+2):
				var cell := Vector2i(x,z)
				if not _bus_cells.has(cell):
					_bus_cells[cell] = []
				_bus_cells[cell].append(bay)
		_bus_bay(bay)
	for i in roads.paved_routes.size():
		var route: Dictionary = roads.paved_routes[i]
		_pave(route.curve,route.radius,route.urban,float(i%40)*0.00072,route.get("gravel",false))
	for crossing in roads.crossings:
		_crossing(crossing)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.91
	var root := Node3D.new()
	root.name = "RoadGeometry"
	land.add_child(root)
	# Asphalt follows the terrain collider. A second mesh here creates overlapping contact surfaces.
	for tile in _tiles.values():
		_commit(root, tile.road, _asphalt, "Asphalt")
		if tile.has("gravel"):
			_commit(root,tile.gravel,_gravel,"Gravel")
		_commit(root, tile.paint, paint, "Markings")
		_commit(root, tile.walk, _walk_surface, "CountySidewalk")
		_commit_pavement(root,tile.walk_collision)
	# Je 256 m ein Mesh pro Material statt drei Meshes je 128-m-Kachel (Aussehen unverändert).
	preload("res://static_merge.gd").merge(root,[],256.0)


func _bus_bay(bay: Dictionary) -> void:
	var center: Vector2 = bay.center
	var axis: Vector2 = bay.axis
	var normal: Vector2 = bay.right
	var width: float = bay.width
	var edge: float = bay.edge
	var tile := _tile(center)
	for i in range(-24,24):
		var a := center+axis*float(i)
		var b := a+axis
		var outer_a := lerpf(edge,width,clampf((absf(i)-11.0)/13.0,0.0,1.0))
		var outer_b := lerpf(edge,width,clampf((absf(i+1)-11.0)/13.0,0.0,1.0))
		var low := width-1.10
		for strip in 6:
			var start := float(strip)/6.0
			var end := float(strip+1)/6.0
			_quad_strip(tile.road,a+normal*lerpf(low,outer_a,start),b+normal*lerpf(low,outer_b,start),
				a+normal*lerpf(low,outer_a,end),b+normal*lerpf(low,outer_b,end),ROAD_HEIGHT+0.004)
		var curb_a := a+normal*outer_a
		var curb_b := b+normal*outer_b
		_walk_box(tile,curb_a,curb_b,curb_a+normal*WALK_WIDTH,curb_b+normal*WALK_WIDTH,
			WALK_HEIGHT+0.014,WALK_HEIGHT+0.014)


func _quad_strip(surface: SurfaceTool,a: Vector2,b: Vector2,c: Vector2,d: Vector2,lift: float) -> void:
	surface.set_color(WHITE)
	for point in [a,b,c,b,d,c]:
		surface.add_vertex(_point(point,lift))


func _pave(curve: Curve2D, width: float, urban: bool, walk_offset: float, gravel: bool) -> void:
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
			_inside = _roads.in_city(mid,-14.0)
			if gravel and not tile.has("gravel"):
				tile.gravel = SurfaceTool.new()
				tile.gravel.begin(Mesh.PRIMITIVE_TRIANGLES)
			var surface: SurfaceTool = tile.gravel if gravel else tile.road
			# Short cross-section intervals keep the asphalt on the terrain on sloped roads.
			# In der Stadt ist alles eben, da genügt ein Streifen je Fahrbahnhälfte.
			var strips := 1 if _inside else ceili(width / 2.0)
			for i in range(-strips, strips):
				var low := width * float(i) / strips
				var high := width * float(i + 1) / strips
				_strip(surface,a,b,normal_a,normal_b,low,high,ROAD_HEIGHT-(0.008 if gravel else 0.0))
			var bridge := _on_bridge_ramp(mid,forward)
			if not bridge and (urban or _roads.in_city(mid,20.0) or _settlement_pavement(mid)):
				for side in [-1.0,1.0]:
					_pave_sidewalk(tile,curve.get_instance_id(),a,b,normal_a*float(side),normal_b*float(side),width,walk_offset)

			if not gravel and not _near_crossing(mid) and not bridge:
				if int(distance) % 12 < 4:
					_strip(tile.paint, a, b, normal_a, normal_b, -0.07, 0.07, PAINT_HEIGHT, YELLOW)
				if width >= 7.0 or not urban:
					for side in [-1, 1]:
						var edge := (width - 0.4) * float(side)
						_strip(tile.paint, a, b, normal_a, normal_b, edge - 0.06, edge + 0.06, PAINT_HEIGHT, WHITE)
		distance = end
	_inside = false


func _index_street_edges() -> void:
	for route in _roads.paved_routes:
		var curve: Curve2D = route.curve
		var points := curve.get_baked_points()
		var width: float = route.radius
		var id := curve.get_instance_id()
		for i in range(0,points.size()-1,2):
			var a := points[i]
			var b := points[mini(i+2,points.size()-1)]
			_index(_street_cells,a,b,width+0.12,[id,a,b,width])


func _index(cells: Dictionary,a: Vector2,b: Vector2,padding: float,value: Variant) -> void:
	var low := Vector2i(((a.min(b)-Vector2.ONE*padding)/24.0).floor())
	var high := Vector2i(((a.max(b)+Vector2.ONE*padding)/24.0).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(value)


func _walk_open(at: Vector2,route_id: int) -> bool:
	if _land.station.blocks_surface(at):
		return false
	for edge in _street_cells.get(Vector2i((at/24.0).floor()),[]):
		if edge[0]!=route_id:
			var nearest := Geometry2D.get_closest_point_to_segment(at,edge[1],edge[2])
			if nearest.distance_squared_to(at)<pow(float(edge[3])+0.07,2.0):
				return false
	return true


func _crossing_lift(at: Vector2) -> float:
	var lift := WALK_HEIGHT
	for crossing: Vector2 in _crossing_cells.get(Vector2i((at/24.0).floor()),[]):
		lift = minf(lift,lerpf(ROAD_HEIGHT+0.018,WALK_HEIGHT,smoothstep(1.7,5.5,at.distance_to(crossing))))
	return lift


func _walk_layer(at: Vector2,offset: float) -> float:
	var lift := _crossing_lift(at)
	var above_road := ROAD_HEIGHT+0.009
	return lift-offset*clampf((lift-above_road)/(WALK_HEIGHT-above_road),0.25,1.0)


func _pave_sidewalk(tile: Dictionary,route_id: int,a: Vector2,b: Vector2,na: Vector2,nb: Vector2,width: float,walk_offset: float) -> void:
	var inner_a := a+na*(width-0.045)
	var inner_b := b+nb*(width-0.045)
	var outer_a := a+na*(width+WALK_WIDTH)
	var outer_b := b+nb*(width+WALK_WIDTH)
	var curb := (inner_a+inner_b)*0.5
	if _pullout_at(curb) or not _walk_open(curb+(na+nb)*0.20,route_id):
		return
	if not _walk_open((outer_a+outer_b)*0.5,route_id):
		return
	_walk_box(tile,inner_a,inner_b,outer_a,outer_b,_walk_layer(inner_a,walk_offset),_walk_layer(inner_b,walk_offset))


func _walk_box(tile: Dictionary,a: Vector2,b: Vector2,c: Vector2,d: Vector2,first_height: float,last_height: float) -> void:
	var inside_a := _point(a,first_height)
	var inside_b := _point(b,last_height)
	var outside_a := _point(c,first_height)
	var outside_b := _point(d,last_height)
	var drop := Vector3.DOWN*0.25
	var mid_a := _point(a.lerp(c,0.5),first_height)
	var mid_b := _point(b.lerp(d,0.5),last_height)
	var shell := [inside_a,inside_b,mid_a,inside_b,mid_b,mid_a,mid_a,mid_b,outside_a,mid_b,outside_b,outside_a,
		inside_a+drop,inside_b+drop,inside_a,inside_b+drop,inside_b,inside_a,
		outside_a,outside_b,outside_a+drop,outside_b,outside_b+drop,outside_a+drop]
	if (b-a).cross(c-a)<0.0:
		shell.reverse()
	var surface: SurfaceTool = tile.walk
	surface.set_color(WHITE)
	for vertex in shell:
		surface.add_vertex(vertex)
	# Keep the squared-off curb visible and give the collision surface an approach from either side.
	var inner_a := _point(a,minf(first_height,ROAD_HEIGHT-0.007))
	var inner_b := _point(b,minf(last_height,ROAD_HEIGHT-0.007))
	var cut_a := a.move_toward(c,CURB_BEVEL)
	var cut_b := b.move_toward(d,CURB_BEVEL)
	var far_a := c.move_toward(a,CURB_BEVEL)
	var far_b := d.move_toward(b,CURB_BEVEL)
	var verge_a := Vector3(c.x,_land._ground_y(c.x,c.y)-0.02,c.y)
	var verge_b := Vector3(d.x,_land._ground_y(d.x,d.y)-0.02,d.y)
	var rows := [[inner_a,inner_b],[_point(cut_a,first_height),_point(cut_b,last_height)],
		[_point(far_a,first_height),_point(far_b,last_height)],[verge_a,verge_b]]
	var collision: SurfaceTool = tile.walk_collision
	for i in rows.size()-1:
		var low: Array = rows[i]
		var high: Array = rows[i+1]
		var strip := [low[0],low[1],high[0],low[1],high[1],high[0]]
		if (b-a).cross(c-a)<0.0:
			strip.reverse()
		for vertex in strip:
			collision.add_vertex(vertex)


func _pullout_at(at: Vector2) -> bool:
	for bay in _bus_cells.get(Vector2i((at/64.0).floor()),[]):
		var difference: Vector2 = at-bay.center
		var lateral := difference.dot(bay.right)
		if absf(difference.dot(bay.axis))<24.0 and absf(lateral-float(bay.width))<1.6:
			return true
	return false


func _settlement_pavement(at: Vector2) -> bool:
	for site: Rect2 in _roads.SITES.values():
		if site.grow(62.0).has_point(at):
			return true
	return false


func _near_crossing(at: Vector2) -> bool:
	if not _roads.in_city(at,20.0):
		return false
	var colour: Color = _roads.atlas.get_pixelv(Vector2i(at + Vector2.ONE * _roads.HALF).clamp(Vector2i.ZERO, _roads.atlas.get_size() - Vector2i.ONE))
	if colour.r > 0.9 and colour.b > 0.9:
		return true
	for centre: Vector2 in _junction_cells.get(Vector2i((at/24.0).floor()),[]):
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
		var walk := SurfaceTool.new()
		road.begin(Mesh.PRIMITIVE_TRIANGLES)
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		walk.begin(Mesh.PRIMITIVE_TRIANGLES)
		var walk_collision := SurfaceTool.new()
		walk_collision.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tiles[key] = {"road": road, "paint": paint,"walk":walk,"walk_collision":walk_collision}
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
	var downtown: bool = _inside or _roads.in_city(at,15.0)
	var terrain: float = 0.0 if downtown else _land._ground_y(at.x,at.y)
	if not downtown:
		height += 0.075
	return Vector3(at.x,terrain+height,at.y)


func _commit_pavement(parent: Node3D, surface: SurfaceTool) -> void:
	var arrays := surface.commit_to_arrays()
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return
	var pavement := StaticBody3D.new()
	pavement.name = "CountyPavement"
	var mesh := ConcavePolygonShape3D.new()
	mesh.set_faces(arrays[Mesh.ARRAY_VERTEX])
	var collider := CollisionShape3D.new()
	collider.shape = mesh
	pavement.add_child(collider)
	parent.add_child(pavement,true)


func _commit(parent: Node3D, surface: SurfaceTool, material: Material, label: String) -> void:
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
	# Bordsteine und Linien sind vom Boden aus ab hier dünner als ein Pixel (aus der Luft: county_city.gd).
	instance.visibility_range_end = {"CountySidewalk":430.0,"Markings":330.0}.get(label,0.0)
	parent.add_child(instance, true)
