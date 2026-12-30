extends Node3D
## Verstecke für Leichen, wie in Hitman: Truhen und Tonnen mit Deckel, Schränke und Spinde mit Tür, dazu
## Gullys, in denen beliebig viele verschwinden. Wer eine Leiche trägt und davorsteht, verstaut sie mit der
## Benutzen-Taste; der Behälter geht auf, sie liegt darin, er geht zu. Dort findet sie niemand mehr.
##
## Der Host entscheidet, wer wo hineinpasst (county_bodies.gd führt die Liste, "store" ist der Behälter).
## Behälter draußen stehen nur in der Nähe des eigenen Spielers in der Szene, ihr Name hängt am Haus. In den
## Räumen stellt sie city_interior.gd auf. Je Art gibt es ein Mesh für den Korpus und eins für den Deckel.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
## Name, Platz, Maße, aufrecht, Farbe
const KINDS := {
	"dumpster":["Müllcontainer",2,Vector3(1.90,1.25,1.05),false,"#3f6b52"],
	"bin":["Mülltonne",1,Vector3(0.72,1.08,0.78),false,"#3c4449"],
	"freezer":["Kühltruhe",1,Vector3(1.40,0.86,0.72),false,"#dfe6e8"],
	"hamper":["Wäschekorb",1,Vector3(0.95,0.78,0.66),false,"#c5a77b"],
	"trunk":["Truhe",1,Vector3(1.30,0.72,0.68),false,"#6d4a33"],
	"locker":["Spind",1,Vector3(0.86,1.95,0.66),true,"#5d7480"],
	"manhole":["Gully",999,Vector3(0.90,0.06,0.90),false,"#4c5254"],
	"boot":["Kofferraum",99,Vector3(1.50,0.80,0.90),false,""],
	"closet":["Schrank",1,Vector3(1.0,0.90,0.70),true,""],
}
const REACH := 1.95
const BOOT_REACH := 1.90
const BUILD_RANGE := 85.0
const DROP_RANGE := 110.0
const OPEN := 0.32
const LAY := 0.85
const CLOSE := 1.30
## Leiche hineinwerfen: fester Ablauf in Sekunden. Deckel auf, hochheben, über die Öffnung, fallen lassen,
## Deckel zu. Solange steht der Spieler am Behälter und kann sich nicht bewegen.
const RAISE := [0.35,1.05]
const REACHED := 1.52
const DROPPED := 1.95
const SHUT := [2.20,2.70]
const DONE := 2.85
const HOMES := ["house","terrace","villa"]

var world: Node3D
var _outside := {}
var _spots := {}
var _tick := 0.0
var _search := 0
var _stowing := false
var _found: Node3D
var _jobs := {}
var _boot: Node3D
var _boot_search := 0
var _boot_stowing := false
var _swings: Array[Dictionary] = []
static var _meshes := {}
static var _paint: StandardMaterial3D
static var _poses := {}


func setup(owner: Node3D) -> void:
	world = owner
	process_physics_priority = 21
	if _poses.is_empty():
		var sitting := _pose(Vector3(0,0.15,0.06),-0.12,Vector3(-0.80,0.1,0.12),2.55,-2.72,0.10)
		_poses["sit"] = _moved(sitting,Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO))
		_poses["stand"] = _moved(_pose(Vector3(0,0.80,0.10),-0.10,Vector3(-0.70,0.1,0.25),0.42,-0.75,0.12),Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO))
		# Auf der Seite, zusammengerollt: die Sitzhaltung gekippt.
		_poses["lie"] = _moved(sitting,Transform3D(Basis(Vector3.BACK,PI*0.5),Vector3(0.37,0.25,0.06)))


## Haltung aus wenigen Winkeln, wie county_bodies._build_frames.
static func _pose(hips_at: Vector3, lean: float, head: Vector3, thigh_up: float, knee: float, arm_out: float) -> Dictionary:
	var result := {}
	var hips := Transform3D(Basis.IDENTITY,hips_at)
	var torso := hips*Transform3D(Basis(Vector3.RIGHT,lean),Vector3.ZERO)
	result["torso"] = torso
	result["head"] = torso*Transform3D(Basis.from_euler(head),Vector3(0,0.45,0))
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var arm := torso*Transform3D(Basis.from_euler(Vector3(0.45,0,side*arm_out)),Vector3(side*0.255,0.35,0))
		result["arm%d" % index] = arm
		result["forearm%d" % index] = arm*Transform3D(Basis.from_euler(Vector3(1.05,0,-side*0.45)),Vector3(0,-0.191,0))
		var thigh := hips*Transform3D(Basis.from_euler(Vector3(thigh_up-index*0.10,0,side*0.06)),Vector3(side*0.09,-0.05,0))
		result["thigh%d" % index] = thigh
		result["shin%d" % index] = thigh*Transform3D(Basis(Vector3.RIGHT,knee+index*0.08),Vector3(0,-0.34,0))
	return result


