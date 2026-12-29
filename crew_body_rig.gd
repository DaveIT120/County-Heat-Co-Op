extends RefCounted
## Blender-Körper für alle Box-Figuren (crew_model.gd), nach dem Vorbild von Direktor Kranich.
## Quelle: art/blender/crew_body.py → models/crew_body.glb.
##
## Das Box-Skelett bleibt (alle Animationen, Posen und Zwischensequenzen laufen unverändert). Für jedes
## Gelenk werden die Grund-Boxen (Oberteil, Hose, Arme, Hände, Beine, Schuhe, Schädel, Haar) gesucht;
## sind sie noch sichtbar, werden sie versteckt und durch ein Blender-Teil ersetzt. Boxen, die eine Figur
## schon selbst ersetzt oder verdeckt hat (Bar-Figuren, Kranich), bleiben unberührt.
##
## Pro Gelenk ein Mesh mit einer Fläche: die Vertexfarbe sagt, welcher Farbplatz gilt; die Farben selbst
## kommen aus den Materialien der Figur (crew_body.gdshader). Fehlt die .glb-Datei, bleibt alles beim Alten.

const FILE := "res://models/crew_body.glb"
const SHADER := preload("res://crew_body.gdshader")
const Fabric := preload("res://character_skin.gd")
const SLOTS := 13
enum {SKIN, TOP, PANTS, SHOE, SOLE, SEAM, METAL, HAIR, BELT, WHITE, SKIN_DARK, TOP_DARK, GLOVE}
## Unterhalb davon ist am Unterarm die Hand.
const WRIST := -0.168

static var _scene: PackedScene
static var _checked := false
static var _pieces := {}
static var _merged := {}


static func available() -> bool:
	if not _checked:
		_checked = true
		if ResourceLoader.exists(FILE):
			_scene = load(FILE) as PackedScene
			if _scene:
				var root := _scene.instantiate()
				for child in root.get_children():
					_pieces[String(child.name)] = _piece_arrays(child)
				root.free()
	return _scene != null


