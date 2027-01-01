extends Node3D

const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Van := preload("res://market_van.gd")
const Merchants := preload("res://merchants.gd")
const Parts := preload("res://vehicle_parts.gd")
## Arbeitslohn, wenn man das Teil selbst mitbringt.
const LABOR := 15
const Storage := preload("res://car_trunk.gd")
const Car := preload("res://field_car.gd")
const WORKSHOP_PRICES := {&"repair": 300, &"tune": 450,
	&"fasteners": 12, &"spark_plug": 24, &"drive_belt": 20, &"fuel_line": 32,
	&"engine_block": 70, &"fuel_can": 20, &"tires": 35, &"windshield": 60, &"windows": 60}

var _workshop_controls := {}

var world: Node3D
const ShadyDealer := preload("res://county_shady_dealer.gd")
const MAX_MANUAL_DEALERS := 8
var shady: ShadyDealer
var shady_dealers := {}
var _dealer_serial := 0
var _dealer_calls := {}
var vans := {}
const Wardrobe := preload("res://outfit_catalog.gd")
var clothing_shop: StaticBody3D
var shop: Node3D
var gun_store: Node3D
var clothing_store: Node3D
const DYE_PRICE := 25
## Bezahlte Ware, die gerade zum Käufer unterwegs ist (nur Host).
var _owed := {}
var _laid_out := 0
const GUN_PAINT := 60
## Nachkaufen kann man eine Sammlerwaffe erst, wenn man sie selbst gefunden hat. Dafür ist sie teuer.
const COLLECTOR_PRICE := 15000
const COLLECTOR_RESALE := 400
var accounts := {}
var sold := {}
var _garages: Array[Node] = []
var _epoch := -1
var _routes := {}


func setup(host: Node3D) -> void:
	world = host
	var at := Vector3(10.2,world.field_site._ground(10.2,15.2),15.2)
	shady = _add_shady_dealer(&"shady_dealer",Transform3D(Basis.IDENTITY,at),false)
	_garages = get_tree().get_nodes_in_group("parking_garages")
	_garages.sort_custom(func(a,b): return str(a.name)<str(b.name))
	for index in maxi(0,_garages.size()-1):
		var van := Van.new()
		van.name = "MarketVan%d" % index
		add_child(van)
		var key := StringName("black_market_%d" % index)
		van.build(self,key,0.24+0.025*index)
		vans[key] = van
	_move_dealers()
	for building in world.city.get_children():
		if building.get_meta("kind", "") == "garage":
			_build_workshop(building)
	shop = StaticBody3D.new()
	shop.name = "CountyGuns"
	add_child(shop)
	shop.position = Vector3(-41.8,0.12,13.4)
	for building in world.city.buildings:
		if building.get_meta("kind","") == "guns":
			gun_store = building
			shop.global_transform = building.global_transform * Transform3D(Basis.IDENTITY, preload("res://gun_shop.gd").COUNTER)
			break
	if gun_store:
		var furniture := preload("res://gun_shop.gd").new()
		furniture.name = "Einrichtung"
		shop.add_child(furniture)
		furniture.build(gun_store)
	else:
		Props.area(shop,Vector3(2.3,1.2,1.2),Vector3.UP*0.94,&"gun_shop")
	clothing_shop = StaticBody3D.new()
	clothing_shop.name = "CountyClothing"
	add_child(clothing_shop)
	clothing_shop.position = Vector3(-45.0,0.12,15.5)
	for building in world.city.buildings:
		if building.get_meta("kind","")=="clothing":
			clothing_store = building
			clothing_shop.global_transform = building.global_transform*Transform3D(Basis.IDENTITY,preload("res://clothing_shop.gd").COUNTER)
			break
	if clothing_store:
		var rooms := preload("res://clothing_shop.gd").new()
		rooms.name = "Einrichtung"
		clothing_shop.add_child(rooms)
		rooms.build(clothing_store)
	else:
		Props.area(clothing_shop,Vector3(2.45,1.35,1.10),Vector3.UP*1.04,&"clothing_shop")


func clothing_unlocked(wallet: Dictionary,id: StringName) -> bool:
	return id not in Wardrobe.EARNED or id in wallet.get("wardrobe",[])


## Verdientes Kleidungsstück im Laden freischalten (Cheat /collector).
func unlock_keepsake(id: StringName) -> void:
	if multiplayer.is_server():
		_unlock_keepsake(multiplayer.get_unique_id(),id)
	else:
		_request_keepsake.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _request_keepsake(id: StringName) -> void:
	if multiplayer.is_server():
		_unlock_keepsake(multiplayer.get_remote_sender_id(),id)


func _unlock_keepsake(peer: int, id: StringName) -> void:
	var wallet := account(peer)
	if not Catalog.KEEPSAKES.has(id) or clothing_unlocked(wallet,id):
		return
	wallet["wardrobe"] = wallet.get("wardrobe",[])+[id]
	_publish(peer,wallet)


func in_clothing_store(player: Node3D) -> bool:
	if clothing_store:
		return clothing_store.inside_footprint(player.global_position,0.5) and absf(clothing_store.to_local(player.global_position).y)<4.0
	return player.global_position.distance_to(clothing_shop.global_position)<4.2


func _tailor() -> Node:
	return world.security._staff.get("Staff_%s_00_00" % clothing_store.name) if clothing_store else null


func tailor_alive() -> bool:
	if not clothing_store:
		return true
	var actor := _tailor()
	if is_instance_valid(actor):
		return actor.health>0
	return int(world.population._actor_states.get(NodePath("Staff_%s_00_00" % clothing_store.name),{}).get("health",100))>0


func tailor_quote() -> String:
	var actor := _tailor()
	return Merchants.line(actor.profile.get("merchant",&""),"greet") if is_instance_valid(actor) else ""


var _wear_next: StringName = &""


