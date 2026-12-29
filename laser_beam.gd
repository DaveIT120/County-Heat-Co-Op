extends Node3D
## Laser der Spionageuhr (spy_watch). Der eigene Rechner zielt und verbraucht die Batterie, der Host entscheidet, was brennt:
## Schlösser (lautlos), Glas, Kameras, Lampen, Reifen, Holz und Leute. Den Strahl sehen alle.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Citizen := preload("res://city_resident.gd")
const Wheel := preload("res://car_wheel.gd")
const REACH := 3.4
const DRAIN := 2.8
const RECHARGE := 5.5
const TICK := 0.1
const PER_TICK := 2

var world: Node3D
var battery := 1.0
var empty := false
var firing := false
## Wer gerade strahlt: peer -> {to, until, mesh, spark, hum}
var _beams := {}
var _tick := 0.0
var _warm := {}
var _count := 0
static var _core: StandardMaterial3D


func setup(owner: Node3D) -> void:
	world = owner
	name = "Laser"


## Ort des Austritts an der Uhr dieses Spielers.
func outlet(peer: int) -> Vector3:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player:
		return Vector3.INF
	if player.is_multiplayer_authority() and not player.third_person:
		var view: Camera3D = get_viewport().get_camera_3d()
		var at: Vector3 = player.gear.rig.watch_in_world(view) if view else Vector3.INF
		if at.is_finite():
			return at
	return player.model.watch_outlet()


## Jedes Bild, solange der eigene Spieler abdrückt.
func fire(player: CharacterBody3D, delta: float) -> bool:
	if empty:
		return false
	battery = maxf(0.0,battery-delta/DRAIN)
	if battery==0.0:
		empty = true
		Sounds.play_effect(world,&"latch",-12.0,1.6)
	var view := get_viewport().get_camera_3d()
	var from: Vector3 = player.tracer_eye_origin()
	var own: Array[RID] = [player.get_rid()]
	var way := -view.global_basis.z
	if player.third_person:
		# Von der Schulterkamera aus dorthin, wo das Fadenkreuz hinzeigt.
		var gap := view.global_position.distance_to(from)
		var far := view.global_position+way*(REACH+gap)
		var seen: Dictionary = world.field_site._shot_ray(view.global_position+way*gap*0.8,far,own)
		way = from.direction_to(seen.get("position",far))
	if not firing:
		Sounds.play_effect(world,&"laser_on",-9.0)
	firing = true
	var to := from+way*REACH
	var hit: Dictionary = world.field_site._shot_ray(from,to,own)
	if not hit.is_empty():
		to = hit.position
		if _tick<=0.0 and randf()<0.4 and not hit.collider.is_in_group("county_actor") and not hit.collider.has_meta("padlock"):
			world.ordnance.scorch(to,hit.normal,0.06)
	show_beam(player.get_multiplayer_authority(),to,not hit.is_empty())
	_tick -= delta
	if _tick<=0.0:
		_tick = TICK
		if world.secret and world.secret.strike(from,way,REACH,3.0):
			return true
		if multiplayer.is_server():
			_burn(player.get_multiplayer_authority(),from,way)
		else:
			_ask.rpc_id(1,from,way)
	return true


@rpc("any_peer","call_remote","unreliable_ordered")
func _ask(from: Vector3, way: Vector3) -> void:
	if multiplayer.is_server() and from.is_finite() and way.is_finite() and absf(way.length()-1.0)<0.01:
		_burn(multiplayer.get_remote_sender_id(),from,way)


func _burn(peer: int, from: Vector3, way: Vector3) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.global_position.distance_to(from)>2.5:
		return
	if not multiplayer.get_peers().is_empty():
		_see.rpc(peer,from+way*REACH)
	var site: Node3D = world.field_site
	var own: Array[RID] = [player.get_rid()]
	var hit: Dictionary = site._shot_ray(from,from+way*REACH,own)
	_count += 1
	var other: CharacterBody3D = site.melee._nearby_peer(peer,from,hit.get("position",from+way*REACH))
	if other:
		site.melee._feedback(other.get_multiplayer_authority(),PER_TICK,from,&"")
		return
	if hit.is_empty():
		return
	var thing: Node = hit.collider
	var at: Vector3 = hit.position
	if thing.has_meta("padlock"):
		if _melted(thing.get_meta("padlock"),1.0):
			world.locks.break_open(thing.get_meta("padlock"),peer,true)
	elif thing.is_in_group("county_actor"):
		_sear(thing,peer,from,at)
	elif thing is StaticBody3D and thing.is_in_group("county_window"):
		if _melted(str(thing.get_path())+str(hit.shape),0.5):
			site.break_window(thing,hit.shape,peer)
	elif thing.has_meta("security_camera"):
		world.security.damage_camera(thing)
	elif thing.has_meta("gadget"):
		world.characters.break_gadget(thing)
	elif thing is Wheel:
		var wheels: Array[int] = [thing.index]
		thing.get_parent().receive_bullet_damage(0,wheels,&"pistol")
	else:
		world.power.shot(from,at)
		if _count%5==0:
			world.ordnance._burn_things(at,0.6,peer,0.35)


