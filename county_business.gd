extends Node3D

const Resident := preload("res://city_resident.gd")
const Props := preload("res://prop_mesh.gd")
const Interior := preload("res://stash_interior.gd")
const Equipment := {"grow":["Plantage",25000,450],"lab":["Labor",45000,700]}
const HIRE_COST := 5000
const STAFF_PER_SLOT := 3
const WORKERS := ["Mika","Alex","Sam","Noa","Kim","Leo","Robin","Emil","Lina"]
const CAPACITY := 100
const UNIT_SECONDS := 6.0
const SUPPLY_COST := 80
const RESUPPLY_MINUTES := 15
const DELIVERY_MINUTES := 30
const COURIER_MINUTES := 2
const COURIER_FEE := 10
const LOSS_CHANCE := 25
const LOSS_MIN := 10
const LOSS_MAX := 30
const CHASE_DISTANCE := 180.0
const CHASE_TAG := ^"EstateDelivery"
var world: Node3D
var jobs := {}
var _guards := {}
var _markers := {}
var _serial := 0
var _next_wave := {}
var _tick := 0.0


# Old saves accrued production without a roster. Credit it once at load.
func migrate_staff(owner: Dictionary) -> void:
	if owner.has("workers"):
		return
	owner.workers = range(owner.get("equipment",[]).size())
	_settle(owner)
	owner.workers = []


func at_desk(peer: int, key: String) -> bool:
	var site: Node3D = world.city.estate_listings.get(key)
	if not site or not site.has_meta("stash_tier") or world.furniture.home_for(peer)!=key:
		return false
	var player = world.players.get_node(str(peer))
	var local := site.to_local(player.global_position)-Interior.desk(site.footprint)
	return player.health>0 and player.car_pose<0.03 and local.z>0 and local.distance_to(Vector3.UP)<2.4


# Store an anchor in the existing property save. Clients derive the same
# progress from the synchronized clock without a network message per unit.
func status(owner: Dictionary) -> Dictionary:
	var equipment: Array = owner.get("equipment",[])
	var stock: int = owner.get("stock",0)
	var supplies: int = owner.get("supplies",0)
	var elapsed := maxf(0.0,world.clock.seconds()-float(owner.get("since",0.0)))
	var workers: Array = owner.get("workers",[])
	var active := []
	for i in equipment.size():
		for seat in mini(workers.count(i),STAFF_PER_SLOT):
			active.append(equipment[i])
	var units := mini(CAPACITY-stock,mini(supplies,floori(elapsed*active.size()/UNIT_SECONDS)))
	var value: int = owner.get("stock_value",0)
	for i in mini(units,active.size()):
		var amount := ceili(float(units-i)/active.size())
		value += amount*int(Equipment[active[(stock+i)%active.size()]][2])
	return {"active":active.size(),"stock":stock+units,"supplies":supplies-units,"value":value}


func _settle(owner: Dictionary) -> void:
	var progress := status(owner)
	var remainder := 0.0
	if progress.supplies>0 and progress.stock<CAPACITY and progress.active>0:
		var elapsed := maxf(0.0,world.clock.seconds()-float(owner.since))
		remainder = fposmod(elapsed,UNIT_SECONDS/progress.active)
	owner.stock = progress.stock
	owner.supplies = progress.supplies
	owner.stock_value = progress.value
	owner.since = world.clock.seconds()-remainder


func request(key: String, action: String, argument := "") -> void:
	if multiplayer.is_server():
		_manage(multiplayer.get_unique_id(),key,action,argument)
	else:
		_request.rpc_id(1,key,action,argument)


@rpc("any_peer","call_remote","reliable")
func _request(key: String, action: String, argument: String) -> void:
	if multiplayer.is_server():
		_manage(multiplayer.get_remote_sender_id(),key,action,argument)


