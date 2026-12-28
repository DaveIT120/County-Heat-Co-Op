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