## wear: nach dem Kauf gleich anziehen.
func buy_clothing(id: StringName, wear := false) -> void:
	_wear_next = id if wear else &""
	if multiplayer.is_server():
		_purchase_clothing(multiplayer.get_unique_id(),id)
	else:
		_request_clothing.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _request_clothing(id: StringName) -> void:
	if multiplayer.is_server():
		_purchase_clothing(multiplayer.get_remote_sender_id(),id)


func _purchase_clothing(peer: int,id: StringName) -> void:
	if not multiplayer.is_server() or not world.in_game or not Wardrobe.STORE.has(id):
		return
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not player or player.health<=0 or not in_clothing_store(player) or not tailor_alive():
		return
	if not clothing_unlocked(account(peer),id):
		return
	var paid := pay(peer,Wardrobe.STORE[id])
	_merchant_says(peer,"sale" if paid else "broke")
	if paid:
		_hand_over(peer,id,1)


## Färben: Der Host rechnet ab, die Farbe merkt sich der Spieler selbst.
func dye_clothing(id: StringName, tint: Color) -> void:
	if multiplayer.is_server():
		_dye(multiplayer.get_unique_id(),id,tint)
	else:
		_request_dye.rpc_id(1,id,tint)


## Farben, Muster und Aufkleber auf einem Kleidungsstück. base: Grundfarbe als Hex, leer = ab Werk.
func style_clothing(id: StringName, base: String, job: Dictionary) -> void:
	if multiplayer.is_server():
		_style(multiplayer.get_unique_id(),id,base,job)
	else:
		_request_style.rpc_id(1,id,base,job)


@rpc("any_peer","call_remote","reliable")
func _request_style(id: StringName, base: String, job: Dictionary) -> void:
	if multiplayer.is_server():
		_style(multiplayer.get_remote_sender_id(),id,base,job)


func _style(peer: int, id: StringName, base: String, job: Dictionary) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not player or player.health<=0 or not Wardrobe.ITEMS.has(id) or not in_clothing_store(player) or not tailor_alive():
		return
	var paid := pay(peer,DYE_PRICE)
	_merchant_says(peer,"sale" if paid else "broke")
	if not paid:
		return
	var clean := preload("res://paint_kit.gd").clean(job,64)
	base = base if Color.html_is_valid(base) else ""
	if peer==multiplayer.get_unique_id():
		_styled(id,base,clean)
	else:
		_styled.rpc_id(peer,id,base,clean)


@rpc("authority","call_remote","reliable")
func _styled(id: StringName, base: String, job: Dictionary) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.style(id,base,job)


@rpc("any_peer","call_remote","reliable")
func _request_dye(id: StringName, tint: Color) -> void:
	if multiplayer.is_server():
		_dye(multiplayer.get_remote_sender_id(),id,tint)


func _dye(peer: int, id: StringName, tint: Color) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not player or player.health<=0 or not Wardrobe.ITEMS.has(id) or not in_clothing_store(player) or not tailor_alive():
		return
	var paid := pay(peer,DYE_PRICE)
	_merchant_says(peer,"sale" if paid else "broke")
	if not paid:
		return
	if peer==multiplayer.get_unique_id():
		_dyed(id,tint)
	else:
		_dyed.rpc_id(peer,id,tint)


@rpc("authority","call_remote","reliable")
func _dyed(id: StringName, tint: Color) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.dye(id,tint.to_html(false))
		if world.field_menu.visible and world.field_menu.boutique:
			world.field_menu._populate()


func _build_workshop(building: Node3D) -> void:
	var bay := Props.pivot(building,Vector3(0,0.095,-0.75))
	var stripe := Props.material("#d2a648")
	for side in [-1,1]:
		Props.box(bay,Vector3(0.10,0.02,5.6),Vector3(side*1.6,0.025,0),stripe)
	# Links neben der Glasscheibe, hinter der der Auftraggeber steht (vent_plan.gd panes).
	var counter := Props.pivot(building,Vector3(-6.1,0.095,-1.7))
	var title := Label3D.new()
	title.text = "WERKSTATT · SERVICE"
	title.font_size = 30
	title.pixel_size = 0.004
	counter.add_child(title)
	title.position = Vector3(0,2.4,0.17)
	Props.box(counter,Vector3(2.8,1.9,0.18),Vector3.UP*1.14,Props.material("#304750"))
	Props.box(counter,Vector3(2.5,1.55,0.02),Vector3(0,1.18,0.10),Props.material("#1d2c33"))
	var action := StringName("workshop_%s" % building.name)
	var control := Props.area(counter,Vector3(2.8,1.9,0.34),Vector3(0,1.14,0.10),action)
	_workshop_controls[action] = {"control":control,"bay":bay,"site":building}
	var offer := Label3D.new()
	offer.text = "Wagen in die Bucht stellen.\nUnser Mechaniker baut ein.\n\nREPARATUR  $%d\nTUNING STUFE 3  $%d\nTEILE AB  $%d" % [WORKSHOP_PRICES[&"repair"],WORKSHOP_PRICES[&"tune"],WORKSHOP_PRICES[&"fasteners"]]
	offer.font_size = 40
	offer.pixel_size = 0.0032
	offer.modulate = Color("#ffdf9c")
	offer.position = Vector3(0,1.20,0.12)
	offer.visibility_range_end = 25.0
	counter.add_child(offer)


func workshop_prompt(_action: StringName) -> String:
	return "Mit der Werkstatt sprechen"


func use_workshop(action: StringName) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player and _workshop_controls.has(action):
		world.open_workshop(player.gear,action)


## Wagen, der gerade in der Bucht dieser Werkstatt steht.
func workshop_car(action: StringName) -> Node3D:
	return _vehicle_in_bay(_workshop_controls[action].bay) if _workshop_controls.has(action) else null


