extends Node3D
## Blut und Körperteile. Alles sind Einträge in zwei MultiMeshes (Flecken; Tropfen und Stücke), also zwei
## Draw Calls für die ganze Stadt. Flug, Wachsen der Lachen und Verschwinden rechnen die Shader aus der
## Zeit: pro Bild wird nur eine Uhr gesetzt, und auch das nur, solange etwas zu sehen ist. Strahlen gibt es
## nur im Moment des Treffers. Körper, die abgerissen werden, sind die Teile der Leiche (county_ragdoll.gd).
##
## Tatorte: Der Host merkt sich, wo jemand gestorben ist. Findet ein Zivilist das Blut, ruft er die Polizei.
## Wer es vorher wegwischt, hat keinen Tatort mehr.

const Citizen := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const SPLATS := 1600
const BITS := 900
## So viele Flecken entstehen höchstens je Physikschritt; der Rest fliegt noch.
const SPLATS_PER_STEP := 10
const SPLAT_LIFE := 240.0
const PIECE_LIFE := 7.0
const GRAVITY := 9.8
const ROAD_LIFT := 0.088

const HEAD := 1
const ARM := [2,4]
const LEG := [8,16]
const TORSO := 32
const THROAT := 64
## Ohne Blut gestorben (gewürgt): keine Lache, kein Tatort.
const DRY := 128

const MAX_SCENES := 48
const SCENE_SIZE := 3.2
const WIPE_SIZE := 7.5
const WITNESS_REACH := 9.0
const DARK_REACH := 3.5
const CLEAN_TIME := 2.6
const CLEAN_REACH := 2.3
## Ist der Täter beim Anruf noch so nah, bekommt er einen Stern. Sonst kommt nur eine Streife nachsehen.
const SUSPECT_RANGE := 55.0

const RED := Color(0.30,0.006,0.010)
const FLESH := Color(0.42,0.045,0.045)
const BRAIN := Color(0.60,0.24,0.23)
const BONE := Color(0.74,0.68,0.55)

var world: Node3D
var now := 0.0
var _splats: MultiMeshInstance3D
var _bits: MultiMeshInstance3D
var _next_splat := 0
var _next_bit := 0
var _splats_end := 0.0
var _bits_end := 0.0
var _splat_at := PackedVector3Array()
var _splat_look: Array[Color] = []
var _last_hit := -1.0
var _flying: Array[Dictionary] = []
var _scenes: Array[Dictionary] = []
var _next_scene := 1
var _scan := 0
var _scan_tick := 0.0
var _jobs := {}
var _wipes: Array[Dictionary] = []
var _cleaning := {}


func setup(owner: Node3D) -> void:
	world = owner
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE*2.0
	_splats = _batch(flat,"res://blood_splat.gdshader",SPLATS,false)
	_bits = _batch(BoxMesh.new(),"res://blood_bits.gdshader",BITS,true)
	_splat_at.resize(SPLATS)
	_splat_look.resize(SPLATS)


func _batch(mesh: Mesh, shader: String, count: int, colors: bool) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.use_colors = colors
	multi.mesh = mesh
	multi.instance_count = count
	multi.visible_instance_count = 0
	var surface := ShaderMaterial.new()
	surface.shader = load(shader)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return node


func reset_session() -> void:
	for batch in [_splats,_bits]:
		batch.multimesh.visible_instance_count = 0
		batch.hide()
	_next_splat = 0
	_next_bit = 0
	_splats_end = 0.0
	_bits_end = 0.0
	_flying.clear()
	_scenes.clear()
	_jobs.clear()
	_wipes.clear()
	_cleaning.clear()


func _process(delta: float) -> void:
	now += delta
	if _splats.visible:
		if now>_splats_end:
			_splats.hide()
			_splats.multimesh.visible_instance_count = 0
			_next_splat = 0
		else:
			_splats.material_override.set_shader_parameter("now",now)
	if _bits.visible:
		if now>_bits_end:
			_bits.hide()
			_bits.multimesh.visible_instance_count = 0
			_next_bit = 0
		else:
			_bits.material_override.set_shader_parameter("now",now)
	if not _wipes.is_empty():
		_wipe_step()


