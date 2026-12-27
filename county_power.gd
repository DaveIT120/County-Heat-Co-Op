extends Node3D
## Strom in den Häusern: In jedem Zimmer hängt eine Lampe, an der Wand sitzt ein Schalter. Lampen kann man
## ausschalten oder herunterschießen, dann ist das Zimmer dunkel. Draußen am Haus hängt der Sicherungskasten: Wer ihn
## knackt, legt das ganze Haus lahm. Ein Bewohner probiert den Schalter und ruft den Elektriker; der kommt mit dem
## weißen Van und repariert. Kommt er nicht wieder, sieht jemand nach und holt die Polizei.
## Ob ein Zimmer hell ist, fragt county_lighting.gd hier ab. Der Host entscheidet, alle bekommen `rooms` und `out`.

const Props := preload("res://prop_mesh.gd")
const Bindings := preload("res://keybindings.gd")
const Sounds := preload("res://field_audio.gd")
const Merchants := preload("res://merchants.gd")
const FuseBox := preload("res://fuse_game.gd")
const ON := 1
const BROKEN := 2
const REPAIR := 14.0
const CALL_AFTER := 26.0
const CHECK_AFTER := 60.0
const REPLACEMENT := 120.0
const LONGEST := 420.0
const SEARCH := 70.0

var world: Node3D
## Zimmer mit abweichendem Zustand: Schlüssel -> ON | BROKEN
var rooms := {}
## Häuser ohne Strom: Name -> seit wann
var out := {}
var _revision := {}
var _jobs := {}
var _lamps: Array[MultiMeshInstance3D] = []
var _plates: MultiMeshInstance3D
var _boxes: MultiMeshInstance3D
var _switches: Array[Dictionary] = []
var _box_at := {}
var _shown := ""
var _look := 0.0
var _box_look := 0.0
var _aim := {}
var _aim_wait := 0.0
var _game: Control
var _layer: CanvasLayer
var _notice: Label
var _controls_before := true


func setup(owner: Node3D) -> void:
	world = owner
	name = "Power"
	for kind in 3:
		_lamps.append(_batch(_lamp_mesh(kind),40))
	_plates = _batch(_switch_mesh(),40)
	_boxes = _batch(_box_mesh(),12)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_notice = Label.new()
	_notice.add_theme_font_size_override("font_size",17)
	_notice.add_theme_color_override("font_color",Color("#8fb8ff"))
	_notice.add_theme_color_override("font_outline_color",Color("#0a1020"))
	_notice.add_theme_constant_override("outline_size",7)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = 128
	_notice.hide()


func reset_session() -> void:
	rooms.clear()
	out.clear()
	_jobs.clear()
	_revision.clear()
	_box_at.clear()
	_shown = ""
	_close_game()
	_notice.hide()


func sync_peer(peer: int) -> void:
	_receive_all.rpc_id(peer,rooms,out)


@rpc("authority","call_remote","reliable")
func _receive_all(states: Dictionary, dark: Dictionary) -> void:
	rooms = states
	out = dark
	for site in dark:
		_touch(site)


# ---------------------------------------------------------------- Auskunft für die Beleuchtung

func revision(site: Node3D) -> String:
	return "%s/%d" % [_state_of(site),int(site.get("plan_revision")) if site.get("plan_revision")!=null else 0]


func _state_of(site: Node3D) -> String:
	var label := String(site.name)
	var owner: Dictionary = world.property_owners.get(label,{})
	return "%d.%d" % [int(_revision.get(label,0)),owner.get("furniture",[]).size()] if _revision.has(label) or not owner.is_empty() else ""


func _touch(label: String) -> void:
	_revision[label] = int(_revision.get(label,0))+1
	_shown = ""


## usual: was ohne Eingriff brennen würde.
func lit(site: Node3D, level: int, room: Dictionary, usual: bool) -> bool:
	var label := String(site.name)
	if out.has(label):
		return false
	var state: int = rooms.get(room.stable,ON if usual else 0)
	return state&ON and not state&BROKEN or _own_lamps(site,level,room.rect)


## Selbst aufgestellte Lampen brennen nur mit einem eigenen Lichtschalter im selben Zimmer.
func _own_lamps(site: Node3D, level: int, rect: Rect2) -> bool:
	var owner: Dictionary = world.property_owners.get(String(site.name),{})
	var lamp := false
	var wired := false
	for entry: Dictionary in owner.get("furniture",[]):
		if entry.item not in ["floor_lamp","ceiling_lamp","light_switch"] or entry.get("raw",false):
			continue
		var local: Vector3 = site.to_local(entry.at)
		if not rect.grow(0.12).has_point(Vector2(local.x,local.z)) or site.floor_for(entry.at)!=level:
			continue
		if entry.item=="light_switch":
			wired = wired or int(rooms.get("own/%d" % int(entry.id),ON))&ON
		elif not int(rooms.get("own/%d" % int(entry.id),ON))&BROKEN:
			lamp = true
	return lamp and wired


