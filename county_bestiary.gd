extends Node
## Meldet dem Schützen, welchen Gegner er besiegt hat (Einträge: bestiary.gd).

const Beasts := preload("res://bestiary.gd")
var world: Node3D


func setup(host: Node3D) -> void:
	world = host


## Host: Diese Figur ist gerade gestorben.
func fallen(actor: Node3D) -> void:
	var peer: int = actor.last_attacker
	if peer<=0 or not multiplayer.is_server():
		return
	var id := Beasts.kind_of(actor,world)
	if id!=&"":
		award(peer,id)


func award(peer: int, id: StringName) -> void:
	if peer==multiplayer.get_unique_id():
		_beaten(id)
	elif peer in multiplayer.get_peers():
		_beaten.rpc_id(peer,id)


@rpc("authority","call_remote","reliable")
func _beaten(id: StringName) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player:
		return
	preload("res://encyclopedia.gd").use(str(player.appearance.get("id","")))
	if Beasts.beat(id):
		player.gear.notice("Neuer Gegner in der Enzyklopädie: "+Beasts.entry(id).name)
