extends Node3D
## Blut und Körperteile. Alles sind Einträge in zwei MultiMeshes (Scherben; Tropfen und Stücke), also zwei
## Draw Calls für die ganze Stadt. Flug, Wachsen der Lachen und Verschwinden rechnen die Shader aus der
## Zeit: pro Bild wird nur eine Uhr gesetzt, und auch das nur, solange etwas zu sehen ist. Strahlen gibt es
## nur im Moment des Treffers. Körper, die abgerissen werden, sind die Teile der Leiche (county_ragdoll.gd).
##
## Tatorte: Der Host merkt sich, wo jemand gestorben ist. Findet ein Zivilist das Blut, ruft er die Polizei.
## Wer es vorher wegwischt, hat keinen Tatort mehr.

const Citizen := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
## Flache Blutscherben. Jeder Tote färbt das halbe Zimmer, drei Tote das ganze.
const SPLATS := 14000
const BITS := 900
## So viele Spritzer zu je rund zehn Scherben entstehen höchstens je Physikschritt; der Rest fliegt noch.
const SPLATS_PER_STEP := 10
const SCATTER := 6.0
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
## Lag schon tot im Auto: Blutig, aber es spritzt nichts mehr.
const COLD := 4096
## Verkohlt (Explosion, Feuer): county_ordnance.gd.
const CHARRED := 8192
## Lautlose Hinrichtung: Das Blut alarmiert niemanden und ist nach fünf Sekunden weg.
const BRIEF := 16384
const BRIEF_TIME := 5.0

const MAX_SCENES := 48
const SCENE_SIZE := 3.2
const WIPE_SIZE := 7.5
const WITNESS_REACH := 9.0
const DARK_REACH := 3.5
const CLEAN_TIME := 2.6
const CLEAN_REACH := 2.3
## Ist der Täter beim Anruf noch so nah, bekommt er einen Stern. Sonst kommt nur eine Streife nachsehen.
const SUSPECT_RANGE := 55.0

const RED := Color(0.85,0.012,0.014)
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
var _wipes := PackedInt32Array()
var _cleaning := {}
## Letzte lautlose Hinrichtungen: [Ort, wann das Blut weg ist]
var _brief: Array = []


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
	_stain_near(at,0.04+power*0.03,0.0,1.1)
	if now-_last_hit>0.05:
		_last_hit = now
		_splash_behind(at,way,0.24+power*0.09,5+power*2,1,4.0)
		_splash_behind(at,way+Vector3(randf_range(-0.5,0.5),randf_range(-0.6,0.3),randf_range(-0.5,0.5)),0.20+power*0.06,3+power,1,3.6)


## Tödlicher Treffer. wound: Körperteile (HEAD, ARM, …) und ab Bit 8 die Wucht 1 bis 4.
func death(at: Vector3, way: Vector3, wound: int, skin := Color("#c98e69"), hair := Color("#2c211b")) -> void:
	if (wound&BRIEF)!=0:
		_brief.append([at,now+BRIEF_TIME])
		if _brief.size()>4:
			_brief.pop_front()
	var power := maxi(1,(wound>>8)&7)
	if (wound&COLD)!=0 or not _in_view(at):
		return
	if wound==0 or (wound&DRY)!=0:
		return
	var head := (wound&HEAD)!=0
	var forward := way.normalized() if way.length_squared()>0.001 else Vector3.UP
	_spray(at,way,(90 if head else 30)+power*10,3.0+power)
	_splash_behind(at,way,0.55+power*0.10,16 if head else 10,2 if head else 1,7.0)
	# Rundum, dicht am Körper am meisten: Es fliegt waagerecht weg und fällt auf Boden, Tische oder klatscht an die Wand.
	for i in (105+power*8 if head else 74+power*8):
		var turn := randf()*TAU
		var away := Vector3(cos(turn),0,sin(turn))+forward.slide(Vector3.UP)*randf()*0.8
		var up: bool = head and i%6==0
		_flying.append({"at":at,"way":(away+Vector3.UP*randf_range(0.7,2.4)).normalized() if up else away.normalized(),
			"far":4.5 if up else 0.3+SCATTER*pow(randf(),1.12),"up":up,"kind":2 if head and i%7==0 else 1})
	_stain_near(at,0.16 if head else 0.09)
	if head:
		# Der Kopf zerspringt: Schädel mit Haut und Haar, Knochen, Hirn.
		var pieces: Array[Color] = [skin,skin,skin,hair,hair,BONE,BONE,BRAIN,BRAIN,BRAIN,FLESH,FLESH]
		_burst(at,way,pieces,0.052,3.2+power*0.5)
	if (wound&TORSO)!=0:
		_burst(at,way,[FLESH,FLESH,FLESH,BONE,BONE,RED,RED] as Array[Color],0.045,2.6+power*0.5)
		if power>=3:
			# Der Oberkörper zerplatzt: Rippen, Fleisch, Fetzen in alle Richtungen.
			_burst(at,way,[FLESH,FLESH,FLESH,FLESH,FLESH,BONE,BONE,BONE,BONE,RED,RED,FLESH] as Array[Color],0.075,2.4+power*0.6)
			_burst(at,Vector3.UP,[FLESH,FLESH,BONE,BONE,RED,FLESH] as Array[Color],0.060,3.4)
	if (wound&(ARM[0]|ARM[1]|LEG[0]|LEG[1]))!=0:
		_burst(at,way,[FLESH,FLESH,BONE,RED] as Array[Color],0.036,2.4+power*0.4)
	if (wound&THROAT)!=0:
		_spray(at,Vector3.UP+way*0.6,26,2.6)
	Sounds.play_at(self,&"gore_burst" if head or power>=3 else &"gore_hit",at,24.0,-4.0 if head else -9.0,randf_range(0.92,1.08))


