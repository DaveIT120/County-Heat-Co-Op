extends Node
## Meldet dem Schützen, welchen Gegner er besiegt hat, und merkt sich, welche Zivilisten man schon gesehen hat: mit
## eigenen Augen, durchs Lüftungsgitter oder weil man sie umgebracht hat (Einträge: bestiary.gd).

const Beasts := preload("res://bestiary.gd")
const Vision := preload("res://county_vision.gd")
const Voices := preload("res://voice_bank.gd")
const SIGHT := 16.0
var world: Node3D
var _tick := 0.0


func setup(host: Node3D) -> void:
	world = host


## Host: Diese Figur ist gerade gestorben.
func fallen(actor: Node3D) -> void:
	var peer: int = actor.last_attacker
	if peer<=0 or not multiplayer.is_server():
		return
	var id := Beasts.kind_of(actor,world)
	if id==&"":
		id = Beasts.civil_kind(actor,world)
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
	if Beasts.CIVILIANS.has(id):
		_meet(id)
	elif Beasts.beat(id):
		player.gear.notice("Neuer Gegner in der Enzyklopädie: "+Beasts.entry(id).name)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or not world or not world.in_game or Voices.scene:
		return
	_tick = 0.3
	if Beasts.civil_progress().x>=Beasts.CIVILIANS.size():
		return
	_look()


## Der Blick aus der gerade benutzten Kamera, also auch durchs Gitter eines Schachts.
func _look() -> void:
	var camera := get_viewport().get_camera_3d()
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not camera or not player or player.health<=0 or world._active_panel!=null:
		return
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	for actor in get_tree().get_nodes_in_group("county_actor"):
		var gap: Vector3 = actor.global_position+Vector3.UP*1.3-eye
		if gap.length_squared()>SIGHT*SIGHT or ahead.dot(gap.normalized())<0.80 or not actor.is_visible_in_tree():
			continue
		var id := Beasts.civil_kind(actor,world)
		if id==&"" or Beasts.seen(id) or not Vision._sight_ray(eye,eye+gap,world.get_world_3d().direct_space_state,[player.get_rid(),actor.get_rid()]).is_empty():
			continue
		_meet(id)
		return


func _meet(id: StringName) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player and Beasts.meet(id):
		player.gear.notice("Neu in der Enzyklopädie: "+Beasts.entry(id).name)


## Einem SCP begegnet (facility/horror.gd, facility/wonders.gd), nur auf dem eigenen Rechner.
func meet_scp(number: String) -> void:
	_meet(StringName("scp_"+number))


## Personal, Einheit, Gruppe oder Ratsmitglied in der Anlage zum ersten Mal gesehen
func meet_team(title: String) -> void:
	_meet(StringName("team_"+title))


func enter_site() -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player and Beasts.visit_site():
		player.gear.notice("Neue Seiten in der Enzyklopädie: SCPs und Einheiten")
