extends Node3D
## Sich selbst verstecken: in allem, wo auch eine Leiche hineinpasst (county_body_storage.gd), und in Kofferräumen.
## Der Spieler sitzt wirklich im Behälter, die Wände verdecken ihn, und niemand meldet ihn (county_crime.gd fragt
## hides()). Man sieht hinaus, je nach Behälter viel oder fast nichts. Suchende Polizisten, die dicht davorstehen,
## schauen manchmal nach; wer beim Hineinklettern gesehen wurde, wird sicher herausgeholt.
## Der Host entscheidet, alle führen dieselbe Liste.

const Storage := preload("res://county_body_storage.gd")
const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")
const VIEW := preload("res://hide_view.gdshader")
## Auge (vom Behälter aus), Platz der Figur, Drehung nach links/rechts, hoch/runter, Öffnung (Form, Größe),
## Chance je Sekunde, dass ein Polizist direkt davor nachschaut
const SPOTS := {
	"dumpster":[Vector3(0,1.17,0.58),0.42,1.30,Vector2(-0.45,0.45),0,0.24,0.07],
	"bin":[Vector3(0,1.01,0.44),0.38,0.95,Vector2(-0.35,0.40),0,0.15,0.06],
	"freezer":[Vector3(0,0.80,0.41),0.34,0.55,Vector2(-0.20,0.25),0,0.055,0.03],
	"hamper":[Vector3(0,0.55,0.38),0.32,1.10,Vector2(-0.35,0.45),2,0.52,0.08],
	"trunk":[Vector3(0,0.55,0.39),0.32,0.70,Vector2(-0.30,0.35),3,0.20,0.05],
	"locker":[Vector3(0,1.58,0.38),0.95,0.95,Vector2(-0.55,0.45),1,0.42,0.09],
	"closet":[Vector3(0,1.45,0.42),0.95,0.95,Vector2(-0.55,0.45),4,0.22,0.08],
	"boot":[Vector3(0,0.93,0.55),0.45,0.75,Vector2(-0.25,0.35),0,0.10,0.05],
	"manhole":[Vector3(0,0.16,0),-1.90,PI,Vector2(-0.12,0.55),1,0.50,0.012],
}
const NEAR := 3.2

var world: Node3D
## {peer: {key, kind, pose, car, from, seen, since}}
var at := {}
var _camera := Camera3D.new()
var _screen := ColorRect.new()
var _skin := ShaderMaterial.new()
var _turn := Vector2.ZERO
var _time := 0.0
var _found: Node3D
var _found_boot := false
var _search := 0
var _tick := 0.0
var _was_third := false


func setup(owner: Node3D) -> void:
	world = owner
	name = "Hideout"
	process_physics_priority = 24
	_camera.fov = 78.0
	_camera.near = 0.03
	add_child(_camera)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_skin.shader = VIEW
	_screen.material = _skin
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.hide()
	layer.add_child(_screen)


func reset_session() -> void:
	if at.has(multiplayer.get_unique_id()):
		_local_out()
	at.clear()


func hides(peer: int) -> bool:
	return at.has(peer)


func controls(player: Node3D) -> bool:
	return at.has(player.get_multiplayer_authority())


## Wo der Spieler wieder steht, wenn er jetzt herauskäme (Speicherpunkt).
func outside(player: Node3D) -> Vector3:
	var entry: Dictionary = at.get(player.get_multiplayer_authority(),{})
	return player.global_position if entry.is_empty() else _exit(entry)


# ---------------------------------------------------------------- Hinein

## Versteck vor dem eigenen Spieler: Behälter oder Wagen mit offenem Kofferraum.
func near(player: CharacterBody3D) -> Node3D:
	var now := Time.get_ticks_msec()
	if now<_search:
		return _found if is_instance_valid(_found) else null
	_search = now+180
	_found = null
	_found_boot = false
	if player.swimming or player.flying or player.noclip or not player.is_on_floor() or world.brawl.mine():
		return null
	var storage: Node3D = world.storage
	# Die Suche teilt sich der Behälter mit den Leichen; deren Zwischenspeicher bleibt unberührt.
	var kept := [storage._search,storage._stowing,storage._found,storage._boot_search,storage._boot_stowing,storage._boot]
	storage._search = 0
	storage._boot_search = 0
	_found = storage.near(player,true)
	if not _found:
		_found = storage.boot(player,true)
		_found_boot = _found!=null
	storage._search = kept[0]
	storage._stowing = kept[1]
	storage._found = kept[2] if is_instance_valid(kept[2]) else null
	storage._boot_search = kept[3]
	storage._boot_stowing = kept[4]
	storage._boot = kept[5] if is_instance_valid(kept[5]) else null
	return _found


func label() -> String:
	return "Kofferraum" if _found_boot else world.storage.label(_found)