func _physics_process(delta: float) -> void:
	if not _flying.is_empty():
		_land_splashes()
	if _scenes.is_empty() or not multiplayer.is_server():
		return
	_tick_jobs()
	_scan_tick -= delta
	if _scan_tick<=0.0:
		_scan_tick = 0.12
		for i in ceili(_scenes.size()/12.0):
			if not _scenes.is_empty():
				_find_witness()


# ---------------------------------------------------------------- Bild

## Ein Treffer: ein paar Tropfen und ein Spritzer an der Wand oder am Boden dahinter.
func hit(at: Vector3, way: Vector3, power := 1) -> void:
	if not _in_view(at):
		return
	_spray(at,way,12+power*7,2.2+power*0.9)
	if now-_last_hit>0.05:
		_last_hit = now
		_splash_behind(at,way,0.26+power*0.11,1,4.0)
		_splash_behind(at,way+Vector3(randf_range(-0.5,0.5),randf_range(-0.6,0.3),randf_range(-0.5,0.5)),0.14+power*0.06,1,3.6)


## Tödlicher Treffer. wound: Körperteile (HEAD, ARM, …) und ab Bit 8 die Wucht 1 bis 4.
func death(at: Vector3, way: Vector3, wound: int, skin := Color("#c98e69"), hair := Color("#2c211b")) -> void:
	var power := maxi(1,wound>>8)
	if not _in_view(at):
		return
	if wound==0 or (wound&DRY)!=0:
		return
	var head := (wound&HEAD)!=0
	var forward := way.normalized() if way.length_squared()>0.001 else Vector3.UP
	_spray(at,way,(90 if head else 30)+power*10,3.0+power)
	_splash_behind(at,way,0.50+power*0.14+(0.30 if head else 0.0),2 if head else 1,7.0)
	# In alle Richtungen, nach hinten am dichtesten: Platzt ein Kopf, ist das ganze Zimmer rot.
	for i in (66+power*8 if head else 6+power*5):
		var spread := Vector3(randf_range(-1,1),randf_range(-0.55,0.62),randf_range(-1,1)).normalized()
		var bias := randf()*(1.1 if head else 1.6)
		var size := randf_range(0.20,0.78) if head else randf_range(0.14,0.38)
		_flying.append({"at":at,"way":(spread+forward*bias).normalized(),"size":size,"kind":2 if head and i%5==0 else 1,"reach":7.0 if head else 4.5})
	if head:
		# Der Kopf zerspringt: Schädel mit Haut und Haar, Knochen, Hirn.
		var pieces: Array[Color] = [skin,skin,skin,hair,hair,BONE,BONE,BRAIN,BRAIN,BRAIN,FLESH,FLESH]
		_burst(at,way,pieces,0.052,3.2+power*0.5)
	if (wound&TORSO)!=0:
		_burst(at,way,[FLESH,FLESH,FLESH,BONE,BONE,RED,RED] as Array[Color],0.045,2.6+power*0.5)
	if (wound&(ARM[0]|ARM[1]|LEG[0]|LEG[1]))!=0:
		_burst(at,way,[FLESH,FLESH,BONE,RED] as Array[Color],0.036,2.4+power*0.4)
	if (wound&THROAT)!=0:
		_spray(at,Vector3.UP+way*0.6,26,2.6)
	Sounds.play_at(self,&"gore_burst" if head or power>=3 else &"gore_hit",at,24.0,-4.0 if head else -9.0,randf_range(0.92,1.08))


## Lache unter einer Leiche oder einem Verletzten.
func pool(at: Vector3, radius: float, grow := 9.0) -> void:
	if not _in_view(at):
		return
	var ground := _ray(at+Vector3.UP*0.25,at+Vector3.DOWN*1.9)
	if not ground.is_empty() and ground.normal.y>0.6:
		_place(ground,radius,Vector3.INF,0,grow)


## Lache dort, wo der Rumpf zur Ruhe kommt.
func pool_under(body: Node3D, radius: float) -> void:
	await get_tree().create_timer(0.95).timeout
	if is_instance_valid(body) and body.is_inside_tree():
		pool(body.global_position,radius)