## true, sobald etwas lange genug im Strahl war.
func _melted(key: Variant, seconds: float) -> bool:
	var now: float = world.clock.seconds()
	var entry: Array = _warm.get(key,[0.0,now])
	if now-float(entry[1])>1.0:
		entry[0] = 0.0
	entry[0] += TICK
	entry[1] = now
	_warm[key] = entry
	if entry[0]<seconds:
		return false
	_warm.erase(key)
	return true


## Es tut weh, bringt aber niemanden schnell um.
func _sear(actor: Citizen, peer: int, from: Vector3, at: Vector3) -> void:
	if actor.health<=0:
		return
	if _count%5!=0:
		return
	actor.wound_power = 0
	actor.wound_point = at
	if actor.suffer(PER_TICK*5,from,peer,0.0):
		world.field_site.hit_feedback(peer,&"melee")
		world.population.actor_hurt(actor,peer)
	if actor.health<=0:
		world.crime.force_mask(peer)
		world.crime.killed(peer,actor.uniform,actor.global_position)


# ---------------------------------------------------------------- Bild

@rpc("authority","call_remote","unreliable")
func _see(peer: int, to: Vector3) -> void:
	if peer!=multiplayer.get_unique_id():
		show_beam(peer,to,true,0.18)


## Kurzer Blitz, zum Beispiel bei einem Treffer im Faustkampf.
func flash(peer: int, to: Vector3, seconds: float) -> void:
	show_beam(peer,to,true,seconds)
	Sounds.play_at(world,&"laser_on",to,16.0,-9.0,1.25)


func show_beam(peer: int, to: Vector3, lands: bool, hold := 0.05) -> void:
	if not _beams.has(peer):
		if not _core:
			_core = StandardMaterial3D.new()
			_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_core.albedo_color = Color(1.0,0.16,0.10)
			_core.emission_enabled = true
			_core.emission = Color("#ff2015")
			_core.emission_energy_multiplier = 3.0
		var beam := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.008,0.008,1.0)
		beam.mesh = bar
		beam.material_override = _core
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		var glow := OmniLight3D.new()
		glow.light_color = Color("#ff3222")
		glow.omni_range = 2.2
		glow.light_energy = 1.4
		add_child(glow)
		var hum := AudioStreamPlayer3D.new()
		hum.stream = Sounds.track(&"laser_burn")
		hum.bus = &"Effects"
		hum.volume_db = -12.0
		hum.max_distance = 12.0
		add_child(hum)
		_beams[peer] = {"beam":beam,"glow":glow,"hum":hum}
	var entry: Dictionary = _beams[peer]
	entry.to = to
	entry.lands = lands
	entry.until = world.clock.seconds()+hold


func _process(delta: float) -> void:
	if not world:
		return
	if firing:
		firing = false
	else:
		battery = minf(1.0,battery+delta/RECHARGE)
		if battery>0.35:
			empty = false
	var now: float = world.clock.seconds()
	for peer in _beams:
		var entry: Dictionary = _beams[peer]
		var from := outlet(peer)
		var on: bool = now<=float(entry.until) and from.is_finite() and from.distance_to(entry.to)>0.02
		entry.beam.visible = on
		entry.glow.visible = on
		if on!=entry.hum.playing:
			entry.hum.playing = on
		if not on:
			continue
		var gap: float = from.distance_to(entry.to)
		var up := Vector3.RIGHT if absf(from.direction_to(entry.to).y)>0.97 else Vector3.UP
		entry.beam.global_transform = Transform3D(Basis.looking_at(from.direction_to(entry.to),up)*Basis.from_scale(Vector3(randf_range(0.7,1.3),randf_range(0.7,1.3),gap)),from.lerp(entry.to,0.5))
		entry.glow.global_position = entry.to+(from-entry.to).normalized()*0.12
		entry.hum.global_position = entry.to
		if entry.lands:
			world.ordnance.puff(entry.to,Vector3(randf_range(-1,1),randf_range(0.2,1.6),randf_range(-1,1))*1.1,randf_range(0.12,0.3),0.014,0.006,4,1.5)
			if randf()<0.12:
				world.ordnance.puff(entry.to,Vector3(0,0.5,0),0.9,0.03,0.16,0,0.4)