## order: {service: repair, tune oder ein Teil, install: einbauen lassen, own: eigenes Teil, wheel: Rad}
func order_workshop(action: StringName, order: Dictionary) -> void:
	if order.get("own",false):
		var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
		if not player or not player.gear.reserve_vehicle_part(order.service):
			return
	if multiplayer.is_server():
		_workshop_purchase(multiplayer.get_unique_id(),action,order)
	else:
		_request_workshop.rpc_id(1,action,order)


@rpc("any_peer","call_remote","reliable")
func _request_workshop(action: StringName, order: Dictionary) -> void:
	if multiplayer.is_server():
		_workshop_purchase(multiplayer.get_remote_sender_id(),action,order)


func _vehicle_in_bay(bay: Node3D) -> Node3D:
	for candidate in get_tree().get_nodes_in_group("county_vehicle"):
		if candidate.is_in_group("player_helicopter") or candidate.is_in_group("two_wheeler") or candidate.is_in_group("player_tank"):
			continue
		var at: Vector3 = bay.to_local(candidate.global_position)
		if absf(at.x)<1.6 and absf(at.z)<2.7 and absf(at.y)<1.0 and candidate.driver_id==0 and absf(candidate.speed)<0.6 and not candidate.wrecked and (candidate.player_owned or candidate==world.field_site.car):
			return candidate
	return null


func workshop_cost(order: Dictionary) -> int:
	var level := Car.storage_target(StringName(str(order.get("service",""))))
	if level>0:
		return Storage.PRICES[clampi(level,2,Storage.TOP)] if str(order.service).begins_with("trunk") else Storage.CABIN_PRICES[clampi(level,2,Storage.TOP)]
	return LABOR if order.get("own",false) else int(WORKSHOP_PRICES.get(order.get("service",&""),0))


func _workshop_purchase(peer: int, action: StringName, order: Dictionary) -> void:
	var service := StringName(str(order.get("service","")))
	var own := bool(order.get("own",false)) and Parts.is_part(service)
	var error := _workshop_error(peer,action,service,own,bool(order.get("install",true)),int(order.get("wheel",-1)))
	if not error.is_empty():
		_workshop_feedback(peer,error)
		# Ein mitgegebenes eigenes Teil geht zurück.
		if own:
			_hand_over(peer,service,1)
		return
	var cost := workshop_cost({"service":service,"own":own})
	# Der Auftraggeber schweigt: Gleich spricht der Mechaniker in seiner Szene (workshop_service.gd).
	_merchant_says(peer,"deal")
	pay(peer,cost)
	if Parts.PARTS.has(service) and not own and not order.get("install",true):
		_hand_over(peer,service,1)
		return
	_workshop_feedback(peer,"Bezahlt: $%d" % cost)
	world.workshop.start(_workshop_controls[action].site,_vehicle_in_bay(_workshop_controls[action].bay),service,int(order.get("wheel",-1)),peer)


func _workshop_error(peer: int, action: StringName, service: StringName, own: bool, install: bool, wheel: int) -> String:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	var entry: Dictionary = _workshop_controls.get(action,{})
	if not player or entry.is_empty() or player.health<=0 or player.car_pose>0.03 or player.global_position.distance_to(entry.control.global_position)>4.5:
		return "Komm näher an die Tafel."
	if not own and not WORKSHOP_PRICES.has(service) and (Car.storage_target(service)<2 or Car.storage_target(service)>Storage.TOP):
		return "Das gibt es hier nicht."
	if own or install:
		var vehicle := _vehicle_in_bay(entry.bay)
		if not vehicle:
			return "Stell dein Auto zuerst in die markierte Bucht."
		if vehicle.in_service:
			return "Der Mechaniker arbeitet schon an dem Wagen."
		var reason: String = vehicle.workshop_error(service,wheel)
		if not reason.is_empty():
			return reason
	if account(peer).money<workshop_cost({"service":service,"own":own}):
		_merchant_says(peer,"broke")
		return "Nicht genug Geld."
	return ""


func purchase_display_car(peer: int, car: Node3D) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not multiplayer.is_server() or not player or player.health<=0 or player.car_pose>0.03 or not car.is_for_sale():
		return
	if player.global_position.distance_to(car.sale_control.global_position)>3.5:
		return
	var wallet := account(peer)
	var price: int = car.sale_price
	_merchant_says(peer,"broke" if wallet.money<price else "sale")
	if wallet.money<price:
		_workshop_feedback(peer,"Nicht genug Geld.")
		return
	var profile_id := str(player.appearance.get("id",""))
	if profile_id.is_empty() or not car.has_meta("fleet_record"):
		_workshop_feedback(peer,"Erstelle ein Profil, um Fahrzeuge zu kaufen.")
		return
	var id := str(car.get_meta("fleet_record"))
	var vehicles: Dictionary = wallet.get("vehicles",{}).duplicate(true)
	vehicles[id] = {"profile":profile_id,"name":str(car.sale_caption()).get_slice(" · ",0)}
	wallet.vehicles = vehicles
	car.complete_sale()
	wallet.money -= price
	_publish(peer,wallet)
	_workshop_feedback(peer,"Fahrzeug gekauft · $%d" % price)


## Host: Der Händler, vor dem dieser Spieler steht, sagt etwas dazu (nur auf dessen Bildschirm).
func _merchant_says(peer: int, mood: String) -> void:
	if peer==multiplayer.get_unique_id():
		_hear_merchant(mood)
	else:
		_hear_merchant.rpc_id(peer,mood)


@rpc("authority","call_remote","reliable")
func _hear_merchant(mood: String) -> void:
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player:
		Merchants.react(get_tree(),player.global_position,mood)


func _workshop_feedback(peer: int, message: String) -> void:
	if peer==multiplayer.get_unique_id():
		_show_workshop_feedback(message)
	else:
		_show_workshop_feedback.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _show_workshop_feedback(message: String) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.notice(message)


