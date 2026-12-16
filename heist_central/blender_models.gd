extends RefCounted
## Lädt die Blender-Modelle (glTF) für das Zentralamt.
## Quelle: art/blender/heist_hero_props.blend (Builder: art/blender/heist_props.py).
## Fehlt eine .glb-Datei, geben alle Funktionen null zurück und die Skripte bauen ihre Box-Variante.

const DIR := "res://heist_central/models/"
static var _scenes := {}


static func scene(file: String) -> PackedScene:
	if _scenes.has(file):
		return _scenes[file]
	var path := DIR+file+".glb"
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path) as PackedScene
	_scenes[file] = packed
	return packed


## Ganze Datei als Node3D (Wurzel der glTF-Szene).
static func instance(file: String) -> Node3D:
	var packed := scene(file)
	if not packed:
		return null
	return packed.instantiate() as Node3D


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


static func _disown(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_disown(child)