## Wendet den Blender-Körper an (einmal je Figur; ein zweiter Aufruf aktualisiert nur die Farben).
static func dress(model: Node3D) -> void:
	if not available():
		return
	if model.has_meta("crew_body"):
		refresh(model)
		return
	if model.has_node("KranichRig"):
		return
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("char_detail", Fabric.DETAIL)
	material.set_shader_parameter("char_normal", Fabric.NORMAL)
	model.set_meta("crew_body", material)
	refresh(model)
	_dress_female(model, material)
	var uniformed: bool = model._uniformed
	var torso_piece := "RumpfUniform" if uniformed else "RumpfHemd" if model._style>=2 else "RumpfShirt"
	var torso := _replace(model, model._torso, [torso_piece], [[Vector3(0.44,0.39,0.255),Vector3(0,0.23,0)],[Vector3(0.113,0.079,0.119),Vector3(0,0.425,0)]], material)
	_replace(model, model._hips, ["BeckenUniform" if model._police_look else "Becken"], [[Vector3(0.34,0.19,0.24),Vector3(0,-0.012,0)]], material)
	var arms := []
	var shins := []
	var long := false
	for i in 2:
		var side := "L" if i==0 else "R"
		var sign := -1.0 if i==0 else 1.0
		var upper := _replace(model, model._arms[i], ["Oberarm"+side], [[Vector3(0.138,0.167,0.146),Vector3(0,-0.06,0)],[Vector3(0.117,0.092,0.119),Vector3(0,-0.154,0)]], material)
		var forearm := _find(model._forearms[i], Vector3(0.108,0.209,0.112), Vector3(0,-0.101,0))
		var sleeve: bool = forearm != null and forearm.material_override == model._shirt_material
		long = long or sleeve
		var lower := _replace(model, model._forearms[i], [("UnterarmLang" if sleeve else "UnterarmHaut")+side], [[Vector3(0.108,0.209,0.112),Vector3(0,-0.101,0)],[Vector3(0.115,0.101,0.123),Vector3(0,-0.226,-0.005)]], material)
		arms.append([upper,lower])
		_replace(model, model._thighs[i], ["Oberschenkel"+side], [[Vector3(0.15,0.35,0.19),Vector3(0,-0.17,0)],[Vector3(0.007,0.166,0.011),Vector3(sign*0.075,-0.137,-0.024)]], material)
		var shin := _replace(model, model._shins[i], ["Schienbein","SchuhStiefel" if uniformed else "SchuhSneaker"], [[Vector3(0.125,0.31,0.16),Vector3(0,-0.145,0)],[Vector3(0.15,0.113,0.25),Vector3(0,-0.353,-0.05)],[Vector3(0.152,0.024,0.252),Vector3(0,-0.409,-0.05)]], material)
		shins.append(shin)
	if torso and not uniformed:
		model.set_meta("torso_part", torso)
	if model._bare and shins.all(func(part): return part!=null):
		model.set_meta("shin_parts", shins)
		barefoot(model, model._outfit.get(&"shoes",&"")==&"")
	# Bar-Figuren haben eigene Ärmel.
	if not model.defer_texture and arms.all(func(pair: Array): return pair[0]!=null and pair[1]!=null):
		model.set_meta("arm_parts", arms)
		sleeves(model, long, long and model._style==2 and not uniformed, false)
	# Kopf und Haar teilen sich ein Mesh. Das Haar je nach Schnitt (siehe crew_model._build_face).
	var head: Node3D = model._head
	var hair := [[Vector3(0.244,0.063,0.246),Vector3(0,0.257,0.004)],[Vector3(0.227,0.043,0.196),Vector3(0.005,0.292,0.019)],
		[Vector3(0.071,0.049,0.023),Vector3(0.073,0.238,-0.111)],[Vector3(0.238,0.084,0.032),Vector3(0,0.211,0.103)]]
	var found := hair.map(func(entry: Array): return _find(head, entry[0], entry[1]) != null)
	var cut := ""
	var hair_boxes := []
	if found[0] and found[1] and found[2] and found[3]:
		cut = "Haar0"
		hair_boxes = hair
	elif found[0] and found[3]:
		cut = "Haar1"
		hair_boxes = [hair[0], hair[3]]
	elif found[3]:
		cut = "HaarHinten"
		hair_boxes = [hair[3]]
	var skull := [[Vector3(0.237,0.232,0.219),Vector3(0,0.156,0)],[Vector3(0.173,0.059,0.185),Vector3(0,0.052,-0.02)],
		[Vector3(0.027,0.058,0.047),Vector3(-0.122,0.147,0.011)],[Vector3(0.027,0.058,0.047),Vector3(0.122,0.147,0.011)]]
	if _replace(model, head, ["Kopf"]+([cut] if not cut.is_empty() else []), skull+hair_boxes, material) == null and not cut.is_empty():
		_replace(model, head, [cut], hair_boxes, material)