func _process(_delta: float) -> void:
	_move_dealers()


func _move_dealers() -> void:
	var epoch: int = world.clock.layout_epoch()
	if epoch!=_epoch:
		_epoch = epoch
		_routes.clear()
		for van in vans.values():
			var index: int = vans.keys().find(van.action)
			var next: Node3D = _garages[posmod(index+epoch,_garages.size())]
			if epoch==0:
				_park_van(van,next)
			else:
				var previous: Node3D = _garages[posmod(index+epoch-1,_garages.size())]
				_routes[van] = _delivery_route(previous,next)
				_routes[van].garage = next
	var travel_time: float = (world.clock.minutes-world.clock.START-epoch*2.0*world.clock.DAY)/world.clock.RATE
	for van in _routes.keys():
		var route: Dictionary = _routes[van]
		var distance := maxf(0.0,travel_time)*14.0
		if distance>=float(route.distance):
			_park_van(van,route.garage)
			_routes.erase(van)
			continue
		var points: PackedVector3Array = route.points
		var costs: PackedFloat32Array = route.costs
		var step := 1
		while step<costs.size()-1 and costs[step]<distance:
			step += 1
		var ratio := clampf((distance-costs[step-1])/maxf(0.01,costs[step]-costs[step-1]),0.0,1.0)
		var pos := points[step-1].lerp(points[step],ratio)
		var heading := points[step-1].direction_to(points[step])
		var yaw := atan2(-heading.x,-heading.z)
		if step<=2:
			yaw = lerp_angle(float(route.yaw),yaw+PI,clampf(distance*0.16,0,1))
		van.global_transform = Transform3D(Basis(Vector3.UP,yaw),pos)
		van.speed = 14.0


func _park_van(van: Node3D, garage: Node3D) -> void:
	van.global_transform = Transform3D(Basis(Vector3.UP,garage.global_rotation.y),garage.to_global(Vector3(5,0.31,13)))
	van.speed = 0.0


func _delivery_route(previous: Node3D, next: Node3D) -> Dictionary:
	var start := previous.to_global(Vector3(0,0.24,26))
	var finish := next.to_global(Vector3(0,0.24,26))
	var points := PackedVector3Array([previous.to_global(Vector3(5,0.31,13)),previous.to_global(Vector3(0,0.31,17)),start])
	var road: Array = world.population.roads.travel.route(Vector2(start.x,start.z),Vector2(finish.x,finish.z))
	for step in road:
		var at: Vector2 = step.at
		points.append(world.population._ground(at)+Vector3.UP*0.07)
	points.append_array(PackedVector3Array([finish,next.to_global(Vector3(0,0.31,17)),next.to_global(Vector3(5,0.31,13))]))
	var costs := PackedFloat32Array([0])
	var total := 0.0
	for index in range(1,points.size()):
		total += points[index-1].distance_to(points[index])
		costs.append(total)
	return {"points":points,"costs":costs,"distance":total,"yaw":previous.global_rotation.y}


func dealer_van(action: StringName) -> Node3D:
	if not String(action).begins_with("dealer_"):
		return null
	return vans.get(StringName(String(action).trim_prefix("dealer_")))


func account(peer: int) -> Dictionary:
	return accounts.get(peer,{"money":200,"xp":0})


func toss_coin(aim: Vector3) -> void:
	if multiplayer.is_server():
		_spend_coin(multiplayer.get_unique_id(),aim)
	else:
		_request_coin.rpc_id(1,aim)


@rpc("any_peer","call_remote","reliable")
func _request_coin(aim: Vector3) -> void:
	if multiplayer.is_server():
		_spend_coin(multiplayer.get_remote_sender_id(),aim)


func _spend_coin(peer: int, aim: Vector3) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	var wallet := account(peer)
	if not player or player.health<=0 or player.car_pose>=0.03 or not aim.is_finite() or aim.length_squared()<0.5 or wallet.money<1:
		return
	wallet.money -= 1
	_publish(peer,wallet)
	world.field_site.toss_coin(player,aim)


func level(peer: int) -> int:
	return int(account(peer).xp)/120


const LEVELS := {&"flare_pistol":3,&"pdw":5,&"vector_smg":7,&"sawed_shotgun":4,&"drum_shotgun":11,&"silent_rifle":10,&"anti_rifle":16,&"burst_carbine":8,&"minigun":20,&"crossbow":6}


func weapon_level(item: StringName) -> int:
	if not Catalog.WEAPONS.has(item):
		return 0
	if Catalog.COLLECTORS.has(item):
		return 0
	if LEVELS.has(item):
		return LEVELS[item]
	if item==&"light_mg":
		return 8
	if item==&"glock_auto":
		return 4
	if item==&"deagle":
		return 5
	if item==&"heavy_mg":
		return 12
	if item==&"flamethrower":
		return 14
	if item==&"rocket_launcher":
		return 18
	return mini(6,floori(Catalog.WEAPONS.keys().find(item)/3.0))


## Verbandszeug gibt es bei County Guns und per Handy.
const MEDICINE := {&"bandage":60,&"first_aid":260}


func price(item: StringName) -> int:
	if MEDICINE.has(item):
		return MEDICINE[item]
	if item==&"rocket_launcher":
		return 14000
	if item==&"flamethrower":
		return 6500
	if item==&"minigun":
		return 16000
	if item==&"anti_rifle":
		return 9500
	if item==&"ammo_flare":
		return 90
	if item==&"ammo_arrow":
		return 60
	if item==&"piercer":
		return 950
	if item==&"ammo_rocket":
		return 700
	if item==&"gas_cartridge":
		return 240
	if Catalog.AMMO.has(item):
		return stock_quantity(item) * 3
	if item==&"suppressor":
		# Damit bleibt auch das Aufschießen von Schlössern unbemerkt (county_locks.gd).
		return 2400
	if Catalog.PARTS.has(item):
		return 180
	if Catalog.COLLECTORS.has(item):
		return COLLECTOR_PRICE
	if Catalog.THROWN.has(item):
		return Catalog.THROWN[item][1]
	return 110+135*weapon_level(item)


