extends RefCounted
## Lädt die Blender-Modelle (glTF) für das Zentralamt.
## Quellen: art/blender/*.blend (Builder-Skripte daneben).
## Fehlt eine .glb-Datei, geben alle Funktionen null/false zurück und die Skripte bauen ihre Box-Variante.
##
## Materialien aus Blender werden nach Namen auf den texturierten Oberflächen-Shader umgestellt
## (surface.gdshader). Glas und leuchtende Materialien bleiben, wie sie sind.

const DIR := "res://heist_central/models/"
const SurfaceShader := preload("res://heist_central/surface.gdshader")
const DETAIL := preload("res://heist_central/textures/surface_detail.png")
const NORMAL := preload("res://heist_central/textures/surface_normal.png")
## Blender-Materialname -> Texturebene (siehe surface.gdshaderinc).
const MATERIAL_LAYERS := {
	"Lack":0,"Industriegelb":0,"Signalrot":0,"Kuehlmittelblau":0,"Schlauch":0,"Warnschwarz":10,"Saeulenrot":0,
	"Eiche":1,"Nussbaum":1,"Eiche hell":1,
	"Holz dunkel":2,"Mahagoni":2,
	"Putz":4,"Sandstein":6,"Stein":6,"Beton":6,"Zink":7,
	"Messing":9,"Messing alt":9,"Messing dunkel":9,"Gold":9,"Gold dunkel":9,"Bronze":9,
	"Eisen":10,"Tresorstahl":10,"Stahl dunkel":10,"Stahl":10,"Gusseisen":10,"Chrom":10,"Autolack":0,
	"Stoff rot":11,"Samt":11,"Leder":11,"Leder gruen":11,"Polster":11,"Fahne":11,"Gummi":0,
	"Zifferblatt":15,"Papier":15,"Papier alt":15,"Karton":15,"Tinte":0,
	"Ordner rot":0,"Ordner blau":0,"Ordner ocker":0,"Ordner gruen":0,"Ordner violett":0,
	"Laub":14,"Laub hell":14,"Gemaelde":0,
}

## Kleinteile brauchen keine Sichtweite von 1,4 km.
const RANGES := {"Baluster":70.0,"Pfosten":110.0,"Buch":45.0,"Rechenmaschine":45.0,"Papierkorb":45.0,
	"Bankerlampe":60.0,"Stuhl":90.0,"Wandlampe":60.0}

static var _scenes := {}
static var _meshes := {}
static var _converted := {}


static func scene(file: String) -> PackedScene:
	if _scenes.has(file):
		return _scenes[file]
	var path := DIR+file+".glb"
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path) as PackedScene
	_scenes[file] = packed
	return packed


static func exists(file: String) -> bool:
	return scene(file)!=null


## Ganze Datei als Node3D (Wurzel der glTF-Szene), Materialien bereits texturiert.
static func instance(file: String) -> Node3D:
	var packed := scene(file)
	if not packed:
		return null
	var root := packed.instantiate() as Node3D
	for mesh_node in root.find_children("*","MeshInstance3D",true,false):
		prepare(mesh_node.mesh)
	return root


## Einzelnes benanntes Teil aus einer Datei, mit Kindern, ohne eigene Verschiebung.
static func part(file: String,piece: String) -> Node3D:
	var root := instance(file)
	if not root:
		return null
	var node := root.find_child(piece,true,false) as Node3D
	if node:
		_disown(node)
		node.get_parent().remove_child(node)
		node.transform = Transform3D.IDENTITY
	root.free()
	return node


