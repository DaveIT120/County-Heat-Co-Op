extends Node3D
## Nachtlicht ohne echte Lampen, drei Draw Calls: das nächste Haus Raum für Raum (Licht nur durch offene
## Türen), alle übrigen Häuser als Sammelbild und alle Lichtkegel. Echte Lampen hätten keinen Schatten,
## schienen durch Wände und flackerten, weil der Renderer nur acht je Mesh erlaubt.
## Tagsüber versteckt, dann liest auch niemand Tiefen- und Bildpuffer.

## Dahinter ist nichts mehr zu tun; davor blendet der Shader weich aus, damit nichts umspringt.
const ROOM_REACH := 220.0
const MAX_ROOMS := 4000
const STRIDE := 16
const MAX_CONES := 24
## Neue Etagen je Durchgang: Grundrisse zu berechnen kostet beim ersten Mal etwas.
const NEW_FLOORS := 8

var light: Node3D
var _rooms: MultiMeshInstance3D
var _cones: MultiMeshInstance3D
var _paint: ShaderMaterial
var _glare: ShaderMaterial
var _houses := []
const HOUSE_ROOMS := 40
const HOUSE_DOORS := 20
## Durchgänge, durch die das Handylicht ins Nebenzimmer fällt: Türen, offene Bögen, abgeschraubte Gitter.
const HOUSE_GATES := 14
const PHONES := 3
var lit_rooms := 0
var _house: MeshInstance3D
var _plan: ShaderMaterial
## Haus mit genauer Berechnung, seine Räume, Etagen und Türen.
var detail: Node3D
var _detail_rooms := []
var _detail_levels := Vector2i(-1,-1)
var _doors := []
var _gates := []
var _door_look := 0.0
var _sites := {}
var _built_at := Vector3.INF
var _wait := 0.0
var _unfinished := false
var _detail_stamp := ""
var _fresh := 0


func setup(owner_light: Node3D) -> void:
	light = owner_light
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://night_rooms.gdshader")
	_paint.render_priority = -6
	_glare = ShaderMaterial.new()
	_glare.shader = preload("res://light_cone.gdshader")
	_glare.render_priority = -5
	_rooms = _batch(BoxMesh.new(),MAX_ROOMS,_paint)
	_plan = ShaderMaterial.new()
	_plan.shader = preload("res://night_house.gdshader")
	_plan.render_priority = -6
	_house = MeshInstance3D.new()
	_house.mesh = BoxMesh.new()
	_house.material_override = _plan
	_house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_house.hide()
	add_child(_house)
	var cone := BoxMesh.new()
	cone.size = Vector3(18.0,10.0,36.0)
	var shifted := ArrayMesh.new()
	var arrays := cone.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] += Vector3(0,-0.5,-18.0)
	arrays[Mesh.ARRAY_VERTEX] = points
	shifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_cones = _batch(shifted,MAX_CONES,_glare)


func _batch(mesh: Mesh, limit: int, material: Material) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = limit
	batch.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE*-3000.0,Vector3.ONE*6000.0)
	node.hide()
	add_child(node)
	return node


func cone_count() -> int:
	return _cones.multimesh.visible_instance_count if _cones.visible else 0


## poses: Lampen mit Blick nach -Z; shapes: Reichweite, halber Lampenabstand, Kosinus außen und innen.
func set_cones(poses: Array[Transform3D], shapes: Array[Color], night: float) -> void:
	var count := mini(poses.size(),MAX_CONES)
	_cones.visible = count>0
	if count==0:
		return
	_cones.multimesh.visible_instance_count = count
	_glare.set_shader_parameter("night",night)
	for i in count:
		_cones.multimesh.set_instance_transform(i,poses[i])
		_cones.multimesh.set_instance_custom_data(i,shapes[i])