## Wunde an der Schulter: rotes Fleisch, das aus der Seite des Rumpfs kommt, in der Mitte der Knochen.
## torso ist die Figur, deren Breite zählt; parent bekommt die Wunde, at ist der Ansatz des Arms im Rumpf.
static func shoulder(parent: Node3D, torso: Node3D, at: Vector3, into := Transform3D.IDENTITY) -> void:
	var half := 0.19
	for child in torso.get_children():
		if child is MeshInstance3D and child.visible and child.mesh:
			var box: AABB = child.transform*child.get_aabb()
			if box.size.y>0.2 and box.position.y<at.y and box.end.y>at.y-0.12:
				half = maxf(half,box.end.x)
	var side := signf(at.x)
	var spot := Vector3(side*(half-0.012),at.y-0.055,at.z)
	for layer in [[Vector3(0.050,0.150,0.150),Vector3.ZERO,"#d3060a"],[Vector3(0.040,0.100,0.105),Vector3(side*0.022,-0.004,0),"#a30408"],[Vector3(0.036,0.038,0.038),Vector3(side*0.040,0,0),"#ddd0b4"]]:
		var piece := Props.box(parent,layer[0],Vector3.ZERO,Props.material(layer[2],0.0,0.30))
		piece.transform = into*Transform3D(Basis.IDENTITY,spot+layer[1])
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Abgeschossenes Teil einer lebenden Figur: Kopie der sichtbaren Meshes, die wegfliegt und liegen bleibt.
func fling(limb: Node3D, push: Vector3) -> void:
	if not _in_view(limb.global_position):
		return
	var piece := RigidBody3D.new()
	piece.collision_layer = 0
	piece.collision_mask = 1
	piece.mass = 0.6
	piece.angular_damp = 1.2
	add_child(piece)
	var frame := limb.global_transform.orthonormalized()
	piece.global_transform = frame
	var bounds := AABB()
	var first := true
	for mesh in limb.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or not mesh.is_visible_in_tree():
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.material_override = mesh.material_override
		copy.layers = mesh.layers
		piece.add_child(copy)
		copy.transform = frame.affine_inverse()*mesh.global_transform
		var box: AABB = copy.transform*mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		piece.queue_free()
		return
	var shape := BoxShape3D.new()
	shape.size = (bounds.size*0.9).max(Vector3.ONE*0.05)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = bounds.get_center()
	piece.add_child(collider)
	piece.linear_velocity = push+Vector3(randf_range(-1,1),randf_range(1.6,2.8),randf_range(-1,1))
	piece.angular_velocity = Vector3(randf_range(-9,9),randf_range(-9,9),randf_range(-9,9))
	get_tree().create_timer(14.0).timeout.connect(piece.queue_free)