func _manage(peer: int, key: String, action: String, argument: String) -> void:
	if not multiplayer.is_server() or not world.in_game or not world.furniture.can_order(peer,key):
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var site: Node3D = world.city.estate_listings.get(key)
	if not player or player.health<=0 or not site:
		return
	var owner: Dictionary = world.property_owners[key]
	if action=="rename":
		var title := argument.strip_edges().replace("\n"," ").replace("\r"," ").left(28)
		if not title.is_empty() and title!=owner.get("title",""):
			owner.title = title
			world.furniture._sync()
		return
	if not site.has_meta("stash_tier"):
		return
	if action=="cancel" and jobs.get(peer,{}).get("key","")==key:
		finish(peer)
		return
	if jobs.has(peer):
		return
	var equipment: Array = owner.get("equipment",[])
	var stats := status(owner)
	var price := 0
	var workers: Array = owner.get("workers",[])
	if action in ["hire","assign"]:
		if not at_desk(peer,key):
			return
		if action=="assign":
			var pair := argument.split(",")
			if pair.size()!=2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
				return
			var worker := pair[0].to_int()
			var slot := pair[1].to_int()
			if worker<0 or worker>=workers.size() or slot < -1 or slot>=equipment.size() or (slot>=0 and workers.count(slot)>=STAFF_PER_SLOT) or workers[worker]==slot:
				return
			_settle(owner)
			workers[worker] = slot
			owner.since = world.clock.seconds()
			world.furniture._sync()
			return
		if workers.size()>=int(site.get_meta("stash_tier"))*STAFF_PER_SLOT:
			return
		price = HIRE_COST
	elif action=="install":
		if not Equipment.has(argument) or equipment.size()>=int(site.get_meta("stash_tier")):
			return
		var bay := Interior.bay(site.footprint,equipment.size())
		for entry in owner.get("furniture",[]):
			if _in_bay(site,bay,entry.at,world.furniture.STOCK[entry.item][2]):
				world.market._workshop_feedback(peer,"Produktionsfläche durch Möbel belegt.")
				return
		for other in world.players.get_children():
			if _in_bay(site,bay,other.global_position,Vector3.ONE):
				world.market._workshop_feedback(peer,"Bitte die Produktionsfläche verlassen.")
				return
		price = Equipment[argument][1]
	elif equipment.is_empty():
		return
	elif action=="buy" and stats.supplies<CAPACITY:
		price = (CAPACITY-stats.supplies)*SUPPLY_COST
	elif action=="steal" and stats.supplies<CAPACITY:
		_start(peer,key,site,false)
		return
	elif action=="courier" and stats.stock==CAPACITY and not owner.has("courier"):
		_settle(owner)
		var loss := randi_range(LOSS_MIN,LOSS_MAX) if randi_range(1,100)<=LOSS_CHANCE else 0
		owner.courier = {"deadline":world.clock.seconds()+60*COURIER_MINUTES,"value":owner.stock_value,"loss":loss}
		owner.stock = 0
		owner.stock_value = 0
		owner.erase("courier_receipt")
		world.furniture._sync()
		return
	elif action=="deliver" and stats.stock==CAPACITY and not owner.has("courier"):
		if world.furniture.home_for(peer)!=key:
			world.market._workshop_feedback(peer,"Starte die Lieferung im Lagerhaus.")
			return
		_start(peer,key,site,true)
		return
	else:
		return
	var wallet: Dictionary = world.market.account(peer)
	if wallet.money<price:
		world.market._workshop_feedback(peer,"Nicht genug Guthaben.")
		return
	wallet.money -= price
	_settle(owner)
	if action=="install":
		equipment.append(argument)
		owner.equipment = equipment
	elif action=="hire":
		workers.append(-1)
		owner.workers = workers
	else:
		owner.supplies = CAPACITY
	world.market._publish(peer,wallet)
	world.furniture._sync()


func _in_bay(site: Node3D, area: Rect2, at: Vector3, size: Vector3) -> bool:
	var local := site.to_local(at)
	var span := Vector2(size.x,size.z)
	return local.y<site.floor_height(1) and area.intersects(Rect2(Vector2(local.x,local.z)-span*0.5,span))