func _in_view(at: Vector3) -> bool:
	var view := get_viewport().get_camera_3d()
	return view!=null and not get_viewport().disable_3d and view.global_position.distance_squared_to(at)<80.0*80.0


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var found := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1))
	# Die Fahrbahn wird 7,5 cm über dem Gelände gezeichnet, zusammenstoßen tut man mit dem Gelände.
	if not found.is_empty() and found.normal.y>0.8 and found.collider.name==&"Ground_col":
		var roads: Node = world.get_node("Landscape").roads
		var pixel := Vector2i(Vector2(found.position.x,found.position.z).round())+Vector2i.ONE*int(roads.HALF)
		if Rect2i(Vector2i.ZERO,roads.atlas.get_size()).has_point(pixel) and roads.atlas.get_pixelv(pixel).r>0.5:
			found.position.y += ROAD_LIFT
	return found


func _splash_behind(at: Vector3, way: Vector3, radius: float, kind: int, reach: float) -> void:
	var direction := way.normalized() if way.length_squared()>0.0001 else Vector3.DOWN
	var found := _ray(at,at+direction*reach)
	if found.is_empty():
		# Nichts dahinter: Es landet ein Stück weiter auf dem Boden.
		var fall := at+direction.slide(Vector3.UP)*randf_range(0.6,1.5)
		found = _ray(fall+Vector3.UP*0.1,fall+Vector3.DOWN*2.6)
	if not found.is_empty():
		_place(found,radius,direction,kind,0.10)


## Fleck auf eine feste Fläche legen. An Kanten wird er kleiner, damit nichts in der Luft hängt.
func _moves(node: Node) -> bool:
	for i in 3:
		if not node or node==world:
			return false
		if node.has_meta("interaction") or node.has_method("activate") or str(node.get("kind")).contains("door"):
			return true
		node = node.get_parent()
	return false


## Verteilt viele Spritzer auf mehrere Schritte: kein Ruckler, und es sieht aus, als kämen sie nacheinander an.
func _land_splashes() -> void:
	for i in mini(SPLATS_PER_STEP,_flying.size()):
		var drop: Dictionary = _flying.pop_front()
		_splash_behind(drop.at,drop.way,drop.size,drop.kind,drop.reach)


## An Wänden läuft es herunter.
func _run_down(at: Vector3, normal: Vector3, radius: float) -> void:
	var side := Vector3.DOWN.cross(normal).normalized()
	for i in randi_range(1,3):
		var top := at+side*randf_range(-0.55,0.55)*radius+Vector3.DOWN*radius*0.3
		var length := randf_range(0.7,2.2)*radius
		var below := _ray(top+normal*0.05,top+normal*0.05+Vector3.DOWN*length*2.1)
		if not below.is_empty():
			length = maxf(0.05,(top.y-below.position.y)*0.48)
		var foot := top+Vector3.DOWN*length*2.0
		if _ray(foot+normal*0.06,foot-normal*0.06).is_empty():
			continue
		_write_splat(Basis(side*randf_range(0.016,0.034),Vector3(now+randf()*0.5,randf_range(4.0,9.0),SPLAT_LIFE),Vector3.DOWN*length),top,normal,3)


func _place(found: Dictionary, radius: float, way: Vector3, kind: int, grow: float) -> void:
	# Türen, Autos und Züge bewegen sich, dort bliebe der Fleck in der Luft stehen.
	if not found.collider is StaticBody3D or found.collider is AnimatableBody3D or found.collider.is_in_group("county_window") or _moves(found.collider):
		return
	var normal: Vector3 = found.normal
	var along := way.slide(normal) if way.is_finite() else Vector3.ZERO
	if along.length_squared()<0.01:
		along = Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).slide(normal)
	if along.length_squared()<0.0001:
		return
	along = along.normalized()
	var side := along.cross(normal).normalized()
	var stretch := 1.0+randf()*0.5 if kind>0 else 1.0+randf()*0.2
	var at: Vector3 = found.position
	for attempt in 3:
		var fits := true
		for corner: Vector3 in [along*stretch,-along*stretch,side,-side]:
			var edge: Vector3 = at+corner*radius*0.75
			if _ray(edge+normal*0.06,edge-normal*0.13).is_empty():
				fits = false
				break
		if fits:
			break
		radius *= 0.55
		if attempt==2 or radius<0.05:
			return
	_write_splat(Basis(side*radius,Vector3(now,grow,SPLAT_LIFE),along*radius*stretch),at,normal,kind)
	if kind>0 and absf(normal.y)<0.4 and radius>0.22:
		_run_down(at,normal,radius)


