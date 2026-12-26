extends Node3D

const Drinks := preload("res://casino_drinks.gd")
const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const Bindings := preload("res://keybindings.gd")
const STOOLS := [-5.1,-3.9,-2.7,-1.5,0.0,1.5,2.7,3.9,5.1]
const PLAYER_STOOLS := [3,4,5]
var seats := {}
var chairs: Array = []

const PLACES := [-5.25,-4.5,-3.75,-3.0,-2.25,-1.5,-0.75,0.0,0.75,1.5,2.25,3.0,3.75,4.5,5.25]
var world: Node
var dialog := PanelContainer.new()
var balance := Label.new()
var orders := {}
var glasses := {}
var bartender: Crew
var serving := 0.0


func setup(host: Node, site: Node3D, interface: Node) -> void:
	world = host
	chairs = site.get_meta("lounge_chairs", [])
	position = site.get_meta("bar_position")
	_build_bar()
	interface.add_child(dialog)
	dialog.hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#251a2a")
	style.border_color = Color("#cba665")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	dialog.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	dialog.add_child(column)
	var title := Label.new()
	title.text = "◆   THE GOLD ROOM   ◆"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("#f5d399"))
	title.add_theme_font_size_override("font_size",24)
	column.add_child(title)
	column.add_child(balance)
	for index in Drinks.MENU.size():
		var drink: Dictionary = Drinks.MENU[index]
		var button := Button.new()
		button.text = "%s     ·     $%d" % [drink.name,drink.price]
		button.custom_minimum_size.x = 330
		column.add_child(button)
		button.pressed.connect(_order.bind(index))
	var close := Button.new()
	close.text = "Schließen"
	column.add_child(close)
	close.pressed.connect(func(): world._show_panel(null))
	dialog.reset_size()
	dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)


func _build_bar() -> void:
	var brass := Props.material("#d2ab5d",0.67,0.22)
	var walnut := Props.material("#3b2334")
	var black := Props.material("#201c29",0.3,0.16)
	var amber := Props.material("#ffce88")
	amber.emission_enabled = true
	amber.emission = Color("#ffb763")
	var body := StaticBody3D.new()
	add_child(body)
	# The right end meets the exterior wall. Leave the left end open for staff.
	var width := 11.87
	var center := -0.065
	Props.solid_box(body,Vector3(width,1.08,0.79),Vector3(center,0.54,0))
	Props.box(self,Vector3(width,1.0,0.68),Vector3(center,0.5,0),walnut)
	Props.box(self,Vector3(width,0.10,0.79),Vector3(center,1.03,0),black)
	for y in [0.10,0.92,1.01]:
		Props.box(self,Vector3(width,0.035,0.81),Vector3(center,y,0),brass if y<1 else amber)
	var trim := Props.repeated_boxes(self,Vector3(0.025,0.8,0.03),brass,59)
	for i in trim.instance_count:
		trim.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3((i-29)*0.2,0.51,0.35)))
	for x in STOOLS:
		preload("res://casino_stool.gd").place(self,Vector3(x,0,1.02))
	var wall_height: float = get_parent().floor_height(1)-position.y-0.10
	for side in [-1,1]:
		var x: float = side*3.43
		Props.solid_box(body,Vector3(4.84,2.85,0.56),Vector3(x,1.425,-2.03))
		Props.box(self,Vector3(4.84,wall_height,0.18),Vector3(x,wall_height/2,-2.21),walnut)
		for edge in [1.035,2.63,4.22,5.82]:
			Props.box(self,Vector3(0.065,wall_height,0.43),Vector3(side*edge,wall_height/2,-2.1),brass)
		for y in [0.92,1.42,1.92,2.42,2.92,3.42,3.92]:
			Props.box(self,Vector3(4.84,0.046,0.52),Vector3(x,y,-2.0),brass)
			Props.box(self,Vector3(4.79,0.024,0.04),Vector3(x,y+0.03,-1.99),amber)
	Props.box(self,Vector3(2.0,wall_height-2.5,0.19),Vector3(0,(wall_height+2.5)/2,-2.09),walnut)
	Props.box(self,Vector3(11.7,0.048,0.44),Vector3(0,wall_height-0.05,-2.09),brass)
	_build_bottles()
	var sign := Label3D.new()
	sign.text = "◆\nT H E\nG O L D\nR O O M\n◆"
	sign.pixel_size = 0.007
	sign.font_size = 34
	sign.modulate = Color("#ffda93")
	sign.position = Vector3(0,(wall_height+2.5)/2,-1.98)
	add_child(sign)
	for x in [-5,-3.3,-1.65,1.65,3.3,5]:
		Props.cylinder(self,0.015,wall_height-2.62,Vector3(x,(wall_height+2.62)/2,-0.24),brass)
		Props.taper(self,0.09,0.24,0.19,1,Vector3(x,2.55,-0.24),brass)
		Props.ellipsoid(self,Vector3.ONE*0.09,Vector3(x,2.46,-0.24),amber)
	var light := OmniLight3D.new()
	light.position = Vector3(0,2.14,-0.75)
	light.light_color = Color("#ffce92")
	light.omni_range = 4.1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20
	add_child(light)
	bartender = Crew.new()
	add_child(bartender)
	bartender.position = Vector3(-1.65,0.87,-0.78)
	bartender.rotation.y = PI
	bartender.npc_render = true
	bartender.build(Color("#222030"),false,"",{"style":2,"skin":2})
	Props.box(bartender._torso,Vector3(0.115,0.31,0.012),Vector3(0,0.26,-0.13),Props.material("#eee3d7"))
	Props.box(bartender._torso,Vector3(0.15,0.054,0.024),Vector3(0,0.39,-0.147),walnut)
	for mesh in find_children("*","MeshInstance3D",true,false) + find_children("*","MultiMeshInstance3D",true,false):
		mesh.visibility_range_end = 42