func medicine_price(item: StringName) -> int:
	const Stims := preload("res://stims.gd")
	return int(Stims.STIMS[item][1]) if Stims.STIMS.has(item) else int(MEDICINE.get(item,0))


## Verbandszeug und Stims am Empfang des Krankenhauses.
func buy_medicine(item: StringName) -> void:
	if multiplayer.is_server():
		_sell_medicine(multiplayer.get_unique_id(),item)
	else:
		_request_medicine.rpc_id(1,item)


@rpc("any_peer","call_remote","reliable")
func _request_medicine(item: StringName) -> void:
	if multiplayer.is_server():
		_sell_medicine(multiplayer.get_remote_sender_id(),item)


func in_hospital(player: Node3D) -> bool:
	var clinic: Node3D = world.population._destinations.get("hospital")
	return is_instance_valid(clinic) and clinic.inside_footprint(player.global_position,1.0)


func _sell_medicine(peer: int, item: StringName) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not player or player.health<=0 or medicine_price(item)<=0 or not in_hospital(player) or not pay(peer,medicine_price(item)):
		return
	_hand_over(peer,item,1)


## Darf man diese Waffe überhaupt kaufen? Benutzen darf man jede, die man findet.
func may_buy(peer: int, item: StringName) -> bool:
	return level(peer)>=weapon_level(item)


func _in_gun_store(player: Node3D) -> bool:
	if gun_store:
		return gun_store.inside_footprint(player.global_position,0.5) and absf(gun_store.to_local(player.global_position).y)<4.0
	return player.global_position.distance_to(shop.global_position)<4.2


## Ohne Verkäufer kein Geschäft.
func keeper_alive() -> bool:
	if not gun_store:
		return true
	var id := "Staff_%s_00_00" % gun_store.name
	var actor: Node = world.security._staff.get(id)
	if is_instance_valid(actor):
		return actor.health>0
	return int(world.population._actor_states.get(NodePath(id),{}).get("health",100))>0


## Wer im Waffenladen bedient, und ein Spruch von ihm.
func keeper_quote() -> String:
	var actor: Node = world.security._staff.get("Staff_%s_00_00" % gun_store.name) if gun_store else null
	return Merchants.line(actor.profile.get("merchant",&""),"greet") if is_instance_valid(actor) else ""


## Bezahlen (nur Host). false = zu wenig Geld.
func pay(peer: int, amount: int) -> bool:
	var wallet := account(peer)
	if wallet.money<amount:
		return false
	wallet.money -= amount
	_publish(peer,wallet)
	return true


## Geld zurück, ohne Meldung (nur Host).
func refund(peer: int, amount: int) -> void:
	var wallet := account(peer)
	wallet.money += amount
	_publish(peer,wallet)


## Kostenlos aus dem Rettungshubschrauber (Host).
func treat(player: CharacterBody3D) -> void:
	var peer := player.get_multiplayer_authority()
	if peer==multiplayer.get_unique_id():
		_hospital_done()
	else:
		_hospital_done.rpc_id(peer)


## Behandlung im Krankenhaus: Der Spieler nennt seine Verletzungen, der Host kassiert, danach ist alles heil.
func hospital_treat() -> void:
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player:
		return
	var cost := hospital_price(player)
	if cost<=0:
		player.gear.notice("„Dir fehlt nichts. Der Nächste, bitte.“")
	elif int(account(multiplayer.get_unique_id()).money)<cost:
		player.gear.notice("Die Behandlung kostet $%d. So viel hast du nicht." % cost)
	elif multiplayer.is_server():
		_hospital_pay(multiplayer.get_unique_id(),cost)
	else:
		_request_hospital.rpc_id(1,cost)


func hospital_price(player: Node3D) -> int:
	return preload("res://county_hospital.gd").price(player.health,player.broken.size(),player.lost_arm)


@rpc("any_peer","call_remote","reliable")
func _request_hospital(cost: int) -> void:
	if multiplayer.is_server():
		_hospital_pay(multiplayer.get_remote_sender_id(),cost)


func _hospital_pay(peer: int, cost: int) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not world.in_game or not player or player.health<=0 or not pay(peer,clampi(cost,40,900)):
		return
	if peer==multiplayer.get_unique_id():
		_hospital_done()
	else:
		_hospital_done.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _hospital_done() -> void:
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.health>0:
		player.treat(&"first_aid")
		player.gear._play_sound(&"cloth")


## Waffe lackieren: Der Host rechnet ab, die Farben gehören zur Waffe im Inventar des Spielers.
func paint_gun(id: StringName, paint: Dictionary) -> void:
	if multiplayer.is_server():
		_paint_gun(multiplayer.get_unique_id(),id,paint)
	else:
		_request_gun_paint.rpc_id(1,id,paint)


@rpc("any_peer","call_remote","reliable")
func _request_gun_paint(id: StringName, paint: Dictionary) -> void:
	if multiplayer.is_server():
		_paint_gun(multiplayer.get_remote_sender_id(),id,paint)


func _paint_gun(peer: int, id: StringName, paint: Dictionary) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	if not player or player.health<=0 or not Catalog.WEAPONS.has(id) or not _in_gun_store(player):
		return
	_merchant_says(peer,"broke" if account(peer).money<GUN_PAINT else "sale")
	if not pay(peer,GUN_PAINT):
		_workshop_feedback(peer,"Nicht genug Geld. Die Lackierung kostet $%d." % GUN_PAINT)
		return
	var clean := preload("res://paint_kit.gd").clean(paint,512)
	if peer==multiplayer.get_unique_id():
		_gun_painted(id,clean)
	else:
		_gun_painted.rpc_id(peer,id,clean)
	_workshop_feedback(peer,"Waffe lackiert · $%d" % GUN_PAINT)