static func _moved(frames: Dictionary, by: Transform3D) -> Dictionary:
	var result := {}
	for slot in frames:
		result[slot] = by*(frames[slot] as Transform3D)
	return result


func reset_session() -> void:
	_jobs.clear()
	_swings.clear()


# ---------------------------------------------------------------- Behälter bauen

## Behälter als Knoten. key muss auf allen Rechnern gleich sein.
static func build(parent: Node3D, kind: String, key: String, at: Vector3, yaw: float) -> StaticBody3D:
	var box := StaticBody3D.new()
	parent.add_child(box)
	box.position = at
	box.rotation.y = yaw
	box.add_to_group("body_container")
	box.set_meta("box_kind",kind)
	box.set_meta("box_key",key)
	var size: Vector3 = KINDS[kind][2]
	if kind!="manhole":
		Props.solid_box(box,size,Vector3.UP*size.y*0.5)
	if not _meshes.has(kind):
		_meshes[kind] = _model(kind,size)
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.75
	var lid := Node3D.new()
	lid.position = _hinge(kind,size)
	box.add_child(lid)
	box.set_meta("lid",lid)
	for i in 2:
		var part := MeshInstance3D.new()
		part.mesh = _meshes[kind][i]
		part.material_override = _paint
		part.visibility_range_end = 90.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i==0 and kind in ["dumpster","bin"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(box if i==0 else lid).add_child(part)
	return box


static func _hinge(kind: String, size: Vector3) -> Vector3:
	if kind=="locker":
		return Vector3(-size.x*0.5,0,size.z*0.5)
	if kind=="manhole":
		return Vector3.ZERO
	return Vector3(0,size.y-0.06,-size.z*0.5)


static func _model(kind: String, size: Vector3) -> Array:
	var tint := Color(KINDS[kind][4])
	var dark := tint.darkened(0.35)
	var ink := Color("#23282b")
	var body := SurfaceTool.new()
	var lid := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hinge := _hinge(kind,size)
	const WALL := 0.05
	if kind=="manhole":
		_box(body,Vector3(0.94,0.03,0.94),Vector3(0,0.012,0),Color("#6d7476"))
		_box(body,Vector3(0.74,0.012,0.74),Vector3(0,0.024,0),Color("#0d0f10"))
		_box(lid,Vector3(0.74,0.03,0.74),Vector3(0,0.035,0),tint)
		for i in 4:
			_box(lid,Vector3(0.60,0.012,0.045),Vector3(0,0.053,-0.24+i*0.16),dark)
		return [body.commit(),lid.commit()]
	# Innen dunkel und offen, damit man bei offenem Deckel hineinsieht.
	var base := 0.14 if kind=="dumpster" else 0.05
	var top := size.y if kind=="locker" else size.y-0.07
	_box(body,Vector3(size.x,0.05,size.z),Vector3(0,base,0),dark)
	_box(body,Vector3(size.x,top-base,WALL),Vector3(0,(top+base)*0.5,-size.z*0.5+WALL*0.5),tint)
	for side in [-1.0,1.0]:
		_box(body,Vector3(WALL,top-base,size.z),Vector3(side*(size.x-WALL)*0.5,(top+base)*0.5,0),tint)
	if kind=="locker":
		_box(body,Vector3(size.x,0.05,size.z),Vector3(0,size.y-0.025,0),tint)
		_box(lid,Vector3(size.x-0.02,size.y-0.10,0.04),Vector3(size.x*0.5,size.y*0.5,0.02),tint.lightened(0.08))
		for i in 4:
			_box(lid,Vector3(0.34,0.025,0.02),Vector3(size.x*0.5,size.y-0.30-i*0.07,0.045),ink)
		_box(lid,Vector3(0.05,0.18,0.05),Vector3(size.x-0.12,size.y*0.53,0.06),Color("#c4cbce"))
		return [body.commit(),lid.commit()]
	_box(body,Vector3(size.x,top-base,WALL),Vector3(0,(top+base)*0.5,size.z*0.5-WALL*0.5),tint)
	var cover := Vector3(size.x+0.04,0.07,size.z+0.04)
	_box(lid,cover,Vector3(0,0.035,size.z*0.5),dark if kind in ["dumpster","bin"] else tint.lightened(0.10))
	match kind:
		"dumpster":
			for x in [-0.6,0.0,0.6]:
				_box(body,Vector3(0.07,top-base-0.1,0.05),Vector3(x,(top+base)*0.5,size.z*0.5+0.02),dark)
			for x in [-0.75,0.75]:
				for z in [-0.36,0.36]:
					_box(body,Vector3(0.10,0.15,0.14),Vector3(x,0.075,z),ink)
			_box(lid,Vector3(0.7,0.05,0.05),Vector3(0,0.06,size.z+0.03),ink)
		"bin":
			for x in [-0.30,0.30]:
				_box(body,Vector3(0.08,0.20,0.20),Vector3(x,0.10,-0.34),ink)
			_box(lid,Vector3(0.5,0.05,0.05),Vector3(0,0.05,-0.03),ink)
		"freezer":
			_box(body,Vector3(size.x*0.9,0.10,0.02),Vector3(0,0.14,size.z*0.5+0.005),Color("#8a979c"))
			_box(lid,Vector3(0.34,0.04,0.05),Vector3(0,0.03,size.z+0.03),Color("#7d8a90"))
		"hamper":
			for row in 5:
				for side in [-1.0,1.0]:
					_box(body,Vector3(size.x+0.02,0.03,0.02),Vector3(0,0.13+row*0.12,side*size.z*0.5),dark)
					_box(body,Vector3(0.02,0.03,size.z+0.02),Vector3(side*size.x*0.5,0.13+row*0.12,0),dark)
		"trunk":
			for x in [-0.45,0.45]:
				_box(body,Vector3(0.08,top-base+0.02,size.z+0.02),Vector3(x,(top+base)*0.5,0),ink)
				_box(lid,Vector3(0.08,0.085,size.z+0.06),Vector3(x,0.037,size.z*0.5),ink)
			_box(body,Vector3(0.12,0.14,0.03),Vector3(0,top-0.08,size.z*0.5+0.01),Color("#c8a85c"))
	return [body.commit(),lid.commit()]


static func _box(tool: SurfaceTool, size: Vector3, at: Vector3, tint: Color) -> void:
	var half := size*0.5
	for axis in 3:
		for side in [-1.0,1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis+1)%3] = half[(axis+1)%3]
			v[(axis+2)%3] = half[(axis+2)%3]
			var middle := at+normal*half[axis]
			var corners := [middle-u-v,middle+u-v,middle+u+v,middle-u+v]
			for index in ([0,2,1,0,3,2] if side>0.0 else [0,1,2,0,2,3]):
				tool.set_normal(normal)
				tool.set_color(tint)
				tool.add_vertex(corners[index])


