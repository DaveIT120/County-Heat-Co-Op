extends Control
## Zustand des eigenen Wagens als Linienzeichnung (hud.gd): echte Kanten der Karosserie, schräg von oben, ohne
## Hintergrund. Grün = heil, gelb = angeschlagen, rot = kaputt. Dazu Reifenplatzer als große Warnung.
## Gezeichnet wird nur, wenn sich etwas ändert; die Kanten je Modell werden einmal berechnet.

const Body := preload("res://civilian_car_body.gd")
const Paint := preload("res://paint_kit.gd")
const GOOD := Color("#5dff8a")
const WORN := Color("#ffd23a")
const BAD := Color("#ff4a3d")
const TIRES := ["vorne links","hinten links","vorne rechts","hinten rechts"]
const SCALE := 31.0
static var _edges := {}

var car: Node3D
var _state := ""
var _tires := PackedFloat32Array()
var _warning := Label.new()
var _warn_left := 0.0
var _tick := 0.0
var _blink := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	add_child(_warning)
	_warning.top_level = true
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_font_size_override("font_size",26)
	_warning.add_theme_color_override("font_color",BAD)
	_warning.add_theme_color_override("font_outline_color",Color("#1a0705"))
	_warning.add_theme_constant_override("outline_size",9)
	_warning.hide()


static func shade(value: float) -> Color:
	return GOOD if value>66.0 else WORN if value>30.0 else BAD


func watch(next: Node3D) -> void:
	if next!=car:
		car = next
		_state = ""
		_tires = PackedFloat32Array()
	visible = is_instance_valid(car)


func _process(delta: float) -> void:
	if _warn_left>0.0:
		_warn_left -= delta
		_warning.visible = fposmod(_warn_left,0.5)>0.14 or _warn_left<1.6
		if _warn_left<=0.0:
			_warning.hide()
	if not is_instance_valid(car):
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.16
	var now := PackedFloat32Array()
	for wheel in car.wheel_entities:
		now.append(wheel.health)
	if _tires.size()==now.size():
		var burst := []
		var fresh := false
		for i in now.size():
			if now[i]<=0.0:
				burst.append(TIRES[i])
				fresh = fresh or _tires[i]>0.0
		if fresh:
			_warn("⚠ Alle Reifen geplatzt!" if burst.size()==4 else "⚠ Reifen %s geplatzt!" % " und ".join(burst))
	_tires = now
	_blink = not _blink if now.has(0.0) else false
	var state := str([car.condition.round(),roundi(car.fuel/4.0),now,car.wrecked,car.burning,_blink,car.civilian_style])
	if state!=_state:
		_state = state
		queue_redraw()


func _warn(text: String) -> void:
	_warning.text = text
	_warning.reset_size()
	_warning.position = Vector2((get_viewport_rect().size.x-_warning.size.x)*0.5,168)
	_warn_left = 4.0


## Kanten der Karosserie: [Anfang, Ende, Bereich]. 0 = Karosserie, 1 = Motorhaube, 2 = Scheiben.
static func edges_of(style: String) -> Array:
	if _edges.has(style):
		return _edges[style]
	var faces := []
	if style.is_empty():
		faces = _sedan()
	else:
		var form: Dictionary = Body.shape(style,false)
		var points: PackedVector3Array = form.arrays[Mesh.ARRAY_VERTEX]
		var zones: PackedInt32Array = form.zones
		for i in range(0,points.size()-2,3):
			faces.append([points[i],points[i+1],points[i+2],1 if zones[i/3]==Paint.Zone.HOOD else 0])
	var known := {}
	for face in faces:
		var normal: Vector3 = (face[1]-face[0]).cross(face[2]-face[0])
		if normal.length_squared()<0.0000001:
			continue
		normal = normal.normalized()
		for k in 3:
			var a: Vector3 = face[k]
			var b: Vector3 = face[(k+1)%3]
			var ka := Vector3i((a*200.0).round())
			var kb := Vector3i((b*200.0).round())
			if ka==kb:
				continue
			var key := [ka,kb] if [ka.x,ka.y,ka.z]<[kb.x,kb.y,kb.z] else [kb,ka]
			if known.has(key):
				known[key].normals.append(normal)
				known[key].zone = maxi(known[key].zone,face[3])
			else:
				known[key] = {"a":a,"b":b,"normals":[normal],"zone":face[3]}
	var result := []
	var sight := _view().inverse()*Vector3(0,0,1)
	for key in known:
		var edge: Dictionary = known[key]
		var sharp: bool = edge.normals.size()==1
		var seen := false
		for normal: Vector3 in edge.normals:
			sharp = sharp or normal.dot(edge.normals[0])<0.82
			seen = seen or normal.dot(sight)>0.02
		if sharp and seen and edge.a.distance_to(edge.b)>0.10:
			result.append([edge.a,edge.b,edge.zone])
	_edges[style] = result
	return result


