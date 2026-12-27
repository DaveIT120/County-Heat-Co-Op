extends Node3D
## Setzt Anbauteile (car_mods.gd) an ein Auto. Die Stellen werden je Karosserieform einmal an der Oberfläche
## abgetastet, deshalb passt jedes Teil an jeden Wagen. Pro Teil höchstens zwei Knoten.

const Mods := preload("res://car_mods.gd")
const Body := preload("res://civilian_car_body.gd")
const Kit := preload("res://paint_kit.gd")
const FILE := "res://models/car_mods.glb"
const HALF := 0.88
const REACH := 39.0

static var _parts := {}
static var _loaded := false
static var _fits := {}
static var _halo: GradientTexture2D

var car: Node3D
var shown := {}
var _skin: StandardMaterial3D
var _roots: Array[Node3D] = []
var _flame: MeshInstance3D
var _duck: Node3D
var _wobble := Vector2.ZERO
var _push := Vector2.ZERO
var _last := Vector3.ZERO
var _time := 0.0


static func parts(id: StringName) -> Dictionary:
	if not _loaded:
		_loaded = true
		var packed := load(FILE) as PackedScene if ResourceLoader.exists(FILE) else null
		if packed:
			var root := packed.instantiate()
			for node: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
				var key := StringName(str(node.name).trim_suffix("_Mesh"))
				if node.get_parent()!=root:
					key = StringName(str(node.get_parent().name))
				_parts[key] = _bake(node)
			root.free()
	return _parts.get(id,{})