## Hinweis nach dem Aufhängen einer Lampe (county_furniture.gd).
func missing_switch(site: Node3D, at: Vector3) -> bool:
	var room: Dictionary = world.lighting.room_at(site,at)
	if room.is_empty():
		return false
	var level: int = site.floor_for(at)
	for entry: Dictionary in world.property_owners.get(String(site.name),{}).get("furniture",[]):
		var local: Vector3 = site.to_local(entry.at)
		if entry.item=="light_switch" and site.floor_for(entry.at)==level and room.rect.grow(0.12).has_point(Vector2(local.x,local.z)):
			return false
	return true


# ---------------------------------------------------------------- Bild: Lampen, Schalter, Kästen

func _batch(mesh: Mesh, limit: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = limit
	node.multimesh.visible_instance_count = 0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2200,-100,-2200),Vector3(4400,700,4400))
	node.visibility_range_end = 9000.0
	add_child(node)
	return node


static func _colored(parts: Array, glow: Variant = null) -> ArrayMesh:
	var plain := SurfaceTool.new()
	plain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bright := SurfaceTool.new()
	bright.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_glow := false
	for part: Array in parts:
		var tool := bright if part.size()>3 else plain
		has_glow = has_glow or part.size()>3
		var data: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var pose: Transform3D = part[1]
		for index: int in data[Mesh.ARRAY_INDEX]:
			tool.set_color(part[2])
			tool.set_normal((pose.basis*(data[Mesh.ARRAY_NORMAL][index] as Vector3)).normalized())
			tool.add_vertex(pose*(data[Mesh.ARRAY_VERTEX][index] as Vector3))
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.6
	plain.set_material(skin)
	var mesh := plain.commit()
	if has_glow:
		var light := StandardMaterial3D.new()
		light.albedo_color = glow
		light.emission_enabled = true
		light.emission = glow
		light.emission_energy_multiplier = 2.2
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bright.set_material(light)
		bright.commit(mesh)
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


static func _tube(top: float, bottom: float, height: float, sides := 10) -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = sides
	tube.rings = 0
	return tube


## 0 = an, 1 = aus, 2 = heruntergeschossen. Aufhängung oben bei y = 0,45.
static func _lamp_mesh(kind: int) -> ArrayMesh:
	var brass := Color("#8a6c3a")
	var shade := Color("#e9dfc6") if kind!=2 else Color("#5a5650")
	var at := func(y: float, x := 0.0): return Transform3D(Basis.IDENTITY,Vector3(x,y,0))
	var parts := [[_tube(0.07,0.07,0.03),at.call(0.43),brass],[_tube(0.008,0.008,0.24,5),at.call(0.30),Color("#1d1d1f")]]
	if kind==2:
		parts.append([_tube(0.05,0.13,0.10),Transform3D(Basis(Vector3.BACK,0.5),Vector3(0.03,0.13,0)),shade])
		parts.append([_box(Vector3(0.05,0.05,0.03)),Transform3D(Basis(Vector3.RIGHT,0.7),Vector3(-0.02,0.05,0.02)),Color("#2b2a28")])
	else:
		parts.append([_tube(0.075,0.21,0.17,12),at.call(0.10),shade])
		parts.append([_tube(0.16,0.16,0.02,12),at.call(0.012),Color("#fff0c4") if kind==0 else Color("#8f8b80"),true] if kind==0 else [_tube(0.16,0.16,0.02,12),at.call(0.012),Color("#8f8b80")])
	return _colored(parts,Color("#ffeec0"))


## Vorderseite zeigt nach -Z.
static func _switch_mesh() -> ArrayMesh:
	return _colored([[_box(Vector3(0.10,0.14,0.018)),Transform3D(Basis.IDENTITY,Vector3(0,0,-0.009)),Color("#f1ede2")],
		[_box(Vector3(0.05,0.075,0.016)),Transform3D(Basis(Vector3.RIGHT,0.16),Vector3(0,0,-0.024)),Color("#d6d1c4")],
		[_box(Vector3(0.008,0.008,0.004)),Transform3D(Basis.IDENTITY,Vector3(0,-0.055,-0.020)),Color("#ff8a3c")]])