## Bar-Figuren mit Sanduhr-Oberkörper (cast_style.female_body): deren Boxen sind 3–6 mm größer als
## angegeben und haben eigene Farben für Oberteil und Hüfte.
static func _dress_female(model: Node3D, material: ShaderMaterial) -> void:
	var torso: Node3D = model._torso
	var hips: Node3D = model._hips
	var seat := _loose(hips, Vector3(0.40,0.17,0.25), Vector3(0,-0.012,0.012))
	var back := _loose(hips, Vector3(0.34,0.10,0.08), Vector3(0,-0.04,0.12))
	var chest := _loose(torso, Vector3(-1,0.15,0.225), Vector3(0,0.345,0))
	var waist := _loose(torso, Vector3(-1,0.12,0.18), Vector3(0,0.215,0))
	var belly := _loose(torso, Vector3(-1,0.10,0.205), Vector3(0,0.105,0))
	if not (seat and back and chest and waist and belly):
		return
	var bust_boxes: Array[MeshInstance3D] = []
	for child in torso.get_children():
		var box := child as MeshInstance3D
		if box and box.visible and box.mesh is BoxMesh and absf(absf(box.position.x)-0.07)<0.004 and (absf(box.position.y-0.30)<0.004 or absf(box.position.y-0.245)<0.004):
			bust_boxes.append(box)
	var frame := (chest.mesh as BoxMesh).size.x/0.354
	var bust := 1.0
	for box in bust_boxes:
		if absf(box.position.y-0.30)<0.004:
			bust = maxf(0.3, ((box.mesh as BoxMesh).size.z-0.004)/0.11)
	var own := material.duplicate() as ShaderMaterial
	own.set_meta("female_top", (chest.material_override as StandardMaterial3D).albedo_color)
	own.set_meta("female_lower", (seat.material_override as StandardMaterial3D).albedo_color)
	model.set_meta("crew_body_female", own)
	_apply_slots(model, own)
	var top_mesh := _mesh(["RumpfFrau"])
	var bust_mesh := _mesh(["BrustFrau"])
	var hip_mesh := _mesh(["BeckenFrau"])
	if not (top_mesh and bust_mesh and hip_mesh):
		return
	for box in [seat, back, chest, waist, belly]+bust_boxes:
		box.hide()
	_attach(model, torso, top_mesh, own, "Blender_RumpfFrau").scale.x = frame
	if not bust_boxes.is_empty():
		var chest_part := _attach(model, torso, bust_mesh, own, "Blender_BrustFrau")
		chest_part.position.z = -0.105-0.05*bust
		chest_part.scale = Vector3(frame, 1.0, bust)
	_attach(model, hips, hip_mesh, own, "Blender_BeckenFrau")