func _write_splat(shape: Basis, at: Vector3, normal: Vector3, kind: int) -> void:
	var multi := _splats.multimesh
	var index := _next_splat
	_next_splat = (_next_splat+1)%SPLATS
	var lift: Vector3 = at+normal*(0.006+float(index%24)*0.0003)
	multi.set_instance_transform(index,Transform3D(shape,lift))
	var look := Color(randf(),float(kind),0.0,0.0)
	multi.set_instance_custom_data(index,look)
	_splat_at[index] = lift
	_splat_look[index] = look
	_used(_splats,index,lift)
	_splats_end = maxf(_splats_end,now+SPLAT_LIFE)


func _used(batch: MultiMeshInstance3D, index: int, at: Vector3) -> void:
	var here := AABB(at-Vector3.ONE*3.0,Vector3.ONE*6.0)
	if batch.multimesh.visible_instance_count==0:
		batch.custom_aabb = here
	elif not batch.custom_aabb.encloses(here):
		batch.custom_aabb = batch.custom_aabb.merge(here)
	batch.multimesh.visible_instance_count = maxi(batch.multimesh.visible_instance_count,index+1)
	batch.material_override.set_shader_parameter("now",now)
	batch.show()


func _spray(at: Vector3, way: Vector3, count: int, speed: float) -> void:
	var ground := _ray(at,at+Vector3.DOWN*3.0)
	var drop: float = at.y-ground.position.y if not ground.is_empty() else 1.4
	var forward := way.normalized()
	for i in count:
		var velocity := (forward*randf_range(0.2,1.0)+Vector3(randf_range(-0.55,0.55),randf_range(-0.1,0.75),randf_range(-0.55,0.55)))*speed
		var fly := _fall_time(velocity.y,drop)
		var size := randf_range(0.007,0.021)
		_bit(at,velocity,fly,fly+0.06,Vector3(size,size,size*randf_range(1.0,2.4)),RED*randf_range(0.7,1.25),0.0)


func _burst(at: Vector3, way: Vector3, pieces: Array[Color], size: float, speed: float) -> void:
	var forward := way.normalized()
	for tint in pieces:
		var velocity := (forward*randf_range(0.1,0.95)+Vector3(randf_range(-0.65,0.65),randf_range(0.05,0.95),randf_range(-0.65,0.65)))*speed
		var from := at+Vector3(randf_range(-0.08,0.08),randf_range(-0.07,0.08),randf_range(-0.08,0.08))
		var planar := velocity.slide(Vector3.UP)
		var fly := _fall_time(velocity.y,1.3)
		# Wand im Weg: Das Stück fällt davor herunter statt hindurchzufliegen.
		var wall := _ray(from,from+planar*fly)
		if not wall.is_empty():
			var free: float = maxf(0.0,from.distance_to(wall.position)-0.10)
			planar = planar.normalized()*(free/fly)
			velocity = planar+Vector3.UP*velocity.y
		var over := from+planar*fly
		var ground := _ray(over,over+Vector3.DOWN*8.0)
		var bits := Vector3(randf_range(0.7,1.3),randf_range(0.6,1.1),randf_range(0.7,1.4))*size
		fly = _fall_time(velocity.y,maxf(0.0,from.y-ground.position.y-bits.y*0.5) if not ground.is_empty() else 6.0)
		_bit(from,velocity,fly,PIECE_LIFE+randf(),bits,tint*randf_range(0.8,1.1),1.0)


func _fall_time(up: float, drop: float) -> float:
	return clampf((up+sqrt(maxf(0.0,up*up+2.0*GRAVITY*drop)))/GRAVITY,0.05,2.4)


func _bit(at: Vector3, velocity: Vector3, fly: float, life: float, size: Vector3, tint: Color, spin: float) -> void:
	var multi := _bits.multimesh
	var index := _next_bit
	_next_bit = (_next_bit+1)%BITS
	multi.set_instance_transform(index,Transform3D(Basis(velocity,Vector3(now,fly,life),size),at))
	multi.set_instance_custom_data(index,Color(randf(),spin,1.0-spin*0.55,0.0))
	multi.set_instance_color(index,Color(tint.r,tint.g,tint.b))
	_used(_bits,index,at)
	_bits_end = maxf(_bits_end,now+life)


