extends RefCounted

# One shared mesh for the entire casino. Local forward faces the table.
const BRASS := Color("#e8ae47")
const GOLD := Color("#ffda83")
const ONYX := Color("#161627")
const TEAL := Color("#118e99")
const VELVET := Color("#085165")
const PIPING := Color("#ffe4ac")
static var _mesh: ArrayMesh
var _surface := SurfaceTool.new()
var _vertices := 0


static func place(parent: Node3D, at: Vector3, yaw := 0.0, height := 0.76) -> void:
	if not _mesh:
		_mesh = new()._build()
	var stool := MeshInstance3D.new()
	stool.name = "CasinoStool"
	stool.mesh = _mesh
	stool.position = at
	stool.rotation.y = yaw
	stool.scale.y = height / 0.76
	stool.visibility_range_end = 48.0
	stool.visibility_range_end_margin = 4.0
	parent.add_child(stool)


func _build() -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stepped plinth, turned stem and gold foot rail.
	_round(0.268,0.28,0.04,0.02,ONYX)
	_round(0.252,0.273,0.025,0.052,BRASS)
	_round(0.09,0.252,0.045,0.087,ONYX)
	_round(0.057,0.102,0.08,0.145,BRASS)
	_round(0.057,0.057,0.37,0.36,ONYX)
	for y in [0.19,0.24,0.50,0.53]:
		_round(0.067,0.067,0.016,y,GOLD)
	var rail := TorusMesh.new()
	rail.inner_radius = 0.221
	rail.outer_radius = 0.253
	rail.rings = 24
	rail.ring_segments = 6
	_part(rail,Vector3.UP*0.24,BRASS)
	for i in 3:
		var yaw := i*TAU/3
		_box(Vector3(0.024,0.021,0.225),Vector3(0,0.24,0.125).rotated(Vector3.UP,yaw),BRASS,yaw)
	_round(0.26,0.06,0.065,0.56,BRASS)
	_round(0.3,0.26,0.04,0.61,ONYX)
	_round(0.307,0.303,0.025,0.642,BRASS)
	_round(0.315,0.301,0.063,0.683,VELVET)
	_round(0.317,0.317,0.012,0.715,PIPING)
	_round(0.286,0.317,0.04,0.74,TEAL)
	# Fan-shaped, channel-stitched back with gold edging on both faces.
	for i in range(-3,4):
		var angle := i*0.265
		var axis := Vector3(sin(angle),0,cos(angle))
		var top := 1.12-0.013*i*i
		_box(Vector3(0.087,top-0.63,0.055),axis*0.299+Vector3.UP*((top+0.63)/2),BRASS,angle)
		_box(Vector3(0.076,top-0.76,0.078),axis*0.299+Vector3.UP*((top+0.74)/2),TEAL if i%2==0 else VELVET,angle)
		_box(Vector3(0.089,0.018,0.067),axis*0.299+Vector3.UP*top,GOLD,angle)
		_box(Vector3(0.027,0.027,0.086),axis*0.299+Vector3.UP*(top-0.052),GOLD,angle,PI/4)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.42
	material.metallic = 0.16
	_surface.set_material(material)
	return _surface.commit()


func _round(top: float, bottom: float, height: float, y: float, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 24
	shape.rings = 0
	_part(shape,Vector3.UP*y,color)


func _box(size: Vector3, at: Vector3, color: Color, yaw: float, roll := 0.0) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_part(shape,at,color,Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll))


func _part(shape: PrimitiveMesh, at: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		_surface.set_color(color)
		_surface.set_normal(basis*normals[i])
		_surface.add_vertex(at+basis*points[i])
	for index in arrays[Mesh.ARRAY_INDEX]:
		_surface.add_index(_vertices+index)
	_vertices += points.size()
