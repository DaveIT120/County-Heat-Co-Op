extends RefCounted

const TILE := 64
const HEIGHT := 0.22
const CROSSING_HEIGHT := 0.088
const LEVEL_CENTER := Rect2(-705,-505,1410,1010)

var _land: Node3D
var _roads: Node3D
var _ramps := {}
var _material := ShaderMaterial.new()


func build(land: Node3D, roads: Node3D) -> void:
	_land = land
	_roads = roads
	_material.shader = preload("res://sidewalk_concrete.gdshader")
	_map_crossing_ramps()
	var root := Node3D.new()
	root.name = "CitySidewalkGeometry"
	land.add_child(root)
	var bounds: Rect2 = roads.CITY_BOUNDS.grow(20.0)
	var first := Vector2i((bounds.position/TILE).floor())*TILE
	var last := Vector2i((bounds.end/TILE).ceil())*TILE
	for z in range(first.y,last.y,TILE):
		for x in range(first.x,last.x,TILE):
			_build_tile(root,Vector2i(x,z))


func _map_crossing_ramps() -> void:
	for crossing in _roads.crossings:
		var along: Vector2 = crossing.along
		for approach in [-1,1]:
			var center: Vector2 = crossing.centre+along*float(crossing.offset)*approach
			for side in [-1,1]:
				var curb := along.orthogonal()*float(side)
				for depth in range(-2,5):
					for width in range(-3,4):
						var cell := Vector2i((center+curb*(float(crossing.width)+float(depth))+along*float(width)).floor())
						var height := lerpf(CROSSING_HEIGHT,HEIGHT,smoothstep(1.0,4.0,float(depth)))
						_ramps[cell] = minf(float(_ramps.get(cell,HEIGHT)),height)


func _walk(cell: Vector2i) -> bool:
	var value: Color = _roads.atlas.get_pixelv(cell+Vector2i.ONE*int(_roads.HALF))
	return value.g >= 0.4 and value.r <= 0.1 and value.b >= 0.9 and not _land.station.blocks_surface(Vector2(cell)+Vector2(0.5,0.5))


func _build_tile(root: Node3D, origin: Vector2i) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var active := false
	var side_data := [[Vector2i.UP,0,1],[Vector2i.RIGHT,1,2],[Vector2i.DOWN,2,3],[Vector2i.LEFT,3,0]]
	var corners := [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]
	for row in TILE:
		for col in TILE:
			var cell := origin+Vector2i(col,row)
			if not _walk(cell):
				continue
			active = true
			var positions := PackedVector3Array()
			for corner: Vector2i in corners:
				var at := cell+corner
				var surface := minf(_ramp_height(at),minf(_ramp_height(at-Vector2i.RIGHT),minf(_ramp_height(at-Vector2i.DOWN),_ramp_height(at-Vector2i.ONE))))
				var ground: float = 0.0 if LEVEL_CENTER.has_point(Vector2(at)) else _land._ground_y(at.x,at.y)
				positions.append(Vector3(at.x,ground+surface,at.y))
			_quad(mesh,positions[0],positions[1],positions[3],positions[2])
			for edge in side_data:
				if not _walk(cell+(edge[0] as Vector2i)):
					var a: Vector3 = positions[edge[1]]
					var b: Vector3 = positions[edge[2]]
					_quad(mesh,a,a-Vector3.UP*0.26,b,b-Vector3.UP*0.26)
	if not active:
		return
	mesh.generate_normals()
	mesh.index()
	var surface := MeshInstance3D.new()
	surface.name = "Sidewalk_%d_%d" % [origin.x,origin.y]
	surface.mesh = mesh.commit()
	surface.material_override = _material
	root.add_child(surface)
	surface.create_trimesh_collision()


func _ramp_height(cell: Vector2i) -> float:
	return float(_ramps.get(cell,HEIGHT))


func _quad(mesh: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for corner in [a,b,c,b,d,c]:
		mesh.add_vertex(corner)