static func _attach(model: Node3D, joint: Node3D, mesh: ArrayMesh, material: ShaderMaterial, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = material
	part.set_meta("keep_live", true)
	if model.npc_render:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 160.0
	joint.add_child(part)
	return part


## Wie _find, aber mit Toleranz für die Polsterung der Bar-Teile; Größe -1 = beliebig.
static func _loose(parent: Node3D, size: Vector3, at: Vector3) -> MeshInstance3D:
	for child in parent.get_children():
		var mesh := child as MeshInstance3D
		if not mesh or not mesh.visible or not mesh.mesh is BoxMesh or mesh.position.distance_to(at)>0.004:
			continue
		var have := (mesh.mesh as BoxMesh).size
		var fits := true
		for axis in 3:
			if size[axis]>=0.0 and absf(have[axis]-size[axis])>0.008:
				fits = false
		if fits:
			return mesh
	return null


## Farben neu aus den Materialien der Figur lesen (z. B. nach einem Kleidungswechsel).
static func refresh(model: Node3D) -> void:
	if model.has_meta("crew_body"):
		_apply_slots(model, model.get_meta("crew_body"))
	if model.has_meta("crew_body_female"):
		_apply_slots(model, model.get_meta("crew_body_female"))


static func _apply_slots(model: Node3D, material: ShaderMaterial) -> void:
	var colors := PackedColorArray()
	colors.resize(SLOTS)
	var layers := PackedFloat32Array()
	layers.resize(SLOTS)
	var metals := PackedFloat32Array()
	metals.resize(SLOTS)
	var sources := {SKIN:model._skin_material, TOP:model._shirt_material, PANTS:model._pants_material, SHOE:model._leather_material,
		SOLE:model._sole_material, SEAM:model._seam_material, HAIR:model._hair_material, GLOVE:model._glove_material}
	for slot in SLOTS:
		var source: StandardMaterial3D = sources.get(slot)
		colors[slot] = source.albedo_color if source else Color.WHITE
		layers[slot] = float(Fabric.layer_of(source)) if source else 0.0
	if material.has_meta("female_top"):
		colors[TOP] = material.get_meta("female_top")
		colors[PANTS] = material.get_meta("female_lower")
		layers[PANTS] = Fabric.COTTON
	colors[METAL] = Color("#b9b2a4")
	metals[METAL] = 0.8
	colors[BELT] = Color("#2a1d17")
	layers[BELT] = Fabric.LEATHER
	if int(layers[PANTS]) == Fabric.SKIN:
		colors[BELT] = colors[PANTS]
		layers[BELT] = Fabric.SKIN
	colors[WHITE] = Color("#efe9de")
	layers[WHITE] = Fabric.COTTON
	colors[SKIN_DARK] = colors[SKIN].darkened(0.16)
	layers[SKIN_DARK] = Fabric.SKIN
	colors[TOP_DARK] = colors[TOP].darkened(0.06 if int(layers[TOP])==Fabric.SKIN else 0.22)
	layers[TOP_DARK] = layers[TOP]
	# Nähte: bei Jeans goldgelb, sonst eine Spur dunkler als der Stoff.
	colors[SEAM] = Color("#b88a4c") if int(layers[PANTS]) == Fabric.DENIM else colors[PANTS].darkened(0.04 if int(layers[PANTS]) == Fabric.SKIN else 0.28)
	layers[SEAM] = Fabric.COTTON
	# Uniform-Arrays mit source_color erwarten sRGB-Farben wie einzelne Uniforms.
	var as_vectors: Array[Vector3] = []
	for color in colors:
		as_vectors.append(Vector3(color.r, color.g, color.b))
	material.set_shader_parameter("slot_color", as_vectors)
	material.set_shader_parameter("slot_layer", layers)
	material.set_shader_parameter("slot_metal", metals)


## Ärmellänge, weiße Manschette (Anzug) und Handschuhe. Nur andere Farbplätze im selben Mesh, also keine
## zusätzlichen Draw Calls.
static func sleeves(model: Node3D, long: bool, suit: bool, gloves: bool) -> void:
	if not model.has_meta("arm_parts"):
		return
	var arms: Array = model.get_meta("arm_parts")
	for i in 2:
		var side := "L" if i==0 else "R"
		arms[i][0].mesh = _arm_mesh("Oberarm"+side, long, false, false)
		arms[i][1].mesh = _arm_mesh(("UnterarmLang" if long else "UnterarmHaut")+side, long, suit, gloves)


## Ohne Schuhe: ein nackter Fuß mit Zehen statt des Schuhs.
static func barefoot(model: Node3D, bare: bool) -> void:
	if not model.has_meta("shin_parts"):
		return
	const Props := preload("res://prop_mesh.gd")
	var shins: Array = model.get_meta("shin_parts")
	for i in 2:
		var boot: bool = preload("res://outfit_catalog.gd").item(model._outfit.get(&"shoes",&"")).get("form",&"")==&"boot"
		shins[i].mesh = _mesh(["Schienbein"] if bare else ["Schienbein","SchuhStiefel" if boot else "SchuhSneaker"])
		var foot: Node3D = model._shins[i].get_node_or_null("Fuss")
		if bare and not foot:
			foot = Props.pivot(model._shins[i],Vector3.ZERO)
			foot.name = "Fuss"
			Props.box(foot,Vector3(0.092,0.105,0.105),Vector3(0,-0.335,0.005),model._skin_material)
			Props.box(foot,Vector3(0.106,0.058,0.215),Vector3(0,-0.392,-0.045),model._skin_material)
			var inner := 1.0 if i==0 else -1.0
			for toe in 5:
				var size := 0.030 if toe==0 else 0.018
				Props.box(foot,Vector3(size,0.034-toe*0.002,0.040-toe*0.004),Vector3(inner*(0.038-(0.0 if toe==0 else 0.007+toe*0.0185)),-0.403,-0.168+toe*0.004),model._skin_material)
		if foot:
			foot.visible = bare


static func torso_cut(model: Node3D, buttoned: bool) -> void:
	if model.has_meta("torso_part"):
		model.get_meta("torso_part").mesh = _mesh(["RumpfHemd" if buttoned else "RumpfShirt"])


static func _arm_mesh(piece: String, long: bool, suit: bool, gloves: bool) -> ArrayMesh:
	var key := "%s/%d%d%d" % [piece,int(long),int(suit),int(gloves)]
	if _merged.has(key):
		return _merged[key]
	var arrays := _mesh([piece]).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out_points := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_colors := PackedColorArray()
	var upper := piece.begins_with("Oberarm")
	# Je Dreieck umfärben (eigene Ecken), sonst verlaufen die Farben ineinander.
	for t in range(0,indices.size(),3):
		var height := (points[indices[t]].y+points[indices[t+1]].y+points[indices[t+2]].y)/3.0
		var slot := int(colors[indices[t]].r*255.0+0.5)
		if upper and long and slot==SKIN:
			slot = TOP
		elif not upper:
			if gloves and slot in [SKIN,SKIN_DARK] and height<WRIST:
				slot = GLOVE
			elif suit and slot==TOP_DARK and height<WRIST:
				slot = WHITE
		for corner in 3:
			out_points.append(points[indices[t+corner]])
			out_normals.append(normals[indices[t+corner]])
			out_colors.append(Color(float(slot)/255.0,0,0,1))
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = out_points
	result[Mesh.ARRAY_NORMAL] = out_normals
	result[Mesh.ARRAY_COLOR] = out_colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result)
	_merged[key] = mesh
	return mesh


