extends RefCounted

const P := preload("res://prop_mesh.gd")
const FloorShader := preload("res://heist_central/floors.gdshader")
const CarpetShader := preload("res://heist_central/carpet.gdshader")
const SurfaceShader := preload("res://heist_central/surface.gdshader")
const Models := preload("res://heist_central/blender_models.gd")
## Gemeinsame Oberflächentexturen (siehe surface.gdshaderinc, Quelle: art/blender/make_textures.py).
const DETAIL := preload("res://heist_central/textures/surface_detail.png")
const NORMAL := preload("res://heist_central/textures/surface_normal.png")

enum Layer {GENERIC, OAK, DARK_WOOD, PLANKS, PLASTER, BRICK, ASHLAR, ZINC, COBBLE, BRASS, IRON, FABRIC, LINO, CARPET, LEAVES, PAPER}
## Feste Zuordnung der Palette aus dem Heist-Guide zu den Texturebenen.
const COLOR_LAYERS := {
	"7a4a2c":Layer.OAK,"a86f45":Layer.OAK,"84624a":Layer.OAK,"6b3b28":Layer.OAK,
	"5b2f24":Layer.DARK_WOOD,"6e3a2a":Layer.DARK_WOOD,"4a1f18":Layer.DARK_WOOD,"6e2f25":Layer.DARK_WOOD,
	"c9a24b":Layer.BRASS,"b08a3e":Layer.BRASS,"8a6a2e":Layer.BRASS,"cfaa57":Layer.BRASS,"c8a45a":Layer.BRASS,
	"36302c":Layer.IRON,"2f3336":Layer.IRON,"596167":Layer.IRON,"5c6166":Layer.IRON,"303537":Layer.IRON,
	"e6dccb":Layer.PLASTER,"d9cbb5":Layer.PLASTER,"e8e2c8":Layer.PLASTER,
	"b9a88d":Layer.ASHLAR,"d8cbb4":Layer.ASHLAR,"9c8c72":Layer.ASHLAR,"8b8a84":Layer.ASHLAR,
	"4a2e22":Layer.BRICK,"7a4b35":Layer.BRICK,
	"5a2a22":Layer.FABRIC,"7a2a22":Layer.FABRIC,"3a2722":Layer.FABRIC,"3e5a3a":Layer.FABRIC,
	"ecdfbc":Layer.PAPER,"cfba94":Layer.PAPER,"f2e7ca":Layer.PAPER,"e9e4d4":Layer.PAPER,"e9d8b1":Layer.PAPER,
	"3a5e34":Layer.LEAVES,"4f7a3c":Layer.LEAVES,"628f47":Layer.LEAVES,"5d713d":Layer.LEAVES,
	"555758":Layer.COBBLE,"55524c":Layer.COBBLE,
}

static var _batched_cube: BoxMesh
static var _retextured := {}

var oak := tagged(P.material("#7a4a2c",0.0,0.72),Layer.OAK)
var rail := tagged(P.material("#5b2f24",0.0,0.72),Layer.DARK_WOOD)
var tread := tagged(P.material("#a86f45"),Layer.OAK)
var bronze := tagged(P.material("#c9a24b",0.72,0.38),Layer.BRASS)
var iron := tagged(P.material("#36302c",0.46),Layer.IRON)
var putz := ShaderMaterial.new()
var lambris := ShaderMaterial.new()
var trim := tagged(P.material("#d8cbb4"),Layer.ASHLAR)
var column := tagged(P.material("#7d2620"),Layer.GENERIC)
var fabric := tagged(P.material("#5a2a22"),Layer.FABRIC)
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
	for surface in [putz,lambris,masonry]:
		textured(surface)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.28


## Markiert ein Material mit seiner Texturebene (für das Zusammenfassen zu einem MultiMesh).
static func tagged(material: StandardMaterial3D,layer: int) -> StandardMaterial3D:
	material.set_meta("surface",layer)
	return material


static func textured(material: ShaderMaterial) -> ShaderMaterial:
	material.set_shader_parameter("surface_detail",DETAIL)
	material.set_shader_parameter("surface_normal",NORMAL)
	return material


static func layer_of(material: StandardMaterial3D) -> int:
	if material.has_meta("surface"):
		return int(material.get_meta("surface"))
	var key := material.albedo_color.to_html(false)
	if COLOR_LAYERS.has(key):
		return COLOR_LAYERS[key]
	var color := material.albedo_color
	if material.metallic>=0.6:
		return Layer.BRASS if color.r>color.b*1.4 else Layer.IRON
	if material.metallic>=0.3:
		return Layer.IRON
	return Layer.GENERIC