# ---------------------------------------------------------------- Behälter draußen

func _stream() -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if not player:
		return
	var here: Vector3 = player.global_position
	for key in _outside.keys():
		if not is_instance_valid(_outside[key]) or _outside[key].global_position.distance_to(here)>DROP_RANGE:
			if is_instance_valid(_outside[key]):
				_outside[key].queue_free()
			_outside.erase(key)
	var built := 0
	for site in world.city.get_children():
		if site.has_meta("plot") or site.get("footprint")==null or site.get("ground_height")==null or site.global_position.distance_to(here)>BUILD_RANGE:
			continue
		var key := "%s/draussen" % site.name
		if _outside.has(key) or _spots.has(key) and _spots[key].is_empty():
			continue
		if not _spots.has(key):
			_spots[key] = _beside(site)
			if _spots[key].is_empty():
				continue
		_outside[key] = build(self,_spots[key].kind,key,_spots[key].at,_spots[key].yaw)
		built += 1
		if built>=3:
			return
	for index in world.population.roads.signal_junctions.size():
		var centre: Vector2 = world.population.roads.signal_junctions[index].centre
		if centre.distance_to(Vector2(here.x,here.z))>BUILD_RANGE:
			continue
		var key := "gully_%d" % index
		if _outside.has(key):
			continue
		var graph: AStar2D = world.population.roads.travel.sidewalks
		var corner := graph.get_point_position(graph.get_closest_point(centre+Vector2(17,17).rotated(index*PI*0.5)))
		_outside[key] = build(self,"manhole",key,world.population._pavement(corner)-Vector3.UP*0.07,0.0)
		built += 1
		if built>=3:
			return


