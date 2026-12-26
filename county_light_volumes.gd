extends Node3D
## Zwei Sammelbilder für die Nacht: Räume (von außen dunkel oder erleuchtet) und Lichtkegel im Freien.
## Je ein Draw Call. Tagsüber versteckt, dann liest auch niemand Tiefen- und Bildpuffer.

const ROOM_REACH := 150.0
const MAX_ROOMS := 640
const MAX_CONES := 24
## Neue Etagen je Durchgang: Grundrisse zu berechnen kostet beim ersten Mal etwas.
const NEW_FLOORS := 8

var light: Node3D
var _rooms: MultiMeshInstance3D
var _cones: MultiMeshInstance3D
var _paint: ShaderMaterial
var _glare: ShaderMaterial
var _houses := []
var _slots := {}
var _levels := {}
var _built_at := Vector3.INF
var _wait := 0.0
var _unfinished := false
var _camera_home: Node3D


func setup(owner_light: Node3D) -> void:
	light = owner_light
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://night_rooms.gdshader")
	_paint.render_priority = -6
	_glare = ShaderMaterial.new()
	_glare.shader = preload("res://light_cone.gdshader")
	_glare.render_priority = -5
	_rooms = _batch(BoxMesh.new(),MAX_ROOMS,_paint)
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


## Taschenlampen, die ins Dunkel leuchten (höchstens fünf).
func set_torches(at: Array[Vector4], aim: Array[Vector4]) -> void:
	while at.size()<5:
		at.append(Vector4(0,-9999,0,0.01))
		aim.append(Vector4(0,-1,0,0.99))
	_paint.set_shader_parameter("torch_at",at)
	_paint.set_shader_parameter("torch_aim",aim)


func tick(view: Camera3D, night: float, home: Node3D, delta: float) -> void:
	_rooms.visible = night>0.02 and _rooms.multimesh.visible_instance_count>0
	if night<=0.02:
		_built_at = Vector3.INF
		return
	_paint.set_shader_parameter("strength",night)
	_wait -= delta
	if _wait<=0.0 and (_unfinished or _wait< -4.0 or home!=_camera_home or _built_at.distance_to(view.global_position)>7.0):
		_wait = 0.25
		_camera_home = home
		_rebuild(view.global_position,home)
	for lamp in light._lamps:
		if _slots.has(lamp.key) and not is_equal_approx(_levels.get(lamp.key,-1.0),lamp.level):
			_levels[lamp.key] = lamp.level
			_rooms.multimesh.set_instance_custom_data(_slots[lamp.key],Color(1.0,lamp.level,0,0))


func _rebuild(at: Vector3, home: Node3D) -> void:
	_built_at = at
	if _houses.is_empty():
		for site in light.world.city.get_children():
			if light.has_rooms(site):
				_houses.append(site)
	_houses = _houses.filter(func(site): return is_instance_valid(site))
	var near := []
	for site: Node3D in _houses:
		var gap := at.distance_squared_to(site.global_position)
		if site!=home and gap<ROOM_REACH*ROOM_REACH and light.has_rooms(site):
			near.append([gap,site])
	near.sort_custom(func(a,b): return a[0]<b[0])
	_slots.clear()
	_levels.clear()
	_unfinished = false
	var fresh := NEW_FLOORS
	var count := 0
	var batch := _rooms.multimesh
	for entry in near:
		var site: Node3D = entry[1]
		var half: Vector2 = site.footprint*0.5-Vector2.ONE*0.10
		var bounds := Rect2(-half,half*2.0)
		for level in site.storeys+1:
			if not light.floor_known(site,level):
				if fresh<=0:
					_unfinished = true
					continue
				fresh -= 1
			var bottom: float = site.floor_height(level)-0.06
			var top: float = site.ground_height-0.05 if site.storeys<=0 else site.floor_height(level+1)-0.20
			for room: Dictionary in light._floor_rooms(site,level):
				var rect: Rect2 = room.rect.grow(0.07).intersection(bounds)
				if rect.size.x<0.2 or rect.size.y<0.2:
					continue
				if count>=MAX_ROOMS:
					batch.visible_instance_count = count
					return
				var middle := rect.get_center()
				batch.set_instance_transform(count,site.global_transform*Transform3D(Basis.from_scale(Vector3(rect.size.x,top-bottom,rect.size.y)),Vector3(middle.x,(top+bottom)*0.5,middle.y)))
				batch.set_instance_custom_data(count,Color(float(room.lit),0,0,0))
				if room.lit:
					_slots[room.key] = count
				count += 1
	batch.visible_instance_count = count