func tick(view: Camera3D, night: float, home: Node3D, delta: float) -> void:
	_rooms.visible = night>0.02 and _rooms.multimesh.visible_instance_count>0
	_house.visible = night>0.02 and is_instance_valid(detail)
	if night<=0.02:
		_built_at = Vector3.INF
		detail = null
		return
	_paint.set_shader_parameter("strength",night)
	_plan.set_shader_parameter("strength",night)
	var at := view.global_position
	_wait -= delta
	var focus := home
	if not focus:
		focus = light.world.city.nearest_building(at,14.0)
		if focus and not light.has_rooms(focus):
			focus = null
	var level: int = focus.floor_for(at) if focus else 0
	var stamp: String = light._floor_key(focus,level) if focus else ""
	if focus!=detail or stamp!=_detail_stamp:
		detail = focus
		_detail_stamp = stamp
		_wait = 0.0
		if focus:
			_study(focus,level)
		_rebuild(at)
	elif _wait<=0.0 and (_unfinished or _wait< -4.0 or _built_at.distance_to(at)>7.0):
		_wait = 0.25
		_rebuild(at)
	if is_instance_valid(detail):
		_watch_doors(delta)
		_house.show()


## Räume des nächsten Hauses: die Etage der Kamera und je eine darüber und darunter.
func _study(site: Node3D, level: int) -> void:
	_detail_levels = Vector2i(maxi(0,level-1),mini(site.storeys,level+1))
	_detail_rooms.clear()
	var half: Vector2 = site.footprint*0.5
	var rects := PackedVector4Array()
	var infos := PackedVector4Array()
	for floor_index in [level,level-1,level+1]:
		if floor_index<_detail_levels.x or floor_index>_detail_levels.y:
			continue
		var span := _floor_span(site,floor_index)
		for room: Dictionary in light._floor_rooms(site,floor_index):
			var rect: Rect2 = room.rect.intersection(Rect2(-half,half*2.0))
			if rect.size.x<0.2 or rect.size.y<0.2 or _detail_rooms.size()>=HOUSE_ROOMS:
				continue
			var middle := rect.get_center()
			_detail_rooms.append({"rect":rect,"bottom":span.x,"top":span.y,"lit":room.lit,"lamp":Vector3(middle.x,span.y-0.55,middle.y)})
			rects.append(Vector4(middle.x,middle.y,rect.size.x*0.5,rect.size.y*0.5))
			infos.append(Vector4(span.x,span.y,float(room.lit),0.0))
	_plan.set_shader_parameter("room_count",_detail_rooms.size())
	rects.resize(HOUSE_ROOMS)
	infos.resize(HOUSE_ROOMS)
	_plan.set_shader_parameter("room_rect",rects)
	_plan.set_shader_parameter("room_info",infos)
	var bottom := _floor_span(site,_detail_levels.x).x
	var top := _floor_span(site,_detail_levels.y).y
	_plan.set_shader_parameter("bounds",Vector4(half.x,half.y,bottom,top))
	_plan.set_shader_parameter("to_house",site.global_transform.affine_inverse())
	# Etwas größer als das Haus: Licht fällt auch durch die offene Haustür auf den Gehweg.
	var reach := 8.0
	_house.global_transform = site.global_transform*Transform3D(Basis.from_scale(Vector3(site.footprint.x+reach*2.0,top-bottom+4.0,site.footprint.y+reach*2.0)),Vector3(0,(top+bottom)*0.5,0))
	_doors.clear()
	_gates.clear()
	_door_look = 0.0


func detail_room(at: Vector3) -> int:
	if not is_instance_valid(detail):
		return -1
	var local: Vector3 = detail.to_local(at)
	for i in _detail_rooms.size():
		var room: Dictionary = _detail_rooms[i]
		if local.y>room.bottom and local.y<=room.top and room.rect.has_point(Vector2(local.x,local.z)):
			return i
	return -1


## Türen, Bögen und offene Gitter zwischen zwei Räumen; _doors sind die zwischen hell und dunkel. Räume werden nachgeladen, darum alle 1,5 s neu nachsehen.
func _find_doors() -> void:
	var known := {}
	for door in _doors:
		known[door.node] = door.open
	for gate in _gates:
		if gate.node:
			known[gate.node] = gate.open
	_doors.clear()
	_gates.clear()
	var sources: Array[Node] = [detail]
	for room in [detail.ground_room,detail.get("_rear_shell")]+detail.loaded_rooms.values():
		if is_instance_valid(room):
			sources.append(room)
	for source in sources:
		for gap: Dictionary in source.get_meta("wall_gaps",[]):
			var at: Vector3 = detail.to_local(source.to_global(gap.at))
			_place_gate(null,at,(detail.global_basis.inverse()*(source.global_basis*(gap.way as Vector3))).normalized(),gap.width,2.6,1.0)
		for node in source.get_children():
			var kind: String = str(node.get("kind"))
			if kind!="door" or not node.get("doorway_width"):
				continue
			_add_gate(node,node.doorway_width,2.2,known.get(node,float(node.opened)))


