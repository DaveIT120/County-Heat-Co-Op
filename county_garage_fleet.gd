extends Node3D

const Sedan := preload("res://citizen_car.gd")
const Car := preload("res://field_car.gd")
const Helicopter := preload("res://field_helicopter.gd")
const Fighter := preload("res://field_fighter.gd")
const FIGHTER_SEED := -2
const Tank := preload("res://field_tank.gd")
const TANK_SEED := -31
const Bike := preload("res://field_bike.gd")
const MOTORBIKE_SEED := -3
const BICYCLE_SEED := -4
const Space := preload("res://vehicle_spawn_space.gd")
const CAR_LIMIT := 16
const LOAD_DISTANCE := 92.0
const UNLOAD_DISTANCE := 128.0
const Kits := preload("res://aircraft_kits.gd")
const HELICOPTERS := {"helicopter":"civil","military_helicopter":"military","ambulance_helicopter":"medical","news_helicopter":"news","fire_helicopter":"fire"}
const SPAWN_MODELS := {"sedan":0,"sportscar":1,"offroad":2,"van":3,"pickup":4,"rambo":5,"bigvan":9,
	"hatchback":6,"wagon":7,"muscle":8,"taxi":Sedan.TAXI_SEED,"ambulance":Sedan.AMBULANCE_SEED,"fire_engine":Sedan.FIRE_SEED,
	"tank":TANK_SEED,"helicopter":-21,"military_helicopter":-22,"ambulance_helicopter":-23,"news_helicopter":-24,"fire_helicopter":-25,"fighterjet":FIGHTER_SEED,"motorbike":MOTORBIKE_SEED,"bicycle":BICYCLE_SEED,"military_jeep":Sedan.ARMY_JEEP_SEED,"military_truck":Sedan.ARMY_TRUCK_SEED}
var _cheat_serial := 0

var world: Node3D
var _records := {}
var _spawner: MultiplayerSpawner


func setup(host: Node3D, homes: Array[Dictionary]) -> void:
	world = host
	var vehicles := Node3D.new()
	vehicles.name = "Vehicles"
	add_child(vehicles)
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "GarageSpawner"
	_spawner.spawn_path = NodePath("../Vehicles")
	_spawner.spawn_limit = CAR_LIMIT
	_spawner.spawn_function = _make_vehicle
	add_child(_spawner)
	for record in homes:
		var home: Node3D = record.home
		if is_instance_valid(home.garage_bay):
			_register(String(home.name),home.garage_bay.global_transform,int(home.profile.seed),home)
	for site in world.city.get_children():
		if site.has_method("public_car_bays"):
			var bays: Array = site.public_car_bays()
			for i in bays.size():
				var id := "%s_Bay%d" % [site.name,i]
				var dealership: bool = site.get_meta("kind","")=="dealer"
				var seed_value := hash(String(site.name))+i
				if dealership and i==2:
					seed_value += posmod(SPAWN_MODELS.bigvan-seed_value,12)
				var pose: Transform3D = bays[i]
				if Sedan.civilian_variant(seed_value)=="bigvan" and site.has_method("parking_contains") and site.parking_contains(pose.origin):
					pose = pose.translated_local(Vector3.FORWARD*0.60)
				_register(id,pose,seed_value,null,dealership)
				if site.has_meta("stash_tier"):
					_records[id].stash_site = site
	# Rettungswagen vor dem Krankenhaus
	for site: Node3D in world.city.buildings:
		if site.get_meta("kind","")=="hospital":
			var bays: Array = preload("res://county_hospital.gd").BAYS
			for i in bays.size():
				_register("%s_Bay%d" % [site.name,i],site.global_transform*Transform3D(Basis(Vector3.UP,PI),bays[i]),Sedan.AMBULANCE_SEED,null)
		elif site.get_meta("kind","")=="firehouse":
			_register("%s_Bay0" % site.name,site.global_transform*Transform3D(Basis(Vector3.UP,PI),preload("res://fire_station.gd").BAY),Sedan.FIRE_SEED,null)
	_park_two_wheelers()