static func _find(parent: Node3D, size: Vector3, at: Vector3) -> MeshInstance3D:
	for child in parent.get_children():
		var mesh := child as MeshInstance3D
		if mesh and mesh.visible and mesh.mesh is BoxMesh and (mesh.mesh as BoxMesh).size.is_equal_approx(size) and mesh.position.distance_to(at) < 0.003:
			return mesh
	return null


## Versteckt alle genannten Boxen und hängt das Blender-Teil an – nur wenn alle Boxen noch sichtbar da sind.
static func _replace(model: Node3D, joint: Node3D, pieces: Array, boxes: Array, material: ShaderMaterial) -> MeshInstance3D:
	var targets: Array[MeshInstance3D] = []
	for entry in boxes:
		var box := _find(joint, entry[0], entry[1])
		if not box:
			return null
		targets.append(box)
	var mesh := _mesh(pieces)
	if not mesh:
		return null
	for box in targets:
		box.hide()
	var part := MeshInstance3D.new()
	part.name = "Blender_" + "_".join(pieces)
	part.mesh = mesh
	part.material_override = material
	part.set_meta("keep_live", true)
	if model.npc_render:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 160.0
	joint.add_child(part)
	# Schlanke Glieder (cast_style.female_body) skalieren die Boxen, nicht die Gelenke.
	part.scale = targets[0].scale
	return part


static func _mesh(pieces: Array) -> ArrayMesh:
	var key := "+".join(pieces)
	if _merged.has(key):
		return _merged[key]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for piece in pieces:
		if not _pieces.has(piece):
			_merged[key] = null
			return null
		for part: Array in _pieces[piece]:
			var offset := vertices.size()
			vertices.append_array(part[0])
			normals.append_array(part[1])
			colors.append_array(part[2])
			for index in part[3]:
				indices.append(index + offset)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_merged[key] = mesh
	return mesh


## Alle Flächen eines Teils, in Koordinaten der Wurzel, mit dem Farbplatz aus dem Materialnamen "Slot.N".
static func _piece_arrays(piece: Node) -> Array:
	var result := []
	for node in piece.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var pose := Transform3D.IDENTITY
		var walk: Node = instance
		while walk != piece:
			pose = (walk as Node3D).transform * pose
			walk = walk.get_parent()
		var mesh := instance.mesh
		for surface in mesh.get_surface_count():
			var source := mesh.surface_get_material(surface)
			var label := source.resource_name if source else ""
			var slot := int(label.get_slice(".", 1)) if label.begins_with("Slot") else 0
			var arrays := mesh.surface_get_arrays(surface)
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			for v in arrays[Mesh.ARRAY_VERTEX]:
				points.append(pose * v)
			for n in arrays[Mesh.ARRAY_NORMAL]:
				normals.append((pose.basis * n).normalized())
			var colors := PackedColorArray()
			colors.resize(points.size())
			colors.fill(Color(float(slot) / 255.0, 0, 0, 1))
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			result.append([points, normals, colors, indices])
	return result