func _add_gate(node: Node3D, width: float, height: float, open: float) -> void:
	var local: Transform3D = detail.global_transform.affine_inverse()*node.global_transform
	_place_gate(node,local.origin,local.basis.z.normalized(),width,height,open)


func _place_gate(node: Node3D, at: Vector3, through: Vector3, width: float, height: float, open: float) -> void:
	var front := detail_room(detail.to_global(at+through*0.45+Vector3.UP))
	var back := detail_room(detail.to_global(at-through*0.45+Vector3.UP))
	if front==back:
		return
	_gates.append({"node":node,"at":at,"way":through,"width":width,"height":height,"open":open,"front":front,"back":back})
	var front_lit: bool = front>=0 and _detail_rooms[front].lit
	var back_lit: bool = back>=0 and _detail_rooms[back].lit
	if front_lit!=back_lit:
		_doors.append({"node":node,"at":at,"way":through,"width":width,"height":height,"dark":back if front_lit else front,"lamp":_lamp_near(_detail_rooms[front if front_lit else back],at),"open":open})


## In langen Fluren hängt mehr als eine Lampe: Durch eine Öffnung scheint die nächste.
func _lamp_near(room: Dictionary, at: Vector3) -> Vector3:
	var rect: Rect2 = room.rect
	var lamp: Vector3 = room.lamp
	if rect.size.y>rect.size.x*2.5:
		lamp.z = clampf(at.z,rect.position.y+0.6,rect.end.y-0.6)
	elif rect.size.x>rect.size.y*2.5:
		lamp.x = clampf(at.x,rect.position.x+0.6,rect.end.x-0.6)
	return lamp


## Bögen ohne Tür stehen nur im Grundriss.
func _find_arches() -> void:
	if not detail.has_method("generated_floor"):
		return
	for level in range(_detail_levels.x,_detail_levels.y+1):
		if detail.has_method("open_floor") and detail.open_floor(level):
			_open_stairs(level)
		for edge in detail.generated_floor(level).get("walls",[]):
			if edge.kind=="open":
				var middle: Vector2 = (edge.from as Vector2).lerp(edge.to,0.5)
				var along: Vector2 = (edge.from as Vector2).direction_to(edge.to)
				_place_gate(null,Vector3(middle.x,detail.floor_height(level),middle.y),Vector3(-along.y,0,along.x),float(edge.get("width",edge.from.distance_to(edge.to))),2.3,1.0)


## Schmales Haus: Über der Treppe grenzen Zimmer ohne Wand aneinander, und durch das Loch im Boden scheint es
## von der einen Etage in die andere (Abglanz rund um das Loch, ohne Richtung).
func _open_stairs(level: int) -> void:
	var hole: Vector2 = detail.stair_hole()
	var deck: float = detail.floor_height(level)
	var rooms: Array = []
	for i in _detail_rooms.size():
		if deck+1.0>_detail_rooms[i].bottom and deck+1.0<_detail_rooms[i].top:
			rooms.append(i)
	if rooms.size()==2:
		var a: Rect2 = _detail_rooms[rooms[0]].rect
		var b: Rect2 = _detail_rooms[rooms[1]].rect
		if detail.turned:
			var cut := a.end.x if absf(a.end.x-b.position.x)<0.05 else a.position.x
			_place_gate(null,Vector3(cut,deck,hole.y),Vector3(1,0,0),detail.stair,2.9,1.0)
		else:
			var cut := a.end.y if absf(a.end.y-b.position.y)<0.05 else a.position.y
			_place_gate(null,Vector3(hole.x,deck,cut),Vector3(0,0,1),detail.stair,2.9,1.0)
	var over := detail_room(detail.to_global(Vector3(hole.x,deck+0.6,hole.y)))
	var under := detail_room(detail.to_global(Vector3(hole.x,deck-0.8,hole.y)))
	if over>=0 and under>=0 and _detail_rooms[over].lit!=_detail_rooms[under].lit:
		_doors.append({"node":null,"at":Vector3(hole.x,deck-1.0,hole.y),"way":Vector3.ZERO,"width":1.0,"height":1.0,
			"dark":under if _detail_rooms[over].lit else over,"lamp":Vector3(hole.x,deck,hole.y),"open":2.4})