# ---------------------------------------------------------------- Tatorte (Host)

## Merkt sich einen Tatort. In einer Mission mit eigenem Alarm gibt es keine.
func add_scene(at: Vector3, peer: int, body := "") -> void:
	if not multiplayer.is_server() or peer<=0 or int(world.crime.heist_locks.get(peer,-1))>=0:
		return
	for place in _scenes:
		if body=="" and place.body=="" and place.at.distance_squared_to(at)<SCENE_SIZE*SCENE_SIZE:
			place.peer = peer
			place.until = world.clock.seconds()+SPLAT_LIFE
			return
	if _scenes.size()>=MAX_SCENES:
		_drop_scene(_scenes[0].id,false)
	var id := _next_scene
	_next_scene += 1
	_receive_scene(id,at,peer,body)
	if not multiplayer.get_peers().is_empty():
		_receive_scene.rpc(id,at,peer,body)


@rpc("authority","call_remote","reliable")
func _receive_scene(id: int, at: Vector3, peer: int, body := "") -> void:
	_scenes.append({"id":id,"at":at,"peer":peer,"until":world.clock.seconds()+SPLAT_LIFE,"seen":false,"caller":0,"body":body})


func scene(id: int) -> Dictionary:
	for place in _scenes:
		if place.id==id:
			return place
	return {}


func _drop_scene(id: int, wiped: bool) -> void:
	_remove_scene(id,wiped)
	if not multiplayer.get_peers().is_empty():
		_remove_scene.rpc(id,wiped)


@rpc("authority","call_remote","reliable")
func _remove_scene(id: int, wiped: bool) -> void:
	var place := scene(id)
	if place.is_empty():
		return
	_scenes.erase(place)
	if wiped:
		_wipe(place.at,0.35)


## Ein Tatort je Durchgang: Wer von den Zivilisten steht nah genug und schaut hin?
func _find_witness() -> void:
	_scan = (_scan+1)%_scenes.size()
	var place: Dictionary = _scenes[_scan]
	var time: float = world.clock.seconds()
	if place.body!="":
		# Die Leiche selbst: Sie zählt dort, wo sie gerade liegt oder getragen wird.
		place.at = world.bodies.place(place.body)
		place.until = time+10.0 if place.at.is_finite() else 0.0
	if time>float(place.until):
		_drop_scene(place.id,false)
		return
	if place.seen:
		return
	if int(place.caller)!=0:
		var caller := instance_from_id(int(place.caller)) as Citizen
		if is_instance_valid(caller) and caller.health>0 and caller.call_progress>=0.0:
			return
		# Der Anruf wurde verhindert: Der Nächste kann es noch finden.
		place.caller = 0
	var spot: Vector3 = place.at+Vector3.UP*0.15
	var space := get_world_3d().direct_space_state
	for body in get_tree().get_nodes_in_group("county_actor"):
		var offset: Vector3 = spot-body.global_position
		if absf(offset.y)>2.2 or offset.length_squared()>WITNESS_REACH*WITNESS_REACH:
			continue
		var actor := body as Citizen
		if not actor or actor.health<=0 or not actor.visible or actor.resting or actor.is_injured() or not actor.reports_to_police() \
			or actor.call_progress>=0.0 or is_instance_valid(actor.seated_car) or actor.has_meta("cashier") or actor.has_meta("casino_owner") \
			or world.security.is_subdued(actor) or actor.get_parent()!=world.population:
			continue
		var flat := offset.slide(Vector3.UP)
		var reach := DARK_REACH if world.lighting.dark_at(spot) and not world.lighting.has_light(actor) else WITNESS_REACH
		if flat.length()>reach or flat.length()>1.6 and flat.normalized().dot(-actor.global_basis.z)<0.25:
			continue
		var eyes := actor.global_position+Vector3.UP*1.4
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes,spot,1)).is_empty():
			continue
		if actor.uniform:
			place.seen = true
			report(place.id)
		else:
			place.caller = actor.get_instance_id()
			world.crime.blood_call(int(place.peer),place.at,actor,int(place.id))
		return