## Texturiertes Einzelmaterial (z. B. für Blender-Modelle oder Teile, die sich bewegen).
static func surface(color: Color,layer: int,object_space := false,metal := -1.0,rough := -1.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SurfaceShader
	textured(material)
	material.set_shader_parameter("from_instance",false)
	material.set_shader_parameter("tint",color)
	material.set_shader_parameter("layer",float(layer))
	material.set_shader_parameter("object_space",object_space)
	material.set_shader_parameter("metallic_override",metal)
	material.set_shader_parameter("roughness_override",rough)
	return material


static func finish(color: Color,kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FloorShader
	material.set_shader_parameter("tint",color)
	material.set_shader_parameter("surface_kind",kind)
	return textured(material)


static func carpet(parent: Node3D,at: Vector3,size: Vector2,main: Color,border: Color) -> void:
	var surface_material := ShaderMaterial.new()
	surface_material.shader = CarpetShader
	textured(surface_material)
	surface_material.set_shader_parameter("weave",main)
	surface_material.set_shader_parameter("edge",border)
	surface_material.set_shader_parameter("size",size)
	var plane := PlaneMesh.new()
	plane.size = size
	P.piece(parent,plane,at,surface_material)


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


## Fasst alle einfarbigen Boxen unter room zu einem texturierten MultiMesh zusammen
## und setzt Blender-Modell-Platzhalter (Models.slot) als MultiMesh je Modell ein.
static func compact(room: Node3D,distance: float,textured := true) -> void:
	for batch in Models.flush_slots(room):
		var limit: float = batch.get_meta("max_range",0.0)
		batch.visibility_range_end = minf(distance,limit) if limit>0.0 else distance
	if not textured:
		P.compact_boxes(room,true)
		for mesh in room.get_children():
			if mesh is MultiMeshInstance3D:
				mesh.visibility_range_end = distance
		return
	var instances := []
	_collect(room,Transform3D.IDENTITY,instances)
	if instances.size()<2:
		return
	if not _batched_cube:
		_batched_cube = BoxMesh.new()
		var shared := ShaderMaterial.new()
		shared.shader = SurfaceShader
		textured(shared)
		_batched_cube.material = shared
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _batched_cube
	multi.instance_count = instances.size()
	for index in instances.size():
		var entry: Array = instances[index]
		multi.set_instance_transform(index,entry[0])
		multi.set_instance_color(index,entry[1])
		entry[2].hide()
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multi
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = distance
	room.add_child(visual)


static func _collect(root: Node3D,pose: Transform3D,result: Array) -> void:
	for node in root.get_children():
		var child := node as Node3D
		# Bewegliche Teile (Rolltor, Tresortür …) nicht einbacken: Sonst fährt beim Öffnen nur die
		# Kollision weg, das Bild bleibt geschlossen stehen.
		if not child or not child.visible or child.has_meta("keep_live"):
			continue
		var at := pose*child.transform
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box_mesh := child.mesh as BoxMesh
			var color := child.material_override as StandardMaterial3D
			if box_mesh and color and not color.albedo_texture and color.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not color.emission_enabled:
				var tint := color.albedo_color
				tint.a = float(layer_of(color))/255.0
				result.append([at*Transform3D(Basis.from_scale(box_mesh.size),Vector3.ZERO),tint,child])
		elif not child is MultiMeshInstance3D:
			_collect(child,at,result)


## Stellt alle übrigen einfarbigen Einzelteile (Zylinder, Kugeln, nicht zusammengefasste Boxen)
## unter root auf texturierte Materialien um. Glas und Leuchtendes bleiben unverändert.
static func retexture(root: Node) -> void:
	for node in root.find_children("*","MeshInstance3D",true,false):
		var mesh_node := node as MeshInstance3D
		var source := mesh_node.material_override as StandardMaterial3D
		if not source or source.albedo_texture or source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or source.emission_enabled:
			continue
		if not _retextured.has(source):
			var layer := layer_of(source)
			_retextured[source] = surface(source.albedo_color,layer,false,
				source.metallic if layer in [Layer.GENERIC,Layer.FABRIC,Layer.PAPER,Layer.LEAVES] else -1.0,
				source.roughness if layer==Layer.GENERIC else -1.0)
		mesh_node.material_override = _retextured[source]