## {paint: Mesh, rest: Mesh}: lackierbare Flächen getrennt, der Rest nach Material zusammengefasst.
static func _bake(node: MeshInstance3D) -> Dictionary:
	var groups := {}
	for surface in node.mesh.get_surface_count():
		var data := node.mesh.surface_get_arrays(surface)
		var label := node.mesh.surface_get_material(surface).resource_name.get_slice(".",0)
		var kind := label.get_slice("#",0)
		if not groups.has(kind):
			groups[kind] = [PackedVector3Array(),PackedVector3Array(),PackedColorArray(),PackedInt32Array()]
		var group: Array = groups[kind]
		var first: int = group[0].size()
		group[0].append_array(node.transform*(data[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		group[1].append_array(data[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize((data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		tint.fill(Color("#"+label.get_slice("#",1)))
		group[2].append_array(tint)
		for index: int in data[Mesh.ARRAY_INDEX]:
			group[3].append(first+index)
	var result := {}
	for kind: String in groups:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = groups[kind][0]
		arrays[Mesh.ARRAY_NORMAL] = groups[kind][1]
		arrays[Mesh.ARRAY_COLOR] = groups[kind][2]
		arrays[Mesh.ARRAY_INDEX] = groups[kind][3]
		var part := "paint" if kind=="paint" else "rest"
		if not result.has(part):
			result[part] = ArrayMesh.new()
		var mesh: ArrayMesh = result[part]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,_look(kind))
	return result


static var _looks := {}
static func _look(kind: String) -> StandardMaterial3D:
	if not _looks.has(kind):
		var skin := StandardMaterial3D.new()
		skin.vertex_color_use_as_albedo = true
		skin.vertex_color_is_srgb = true
		match kind:
			"metal":
				skin.metallic = 0.75
				skin.roughness = 0.28
			"gloss":
				skin.metallic = 0.10
				skin.roughness = 0.24
			"glow":
				skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_:
				skin.roughness = 0.82
		_looks[kind] = skin
	return _looks[kind]


## Wo die Teile an dieser Karosserie sitzen: Punkt je Platz und halbe Breite.
static func fit(style: String) -> Dictionary:
	if _fits.has(style):
		return _fits[style]
	var shell := Body.mesh_for(style,Color.WHITE)
	var box := shell.get_aabb()
	var solid := shell.generate_triangle_mesh()
	var glass: TriangleMesh = null if style.is_empty() else Body.glass_mesh_for(style).generate_triangle_mesh()
	var top := func(x: float, z: float) -> float:
		var best := -1.0
		for mesh: TriangleMesh in [solid,glass]:
			if mesh:
				var hit := mesh.intersect_ray(Vector3(x,4.0,z),Vector3.DOWN)
				if not hit.is_empty():
					best = maxf(best,hit.position.y)
		return best
	var roof := -1.0
	for step in 9:
		roof = maxf(roof,top.call(0.25,-0.30+step*0.12))
	# Das Heck: höchster Punkt auf den letzten 30 Zentimetern.
	var tail := box.end.z-0.20
	var deck := -1.0
	for step in 16:
		deck = maxf(deck,top.call(0.42,box.end.z-0.06-step*0.05))
		if step>=5 and deck>0.0:
			tail = minf(tail,box.end.z-0.02-step*0.03)
			break
	# Unterkante vorne und hinten.
	var under := func(z: float) -> float:
		var hit := solid.intersect_ray(Vector3(0.30,-2.0,z),Vector3.UP)
		return 0.30 if hit.is_empty() else clampf(hit.position.y,0.20,0.62)
	var bonnet: float = top.call(0.10,-1.35)
	if Body.NOSES.has(style):
		var hood := Body.hood_mesh(style).generate_triangle_mesh()
		var hinge := Body.hood_hinge(style)
		var hit := hood.intersect_ray(Vector3(0.10,4.0,-1.35)-hinge,Vector3.DOWN)
		if not hit.is_empty():
			bonnet = maxf(bonnet,hit.position.y+hinge.y)
	else:
		bonnet = maxf(bonnet,0.89 if style.is_empty() else 0.95)
	var half := box.size.x*0.5
	var result := {"half":half,
		&"spoiler":Vector3(0,deck,tail),&"hood":Vector3(0,bonnet,-1.30),"chin":under.call(box.position.z+0.10),"skirt":under.call(box.end.z-0.10),&"front":Vector3(0,0,minf(box.position.z,-1.99 if style.is_empty() else INF)),
		&"roof":Vector3(0,roof,0.32),&"sides":Vector3.ZERO,&"exhaust":Vector3(0,0,box.end.z),&"glow":Vector3.ZERO,
		"length":box.size.z,"middle":box.get_center().z}
	_fits[style] = result
	return result


## Modell für Inventar, Hand und Boden, mittig und handlich.
static func build_item(root: Node3D, id: StringName) -> void:
	var data := parts(id)
	if data.is_empty():
		return
	var box := AABB()
	for key: String in data:
		box = data[key].get_aabb() if box.size==Vector3.ZERO else box.merge(data[key].get_aabb())
	var size := 0.46/maxf(box.size.x,maxf(box.size.y,box.size.z))
	for key: String in data:
		var part := MeshInstance3D.new()
		part.mesh = data[key]
		if key=="paint":
			part.material_override = preload("res://prop_mesh.gd").material("#b8322a",0.35,0.3)
		part.scale = Vector3.ONE*size
		part.position = -box.get_center()*size
		root.add_child(part)


func refresh(owner_car: Node3D, mods: Dictionary) -> void:
	car = owner_car
	if mods==shown and not _roots.is_empty() or mods.is_empty() and shown.is_empty():
		return
	for root in _roots:
		if is_instance_valid(root):
			root.get_parent().remove_child(root)
			root.queue_free()
	_roots.clear()
	_flame = null
	_duck = null
	shown = mods.duplicate()
	set_process(false)
	if not _skin:
		_skin = preload("res://prop_mesh.gd").material(car.body_color.to_html(),0.40,0.29)
		_skin.set_meta("body",0.0)
		car._zone_material(Kit.Zone.MODS,_skin)
	var place := fit(car.civilian_style)
	for slot: StringName in mods:
		_mount(slot,mods[slot],place)
	set_process(is_instance_valid(_flame) or is_instance_valid(_duck))


func _mount(slot: StringName, id: StringName, place: Dictionary) -> void:
	var data := parts(id)
	if data.is_empty():
		return
	var at: Vector3 = place[slot]
	var wide: float = place.half/HALF
	var root := Node3D.new()
	root.name = String(id)
	var parent: Node3D = self
	# Auf der Haube geht das Teil beim Öffnen mit hoch.
	if slot==&"hood" and is_instance_valid(car._hood):
		parent = car._hood
	parent.add_child(root)
	_roots.append(root)
	if id==&"mod_splitter":
		at.y = place.chin-0.215
	elif id==&"mod_twin":
		at.y = place.skirt-0.30
	match slot:
		&"hood": root.position = at-(car._hood.position if parent==car._hood else Vector3.ZERO)
		&"exhaust":
			root.position = at
			if id==&"mod_stacks":
				# Hinter der Kabine, so hoch wie das Dach.
				root.position = Vector3(0,0,1.02)
				root.scale = Vector3(wide,maxf(0.94,(place[&"roof"].y+0.28)/1.74),1)
			elif id==&"mod_jet":
				# Auf dem Heckdeckel statt darunter, wenn dort Platz ist.
				var deck: float = place[&"spoiler"].y
				root.position = Vector3(0,deck-0.29,at.z-0.14) if deck<1.25 else Vector3(0,0.05,at.z+0.34)
		&"glow","glow":
			root.position = Vector3(0,0,place.middle)
			root.scale = Vector3(wide,1,(place.length-0.95)/3.46)
		&"sides":
			root.scale.x = wide
		_:
			root.position = at
			if slot in [&"front",&"spoiler"]:
				root.scale.x = wide
	for key: String in data:
		var part := MeshInstance3D.new()
		part.name = key
		part.mesh = data[key]
		if key=="paint":
			part.material_override = _skin
		part.visibility_range_end = REACH if car.traffic_mode else 90.0
		if slot==&"glow":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	if slot==&"glow":
		_add_halo(root,Mods.GLOWS[id],place)
	elif id==&"mod_jet":
		_flame = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.095
		cone.height = 0.8
		cone.radial_segments = 14
		cone.rings = 1
		_flame.mesh = cone
		var fire := StandardMaterial3D.new()
		fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fire.albedo_color = Color("#ff8a2ab0")
		_flame.material_override = fire
		_flame.rotation.x = PI*0.5
		_flame.position = Vector3(0,0.60,0.62)
		_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame.visibility_range_end = 90.0
		_flame.hide()
		root.add_child(_flame)
	elif id==&"mod_duck":
		_duck = root


## Lichtschein auf der Straße: eine Fläche mit Verlauf, keine echte Lampe.
func _add_halo(root: Node3D, tint: Color, place: Dictionary) -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 64
		_halo.height = 64
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5,0.5)
		_halo.fill_to = Vector2(1.0,0.5)
		var blend := Gradient.new()
		blend.set_color(0,Color(1,1,1,0.95))
		blend.set_color(1,Color(0,0,0,0))
		blend.add_point(0.55,Color(1,1,1,0.55))
		_halo.gradient = blend
	var sheet := MeshInstance3D.new()
	sheet.name = "Schein"
	var plane := PlaneMesh.new()
	plane.size = Vector2(place.half*3.3,4.9)
	sheet.mesh = plane
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.albedo_color = Color(tint,0.62)
	skin.albedo_texture = _halo
	sheet.material_override = skin
	sheet.position.y = 0.045
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.visibility_range_end = 90.0
	root.add_child(sheet)


func _process(delta: float) -> void:
	if not is_instance_valid(car):
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(global_position)>8100.0:
		return
	_time += delta
	if is_instance_valid(_flame):
		var thrust: float = clampf(absf(car.speed)/16.0,0.0,1.0) if car.engine_on else 0.0
		_flame.visible = car.engine_on
		var flicker := 0.85+0.15*sin(_time*43.0)+0.08*sin(_time*71.0)
		var length := (0.16+thrust*1.25)*flicker
		_flame.scale = Vector3(0.75+0.25*flicker,length,0.75+0.25*flicker)
		_flame.position.z = 0.22+0.4*length
	if is_instance_valid(_duck):
		# Gummifeder: neigt sich gegen Beschleunigung und Kurven.
		var motion: Vector3 = car.global_basis.inverse()*car.velocity
		var pull := (motion-_last)/maxf(delta,0.004)
		_last = motion
		var goal := Vector2(clampf(pull.z*0.018,-0.35,0.35),clampf(-pull.x*0.018,-0.35,0.35))
		_push += ((goal-_wobble)*70.0-_push*5.0)*minf(delta,0.05)
		_wobble += _push*minf(delta,0.05)
		_duck.rotation = Vector3(_wobble.x,0,_wobble.y)
