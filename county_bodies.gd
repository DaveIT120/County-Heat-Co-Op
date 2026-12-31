extends Node3D
## Leichen, die man wegtragen und verstecken kann. Der Host führt die Liste; wer trägt, wird an alle
## gemeldet, die Haltung rechnet jeder Rechner aus dem Träger. Liegende Leichen bleiben, bis alle Spieler
## weiter weg sind, als Bewohner sichtbar bleiben (county_population.gd, 200 m).
##
## Kosten: Liegt eine Leiche still, sind ihre Körper eingefroren und die Teile zu einem MultiMesh
## zusammengefasst (county_ragdoll.gd). Gerechnet wird nur für die eine, die gerade jemand trägt.

const Ragdoll := preload("res://county_ragdoll.gd")
const Sounds := preload("res://field_audio.gd")
const KEEP_RANGE := 200.0
const LIMIT := 24
const REACH := 1.55
const FEET := 0.8
## Haltung beim Tragen, ab dem Boden unter dem Träger, Blick nach -Z: Rücken an der Brust des Trägers,
## Beine schleifen nach.
const HIPS := Vector3(0,0.60,-0.60)

var world: Node3D
var _bodies := {}
var _sweep := 0.0
var _count := 0
var _latest := ""
static var _frames := {}


func setup(owner: Node3D) -> void:
	world = owner
	# Nach den Spielern, sonst hinkt die Leiche ein Bild hinterher.
	process_physics_priority = 20
	if _frames.is_empty():
		_build_frames()


func reset_session() -> void:
	_bodies.clear()
	culprits.clear()


static func _build_frames() -> void:
	var hips := Transform3D(Basis(Vector3.RIGHT,0.06),HIPS)
	var torso := hips*Transform3D(Basis(Vector3.RIGHT,0.42),Vector3.ZERO)
	_frames["torso"] = torso
	_frames["head"] = torso*Transform3D(Basis.from_euler(Vector3(-0.85,0.12,0.22)),Vector3(0,0.45,0))
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var arm := torso*Transform3D(Basis.from_euler(Vector3(0.10,0,side*0.62)),Vector3(side*0.275,0.35,0))
		_frames["arm%d" % index] = arm
		_frames["forearm%d" % index] = arm*Transform3D(Basis.from_euler(Vector3(0.25,0,-side*0.55)),Vector3(0,-0.191,0))
		var thigh := hips*Transform3D(Basis.from_euler(Vector3(0.95+index*0.10,0,side*0.07)),Vector3(side*0.09,-0.09,0))
		_frames["thigh%d" % index] = thigh
		_frames["shin%d" % index] = thigh*Transform3D(Basis(Vector3.RIGHT,-0.55-index*0.12),Vector3(0,-0.34,0))


# ---------------------------------------------------------------- Liste

func new_id(actor: Node) -> String:
	_count += 1
	_latest = "%s#%d" % [actor.name,_count]
	var kind: StringName = world.knockout.culprit_kind(actor)
	if kind!=&"":
		culprits[_latest] = kind
		if kind!=&"crooked":
			# Um einen toten Dieb macht niemand ein Verbrechen.
			quiet[_latest] = true
	return _latest


## Nur Host: Körper, für die die Polizei zahlt (Dieb, Mörder …), siehe county_tipoff.gd.
var culprits := {}
## Leichen, nach denen kein Hahn kräht (Bandenleute).
var quiet := {}


func latest() -> String:
	return _latest


## Jeder Rechner meldet seine Kopie der Leiche unter derselben Kennung an.
func adopt(id: String, corpse: Node3D, killer: int) -> void:
	corpse.managed = true
	corpse.landed.connect(_landed.bind(id))
	corpse.rested.connect(_rested.bind(id))
	_bodies[id] = {"corpse":corpse,"carrier":0,"killer":killer,"share":0.0,"stride":0.0}
	if multiplayer.is_server():
		if not quiet.has(id):
			world.gore.add_scene(corpse.resting_place(),killer,id)
		_make_room()


## Kein Toter, sondern ein Festgenommener (county_knockout.gd).
func alive(id: String) -> bool:
	var data: Dictionary = _bodies.get(id,{})
	return not data.is_empty() and is_instance_valid(data.corpse) and data.corpse.has_meta("alive")


func place(id: String) -> Vector3:
	var data: Dictionary = _bodies.get(id,{})
	if is_instance_valid(data.get("car")):
		return data.car.global_position
	return data.corpse.resting_place() if not data.is_empty() and is_instance_valid(data.corpse) else Vector3.INF


func carried_by(peer: int) -> String:
	for id in _bodies:
		if _bodies[id].carrier==peer:
			return id
	return ""


func carrying(peer: int) -> bool:
	return not _bodies.is_empty() and carried_by(peer)!=""