## An Hauswänden der Altstadt lehnen Fahrräder, seltener ein Motorrad. Auf allen Rechnern dieselben.
func _park_two_wheelers() -> void:
	var infill: Node3D = world.city.get("infill")
	if not infill:
		return
	for i in range(11,infill.spots.size(),23):
		var spot: Array = infill.spots[i]
		if float(spot[3])<2.4:
			continue
		var turn := float(spot[2])
		var out := Vector2(sin(turn),cos(turn))
		var flat := Vector2(float(spot[0]),float(spot[1]))+out*0.55
		var motor := absi(hash([i,"zweirad"]))%4==0
		var pose := Transform3D(Basis(Vector3.UP,turn+PI*0.5),world.population._ground(flat+out*(0.35 if motor else 0.0)))
		_register("Zweirad_%d" % i,pose,MOTORBIKE_SEED if motor else BICYCLE_SEED,null)


func _register(id: String, pose: Transform3D, seed_value: int, home: Node3D, dealership := false) -> void:
	_records[id] = {"id":id,"home":home,"initial":pose,"pose":pose,"seed":seed_value,"car":null,"state":{},
		"dealership":dealership,"large":Sedan.civilian_variant(seed_value)=="bigvan"}


func _make_vehicle(data: Dictionary) -> Node:
	var plan: int = data.get("cheat_seed",data.get("own_seed",0))
	var fighter: bool = data.has("cheat_seed") and plan==FIGHTER_SEED
	var aircraft: bool = fighter or Kits.SEEDS.has(plan)
	var tank: bool = plan==TANK_SEED
	if data.has("own_seed") and not _records.has(data.home):
		_register(data.home,data.pose,data.own_seed,null)
		_records[data.home].own_seed = data.own_seed
	if data.has("cheat_seed"):
		_register(data.home,data.pose,data.cheat_seed,null)
		_records[data.home].cheat_id = data.home
	var record: Dictionary = _records[data.home]
	var bike: bool = int(record.seed) in [MOTORBIKE_SEED,BICYCLE_SEED]
	var car: Car = Tank.new() if tank else Fighter.new() if fighter else Helicopter.new() if aircraft else Bike.new() if bike else Sedan.new()
	if bike:
		car.pedal = int(record.seed)==BICYCLE_SEED
	elif aircraft and not fighter:
		car.role = Kits.SEEDS[plan]
	elif not aircraft and not tank:
		car.civilian_style = Sedan.civilian_variant(record.seed)
	car.name = ("Tank_" if tank else "Fighter_" if fighter else "Helicopter_" if aircraft else "Bike_" if bike else "Sedan_")+data.home
	car.set_meta("fleet_record",data.home)
	if record.has("stash_site"):
		car.set_meta("stash_site",record.stash_site)
	car.transform = data.pose
	car.ready.connect(_finish_spawn.bind(car,record,data.state))
	car.tree_exiting.connect(_clear_vehicle.bind(car,record))
	return car


func _finish_spawn(car: Car, record: Dictionary, state: Dictionary) -> void:
	record.car = car
	if record.home:
		record.home.parked_car = car
	car._initial_transform = record.initial
	if car is Sedan:
		car.build(record.seed)
	restore_state(car,state)
	if record.has("cheat_id"):
		car.player_owned = true
		car.traffic_mode = false
	if record.dealership:
		car.setup_sale()


func restore_state(car: Node3D,state: Dictionary) -> void:
	if state.is_empty():
		return
	car._receive_condition(state.condition,state.fuel,false,state.tires,state.tire_parts,state.parts,state.burning,state.wrecked,false,state.get("paint",Color.TRANSPARENT),state.get("paint_job"),state.get("mods"),state.get("room",Vector2i.ONE))
	if car.glass:
		car.glass.set_hurt(state.get("glass",Vector4.ZERO))
	# Körper aus einem alten Spielstand gibt es nicht mehr.
	car.trunk.snapshot(state.trunk.filter(func(slot): return not slot.has("body") or world.bodies._bodies.has(slot.body)),state.trunk_revision)
	car.glovebox.snapshot(state.glovebox,state.glovebox_revision)
	car.needs_hotwire = state.get("hotwire",false)
	car.player_owned = state.owned
	car.traffic_mode = not car.player_owned


