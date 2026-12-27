extends Node3D

const Citizen := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const DRUGS := [&"weed",&"lsd",&"meth",&"coke"]
const BUY_LIMIT := 4
const SELL_LIMIT := 6
var world: Node3D
var actor: Citizen
var hours_open := false
var offers := {}
var customers := {}
var purchases := {}
var sales := {}
var last_night := -1
var departure := -1.0
var robbed := false
var _tick := 0.0
var _surrender_until := -1.0
var _escaping := false
var _escape_start := Vector3.ZERO
var _unseen_since := -1.0
var _interaction: Area3D
var action: StringName
var manual := false
var pursued := false
var _spawned_in_daylight := false
var _had_customer := false
var _home: Transform3D
var _last_police := -INF
var _flee_goal := Vector3.INF
var _pursuer := Vector3.INF
var _last_move := Vector3.ZERO
var style := -1
var approaching := false
var _caller := 0
var _call_expiry := -1.0


func setup(host: Node3D, interaction: StringName, spawned_manually: bool) -> void:
	action = interaction
	manual = spawned_manually
	world = host
	actor = Citizen.new()
	actor.name = "Dealer"
	actor.set_meta("stationary",true)
	actor.set_meta("shady_dealer",action)
	add_child(actor)
	actor.build({"owner":"Händler","description":"Schwarzmarkthändler","seed":137})
	_home = actor.global_transform
	_interaction = Props.area(actor,Vector3(0.8,1.42,0.65),Vector3.UP*0.94,action)
	_set_presence(false,{},true)


func reset() -> void:
	actor.global_transform = _home
	_set_pursued(false)
	last_night = -1
	_had_customer = false
	departure = -1.0
	customers.clear()
	purchases.clear()
	sales.clear()
	_surrender_until = -1.0
	robbed = false
	_set_presence(false,{},true)


func sync_peer(peer: int) -> void:
	_set_presence.rpc_id(peer,hours_open,offers,false,style)
	_set_pursued.rpc_id(peer,pursued)
	_receive_pose.rpc_id(peer,actor.global_transform,Vector3.ZERO)
	if robbed and hours_open:
		_set_robbed.rpc_id(peer)
		if _escaping:
			_begin_robbery_escape.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _set_presence(visible_now: bool, prices: Dictionary, fresh: bool, appearance := -1) -> void:
	if appearance>=0:
		style = appearance
		actor.set_dealer_style(style)
	hours_open = visible_now
	offers = prices
	if fresh:
		robbed = false
		_escaping = false
		_surrender_until = -1.0
		actor.health = 100
		actor.nameplate.show()
		actor.last_attacker = 0
	actor.visible = visible_now
	actor.collision_layer = Citizen.ACTOR_LAYER if visible_now and actor.health>0 else 0
	_interaction.set_deferred("collision_layer",2 if visible_now and not pursued and not robbed and not approaching else 0)
	if not visible_now and world.field_menu.shady==self:
		world.field_menu._populate()


func _publish_presence(active: bool, prices: Dictionary, fresh := false) -> void:
	_set_presence(active,prices,fresh,style)
	if not multiplayer.get_peers().is_empty():
		_set_presence.rpc(active,prices,fresh,style)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var host := multiplayer.is_server()
	if hours_open and actor.health>0:
		if robbed:
			if not _escaping:
				actor.pose(delta,Vector3.ZERO,"Gibt auf",false,false,true)
			elif host:
				_flee(delta,"Flieht")
			else:
				actor.pose(delta,_last_move*delta,"Flieht",false)
		elif pursued and host:
			_flee(delta)
		elif approaching:
			if host:
				_run_to_caller(delta)
			else:
				actor.pose(delta,_last_move*delta,"Joggt",false)
		else:
			actor.pose(delta,_last_move*delta if pursued else Vector3.ZERO,"Flieht vor der Polizei" if pursued else "Raucht einen Blunt",false)
	if not host:
		return
	_tick -= delta
	if _tick>0:
		return
	_tick = 0.1
	if hours_open and robbed:
		_update_robbery_escape()
		return
	if hours_open and actor.health<=0:
		_rob(actor.last_attacker,true)
		return
	update_schedule()
	if not hours_open:
		return
	if approaching and not pursued and not multiplayer.get_peers().is_empty():
		_receive_pose.rpc(actor.global_transform,_last_move)
	if pursued:
		if world.clock.seconds()-_last_police>=12.0:
			_publish_pursuit(false)
		elif not multiplayer.get_peers().is_empty():
			_receive_pose.rpc(actor.global_transform,_last_move)
		return