## Leiche, die der Spieler greifen kann.
func reachable(player: Node3D) -> String:
	var feet := player.global_position-Vector3.UP*FEET
	var best := ""
	var nearest := REACH
	for id in _bodies:
		var data: Dictionary = _bodies[id]
		if data.carrier!=0 or not is_instance_valid(data.corpse) or data.get("store","")!="" and not data.corpse.visible:
			continue
		var distance: float = feet.distance_to(data.corpse.resting_place())
		if distance<nearest:
			nearest = distance
			best = id
	return best


func _make_room() -> void:
	while _bodies.size()>LIMIT:
		var farthest := ""
		var most := -1.0
		for id in _bodies:
			var gap := _nearest_player(id)
			if _bodies[id].carrier==0 and not String(_bodies[id].get("store","")).begins_with("boot:") and gap>most:
				most = gap
				farthest = id
		if farthest=="":
			return
		_erase(farthest)


## Der Spieler ist gestorben: Seine Opfer verschwinden, solange der Bildschirm noch rot ist.
func forget_killer(peer: int) -> void:
	for id in _bodies.keys():
		if int(_bodies[id].killer)==peer and int(_bodies[id].carrier) in [0,peer]:
			_erase(id)


func _nearest_player(id: String) -> float:
	var at := place(id)
	var gap := INF
	if at.is_finite():
		for player in world.players.get_children():
			gap = minf(gap,player.global_position.distance_to(at))
	return gap


func _erase(id: String) -> void:
	culprits.erase(id)
	if String(_bodies.get(id,{}).get("store","")).begins_with("boot:") and is_instance_valid(_bodies[id].get("car")):
		var trunk: Node = _bodies[id].car.trunk
		for i in range(trunk.inventory.slots.size()-1,-1,-1):
			if trunk.inventory.slots[i].get("body","")==id:
				trunk.inventory.slots.remove_at(i)
				trunk._publish()
	_remove(id)
	if not multiplayer.get_peers().is_empty():
		_remove.rpc(id)


@rpc("authority","call_remote","reliable")
func _remove(id: String) -> void:
	var data: Dictionary = _bodies.get(id,{})
	_bodies.erase(id)
	if not data.is_empty() and is_instance_valid(data.corpse):
		data.corpse.queue_free()


# ---------------------------------------------------------------- Greifen, ablegen, werfen

func request_grab(id: String) -> void:
	if multiplayer.is_server():
		grab(multiplayer.get_unique_id(),id)
	else:
		_ask_grab.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _ask_grab(id: String) -> void:
	if multiplayer.is_server():
		grab(multiplayer.get_remote_sender_id(),id)


func grab(peer: int, id: String, close := false) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var data: Dictionary = _bodies.get(id,{})
	if not player or data.is_empty() or data.carrier!=0 or carrying(peer) or player.car_pose>0.03 \
		or not close and player.global_position.distance_to(place(id))>REACH+2.0:
		return
	_take(id,peer)
	if not multiplayer.get_peers().is_empty():
		_take.rpc(id,peer)


@rpc("authority","call_remote","reliable")
func _take(id: String, peer: int) -> void:
	var data: Dictionary = _bodies.get(id,{})
	if data.is_empty() or not is_instance_valid(data.corpse):
		return
	world.storage.taken(data)
	data.carrier = peer
	data.share = 0.0
	data.corpse.pick_up()
	Sounds.play_at(self,&"cloth",data.corpse.resting_place(),10.0,-6.0,0.8)
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if player and player.is_multiplayer_authority():
		player.gear.empty_hands()


func request_release(throw: bool) -> void:
	if multiplayer.is_server():
		_let_go(multiplayer.get_unique_id(),throw)
	else:
		_ask_release.rpc_id(1,throw)


@rpc("any_peer","call_remote","reliable")
func _ask_release(throw: bool) -> void:
	if multiplayer.is_server():
		_let_go(multiplayer.get_remote_sender_id(),throw)


func _let_go(peer: int, throw: bool) -> void:
	var id := carried_by(peer)
	if id=="":
		return
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var shift := Vector3.ZERO
	var speed := Vector3.ZERO
	if player:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
		var rail := railing(player)
		if throw and rail>0.0:
			shift = ahead*(rail+0.55)+Vector3.UP*0.95
			speed = ahead*1.7+Vector3.UP*0.5
		elif throw:
			speed = ahead*3.0+Vector3.UP*1.9
		elif alive(id):
			# Festgenommene legt man richtig hin, Kopf zum Träger. Geht das hier nicht, fällt er erst einmal hin (_rested).
			var spot := place(id)
			var chest: Vector3 = player.global_position
			var gap := Vector2(spot.x-chest.x,spot.z-chest.z)
			var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest,Vector3(spot.x,chest.y,spot.z)+ahead*0.9,1))
			var back := 0.0 if wall.is_empty() else clampf(gap.length()+0.9-chest.distance_to(wall.position),0.0,0.8)
			_bodies[id].carrier = 0
			if world.knockout.lay_down(id,spot-ahead*back-Vector3.UP*0.3,player.facing_heading()+PI):
				return
			_bodies[id].carrier = peer
	_release(id,shift,speed)
	if not multiplayer.get_peers().is_empty():
		_release.rpc(id,shift,speed)


