extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const STOCK := {
	"chair":["Stuhl",45,Vector3(0.55,0.94,0.55)],
	"table":["Tisch",75,Vector3(1.38,0.78,0.81)],
	"sofa":["Sofa",160,Vector3(1.80,0.86,0.83)],
	"shelf":["Bücherregal",110,Vector3(0.92,1.67,0.40)],
}
var world: Node3D
var _objects := {}
var _ghost: Node3D
var _ghost_home := ""
var _ghost_item := ""
var _position := Vector3.INF
var _tick := 0.0


func can_order(peer: int,key: String) -> bool:
	var owner: Dictionary = world.property_owners.get(key,{})
	var actor: Node3D = world.players.get_node_or_null(str(peer))
	return actor!=null and not owner.is_empty() and not actor.appearance.is_empty() and owner.id==actor.appearance.id


func order(key: String,item: String) -> void:
	if multiplayer.is_server():
		_order(multiplayer.get_unique_id(),key,item)
	else:
		_order_request.rpc_id(1,key,item)


@rpc("any_peer","call_remote","reliable")
func _order_request(key: String,item: String) -> void:
	_order(multiplayer.get_remote_sender_id(),key,item)


func _order(peer: int,key: String,item: String) -> void:
	if not multiplayer.is_server() or not can_order(peer,key) or not STOCK.has(item):
		return
	var wallet: Dictionary = world.market.account(peer)
	var owner: Dictionary = world.property_owners[key]
	var price: int = STOCK[item][1]
	if wallet.money<price or not str(owner.get("delivery","")).is_empty() or owner.get("furniture",[]).size()>=48:
		world.market._workshop_feedback(peer,"Zahlung oder Lieferung derzeit nicht möglich.")
		return
	wallet.money -= price
	owner.delivery = item
	owner.delivery_at = world.clock.seconds()+8.0
	world.market._publish(peer,wallet)
	_sync()


func begin(key: String) -> void:
	if not can_order(multiplayer.get_unique_id(),key) or is_instance_valid(_ghost):
		return
	var owner: Dictionary = world.property_owners[key]
	var item: String = owner.get("delivery","")
	if not STOCK.has(item) or world.clock.seconds()<owner.get("delivery_at",0.0):
		return
	_ghost_home = key
	_ghost_item = item
	_ghost = Node3D.new()
	add_child(_ghost)
	_build(_ghost,item,Props.material("#5aba97"),Props.material("#549d87"))
	var preview := StandardMaterial3D.new()
	preview.albedo_color = Color(0.28,1.0,0.71,0.38)
	preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mesh: MeshInstance3D in _ghost.get_children():
		mesh.material_override = preview


func cancel() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
		_ghost = null
	_position = Vector3.INF


func placing() -> bool:
	return is_instance_valid(_ghost)


func place() -> void:
	if not _position.is_finite():
		return
	var key := _ghost_home
	var at := _position
	cancel()
	if multiplayer.is_server():
		_install(multiplayer.get_unique_id(),key,at)
	else:
		_install_request.rpc_id(1,key,at)


@rpc("any_peer","call_remote","reliable")
func _install_request(key: String,at: Vector3) -> void:
	_install(multiplayer.get_remote_sender_id(),key,at)


func _install(peer: int,key: String,at: Vector3) -> void:
	if not multiplayer.is_server() or not can_order(peer,key) or not at.is_finite():
		return
	var owner: Dictionary = world.property_owners[key]
	var item: String = owner.get("delivery","")
	if not STOCK.has(item) or world.clock.seconds()<owner.get("delivery_at",0.0):
		return
	var actor := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if actor.global_position.distance_to(at)>4.8 or not _clear(actor,key,item,at):
		return
	var placed: Array = owner.get("furniture",[])
	placed.append({"item":item,"at":at,"built":world.clock.seconds()})
	owner.furniture = placed
	owner.erase("delivery")
	_sync()


func _sync() -> void:
	world._receive_property_owners(world.property_owners)
	if not multiplayer.get_peers().is_empty():
		world._receive_property_owners.rpc(world.property_owners)


func _clear(actor: CharacterBody3D,key: String,item: String,at: Vector3) -> bool:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not site:
		return false
	var local := site.to_local(at)
	var dimensions: Vector3 = STOCK[item][2]
	if absf(local.x)+dimensions.x*0.5>site.footprint.x*0.5-0.42 or absf(local.z)+dimensions.z*0.5>site.footprint.y*0.5-0.42:
		return false
	if local.y<0.0 or local.y>site.floor_height(int(site.storeys))+0.25:
		return false
	var space := get_world_3d().direct_space_state
	var floor := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.13,at-Vector3.UP*0.16,1,[actor.get_rid()]))
	if floor.is_empty() or floor.normal.y<0.9:
		return false
	var shape := BoxShape3D.new()
	shape.size = dimensions+Vector3(0.24,-0.10,0.24)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at+Vector3.UP*(dimensions.y*0.5+0.07)
	query.collision_mask = 3
	query.collide_with_areas = true
	return space.intersect_shape(query,1).is_empty()