func start_manual() -> void:
	_spawned_in_daylight = not _night_hours()
	var offers_today := _prices(_night_index())
	departure = world.clock.seconds()+120.0 if _spawned_in_daylight else -1.0
	_choose_style()
	_set_presence(true,offers_today,true,style)


func _choose_style() -> void:
	var count := Citizen.DEALER_JACKETS.size()
	style = randi_range(0,count-1) if style<0 else posmod(style+randi_range(1,count-1),count)


func update_schedule() -> void:
	if _night_hours() and not _spawned_in_daylight:
		var night := _night_index()
		if not manual and night!=last_night:
			last_night = night
			departure = -1.0
			_had_customer = false
			robbed = false
			customers.clear()
			purchases.clear()
			sales.clear()
			_surrender_until = -1.0
			actor.global_transform = _home
			_publish_pursuit(false)
			_choose_style()
			_publish_presence(true,_prices(night),true)
			if not multiplayer.get_peers().is_empty():
				_receive_pose.rpc(actor.global_transform,Vector3.ZERO)
		return
	if not hours_open:
		return
	if approaching:
		_had_customer = true
		departure = -1.0
		return
	var had_interaction := not customers.is_empty()
	for peer in customers.keys():
		if not reachable(world.field_site._pickup_player(peer)):
			customers.erase(peer)
	if had_interaction:
		_had_customer = true
		departure = -1.0
	if not customers.is_empty():
		return
	var now: float = world.clock.seconds()
	if departure<0.0:
		departure = now+120.0 if _had_customer else now
	if now>=departure:
		_depart()


static func in_business_hours(minutes: float) -> bool:
	var minute := fposmod(minutes,1440.0)
	return minute>=1320.0 or minute<300.0


func _night_hours() -> bool:
	return in_business_hours(world.clock.minutes)


func _night_index() -> int:
	return floori((world.clock.minutes-1320.0)/1440.0)