func _destination(origin: Vector3) -> Vector3:
	var roads = world.population.roads
	var first: int = randi()%roads.frontages.size()
	for i in roads.frontages.size():
		var frontage: Dictionary = roads.frontages[(first+i)%roads.frontages.size()]
		if frontage.urban:
			continue
		var point: Vector2 = frontage.point+frontage.normal*(frontage.radius+10.0)
		var distance := point.distance_to(Vector2(origin.x,origin.z))
		if distance<650 or distance>2000:
			continue
		if not world.city._available(Rect2(point-Vector2(5,5),Vector2(10,10)),roads):
			continue
		var ground: Vector3 = world.population._ground(point)
		if jobs.values().any(func(job): return job.target.distance_to(ground)<45):
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(8,2,8)
		query.shape = shape
		query.transform.origin = ground+Vector3.UP*1.35
		query.collision_mask = 3
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return ground
	return Vector3.INF


func _start(peer: int, key: String, site: Node3D, delivery: bool) -> void:
	var target := _destination(site.global_position)
	if not target.is_finite():
		world.market._workshop_feedback(peer,"Kein freier Übergabeort. Bitte erneut versuchen.")
		return
	_serial += 1
	var job := {"key":key,"id":_serial,"phase":"deliver" if delivery else "raid","target":target,
		"deadline":world.clock.seconds()+60*(DELIVERY_MINUTES if delivery else RESUPPLY_MINUTES),
		"label":"Übergabe" if delivery else "Vorratskiste","chase":false}
	_publish(peer,job)


func _publish(peer: int, job: Dictionary) -> void:
	_receive(peer,job)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,job)


func sync_peer(peer: int) -> void:
	for id in jobs:
		_receive.rpc_id(peer,id,jobs[id])
		for guard in _guards.get(id,[]):
			var path: NodePath = world.population.get_path_to(guard)
			if world.population._actor_states.has(path):
				world.population._receive_actor.rpc_id(peer,path,world.population._actor_states[path])


@rpc("authority","call_remote","reliable")
func _receive(peer: int, job: Dictionary) -> void:
	var previous: Dictionary = jobs.get(peer,{})
	if not previous.is_empty() and previous.phase==job.get("phase","") and previous.id==job.id:
		jobs[peer] = job
		return
	if peer==multiplayer.get_unique_id() and not previous.is_empty():
		var old: Vector3 = previous.target
		if world.waypoints.marker==Vector2(old.x,old.z):
			world.waypoints.clear()
	_clear(peer)
	if job.is_empty():
		return
	jobs[peer] = job
	var at: Vector3 = job.target
	if peer==multiplayer.get_unique_id():
		world.waypoints.place(Vector2(at.x,at.z))
	var marker := Node3D.new()
	add_child(marker)
	marker.global_position = at
	_markers[peer] = marker
	if job.phase!="return":
		var sign := Label3D.new()
		sign.text = job.label
		sign.position.y = 2.45
		sign.modulate = Color("#ffcd70")
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.visibility_range_end = 90
		sign.pixel_size = 0.012
		marker.add_child(sign)
	if job.phase=="deliver":
		var ring := TorusMesh.new()
		ring.inner_radius = 3.75
		ring.outer_radius = 4.0
		Props.piece(marker,ring,Vector3.UP*0.06,Props.material("#f6ac39"))
		return
	var box := Props.pivot(marker,Vector3.UP*0.25 if job.phase=="raid" else Vector3.ZERO)
	Props.box(box,Vector3(0.69,0.5,0.46),Vector3.ZERO,Props.material("#815632"))
	for side in [-1,1]:
		Props.box(box,Vector3(0.065,0.515,0.47),Vector3(side*0.23,0,0),Props.material("#e3ad52"))
	Props.box(box,Vector3(0.20,0.12,0.015),Vector3(0,0,0.23),Props.material("#fff2db"))
	if job.phase=="raid":
		_spawn_guards(peer,job)


func _spawn_guards(peer: int, job: Dictionary) -> void:
	var crew := []
	_guards[peer] = crew
	for i in 3:
		var actor := Resident.new()
		actor.name = "SupplyGuard_%d_%d_%d" % [peer,job.id,i]
		world.population.add_child(actor)
		actor.set_meta("stationary",true)
		actor.build({"seed":job.id*9+i,"owner":"Syndikat","description":"Frachtwache","uniform":"mafia","sidearm":&"pistol"})
		var point: Vector3 = job.target+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3.0)*3.2
		actor.global_position = world.population._ground(Vector2(point.x,point.z))
		actor.health = world.population._actor_states.get(world.population.get_path_to(actor),{}).get("health",100)
		actor.visible = actor.health>0
		if actor.health<=0:
			actor.collision_layer = 0
		crew.append(actor)


