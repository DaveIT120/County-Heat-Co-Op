extends Node3D
## Was nach dem eigenen Tod liegen bleibt. Der Host merkt sich je Spieler die fallen gelassenen Sachen und würfelt,
## ob die Polizei sie später einsammelt. Auf der Karte: weißer Totenkopf = liegt noch da, roter = Polizei hat alles.

enum State { NONE, WAITING, TAKEN }
const TAKE_CHANCE := 0.75
## Vorsprung in Sekunden, um die Sachen selbst zu holen.
const HEAD_START := Vector2(75.0,140.0)
## Solange ein Spieler so nah ist, sammelt niemand etwas ein.
const CLEAR_RANGE := 40.0

var world: Node3D
## Eigener letzter Tod, für die Karte.
var state := State.NONE
var at := Vector3.INF
var _open := {}
var _records := {}
var _tick := 0.0


func setup(host: Node3D) -> void:
	world = host


## Rund um player_gear.drop_death_items: Alles, was dazwischen fällt, gehört zu diesem Tod.
func begin() -> void:
	if multiplayer.is_server():
		_open[multiplayer.get_unique_id()] = []
	else:
		_request_begin.rpc_id(1)


func finish(spot: Vector3) -> void:
	if multiplayer.is_server():
		_finish(multiplayer.get_unique_id(),spot)
	else:
		_request_finish.rpc_id(1,spot)


@rpc("any_peer","call_remote","reliable")
func _request_begin() -> void:
	if multiplayer.is_server():
		_open[multiplayer.get_remote_sender_id()] = []


@rpc("any_peer","call_remote","reliable")
func _request_finish(spot: Vector3) -> void:
	if multiplayer.is_server() and spot.is_finite():
		_finish(multiplayer.get_remote_sender_id(),spot)


## Host: field_site meldet jeden fallen gelassenen Gegenstand.
func dropped(peer: int, action: StringName) -> void:
	if _open.has(peer):
		_open[peer].append(action)


func _finish(peer: int, spot: Vector3) -> void:
	var actions: Array = _open.get(peer,[])
	_open.erase(peer)
	var earlier: Dictionary = _records.get(peer,{})
	if not earlier.is_empty() and earlier.at.distance_to(spot)<4.0:
		# Die Kleidung kommt erst beim Aufwachen dazu und gehört zum selben Tod.
		earlier.actions.append_array(actions)
		return
	if actions.is_empty() and not earlier.is_empty():
		return
	_records.erase(peer)
	if actions.is_empty():
		_tell(peer,State.NONE,Vector3.INF)
		return
	var due := INF
	if randf()<TAKE_CHANCE:
		due = world.clock.seconds()+randf_range(HEAD_START.x,HEAD_START.y)
	_records[peer] = {"at":spot,"actions":actions,"due":due}
	_tell(peer,State.WAITING,spot)


func _process(delta: float) -> void:
	if _records.is_empty() or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var field: Node3D = world.field_site
	for peer: int in _records.keys():
		var record: Dictionary = _records[peer]
		record.actions = record.actions.filter(func(action): return field._pickups.has(action))
		if record.actions.is_empty():
			# Alles wieder geholt (oder jemand anderes war schneller).
			_records.erase(peer)
			_tell(peer,State.NONE,Vector3.INF)
		elif world.clock.seconds()>=record.due and not _watched(record.at):
			for action: StringName in record.actions:
				if not field._pickup_claims.has(action):
					field._consume_pickup(action,field._pickups[action].quantity)
			record.actions = record.actions.filter(func(action): return field._pickups.has(action))
			if record.actions.is_empty():
				_records.erase(peer)
				_tell(peer,State.TAKEN,record.at)


func _watched(spot: Vector3) -> bool:
	for player in world.players.get_children():
		if player.health>0 and player.global_position.distance_squared_to(spot)<CLEAR_RANGE*CLEAR_RANGE:
			return true
	return false


func _tell(peer: int, next: int, spot: Vector3) -> void:
	if peer==multiplayer.get_unique_id():
		_show(next,spot)
	elif peer in multiplayer.get_peers():
		_show.rpc_id(peer,next,spot)


@rpc("authority","call_remote","reliable")
func _show(next: int, spot: Vector3) -> void:
	state = next
	at = spot
	if next==State.TAKEN:
		var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
		if player and player.gear:
			player.gear.notice("Die Polizei hat deine Sachen eingesammelt.")


func tint() -> Color:
	return Color("#ff4a45") if state==State.TAKEN else Color("#f7f9f6")


func caption() -> String:
	return "Von der Polizei eingesammelt" if state==State.TAKEN else "Deine Sachen"


func reset_session() -> void:
	_open.clear()
	_records.clear()
	state = State.NONE
	at = Vector3.INF


## Totenkopf für Karte und Legende.
static func draw_skull(canvas: CanvasItem, spot: Vector2, color: Color, size := 1.0) -> void:
	var dark := Color("#121b20")
	canvas.draw_circle(spot+Vector2(0,-1.2)*size,8.2*size,dark)
	canvas.draw_rect(Rect2(spot+Vector2(-5.0,2.0)*size,Vector2(10.0,6.8)*size),dark)
	canvas.draw_circle(spot+Vector2(0,-1.2)*size,6.4*size,color)
	canvas.draw_rect(Rect2(spot+Vector2(-3.6,3.0)*size,Vector2(7.2,4.4)*size),color)
	for side in [-1.0,1.0]:
		canvas.draw_circle(spot+Vector2(side*2.6,-0.8)*size,1.8*size,dark)
		canvas.draw_line(spot+Vector2(side*1.2,4.6)*size,spot+Vector2(side*1.2,7.4)*size,dark,0.9*size)
	canvas.draw_colored_polygon(PackedVector2Array([spot+Vector2(0,1.0)*size,spot+Vector2(1.1,3.1)*size,spot+Vector2(-1.1,3.1)*size]),dark)