## Mesh eines statischen Teils samt Versatz zum Drehpunkt des Teils: [Mesh, Transform3D] oder [].
static func mesh_of(file: String,piece: String) -> Array:
	var key := file+"/"+piece
	if _meshes.has(key):
		return _meshes[key]
	var result := []
	var root := instance(file)
	if root:
		var node := root.find_child(piece,true,false) as Node3D
		if node:
			var mesh_node: MeshInstance3D = node if node is MeshInstance3D else node.find_child("*_Mesh",true,false) as MeshInstance3D
			if not mesh_node:
				var found := node.find_children("*","MeshInstance3D",true,false)
				mesh_node = found[0] if not found.is_empty() else null
			if mesh_node:
				var offset := Transform3D.IDENTITY
				var walker: Node = mesh_node
				while walker and walker!=node:
					offset = (walker as Node3D).transform*offset
					walker = walker.get_parent()
				result = [mesh_node.mesh,offset]
		root.free()
	_meshes[key] = result
	return result


## Platzhalter für ein statisches Modell. Materials.compact() setzt alle Platzhalter eines Raums
## als MultiMesh je Modell ein (ein Draw Call pro Material statt pro Möbelstück).
static func slot(parent: Node3D,file: String,piece: String,at: Transform3D) -> bool:
	if mesh_of(file,piece).is_empty():
		return false
	var marker := Node3D.new()
	marker.set_meta("model_slot",[file,piece])
	parent.add_child(marker)
	marker.transform = at
	return true


static func flush_slots(room: Node3D) -> Array[MultiMeshInstance3D]:
	var groups := {}
	_gather(room,Transform3D.IDENTITY,groups)
	var created: Array[MultiMeshInstance3D] = []
	for key in groups:
		var entries: Array = groups[key]
		var info: Array = mesh_of(key[0],key[1])
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = info[0]
		multi.instance_count = entries.size()
		for i in entries.size():
			multi.set_instance_transform(i,entries[i]*info[1])
		var visual := MultiMeshInstance3D.new()
		visual.name = "%s_%s" % [key[0],key[1]]
		visual.multimesh = multi
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.set_meta("max_range",RANGES.get(key[1],0.0))
		room.add_child(visual)
		created.append(visual)
	return created


static func _gather(root: Node,pose: Transform3D,groups: Dictionary) -> void:
	for child in root.get_children():
		if not child is Node3D or child is MultiMeshInstance3D:
			continue
		var at: Transform3D = pose*(child as Node3D).transform
		if child.has_meta("model_slot"):
			var key: Array = child.get_meta("model_slot")
			if not groups.has(key):
				groups[key] = []
			groups[key].append(at)
			child.queue_free()
			child.remove_meta("model_slot")
		else:
			_gather(child,at,groups)


## Stellt die Materialien eines importierten Meshes auf den texturierten Shader um (einmal je Mesh).
static func prepare(mesh: Mesh) -> void:
	if not mesh or mesh.has_meta("surfaced"):
		return
	mesh.set_meta("surfaced",true)
	for i in mesh.get_surface_count():
		var source := mesh.surface_get_material(i) as StandardMaterial3D
		if source:
			mesh.surface_set_material(i,surface_for(source))


static func surface_for(source: StandardMaterial3D) -> Material:
	if _converted.has(source):
		return _converted[source]
	var result: Material = source
	var name := source.resource_name
	if MATERIAL_LAYERS.has(name) and source.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not source.emission_enabled:
		var material := ShaderMaterial.new()
		material.shader = SurfaceShader
		material.resource_name = name
		material.set_shader_parameter("surface_detail",DETAIL)
		material.set_shader_parameter("surface_normal",NORMAL)
		material.set_shader_parameter("from_instance",false)
		material.set_shader_parameter("object_space",true)
		# Gleiche Helligkeit wie die zusammengefassten Boxen, die das Modell ersetzt (Farbe ohne sRGB-Umrechnung).
		material.set_shader_parameter("tint",source.albedo_color)
		material.set_shader_parameter("layer",float(MATERIAL_LAYERS[name]))
		material.set_shader_parameter("metallic_override",source.metallic)
		material.set_shader_parameter("roughness_override",source.roughness)
		result = material
	_converted[source] = result
	return result


static func _disown(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_disown(child)
