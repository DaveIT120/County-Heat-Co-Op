extends Node3D
## Sichtbare Vorhängeschlösser an allem, was abgeschlossen ist (county_security.is_locked). Ein Schuss sprengt sie, das hören alle
## ringsum und sehen nach. Mit Schalldämpfer oder dem Laser der Uhr merkt es niemand. Gebaut werden nur die in der Nähe.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Citizen := preload("res://city_resident.gd")
const Wheel := preload("res://car_wheel.gd")
const NEAR := 20.0
const ALARM := 32.0
const MOST := 40

var world: Node3D
## Aktion der Tür oder des Schranks -> Schloss
var _locks := {}
var _tick := 0.0
static var _mesh: Mesh


func setup(owner: Node3D) -> void:
	world = owner
	name = "Locks"


func reset_session() -> void:
	for lock in _locks.values():
		lock.queue_free()
	_locks.clear()


var _scan: Array = []
var _scan_at := 0
var _wanted := {}


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	if _scan_at>=_scan.size():
		_tick -= delta
		if _tick>0.0:
			return
		_tick = 0.3
		_scan = get_tree().get_nodes_in_group("lockable")
		_scan_at = 0
		_wanted = {}
	var eyes: Array[Vector3] = []
	for player in world.players.get_children():
		if player.is_multiplayer_authority() or multiplayer.is_server():
			eyes.append(player.global_position)
	# Alle auf einmal wären ein Ruckler von mehreren Millisekunden: je Bild ein Stück der Liste.
	var wanted := _wanted
	var until := mini(_scan_at+150,_scan.size())
	while _scan_at<until:
		var fixture: Variant = _scan[_scan_at]
		_scan_at += 1
		if not is_instance_valid(fixture) or not fixture.is_inside_tree():
			continue
		var at: Vector3 = fixture.global_position
		for eye in eyes:
			if absf(at.y-eye.y)<4.5 and at.distance_squared_to(eye)<NEAR*NEAR:
				if wanted.size()<MOST and fixture.is_visible_in_tree() and world.security.is_locked(fixture):
					wanted[fixture.action] = fixture
				break
	if _scan_at<_scan.size():
		return
	for action in _locks.keys():
		if not wanted.has(action) or not is_instance_valid(_locks[action].get_meta("fixture")):
			_locks[action].queue_free()
			_locks.erase(action)
	for action in wanted:
		if not _locks.has(action) and is_instance_valid(wanted[action]):
			_hang(action,wanted[action])


## Wo das Schloss hängt: an der Klinke, vorn am Schrank, am Schließfach.
static func place(fixture: Node3D) -> Array:
	match fixture.kind:
		"door":
			var x: float = fixture.doorway_width*0.5-0.13
			return [Transform3D(Basis.IDENTITY,Vector3(x,0.90,0.075)),Transform3D(Basis(Vector3.UP,PI),Vector3(x,0.90,-0.075))]
		"deposit_locker":
			return [Transform3D(Basis.IDENTITY,Vector3(0.27,-0.05,0.345))]
		"safe":
			return [Transform3D(Basis.IDENTITY,Vector3(0.33,0.34,0.435))]
	return [Transform3D(Basis.IDENTITY,Vector3(0.33,0.88,0.435))]


func _hang(action: StringName, fixture: Node3D) -> void:
	var holder := Node3D.new()
	holder.set_meta("fixture",fixture)
	add_child(holder)
	holder.global_transform = fixture.global_transform.orthonormalized()
	var small: bool = fixture.kind=="deposit_locker"
	for spot: Transform3D in place(fixture):
		var body := StaticBody3D.new()
		# Nur Kugeln und der Laser treffen es, niemand bleibt daran hängen.
		body.collision_layer = Wheel.SHOT_LAYER
		body.collision_mask = 0
		body.set_meta("padlock",action)
		holder.add_child(body)
		body.transform = spot
		var look := MeshInstance3D.new()
		look.mesh = shape()
		look.scale = Vector3.ONE*(0.62 if small else 1.0)
		look.visibility_range_end = 26.0
		look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(look)
		Props.solid_box(body,Vector3(0.15,0.22,0.10)*(0.7 if small else 1.0),Vector3(0,-0.02,0.01))
	_locks[action] = holder


