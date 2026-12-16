extends RefCounted

const P := preload("res://prop_mesh.gd")
const FloorShader := preload("res://heist_central/floors.gdshader")
const CarpetShader := preload("res://heist_central/carpet.gdshader")
var oak := P.material("#7a4a2c",0.0,0.72)
var rail := P.material("#5b2f24",0.0,0.72)
var tread := P.material("#a86f45")
var bronze := P.material("#c9a24b",0.72,0.38)
var iron := P.material("#36302c",0.46)
var putz := ShaderMaterial.new()
var lambris := ShaderMaterial.new()
var trim := P.material("#d8cbb4")
var column := P.material("#7d2620")
var fabric := P.material("#5a2a22")
var glass := P.material("#a9c3c8",0.14,0.08)
var wood_floor := finish(Color("#75604b"),0)
var lino := finish(Color("#4f4f52"),1)
var brick := finish(Color("#7a4b35"),2)
var zinc := finish(Color("#5f6466"),3)
var masonry := ShaderMaterial.new()
var paving := finish(Color("#77736b"),4)


func _init() -> void:
	putz.shader = preload("res://heist_central/plaster.gdshader")
	lambris.shader = preload("res://heist_central/wainscot.gdshader")
	masonry.shader = preload("res://heist_central/masonry.gdshader")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.28


static func finish(color: Color,kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FloorShader
	material.set_shader_parameter("tint",color)
	material.set_shader_parameter("surface_kind",kind)
	return material


static func carpet(parent: Node3D,at: Vector3,size: Vector2,main: Color,border: Color) -> void:
	var surface := ShaderMaterial.new()
	surface.shader = CarpetShader
	surface.set_shader_parameter("weave",main)
	surface.set_shader_parameter("edge",border)
	surface.set_shader_parameter("size",size)
	var plane := PlaneMesh.new()
	plane.size = size
	P.piece(parent,plane,at,surface)


static func beam(parent: Node3D,a: Vector3,b: Vector3,width: float,depth: float,material: Material) -> MeshInstance3D:
	var mesh := P.box(parent,Vector3(width,depth,a.distance_to(b)),(a+b)*0.5,material)
	mesh.look_at(parent.to_global(b),Vector3.FORWARD if absf(a.direction_to(b).y)>0.98 else Vector3.UP)
	return mesh


static func solid(parent: Node3D,body: CollisionObject3D,size: Vector3,at: Vector3,material: Material) -> void:
	P.box(parent,size,at,material)
	P.solid_box(body,size,at)


static func light(parent: Node3D,at: Vector3,color: Color,energy: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_energy = energy
	lamp.light_color = color
	lamp.omni_range = radius
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20.0
	lamp.distance_fade_length = 14.0
	parent.add_child(lamp)
	lamp.position = at


static func compact(room: Node3D,distance: float) -> void:
	P.compact_boxes(room,true)
	for mesh in room.get_children():
		if mesh is MultiMeshInstance3D:
			mesh.visibility_range_end = distance