## Die Limousine besteht im Spiel aus Einzelteilen; hier reicht ihre Form als Kasten mit Kabine.
static func _sedan() -> Array:
	var faces := []
	var add := func(low: Array, high: Array, zone: int):
		for i in 4:
			var j := (i+1)%4
			faces.append([low[i],low[j],high[j],zone])
			faces.append([low[i],high[j],high[i],zone])
		faces.append([high[0],high[1],high[2],zone])
		faces.append([high[0],high[2],high[3],zone])
	var ring := func(x: float, y: float, front: float, back: float): return [Vector3(-x,y,front),Vector3(-x,y,back),Vector3(x,y,back),Vector3(x,y,front)]
	add.call(ring.call(0.90,0.36,-0.72,2.05),ring.call(0.90,0.92,-0.72,2.05),0)
	add.call(ring.call(0.88,0.36,-2.05,-0.72),ring.call(0.84,0.88,-2.05,-0.72),1)
	add.call(ring.call(0.82,0.92,-0.72,1.18),ring.call(0.70,1.42,-0.28,0.92),0)
	return faces


static func _view() -> Basis:
	return Basis(Vector3.RIGHT,0.92)*Basis(Vector3.UP,-0.55)


static func _flat(at: Vector3) -> Vector2:
	var seen := _view()*(at-Vector3(0,0.55,0))
	return Vector2(seen.x,-seen.y)*SCALE


func _draw() -> void:
	if not is_instance_valid(car):
		return
	var center := Vector2(84,-172)
	var engine: float = minf(car.condition.y,minf(car.condition.z,car.condition.w))
	var tones := [shade(car.condition.x),shade(engine)]
	if car.wrecked:
		tones = [BAD,BAD]
	var lines := [PackedVector2Array(),PackedVector2Array()]
	for edge: Array in edges_of(car.civilian_style):
		lines[edge[2]].append(center+_flat(edge[0]))
		lines[edge[2]].append(center+_flat(edge[1]))
	for zone in 2:
		if not lines[zone].is_empty():
			draw_multiline(lines[zone],Color(0,0,0,0.45),3.0)
			draw_multiline(lines[zone],tones[zone],1.3,true)
	for wheel in car.wheel_entities:
		_draw_wheel(center,wheel)
	# Was angeschlagen ist, steht daneben.
	var font := ThemeDB.fallback_font
	var row := center+Vector2(74,-34)
	var notes := [["Karosserie",car.condition.x],["Motor",car.condition.y],["Zündung",car.condition.z],["Leitung",car.condition.w],["Tank",car.fuel]]
	if car.burning:
		notes = [["BRENNT!",0.0]]
	for note in notes:
		var value: float = note[1]
		if value>66.0 or note[0]=="Tank" and value>25.0:
			continue
		var text: String = note[0] if car.burning else "%s %d %%" % [note[0],ceili(value)]
		draw_string_outline(font,row,text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,5,Color(0,0,0,0.7))
		draw_string(font,row,text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,shade(value if note[0]!="Tank" else value*1.2))
		row.y += 17


func _draw_wheel(center: Vector2, wheel: Node3D) -> void:
	var flat: bool = wheel.health<=0.0
	var tone := shade(wheel.health)
	if flat and _blink:
		tone = Color(BAD,0.35)
	var hub: Vector3 = wheel.position
	var ring := PackedVector2Array()
	for i in 15:
		var angle := i*TAU/14.0
		var radius := 0.34*(0.72 if flat and sin(angle)<-0.2 else 1.0)
		ring.append(center+_flat(hub+Vector3(signf(hub.x)*0.10,sin(angle)*radius,cos(angle)*radius)))
	draw_polyline(ring,Color(0,0,0,0.5),4.0)
	draw_polyline(ring,tone,2.0,true)
	if flat:
		var middle := center+_flat(hub+Vector3(signf(hub.x)*0.10,0,0))
		for way: Vector2 in [Vector2(1,1),Vector2(1,-1)]:
			draw_line(middle-way*6.0,middle+way*6.0,tone,2.4,true)