static func _box_mesh() -> ArrayMesh:
	var grey := Color("#8b9498")
	return _colored([[_box(Vector3(0.56,0.76,0.17)),Transform3D(Basis.IDENTITY,Vector3(0,0,-0.085)),grey],
		[_box(Vector3(0.50,0.70,0.02)),Transform3D(Basis.IDENTITY,Vector3(0,0,-0.178)),Color("#a4adb0")],
		[_box(Vector3(0.05,0.12,0.03)),Transform3D(Basis.IDENTITY,Vector3(0.19,0,-0.195)),Color("#3a3f42")],
		[_box(Vector3(0.22,0.19,0.006)),Transform3D(Basis.IDENTITY,Vector3(-0.08,0.14,-0.190)),Color("#f2c21c")],
		[_box(Vector3(0.035,0.09,0.008)),Transform3D(Basis(Vector3.BACK,0.45),Vector3(-0.07,0.165,-0.194)),Color("#17181a")],
		[_box(Vector3(0.035,0.09,0.008)),Transform3D(Basis(Vector3.BACK,0.45),Vector3(-0.09,0.115,-0.194)),Color("#17181a")],
		[_tube(0.03,0.03,1.0,8),Transform3D(Basis.IDENTITY,Vector3(0.16,0.86,-0.06)),Color("#5b6367")],
		[_tube(0.03,0.03,1.0,8),Transform3D(Basis.IDENTITY,Vector3(-0.10,-0.86,-0.06)),Color("#5b6367")]])


func _process(delta: float) -> void:
	if not world or not world.in_game:
		return
	if is_instance_valid(_game):
		var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
		if not player or player.health<=0 or player.global_position.distance_to(_game.get_meta("at"))>4.0:
			_close_game()
	_look -= delta
	if _look<=0.0:
		_look = 0.3
		_show_house()
		_show_notice()
	_box_look -= delta
	if _box_look<=0.0:
		_box_look = 1.1
		_show_boxes()
	if multiplayer.is_server():
		for label in _jobs.keys():
			_tick_job(label,_jobs[label])


func _show_house() -> void:
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	var at := view.global_position
	var site: Node3D = world.lighting.house_at(at)
	if not site:
		site = world.city.nearest_building(at,11.0)
		if site and not world.lighting.has_rooms(site):
			site = null
	var stamp := ""
	var level := 0
	if site:
		level = site.floor_for(at)
		stamp = "%s|%d|%d" % [world.lighting._floor_key(site,level),site.loaded_rooms.size(),int(is_instance_valid(site.ground_room))]
	if stamp==_shown:
		return
	_shown = stamp
	_switches.clear()
	var counts := [0,0,0]
	if site:
		for room: Dictionary in world.lighting._floor_rooms(site,level):
			var state: int = rooms.get(room.stable,ON if room.usual else 0)
			var kind := 2 if state&BROKEN else 0 if room.lit and state&ON else 1
			if counts[kind]<40:
				_lamps[kind].multimesh.set_instance_transform(counts[kind],Transform3D(Basis.IDENTITY,site.to_global(lamp_at(site,level,room))))
				counts[kind] += 1
			var pose := _switch_pose(site,level,room.rect)
			if pose.origin.is_finite() and _switches.size()<40:
				_plates.multimesh.set_instance_transform(_switches.size(),pose)
				_switches.append({"at":pose.origin,"key":room.stable,"site":String(site.name),"on":bool(state&ON)})
	for kind in 3:
		_lamps[kind].multimesh.visible_instance_count = counts[kind]
	_plates.multimesh.visible_instance_count = _switches.size()
	for bulb: Node3D in get_tree().get_nodes_in_group("own_lamp"):
		var home: Node3D = world.lighting.house_at(bulb.global_position)
		if home==site and site:
			var level_of: int = site.floor_for(bulb.global_position)
			var room: Dictionary = world.lighting.room_at(site,bulb.global_position)
			bulb.visible = not out.has(String(site.name)) and not room.is_empty() and _own_lamps(site,level_of,room.rect)
	# Selbst angebrachte Schalter bringen ihr eigenes Modell mit (county_furniture.gd).
	if site:
		for entry: Dictionary in world.property_owners.get(String(site.name),{}).get("furniture",[]):
			if entry.item=="light_switch":
				_switches.append({"at":entry.at+Vector3.UP*0.07,"key":"own/%d" % int(entry.id),"site":String(site.name),"on":bool(int(rooms.get("own/%d" % int(entry.id),ON))&ON)})


## Lampe im Haus: Mitte des Zimmers unter der Decke.
static func lamp_at(site: Node3D, level: int, room: Dictionary) -> Vector3:
	var middle: Vector2 = room.rect.get_center()
	var top: float = site.ground_height-0.04 if site.storeys<=0 else site.floor_height(level+1)-0.125
	return Vector3(middle.x,top-0.55,middle.y)