func _clear_vehicle(car: Car, record: Dictionary) -> void:
	if record.car==car:
		record.car = null
	if is_instance_valid(record.home) and record.home.parked_car==car:
		record.home.parked_car = null
	if record.has("cheat_id"):
		_records.erase(record.cheat_id)


func vacate_home(id: String) -> void:
	var record: Dictionary = _records.get(id,{})
	if record.is_empty():
		return
	var car: Car = record.car
	if is_instance_valid(car) and not car.player_owned and car.driver_id==0 and not car.has_passengers():
		_retire(record,car)


func update(visitors: PackedVector3Array, actors: Dictionary, projected := {}) -> void:
	if not multiplayer.is_server():
		return
	var protected := {}
	for resident: Dictionary in actors.values():
		for key in ["car","parked"]:
			if is_instance_valid(resident.get(key)):
				protected[resident[key]] = true
	var occupied := 0
	var nearby := []
	var optional := []
	for id in _records.keys():
		var record: Dictionary = _records[id]
		var car: Car = record.car
		var occupied_home: bool = is_instance_valid(record.home) and record.home.get_meta("private_property",false)
		if occupied_home and (not is_instance_valid(car) or not car.player_owned and car.driver_id==0 and not car.has_passengers()):
			if is_instance_valid(car):
				_retire(record,car)
			continue
		if not is_instance_valid(car) and projected.has(id) and not record.state.get("owned",false) and not record.state.get("wrecked",false):
			record.pose = projected[id]
		var pose: Transform3D = car.global_transform if is_instance_valid(car) else record.pose
		var distance := INF
		for visitor in visitors:
			distance = minf(distance,visitor.distance_squared_to(pose.origin))
		var priority := distance * 0.25 if record.dealership and not record.state.get("owned",false) and (not is_instance_valid(car) or not car.player_owned) else distance
		if is_instance_valid(car):
			if car.despawned:
				_retire(record,car)
				continue
			if car.wrecked:
				occupied += 1
				continue
			if car.driver_id != 0 or car.has_passengers() or car.burning or protected.has(car) or distance < UNLOAD_DISTANCE*UNLOAD_DISTANCE:
				occupied += 1
				if car.driver_id == 0 and not car.has_passengers() and not car.burning and not protected.has(car):
					optional.append([priority,record,car])
				continue
			_retire(record,car)
			if record.has("cheat_id"):
				continue
		if distance < LOAD_DISTANCE*LOAD_DISTANCE and not record.state.get("wrecked",false):
			nearby.append([priority,id])
	nearby.sort_custom(func(a,b): return a[0]<b[0])
	optional.sort_custom(func(a,b): return a[0]<b[0])
	for candidate in nearby:
		if occupied >= CAR_LIMIT and (optional.is_empty() or float(candidate[0])*1.5 >= float(optional.back()[0])):
			break
		var id: String = candidate[1]
		var record: Dictionary = _records[id]
		if not (Space.slim_at(self,record.pose,world.players) if int(record.seed) in [MOTORBIKE_SEED,BICYCLE_SEED] else Space.clear_at(self,record.pose,world.players,null,record.large)):
			continue
		if occupied >= CAR_LIMIT:
			var distant: Array = optional.pop_back()
			_retire(distant[1],distant[2])
			occupied -= 1
		var data := {"home":id,"pose":record.pose,"state":record.state}
		_spawn_vehicle(data)
		occupied += 1


func _spawn_vehicle(data: Dictionary) -> Node:
	if _records.get(data.home,{}).has("own_seed"):
		data.own_seed = _records[data.home].own_seed
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		var car := _make_vehicle(data)
		$Vehicles.add_child(car)
		return car
	return _spawner.spawn(data)


@rpc("any_peer","call_remote","reliable")
func request_cheat_spawn(model: String) -> void:
	if multiplayer.is_server():
		var peer := multiplayer.get_remote_sender_id()
		_cheat_spawn_feedback.rpc_id(peer,model,cheat_spawn(peer,model))


@rpc("authority","call_remote","reliable")
func _cheat_spawn_feedback(model: String, result: String) -> void:
	world.chat.record_result("/spawn "+model,result)