## Vorhängeschloss: Messingkörper mit Stahlkappe, Schlüsselloch, dicker Bügel durch eine Öse.
static func shape() -> Mesh:
	if _mesh:
		return _mesh
	var root := Node3D.new()
	var brass := Props.material("#c99a3a",0.65,0.32)
	var steel := Props.material("#b9c1c5",0.8,0.25)
	var dark := Props.material("#17191b",0.2,0.5)
	Props.box(root,Vector3(0.092,0.074,0.036),Vector3(0,-0.052,0.012),brass)
	Props.box(root,Vector3(0.080,0.010,0.034),Vector3(0,-0.094,0.012),brass)
	Props.box(root,Vector3(0.096,0.016,0.040),Vector3(0,-0.012,0.012),steel)
	Props.box(root,Vector3(0.014,0.014,0.003),Vector3(0,-0.050,0.031),dark)
	Props.box(root,Vector3(0.006,0.020,0.003),Vector3(0,-0.062,0.031),dark)
	for side: float in [-1.0,1.0]:
		Props.box(root,Vector3(0.014,0.052,0.014),Vector3(side*0.030,0.020,0.012),steel)
		Props.box(root,Vector3(0.026,0.014,0.014),Vector3(side*0.019,0.052,0.012),steel).rotation.z = -side*0.55
	Props.box(root,Vector3(0.020,0.014,0.014),Vector3(0,0.058,0.012),steel)
	Props.box(root,Vector3(0.050,0.046,0.010),Vector3(0,0.040,-0.006),steel)
	Props.fuse(root,"padlock")
	_mesh = Props._fused["padlock"].duplicate()
	_mesh.surface_set_material(0,Props._fused_skin)
	root.free()
	return _mesh


# ---------------------------------------------------------------- Aufbrechen (Host)

func fixture_of(action: StringName) -> Node3D:
	return get_tree().get_first_node_in_group(action) as Node3D


## quiet: Schalldämpfer oder Laser. Sonst kommen alle in der Nähe nachsehen.
func break_open(action: StringName, peer: int, quiet: bool) -> void:
	var fixture := fixture_of(action)
	if not multiplayer.is_server() or not fixture or not world.security.is_locked(fixture):
		return
	var key: StringName = world.security._lock_key(fixture,world.security.owner_of(fixture))
	world.security._unlocked(key)
	if not multiplayer.get_peers().is_empty():
		world.security._unlocked.rpc(key)
	var at := fixture.to_global((place(fixture)[0] as Transform3D).origin)
	_burst(action,at,quiet)
	if not multiplayer.get_peers().is_empty():
		_burst.rpc(action,at,quiet)
	if not quiet:
		alarm(at,peer)


@rpc("authority","call_remote","reliable")
func _burst(action: StringName, at: Vector3, quiet: bool) -> void:
	var facing := Basis.IDENTITY
	if _locks.has(action):
		facing = _locks[action].global_basis
		_locks[action].queue_free()
		_locks.erase(action)
	Sounds.play_at(world,&"lock_break",at,8.0 if quiet else 30.0,-16.0 if quiet else -2.0)
	for i in 12:
		world.ordnance.puff(at,Vector3(randf_range(-1,1),randf_range(0,1.4),randf_range(-1,1))*2.2,randf_range(0.2,0.45),0.018,0.006,4,1.0)
	# Das Schloss fällt herunter und bleibt kurz liegen.
	var piece := RigidBody3D.new()
	piece.collision_layer = 0
	piece.collision_mask = 1
	piece.mass = 0.3
	add_child(piece)
	piece.global_transform = Transform3D(facing.orthonormalized(),at+facing.z*0.10)
	var look := MeshInstance3D.new()
	look.mesh = shape()
	piece.add_child(look)
	Props.solid_box(piece,Vector3(0.09,0.13,0.04),Vector3(0,-0.02,0.01))
	piece.linear_velocity = facing.z*1.2+Vector3(randf_range(-0.4,0.4),0.8,randf_range(-0.4,0.4))
	piece.angular_velocity = Vector3(randf_range(-9,9),randf_range(-9,9),randf_range(-9,9))
	get_tree().create_timer(9.0).timeout.connect(piece.queue_free)


## Jeder in der Nähe geht nachsehen, auch Uniformierte und auch durch Wände.
func alarm(at: Vector3, _peer: int) -> void:
	for body in get_tree().get_nodes_in_group("county_actor"):
		var actor := body as Citizen
		if not actor or actor.health<=0 or actor.ko!=0 or not actor.visible or world.security.is_subdued(actor) or actor.has_meta("casino_owner") or actor.has_meta("boss") \
			or actor.call_progress>=0.0 or is_instance_valid(actor.seated_car) or actor.is_injured() or actor.defense_peer!=0:
			continue
		var offset := actor.global_position-at
		if absf(offset.y)>4.5 or offset.length()>ALARM:
			continue
		world.security._start_search(actor,Vector3(at.x,actor.global_position.y,at.z),"Sieht nach dem Schuss")