## Freier Platz an der Rück- oder Seitenwand eines Hauses.
func _beside(site: Node3D) -> Dictionary:
	if site.get_meta("underground_bar",false) or site.ground_height<=0.0:
		return {}
	var kind := "bin" if site.get_meta("kind","") in HOMES else "dumpster"
	var size: Vector3 = KINDS[kind][2]
	var half: Vector2 = site.footprint*0.5
	var options := []
	# Sockel und Dachkanten stehen je nach Haus verschieden weit vor.
	for apart: float in [0.18,0.42,0.75,1.10]:
		var gap := size.z*0.5+apart
		for share in [0.72,-0.72,0.4,-0.4]:
			options.append([Vector3(half.x*share,0,-half.y-gap),PI])
		for share in [-0.7,0.0,0.5]:
			options.append([Vector3(half.x+gap,0,half.y*share),PI*0.5])
			options.append([Vector3(-half.x-gap,0,half.y*share),-PI*0.5])
	for option in options:
		var at: Vector3 = site.to_global(option[0])
		var flat := Vector2(at.x,at.z)
		if _street(flat) or site.rear_door and at.distance_to(site.rear_door.global_position)<2.6:
			continue
		var ground: Vector3 = world.population._ground(flat)
		var yaw: float = site.global_rotation.y+float(option[1])
		var pose := Transform3D(Basis(Vector3.UP,yaw),ground)
		var level := true
		for corner in [Vector3(size.x*0.5,0,size.z*0.5),Vector3(-size.x*0.5,0,size.z*0.5),Vector3(0,0,size.z*0.5+1.0)]:
			var edge: Vector3 = pose*corner
			if absf(world.population._ground(Vector2(edge.x,edge.z)).y-ground.y)>0.22:
				level = false
		if not level:
			continue
		var shape := BoxShape3D.new()
		shape.size = size+Vector3(0.1,-0.4,0.1)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = pose.translated_local(Vector3.UP*(size.y*0.5+0.25))
		query.collision_mask = 1
		if get_world_3d().direct_space_state.intersect_shape(query,8).any(func(hit): return hit.collider is StaticBody3D):
			continue
		return {"kind":kind,"at":ground-Vector3.UP*0.06,"yaw":yaw}
	return {}


## Fahrbahn, Gehweg oder öffentlicher Platz.
func _street(flat: Vector2) -> bool:
	var roads: Node3D = world.population.roads
	if roads.public_lots.any(func(lot): return lot.has_point(flat)) or roads.SPANS.any(func(span): return span.grow(6.0).has_point(flat)):
		return true
	for offset in [Vector2.ZERO,Vector2(1.2,0),Vector2(-1.2,0),Vector2(0,1.2),Vector2(0,-1.2)]:
		var tint: Color = roads.atlas.get_pixelv(Vector2i((flat+offset).floor())+Vector2i.ONE*int(roads.HALF))
		if tint.r>0.7 or tint.b>0.9 and tint.g>0.4:
			return true
	return false


# ---------------------------------------------------------------- Verstauen und herausholen

## Offener Kofferraum, hinter dem der Spieler steht. carrying: Es soll ein Körper hinein, sonst einer heraus.
func boot(player: Node3D, carrying: bool) -> Node3D:
	var now := Time.get_ticks_msec()
	if now<_boot_search and carrying==_boot_stowing:
		return _boot if is_instance_valid(_boot) else null
	_boot_search = now+120
	_boot_stowing = carrying
	_boot = null
	var nearest := BOOT_REACH
	for car: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		if car.global_position.distance_squared_to(player.global_position)>49.0 or not _has_boot(car):
			continue
		var gap: float = (car.to_global(car.cargo_position()+Vector3(0,0,0.45))-player.global_position).slide(Vector3.UP).length()
		if gap<nearest and car.trunk.accessible(player) and (carrying or bodies_in(car)>0):
			nearest = gap
			_boot = car
	return _boot


