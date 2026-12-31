extends Node3D
## Lagerplatz in einem Möbel: verhält sich für das Menü wie ein Kofferraum. Der Inhalt steht beim Haus im Spielstand.

const Trunk := preload("res://home_storage.gd")
var world: Node3D
var key := ""
var id := 0
var title := ""
var storage: Node


func setup(host: Node3D, house: String, entry: Dictionary, spec: Array) -> void:
	world = host
	key = house
	id = int(entry.id)
	title = spec[2]
	add_to_group("home_box")
	storage = Trunk.new()
	storage.name = "Storage"
	add_child(storage)
	storage.inventory.width = spec[0]
	storage.inventory.height = spec[1]
	storage.inventory.slots.assign(entry.get("slots",[]).duplicate(true))
	storage.inventory.stack_medicine()
	global_position = entry.at
	if multiplayer.is_server():
		storage.changed.connect(_keep)


func world_site() -> Node3D:
	return world.field_site


func cargo_position() -> Vector3:
	return Vector3.ZERO


func _keep() -> void:
	for entry: Dictionary in world.property_owners.get(key,{}).get("furniture",[]):
		if int(entry.get("id",0))==id:
			entry.slots = storage.inventory.slots.duplicate(true)
