extends Node3D

const Crew := preload("res://crew_model.gd")
const Colors := ["#743b55","#3b6170","#526449","#716184","#a17753","#363545"]
const ROUTES := [
	[Vector2(-3,12),Vector2(-3,-8),Vector2(0,-11),Vector2(0,12)],
	[Vector2(1,-11),Vector2(1,11),Vector2(-6,11),Vector2(-6,-11)],
	[Vector2(-9,-12),Vector2(9,-12),Vector2(9,-8),Vector2(-9,-8)]
]

var casino: Node
var site: Node3D
var _floor := -1
var _check := 0.0
var _walkers: Array[Dictionary] = []
var _players: Array[Dictionary] = []


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		_stream()
	for record in _walkers:
		var actor: Node3D = record.actor
		var point: Vector2 = record.route[record.step]
		var at := Vector2(actor.position.x,actor.position.z)
		var heading := at.direction_to(point)
		var motion := Vector2(0,-float(record.speed))
		if at.distance_squared_to(point) < 0.17:
			record.step = (record.step + 1) % record.route.size()
		else:
			var next := at.move_toward(point,record.speed * delta)
			actor.position.x = next.x
			actor.position.z = next.y
			actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-heading.x,-heading.y),1.0-exp(-7.0*delta))
		actor.animate(delta,motion,true,0.0,0.0,0.0)
	for record in _players:
		record.wait -= delta
		var station: Node3D = record.station
		var in_use: bool = casino.current_station == casino.get_path_to(station)
		record.actor.visible = not in_use
		if record.wait > 0.0 or casino.entry.transitioning() or in_use:
			continue
		record.wait = 4.0 + record.offset
		if station.game == 1:
			station.present({"symbols":[randi_range(0,3),randi_range(0,3),randi_range(0,3)]})
		else:
			station.present({"hand":[4,17],"dealer":[11,-1],"fresh":true})


func _stream() -> void:
	var local := casino.world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	var next := -1
	if is_instance_valid(local) and local.health > 0 and site.inside_footprint(local.global_position,-0.10):
		var height: float = site.to_local(local.global_position).y
		var roof: float = site.floor_height(site.storeys+1)
		if height > 0.0 and height < roof:
			next = site.floor_for(local.global_position-Vector3.UP*0.68)
	if _floor == next:
		return
	_clear()
	_floor = next
	if _floor < 0 or _floor == site.storeys:
		return
	var y: float = site.floor_height(_floor)
	for index in ROUTES.size():
		var route: Array = ROUTES[index]
		var pos: Vector2 = route[index]
		var actor := _person(index,Vector3(pos.x,y+0.86,pos.y))
		_walkers.append({"actor":actor,"route":route,"step":(index+1)%route.size(),"speed":1.1 + index*0.25})
	for index in 4:
		var game := 0 if index == 3 else 1
		var row := 1 if game == 0 else index + 2
		var station := site.get_node_or_null("CasinoStation_%d_%d_%d" % [_floor,game,row]) as Node3D
		if not station:
			continue
		var local_pos: Vector3 = site.to_local(station.to_global(Vector3(0,0.78,0.12)))
		var actor := _person(index+2,local_pos)
		actor.global_rotation.y = station.global_rotation.y
		actor.dealer_pose(0.55,0.38)
		_players.append({"actor":actor,"station":station,"wait":1.25+index*0.85,"offset":index*0.75})


func _person(index: int, at: Vector3) -> Node3D:
	var actor := Crew.new()
	actor.position = at
	add_child(actor)
	actor.npc_render = true
	actor.build(Color(Colors[index%Colors.size()]),false,"",{"style":1+index%2,"skin":index%5})
	return actor


func _clear() -> void:
	for record in _players:
		var station: Node3D = record.station
		if casino.current_station != casino.get_path_to(station):
			station.clear_cards()
	_players.clear()
	_walkers.clear()
	for actor in get_children():
		remove_child(actor)
		actor.queue_free()
