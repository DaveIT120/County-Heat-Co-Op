extends Node3D
## Setzt ein Händlermodell (models/merchants.glb) auf die Gelenke von crew_model.gd, wie kranich_rig.gd beim Boss.
## Jedes Teil wird zu einer einzigen Oberfläche verbacken: Farbe und Stoff stehen in den Eckpunkten, alle Händler
## teilen ein Material. So kostet eine Figur rund zwölf Zeichenaufrufe. Dazu: Sprüche, Mundbewegung, Anhängsel.

const Merchants := preload("res://merchants.gd")
const Fabric := preload("res://character_skin.gd")
const Face := preload("res://crew_face.gd")
const Voices := preload("res://voice_bank.gd")
const FILE := "res://models/merchants.glb"
## Bosse der Viertel, gleicher Aufbau. Ihre Teile werden erst verbacken, wenn sie gebraucht werden.
const BOSS_FILE := "res://models/bosses.glb"
const GANG_FILE := "res://models/gangs.glb"
## Frisuren, Schmuck und Roboter (looks.gd).
const LOOK_FILE := "res://models/looks.glb"
## Platzhalterfarben im Baukasten (art/blender/gangs.py).
const DYES := {"010203":"skin","020304":"hair","030405":"gang","040506":"dark"}
const LAYERS := {"skin":1,"hair":2,"cotton":3,"denim":4,"wool":5,"leather":6,"nylon":7,"rubber":8,"knit":9,"neutral":0,"metal":20,"gloss":30,"glow":40}
const JOINTS := ["Becken","Rumpf","Kopf","OberarmL","OberarmR","UnterarmL","UnterarmR","OberschenkelL","OberschenkelR","SchienbeinL","SchienbeinR"]
const TAIL_AT := Vector3(0.10,0.070,0.146)
const GREET_RANGE := 4.2
const QUIET := 38.0

static var _parts := {}
static var _raw := {}
static var _skin: ShaderMaterial
static var _loaded := false
## Nur einer redet auf einmal.
static var _speaker: Node3D

var id: StringName
var figure: Node3D
var _loose: Array[Dictionary] = []
var _bubble: Label3D
var _talk := 0.0
var _hush := 1.5
var _look := 0.0
var _last := Vector3.INF
var _speed := Vector3.ZERO
var _near := false
var _afraid := false
var _boss := false
var _sets: Array = []
var _tints := {}


static func available() -> bool:
	if not _loaded:
		_loaded = true
		if ResourceLoader.exists(FILE):
			_read()
	return not _parts.is_empty()


static func _read() -> void:
	_skin = ShaderMaterial.new()
	_skin.shader = Fabric.SURFACE
	_skin.set_shader_parameter("char_detail",Fabric.DETAIL)
	_skin.set_shader_parameter("char_normal",Fabric.NORMAL)
	_skin.set_shader_parameter("srgb_vertex",true)
	_open(FILE,func(label: String, mesh: Mesh, at: Transform3D): _parts[label] = _bake(mesh,at))


static func _open(file: String, take: Callable) -> void:
	var packed := load(file) as PackedScene
	if not packed:
		return
	var root := packed.instantiate()
	for node: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		take.call(str(node.get_parent().name) if node.get_parent()!=root else str(node.name).trim_suffix("_Mesh"),node.mesh,node.transform)
	root.free()


## Beim Laden der Welt vorab öffnen, damit der erste Auftritt nicht ruckelt.
static func warm() -> void:
	_fetch()


## Ein Teil der Bosse oder des Baukastens, bei Bedarf verbacken und umgefärbt.
static func _special(label: String, tints := {}) -> ArrayMesh:
	if not available():
		return null
	_fetch()
	if not _raw.has(label):
		return null
	var key := label+"|"+str(tints.get("skin",""))+str(tints.get("hair",""))+str(tints.get("gang","")) if not tints.is_empty() else label
	if not _parts.has(key):
		_parts[key] = _bake(_raw[label][0],_raw[label][1],tints)
	return _parts[key]


static func _fetch() -> void:
	if not _raw.is_empty():
		return
	for file in [BOSS_FILE,GANG_FILE,LOOK_FILE]:
		if ResourceLoader.exists(file):
			_open(file,func(piece: String, mesh: Mesh, at: Transform3D): _raw[piece] = [mesh,at])