func occupied() -> bool:
	if _found_boot:
		return world.storage.boot_full(_found) or at.values().any(func(entry): return entry.car==_found.get_path())
	var key: String = Storage.key_of(_found)
	var room: int = Storage.KINDS[Storage.kind_of(_found)][1]
	return world.storage.inside(key).size()+at.values().filter(func(entry): return entry.key==key).size()>=room


func request(player: CharacterBody3D) -> void:
	if not near(player):
		return
	if occupied():
		player.gear.notice("%s: Da ist kein Platz mehr." % label())
		return
	var kind := "boot" if _found_boot else Storage.kind_of(_found)
	var key: String = "" if _found_boot else Storage.key_of(_found)
	var car: NodePath = _found.get_path() if _found_boot else NodePath()
	if multiplayer.is_server():
		_enter(multiplayer.get_unique_id(),key,kind,_found.global_transform,car)
	else:
		_ask_enter.rpc_id(1,key,kind,_found.global_transform,car)


@rpc("any_peer","call_remote","reliable")
func _ask_enter(key: String, kind: String, pose: Transform3D, car: NodePath) -> void:
	if multiplayer.is_server():
		_enter(multiplayer.get_remote_sender_id(),key,kind,pose,car)


func _enter(peer: int, key: String, kind: String, pose: Transform3D, car: NodePath) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or at.has(peer) or not SPOTS.has(kind) or player.global_position.distance_to(pose.origin)>5.0:
		return
	if kind=="boot":
		var wagon := get_node_or_null(car) as Node3D
		if not Storage._has_boot(wagon) or world.storage.boot_full(wagon) or at.values().any(func(entry): return entry.car==car):
			return
	elif world.storage.inside(key).size()+at.values().filter(func(entry): return entry.key==key).size()>=int(Storage.KINDS[kind][1]):
		return
	var now: float = world.clock.seconds()
	var seen: bool = world.crime.wanted(peer)>0 and now-float(world.crime.last_contact(peer))<1.3
	var entry := {"key":key,"kind":kind,"pose":pose,"car":car,"from":player.global_position,"seen":seen,"since":now}
	_receive(peer,entry)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,entry)


@rpc("authority","call_remote","reliable")
func _receive(peer: int, entry: Dictionary) -> void:
	at[peer] = entry
	if entry.kind!="boot":
		world.storage._swing(entry.key,0.22,0.45,0.75)
	else:
		Sounds.play_at(self,&"latch",(entry.pose as Transform3D).origin+Vector3.UP,14.0,-9.0,0.9)
	if peer!=multiplayer.get_unique_id():
		return
	var player := _me()
	player.gear.empty_hands()
	player.gear.end_service_pose()
	_was_third = player.third_person
	player._reset_posture()
	player.velocity = Vector3.ZERO
	player.collider.disabled = true
	player.gear.rig.visible = false
	_turn = Vector2.ZERO
	_time = 0.0
	var spec: Array = SPOTS[entry.kind]
	_skin.set_shader_parameter("shape",spec[4])
	_skin.set_shader_parameter("open",spec[5])
	_camera.cull_mask = player.third_person_camera.cull_mask
	_camera.far = player.camera.far
	_place(entry,player)
	_camera.make_current()
	_screen.show()


# ---------------------------------------------------------------- Drinnen

static func frame(entry: Dictionary, tree: Node) -> Transform3D:
	if entry.kind!="boot":
		return entry.pose
	var car := tree.get_node_or_null(entry.car) as Node3D
	if not is_instance_valid(car):
		return entry.pose
	var back: Vector3 = car.cargo_position()
	return car.global_transform.orthonormalized()*Transform3D(Basis.IDENTITY,Vector3(0,0,back.z))


func _place(entry: Dictionary, player: CharacterBody3D) -> void:
	var pose := frame(entry,self)
	var spec: Array = SPOTS[entry.kind]
	player.global_position = pose*Vector3(0,float(spec[1]),0)
	var out := pose.basis.z.slide(Vector3.UP).normalized()
	player.rotation.y = atan2(-out.x,-out.z)+_turn.x
	player._view_yaw = player.rotation.y
	_camera.global_transform = Transform3D(Basis(Vector3.UP,player.rotation.y)*Basis(Vector3.RIGHT,_turn.y),pose*(spec[0] as Vector3))


## Ersetzt die normale Bewegung des eigenen Spielers.
func drive(player: CharacterBody3D, delta: float) -> void:
	var entry: Dictionary = at[player.get_multiplayer_authority()]
	_time += delta
	player.velocity = Vector3.ZERO
	_place(entry,player)
	_skin.set_shader_parameter("fade",smoothstep(0.10,0.55,_time))
	if entry.kind=="boot" and not is_instance_valid(get_node_or_null(entry.car)) or player.tumbling():
		leave()
		return
	player.gear.update_gear(delta,0.0,true)
	player.gear.rig.visible = false
	player.model.hide()
	player._transit_prompt.show_text("[%s] Herausklettern · %s" % [Bindings.display_name(&"interact"),Storage.KINDS[entry.kind][0]])
	var now := Time.get_ticks_msec()
	if now>=player._next_motion_ms:
		player._render_and_sync(delta,Vector2.ZERO,true,0.0)
	if not _camera.current and not player.camera.current and not player.third_person_camera.current:
		return
	_camera.make_current()


