extends Node3D
## Mit der Schusswaffe wegstoßen (mittlere Maustaste, Aktion "kick"): alle, die dicht vor einem stehen, taumeln zurück.
## Tut nicht weh, verschafft aber Platz. Wer pausenlos stößt, wird müde und stößt langsamer. Geht auch beim Nachladen.
## Der Host entscheidet, wen es trifft; solange jemand taumelt, ruht sein übriges Verhalten (county_security.gd pose_subdued).

const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
const REACH := 2.7
const WIDE := 0.30
const MOST := 8

var world: Node3D
## Figur -> [bis wann, wie lange, Richtung]
var reels := {}
var tired := 0.0
var _ready_at := 0.0
var _last := {}


func setup(host: Node3D) -> void:
	world = host
	name = "GunShove"


func reset_session() -> void:
	reels.clear()
	_last.clear()
	tired = 0.0
	_ready_at = 0.0


func _now() -> float:
	return world.clock.seconds()


func _process(delta: float) -> void:
	tired = maxf(0.0,tired-delta*0.26)


## Eigener Spieler drückt die Taste.
func push(player: CharacterBody3D) -> bool:
	var gear: Node = player.gear
	if not gear.equipped or gear.customizing or gear.dragging() or player.car_pose>0.03 or player.health<=0 or gear.deploying or gear.rig.action not in [&"",&"reload",&"reload_shell",&"inspect"]:
		return false
	if _now()<_ready_at:
		return true
	_ready_at = _now()+lerpf(0.44,1.25,smoothstep(0.55,1.0,tired))
	tired = minf(1.0,tired+0.24)
	gear.rig.shove = 1.0
	player.model.shove = 1.0
	Sounds.play_effect(self,&"heavy_swing",-9.0,1.15)
	var way := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	if multiplayer.is_server():
		_resolve(multiplayer.get_unique_id(),way)
	else:
		_ask.rpc_id(1,way)
	return true


@rpc("any_peer","call_remote","reliable")
func _ask(way: Vector3) -> void:
	if multiplayer.is_server() and way.is_finite() and way.length()>0.5:
		_resolve(multiplayer.get_remote_sender_id(),way.slide(Vector3.UP).normalized())


func _resolve(peer: int, way: Vector3) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03 or _now()<float(_last.get(peer,-9.0))+0.36:
		return
	_last[peer] = _now()
	if not multiplayer.get_peers().is_empty():
		_seen.rpc(peer)
	var from := player.global_position-Vector3.UP*0.92
	var found := []
	for actor in get_tree().get_nodes_in_group("county_actor"):
		if not actor is Citizen or actor.health<=0 or actor.ko!=0 or not actor.visible or is_instance_valid(actor.seated_car) or actor.execution_pose.x>=0.0 or actor.is_injured():
			continue
		var apart: Vector3 = actor.global_position-from
		if absf(apart.y)>1.6:
			continue
		apart.y = 0.0
		var gap := apart.length()
		if gap>REACH or gap>0.55 and way.dot(apart/gap)<WIDE:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from+Vector3.UP*1.1,actor.global_position+Vector3.UP*1.1,1,[player.get_rid(),actor.get_rid()])
		var wall := get_world_3d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty() and not wall.collider is Citizen:
			continue
		found.append([gap,actor,(way*0.55+apart/maxf(gap,0.05)).normalized()])
	found.sort_custom(func(a,b): return a[0]<b[0])
	for row: Array in found.slice(0,MOST):
		var actor: Citizen = row[1]
		var tough: bool = actor.has_meta("boss") or actor.has_meta("ghost")
		var secs := 0.42 if tough else 1.05
		var push_by: Vector3 = row[2]*(3.4 if tough else 6.6)
		_reel(world.get_path_to(actor),push_by,secs)
		if not multiplayer.get_peers().is_empty():
			_reel.rpc(world.get_path_to(actor),push_by,secs)
		actor.last_attacker = peer
		var fought := false
		for other in world.brawl.fights:
			if world.brawl.fights[other].get("foe")==actor:
				fought = true
				world.brawl._set_beat(other,"stagger",0,0,secs+0.25)
		if actor.uniform:
			world.population.actor_hurt(actor,peer)
		elif not fought and actor.defense_peer!=peer and actor.reports_to_police() and world.extras.record_of(actor).is_empty():
			world.knockout.scare(actor,peer)


@rpc("authority","call_remote","unreliable")
func _seen(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and peer!=multiplayer.get_unique_id():
		player.model.shove = 1.0
		Sounds.play_at(self,&"heavy_swing",player.global_position,12.0,-9.0,1.15)


@rpc("authority","call_remote","reliable")
func _reel(path: NodePath, push_by: Vector3, secs: float) -> void:
	var actor := world.get_node_or_null(path) as Citizen
	if not actor or not push_by.is_finite():
		return
	reels[actor] = [_now()+secs,secs,push_by]
	actor.knock = push_by
	actor.strike = 0.0
	Sounds.play_at(self,&"club_hit",actor.global_position+Vector3.UP*1.1,16.0,-7.0,randf_range(0.8,0.95))


## Taumelt diese Figur? Dann übernimmt das hier ihre Haltung und alles andere wartet.
func holds(actor: Citizen, delta: float) -> bool:
	if reels.is_empty() or not reels.has(actor):
		return false
	var row: Array = reels[actor]
	var left: float = float(row[0])-_now()
	if left<=0.0 or left>float(row[1])+0.5 or actor.health<=0 or actor.ko!=0:
		reels.erase(actor)
		actor.brawl = Vector3.ZERO
		return false
	var share := 1.0-left/float(row[1])
	actor.brawl = Vector3(9.0,0.0,0.8)
	actor.strike = 0.0
	var had: bool = actor.armed
	actor.armed = false
	actor.keep_facing = true
	var back: Vector3 = -(row[2] as Vector3).slide(Vector3.UP).normalized()
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-back.x,-back.z),1.0-exp(-10.0*delta))
	actor.pose(delta,actor.knock*delta*0.8,"Taumelt",false)
	actor.keep_facing = false
	actor.armed = had
	if is_instance_valid(actor.body):
		var lean := sin(PI*minf(1.0,share*1.15))
		actor.body._torso.rotation.x += 0.42*lean
		actor.body._head.rotation.x += 0.22*lean
		actor.body._torso.rotation.z += 0.16*lean*(1.0 if actor.get_instance_id()%2==0 else -1.0)
	return true
