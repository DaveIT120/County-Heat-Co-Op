extends Node3D

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const STOCK := {
	"chair":["Stuhl",45,Vector3(0.55,0.94,0.55),"Sitzmöbel"],
	"table":["Esstisch",75,Vector3(1.38,0.78,0.81),"Tische"],
	"sofa":["Sofa",160,Vector3(1.80,0.86,0.83),"Sitzmöbel"],
	"shelf":["Bücherregal",110,Vector3(0.92,1.67,0.40),"Aufbewahrung"],
	"armchair":["Sessel",85,Vector3(0.880,0.920,0.840),"Sitzmöbel"],
	"bench":["Sitzbank",62,Vector3(1.420,0.510,0.500),"Sitzmöbel"],
	"office_chair":["Bürostuhl",95,Vector3(0.660,1.070,0.650),"Sitzmöbel"],
	"stool":["Barhocker",36,Vector3(0.420,0.760,0.420),"Sitzmöbel"],
	"corner_sofa":["Ecksofa",290,Vector3(2.380,0.950,1.630),"Sitzmöbel"],
	"ottoman":["Pouf",47,Vector3(0.620,0.440,0.600),"Sitzmöbel"],
	"coffee_table":["Couchtisch",60,Vector3(1.000,0.450,0.600),"Tische"],
	"side_table":["Beistelltisch",43,Vector3(0.480,0.560,0.480),"Tische"],
	"desk":["Schreibtisch",115,Vector3(1.450,0.780,0.700),"Tische"],
	"counter":["Kücheninsel",220,Vector3(1.900,0.940,0.870),"Küche"],
	"workbench":["Werkbank",155,Vector3(1.620,0.940,0.670),"Büro & Werkstatt"],
	"single_bed":["Einzelbett",150,Vector3(1.020,0.910,2.120),"Schlafzimmer"],
	"double_bed":["Doppelbett",250,Vector3(1.690,1.000,2.180),"Schlafzimmer"],
	"bunk_bed":["Etagenbett",245,Vector3(1.040,1.860,2.100),"Schlafzimmer"],
	"nightstand":["Nachttisch",57,Vector3(0.510,0.600,0.440),"Schlafzimmer"],
	"wardrobe":["Kleiderschrank",180,Vector3(1.520,2.050,0.600),"Aufbewahrung"],
	"dresser":["Kommode",119,Vector3(1.060,1.050,0.470),"Aufbewahrung"],
	"cupboard":["Vorratsschrank",135,Vector3(0.920,1.850,0.560),"Aufbewahrung"],
	"display":["Vitrine",165,Vector3(0.910,1.770,0.440),"Aufbewahrung"],
	"tv_stand":["TV-Bank",90,Vector3(1.420,0.540,0.480),"Aufbewahrung"],
	"filing":["Aktenschrank",112,Vector3(0.620,1.400,0.560),"Büro & Werkstatt"],
	"shoe_rack":["Schuhregal",50,Vector3(0.830,0.720,0.360),"Aufbewahrung"],
	"lockers":["Spind",135,Vector3(0.940,1.820,0.470),"Büro & Werkstatt"],
	"safe":["Tresor",260,Vector3(0.620,0.700,0.560),"Aufbewahrung"],
	"fridge":["Kühlschrank",215,Vector3(0.720,1.810,0.700),"Küche"],
	"oven":["Herd",175,Vector3(0.620,0.890,0.650),"Küche"],
	"dishwasher":["Geschirrspüler",165,Vector3(0.640,0.850,0.660),"Küche"],
	"kitchen_sink":["Küchenspüle",145,Vector3(1.100,0.900,0.640),"Küche"],
	"washing_machine":["Waschmaschine",185,Vector3(0.650,0.900,0.630),"Bad"],
	"dryer":["Trockner",185,Vector3(0.650,0.900,0.630),"Bad"],
	"basin":["Waschbecken",95,Vector3(0.670,0.910,0.500),"Bad"],
	"toilet":["Toilette",104,Vector3(0.490,0.790,0.690),"Bad"],
	"bath":["Badewanne",205,Vector3(0.780,0.570,1.720),"Bad"],
	"shower":["Dusche",227,Vector3(0.920,2.030,0.920),"Bad"],
	"floor_lamp":["Stehlampe",58,Vector3(0.410,1.590,0.410),"Licht & Deko"],
	"rug":["Teppich",52,Vector3(1.750,0.035,1.280),"Licht & Deko"],
	"planter":["Zimmerpflanze",49,Vector3(0.430,1.050,0.430),"Licht & Deko"],
	"tv":["Fernseher",145,Vector3(1.030,0.650,0.280),"Elektronik"],
	"computer":["PC mit Bildschirm",180,Vector3(0.750,0.490,0.400),"Elektronik"],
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


func home_for(peer: int) -> String:
	var actor: Node3D = world.players.get_node_or_null(str(peer))
	if not actor:
		return ""
	for key in world.property_owners:
		if not can_order(peer,key):
			continue
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if site and site.inside_footprint(actor.global_position,0.0):
			var height := site.to_local(actor.global_position).y
			if height>0.15 and height<site.floor_height(int(site.storeys))+2.7:
				return key
	return ""


func tracking(peer: int) -> String:
	for key in world.property_owners:
		if can_order(peer,key) and not str(world.property_owners[key].get("delivery","")).is_empty():
			return key
	return ""


func _delivery_route(site: Node3D) -> PackedVector2Array:
	var origin: Vector3 = world.market.clothing_shop.global_position
	var curb: Vector3 = site.front_door.to_global(Vector3(0,0,9.0))
	var start := Vector2(origin.x,origin.z)
	var finish := Vector2(curb.x,curb.z)
	var route: Array = world.population.roads.travel.route(start,finish)
	var points := PackedVector2Array([start])
	for hop in route:
		points.append(hop.at)
	points.append(finish)
	return points


func delivery_status(key: String) -> Dictionary:
	var owner: Dictionary = world.property_owners.get(key,{})
	var item: String = owner.get("delivery","")
	if not STOCK.has(item):
		return {}
	var road: PackedVector2Array = owner.get("delivery_path",PackedVector2Array())
	var due: float = owner.get("delivery_at",0.0)
	var now: float = world.clock.seconds()
	var start: float = owner.get("delivery_start",due-8.0)
	var marker := Vector2.INF
	if not road.is_empty():
		var length: float = owner.get("delivery_meters",0.0)
		var remaining := length*clampf((now-start)/maxf(due-start,0.01),0.0,1.0)
		marker = road[-1]
		for index in range(1,road.size()):
			var distance := road[index-1].distance_to(road[index])
			if distance>0.001 and remaining<=distance:
				marker = road[index-1].lerp(road[index],remaining/distance)
				break
			remaining -= distance
	return {"name":STOCK[item][0],"seconds":maxi(0,ceili(due-now)),"path":road,"at":marker}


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
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	var route := _delivery_route(site)
	var meters := 0.0
	for index in range(1,route.size()):
		meters += route[index-1].distance_to(route[index])
	owner.delivery_path = route
	owner.delivery_meters = meters
	owner.delivery_start = world.clock.seconds()
	owner.delivery_at = owner.delivery_start+clampf(meters/14.0,14.0,155.0)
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
	for field in ["delivery","delivery_path","delivery_meters","delivery_start","delivery_at"]:
		owner.erase(field)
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
	shape.size = dimensions+Vector3(0.24,0.01,0.24)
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
		"chair","table","coffee_table","side_table","desk","workbench","bench","office_chair","stool":
			var height := 0.46 if item in ["chair","office_chair"] else dims.y
			Props.box(parent,Vector3(dims.x,0.08,dims.z),Vector3.UP*(height-0.04),wood)
			for x in [-1,1]:
				for z in [-1,1]:
					Props.box(parent,Vector3(0.065,height-0.08,0.065),Vector3(x*(dims.x*0.5-0.052),(height-0.08)*0.5,z*(dims.z*0.5-0.052)),wood)
			if item in ["chair","office_chair"]:
				Props.box(parent,Vector3(dims.x,dims.y-height,0.07),Vector3(0,(dims.y+height)*0.5,dims.z*0.5-0.04),fabric)
		"sofa","armchair","corner_sofa","ottoman":
			Props.box(parent,Vector3(dims.x,0.43,dims.z),Vector3.UP*0.23,fabric)
			if item!="ottoman":
				Props.box(parent,Vector3(dims.x,dims.y-0.43,0.18),Vector3(0,(dims.y+0.43)*0.5,dims.z*0.5-0.09),fabric)
				for side in [-1,1]:
					Props.box(parent,Vector3(0.15,0.26,dims.z),Vector3(side*(dims.x*0.5-0.075),0.52,0),fabric)
		"shelf","shoe_rack","display":
			for side in [-1,1]:
				Props.box(parent,Vector3(0.075,dims.y,dims.z),Vector3(side*(dims.x*0.5-0.04),dims.y*0.5,0),wood)
			for level in 4:
				Props.box(parent,Vector3(dims.x,0.06,dims.z),Vector3.UP*lerpf(0.11,dims.y-0.05,float(level)/3),wood)
		"single_bed","double_bed","bunk_bed":
			var levels := 2 if item=="bunk_bed" else 1
			for i in levels:
				var y := 0.32+i*0.97
				Props.box(parent,Vector3(dims.x,0.20,dims.z),Vector3.UP*y,wood)
				Props.box(parent,Vector3(dims.x-0.08,0.17,dims.z-0.11),Vector3.UP*(y+0.17),fabric)
				Props.box(parent,Vector3(dims.x*0.70,0.07,0.34),Vector3(0,y+0.28,-dims.z*0.32),Props.material("#dcd8c8"))
			Props.box(parent,Vector3(dims.x,dims.y,0.08),Vector3(0,dims.y*0.5,-dims.z*0.5+0.04),wood)
		"oven","fridge","dishwasher","washing_machine","dryer","safe","filing","lockers":
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,Props.material("#9da7a9"))
			var inset := Props.material("#363b43")
			if item in ["washing_machine","dryer"]:
				var window := Props.cylinder(parent,dims.x*0.30,0.025,Vector3(0,dims.y*0.53,-dims.z*0.5),inset)
				window.rotation.x = PI/2.0
			else:
				Props.box(parent,Vector3(dims.x*0.76,dims.y*0.49,0.018),Vector3(0,dims.y*0.43,-dims.z*0.5),inset)
			Props.box(parent,Vector3(dims.x*0.49,0.035,0.04),Vector3(0,dims.y*0.86,-dims.z*0.5),wood)
		"bath","shower","basin","toilet","kitchen_sink":
			var porcelain := Props.material("#dddfe0")
			var rim := 0.08
			Props.box(parent,Vector3(dims.x,0.12,dims.z),Vector3.UP*0.06,porcelain)
			for side in [-1,1]:
				Props.box(parent,Vector3(rim,dims.y,dims.z),Vector3(side*(dims.x-rim)*0.5,dims.y*0.5,0),porcelain)
			Props.box(parent,Vector3(dims.x,dims.y,0.09),Vector3(0,dims.y*0.5,dims.z*0.5-0.045),porcelain)
		"rug":
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,fabric)
		"floor_lamp":
			Props.cylinder(parent,0.19,0.06,Vector3.UP*0.03,wood)
			Props.cylinder(parent,0.027,1.31,Vector3.UP*0.69,wood)
			Props.cylinder(parent,0.20,0.30,Vector3.UP*1.43,Props.material("#e6cca2"))
		"planter":
			Props.cylinder(parent,0.19,0.30,Vector3.UP*0.15,wood)
			Props.ellipsoid(parent,Vector3(0.42,0.70,0.40),Vector3.UP*0.66,Props.material("#537b4c"))
		"tv","computer":
			Props.box(parent,Vector3(dims.x*0.58,0.07,dims.z),Vector3.UP*0.04,wood)
			Props.box(parent,Vector3(0.07,dims.y*0.32,0.07),Vector3.UP*dims.y*0.16,wood)
			Props.box(parent,Vector3(dims.x,dims.y*0.77,0.085),Vector3.UP*dims.y*0.60,Props.material("#242932"))
		_:
			Props.box(parent,dims,Vector3.UP*dims.y*0.5,wood)
			for i in 2:
				var z := -dims.z*0.5
				Props.box(parent,Vector3(dims.x*0.82,0.025,0.024),Vector3(0,dims.y*(i+1)/3.0,z),fabric)
				Props.box(parent,Vector3(dims.x*0.34,0.040,0.04),Vector3(0,dims.y*(i+1)/3.0+0.07,z),Props.material("#b7a08a"))