## Neben einer Tür, sonst an der nächsten Wand. Ein paar Strahlen, einmal je Haus und Etage.
func _switch_pose(site: Node3D, level: int, rect: Rect2) -> Transform3D:
	var none := Transform3D(Basis.IDENTITY,Vector3.INF)
	var height: float = (0.07 if level==0 else site.floor_height(level))+1.18
	var space := get_world_3d().direct_space_state
	var probe := func(from: Vector2, way: Vector2, reach: float) -> Transform3D:
		var start: Vector3 = site.to_global(Vector3(from.x,height,from.y))
		var goal: Vector3 = site.to_global(Vector3(from.x+way.x*reach,height,from.y+way.y*reach))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,goal,1))
		if hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y)>0.2 or start.distance_to(hit.position)<0.12:
			return none
		return Transform3D(Basis.looking_at(hit.normal,Vector3.UP),hit.position+hit.normal*0.004)
	var doors: Array[Node] = []
	for source in [site,site.ground_room,site.get("_rear_shell")]+site.loaded_rooms.values():
		if is_instance_valid(source):
			for node in source.get_children():
				if str(node.get("kind"))=="door" and node.get("doorway_width"):
					doors.append(node)
	var inside := rect.grow(0.25)
	for door: Node3D in doors:
		var local: Vector3 = site.to_local(door.global_position)
		if absf(local.y-height+1.18)>1.0 or not inside.has_point(Vector2(local.x,local.z)):
			continue
		var through: Vector3 = (site.global_basis.inverse()*door.global_basis.z).normalized()
		var into := Vector2(through.x,through.z)
		if into.dot(rect.get_center()-Vector2(local.x,local.z))<0.0:
			into = -into
		var along := Vector2(-into.y,into.x)
		for side: float in [1.0,-1.0]:
			var from: Vector2 = Vector2(local.x,local.z)+along*side*(float(door.doorway_width)*0.5+0.28)+into*0.75
			if rect.grow(-0.1).has_point(from):
				var pose: Transform3D = probe.call(from,-into,1.1)
				if pose.origin.is_finite():
					return pose
	var middle := rect.get_center()
	for way: Vector2 in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
		for shift: float in [1.0,-1.0,0.0]:
			var from := middle+Vector2(-way.y,way.x)*shift*minf(1.2,minf(rect.size.x,rect.size.y)*0.3)
			var pose: Transform3D = probe.call(from,way,maxf(rect.size.x,rect.size.y)*0.5+0.4)
			if pose.origin.is_finite():
				return pose
	return none


## Sicherungskasten außen an der Seitenwand, nahe der Vorderseite.
func box_pose(site: Node3D) -> Transform3D:
	var label := String(site.name)
	if _box_at.has(label):
		return _box_at[label]
	var result := Transform3D(Basis.IDENTITY,Vector3.INF)
	var half: Vector2 = site.footprint*0.5
	var space := get_world_3d().direct_space_state
	var reached := false
	for z: float in [half.y-0.95,-half.y+0.95,half.y-1.6]:
		for side: float in [-1.0,1.0]:
			var from: Vector3 = site.to_global(Vector3(side*(half.x+1.3),1.42,z))
			var goal: Vector3 = site.to_global(Vector3(side*(half.x-0.4),1.42,z))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,goal,1))
			if hit.is_empty():
				continue
			reached = true
			if hit.collider is StaticBody3D and (hit.collider==site or site.is_ancestor_of(hit.collider)) and absf(hit.normal.y)<0.1 and from.distance_to(hit.position)>0.8:
				result = Transform3D(Basis.looking_at(hit.normal,Vector3.UP),hit.position)
				_box_at[label] = result
				return result
	if reached:
		_box_at[label] = result
	return result


func _show_boxes() -> void:
	var view := get_viewport().get_camera_3d()
	if not view:
		return
	var near := []
	for site: Node3D in world.city.get_children():
		if not site.get("footprint") is Vector2 or not world.lighting.has_rooms(site):
			continue
		var gap := site.global_position.distance_squared_to(view.global_position)
		if gap<62.0*62.0:
			near.append([gap,site])
	near.sort_custom(func(a,b): return a[0]<b[0])
	var count := 0
	for entry in near.slice(0,12):
		var pose := box_pose(entry[1])
		if pose.origin.is_finite():
			_boxes.multimesh.set_instance_transform(count,pose)
			count += 1
	_boxes.multimesh.visible_instance_count = count


# ---------------------------------------------------------------- Bedienen

func prompt(player: CharacterBody3D) -> String:
	_aim_wait -= get_physics_process_delta_time()
	if _aim_wait<=0.0:
		_aim_wait = 0.12
		_aim = _find(player)
	return str(_aim.get("text",""))


