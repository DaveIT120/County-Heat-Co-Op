extends RefCounted
## Fasst viele kleine, unbewegliche Mesh-Teile zu wenigen großen Meshes zusammen, ohne dass sich am
## Aussehen etwas ändert: gleiche Materialien (auch die, die zur Laufzeit umgefärbt werden, z. B. Ampeln
## oder Lampengläser), gleiche Schatten, gleiche Sichtweite. Gruppiert wird nach Material und nach Zellen
## eines Rasters, damit Godot weit entfernte oder verdeckte Zellen weiter wegsortieren kann.
##
## Warum: Godots Compatibility-Renderer zeichnet jedes MeshInstance3D einzeln und prüft jedes Bild für
## jedes, ob es zu sehen ist – das läuft auf einem einzigen CPU-Kern. 5000 Laternen-, Ampel- und Bankteile
## kosten so mehr als die ganze Spiellogik. Zusammengefasst sind es ein paar Dutzend.
##
## Nicht angefasst werden: Teile unter skip (z. B. Türen, Marker, die das Skript später ein-/ausblendet),
## Teile unter Knoten mit eigenem Skript, unsichtbare Teile, Teile mit Skelett oder ImmediateMesh,
## Lichter, Labels und alle Kollisionen.

const CELL := 96.0


static func merge(root: Node3D, skip: Array = [], cell := CELL) -> int:
	var cell_size := cell
	var groups := {}
	var originals: Array[MeshInstance3D] = []
	_collect(root, root, skip, groups, originals, cell)
	var made := 0
	for key in groups:
		var entry: Dictionary = groups[key]
		var tool := SurfaceTool.new()
		var any := false
		for part: Array in entry.parts:
			var mesh: Mesh = part[0]
			var surface: int = part[1]
			var pose: Transform3D = part[2]
			if _stretched(pose.basis):
				mesh = _with_true_normals(mesh, surface, pose.basis)
				surface = 0
			tool.append_from(mesh, surface, pose)
			any = true
		if not any:
			continue
		var merged := MeshInstance3D.new()
		merged.name = "Zusammengefasst"
		merged.mesh = tool.commit()
		merged.material_override = entry.material
		merged.cast_shadow = entry.shadow
		# Godot misst die Sichtweite bis zur Mitte des Meshes; eine Zelle ist größer als ein Einzelteil,
		# darum die halbe Zellbreite dazugeben, damit nahe Teile nicht früher verschwinden als vorher.
		merged.visibility_range_end = entry.range_end + cell * 0.71 if entry.range_end > 0.0 else 0.0
		merged.visibility_range_end_margin = entry.range_margin
		merged.visibility_range_fade_mode = entry.fade
		merged.layers = entry.layers
		root.add_child(merged)
		made += 1
	for mesh in originals:
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	return made


static func _stretched(basis: Basis) -> bool:
	var size := basis.get_scale().abs()
	return not (is_equal_approx(size.x, size.y) and is_equal_approx(size.y, size.z))


## SurfaceTool dreht Normalen nur mit. Bei ungleich skalierten Teilen (z. B. flachgedrückte Kugeln als
## Büsche) wäre das Licht falsch, darum die Normalen vorher passend verzerren.
static func _with_true_normals(mesh: Mesh, surface: int, basis: Basis) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(surface)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inverse := basis.inverse()
	var turn := inverse * inverse.transposed()
	for index in normals.size():
		normals[index] = turn * normals[index]
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


static func _collect(root: Node3D, node: Node, skip: Array, groups: Dictionary, originals: Array[MeshInstance3D], cell: float) -> void:
	for child in node.get_children():
		if child in skip or child.has_meta("keep_live"):
			continue
		if child != root and child.get_script() != null:
			continue
		if child is Node3D and not (child as Node3D).visible:
			continue
		if child is MeshInstance3D:
			_take(root, child, groups, originals, cell)
		_collect(root, child, skip, groups, originals, cell)