## Kopfschmuck eines seltenen Bosses zum Selbertragen, Ursprung im Kopfgelenk.
static func trophy(boss: StringName) -> ArrayMesh:
	return _special(str(boss)+"_Beute")


static func _bake(source: Mesh, at: Transform3D, tints := {}) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var turn := at.basis.inverse().transposed()
	for surface in source.get_surface_count():
		var data := source.surface_get_arrays(surface)
		var label := source.surface_get_material(surface).resource_name.get_slice(".",0)
		var paint_code := label.get_slice("#",1)
		var tint := Color(str(tints[DYES[paint_code]])) if DYES.has(paint_code) and tints.has(DYES[paint_code]) else Color("#"+paint_code)
		tint.a = float(LAYERS.get(label.get_slice("#",0),0))/255.0
		var first := points.size()
		points.append_array(at*(data[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for normal: Vector3 in data[Mesh.ARRAY_NORMAL]:
			normals.append((turn*normal).normalized())
		var paint := PackedColorArray()
		paint.resize(points.size()-first)
		paint.fill(tint)
		colors.append_array(paint)
		for index: int in data[Mesh.ARRAY_INDEX]:
			indices.append(first+index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_skin)
	return mesh


## Auf eine fertig gebaute Figur anwenden, vor dem Zusammenfassen der Boxen.
func dress(model: Node3D, merchant: StringName, appearance := {}) -> void:
	figure = model
	_sets = appearance.get("sets",[str(merchant)])
	_tints = appearance.get("tints",{})
	id = merchant
	name = "MerchantRig"
	set_meta("keep_live",true)
	model.add_child(self)
	if id==&"mix" or Merchants.Bosses.PEOPLE.has(id):
		_boss = true
	else:
		add_to_group("merchant")
	var keep: Array[Node] = [model._held_pistol,model._carry_anchor,model._service_anchor,model.face]
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if keep.any(func(anchor: Node): return is_instance_valid(anchor) and anchor.is_ancestor_of(mesh)):
			continue
		if mesh.get_parent()==model._head and mesh.mesh is BoxMesh:
			var size: Vector3 = (mesh.mesh as BoxMesh).size
			if not str(_sets[0]).begins_with("r_") and [Face.EYE_WHITE,Face.IRIS,Face.BROW,Face.MOUTH].any(func(kept: Vector3): return size.is_equal_approx(kept)):
				continue
		mesh.hide()
	var pivots := {"Becken":model._hips,"Rumpf":model._torso,"Kopf":model._head,
		"OberarmL":model._arms[0],"OberarmR":model._arms[1],"UnterarmL":model._forearms[0],"UnterarmR":model._forearms[1],
		"OberschenkelL":model._thighs[0],"OberschenkelR":model._thighs[1],"SchienbeinL":model._shins[0],"SchienbeinR":model._shins[1]}
	for piece: String in JOINTS:
		_attach(piece,pivots[piece])
	for side in [-1.0,1.0]:
		var tail := _attach("SchossL" if side<0.0 else "SchossR",model._hips,TAIL_AT*Vector3(side,1,1))
		if tail:
			_loose.append({"node":tail,"thigh":0 if side<0.0 else 1,"angle":Vector2.ZERO,"speed":Vector2.ZERO,"free":0.55})
	var swing: Dictionary = Merchants.person(id).get("swing",{})
	for piece: String in swing:
		var part := _attach(piece,pivots[swing[piece][0]],swing[piece][1])
		if part:
			_loose.append({"node":part,"thigh":-1,"angle":Vector2.ZERO,"speed":Vector2.ZERO,"free":1.0})
	_hush = randf_range(0.4,2.0)


func _attach(piece: String, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var made: MeshInstance3D = null
	for entry: String in _sets:
		# „vito:Kopf“ nimmt nur dieses eine Teil, damit ein bekannter Kopf auf einem anderen Körper sitzen kann.
		var set_name := entry.get_slice(":",0)
		if entry.contains(":") and entry.get_slice(":",1)!=piece:
			continue
		var label := "%s_%s" % [set_name,piece]
		var mesh: ArrayMesh = _parts[label] if _parts.has(label) else _special(label,_tints)
		if mesh:
			made = _hang(mesh,piece,parent,at)
	return made


func _hang(mesh: ArrayMesh, piece: String, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = piece
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 160.0
	part.set_meta("keep_live",true)
	parent.add_child(part)
	part.position = at
	return part


func _process(delta: float) -> void:
	if not is_instance_valid(figure) or not figure.is_visible_in_tree():
		return
	delta = clampf(delta,0.001,0.1)
	_swing(delta)
	if _talk>0.0:
		_talk -= delta
		if is_instance_valid(figure.face):
			# Silben: offen, zu, offen – bis der Spruch zu Ende ist.
			figure.face.talk = maxf(figure.face.talk,clampf(0.35+sin(_talk*21.0)*0.45+sin(_talk*13.0+1.0)*0.3,0.0,1.0))
		if _talk<=0.0 or _speaker!=self:
			_talk = 0.0
			_bubble.hide()
	_hush -= delta
	if _boss:
		return
	_look -= delta
	if _look<=0.0:
		_look = 0.3
		_watch()


## Wer nahe herankommt, wird angesprochen. Danach ist eine Weile Ruhe.
func _watch() -> void:
	var world := get_tree().current_scene
	if not world or not world.get("players") is Node or get_viewport()!=world.get_viewport():
		return
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	var near: bool = player!=null and player.health>0 and player.car_pose<0.03 and player.global_position.distance_squared_to(global_position)<GREET_RANGE*GREET_RANGE
	var owner_actor := figure.get_parent()
	var alive: bool = not "health" in owner_actor or int(owner_actor.health)>0
	var scared := _scared(owner_actor)
	if near and scared and not _afraid and alive:
		speak("fear")
	elif near and not _near and _hush<=0.0 and alive and not scared and Voices.may_talk(global_position,3.5):
		speak("greet")
	world.quests.badge(self,str(id) if alive else "",2.02)
	_afraid = scared
	_near = near


static func _scared(actor: Node) -> bool:
	return "panic_until" in actor and float(actor.panic_until)>0.0


func speak(mood: String) -> void:
	var text := Merchants.line(id,mood)
	if text.is_empty() or not is_instance_valid(figure):
		return
	if not is_instance_valid(_bubble):
		_bubble = Label3D.new()
		_bubble.name = "Blase"
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.font_size = 30
		_bubble.pixel_size = 0.0034
		_bubble.outline_size = 9
		_bubble.modulate = Color("#ffe9b8")
		_bubble.outline_modulate = Color("#14110c")
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble.width = 560.0
		_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_bubble.position = Vector3(0,1.42,0)
		_bubble.visibility_range_end = 12.0
		add_child(_bubble)
	_speaker = self
	Voices.speak(self,str(id),text,0.7)
	_bubble.text = text
	_bubble.show()
	_talk = clampf(1.4+text.length()*0.055,2.4,6.5)
	_hush = QUIET


## Mantelschöße, Laternen, Schlüssel: Pendel, die nach unten ziehen und Bewegungen nachschwingen.
func _swing(delta: float) -> void:
	if _loose.is_empty():
		return
	var at: Vector3 = figure._hips.global_position
	var push := Vector3.ZERO
	if _last.is_finite():
		var speed := (at-_last)/delta
		push = figure._hips.global_basis.inverse()*(speed-_speed).limit_length(6.0)
		_speed = speed
	_last = at
	var time := Time.get_ticks_msec()*0.001
	for entry in _loose:
		var node: Node3D = entry.node
		var parent := node.get_parent() as Node3D
		var down := parent.global_basis.inverse()*Vector3.DOWN
		var goal := Vector2(atan2(-down.z,-down.y),atan2(down.x,-down.y))+Vector2(sin(time*1.3+node.position.x*9.0),cos(time*1.1))*0.025
		if entry.thigh>=0:
			var thigh: float = figure._thighs[entry.thigh].rotation.x
			goal = Vector2(minf(goal.x*0.4+minf(thigh,0.0)*0.8,0.05),goal.y*0.3)
		var free: float = entry.free
		var speed: Vector2 = entry.speed
		speed += ((goal-entry.angle)*58.0-speed*4.2+Vector2(push.z,-push.x)*3.0*free)*delta
		entry.speed = speed
		entry.angle = (entry.angle+speed*delta).limit_length(1.2)
		node.rotation = Vector3(entry.angle.x,0,entry.angle.y)