@rpc("authority","call_remote","reliable")
func _release(id: String, shift: Vector3, speed: Vector3) -> void:
	var data: Dictionary = _bodies.get(id,{})
	if data.is_empty() or not is_instance_valid(data.corpse):
		return
	data.carrier = 0
	data.corpse.let_go(shift,speed)


## Abstand zu Geländer oder Fensterbrett direkt vor dem Spieler, über das man werfen kann; sonst 0.
func railing(player: Node3D) -> float:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	var chest: Vector3 = player.global_position
	var space := get_world_3d().direct_space_state
	var low := {}
	for height in [-0.05,-0.35]:
		var from: Vector3 = chest+Vector3.UP*height
		low = space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+ahead*1.5,1))
		if not low.is_empty():
			break
	if low.is_empty():
		return 0.0
	var gap := Vector2(low.position.x-chest.x,low.position.z-chest.z).length()
	for height in [0.55,0.85]:
		var over: Vector3 = chest+Vector3.UP*height
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(over,over+ahead*(gap+1.3),1)).is_empty():
			return 0.0
	return gap


# ---------------------------------------------------------------- Laufend

func _physics_process(delta: float) -> void:
	if _bodies.is_empty():
		return
	for id in _bodies.keys():
		var data: Dictionary = _bodies[id]
		if not is_instance_valid(data.corpse):
			_bodies.erase(id)
		elif data.carrier!=0:
			_carry(id,data,delta)
	if not multiplayer.is_server():
		return
	_sweep -= delta
	if _sweep<=0.0:
		_sweep = 1.0
		for id in _bodies.keys():
			if String(_bodies[id].get("store","")).begins_with("boot:"):
				# Fährt mit, bis der Wagen weg ist.
				if not world.storage._jobs.has(id) and not world.storage.boot_keeps(id):
					_erase(id)
			elif _bodies[id].carrier==0 and _nearest_player(id)>KEEP_RANGE:
				_erase(id)


func _carry(id: String, data: Dictionary, delta: float) -> void:
	var player := world.players.get_node_or_null(str(data.carrier)) as CharacterBody3D
	if player and player.is_multiplayer_authority() and (player.health<=0 or player.is_downed()):
		request_release(false)
	if not player or player.car_pose>0.03 or player.transit_seat.x>=0 or world.bar.contains(player.global_position):
		if multiplayer.is_server():
			_let_go(data.carrier,false)
		return
	data.share = minf(1.0,float(data.share)+delta/0.45)
	var planar: float = Vector2(player.velocity.x,player.velocity.z).length() if player.is_multiplayer_authority() else Vector2(player._remote_velocity.x,player._remote_velocity.z).length()
	data.stride = fposmod(float(data.stride)+delta*planar*2.6,TAU)
	var heading := player.rotation.y+sin(data.stride)*0.05*minf(1.0,planar)
	var facing := Basis(Vector3.UP,heading)
	var feet := player.global_position-Vector3.UP*FEET
	# Vor einer Wand näher heranziehen.
	var ahead := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.global_position,player.global_position-facing.z*1.15,1))
	var back := clampf(1.15-player.global_position.distance_to(ahead.position),0.0,0.42) if not ahead.is_empty() else 0.0
	data.back = lerpf(float(data.get("back",0.0)),back,1.0-exp(-12.0*delta))
	data.corpse.hold(Transform3D(facing,feet+facing.z*float(data.back)+Vector3.UP*absf(sin(data.stride))*0.02),_frames,smoothstep(0.0,1.0,data.share))


## Aufschlag nach einem Sturz: auf jedem Rechner Blut, der Host macht Lärm daraus.
func _landed(at: Vector3, speed: float, id: String) -> void:
	if not alive(id):
		world.gore.death(at,Vector3.DOWN,(3 if speed>7.0 else 2)<<8)
		world.gore.pool(at,clampf(speed*0.12,0.5,1.2),5.0)
	Sounds.play_at(self,&"object_impact",at,40.0,-2.0,0.6)
	if multiplayer.is_server():
		var killer: int = _bodies[id].killer if _bodies.has(id) else 0
		if not quiet.has(id):
			world.gore.add_scene(at,killer)
		world.security.hear(at,16.0,killer)


## Der Host sagt, wo die Leiche liegen geblieben ist; die Physik der anderen weicht leicht ab.
func _rested(at: Vector3, id: String) -> void:
	if multiplayer.is_server() and alive(id):
		var torso: Node3D = _bodies[id].corpse.torso()
		world.knockout.lay_down.call_deferred(id,at,torso.global_rotation.y if torso else 0.0)
	if multiplayer.is_server() and _bodies.has(id) and not multiplayer.get_peers().is_empty():
		_settle_at.rpc(id,at)


@rpc("authority","call_remote","reliable")
func _settle_at(id: String, at: Vector3) -> void:
	var data: Dictionary = _bodies.get(id,{})
	if not data.is_empty() and is_instance_valid(data.corpse) and data.carrier==0 and data.get("store","")=="":
		data.corpse.rest_at(at)