func cheat_spawn(peer: int, model: String) -> String:
	if not multiplayer.is_server():
		return "Spawnen ist nur über den Host möglich."
	if model in world.population.SPAWN_NPCS:
		return world.population.cheat_spawn_npc(peer,model)
	if not SPAWN_MODELS.has(model):
		return "Unbekanntes Fahrzeug."
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03:
		return "Zum Spawnen außerhalb eines Fahrzeugs stehen."
	var pose := _cheat_spawn_pose(player,model in ["bigvan","military_truck","ambulance","fire_engine"],HELICOPTERS.has(model) or model in ["fighterjet","tank"],model=="fighterjet",model=="tank")
	if not pose.origin.is_finite():
		return "Kein freier Platz für das Fahrzeug."
	if $Vehicles.get_child_count()>=CAR_LIMIT:
		var replacement: Car
		var distance := 0.0
		for candidate: Car in $Vehicles.get_children():
			if candidate.player_owned or candidate.driver_id!=0 or candidate.has_passengers() or candidate.burning or is_instance_valid(candidate.traffic_driver):
				continue
			var current := candidate.global_position.distance_squared_to(player.global_position)
			if current>distance:
				distance = current
				replacement = candidate
		if not replacement:
			return "Alle Fahrzeugplätze sind belegt."
		_retire(_records[replacement.get_meta("fleet_record")],replacement)
	_cheat_serial += 1
	var id := "Cheat_%d" % _cheat_serial
	var vehicle := _spawn_vehicle({"home":id,"pose":pose,"state":{},"cheat_seed":SPAWN_MODELS[model]})
	return "%s gespawnt." % model if vehicle else "Fahrzeug konnte nicht gespawnt werden."


# ---------------------------------------------------------------- Eigene Autos

const OWN := "Own_"
const MARKUP := 1.10
const RESALE := 0.60
const REBUILD := 0.25


static func purchase_price(car: Node3D) -> int:
	return roundi(Sedan.price_of(car.civilian_style)*MARKUP)


## Gehört der Wagen schon einem Spieler?
func owner_of(car: Node3D) -> int:
	if car.has_meta("fleet_record"):
		for peer: int in world.market.accounts:
			if world.market.accounts[peer].get("vehicles",{}).has(str(car.get_meta("fleet_record"))):
				return peer
	return 0


## Nur Host. Geklauten Wagen kaufen: Er bekommt neue Papiere und steht danach in der Garage des Spielers.
func buy(peer: int, car: Node3D) -> String:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var profile := str(player.appearance.get("id","")) if player else ""
	if profile.is_empty():
		return "Erstelle ein Profil, um Fahrzeuge zu besitzen."
	if car==world.field_site.car:
		return "Der gehört schon eurer Crew."
	if owner_of(car)!=0:
		return "Der hat schon Papiere."
	if not world.market.pay(peer,purchase_price(car)):
		return "Nicht genug Geld. Der Wagen kostet $%d." % purchase_price(car)
	var style: String = car.civilian_style
	var state := car_state(car)
	state.owned = true
	state.hotwire = false
	var pose := car.global_transform
	var engine: bool = car.engine_on
	var id := "%s%d_%d" % [OWN,int(Time.get_unix_time_from_system()),randi()%10000]
	car._set_driver(0)
	if car.has_meta("fleet_record"):
		# Am alten Platz steht irgendwann wieder ein anderer.
		var old: Dictionary = _records.get(str(car.get_meta("fleet_record")),{})
		if not old.is_empty():
			old.pose = old.initial
			old.state = {}
		car.get_parent().remove_child(car)
		car.queue_free()
	else:
		var path := car.get_path()
		_scrap(path)
		if not multiplayer.get_peers().is_empty():
			_scrap.rpc(path)
	_register(id,pose,Sedan.seed_of(style),null)
	_records[id].own_seed = Sedan.seed_of(style)
	_records[id].state = state
	var mine: Node = _spawn_vehicle({"home":id,"pose":pose,"state":state})
	_enlist(peer,id,profile,str(Sedan.MODEL_NAMES.get(style,"Limousine")))
	if mine:
		mine.take_driver_seat(peer)
		mine.engine_on = engine
		mine._publish_state()
	return ""