## Der Anruf ist durch (oder ein Polizist steht davor).
func report(id: int) -> void:
	var place := scene(id)
	if place.is_empty():
		return
	place.seen = true
	# Leiche und Blut daneben sind ein Fund, nicht zwei.
	for other in _scenes:
		if other.at.is_finite() and other.at.distance_to(place.at)<7.0:
			other.seen = true
	var suspect := world.players.get_node_or_null(str(place.peer)) as Node3D
	if suspect and suspect.global_position.distance_to(place.at)<SUSPECT_RANGE:
		world.crime.confirm_blood(int(place.peer),place.at)
	world.population._report_incident(place.at,0,false)


# ---------------------------------------------------------------- Wegwischen

## Tatort in Reichweite des Spielers, oder 0.
func reachable(player: Node3D) -> int:
	var feet := player.global_position-Vector3.UP*0.8
	var best := 0
	var nearest := CLEAN_REACH
	for place in _scenes:
		if place.body!="":
			continue
		var distance: float = feet.distance_to(place.at)
		if distance<nearest:
			nearest = distance
			best = place.id
	return best


func request_clean(id: int) -> void:
	if multiplayer.is_server():
		_begin_clean(multiplayer.get_unique_id(),id)
	else:
		_ask_clean.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _ask_clean(id: int) -> void:
	if multiplayer.is_server():
		_begin_clean(multiplayer.get_remote_sender_id(),id)


func _begin_clean(peer: int, id: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var place := scene(id)
	if not player or place.is_empty() or _jobs.has(peer) or player.car_pose>0.03 or player.global_position.distance_to(place.at)>CLEAN_REACH+1.4:
		return
	var start: float = world.clock.seconds()
	_jobs[peer] = {"id":id,"start":start,"at":player.global_position}
	_show_clean(peer,id,start)
	if not multiplayer.get_peers().is_empty():
		_show_clean.rpc(peer,id,start)


@rpc("authority","call_remote","reliable")
func _show_clean(peer: int, id: int, start: float) -> void:
	if start<0.0:
		# Abgebrochen: Was noch da ist, bleibt.
		_cleaning.erase(peer)
		_wipes.clear()
		return
	_cleaning[peer] = {"id":id,"start":start}
	var place := scene(id)
	if not place.is_empty():
		_wipe(place.at,CLEAN_TIME)
		Sounds.play_at(self,&"cloth",place.at,9.0,-6.0,0.8)


## 0 bis 1, solange der Spieler wischt, sonst -1.
func clean_progress(peer: int) -> float:
	var job: Dictionary = _cleaning.get(peer,{})
	if job.is_empty():
		return -1.0
	return clampf((world.clock.seconds()-float(job.start))/CLEAN_TIME,0.0,1.0)


func _tick_jobs() -> void:
	for peer in _jobs.keys():
		var job: Dictionary = _jobs[peer]
		var player := world.players.get_node_or_null(str(peer)) as Node3D
		var stopped: bool = not player or player.health<=0 or player.global_position.distance_to(job.at)>1.2
		if not stopped and world.clock.seconds()-float(job.start)<CLEAN_TIME:
			continue
		_jobs.erase(peer)
		_show_clean(peer,0,-1.0)
		if not multiplayer.get_peers().is_empty():
			_show_clean.rpc(peer,0,-1.0)
		if not stopped:
			_drop_scene(job.id,true)


func _wipe(at: Vector3, seconds: float) -> void:
	for index in _splats.multimesh.visible_instance_count:
		if _splat_at[index].distance_squared_to(at)<WIPE_SIZE*WIPE_SIZE:
			_wipes.append({"index":index,"start":now,"time":seconds,"from":_splat_look[index].b,"at":_splat_at[index]})


func _wipe_step() -> void:
	for i in range(_wipes.size()-1,-1,-1):
		var wipe: Dictionary = _wipes[i]
		var index: int = wipe.index
		if _splat_at[index]!=wipe.at:
			_wipes.remove_at(i)
			continue
		var share := clampf((now-float(wipe.start))/float(wipe.time),0.0,1.0)
		_splat_look[index].b = maxf(_splat_look[index].b,lerpf(wipe.from,1.0,share))
		_splats.multimesh.set_instance_custom_data(index,_splat_look[index])
		if share>=1.0:
			_wipes.remove_at(i)