static func _take(root: Node3D, part: MeshInstance3D, groups: Dictionary, originals: Array[MeshInstance3D], cell: float) -> void:
	var mesh := part.mesh
	if mesh == null or mesh is ImmediateMesh or part.skeleton != NodePath("") and part.skin != null:
		return
	if part.get_child_count() > 0 or part.material_overlay != null:
		return
	# Lage relativ zu root (geht auch, solange root noch nicht im Baum hängt).
	var pose := part.transform
	var walk := part.get_parent()
	while walk != root:
		pose = (walk as Node3D).transform * pose
		walk = walk.get_parent()
	# Mitte des Meshes, nicht des Knotens: Straßenstücke liegen alle im Ursprung und tragen Weltkoordinaten.
	var at := pose*mesh.get_aabb().get_center()
	var cell_key := Vector2i(floori(at.x / cell), floori(at.z / cell))
	var took := false
	for surface in mesh.get_surface_count():
		var material: Material = part.material_override
		if material == null:
			material = part.get_surface_override_material(surface)
		if material == null:
			material = mesh.surface_get_material(surface)
		if material == null:
			return
		# Durchsichtiges einzeln lassen: Godot sortiert Glas pro Mesh von hinten nach vorn.
		if material is BaseMaterial3D and (material as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			return
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return
	for surface in mesh.get_surface_count():
		var material: Material = part.material_override
		if material == null:
			material = part.get_surface_override_material(surface)
		if material == null:
			material = mesh.surface_get_material(surface)
		var key := [cell_key, material.get_instance_id(), part.cast_shadow, part.visibility_range_end, part.layers]
		if not groups.has(key):
			groups[key] = {"material": material, "shadow": part.cast_shadow, "range_end": part.visibility_range_end,
				"range_margin": part.visibility_range_end_margin, "fade": part.visibility_range_fade_mode, "layers": part.layers, "parts": []}
		groups[key].parts.append([mesh, surface, pose])
		took = true
	if took:
		originals.append(part)


# ---------------------------------------------------------------- Auch über Materialien hinweg

static var _skin: StandardMaterial3D


## Ein Material für alles Einfarbige: Farbe steckt in den Ecken, Metall und Rauheit in UV (Verlaufstextur).
static func plain_skin() -> StandardMaterial3D:
	if _skin:
		return _skin
	var ramp := Image.create(32,32,false,Image.FORMAT_RG8)
	for x in 32:
		for y in 32:
			ramp.set_pixel(x,y,Color((x-0.5)/30.0,(y-0.5)/30.0,0))
	var look := ImageTexture.create_from_image(ramp)
	_skin = StandardMaterial3D.new()
	_skin.vertex_color_use_as_albedo = true
	_skin.vertex_color_is_srgb = true
	_skin.metallic = 1.0
	_skin.roughness = 1.0
	_skin.metallic_texture = look
	_skin.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_skin.roughness_texture = look
	_skin.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_skin.texture_repeat = false
	return _skin


## Nur ganz gewöhnliche Farbe: keine Textur, kein Leuchten, nicht durchsichtig, keine Besonderheiten.
static func _plain(material: Material) -> bool:
	var m := material as StandardMaterial3D
	return m!=null and m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and m.shading_mode==BaseMaterial3D.SHADING_MODE_PER_PIXEL \
		and not m.emission_enabled and not m.vertex_color_use_as_albedo and not m.rim_enabled and not m.clearcoat_enabled and not m.grow \
		and m.albedo_texture==null and m.normal_texture==null and m.roughness_texture==null and m.metallic_texture==null and m.next_pass==null \
		and m.cull_mode==BaseMaterial3D.CULL_BACK and m.blend_mode==BaseMaterial3D.BLEND_MODE_MIX and is_equal_approx(m.metallic_specular,0.5) \
		and m.stencil_mode==0 and m.billboard_mode==BaseMaterial3D.BILLBOARD_DISABLED and not m.no_depth_test and m.render_priority==0


static func _source(part: MeshInstance3D, surface: int) -> Material:
	if part.material_override:
		return part.material_override
	var own := part.get_surface_override_material(surface)
	return own if own else part.mesh.surface_get_material(surface)


## Wie merge(), aber alles Einfarbige wird EIN Mesh je Zelle, egal welche Farbe. Nur für Teile, die niemand mehr umfärbt.
## glass: Durchsichtiges mit demselben Material ebenfalls zusammenfassen (Fensterreihen eines Wagens).
static func plain(root: Node3D, skip: Array = [], cell := CELL, glass := false) -> int:
	var groups := {}
	var taken: Array[MeshInstance3D] = []
	_gather(root,root,skip,groups,taken,cell,glass)
	var made := 0
	for key in groups:
		var entry: Dictionary = groups[key]
		if entry.parts.size()<2:
			taken.erase(entry.parts[0][3])
			continue
		var mesh := bake(entry.parts,entry.mixed)
		var merged := MeshInstance3D.new()
		merged.name = "Zusammengefasst"
		merged.mesh = mesh
		merged.material_override = plain_skin() if entry.mixed else entry.material
		merged.cast_shadow = entry.shadow
		merged.visibility_range_end = entry.range_end+cell*0.71 if entry.range_end>0.0 and cell<1000.0 else entry.range_end
		merged.visibility_range_end_margin = entry.range_margin
		merged.layers = entry.layers
		root.add_child(merged)
		made += 1
	for mesh in taken:
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	return made


## parts: [[Mesh, Fläche, Lage, Knoten, Material], …]
static func bake(parts: Array, mixed: bool) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for part: Array in parts:
		var arrays: Array = part[0].surface_get_arrays(part[1])
		var pose: Transform3D = part[2]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var start := points.size()
		points.append_array(pose*verts)
		normals.append_array(Transform3D(pose.basis.inverse().transposed(),Vector3.ZERO)*(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if mixed:
			var m: StandardMaterial3D = part[4]
			var tint := PackedColorArray()
			tint.resize(verts.size())
			tint.fill(m.albedo_color)
			colors.append_array(tint)
			var kind := PackedVector2Array()
			kind.resize(verts.size())
			kind.fill(Vector2((m.metallic*30.0+1.0)/32.0,(m.roughness*30.0+1.0)/32.0))
			uvs.append_array(kind)
		elif arrays[Mesh.ARRAY_TEX_UV]!=null:
			uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(verts.size()))
		# Gespiegelte Teile drehen ihre Dreiecke um.
		var mirrored := pose.basis.determinant()<0.0
		var from := order.size()
		order.resize(from+index.size())
		for i in index.size():
			order[from+i] = start+index[i-i%3+[0,2,1][i%3] if mirrored else i]
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = points
	result[Mesh.ARRAY_NORMAL] = normals
	if mixed:
		result[Mesh.ARRAY_COLOR] = colors
	if uvs.size()==points.size():
		result[Mesh.ARRAY_TEX_UV] = uvs
	result[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result)
	return mesh


static func _gather(root: Node3D, node: Node, skip: Array, groups: Dictionary, taken: Array[MeshInstance3D], cell: float, glass: bool) -> void:
	for child in node.get_children():
		if child in skip or child.has_meta("keep_live") or child.get_script()!=null or child is Node3D and not (child as Node3D).visible:
			continue
		if child is MeshInstance3D:
			_sort_in(root,child,groups,taken,cell,glass)
		_gather(root,child,skip,groups,taken,cell,glass)


static func _sort_in(root: Node3D, part: MeshInstance3D, groups: Dictionary, taken: Array[MeshInstance3D], cell: float, glass: bool) -> void:
	var mesh := part.mesh
	if mesh==null or mesh is ImmediateMesh or part.skin!=null or part.get_child_count()>0 or part.material_overlay!=null or mesh.get_surface_count()!=1 \
		or part.visibility_range_begin>0.0 or part.transparency>0.0 or mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
		return
	var material := _source(part,0)
	var fixed := not (material and material.has_meta("live"))
	var mixed := fixed and _plain(material)
	if not mixed and fixed:
		if not glass or not material is StandardMaterial3D or (material as StandardMaterial3D).albedo_texture!=null or (material as StandardMaterial3D).vertex_color_use_as_albedo or (material as StandardMaterial3D).emission_enabled:
			return
	var pose := part.transform
	var walk := part.get_parent()
	while walk!=root:
		pose = (walk as Node3D).transform*pose
		walk = walk.get_parent()
	var at := pose*mesh.get_aabb().get_center()
	var key := [Vector2i(floori(at.x/cell),floori(at.z/cell)),0 if mixed else material.get_instance_id(),part.cast_shadow,part.visibility_range_end,part.layers]
	if not groups.has(key):
		groups[key] = {"mixed":mixed,"material":material,"shadow":part.cast_shadow,"range_end":part.visibility_range_end,"range_margin":part.visibility_range_end_margin,"layers":part.layers,"parts":[]}
	groups[key].parts.append([mesh,0,pose,part,material])
	taken.append(part)