func _clear(peer: int) -> void:
	for actor in _guards.get(peer,[]):
		if is_instance_valid(actor):
			world.population._actor_states.erase(world.population.get_path_to(actor))
			actor.queue_free()
	_guards.erase(peer)
	if _markers.has(peer):
		_markers[peer].queue_free()
	_markers.erase(peer)
	_next_wave.erase(peer)
	jobs.erase(peer)


func countdown(job: Dictionary) -> String:
	var seconds := maxi(0,ceili(job.deadline-world.clock.seconds()))
	return "%02d:%02d" % [floori(seconds/60.0),seconds%60]


func _expired(peer: int, job: Dictionary) -> bool:
	if world.clock.seconds()<job.deadline:
		return false
	finish(peer)
	world.market._workshop_feedback(peer,"Zeit abgelaufen · Auftrag fehlgeschlagen.")
	return true


func finish(peer: int) -> void:
	if not jobs.has(peer):
		return
	if jobs[peer].chase:
		world.population._end_mafia_pursuit(peer,CHASE_TAG)
	_publish(peer,{})


func reset() -> void:
	for peer in jobs.keys():
		_receive(peer,{})


func try_collect(player: Node3D) -> bool:
	var peer := multiplayer.get_unique_id()
	var job: Dictionary = jobs.get(peer,{})
	if job.get("phase","")!="raid" or player.global_position.distance_to(job.target)>2.8:
		return false
	if multiplayer.is_server():
		_collect(peer)
	else:
		_pickup.rpc_id(1)
	return true


@rpc("any_peer","call_remote","reliable")
func _pickup() -> void:
	if multiplayer.is_server():
		_collect(multiplayer.get_remote_sender_id())


func _collect(peer: int) -> void:
	var job: Dictionary = jobs.get(peer,{}).duplicate()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if job.get("phase","")!="raid" or not player or player.health<=0 or player.car_pose>0.03 or player.global_position.distance_to(job.target)>2.8:
		return
	if _expired(peer,job):
		return
	if _guards[peer].any(func(a):return a.health>0):
		world.market._workshop_feedback(peer,"Erst die Frachtwachen ausschalten.")
		return
	job.phase = "return"
	job.label = "Vorräte zurückbringen"
	job.target = world.city.estate_listings[job.key].front_door.global_position
	_publish(peer,job)


func courier_label(owner: Dictionary) -> String:
	if owner.has("courier"):
		return "Kurier unterwegs  ·  "+countdown(owner.courier)
	return "Kurier buchen · %d Min. · %d %% Provision" % [COURIER_MINUTES,COURIER_FEE]


func courier_info(owner: Dictionary) -> String:
	if owner.has("courier"):
		return "Versandt · $%d Warenwert" % owner.courier.value
	var risk := "%d %% Risiko, %d–%d %% der Ware zu verlieren." % [LOSS_CHANCE,LOSS_MIN,LOSS_MAX]
	return risk+"\n"+str(owner.courier_receipt) if owner.has("courier_receipt") else risk