func _find(player: CharacterBody3D) -> Dictionary:
	if is_instance_valid(_game) or player.gear.busy() or player.gear._focus!=&"" or world.furniture.placing():
		return {}
	var eye: Vector3 = player.camera.global_position
	var way: Vector3 = -player.camera.global_basis.z
	for plate in _switches:
		var gap: float = eye.distance_to(plate.at)
		if gap<1.9 and way.dot(eye.direction_to(plate.at))>cos(minf(0.6,0.16/gap+0.10)):
			var result := plate.duplicate()
			result.kind = "switch"
			result.text = "Licht aus" if plate.on else "Licht an"
			return result
	var site: Node3D = world.city.nearest_building(eye,2.4)
	if site and world.lighting.has_rooms(site):
		var pose := box_pose(site)
		if pose.origin.is_finite() and eye.distance_to(pose.origin)<2.2 and way.dot(eye.direction_to(pose.origin))>0.85:
			return {"kind":"box","site":String(site.name),"at":pose.origin,"text":"Sicherungskasten: Strom ist schon weg" if out.has(String(site.name)) else "Sicherungskasten kurzschließen"}
	return {}


func use(player: CharacterBody3D) -> bool:
	if _aim.is_empty():
		return false
	if _aim.kind=="switch":
		if multiplayer.is_server():
			_toggle(multiplayer.get_unique_id(),_aim.site,_aim.key,not _aim.on)
		else:
			_request_toggle.rpc_id(1,_aim.site,_aim.key,not _aim.on)
		_aim = {}
		return true
	if out.has(_aim.site):
		return true
	_open_game(_aim.site,_aim.at)
	return true


@rpc("any_peer","call_remote","reliable")
func _request_toggle(label: String, key: String, on: bool) -> void:
	if multiplayer.is_server():
		_toggle(multiplayer.get_remote_sender_id(),label,key,on)


func _toggle(peer: int, label: String, key: String, on: bool) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var site: Node3D = world.city.get_node_or_null(NodePath(label))
	if not player or not site or not key.begins_with(label+"/") and not key.begins_with("own/") or not world.lighting.house_at(player.global_position) in [site,null]:
		return
	_set_room(label,key,(ON if on else 0)|(int(rooms.get(key,0))&BROKEN),player.global_position)


func _set_room(label: String, key: String, state: int, at: Vector3) -> void:
	_receive_room(label,key,state,at)
	if not multiplayer.get_peers().is_empty():
		_receive_room.rpc(label,key,state,at)


@rpc("authority","call_remote","reliable")
func _receive_room(label: String, key: String, state: int, at: Vector3) -> void:
	var broke: bool = state&BROKEN and not int(rooms.get(key,0))&BROKEN
	rooms[key] = state
	_touch(label)
	if broke:
		Sounds.play_at(self,&"glass",at,22.0,-4.0,1.25)
	else:
		Sounds.play_at(self,&"latch",at,9.0,-12.0,2.1)


## Schusslinie (Host): Trifft sie eine Lampe?
func shot(from: Vector3, to: Vector3) -> void:
	for bulb: Node3D in get_tree().get_nodes_in_group("own_lamp"):
		var at := bulb.global_position+Vector3.UP*0.08
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,from,to))<0.24:
			var prop: Node = bulb
			while prop and not prop.has_meta("furniture_id"):
				prop = prop.get_parent()
			var home: Node3D = world.lighting.house_at(at)
			if prop and home and not int(rooms.get("own/%d" % int(prop.get_meta("furniture_id")),ON))&BROKEN:
				_set_room(String(home.name),"own/%d" % int(prop.get_meta("furniture_id")),BROKEN,at)
	var done := {}
	for point: Vector3 in [to,from]:
		var site: Node3D = world.lighting.house_at(point)
		if not site:
			continue
		var level: int = site.floor_for(point)
		for room: Dictionary in world.lighting._floor_rooms(site,level):
			if done.has(room.stable):
				continue
			done[room.stable] = true
			var lamp: Vector3 = site.to_global(lamp_at(site,level,room)+Vector3.UP*0.10)
			if int(rooms.get(room.stable,0))&BROKEN or lamp.distance_to(Geometry3D.get_closest_point_to_segment(lamp,from,to))>0.24:
				continue
			_set_room(String(site.name),room.stable,(int(rooms.get(room.stable,ON))&ON)|BROKEN,lamp)


# ---------------------------------------------------------------- Sicherungskasten

func _open_game(label: String, at: Vector3) -> void:
	_close_game()
	_game = FuseBox.new()
	_game.set_meta("at",at)
	_layer.add_child(_game)
	_game.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	_game.position = (get_viewport().get_visible_rect().size-_game.custom_minimum_size)*0.5
	_game.finished.connect(func(success: bool):
		_close_game()
		if success:
			if multiplayer.is_server():
				_cut(multiplayer.get_unique_id(),label)
			else:
				_request_cut.rpc_id(1,label))
	_game.open(self)
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	_controls_before = player.input_enabled
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_game() -> void:
	if not is_instance_valid(_game):
		return
	_game.queue_free()
	_game = null
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		player.input_enabled = world._active_panel==null
	if world._active_panel==null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func handle(event: InputEvent) -> bool:
	if not is_instance_valid(_game):
		return false
	if event.is_action_pressed("pause_menu"):
		_close_game()
		return true
	_game.handle(event)
	return not event is InputEventMouseMotion