func _build_bottles() -> void:
	var colors := [Color("#387066"),Color("#a24638"),Color("#bd8536"),Color("#5b4269")]
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 10
	cylinder.rings = 0
	cylinder.height = 1.0
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	var material := Props.material("#ffffff",0.24,0.25)
	material.vertex_color_use_as_albedo = true
	cylinder.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = cylinder
	# Two wings, three bays per wing, seven shelves, six bottles per shelf.
	batch.instance_count = 2*3*7*6*3
	var cursor := 0
	for side in [-1,1]:
		for bay in 3:
			for row in 7:
				for bottle in 6:
					var x: float = side*(1.23+bay*1.595+bottle*0.24)
					var y := 0.945+row*0.5
					var tint: Color = colors[(bottle+bay+row)%colors.size()]
					var h := 0.17+0.03*((bottle+row)%3)
					for part in [Vector3(0.068,h,h/2),Vector3(0.032,0.105,h+0.052),Vector3(0.069,0.064,0.095)]:
						var scale_basis := Basis.from_scale(Vector3(part.x,part.y,part.x))
						batch.set_instance_transform(cursor,Transform3D(scale_basis,Vector3(x,y+part.z,-1.88)))
						batch.set_instance_color(cursor,Color("#d2ab5d") if cursor%3==2 else tint)
						cursor += 1
	var display := MultiMeshInstance3D.new()
	display.multimesh = batch
	display.visibility_range_end = 42
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)


func near(player: Node3D) -> bool:
	if not player or player.health<=0 or player.car_pose>0.03:
		return false
	var at := to_local(player.global_position)
	return absf(at.x)<5.86 and at.z>0.32 and at.z<2.1 and absf(at.y-0.85)<1.1


func _near_chair(player: Node3D) -> int:
	if not player or player.health<=0 or player.car_pose>0.03 or chairs.is_empty():
		return -1
	var at: Vector3 = get_parent().to_local(player.global_position)
	if absf(at.x - chairs[0].x)>1.35:
		return -1
	for i in chairs.size():
		var offset: Vector3 = at - chairs[i]
		if offset.x>=-0.48 and offset.length_squared()<1.35*1.35:
			return STOOLS.size()+i
	return -1


func near_seat(player: Node3D) -> bool:
	return near(player) or _near_chair(player)>=0