@rpc("authority","call_remote","reliable")
func _gun_painted(id: StringName, paint: Dictionary) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	if player:
		player.gear.paint_weapon(id,paint)


func stock_quantity(item: StringName) -> int:
	return Catalog.AMMO[item][1] if Catalog.AMMO.has(item) else 1


func purchase(item: StringName) -> void:
	if Catalog.COLLECTORS.has(item) and not preload("res://encyclopedia.gd").found(item):
		return
	if multiplayer.is_server():
		_buy(multiplayer.get_unique_id(),item)
	else:
		_request_buy.rpc_id(1,item)


@rpc("any_peer","call_remote","reliable")
func _request_buy(item: StringName) -> void:
	if multiplayer.is_server():
		_buy(multiplayer.get_remote_sender_id(),item)


func _buy(peer: int, item: StringName) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	var stocked := Catalog.WEAPONS.has(item) or Catalog.PARTS.has(item) or Catalog.AMMO.has(item) or Catalog.THROWN.has(item) or MEDICINE.has(item)
	if not player or player.health <= 0 or not stocked or item in Catalog.UNSOLD or not _in_gun_store(player) or not keeper_alive():
		return
	var wallet := account(peer)
	if level(peer)>=weapon_level(item):
		_merchant_says(peer,"broke" if wallet.money<price(item) else "sale")
	if wallet.money<price(item) or level(peer)<weapon_level(item):
		return
	wallet.money -= price(item)
	_publish(peer,wallet)
	_hand_over(peer,item,stock_quantity(item))


## Gekauftes kommt ins Inventar. Was nicht hineinpasst, legt der Host auf den Tresen oder die Werkbank.
func _hand_over(peer: int, item: StringName, quantity: int) -> void:
	if not _owed.has(peer):
		_owed[peer] = {}
	_owed[peer][item] = quantity+int(_owed[peer].get(item,0))
	if peer==multiplayer.get_unique_id():
		_receive_goods(item,quantity)
	else:
		_receive_goods.rpc_id(peer,item,quantity)


@rpc("authority","call_remote","reliable")
func _receive_goods(item: StringName, quantity: int) -> void:
	var player: CharacterBody3D = world.field_site._pickup_player(multiplayer.get_unique_id())
	var kept: int = player.gear.receive_stack(item,quantity,{}) if player else 0
	var title := str(Catalog.item(item).name)
	if player and kept>0 and item==_wear_next:
		player.gear.wear(item)
		_wear_next = &""
	if player:
		var owned: bool = kept==0 and Catalog.WEAPONS.has(item) and player.gear.inventory.count(item)>0
		player.gear.notice("%s · im Inventar" % title if kept==quantity else "%s liegt vor dir · %s" % [title,"hast du schon dabei" if owned else "kein Platz im Inventar"])
	if multiplayer.is_server():
		_settle_goods(multiplayer.get_unique_id(),item,quantity,quantity-kept)
	else:
		_return_goods.rpc_id(1,item,quantity,quantity-kept)


@rpc("any_peer","call_remote","reliable")
func _return_goods(item: StringName, quantity: int, rest: int) -> void:
	if multiplayer.is_server():
		_settle_goods(multiplayer.get_remote_sender_id(),item,quantity,rest)


func _settle_goods(peer: int, item: StringName, quantity: int, rest: int) -> void:
	var open: Dictionary = _owed.get(peer,{})
	if int(open.get(item,0))<=0 or quantity<=0:
		return
	quantity = mini(quantity,int(open[item]))
	open[item] = int(open[item])-quantity
	rest = clampi(rest,0,quantity)
	if rest==0:
		return
	var player: CharacterBody3D = world.field_site._pickup_player(peer)
	_laid_out = (_laid_out+1)%5
	var at: Vector3 = shop.to_global(Vector3(-0.95+_laid_out*0.38,1.30,0.16))
	if player and gun_store:
		var bench: Vector3 = shop.to_global(Vector3(5.75+_laid_out*0.20,1.18,-1.98))
		if player.global_position.distance_squared_to(bench)<player.global_position.distance_squared_to(at):
			at = bench
	if player and not _in_gun_store(player):
		at = player.global_position-Vector3.UP*0.32-player.global_basis.z*0.75
	world.field_site.spawn_collectible(item,rest,{},at)


static func loot_value(item: StringName) -> int:
	var spec := Catalog.item(item)
	return spec.get("value",12+int(spec.get("rarity",0))*8)


func quote(van: Node3D, peer: int) -> Dictionary:
	var total := {"money":0,"xp":0,"gross":0,"count":0,"fee":0,"rows":[],"unlocks":[]}
	for entry in van.trunk.inventory.slots:
		if int(entry.get("seller",0))!=peer:
			continue
		var token: Dictionary = entry.get("provenance",{})
		if not token.is_empty() and sold.has(token.id):
			continue
		var amount: int = entry.quantity
		if Wardrobe.PATTERNS.has(entry.item):
			var unlocked: StringName = Wardrobe.PATTERNS[entry.item]
			if not unlocked in total.unlocks:
				total.unlocks.append(unlocked)
			total.rows.append({"name":Wardrobe.item(unlocked).name+" (Katalog)","count":amount,"gross":0})
			total.count += amount
			continue
		var rarity: int = Catalog.item(entry.item).rarity
		var gross := 0
		var fee: float = van.tax
		if not token.is_empty():
			gross = loot_value(entry.item)*amount
			var distance: float = van.global_position.distance_to(token.at)
			fee = maxf(0.045,van.tax-distance/6500.0)
			total.xp += roundi(15+rarity*8+float(token.difficulty)*7.0)
		elif Catalog.WEAPONS.has(entry.item):
			gross = (COLLECTOR_RESALE if Catalog.COLLECTORS.has(entry.item) else roundi(price(entry.item)*0.55))*amount
		elif Catalog.AMMO.has(entry.item):
			gross = amount*2
		else:
			gross = loot_value(entry.item)*amount
		var net := maxi(1,roundi(gross*(1.0-fee)))
		total.gross += gross
		total.money += net
		total.fee += gross-net
		total.rows.append({"name":Catalog.item(entry.item).name,"count":amount,"gross":gross})
		total.count += amount
	return total