func input(event: InputEvent, player: CharacterBody3D) -> void:
	var entry: Dictionary = at[player.get_multiplayer_authority()]
	var spec: Array = SPOTS[entry.kind]
	if event is InputEventMouseMotion:
		var yaw: float = _turn.x-event.relative.x*0.0022
		_turn = Vector2(wrapf(yaw,-PI,PI) if float(spec[2])>=PI else clampf(yaw,-float(spec[2]),float(spec[2])),clampf(_turn.y-event.relative.y*0.0022,spec[3].x,spec[3].y))
	elif event.is_action_pressed("interact") and _time>0.5:
		leave()
	elif event.is_action("use_medicine") or player.gear._medicine_held:
		player.gear.handle_input(event)


# ---------------------------------------------------------------- Heraus

func leave() -> void:
	if multiplayer.is_server():
		_free(multiplayer.get_unique_id(),false)
	else:
		_ask_leave.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_leave() -> void:
	if multiplayer.is_server():
		_free(multiplayer.get_remote_sender_id(),false)


func _free(peer: int, caught: bool) -> void:
	if not at.has(peer):
		return
	_gone(peer,caught)
	if not multiplayer.get_peers().is_empty():
		_gone.rpc(peer,caught)


@rpc("authority","call_remote","reliable")
func _gone(peer: int, caught: bool) -> void:
	var entry: Dictionary = at.get(peer,{})
	if entry.is_empty():
		return
	if entry.kind!="boot":
		world.storage._swing(entry.key,0.22,0.45,0.75)
	else:
		Sounds.play_at(self,&"latch",frame(entry,self).origin+Vector3.UP,14.0,-9.0,0.9)
	if peer==multiplayer.get_unique_id():
		_local_out()
		if caught:
			_me().gear.notice("Entdeckt! Du wirst herausgezerrt.")
	else:
		var body := world.players.get_node_or_null(str(peer)) as Node3D
		if body:
			body.model.show()
	at.erase(peer)


func _local_out() -> void:
	var player := _me()
	_screen.hide()
	if not player:
		return
	var entry: Dictionary = at[multiplayer.get_unique_id()]
	var yaw: float = player._view_yaw
	player.collider.disabled = false
	player.teleport_on_foot(_exit(entry))
	player.rotation.y = yaw
	player._view_yaw = yaw
	player.gear.rig.visible = true
	player._transit_prompt.show_text("")
	player._set_third_person(_was_third)


## Dort wieder heraus, wo man hineingeklettert ist. Der Kofferraum kann inzwischen woanders stehen.
func _exit(entry: Dictionary) -> Vector3:
	if entry.kind!="boot":
		return entry.from
	var pose := frame(entry,self)
	var space := get_world_3d().direct_space_state
	var car := get_node_or_null(entry.car) as CollisionObject3D
	var own: Array[RID] = []
	if car:
		own.append(car.get_rid())
	for way: Vector3 in [Vector3(0,0,1.75),Vector3(1.7,0,1.2),Vector3(-1.7,0,1.2),Vector3(1.9,0,-0.6),Vector3(-1.9,0,-0.6)]:
		var goal: Vector3 = pose*(way+Vector3.UP*1.1)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pose*Vector3(0,1.2,0),goal,1,own)).is_empty():
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(goal,goal+Vector3.DOWN*3.0,1,own))
		if not ground.is_empty():
			return ground.position+Vector3.UP*0.97
	return pose*Vector3(0,1.9,0.4)


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func sync_peer(peer: int) -> void:
	for other: int in at:
		_receive.rpc_id(peer,other,at[other])


# ---------------------------------------------------------------- Wer schaut nach? (Host)

func _physics_process(delta: float) -> void:
	if not world or not world.in_game or at.is_empty():
		return
	for peer: int in at:
		var body := world.players.get_node_or_null(str(peer)) as Node3D
		if body and peer!=multiplayer.get_unique_id():
			body.model.hide()
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 1.0
	for peer: int in at.keys():
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if not player or player.health<=0:
			_free(peer,false)
			continue
		if world.crime.wanted(peer)<=0:
			at[peer].seen = false
			continue
		var pose := frame(at[peer],self)
		for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
			if not actor.get("uniform") or actor.health<=0 or actor.ko!=0 or is_instance_valid(actor.seated_car) or absf(actor.global_position.y-pose.origin.y)>1.7 or actor.global_position.distance_to(pose.origin)>NEAR:
				continue
			if at[peer].seen or randf()<float(SPOTS[at[peer].kind][6]):
				_free(peer,true)
				world.crime.spot(peer,player.global_position)
				break

