extends Node
## Bilder der Gegenstände fürs Inventar: Jedes Modell wird einmal in ein kleines eigenes Bild gezeichnet und
## bleibt danach stehen. Kosten nur beim ersten Anzeigen, höchstens ein Modell je Bild.

signal ready_for(id: StringName)
const Models := preload("res://item_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Weapons := preload("res://weapon_models.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Beasts := preload("res://bestiary.gd")
const CELL := 128
## Diese Kleidungsstücke stehen aufrecht und zeigen ihre Vorderseite.
const UPRIGHT := [&"vest",&"mask",&"eyewear"]

static var _self: Node
## Eigene Lackierungen: Die Bilder im Inventar zeigen die Waffe so, wie man sie bemalt hat.
static var finishes := {}
var _views := {}
var _queue: Array[StringName] = []
var _drawing: SubViewport


static func instance(tree: SceneTree) -> Node:
	if not is_instance_valid(_self):
		_self = new()
		_self.name = "ItemPictures"
		tree.root.add_child.call_deferred(_self)
	return _self


## Fertiges Bild oder null; dann kommt es gleich, siehe ready_for.
func picture(id: StringName) -> Texture2D:
	if DisplayServer.get_name()=="headless" or id==&"":
		return null
	if _views.has(id):
		return _views[id]
	if id not in _queue and not (is_instance_valid(_drawing) and _drawing.get_meta("item")==id):
		_queue.append(id)
	return null


func _process(_delta: float) -> void:
	if is_instance_valid(_drawing):
		if _drawing.get_meta("frame")+2>Engine.get_frames_drawn():
			return
		# Nur das Bild behalten. Die Bühne mit ihrem Speicher auf der Grafikkarte wird frei.
		var id: StringName = _drawing.get_meta("item")
		_views[id] = ImageTexture.create_from_image(_drawing.get_texture().get_image())
		_drawing.queue_free()
		_drawing = null
		ready_for.emit(id)
	if _queue.is_empty():
		return
	var next: StringName = _queue.pop_front()
	var size: Vector2i = Catalog.item(next).get("size",Vector2i.ONE)
	var view := SubViewport.new()
	view.size = Vector2i(mini(size.x,2),mini(size.y,2))*CELL
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	var root := Node3D.new()
	view.add_child(root)
	var box := stand(root,next,{},finishes.get(next,{}))
	light(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	aim(camera,box,next,float(view.size.x)/view.size.y)
	if Beasts.is_enemy(next) and int(Beasts.entry(next).group)!=7:
		# Brustbild: Kopf und Schultern statt der ganzen Figur.
		camera.size = box.size.y*0.52
		camera.position += Vector3.UP*box.size.y*0.25
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.set_meta("item",next)
	view.set_meta("frame",Engine.get_frames_drawn())
	_drawing = view


## Neue Lackierung: Bild beim nächsten Anzeigen neu zeichnen.
func repaint(id: StringName, paint: Dictionary) -> void:
	if finishes.get(id,{})==paint:
		return
	finishes[id] = paint.duplicate()
	_views.erase(id)
	ready_for.emit(id)


# ---------------------------------------------------------------- auch für die große Ansicht (item_inspect.gd)

## Modell so aufbauen, dass seine Mitte im Ursprung liegt. Liefert seine Maße.
static func stand(root: Node3D, id: StringName, parts: Dictionary, paint := {}) -> AABB:
	var holder := Node3D.new()
	root.add_child(holder)
	var model := Node3D.new()
	holder.add_child(model)
	if Beasts.is_enemy(id):
		Beasts.model(model,id)
	elif Catalog.WEAPONS.has(id):
		Weapons.build_set(model,id,paint,parts)
	else:
		Models.build(model,id,Outfits.item(id).get("slot",&"") in UPRIGHT)
	var box := measure(holder)
	holder.position = -box.get_center()
	box.position = -box.size*0.5
	return box


static func measure(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var pending: Array = [[root,Transform3D.IDENTITY]]
	while not pending.is_empty():
		var entry: Array = pending.pop_back()
		for child in entry[0].get_children():
			if not child is Node3D or not child.visible:
				continue
			var pose: Transform3D = entry[1]*child.transform
			if child is GeometryInstance3D:
				var box: AABB = pose*child.get_aabb()
				result = box if first else result.merge(box)
				first = false
			pending.append([child,pose])
	return result if not first else AABB(Vector3.ONE*-0.1,Vector3.ONE*0.2)


static func light(view: Node) -> void:
	for lamp in [[Vector3(-42,35,0),0.85],[Vector3(-18,-150,0),0.60],[Vector3(-30,150,0),0.35]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_energy = lamp[1]
		view.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_CLEAR_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("#c9d4dc")
	air.environment.ambient_light_energy = 0.42
	view.add_child(air)


## Blickrichtung, aus der man am meisten erkennt: lange Seite quer, flache Sachen eher von oben.
static func angle(box: AABB, id: StringName) -> Vector2:
	if Catalog.WEAPONS.has(id):
		return Vector2(PI*0.5-0.12,0.14)
	if Outfits.item(id).get("slot",&"") in UPRIGHT:
		return Vector2(PI+0.42,0.16)
	if Beasts.is_enemy(id):
		return Vector2(PI+0.30,0.06)
	var size := box.size
	var yaw := PI*0.5 if size.z>size.x*1.15 else 0.0
	var flat := size.y<minf(size.x,size.z)*0.45
	return Vector2(yaw+0.42,0.95 if flat else 0.36)


static func aim(camera: Camera3D, box: AABB, id: StringName, aspect: float) -> void:
	var look := angle(box,id)
	var turn := Basis.from_euler(Vector3(-look.y,look.x,0))
	camera.transform = Transform3D(turn,turn.z*4.0)
	# Umriss im Bild ausmessen, damit es das Feld füllt.
	var reach := Vector2.ZERO
	for i in 8:
		var corner := turn.inverse()*box.get_endpoint(i)
		reach = reach.max(Vector2(absf(corner.x),absf(corner.y)))
	camera.size = maxf(reach.y,reach.x/aspect)*2.0*1.10
	camera.near = 0.05
	camera.far = 9.0