func _available(player: Node3D) -> int:
	var chair := _near_chair(player)
	if chair>=0 and not seats.values().has(chair):
		return chair
	if near(player):
		var at := to_local(player.global_position)
		for index in PLAYER_STOOLS:
			if absf(at.x-STOOLS[index])<0.58 and not seats.values().has(index):
				return index
	return -1


func drink_hint(player: Node3D) -> String:
	if not seats.has(multiplayer.get_unique_id()) and _available(player)>=0:
		return "   [%s] Hinsetzen" % Bindings.display_name(&"interact")
	return stand_hint()


func stand_hint() -> String:
	return "   [%s] Aufstehen" % Bindings.display_name(&"jump") if seats.has(multiplayer.get_unique_id()) else ""


func change_seat(index: int) -> void:
	if multiplayer.is_server():
		_assign(multiplayer.get_unique_id(),index)
	else:
		_request_seat.rpc_id(1,index)


@rpc("any_peer","call_remote","reliable")
func _request_seat(index: int) -> void:
	if multiplayer.is_server():
		_assign(multiplayer.get_remote_sender_id(),index)


func _assign(peer: int,index: int) -> void:
	if index==-1:
		if not seats.has(peer):
			return
	elif index<0 or seats.has(peer) or _available(world.field_site._pickup_player(peer))!=index:
		return
	_set_seat(peer,index)
	if not multiplayer.get_peers().is_empty():
		_set_seat.rpc(peer,index)


func seat_position(index: int) -> Vector3:
	if index>=STOOLS.size():
		return get_parent().to_global(chairs[index-STOOLS.size()])
	return to_global(Vector3(STOOLS[index],0.88,1.02))


@rpc("authority","call_remote","reliable")
func _set_seat(peer: int,index: int) -> void:
	var previous: int = seats.get(peer,-1)
	if index<0:
		seats.erase(peer)
	else:
		seats[peer] = index
	if peer!=multiplayer.get_unique_id():
		return
	var player: Node3D = world.field_site._pickup_player(peer)
	if not near_seat(player):
		return
	if index>=0:
		player.teleport_on_foot(seat_position(index))
		if index>=STOOLS.size():
			player.face_service(seat_position(index)+get_parent().global_basis*Vector3(-1.9,0.46,0))
		else:
			player.face_service(to_global(Vector3(STOOLS[index],1.45,-0.75)))
	elif previous>=0:
		player.leaving_stool = Input.is_action_pressed("jump")
		if previous>=STOOLS.size():
			player.global_position = seat_position(previous)+get_parent().global_basis*Vector3(0.94,0.22,0)
		else:
			player.global_position = to_global(Vector3(STOOLS[previous],0.91,1.83))


func prompt(player: Node3D) -> String:
	var chair := _near_chair(player)
	if chair>=0:
		if seats.has(multiplayer.get_unique_id()):
			return stand_hint().strip_edges()
		return "Besetzt" if seats.values().has(chair) else "[%s] Hinsetzen" % Bindings.display_name(&"interact")
	if not near(player):
		return ""
	var peer := multiplayer.get_unique_id()
	var key := Bindings.display_name(&"interact")
	if orders.has(peer):
		return "[%s] %s vom Tresen nehmen" % [key,Drinks.MENU[orders[peer].index].name] + stand_hint()
	if not seats.has(peer) and _available(player)>=0:
		return "[%s] Hinsetzen" % key
	return "[%s] Getränk bestellen" % key + stand_hint()


func interact(player: Node3D) -> void:
	if player.gear.held_item!=&"" or player.gear.activity_pose().x>=0:
		player.gear.notice("Erst die Hände frei machen.")
		return
	var peer := multiplayer.get_unique_id()
	var chair := _near_chair(player)
	if chair>=0:
		if not seats.has(peer) and not seats.values().has(chair):
			change_seat(chair)
		return
	if orders.has(peer):
		_order(-1)
		return
	var stool := _available(player)
	if not seats.has(peer) and stool>=0:
		change_seat(stool)
		return
	balance.text = "Guthaben   $%d" % world.market.account(peer).money
	world._show_panel(dialog)