func deal(action: StringName) -> void:
	var van: Node3D = vans.get(action)
	if not van:
		return
	if van.handing_over_payment():
		if world.field_menu.visible:
			world.field_menu._error.text = "Der Händler ist gleich wieder bereit."
		return
	if multiplayer.is_server():
		_sell(multiplayer.get_unique_id(),action)
	else:
		_request_deal.rpc_id(1,action)


@rpc("any_peer","call_remote","reliable")
func _request_deal(action: StringName) -> void:
	if multiplayer.is_server():
		_sell(multiplayer.get_remote_sender_id(),action)


func _sell(peer: int, action: StringName) -> void:
	var van: Node3D = vans.get(action)
	if not van or van.handing_over_payment() or not van.at_driver_window(world.field_site._pickup_player(peer)):
		return
	var offer := quote(van,peer)
	if offer.count==0:
		return
	for index in range(van.trunk.inventory.slots.size()-1,-1,-1):
		var slot: Dictionary = van.trunk.inventory.slots[index]
		if slot.get("seller")==peer:
			var token: Dictionary = slot.get("provenance",{})
			if not token.is_empty():
				sold[token.id] = true
			van.trunk.inventory.slots.remove_at(index)
	var wallet := account(peer)
	wallet.money += offer.money
	_merchant_says(peer,"sale")
	wallet.xp += offer.xp
	var unlocked: Array = wallet.get("wardrobe",[])
	var fresh := []
	for id in offer.unlocks:
		if not id in unlocked:
			unlocked.append(id)
			fresh.append(id)
	offer.fresh = fresh
	wallet.wardrobe = unlocked
	_publish(peer,wallet)
	van.trunk._publish()
	_complete_sale(peer,action,offer)
	if not multiplayer.get_peers().is_empty():
		_complete_sale.rpc(peer,action,offer)


@rpc("authority","call_remote","reliable")
func _complete_sale(peer: int, action: StringName, receipt: Dictionary) -> void:
	var van: Node3D = vans.get(action)
	if not van:
		return
	van.close_after_sale()
	if peer==multiplayer.get_unique_id():
		world.field_menu.complete_trade(van,receipt)
		for id: StringName in receipt.get("fresh",[]):
			preload("res://unlock_popup.gd").show_unlock(self,id,"Im Katalog freigeschaltet · ab jetzt im Kleidungsladen")


## Belohnung mit Meldung (Host): Geld, Erfahrung und wofür.
func reward(peer: int, money: int, xp: int, reason: String) -> void:
	if not multiplayer.is_server() or peer<=0:
		return
	var wallet := account(peer)
	wallet.money += money
	wallet.xp += xp
	_publish(peer,wallet)
	_workshop_feedback(peer,"%s · +$%d · +%d XP" % [reason,money,xp])


func _publish(peer: int, wallet: Dictionary) -> void:
	_set_account(peer,wallet)
	if peer!=multiplayer.get_unique_id() and not multiplayer.get_peers().is_empty():
		_set_account.rpc_id(peer,peer,wallet)


@rpc("authority","call_remote","reliable")
func _set_account(peer: int, wallet: Dictionary) -> void:
	accounts[peer] = wallet
	if peer==multiplayer.get_unique_id():
		var player: CharacterBody3D = world.field_site._pickup_player(peer)
		if player and player.hud:
			player.hud.county_money = wallet.money
			player.hud.county_xp = int(wallet.xp)
			player.hud.queue_redraw()
		if world.field_menu.visible and world.field_menu._gun_shop:
			world.field_menu._populate()


func _add_shady_dealer(action: StringName, pose: Transform3D, manual: bool) -> ShadyDealer:
	var vendor := ShadyDealer.new()
	vendor.name = action
	add_child(vendor)
	vendor.global_transform = pose
	vendor.setup(world,action,manual)
	shady_dealers[action] = vendor
	return vendor


func cheat_spawn_dealer(peer: int) -> String:
	if not multiplayer.is_server():
		return "Spawnen ist nur über den Host möglich."
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03:
		return "Zum Spawnen außerhalb eines Fahrzeugs stehen."
	if shady_dealers.size()>MAX_MANUAL_DEALERS:
		return "Alle Händlerplätze sind belegt."
	var pose: Transform3D = world.population._cheat_npc_pose(player)
	if not pose.origin.is_finite():
		return "Kein freier Platz für den Händler."
	_spawn_mobile_dealer(pose)
	return "Schwarzmarkthändler gespawnt."


func _spawn_mobile_dealer(pose: Transform3D, caller := 0) -> ShadyDealer:
	_dealer_serial += 1
	var action := StringName("shady_dealer_%d" % _dealer_serial)
	var vendor := _add_shady_dealer(action,pose,true)
	vendor.start_manual()
	if caller>0:
		_dealer_calls[caller] = vendor
		vendor.approach_caller(caller)
	if not multiplayer.get_peers().is_empty():
		_receive_shady_dealer.rpc(action,pose,vendor.offers,false,vendor.style,vendor.approaching)
	return vendor


func dealer_available() -> bool:
	return ShadyDealer.in_business_hours(world.clock.minutes)