func _enlist(peer: int, id: String, profile: String, title: String) -> void:
	var wallet: Dictionary = world.market.account(peer)
	var vehicles: Dictionary = wallet.get("vehicles",{}).duplicate(true)
	vehicles[id] = {"profile":profile,"name":title}
	wallet.vehicles = vehicles
	world.market._publish(peer,wallet)


@rpc("authority","call_remote","reliable")
func _scrap(path: NodePath) -> void:
	var car := get_node_or_null(path)
	if car:
		car.get_parent().remove_child(car)
		car.queue_free()


func own_car(peer: int, id: String) -> bool:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var entry: Dictionary = world.market.account(peer).get("vehicles",{}).get(id,{})
	return player!=null and not entry.is_empty() and _records.has(id) and entry.profile==player.appearance.get("id","")


func garage_list(peer: int) -> Array:
	var result := []
	var vehicles: Dictionary = world.market.account(peer).get("vehicles",{})
	for id: String in vehicles:
		if not own_car(peer,id):
			continue
		var record: Dictionary = _records[id]
		var car: Car = record.car
		var live := is_instance_valid(car)
		var state: Dictionary = car_state(car) if live else record.state
		var light := {}
		for field in ["condition","fuel","tires","parts","paint","paint_job","mods","room"]:
			if state.has(field):
				light[field] = state[field]
		var style: String = Kits.SEEDS[int(record.seed)] if Kits.SEEDS.has(int(record.seed)) else Sedan.civilian_variant(record.seed)
		var price := _worth(record)
		result.append({"id":id,"name":vehicles[id].name,"style":style,"seed":record.seed,"state":light,"price":price,
			"at":car.global_position if live else record.pose.origin,"busy":live and (car.driver_id!=0 or car.has_passengers() or car.burning or car.in_service),
			"wrecked":state.get("wrecked",false) or live and car.despawned,"sell":roundi(price*RESALE),"rebuild":roundi(price*REBUILD)})
	return result


static func _worth(record: Dictionary) -> int:
	return int(Kits.KINDS[Kits.SEEDS[int(record.seed)]].price) if Kits.SEEDS.has(int(record.seed)) else Sedan.price_of(Sedan.civilian_variant(record.seed))


## Hubschrauber übers Handy: steht danach bei den eigenen Fahrzeugen und wird gleich vor einem abgesetzt.
func order_helicopter(role: String) -> void:
	if multiplayer.is_server():
		_order_helicopter(multiplayer.get_unique_id(),role)
	else:
		_ask_helicopter.rpc_id(1,role)


@rpc("any_peer","call_remote","reliable")
func _ask_helicopter(role: String) -> void:
	if multiplayer.is_server():
		_order_helicopter(multiplayer.get_remote_sender_id(),role)


func _order_helicopter(peer: int, role: String) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or not Kits.KINDS.has(role):
		return
	var kit: Dictionary = Kits.KINDS[role]
	var profile := str(player.appearance.get("id",""))
	if profile.is_empty():
		world.market._workshop_feedback(peer,"Erstelle ein Profil, um Fahrzeuge zu besitzen.")
		return
	if world.market.level(peer)<int(kit.level):
		world.market._workshop_feedback(peer,"Erst ab Stufe %d." % kit.level)
		return
	var pose := _cheat_spawn_pose(player,false,true)
	if player.car_pose>0.03 or not pose.origin.is_finite():
		world.market._workshop_feedback(peer,"Zu wenig Platz zum Landen. Stell dich ins Freie.")
		return
	if not world.market.pay(peer,int(kit.price)):
		world.market._workshop_feedback(peer,"Nicht genug Geld.")
		return
	var id := "%s%d_%d" % [OWN,int(Time.get_unix_time_from_system()),randi()%10000]
	_register(id,pose,Kits.seed_of(role),null)
	_records[id].own_seed = Kits.seed_of(role)
	_records[id].state = {}
	var craft: Node = _spawn_vehicle({"home":id,"pose":pose,"state":{}}) if $Vehicles.get_child_count()<CAR_LIMIT else null
	if craft:
		craft.player_owned = true
		craft.traffic_mode = false
		craft.needs_hotwire = false
	_enlist(peer,id,profile,str(kit.name))
	world.market._workshop_feedback(peer,"%s gekauft. Du findest ihn unter „Meine Autos“." % kit.name)