func _order(index: int) -> void:
	if multiplayer.is_server():
		_request_order(multiplayer.get_unique_id(),index)
	else:
		_request.rpc_id(1,index)


@rpc("any_peer","call_remote","reliable")
func _request(index: int) -> void:
	if multiplayer.is_server():
		_request_order(multiplayer.get_remote_sender_id(),index)


func _request_order(peer: int, index: int) -> void:
	var player: Node3D = world.field_site._pickup_player(peer)
	if not world.in_game or not near(player):
		return
	if index==-1 and orders.has(peer):
		var drink: int = orders[peer].index
		_publish(peer,-1,0)
		if peer==multiplayer.get_unique_id():
			_pickup(drink)
		else:
			_pickup.rpc_id(peer,drink)
		return
	if index<0 or index>=Drinks.MENU.size() or orders.has(peer):
		return
	var wallet: Dictionary = world.market.account(peer).duplicate(true)
	var price: int = Drinks.MENU[index].price
	if wallet.money<price or orders.size()>=PLACES.size():
		var message := "Zu wenig Geld." if wallet.money<price else "Der Tresen ist voll."
		if peer==multiplayer.get_unique_id():
			_error(message)
		else:
			_error.rpc_id(peer,message)
		return
	var occupied := orders.values().map(func(order): return order.slot)
	var customer_x := to_local(player.global_position).x
	var slot := -1
	var closest := INF
	for candidate in PLACES.size():
		var distance := absf(PLACES[candidate]-customer_x)
		if not occupied.has(candidate) and distance<closest:
			closest = distance
			slot = candidate
	wallet.money -= price
	world.market._publish(peer,wallet)
	_publish(peer,index,slot)


@rpc("authority","call_remote","reliable")
func _error(message: String) -> void:
	balance.text = message


@rpc("authority","call_remote","reliable")
func _pickup(index: int) -> void:
	var player: Node3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player and player.health>0:
		player.gear.hold_drink(index)


func _publish(peer: int,index: int,slot: int) -> void:
	_display(peer,index,slot)
	if not multiplayer.get_peers().is_empty():
		_display.rpc(peer,index,slot)


@rpc("authority","call_remote","reliable")
func _display(peer: int,index: int,slot: int) -> void:
	if glasses.has(peer):
		glasses[peer].queue_free()
		glasses.erase(peer)
		orders.erase(peer)
	if index<0:
		return
	orders[peer] = {"index":index,"slot":slot}
	var glass := Props.pivot(self,Vector3(PLACES[slot],1.085,0.19))
	glasses[peer] = glass
	Drinks.build(glass,index,Drinks.MENU[index].sips)
	serving = 1.0
	if peer==multiplayer.get_unique_id() and dialog.visible:
		world._show_panel(null)


func sync(peer: int) -> void:
	for occupant in seats:
		_set_seat.rpc_id(peer,occupant,seats[occupant])
	for owner_id in orders:
		_display.rpc_id(peer,owner_id,orders[owner_id].index,orders[owner_id].slot)


func clear_peer(peer: int) -> void:
	seats.erase(peer)
	if multiplayer.is_server() and orders.has(peer):
		_publish(peer,-1,0)


func reset() -> void:
	seats.clear()
	for peer in orders.keys():
		_display(peer,-1,0)
	if dialog.visible:
		world._show_panel(null)


func _process(delta: float) -> void:
	if not seats.is_empty() and multiplayer.is_server():
		for peer in seats.keys():
			var occupant: Node3D = world.field_site._pickup_player(peer)
			if not near_seat(occupant) or (seats[peer]>=STOOLS.size() and _near_chair(occupant)!=seats[peer]):
				_assign(peer,-1)
	var player: Node3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if dialog.visible and not near(player):
		world._show_panel(null)
	if not player or player.global_position.distance_squared_to(global_position)>32*32:
		return
	serving = maxf(0,serving-delta)
	bartender.animate(delta,Vector2.ZERO,true,0,0,0)
	bartender._reach_hand(1,Vector3(0.19,0.24,-0.28-0.15*sin(PI*serving)),1)
	bartender._reach_hand(0,Vector3(-0.2,0.23,-0.29),1)