func _prices(night: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([night,action])
	var factors := [0.62,0.85,1.15,1.60]
	var prices := {}
	for item in DRUGS:
		var rank := rng.randi_range(0,factors.size()-1)
		var factor: float = factors.pop_at(rank)
		var value: int = Catalog.item(item).value
		prices[item] = Vector2i(roundi(value*1.35),roundi(value*factor*0.72))
	prices[&"blunt"] = Vector2i(Catalog.item(&"blunt").value,0)
	return prices


func _depart() -> void:
	customers.clear()
	_publish_pursuit(false)
	_publish_presence(false,offers)
	if manual:
		if not multiplayer.get_peers().is_empty():
			world.market.remove_shady_dealer.rpc(action)
		world.market.remove_shady_dealer(action)


func can_trade(player: Node3D) -> bool:
	return hours_open and not pursued and not robbed and not approaching and reachable(player)


func police_contact(origin: Vector3) -> void:
	if not hours_open or actor.health<=0:
		return
	var now: float = world.clock.seconds()
	if not pursued or now-_last_police>0.3 or origin.distance_squared_to(actor.global_position)<_pursuer.distance_squared_to(actor.global_position):
		_pursuer = origin
	_last_police = now
	if not pursued:
		customers.clear()
		_flee_goal = Vector3.INF
		_publish_pursuit(true)


func arrest() -> void:
	_depart()


func _update_robbery_escape() -> void:
	if actor.health<=0:
		_depart()
		return
	var now: float = world.clock.seconds()
	if not _escaping:
		if now<_surrender_until:
			return
		_begin_robbery_escape()
		if not multiplayer.get_peers().is_empty():
			_begin_robbery_escape.rpc()
	if not multiplayer.get_peers().is_empty():
		_receive_pose.rpc(actor.global_transform,_last_move)
	if actor.global_position.distance_squared_to(_escape_start)<8.0*8.0 or _observed_by_player():
		_unseen_since = -1.0
	elif _unseen_since<0.0:
		_unseen_since = now
	elif now-_unseen_since>=0.8:
		_depart()


func _observed_by_player() -> bool:
	return point_observed(world,actor.global_position+Vector3.UP*1.10,actor.get_rid())


static func point_observed(host: Node3D, target: Vector3, ignored := RID()) -> bool:
	var space := host.get_world_3d().direct_space_state
	for player in host.players.get_children():
		if player.health<=0:
			continue
		var eye: Vector3 = player.tracer_eye_origin()
		if eye.distance_squared_to(target)>85.0*85.0 or player.view_direction().dot(eye.direction_to(target))<0.36:
			continue
		var exclude: Array[RID] = [player.get_rid()]
		if ignored.is_valid():
			exclude.append(ignored)
		if is_instance_valid(player.vehicle):
			exclude.append(player.vehicle.get_rid())
		var ray := PhysicsRayQueryParameters3D.create(eye,target,1,exclude)
		if space.intersect_ray(ray).is_empty():
			return true
	return false


@rpc("authority","call_remote","reliable")
func _begin_robbery_escape() -> void:
	_escaping = true
	_unseen_since = -1.0
	_flee_goal = Vector3.INF
	_last_move = Vector3.ZERO
	actor.navigation.clear()


func _flee(delta: float, activity := "Flieht vor der Polizei") -> void:
	var at := actor.global_position
	if not _flee_goal.is_finite() or at.distance_squared_to(_flee_goal)<4.0 or actor.nav_blocked>0.65:
		var away := (_pursuer.direction_to(at)).slide(Vector3.UP).normalized()
		if away.is_zero_approx():
			away = -actor.global_basis.z
		_flee_goal = at+away*8.0
		var longest := 0.0
		for angle in [0.0,0.55,-0.55,1.05,-1.05,1.60,-1.60]:
			var ahead: Vector3 = at+away.rotated(Vector3.UP,angle)*16.0
			var from := at+Vector3.UP*0.9
			var ray := PhysicsRayQueryParameters3D.create(from,ahead+Vector3.UP*0.9,1,[actor.get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			var free := from.distance_to(hit.position)-0.58 if not hit.is_empty() else 16.0
			if free>longest:
				longest = free
				_flee_goal = at+away.rotated(Vector3.UP,angle)*free
		var ground: Vector3 = world.population._ground(Vector2(_flee_goal.x,_flee_goal.z))
		_flee_goal.y = ground.y
		actor.navigation.clear()
	var motion: Vector3 = world.population._follow_building_route(actor,_flee_goal,3.8,delta,world.clock.seconds())
	_last_move = motion/maxf(delta,0.001)
	actor.pose(delta,motion,activity,false)


func approach_caller(peer: int) -> void:
	_caller = peer
	_call_expiry = world.clock.seconds()+75.0
	_set_approaching(true)


func _run_to_caller(delta: float) -> void:
	var player := world.players.get_node_or_null(str(_caller)) as CharacterBody3D
	var now: float = world.clock.seconds()
	if not is_instance_valid(player) or player.health<=0:
		_depart()
		return
	if now>=_call_expiry:
		world.market.dealer_call_feedback(_caller,"Der Händler konnte dich nicht erreichen.")
		_depart()
		return
	var meet: Vector3 = world.market.dealer_meeting_point(player)
	if actor.global_position.distance_squared_to(meet)<2.3*2.3:
		var outside := meet.distance_squared_to(player.global_position)>4.0*4.0
		world.market.dealer_call_feedback(_caller,"Der Händler wartet vor dem Eingang." if outside else "Der Händler ist da.")
		_set_approaching(false)
		if not multiplayer.get_peers().is_empty():
			_set_approaching.rpc(false)
		return
	var motion: Vector3 = world.population._follow_building_route(actor,meet,4.2,delta,now)
	_last_move = motion/maxf(delta,0.001)
	actor.pose(delta,motion,"Joggt",false)


@rpc("authority","call_remote","reliable")
func _set_approaching(value: bool) -> void:
	approaching = value
	_last_move = Vector3.ZERO
	_interaction.set_deferred("collision_layer",2 if hours_open and not pursued and not robbed and not approaching else 0)


func _publish_pursuit(value: bool) -> void:
	_set_pursued(value)
	if not multiplayer.get_peers().is_empty():
		_set_pursued.rpc(value)


@rpc("authority","call_remote","reliable")
func _set_pursued(value: bool) -> void:
	pursued = value
	_last_move = Vector3.ZERO
	_interaction.set_deferred("collision_layer",2 if hours_open and not pursued and not robbed and not approaching else 0)
	if pursued and world.field_menu.shady==self:
		world._show_panel(null)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_pose(pose: Transform3D, velocity: Vector3) -> void:
	actor.global_transform = pose
	_last_move = velocity


func reachable(player: Node3D) -> bool:
	return is_instance_valid(player) and player.health>0 and player.car_pose<0.03 and player.global_position.distance_to(actor.global_position)<4.0


func _rob(peer: int, killed: bool) -> void:
	if robbed:
		return
	if peer>0:
		world.market._merchant_says(peer,"fear")
	_set_robbed()
	if not multiplayer.get_peers().is_empty():
		_set_robbed.rpc()
	_surrender_until = world.clock.seconds()+0.85
	_escape_start = actor.global_position
	var robber = world.field_site._pickup_player(peer)
	_pursuer = robber.global_position if is_instance_valid(robber) else _escape_start+actor.global_basis.z
	for i in randi_range(2,4):
		world.field_site.spawn_collectible(DRUGS.pick_random(),1,{},actor.global_position+Vector3(0.35*i,0.4,0.22))
	if peer>0:
		world.population.dispatch_mafia(peer,actor.global_position)
		world.market._workshop_feedback(peer,"Die Mafia ist hinter dir her.")
	if killed:
		actor.health = 0
		_depart()


@rpc("authority","call_remote","reliable")
func _set_robbed() -> void:
	robbed = true
	customers.clear()
	_interaction.set_deferred("collision_layer",0)
	if world.field_menu.shady==self:
		world._show_panel(null)


func request(action: StringName, item := &"") -> void:
	if multiplayer.is_server():
		_trade(multiplayer.get_unique_id(),action,item)
	else:
		_request.rpc_id(1,action,item)


@rpc("any_peer","call_remote","reliable")
func _request(action: StringName, item: StringName) -> void:
	if multiplayer.is_server():
		_trade(multiplayer.get_remote_sender_id(),action,item)


func _trade(peer: int, action: StringName, item: StringName) -> void:
	if action==&"leave":
		if customers.erase(peer) and (_spawned_in_daylight or not _night_hours()):
			_had_customer = true
			departure = -1.0
		update_schedule()
		return
	var player = world.field_site._pickup_player(peer)
	if not can_trade(player):
		return
	if action==&"open":
		customers[peer] = true

		_publish_limits(peer)
		return
	if not offers.has(item):
		return
	var wallet: Dictionary = world.market.account(peer)
	if action==&"buy" and customers.has(peer) and int(purchases.get(peer,0))<BUY_LIMIT and wallet.money>=offers[item].x:
		purchases[peer] = int(purchases.get(peer,0))+1
		wallet.money -= offers[item].x
		world.market._merchant_says(peer,"sale")
		world.field_site.spawn_collectible(item,1,{},player.global_position-player.global_basis.z)

	else:
		return
	world.market._publish(peer,wallet)
	_publish_limits(peer)


func accept_sale(peer: int, player: CharacterBody3D, item: StringName) -> bool:
	if not can_trade(player) or item not in DRUGS or not customers.has(peer):
		return false
	var sold: int = sales.get(peer,0)
	if sold>=SELL_LIMIT:
		return false
	var wallet: Dictionary = world.market.account(peer)
	sales[peer] = sold+1
	wallet.money += offers[item].y
	world.market._merchant_says(peer,"sale")
	world.market._publish(peer,wallet)
	_publish_limits(peer)
	return true


func _publish_limits(peer: int) -> void:
	var bought: int = purchases.get(peer,0)
	var sold: int = sales.get(peer,0)
	if peer==multiplayer.get_unique_id():
		_limits(bought,sold)
	else:
		_limits.rpc_id(peer,bought,sold)


@rpc("authority","call_remote","reliable")
func _limits(bought: int, sold: int) -> void:
	purchases[multiplayer.get_unique_id()] = bought
	sales[multiplayer.get_unique_id()] = sold
	if world.field_menu.visible and world.field_menu.shady==self:
		world.field_menu._populate()