func _watch_doors(delta: float) -> void:
	_door_look -= delta
	if _door_look<=0.0:
		_door_look = 1.5
		_find_doors()
		_find_arches()
		# Reicht der Platz nicht, zählen die nächsten.
		var eye: Vector3 = detail.to_local(get_viewport().get_camera_3d().global_position) if get_viewport().get_camera_3d() else Vector3.ZERO
		_doors.sort_custom(func(a,b): return a.at.distance_squared_to(eye)<b.at.distance_squared_to(eye))
	var at := PackedVector4Array()
	var way := PackedVector4Array()
	var lamp := PackedVector4Array()
	for door in _doors:
		if door.node:
			if not is_instance_valid(door.node):
				continue
			door.open = move_toward(door.open,float(door.node.opened or door.node.has_meta("open_entry")),delta*3.0)
		if door.open<=0.01 or at.size()>=HOUSE_DOORS:
			continue
		at.append(Vector4(door.at.x,door.at.y,door.at.z,door.width*0.5*lerpf(0.4,1.0,door.open)))
		way.append(Vector4(door.way.x,door.way.z,door.height,float(door.dark)))
		lamp.append(Vector4(door.lamp.x,door.lamp.y,door.lamp.z,door.open))
	_plan.set_shader_parameter("door_count",at.size())
	if not at.is_empty():
		for list in [at,way,lamp]:
			list.resize(HOUSE_DOORS)
		_plan.set_shader_parameter("door_at",at)
		_plan.set_shader_parameter("door_way",way)
		_plan.set_shader_parameter("door_lamp",lamp)


func open_light_doors() -> int:
	return _doors.filter(func(door): return door.open>0.5).size()


## Nur die offenen Durchgänge der Zimmer, in denen gerade ein Handy leuchtet.
func _send_gates(phones: PackedVector4Array, rooms: PackedFloat32Array) -> void:
	var at := PackedVector4Array()
	var way := PackedVector4Array()
	var sides := PackedVector2Array()
	for gate in _gates:
		if gate.node:
			if not is_instance_valid(gate.node):
				continue
			gate.open = move_toward(gate.open,float(gate.node.opened or gate.node.has_meta("open_entry")),get_process_delta_time()*3.0)
		if gate.open<=0.01 or at.size()>=HOUSE_GATES:
			continue
		var used := false
		for i in phones.size():
			used = used or phones[i].w>0.0 and (int(rooms[i])==gate.front or int(rooms[i])==gate.back)
		if used:
			at.append(Vector4(gate.at.x,gate.at.y,gate.at.z,gate.width*0.5*lerpf(0.4,1.0,gate.open)))
			way.append(Vector4(gate.way.x,gate.way.z,gate.height,gate.open))
			sides.append(Vector2(gate.front,gate.back))
	_plan.set_shader_parameter("gate_count",at.size())
	if not at.is_empty():
		at.resize(HOUSE_GATES)
		way.resize(HOUSE_GATES)
		sides.resize(HOUSE_GATES)
		_plan.set_shader_parameter("gate_at",at)
		_plan.set_shader_parameter("gate_way",way)
		_plan.set_shader_parameter("gate_sides",sides)


## Handylichter im nächsten Haus. true: hier berechnet, ins Nebenzimmer kommt es nur durch offene Türen.
func set_phones(places: Array[Vector3], reach: float) -> Array[bool]:
	var taken: Array[bool] = []
	var at := PackedVector4Array()
	var rooms := PackedFloat32Array()
	for place in places:
		var room := detail_room(place)
		taken.append(room>=0 and at.size()<PHONES)
		if taken.back():
			var local: Vector3 = detail.to_local(place)
			at.append(Vector4(local.x,local.y,local.z,reach))
			rooms.append(room)
	at.resize(PHONES)
	rooms.resize(PHONES)
	_send_gates(at,rooms)
	_plan.set_shader_parameter("phone_at",at)
	_plan.set_shader_parameter("phone_room",rooms)
	return taken