@rpc("any_peer","call_remote","reliable")
func _request_cut(label: String) -> void:
	if multiplayer.is_server():
		_cut(multiplayer.get_remote_sender_id(),label)


func _cut(peer: int, label: String) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var site: Node3D = world.city.get_node_or_null(NodePath(label))
	if not player or not site or out.has(label):
		return
	var pose := box_pose(site)
	if not pose.origin.is_finite() or player.global_position.distance_to(pose.origin)>4.5:
		return
	_power(label,false,pose.origin)
	_jobs[label] = {"phase":"dark","since":world.clock.seconds(),"start":world.clock.seconds(),"serial":0}


func _power(label: String, on: bool, at: Vector3) -> void:
	_receive_power(label,on,at)
	if not multiplayer.get_peers().is_empty():
		_receive_power.rpc(label,on,at)


@rpc("authority","call_remote","reliable")
func _receive_power(label: String, on: bool, at: Vector3) -> void:
	if on:
		out.erase(label)
	else:
		out[label] = world.clock.seconds()
	_touch(label)
	Sounds.play_at(self,&"heist_breaker",at,38.0,2.0,0.8 if on else 0.6)


# ---------------------------------------------------------------- Was danach passiert (Host)

func _people(site: Node3D) -> Array:
	var result := []
	for actor: Node3D in get_tree().get_nodes_in_group("county_actor"):
		if actor.get("health")!=null and actor.health>0 and actor.visible and not actor.uniform and actor.get("heard_until")!=null and not is_instance_valid(actor.seated_car) and world.lighting.house_at(actor.global_position+Vector3.UP)==site:
			result.append(actor)
	return result


func _tick_job(label: String, job: Dictionary) -> void:
	var now: float = world.clock.seconds()
	var site: Node3D = world.city.get_node_or_null(NodePath(label))
	if not site:
		_jobs.erase(label)
		return
	var spent: float = now-float(job.since)
	match job.phase:
		"dark":
			# Jemand im Haus geht zum Schalter und probiert ihn.
			if not job.has("tester"):
				if spent<4.0:
					return
				var people := _people(site)
				if people.is_empty():
					# Niemand da: Bei Läden meldet sich trotzdem jemand, sonst bleibt es dunkel.
					if spent>LONGEST*0.5:
						_restore(label,site)
					return
				var actor: Node3D = people[randi()%people.size()]
				job.tester = actor.get_instance_id()
				_send_to(actor,_floor_below(_switch_near(site,actor)),"Probiert den Lichtschalter")
			elif spent>CALL_AFTER:
				var actor := instance_from_id(int(job.tester)) as Node3D
				if not is_instance_valid(actor) or actor.health<=0:
					job.erase("tester")
					job.since = now-3.0
					return
				_say(actor,"Hallo? Hier ist der Strom weg. Schicken Sie jemanden!")
				_call_electrician(label,job)
		"coming":
			var unit := _unit(int(job.serial))
			if job.serial==0:
				var fresh: Array = world.population._dispatches.filter(func(data): return data.get("power_job","")==label)
				if not fresh.is_empty():
					job.serial = fresh.back().serial
				elif spent>50.0:
					_call_electrician(label,job)
			elif unit.is_empty() or not unit.crew.any(func(man): return is_instance_valid(man) and man.health>0):
				job.phase = "missing"
				job.since = now
				job.van = job.get("last",box_pose(site).origin)
			else:
				job.last = unit.car.global_position
				if spent>LONGEST:
					_restore(label,site)
		"missing":
			if spent>CHECK_AFTER and not job.has("checker"):
				var people := _people(site)
				if people.is_empty():
					if spent>REPLACEMENT:
						_restore(label,site)
					return
				var actor: Node3D = people[randi()%people.size()]
				job.checker = actor.get_instance_id()
				_send_to(actor,world.population._ground(Vector2(job.van.x,job.van.z)),"Sucht den Elektriker")
			elif job.has("checker") and spent>CHECK_AFTER+16.0:
				var actor := instance_from_id(int(job.checker)) as Node3D
				if not is_instance_valid(actor) or actor.health<=0:
					job.erase("checker")
					job.since = now-CHECK_AFTER+5.0
					return
				_say(actor,"Der Wagen steht da, aber kein Elektriker! Polizei!")
				for i in 2:
					world.population._pending_units.append({"station":null,"at":box_pose(site).origin,"departure":now+1.0+i*2.5,"role":"police","peer":0,"subject":NodePath(),"crew":2,"probe":label})
				job.phase = "police"
				job.since = now
				_announce(label,true)
		"police":
			if spent>SEARCH+25.0 and job.get("told",true):
				job.told = false
				_announce(label,false)
			if spent>REPLACEMENT:
				_call_electrician(label,job)