static func _has_boot(car: Node) -> bool:
	return is_instance_valid(car) and car.get("storage_level")!=null and car.get("pedal")==null and car.get("trunk")!=null and not car.trunk.is_black_market() and not car.wrecked and not car.despawned


static func bodies_in(car: Node3D) -> int:
	return car.trunk.inventory.slots.filter(func(slot): return slot.has("body")).size()


func boot_full(car: Node3D) -> bool:
	return not car.trunk._fits(&"stowed_body",1)


func request_boot(car: Node3D, stow: bool) -> void:
	if multiplayer.is_server():
		_use_boot(multiplayer.get_unique_id(),car.get_path(),stow)
	else:
		_ask_boot.rpc_id(1,car.get_path(),stow)


@rpc("any_peer","call_remote","reliable")
func _ask_boot(path: NodePath, stow: bool) -> void:
	if multiplayer.is_server():
		_use_boot(multiplayer.get_remote_sender_id(),path,stow)


func _use_boot(peer: int, path: NodePath, stow: bool) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var car := get_node_or_null(path) as Node3D
	if not player or not _has_boot(car) or not car.trunk.accessible(player):
		return
	if not stow:
		for i in range(car.trunk.inventory.slots.size()-1,-1,-1):
			if car.trunk.inventory.slots[i].has("body"):
				unload_body(peer,car,car.trunk.inventory.slots[i].body)
				return
		return
	var id: String = world.bodies.carried_by(peer)
	if id=="" or boot_full(car):
		return
	car.trunk.inventory.add(&"stowed_body",1)
	var slot: Dictionary = car.trunk.inventory.slots.back()
	slot["body"] = id
	slot["title"] = "Festgenommener" if world.bodies.alive(id) else "Leiche"
	car.trunk._publish()
	var pose := Transform3D(car.global_basis.orthonormalized(),car.to_global(Vector3(0,0.05,car.cargo_position().z-0.45)))
	var key := "boot:"+id
	_put(id,key,"boot",pose)
	if not multiplayer.get_peers().is_empty():
		_put.rpc(id,key,"boot",pose)
	world.bodies._bodies[id].car = car


## Nur Host: aus dem Kofferraum in die Arme.
func unload_body(peer: int, car: Node3D, id: String) -> void:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if not player or world.bodies.carrying(peer) or player.car_pose>0.03 or _jobs.has(id):
		return
	if not data.is_empty():
		_lay_at(id,car.to_global(car.cargo_position()+Vector3(0,0,0.35)))
		if not multiplayer.get_peers().is_empty():
			_lay_at.rpc(id,car.to_global(car.cargo_position()+Vector3(0,0,0.35)))
	for i in range(car.trunk.inventory.slots.size()-1,-1,-1):
		if car.trunk.inventory.slots[i].get("body","")==id:
			car.trunk.inventory.slots.remove_at(i)
	car.trunk._publish()
	if not data.is_empty():
		data.erase("car")
		world.bodies.grab(peer,id,true)


## Der Wagen ist weitergefahren: Den versteckten Körper erst dorthin holen, dann greifen.
@rpc("authority","call_remote","reliable")
func _lay_at(id: String, at: Vector3) -> void:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	if not data.is_empty() and is_instance_valid(data.corpse):
		_jobs.erase(id)
		data.corpse.move_held(at)


## Nur Host: Gehört dieser Körper noch zu einem Kofferraum, auch zu einem gerade ausgelagerten Wagen?
func boot_keeps(id: String) -> bool:
	var data: Dictionary = world.bodies._bodies[id]
	var holds := func(slots: Array) -> bool: return slots.any(func(slot): return slot.get("body","")==id)
	if is_instance_valid(data.get("car")) and _has_boot(data.car) and holds.call(data.car.trunk.inventory.slots):
		return true
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		if _has_boot(car) and holds.call(car.trunk.inventory.slots):
			data.car = car
			return true
	for record in world.population.fleet._records.values():
		if not is_instance_valid(record.car) and not record.state.get("wrecked",false) and holds.call(record.state.get("trunk",[])):
			return true
	return false


static func kind_of(box: Node3D) -> String:
	return box.get_meta("box_kind","closet")


static func key_of(box: Node3D) -> String:
	return box.get_meta("box_key",String(box.action) if box.get("action")!=null else "")