## Grenzen in der Mitte der Decken: Genau auf einer Fläche würde sie zwischen hell und dunkel flackern.
static func _floor_span(site: Node3D, level: int) -> Vector2:
	return Vector2(0.02 if level==0 else site.floor_height(level)-0.125,site.ground_height-0.04 if site.storeys<=0 else site.floor_height(level+1)-0.125)


func _rebuild(at: Vector3) -> void:
	_built_at = at
	if _houses.is_empty():
		for site in light.world.city.get_children():
			if light.has_rooms(site):
				_houses.append(site)
	_houses = _houses.filter(func(site): return is_instance_valid(site))
	var near := []
	for site: Node3D in _houses:
		var gap := at.distance_squared_to(site.global_position)
		if gap<ROOM_REACH*ROOM_REACH and light.has_rooms(site):
			near.append([gap,site])
	near.sort_custom(func(a,b): return a[0]<b[0])
	lit_rooms = 0
	_unfinished = false
	_fresh = NEW_FLOORS
	var data := PackedFloat32Array()
	for entry in near:
		var part := _site_rooms(entry[1])
		for level in part.levels.size():
			if entry[1]==detail and level>=_detail_levels.x and level<=_detail_levels.y:
				continue
			if (data.size()+part.levels[level].size())/STRIDE<=MAX_ROOMS:
				data.append_array(part.levels[level])
		lit_rooms += part.lit
	var count := data.size()/STRIDE
	# In einem Rutsch übergeben: viel billiger als tausende Einzelaufrufe.
	data.resize(MAX_ROOMS*STRIDE)
	_rooms.multimesh.buffer = data
	_rooms.multimesh.visible_instance_count = count


## Fertige Quader eines Hauses: je Etage erst einer für alles (dunkel), darüber die einzelnen Zimmer. So bleibt
## in Fluren und Wänden nichts hell, und noch nicht berechnete Etagen sind einfach dunkel.
func _site_rooms(site: Node3D) -> Dictionary:
	var stamp: String = light._floor_key(site,0)
	var known: Dictionary = _sites.get(site,{})
	if known.get("stamp","")==stamp and known.complete:
		return known
	if _sites.size()>500:
		_sites.clear()
	var half: Vector2 = site.footprint*0.5
	var bounds := Rect2(-half,half*2.0)
	var levels := []
	var lit := 0
	var complete := true
	for level in site.storeys+1:
		var data := PackedFloat32Array()
		var span := _floor_span(site,level)
		_append(data,site,bounds,span.x,span.y,false)
		if light.floor_known(site,level) or _fresh>0:
			if not light.floor_known(site,level):
				_fresh -= 1
			for room: Dictionary in light._floor_rooms(site,level):
				var rect: Rect2 = room.rect.intersection(bounds)
				if room.lit and rect.size.x>0.2 and rect.size.y>0.2:
					lit += 1
					_append(data,site,rect,span.x,span.y,true)
		else:
			complete = false
			_unfinished = true
		levels.append(data)
	var result := {"stamp":stamp,"complete":complete,"levels":levels,"lit":lit}
	_sites[site] = result
	return result


static func _append(data: PackedFloat32Array, site: Node3D, rect: Rect2, bottom: float, top: float, lit: bool) -> void:
	var middle := rect.get_center()
	var pose := site.global_transform*Transform3D(Basis.from_scale(Vector3(rect.size.x,top-bottom,rect.size.y)),Vector3(middle.x,(top+bottom)*0.5,middle.y))
	var b := pose.basis
	data.append_array([b.x.x,b.y.x,b.z.x,pose.origin.x,b.x.y,b.y.y,b.z.y,pose.origin.y,b.x.z,b.y.z,b.z.z,pose.origin.z,float(lit),0.0,0.0,0.0])
