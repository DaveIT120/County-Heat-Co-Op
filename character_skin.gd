extends RefCounted
## Stofftexturen für Box-Figuren (crew_model): Haut, Haar, Baumwolle, Denim, Wolle, Leder, Nylon, Gummi,
## Strick. Die Texturen kommen aus art/blender/make_character_textures.py (textures/character_*.png),
## der Shader projiziert sie im Objektraum jeder Box (character_surface.gdshader).
##
## crew_model markiert seine Materialien mit tag(); unmarkierte Teile werden geschätzt. Danach entweder
## compact() (NPCs: alles in ein MultiMesh, Ebene im Alpha der Instanzfarbe) oder apply() (Figuren, die
## einzeln bleiben, z. B. die Bar-Besetzung).

const SURFACE := preload("res://character_surface.gdshader")
const DETAIL := preload("res://textures/character_detail.png")
const NORMAL := preload("res://textures/character_normal.png")
enum {NEUTRAL, SKIN, HAIR, COTTON, DENIM, WOOL, LEATHER, NYLON, RUBBER, KNIT}

static var _batched: BoxMesh


static func tag(material: Material, layer: int) -> Material:
	if material:
		material.set_meta("char_layer", layer)
	return material


static func layer_of(material: StandardMaterial3D, under_vest := false) -> int:
	if material.has_meta("char_layer"):
		return int(material.get_meta("char_layer"))
	if material.metallic >= 0.4:
		return NEUTRAL
	if under_vest:
		return NYLON
	var color := material.albedo_color
	# Sehr dunkel und glatt: Leder (Gürtel, Holster, Stiefel).
	if color.v < 0.2 and material.roughness < 0.6:
		return LEATHER
	return NEUTRAL


## Ein Shader-Material je Quellmaterial und Ebene. Ändert crew_model später die Farbe
## (Kleidung wechseln), zieht sync() das texturierte Material nach.
static func _material(source: StandardMaterial3D, layer: int) -> ShaderMaterial:
	var cache: Dictionary = source.get_meta("char_shaders", {})
	if not cache.has(layer):
		var surface := ShaderMaterial.new()
		surface.shader = SURFACE
		surface.set_shader_parameter("char_detail", DETAIL)
		surface.set_shader_parameter("char_normal", NORMAL)
		surface.set_shader_parameter("from_instance", false)
		surface.set_shader_parameter("tint", source.albedo_color)
		surface.set_shader_parameter("layer", float(layer))
		surface.set_shader_parameter("metallic_value", source.metallic)
		surface.set_shader_parameter("roughness_value", source.roughness)
		cache[layer] = surface
		source.set_meta("char_shaders", cache)
	return cache[layer]


static func sync(source: StandardMaterial3D) -> void:
	if source and source.has_meta("char_shaders"):
		for surface in (source.get_meta("char_shaders") as Dictionary).values():
			(surface as ShaderMaterial).set_shader_parameter("tint", source.albedo_color)


static func _usable(mesh: MeshInstance3D) -> StandardMaterial3D:
	var source := mesh.material_override as StandardMaterial3D
	if not source or not mesh.mesh is BoxMesh or source.albedo_texture or source.emission_enabled:
		return null
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	return source


## Einzelteile behalten (keine Zusammenfassung): jedes Box-Material wird durch das texturierte ersetzt.
## Gesicht (skip) und Teile mit eigener Textur bleiben unverändert.
static func apply(root: Node3D, skip: Node = null, vest: Node = null) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	# Unmarkierte Zusatzteile in der Farbe eines markierten Körperteils übernehmen dessen Stoff
	# (z. B. die Oberteil-Blöcke der Bar-Figuren).
	var by_color := {}
	for node in meshes:
		var source := _usable(node)
		if source and source.has_meta("char_layer"):
			by_color[source.albedo_color.to_html()] = int(source.get_meta("char_layer"))
	for node in meshes:
		var mesh := node as MeshInstance3D
		if skip and skip.is_ancestor_of(mesh):
			continue
		var source := _usable(mesh)
		if not source:
			continue
		var layer := layer_of(source, vest != null and vest.is_ancestor_of(mesh))
		if mesh.has_meta("char_layer"):
			layer = int(mesh.get_meta("char_layer"))
		elif not source.has_meta("char_layer"):
			layer = int(by_color.get(source.albedo_color.to_html(), layer))
		mesh.set_meta("char_source", source)
		mesh.material_override = _material(source, layer)


## Wie Props.compact_boxes, aber mit Stofftextur je Box. skip wird klassisch zusammengefasst.
static func compact(root: Node3D, skip: Node = null, vest: Node = null) -> void:
	if not _batched:
		_batched = BoxMesh.new()
		var shared := ShaderMaterial.new()
		shared.shader = SURFACE
		shared.set_shader_parameter("char_detail", DETAIL)
		shared.set_shader_parameter("char_normal", NORMAL)
		_batched.material = shared
	_compact(root, skip, vest, root == vest)


static func _on_head(part: Node) -> bool:
	var figure := part.get_parent()
	while figure and not figure.get("_head") is Node3D:
		figure = figure.get_parent()
	return figure != null and (figure.get("_head") as Node).is_ancestor_of(part)


static func _compact(root: Node3D, skip: Node, vest: Node, in_vest: bool) -> void:
	var instances := []
	_collect(root, Transform3D.IDENTITY, instances, skip, vest, in_vest)
	if instances.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _batched
	multi.instance_count = instances.size()
	for index in instances.size():
		var entry: Array = instances[index]
		multi.set_instance_transform(index, entry[0])
		multi.set_instance_color(index, entry[1])
		# Das Einzelteil steckt jetzt im MultiMesh. Versteckt würde es trotzdem bei jeder Bewegung
		# der Figur mitgerechnet, darum ganz entfernen. Am Kopf hält crew_face.gd noch Verweise.
		var part: Node = entry[2]
		if part.get_child_count() > 0 or _on_head(part):
			part.hide()
			# Für die Miene: Platz im MultiMesh, dazu was vor und hinter der eigenen Lage steht (crew_face.gd).
			var own := Transform3D((part as Node3D).transform)
			var size := Transform3D(Basis.from_scale(((part as MeshInstance3D).mesh as BoxMesh).size), Vector3.ZERO) if part is MeshInstance3D and (part as MeshInstance3D).mesh is BoxMesh else Transform3D.IDENTITY
			part.set_meta("cell", [multi, index, (entry[0] as Transform3D) * (own * size).affine_inverse(), size])
		else:
			part.get_parent().remove_child(part)
			part.queue_free()
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multi
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# NPC-Körper nur bis 160 m zeichnen (Simulationsweite wie bei GTA).
	visual.visibility_range_end = 160.0
	root.add_child(visual)


static func _collect(root: Node3D, pose: Transform3D, result: Array, skip: Node, vest: Node, in_vest: bool) -> void:
	for node in root.get_children():
		var child := node as Node3D
		if not child or not child.visible or child.has_meta("keep_live"):
			continue
		if child == skip:
			preload("res://prop_mesh.gd").compact_boxes(child)
			continue
		var at := pose * child.transform
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var source := _usable(child)
			if source:
				var tint := source.albedo_color
				var layer := int(child.get_meta("char_layer")) if child.has_meta("char_layer") else layer_of(source, in_vest)
				tint.a = float(layer) / 255.0
				result.append([at * Transform3D(Basis.from_scale((child.mesh as BoxMesh).size), Vector3.ZERO), tint, child])
		else:
			# Jeder Pivot bekommt sein eigenes MultiMesh, weil er sich mit der Animation bewegt.
			_compact(child, skip, vest, in_vest or child == vest)