func call_shady_dealer() -> void:
	if multiplayer.is_server():
		_call_shady_dealer(multiplayer.get_unique_id())
	else:
		_request_shady_call.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_shady_call() -> void:
	if multiplayer.is_server():
		_call_shady_dealer(multiplayer.get_remote_sender_id())


func _call_shady_dealer(peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0:
		return
	if not dealer_available():
		dealer_call_feedback(peer,"Erreichbar von 22:00 bis 05:00 Uhr.")
		return
	var current: ShadyDealer = _dealer_calls.get(peer)
	if is_instance_valid(current) and current.hours_open and not current.robbed:
		dealer_call_feedback(peer,"Der Händler ist schon unterwegs." if current.approaching else "Der Händler ist bereits in der Nähe.")
		return
	if shady_dealers.size()>MAX_MANUAL_DEALERS:
		dealer_call_feedback(peer,"Der Händler hat gerade keine Zeit.")
		return
	var meet := dealer_meeting_point(player)
	var spawn := _outdoor_dealer_spawn(player,meet)
	if not spawn.origin.is_finite():
		dealer_call_feedback(peer,"Kein Treffpunkt in der Nähe. Versuch es von einem anderen Standort.")
		return
	_spawn_mobile_dealer(spawn,peer)
	dealer_call_feedback(peer,"Der Händler ist unterwegs.")


func dealer_meeting_point(player: CharacterBody3D) -> Vector3:
	var at := player.global_position
	var site: Node3D = world.city.nearest_building(at,1.0)
	if is_instance_valid(site) and site.inside_footprint(at,0.25):
		return site.to_global(Vector3(0,0.15,site.footprint.y*0.5+3.0))
	return world.population._walk_surface(at-Vector3.UP*0.80)


func _outdoor_dealer_spawn(player: CharacterBody3D, meet: Vector3) -> Transform3D:
	var away: Vector3 = -player.view_direction().slide(Vector3.UP).normalized()
	if away.is_zero_approx():
		away = player.global_basis.z.slide(Vector3.UP).normalized()
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.height = 1.68
	shape.radius = 0.32
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = shape
	clearance.collision_mask = 1|ShadyDealer.Citizen.ACTOR_LAYER
	for distance in [18.0,26.0,37.0,51.0,66.0]:
		for angle in [0.0,0.46,-0.46,0.92,-0.92,1.42,-1.42,2.1,-2.1,PI]:
			var sample: Vector3 = meet+away.rotated(Vector3.UP,angle)*distance
			var ground: Vector3 = world.population._ground(Vector2(sample.x,sample.z))
			var surface := space.intersect_ray(PhysicsRayQueryParameters3D.create(ground+Vector3.UP*1.35,ground-Vector3.UP*0.65,1))
			if surface.is_empty() or surface.normal.y<0.7 or not surface.collider is StaticBody3D or absf(surface.position.y-ground.y)>0.42:
				continue
			var at: Vector3 = surface.position+Vector3.UP*0.045
			var site: Node3D = world.city.nearest_building(at,2.5)
			if site and site.inside_footprint(at,0.75):
				continue
			if ShadyDealer.point_observed(world,at+Vector3.UP*1.10):
				continue
			clearance.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*0.84)
			if not space.intersect_shape(clearance,1).is_empty():
				continue
			var path := PhysicsRayQueryParameters3D.create(at+Vector3.UP,meet+Vector3.UP,1)
			if not space.intersect_ray(path).is_empty():
				continue
			var heading := at.direction_to(meet).slide(Vector3.UP).normalized()
			return Transform3D(Basis.looking_at(heading),at)
	return Transform3D(Basis.IDENTITY,Vector3.INF)


func dealer_call_feedback(peer: int, message: String) -> void:
	if peer==multiplayer.get_unique_id():
		_dealer_call_result(message)
	else:
		_dealer_call_result.rpc_id(peer,message)


@rpc("authority","call_remote","reliable")
func _dealer_call_result(message: String) -> void:
	world.phone.show_call_status(message)


@rpc("authority","call_remote","reliable")
func _receive_shady_dealer(action: StringName, pose: Transform3D, prices: Dictionary, pursued: bool, appearance: int, approaching := false) -> void:
	var vendor := _add_shady_dealer(action,pose,true)
	vendor._set_presence(true,prices,true,appearance)
	vendor._set_pursued(pursued)
	vendor._set_approaching(approaching)


@rpc("authority","call_remote","reliable")
func remove_shady_dealer(action: StringName) -> void:
	if action==&"shady_dealer":
		return
	var vendor: ShadyDealer = shady_dealers.get(action)
	if not is_instance_valid(vendor):
		return
	shady_dealers.erase(action)
	for peer in _dealer_calls.keys():
		if _dealer_calls[peer]==vendor:
			_dealer_calls.erase(peer)
	if world.field_menu.shady==vendor:
		world._show_panel(null)
	vendor.queue_free()


func reset_session() -> void:
	for action in shady_dealers.keys():
		remove_shady_dealer(action)
	shady.reset()
	accounts.clear()
	sold.clear()
	for van in vans.values():
		van.reset_payment()
		van.trunk.inventory.slots.clear()
		van.trunk.revision = 0


func sync_peer(peer: int) -> void:
	shady.sync_peer(peer)
	for action in shady_dealers:
		var vendor: ShadyDealer = shady_dealers[action]
		if vendor.manual and vendor.hours_open:
			_receive_shady_dealer.rpc_id(peer,action,vendor.actor.global_transform,vendor.offers,vendor.pursued,vendor.style,vendor.approaching)
			if vendor.robbed:
				vendor._set_robbed.rpc_id(peer)
				if vendor._escaping:
					vendor._begin_robbery_escape.rpc_id(peer)
	_set_account.rpc_id(peer,peer,account(peer))
	for van in vans.values():
		van.trunk.snapshot.rpc_id(peer,van.trunk.inventory.slots,van.trunk.revision)