func ask_garage() -> void:
	if multiplayer.is_server():
		world.car_manager.receive(garage_list(multiplayer.get_unique_id()))
	else:
		_ask_garage.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_garage() -> void:
	if multiplayer.is_server():
		var peer := multiplayer.get_remote_sender_id()
		_garage_answer.rpc_id(peer,garage_list(peer),"")


@rpc("authority","call_remote","reliable")
func _garage_answer(list: Array, note: String) -> void:
	world.car_manager.receive(list,note)


func manage(id: String, action: String, text := "") -> void:
	if multiplayer.is_server():
		_manage(multiplayer.get_unique_id(),id,action,text)
	else:
		_request_manage.rpc_id(1,id,action,text)


@rpc("any_peer","call_remote","reliable")
func _request_manage(id: String, action: String, text: String) -> void:
	if multiplayer.is_server():
		_manage(multiplayer.get_remote_sender_id(),id,action,text)


func _manage(peer: int, id: String, action: String, text: String) -> void:
	if not own_car(peer,id):
		return
	var record: Dictionary = _records[id]
	var car: Car = record.car
	var live := is_instance_valid(car)
	var wallet: Dictionary = world.market.account(peer)
	var price := _worth(record)
	var note := ""
	match action:
		"call":
			summon_owned(peer,id)
			return
		"name":
			var title := text.strip_edges().left(24)
			if not title.is_empty():
				var vehicles: Dictionary = wallet.vehicles.duplicate(true)
				vehicles[id].name = title
				wallet.vehicles = vehicles
				world.market._publish(peer,wallet)
				note = "Umbenannt."
		"rebuild":
			var broken: bool = live and (car.wrecked or car.despawned) or record.state.get("wrecked",false)
			if not broken:
				note = "Der Wagen ist fahrbereit."
			elif not world.market.pay(peer,roundi(price*REBUILD)):
				note = "Nicht genug Geld."
			else:
				var state: Dictionary = record.state.duplicate(true)
				if live:
					state = record.get("kept",car_state(car)).duplicate(true)
					car.get_parent().remove_child(car)
					car.queue_free()
				state.merge({"condition":Vector4(100,100,100,100),"tires":Vector4(100,100,100,100),"fuel":60.0,"burning":false,"wrecked":false,"owned":true},true)
				record.state = state
				note = "Wieder fahrbereit. Lass ihn dir herbringen."
		"sell":
			if live and (car.driver_id!=0 or car.has_passengers()):
				note = "Im Auto sitzt noch jemand."
			else:
				var vehicles: Dictionary = wallet.vehicles.duplicate(true)
				vehicles.erase(id)
				wallet.vehicles = vehicles
				wallet.money += roundi(price*RESALE)
				world.market._publish(peer,wallet)
				if live:
					car.get_parent().remove_child(car)
					car.queue_free()
				if id.begins_with(OWN):
					_records.erase(id)
				else:
					record.state = {}
					record.pose = record.initial
				note = "Verkauft für $%d." % roundi(price*RESALE)
	if peer==multiplayer.get_unique_id():
		world.car_manager.receive(garage_list(peer),note)
	else:
		_garage_answer.rpc_id(peer,garage_list(peer),note)


@rpc("any_peer","call_remote","reliable")
func request_owned(id: String) -> void:
	summon_owned(multiplayer.get_remote_sender_id(),id)


func summon_owned(peer: int,id: String) -> void:
	if not multiplayer.is_server() or not world.in_game:
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var vehicles: Dictionary = world.market.account(peer).get("vehicles",{})
	if not player or player.health<=0 or player.car_pose>0.03 or not vehicles.has(id) or not _records.has(id):
		return
	if vehicles[id].profile!=player.appearance.get("id",""):
		return
	var record: Dictionary = _records[id]
	var car: Car = record.car
	if is_instance_valid(car) and (car.driver_id!=0 or car.has_passengers() or car.burning or car.wrecked):
		world.market._workshop_feedback(peer,"Das Fahrzeug ist besetzt oder beschädigt.")
		return
	if not is_instance_valid(car) and ($Vehicles.get_child_count()>=CAR_LIMIT or record.state.get("wrecked",false)):
		world.market._workshop_feedback(peer,"Das Fahrzeug kann im Moment nicht gerufen werden.")
		return
	var pose := _cheat_spawn_pose(player,record.large,Kits.SEEDS.has(int(record.seed)))
	if not pose.origin.is_finite():
		world.market._workshop_feedback(peer,"Kein freier Platz für das Fahrzeug.")
		return
	record.pose = pose
	if is_instance_valid(car):
		car.global_transform = pose
		car.velocity = Vector3.ZERO
		car.speed = 0.0
	else:
		_spawn_vehicle({"home":id,"pose":pose,"state":record.state})