## Welche Teile ein tödlicher Treffer abreißt, nach Wucht 1 bis 4 und Ort am Körper (ab den Füßen).
static func fatal_parts(power: int, at: Vector3) -> int:
	var parts := 0
	if power>=4:
		for part in [HEAD,ARM[0],ARM[1],LEG[0],LEG[1]]:
			parts |= part if randf()<0.72 else 0
		return parts|TORSO|CHARRED|power<<8
	var side := 0 if at.x<0.0 else 1
	if at.y>1.31:
		parts = HEAD if randf()<[0.0,0.45,0.8,1.0][power] else 0
	elif at.y>0.72:
		if absf(at.x)>0.17:
			parts = ARM[side] if randf()<[0.0,0.0,0.4,1.0][power] else 0
		if power>=3:
			parts |= TORSO
	else:
		parts = LEG[side] if randf()<[0.0,0.0,0.35,1.0][power] else 0
	return parts|power<<8


## Lache unter einer Leiche oder einem Verletzten.
func pool(at: Vector3, radius: float, grow := 9.0) -> void:
	if not _in_view(at):
		return
	var ground := _ray(at+Vector3.UP*0.25,at+Vector3.DOWN*1.9)
	if not ground.is_empty() and ground.normal.y>0.6:
		_patch(ground,radius*1.55,clampi(int(radius*radius*92.0),9,112),Vector2(0.13,0.27) if radius>0.5 else Vector2(0.07,0.14),0,grow)


## Wer daneben steht, bekommt etwas ab.
func _stain_near(at: Vector3, amount: float, from := 0.6, to := 2.6) -> void:
	for actor in get_tree().get_nodes_in_group("county_actor"):
		var gap: float = (actor.global_position+Vector3.UP).distance_to(at)
		if gap>=from and gap<to and actor.has_method("stain"):
			actor.stain(amount*(1.0-gap/3.2))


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


func _splash_behind(at: Vector3, way: Vector3, radius: float, count: int, kind: int, reach: float) -> void:
	var direction := way.normalized() if way.length_squared()>0.0001 else Vector3.DOWN
	var found := _ray(at,at+direction*reach)
	if found.is_empty():
		# Nichts dahinter: Es landet ein Stück weiter auf dem Boden.
		var fall := at+direction.slide(Vector3.UP)*randf_range(0.6,1.5)
		found = _ray(fall+Vector3.UP*0.1,fall+Vector3.DOWN*2.6)
	if not found.is_empty():
		_patch(found,radius,count,Vector2(0.05,0.13),kind,0.0)


## Türen, Klappen und alles, was man benutzen kann.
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
		var drop: Dictionary = _flying.pop_back()
		var goal: Vector3 = drop.at+drop.way*drop.far
		var found := _ray(drop.at,goal)
		if found.is_empty() and not drop.up:
			found = _ray(goal,goal+Vector3.DOWN*2.8)
		elif not found.is_empty() and not drop.up and absf(found.normal.y)<0.4:
			# An der Wand kommt es tiefer oder höher an als der Treffer lag.
			var shift: Vector3 = found.position+found.normal*0.05
			var other := _ray(shift+Vector3.UP*randf_range(-1.0,0.5),shift+Vector3.UP*randf_range(-1.0,0.5)-found.normal*0.2)
			if not other.is_empty():
				found = other
		if not found.is_empty():
			_patch(found,randf_range(0.28,0.62),randi_range(8,13),Vector2(0.05,0.17),drop.kind,0.0)