func inside(key: String) -> Array:
	return world.bodies._bodies.keys().filter(func(id): return world.bodies._bodies[id].get("store","")==key)


## Behälter, vor dem der Spieler steht. carrying: Es soll etwas hinein, sonst etwas heraus.
func near(player: Node3D, carrying: bool) -> Node3D:
	if not carrying and not world.bodies._bodies.values().any(func(data): return data.get("store","")!=""):
		return null
	var now := Time.get_ticks_msec()
	if now<_search and carrying==_stowing:
		return _found if is_instance_valid(_found) else null
	_search = now+100
	_stowing = carrying
	_found = null
	var feet := player.global_position-Vector3.UP*0.8
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	var nearest := REACH
	for box: Node3D in get_tree().get_nodes_in_group("body_container"):
		var offset: Vector3 = box.global_position-feet
		if absf(offset.y)>1.0 or offset.length_squared()>9.0:
			continue
		var kind := kind_of(box)
		var size: Vector3 = KINDS[kind][2]
		var local := box.to_local(feet)
		# Abstand bis zur Kante, nicht bis zur Mitte.
		var gap := Vector2(maxf(0.0,absf(local.x)-size.x*0.5),maxf(0.0,absf(local.z)-size.z*0.5)).length()
		if gap>1.15 or KINDS[kind][3] and local.z<size.z*0.3 or gap>0.35 and offset.slide(Vector3.UP).normalized().dot(facing)<0.45:
			continue
		if kind=="closet" and world.security.is_locked(box):
			continue
		var held := inside(key_of(box)).size()
		if not carrying and (held==0 or kind=="closet"):
			continue
		if gap<nearest:
			nearest = gap
			_found = box
	return _found


func full(box: Node3D) -> bool:
	return inside(key_of(box)).size()>=int(KINDS[kind_of(box)][1])


func label(box: Node3D) -> String:
	return KINDS[kind_of(box)][0]


func request_stow(box: Node3D) -> void:
	if multiplayer.is_server():
		_stow(multiplayer.get_unique_id(),key_of(box),kind_of(box),box.global_transform)
	else:
		_ask_stow.rpc_id(1,key_of(box),kind_of(box),box.global_transform)


@rpc("any_peer","call_remote","reliable")
func _ask_stow(key: String, kind: String, pose: Transform3D) -> void:
	if multiplayer.is_server():
		_stow(multiplayer.get_remote_sender_id(),key,kind,pose)


func _stow(peer: int, key: String, kind: String, pose: Transform3D) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var id: String = world.bodies.carried_by(peer)
	if not player or id=="" or not KINDS.has(kind) or player.global_position.distance_to(pose.origin)>4.0 or inside(key).size()>=int(KINDS[kind][1]):
		return
	_put(id,key,kind,pose)
	if not multiplayer.get_peers().is_empty():
		_put.rpc(id,key,kind,pose)


@rpc("authority","call_remote","reliable")
func _put(id: String, key: String, kind: String, pose: Transform3D) -> void:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	if data.is_empty() or not is_instance_valid(data.corpse):
		return
	var place := inside(key).size()
	var peer: int = data.carrier
	data.carrier = 0
	data.store = key
	data.corpse.pick_up()
	var frame := pose
	if kind=="dumpster":
		frame = pose.translated_local(Vector3(0,0.12+0.30*place,0.0 if place==0 else 0.06)*Vector3(1,1,-1))
	elif kind=="bin":
		frame = pose.translated_local(Vector3(0,0.09,-0.02))
	elif kind=="manhole":
		frame = pose.translated_local(Vector3(0,-1.9,0))
	elif kind=="closet":
		frame = pose.translated_local(Vector3(0,0.09,0.02))
	else:
		frame = pose.translated_local(Vector3(0,0.05,0))
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	var side := _side(kind,pose,player.global_position if player else pose*Vector3(0,0,2))
	_jobs[id] = {"time":0.0,"frame":frame,"pose":"stand" if kind in ["locker","manhole"] else "sit" if kind in ["closet","bin"] else "lie","kind":kind,"key":key,
		"peer":peer,"box":pose,"side":side,"thud":false}
	_swing(key,RAISE[0],SHUT[0],SHUT[1])
	Sounds.play_at(self,&"cloth",pose.origin+Vector3.UP,10.0,-4.0,0.75)
	if player and player.is_multiplayer_authority():
		player.velocity = Vector3.ZERO