# The shipment belongs to the property. Wait for the owner's wallet if offline.
func _settle_couriers() -> void:
	if not multiplayer.is_server():
		return
	var changed := false
	for key in world.property_owners:
		var owner: Dictionary = world.property_owners[key]
		if not owner.has("courier") or world.clock.seconds()<owner.courier.deadline:
			continue
		for player in world.players.get_children():
			var peer: int = player.get_multiplayer_authority()
			if not world.furniture.can_order(peer,key) or not world.market.accounts.has(peer):
				continue
			var shipment: Dictionary = owner.courier
			var delivered := roundi(shipment.value*(100-shipment.loss)/100.0)
			var fee := roundi(delivered*COURIER_FEE/100.0)
			var payout := delivered-fee
			owner.erase("courier")
			owner.courier_receipt = "Kurier +$%d · Verlust %d %% · Gebühr $%d" % [payout,shipment.loss,fee]
			var wallet: Dictionary = world.market.account(peer)
			wallet.money += payout
			world.market._publish(peer,wallet)
			world.market._workshop_feedback(peer,owner.courier_receipt)
			changed = true
			break
	if changed:
		world.furniture._sync()


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_tick -= delta
	var check := _tick<=0.0
	if check:
		_tick = 0.2
		_settle_couriers()
	if jobs.is_empty():
		return
	for peer in jobs.keys():
		var job: Dictionary = jobs[peer]
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if not player or player.health<=0 or not world.furniture.can_order(peer,job.key):
			if multiplayer.is_server():
				finish(peer)
			continue
		if job.phase=="raid":
			if check or world.players.get_children().any(func(p):return p.global_position.distance_squared_to(job.target)<2500):
				_defend(peer,delta)
		elif job.phase=="return":
			var crate: Node3D = _markers[peer]
			crate.visible = player.car_pose<0.03
			crate.global_transform = player.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,0.12,-0.65))
		if check and multiplayer.is_server():
			_advance(peer,player)


func _defend(peer: int, delta: float) -> void:
	for actor in _guards[peer]:
		if actor.health<=0:
			continue
		var nearest := 45.0
		var target := 0
		for player in world.players.get_children():
			var gap: float = actor.global_position.distance_to(player.global_position)
			if player.health>0 and gap<nearest:
				target = player.get_multiplayer_authority()
				nearest = gap
		if target:
			actor.defense_peer = target
			actor.defense_until = world.clock.seconds()+1.0
			world.population.react_with_sidearm(actor,delta)
		else:
			actor.armed = false
			actor.pose(delta,Vector3.ZERO,"Bewacht die Fracht",false)


func _advance(peer: int, player: Node3D) -> void:
	var job: Dictionary = jobs[peer]
	if _expired(peer,job):
		return
	var owner: Dictionary = world.property_owners[job.key]
	if job.phase=="return" and world.furniture.home_for(peer)==job.key:
		_settle(owner)
		owner.supplies = CAPACITY
		world.furniture._sync()
		world.market._workshop_feedback(peer,"Vorräte aufgefüllt.")
		finish(peer)
	elif job.phase=="deliver":
		var site: Node3D = world.city.estate_listings[job.key]
		if not job.chase and player.global_position.distance_to(site.global_position)>=CHASE_DISTANCE:
			job.chase = true
			_publish(peer,job)
		if job.chase and world.clock.seconds()>=_next_wave.get(peer,0.0):
			world.population.maintain_delivery_chase(peer,player.global_position,CHASE_TAG)
			_next_wave[peer] = world.clock.seconds()+5.0
		if job.chase and player.global_position.distance_to(job.target)<=4.0:
			_settle(owner)
			var wallet: Dictionary = world.market.account(peer)
			var payout: int = owner.stock_value
			wallet.money += payout
			owner.stock = 0
			owner.stock_value = 0
			world.market._publish(peer,wallet)
			world.furniture._sync()
			world.market._workshop_feedback(peer,"Lieferung abgeschlossen · $%d" % payout)
			finish(peer)


func objective(peer: int, player: Node3D) -> String:
	if not jobs.has(peer):
		return ""
	var job: Dictionary = jobs[peer]
	return countdown(job)+"  ·  "+_objective_text(peer,player,job)


func _objective_text(peer: int, player: Node3D, job: Dictionary) -> String:
	var distance := roundi(player.global_position.distance_to(job.target))
	if job.phase=="raid":
		var left: int = _guards[peer].filter(func(a): return a.health>0).size()
		if left>0:
			return "Frachtwachen ausschalten · %d übrig · %d m" % [left,distance]
		if player.global_position.distance_to(job.target)<=2.8 and player.car_pose<=0.03:
			return "[%s] Vorratskiste aufnehmen" % preload("res://keybindings.gd").display_name(&"interact")
		return "Vorratskiste holen · %d m" % distance
	if job.phase=="return":
		return "Kiste ins Lagerhaus bringen · %d m" % distance
	return ("Verfolgung · Übergabe in %d m" if job.chase else "Lieferung · Übergabe in %d m") % distance