func _unit(serial: int) -> Dictionary:
	for unit in world.population._dispatches:
		if unit.serial==serial:
			return unit
	return {}


func _call_electrician(label: String, job: Dictionary) -> void:
	var site: Node3D = world.city.get_node(NodePath(label))
	job.phase = "coming"
	job.serial = 0
	job.erase("checker")
	job.since = world.clock.seconds()
	world.population._pending_units.append({"station":null,"at":box_pose(site).origin,"departure":world.clock.seconds()+4.0,"role":"electrician","peer":0,"subject":NodePath(),"crew":1,"power":label})


func _restore(label: String, site: Node3D) -> void:
	_jobs.erase(label)
	_announce(label,false)
	_power(label,true,box_pose(site).origin)


func _switch_near(site: Node3D, actor: Node3D) -> Vector3:
	var level: int = site.floor_for(actor.global_position)
	var room: Dictionary = world.lighting.room_at(site,actor.global_position)
	var pose := _switch_pose(site,level,room.rect) if not room.is_empty() else Transform3D(Basis.IDENTITY,Vector3.INF)
	return pose.origin-pose.basis.z*0.6 if pose.origin.is_finite() else actor.global_position


func _floor_below(at: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.DOWN*2.6,1))
	return hit.position if not hit.is_empty() else at-Vector3.UP*1.2


## Nutzt das vorhandene „Geräusch nachgehen“ der Bewohner (county_population.gd, investigate).
func _send_to(actor: Node3D, at: Vector3, why: String) -> void:
	actor.heard_at = at
	actor.heard_until = world.clock.seconds()+22.0
	actor.search_started = -1.0
	actor.search_origin = why


func _say(actor: Node3D, text: String) -> void:
	_bubble(actor.get_path(),text)
	if not multiplayer.get_peers().is_empty():
		_bubble.rpc(actor.get_path(),text)


@rpc("authority","call_remote","reliable")
func _bubble(path: NodePath, text: String) -> void:
	var actor := get_node_or_null(path) as Node3D
	if not actor:
		return
	var label := Label3D.new()
	label.text = "„%s“" % text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 30
	label.pixel_size = 0.0036
	label.outline_size = 9
	label.modulate = Color("#ffe9b8")
	label.outline_modulate = Color("#14110c")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = 520.0
	label.position = Vector3(0,2.25,0)
	label.visibility_range_end = 22.0
	actor.add_child(label)
	get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(label):
			label.queue_free())


var _investigating := {}

func _announce(label: String, active: bool) -> void:
	_receive_notice(label,active)
	if not multiplayer.get_peers().is_empty():
		_receive_notice.rpc(label,active)


@rpc("authority","call_remote","reliable")
func _receive_notice(label: String, active: bool) -> void:
	if active:
		_investigating[label] = true
	else:
		_investigating.erase(label)


func _show_notice() -> void:
	var view := get_viewport().get_camera_3d()
	_notice.hide()
	for label in _investigating:
		var site: Node3D = world.city.get_node_or_null(NodePath(label))
		if site and view and site.global_position.distance_to(view.global_position)<130.0 and world._active_panel==null:
			_notice.text = "Polizei ermittelt · sucht nach einem Einbrecher"
			_notice.show()


# ---------------------------------------------------------------- Einheiten: Elektriker und Suchtrupp

## true: Diese Einheit wird hier bewegt (county_population.gd).
func controls(unit: Dictionary, now: float, delta: float, pedestrians: PackedVector2Array) -> bool:
	if unit.role=="electrician":
		_drive_electrician(unit,now,delta,pedestrians)
		return true
	if unit.has("probe") and unit.arrival>=0.0 and world.crime.wanted(unit.peer)<=0:
		return _probe(unit,now,delta)
	return false