## Von welcher Seite aus geworfen wird, in Richtung des Behälters: Schränke nur von vorn, nie von hinten über
## den offenen Deckel, Gullys von überall.
static func _side(kind: String, pose: Transform3D, from: Vector3) -> Vector3:
	var local := pose.affine_inverse()*from
	local.y = 0.0
	if kind=="boot":
		return Vector3.BACK
	if kind=="manhole":
		return local.normalized() if local.length()>0.05 else Vector3.BACK
	var size: Vector3 = KINDS[kind][2]
	if KINDS[kind][3] or absf(local.x)<=size.x*0.5 or local.z>size.z*0.5:
		return Vector3.BACK
	return Vector3(signf(local.x),0,0)


## Abstand der Behältermitte zur Kante auf dieser Seite.
static func _edge(kind: String, side: Vector3) -> float:
	var size: Vector3 = KINDS[kind][2]
	return 0.32 if kind=="manhole" else size.x*0.5 if absf(side.x)>0.5 else size.z*0.5


## Weg der Leiche: vor dem Behälter hoch, durch die Öffnung hinein. Nie durch eine Wand.
static func _path(job: Dictionary, time: float) -> Transform3D:
	var kind: String = job.kind
	var pose: Transform3D = job.box
	var side: Vector3 = job.side
	var final: Transform3D = job.frame
	var inside_at: Vector3 = pose.affine_inverse()*final.origin
	var upright: bool = KINDS[kind][3]
	var rim: float = 0.0 if upright else 0.12 if kind=="manhole" else float(KINDS[kind][2].y)+0.08
	var before := side*(_edge(kind,side)+(0.42 if upright else 0.20))+Vector3.UP*(maxf(inside_at.y,0.10) if upright else rim)
	var over := Vector3(inside_at.x,inside_at.y+0.03 if upright else rim+0.10,inside_at.z)
	var across := smoothstep(RAISE[1],REACHED,time)
	var at := before.lerp(over,across)
	if not upright:
		at.y += sin(PI*across)*0.10
	var fall := clampf((time-REACHED)/(DROPPED-REACHED),0.0,1.0)
	at = at.lerp(inside_at,fall*fall)
	# Beim Werfen kippt sie leicht zum Behälter hin.
	var tilt := sin(PI*clampf((time-RAISE[1])/(DROPPED-RAISE[1]),0.0,1.0))*(0.10 if upright or kind=="manhole" else 0.24)
	var axis := Vector3.UP.cross(-side).normalized()
	return Transform3D(pose.basis*Basis(axis,tilt),pose*at)


## Der Spieler verstaut gerade etwas.
func acting(peer: int) -> bool:
	return not _job_of(peer).is_empty()


func _job_of(peer: int) -> Dictionary:
	for job in _jobs.values():
		if job.peer==peer:
			return job
	return {}


## Für gear.activity_pose(), wie county_execution.pose().
func pose(peer: int) -> Vector2:
	var job := _job_of(peer)
	return Vector2(-1,0) if job.is_empty() else Vector2(clampf(float(job.time)/DONE,0.0,1.0),-30.0)


## Der eigene Spieler: vor den Behälter treten und der Leiche nachsehen. Ersetzt die normale Bewegung.
func drive(player: CharacterBody3D, delta: float) -> void:
	var job := _job_of(player.get_multiplayer_authority())
	var box: Transform3D = job.box
	var away: Vector3 = (box.basis*(job.side as Vector3)).slide(Vector3.UP).normalized()
	var goal := box.origin+away*(_edge(job.kind,job.side)+(0.98 if KINDS[job.kind][3] else 0.84))
	var step := (goal-player.global_position).slide(Vector3.UP).limit_length(3.0*delta)
	if step.length_squared()>0.000001:
		player.move_and_collide(step)
	player._view_yaw = lerp_angle(player._view_yaw,atan2(away.x,away.z),1.0-exp(-11.0*delta))
	player.rotation.y = player._view_yaw
	var body_at := _path(job,float(job.time)).origin+Vector3.UP*(1.0 if KINDS[job.kind][3] else 0.35)
	var eye: Vector3 = player.camera.global_position
	var pitch := clampf(atan2(body_at.y-eye.y,maxf(0.35,Vector2(body_at.x-eye.x,body_at.z-eye.z).length())),-1.15,0.3)
	player.camera.rotation.x = lerp_angle(player.camera.rotation.x,pitch,1.0-exp(-9.0*delta))
	player._posture = player._posture.move_toward(Vector2.ZERO,delta*5.0)
	player.velocity = Vector3.ZERO
	player._sync_cameras()
	player._render_and_sync(delta,Vector2.ZERO,true,0.0)