func _cheat_spawn_pose(player: CharacterBody3D, large := false, aircraft := false, fighter := false, tank := false) -> Transform3D:
	var forward := -player.global_basis.z.slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	var facing := Basis(Vector3.UP,atan2(-forward.x,-forward.z))
	var offsets := [Vector2(0,5),Vector2(-3.2,5),Vector2(3.2,5),Vector2(0,8)]
	if aircraft:
		offsets = [Vector2(0,7),Vector2(-5,7),Vector2(5,7),Vector2(0,11),Vector2(-5,2),Vector2(5,2)]
	var space := get_world_3d().direct_space_state
	# Von so weit oben messen, wie die Decke es zulässt: Am Hang läge der Startpunkt sonst im Boden.
	var head := player.global_position+Vector3.UP*0.5
	var ceiling := space.intersect_ray(PhysicsRayQueryParameters3D.create(head,head+Vector3.UP*3.0,1,[player.get_rid()]))
	var rise: float = 3.2 if ceiling.is_empty() else maxf(0.6,ceiling.position.y-player.global_position.y-0.25)
	var half := Vector2(3.6,5.6) if fighter else Vector2(1.7,3.2) if tank else Vector2(1.2,3.6) if aircraft else Vector2(1.1,2.6) if large else Vector2(0.95,2.05)
	for offset: Vector2 in offsets:
		var at := player.global_position+forward*offset.y+right*offset.x
		# Mitte und Ecken: Auf dem höchsten Punkt absetzen, sonst steckt ein Rad im Bordstein oder im Hang.
		var top := -INF
		var bottom := INF
		for corner: Vector2 in [Vector2.ZERO,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			var spot := at+right*corner.x*half.x+forward*corner.y*half.y
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP*rise,spot-Vector3.UP*4.0,1,[player.get_rid()]))
			if ground.is_empty() or ground.normal.y<0.7:
				top = INF
				break
			top = maxf(top,ground.position.y)
			bottom = minf(bottom,ground.position.y)
		if not is_finite(top) or top-bottom>1.6:
			continue
		var pose := Transform3D(facing,Vector3(at.x,top+0.32,at.z))
		if Space.clear_at(self,pose,world.players,null,large,aircraft,fighter,tank):
			return pose
	return Transform3D(Basis.IDENTITY,Vector3.INF)


func _retire(record: Dictionary, car: Car) -> void:
	record.pose = car.global_transform
	record.state = car_state(car)
	car.get_parent().remove_child(car)
	car.queue_free()


func reset_session() -> void:
	for id in _records.keys():
		var record: Dictionary = _records[id]
		record.pose = record.initial
		record.state = {}
		var car: Car = record.car
		if is_instance_valid(car):
			car.get_parent().remove_child(car)
			car.queue_free()
		if String(id).begins_with(OWN):
			_records.erase(id)


func car_state(car: Node3D) -> Dictionary:
	return {"condition":car.condition,"fuel":car.fuel,"tires":car._wheel_health(),"tire_parts":car._wheel_parts(),
		"parts":car.installed_parts.duplicate(),"glass":car.glass.hurt if car.glass else Vector4.ZERO,"paint":car.body_color,"paint_job":car.paint_job.duplicate(),"mods":car.mods.duplicate(),"room":car.storage_level,"burning":car.burning,"wrecked":car.wrecked,"owned":car.player_owned,"hotwire":car.needs_hotwire,
		"trunk":car.trunk.inventory.slots.duplicate(true),"trunk_revision":car.trunk.revision,
		"glovebox":car.glovebox.inventory.slots.duplicate(true),"glovebox_revision":car.glovebox.revision}
