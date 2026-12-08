extends Node3D

const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Van := preload("res://market_van.gd")

var world: Node3D
var vans := {}
var shop: Node3D
var accounts := {}
var sold := {}
var _garages: Array[Node] = []
var _epoch := -1
var _routes := {}


func setup(host: Node3D) -> void:
	world = host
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
	shop = StaticBody3D.new()
	shop.name = "CountyGuns"
	add_child(shop)
	shop.position = Vector3(8.6,world.field_site._ground(8.6,3.8),3.8)
	Props.box(shop,Vector3(2.2,0.96,0.76),Vector3.UP*0.48,Props.material("#233d45"))
	Props.solid_box(shop,Vector3(2.2,0.96,0.76),Vector3.UP*0.48)
	Props.area(shop,Vector3(2.3,1.2,1.2),Vector3.UP*0.94,&"gun_shop")
	var sign := Label3D.new()
	sign.text = "COUNTY GUNS"
	sign.pixel_size = 0.005
	sign.font_size = 40
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shop.add_child(sign)
	sign.position.y = 1.65
	var display := Props.pivot(shop,Vector3(0,1.02,0))
	preload("res://weapon_models.gd").build(display,&"pistol")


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


func weapon_level(item: StringName) -> int:
	if item==&"light_mg":
		return 8
	if item==&"heavy_mg":
		return 12
	return mini(6,floori(Catalog.WEAPONS.keys().find(item)/3.0))


func price(item: StringName) -> int:
	return 110+135*weapon_level(item)


func purchase(item: StringName) -> void:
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
	if not player or not Catalog.WEAPONS.has(item) or player.global_position.distance_to(shop.global_position)>4.2:
		return
	var wallet := account(peer)
	if wallet.money<price(item) or level(peer)<weapon_level(item):
		return
	wallet.money -= price(item)
	_publish(peer,wallet)
	world.field_site.spawn_collectible(item,1,{},player.global_position-Vector3.UP*0.32-player.global_basis.z*0.75)


static func loot_value(item: StringName, difficulty: float) -> int:
	var spec := Catalog.item(item)
	var base: int = spec.get("value",60+int(spec.rarity)*55)
	return roundi(base*(1.0+difficulty*0.45))


func quote(van: Node3D, peer: int) -> Dictionary:
	var total := {"money":0,"xp":0,"gross":0,"count":0}
	for entry in van.trunk.inventory.slots:
		if int(entry.get("seller",0))!=peer:
			continue
		var token: Dictionary = entry.get("provenance",{})
		if not token.is_empty() and sold.has(token.id):
			continue
		var amount: int = entry.quantity
		var rarity: int = Catalog.item(entry.item).rarity
		var gross := 0
		var fee: float = van.tax
		if not token.is_empty():
			gross = loot_value(entry.item,token.difficulty)*amount
			var distance: float = van.global_position.distance_to(token.at)
			fee = maxf(0.045,van.tax-distance/6500.0)
			total.xp += roundi(15+rarity*8+float(token.difficulty)*7.0)
		elif Catalog.WEAPONS.has(entry.item):
			gross = roundi(price(entry.item)*0.55)*amount
		elif Catalog.AMMO.has(entry.item):
			gross = amount*2
		elif Catalog.Valuables.ITEMS.has(entry.item):
			gross = loot_value(entry.item,0.0)*amount
		else:
			gross = (12+rarity*11)*amount
		total.gross += gross
		total.money += maxi(1,roundi(gross*(1.0-fee)))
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
	wallet.xp += offer.xp
	_publish(peer,wallet)
	van.trunk._publish()
	_complete_sale(peer,action,offer.money)
	if not multiplayer.get_peers().is_empty():
		_complete_sale.rpc(peer,action,offer.money)


@rpc("authority","call_remote","reliable")
func _complete_sale(peer: int, action: StringName, payout: int) -> void:
	var van: Node3D = vans.get(action)
	if not van:
		return
	van.close_after_sale()
	if peer==multiplayer.get_unique_id():
		world.field_menu.complete_trade(van,payout)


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
			player.hud.queue_redraw()
		if world.field_menu.visible and world.field_menu._gun_shop:
			world.field_menu._populate()


func reset_session() -> void:
	accounts.clear()
	sold.clear()
	for van in vans.values():
		van.reset_payment()
		van.trunk.inventory.slots.clear()
		van.trunk.revision = 0


func sync_peer(peer: int) -> void:
	_set_account.rpc_id(peer,peer,account(peer))
	for van in vans.values():
		van.trunk.snapshot.rpc_id(peer,van.trunk.inventory.slots,van.trunk.revision)