func request_take(box: Node3D) -> void:
	var held := inside(key_of(box))
	if not held.is_empty():
		world.bodies.request_grab(held.back())


## Ruft county_bodies beim Greifen: Der Behälter geht dafür auf und wieder zu.
func taken(data: Dictionary) -> void:
	var key: String = data.get("store","")
	if key=="":
		return
	data.erase("store")
	data.corpse.show()
	_swing(key)


func _swing(key: String, open := OPEN, lay := LAY, close := CLOSE) -> void:
	for box in get_tree().get_nodes_in_group("body_container"):
		if key_of(box)==key:
			_swings.append({"box":box,"time":0.0,"open":open,"lay":lay,"close":close})
			var steel: bool = kind_of(box) in ["dumpster","freezer","locker","manhole"]
			Sounds.play_at(self,&"object_impact" if steel else &"cloth",box.global_position+Vector3.UP,16.0,-15.0,1.5)
			return


## Unauffindbar für Zeugen (county_gore.gd).
func hidden(id: String) -> bool:
	var data: Dictionary = world.bodies._bodies.get(id,{})
	return data.get("store","")!="" and not _jobs.has(id) and is_instance_valid(data.corpse) and not data.corpse.visible


# ---------------------------------------------------------------- Laufend

func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.5
		_stream()
		_show_open_closets()
	for id in _jobs.keys():
		_advance(id,delta)
	for i in range(_swings.size()-1,-1,-1):
		var swing: Dictionary = _swings[i]
		swing.time += delta
		if not is_instance_valid(swing.box):
			_swings.remove_at(i)
			continue
		var open := smoothstep(0.0,swing.open,float(swing.time))*(1.0-smoothstep(swing.lay,swing.close,float(swing.time)))
		_open(swing.box,open)
		if swing.time>=swing.close:
			_swings.remove_at(i)


func _open(box: Node3D, share: float) -> void:
	var kind := kind_of(box)
	if kind=="closet":
		if is_instance_valid(box.door):
			box.door.rotation.y = lerpf(-1.65 if box.opened else 0.0,-1.65,share)
		return
	var lid: Node3D = box.get_meta("lid")
	if kind=="locker":
		lid.rotation.y = -1.75*share
	elif kind=="manhole":
		lid.position = Vector3(0.78*share,0.02*share,0)
	else:
		lid.rotation.x = -1.70*share


func _advance(id: String, delta: float) -> void:
	var job: Dictionary = _jobs[id]
	var data: Dictionary = world.bodies._bodies.get(id,{})
	if data.is_empty() or not is_instance_valid(data.corpse) or data.get("store","")!=job.key:
		_jobs.erase(id)
		return
	job.time += delta
	data.corpse.hold(_path(job,job.time),_poses[job.pose],smoothstep(0.10,RAISE[1],float(job.time)))
	if job.time>=DROPPED and not job.thud:
		job.thud = true
		Sounds.play_at(self,&"object_impact",(job.box as Transform3D).origin+Vector3.UP*0.4,16.0,-7.0,0.55 if job.kind in ["dumpster","freezer","bin"] else 0.7)
	if job.kind=="boot" and job.time>=DROPPED:
		# Unter dem Deckel ist er nicht mehr zu sehen.
		data.corpse.hide()
	if job.time<DONE:
		return
	_jobs.erase(id)
	data.corpse.hide()
	if job.kind=="manhole" and multiplayer.is_server():
		# Weg ist weg.
		world.bodies._erase(id)


## In offenen Schränken sieht man, was darin sitzt.
func _show_open_closets() -> void:
	for id in world.bodies._bodies:
		var data: Dictionary = world.bodies._bodies[id]
		if data.get("store","")=="" or _jobs.has(id) or not is_instance_valid(data.corpse) or not String(data.store).begins_with("interior_closet"):
			continue
		var box := get_tree().get_first_node_in_group(data.store) as Node3D
		data.corpse.visible = is_instance_valid(box) and box.opened