## Legt viele Scherben auf eine feste Fläche. Vier Strahlen messen, wie weit sie nach jeder Seite reicht,
## damit an Kanten nichts in der Luft hängt und nichts durch die Wand ins Nebenzimmer kommt.
func _patch(found: Dictionary, radius: float, count: int, sizes: Vector2, kind: int, grow: float) -> void:
	# Türen, Autos und Züge bewegen sich, dort bliebe der Fleck in der Luft stehen.
	if not found.collider is StaticBody3D or found.collider is AnimatableBody3D or found.collider.is_in_group("county_window") or _moves(found.collider):
		return
	var normal: Vector3 = found.normal
	var along := normal.cross(Vector3.RIGHT if absf(normal.x)<0.8 else Vector3.UP).normalized().rotated(normal,randf()*TAU)
	var side := along.cross(normal)
	var at: Vector3 = found.position
	var room := PackedFloat32Array()
	for way: Vector3 in [along,-along,side,-side]:
		var edge := _ray(at+normal*0.25,at+way*radius-normal*0.06)
		if edge.is_empty():
			room.append(radius*0.2)
		else:
			var offset: Vector3 = edge.position-at
			var flat: bool = absf(offset.dot(normal))<0.12 and edge.normal.dot(normal)>0.85
			room.append(radius if flat else clampf(offset.dot(way)-0.04,0.0,radius))
	for i in count:
		var turn := randf()*TAU
		# Lachen sind innen geschlossen, Spritzer gleichmäßig verstreut.
		var gap := pow(randf(),0.75 if kind==0 else 0.5)
		var u := cos(turn)*gap
		var v := sin(turn)*gap
		var spot := at+along*u*room[0 if u>0.0 else 1]+side*v*room[2 if v>0.0 else 3]
		var size := lerpf(sizes.x,sizes.y,randf()*randf() if kind>0 else randf())
		# Nah an einer Kante bleiben die Scherben klein.
		size = minf(size,0.05+minf(minf(room[0],room[1]),minf(room[2],room[3])))
		var spin := randf()*TAU
		var first := along*cos(spin)+side*sin(spin)
		_write_splat(Basis(first*size,Vector3(now+gap*grow+randf()*0.12,0.10 if grow<=0.0 else 0.9,SPLAT_LIFE),first.cross(normal)*size*randf_range(0.6,1.0)),
			spot,normal,2 if kind==2 and i%3==0 else mini(kind,1))


func _write_splat(shape: Basis, at: Vector3, normal: Vector3, kind: int) -> void:
	var multi := _splats.multimesh
	var index := _next_splat
	_next_splat = (_next_splat+1)%SPLATS
	var lift: Vector3 = at+normal*(0.006+float(index%48)*0.00025)
	multi.set_instance_transform(index,Transform3D(shape,lift))
	var gone := 0.0
	for spot: Array in _brief:
		if now<float(spot[1])+3.0 and at.distance_squared_to(spot[0])<49.0:
			gone = maxf(now+0.3,float(spot[1])-randf()*0.7)
	var look := Color(randf(),float(kind),gone,0.0)
	multi.set_instance_custom_data(index,look)
	_splat_at[index] = lift
	_splat_look[index] = look
	_used(_splats,index,lift)
	_splats_end = maxf(_splats_end,now+SPLAT_LIFE+10.0)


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
		var size := randf_range(0.012,0.045)
		_bit(at,velocity,fly,fly+0.06,Vector3(size,size*0.15,size*randf_range(0.7,1.4)),RED*randf_range(0.8,1.2),0.0)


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


## Nach dem Tod des Spielers holt niemand mehr die Polizei wegen seiner Taten (nur Host).
func forget_killer(peer: int) -> void:
	for place in _scenes:
		if int(place.peer)==peer:
			place.seen = true
	await get_tree().create_timer(4.4).timeout
	if not multiplayer.is_server():
		return
	world.bodies.forget_killer(peer)
	for place in _scenes.duplicate():
		if int(place.peer)==peer:
			_drop_scene(place.id,true)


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
		if world.storage.hidden(place.body):
			return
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


## Wischen abbrechen.
func request_stop() -> void:
	if multiplayer.is_server():
		_stop_clean(multiplayer.get_unique_id())
	else:
		_ask_stop.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_stop() -> void:
	if multiplayer.is_server():
		_stop_clean(multiplayer.get_remote_sender_id())


func _stop_clean(peer: int) -> void:
	if _jobs.erase(peer):
		_show_clean(peer,0,-1.0)
		if not multiplayer.get_peers().is_empty():
			_show_clean.rpc(peer,0,-1.0)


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
		for index in _wipes:
			if _splat_look[index].b>now:
				_splat_look[index].b = 0.0
				_splats.multimesh.set_instance_custom_data(index,_splat_look[index])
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


## Jede Scherbe bekommt einmal ihren Zeitpunkt zum Verschwinden, den Rest macht der Shader.
func _wipe(at: Vector3, seconds: float) -> void:
	for index in _splats.multimesh.visible_instance_count:
		if _splat_at[index].distance_squared_to(at)<WIPE_SIZE*WIPE_SIZE:
			var gone := now+0.05+randf()*seconds
			if _splat_look[index].b<=0.0 or _splat_look[index].b>gone:
				_splat_look[index].b = gone
				_splats.multimesh.set_instance_custom_data(index,_splat_look[index])
			_wipes.append(index)