func _drive_electrician(unit: Dictionary, now: float, delta: float, pedestrians: PackedVector2Array) -> void:
	var population: Node3D = world.population
	var car: Node3D = unit.car
	var man: Node3D = unit.crew.front()
	var site: Node3D = world.city.get_node_or_null(NodePath(str(unit.get("power_job",""))))
	if unit.arrival<0.0:
		man.pose_driver(delta)
		var arrived: bool = population._drive(unit,delta,11.0 if not unit.get("leaving",false) else 9.5,pedestrians)
		if absf(car.speed)>0.5:
			unit.moving_at = now
		if unit.get("leaving",false):
			if multiplayer.is_server() and (now-float(unit.left_at)>14.0 and not population._anyone_within(car.global_position,85.0) or now-float(unit.left_at)>60.0):
				population._dismiss(unit)
			return
		var gap: float = car.global_position.distance_to(unit.approach)
		if site and (arrived or gap<17.0 or gap<60.0 and now-float(unit.get("moving_at",now))>7.0):
			population._disembark(unit)
		return
	if man.health<=0 or man.impact_left>0.0:
		man.pose(delta,Vector3.ZERO,"",false)
		return
	if world.security.pose_subdued(man,delta):
		return
	if float(man.panic_until)>now:
		man.pose(delta,population._follow_building_route(man,car.global_position+car.global_basis.x*2.0,4.6,delta,now),"Rennt um sein Leben",false)
		return
	if not site or unit.get("leaving",false):
		var door: Vector3 = population._response_door(car,0)
		if man.global_position.distance_to(door)<1.5:
			man.occupy_vehicle(true,car,0)
			car.traffic_driver = man
			unit.arrival = -1.0
			unit.left_at = now
			unit.leaving = true
			population._route_patrol(unit,int(unit.serial)*31+7,now)
		else:
			man.pose(delta,population._follow_building_route(man,door,2.6,delta,now),"Fertig für heute",false)
		return
	var pose := box_pose(site)
	var spot: Vector3 = population._ground(Vector2(pose.origin.x-pose.basis.z.x*0.75,pose.origin.z-pose.basis.z.z*0.75))
	if man.global_position.distance_to(spot)>0.95 and not unit.has("work"):
		man.pose(delta,population._follow_building_route(man,spot,2.3,delta,now),"Sucht den Sicherungskasten",false)
		return
	if not unit.has("work"):
		unit.work = now
		Sounds.play_at(self,&"repair",pose.origin,20.0,-6.0)
	var into := pose.origin-man.global_position
	man.rotation.y = lerp_angle(man.rotation.y,atan2(-into.x,-into.z),1.0-exp(-6.0*delta))
	man.pose(delta,Vector3.ZERO,"Repariert den Strom",false)
	if is_instance_valid(man.body):
		for i in 2:
			man.body._reach_hand(i,Vector3(-0.12 if i==0 else 0.12,0.30+sin(now*7.0+i*2.0)*0.05,-0.42),1.0)
	if now-float(unit.work)>float(unit.get("beat",4.0)):
		unit.beat = float(unit.get("beat",4.0))+4.0
		Sounds.play_at(self,&"repair",pose.origin,20.0,-7.0,1.1)
	# Gut zwei Minuten nach dem Ausfall brennt wieder Licht.
	if now-float(unit.work)>REPAIR and now-float(out.get(String(site.name),0.0))>118.0:
		unit.leaving = true
		if multiplayer.is_server():
			_restore(String(site.name),site)
			_say(man,Merchants.PEOPLE[&"egon"].sale[0])


## Zwei Streifen gehen Zimmer für Zimmer durch. Wen sie drinnen antreffen, der hat ein Problem.
func _probe(unit: Dictionary, now: float, delta: float) -> bool:
	var site: Node3D = world.city.get_node_or_null(NodePath(str(unit.probe)))
	if not site or now-float(unit.arrival)>SEARCH:
		unit.erase("probe")
		return false
	var population: Node3D = world.population
	unit.car.siren_on = false
	for index in unit.crew.size():
		var officer: Node3D = unit.crew[index]
		if not is_instance_valid(officer):
			continue
		if officer.health<=0 or officer.impact_left>0.0:
			officer.pose(delta,Vector3.ZERO,"",false)
			continue
		if world.security.pose_subdued(officer,delta):
			continue
		var goal: Vector3 = population._officer_sweep(officer,site.global_position+Vector3.UP,int(unit.serial),index,now)
		officer.armed = false
		officer.response_look = Vector3.INF
		var motion := Vector3.ZERO
		if goal.is_finite() and officer.global_position.distance_to(goal)>0.9:
			motion = population._follow_building_route(officer,goal,3.0,delta,now)
		else:
			officer.rotation.y += sin(now*0.8+index*1.7)*1.5*delta
		officer.pose(delta,motion,"Sucht einen Einbrecher",false)
		if not multiplayer.is_server():
			continue
		for player in world.players.get_children():
			var peer: int = player.get_multiplayer_authority()
			if player.health<=0 or world.crime.wanted(peer)>0 or world.lighting.house_at(player.global_position)!=site or world.furniture.home_for(peer)==String(site.name):
				continue
			if player.global_position.distance_to(officer.global_position)<18.0 and population._suspect_sight(officer,player).is_finite():
				world.traffic_stops._tell(peer,"„Da ist er! Hände hoch!“")
				if world.crime.masked(peer):
					world.crime.alarm(peer,player.global_position)
				else:
					world.crime.vehicle_alarm(peer,player.global_position)
	return true