func _process(delta: float) -> void:
	if not world:
		return
	var actor := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if placing() and actor:
		var view := get_viewport().get_camera_3d()
		if view:
			var eye := view.global_position
			var hit := get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(eye,eye-view.global_basis.z*5.0,1,[actor.get_rid()]))
			_position = hit.position if not hit.is_empty() and _clear(actor,_ghost_home,_ghost_item,hit.position) else Vector3.INF
			_ghost.visible = _position.is_finite()
			if _ghost.visible:
				_ghost.global_position = _position
	elif placing():
		cancel()
	_tick -= delta
	if _tick>0:
		return
	_tick = 0.25
	_stream_objects()


func _stream_objects() -> void:
	var visible_keys := {}
	for key in world.property_owners:
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if not site:
			continue
		var nearby := false
		for player in world.players.get_children():
			if player.global_position.distance_squared_to(site.global_position)<72.0*72.0:
				nearby = true
				break
		if not nearby:
			continue
		var owner: Dictionary = world.property_owners[key]
		if not str(owner.get("delivery","")).is_empty() and world.clock.seconds()>=owner.get("delivery_at",0.0):
			var parcel_key := str(key)+"/parcel"
			visible_keys[parcel_key] = true
			if not _objects.has(parcel_key):
				var holder := Node3D.new()
				add_child(holder)
				holder.global_position = site.front_door.to_global(Vector3(1.38,0.16,1.3))
				Props.box(holder,Vector3(0.50,0.34,0.42),Vector3.ZERO,Props.material("#af8158"))
				Props.box(holder,Vector3(0.075,0.008,0.43),Vector3.UP*0.174,Props.material("#e6bc85"))
				Props.area(holder,Vector3(0.55,0.44,0.48),Vector3.ZERO,StringName("furniture_"+key))
				_objects[parcel_key] = holder
		var placed: Array = owner.get("furniture",[])
		for index in placed.size():
			var id := str(key)+"/"+str(index)
			visible_keys[id] = true
			if _objects.has(id):
				continue
			var entry: Dictionary = placed[index]
			var prop := StaticBody3D.new()
			add_child(prop)
			prop.global_position = entry.at
			var model := Node3D.new()
			prop.add_child(model)
			_build(model,entry.item,Props.material("#81604b"),Props.material("#726271"))
			var dims: Vector3 = STOCK[entry.item][2]
			Props.solid_box(prop,dims,Vector3.UP*dims.y*0.5)
			if absf(world.clock.seconds()-float(entry.built))<1.6:
				model.scale = Vector3(1,0.08,1)
				create_tween().tween_property(model,"scale",Vector3.ONE,0.75).set_trans(Tween.TRANS_CUBIC)
				Sounds.play_at(self,&"repair",entry.at,13.0,-11.0)
			_objects[id] = prop
	for id in _objects.keys():
		if not visible_keys.has(id):
			_objects[id].queue_free()
			_objects.erase(id)


func _build(parent: Node3D,item: String,wood: Material,fabric: Material) -> void:
	var dims: Vector3 = STOCK[item][2]
	match item:
		"chair","table":
			var height := 0.46 if item=="chair" else dims.y
			Props.box(parent,Vector3(dims.x,0.08,dims.z),Vector3.UP*(height-0.04),wood)
			for x in [-1,1]:
				for z in [-1,1]:
					Props.box(parent,Vector3(0.065,height-0.08,0.065),Vector3(x*(dims.x*0.5-0.052),(height-0.08)*0.5,z*(dims.z*0.5-0.052)),wood)
			if item=="chair":
				Props.box(parent,Vector3(dims.x,0.48,0.07),Vector3(0,0.70,dims.z*0.5-0.04),fabric)
		"sofa":
			Props.box(parent,Vector3(dims.x,0.43,dims.z),Vector3.UP*0.23,fabric)
			Props.box(parent,Vector3(dims.x,0.43,0.18),Vector3(0,0.645,0.32),fabric)
			for side in [-1,1]:
				Props.box(parent,Vector3(0.15,0.26,dims.z),Vector3(side*0.82,0.52,0),fabric)
		"shelf":
			for side in [-1,1]:
				Props.box(parent,Vector3(0.075,dims.y,dims.z),Vector3(side*0.42,dims.y*0.5,0),wood)
			for level in 4:
				Props.box(parent,Vector3(dims.x,0.06,dims.z),Vector3.UP*(0.12+level*0.50),wood)
