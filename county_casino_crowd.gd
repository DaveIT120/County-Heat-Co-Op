extends Node3D

const Props := preload("res://prop_mesh.gd")
const Drinks := preload("res://casino_drinks.gd")
const Crew := preload("res://crew_model.gd")
const Colors := ["#743b55","#3b6170","#526449","#716184","#a17753","#363545"]
const ROUTES := [
	[Vector2(-3,12),Vector2(-3,-8),Vector2(0,-11),Vector2(0,12)],
	[Vector2(1,-11),Vector2(1,11),Vector2(-6,11),Vector2(-6,-11)],
	[Vector2(-9,-12),Vector2(9,-12),Vector2(9,-8),Vector2(-9,-8)]
]

var casino: Node
var site: Node3D
var _guests := {}
var _vip: Array[Dictionary] = []
var _floor := -1
var _check := 0.0
var _floor_visuals: Array
var _visible_floors := -1
var _patrons: Array[Dictionary] = []
var _walkers: Array[Dictionary] = []
var _players: Array[Dictionary] = []


func _ready() -> void:
	_floor_visuals = site.get_meta("casino_floor_visuals", [])


# The active camera can be at a table or in the entrance sequence, independent
# of the local player's floor. Visibility is local and never stops game logic.
func _update_floor_visibility(camera: Camera3D) -> void:
	var mask := -1
	if camera and site.inside_footprint(camera.global_position, -0.25):
		var eye: Vector3 = site.to_local(camera.global_position)
		if eye.y > 0.1 and eye.y < site.floor_height(site.storeys+1)-0.2:
			var level: int = site.floor_for(camera.global_position)
			mask = 1 << level
			# Allow views through the stairwell well before reaching the landing.
			if eye.x > site.footprint.x*0.5-site.STAIR_WIDTH-4.0 and absf(eye.z)<site.stair_run()*0.5+5.0:
				mask |= (mask << 1) | (mask >> 1)
	if mask == _visible_floors:
		return
	for level in _floor_visuals.size():
		if (mask ^ _visible_floors) & (1 << level):
			for visual in _floor_visuals[level]:
				visual.visible = (mask & (1 << level)) != 0
	_visible_floors = mask


# Only the cosmetic poses of distant seated guests run at a lower rate.
# Always pose newly streamed guests immediately and keep the shared clock.
func _pose_delta(record: Dictionary, eye: Vector3, delta: float) -> float:
	var actor: Node3D = record.actor
	var elapsed: float = record.get("pose_elapsed", 0.0) + delta
	if record.has("pose_elapsed") and eye.distance_squared_to(actor.global_position)>14.0*14.0 and elapsed<1.0/15.0:
		record.pose_elapsed = elapsed
		return 0.0
	record.pose_elapsed = 0.0
	return elapsed


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	_update_floor_visibility(camera)
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		_stream()
	if _floor<0:
		return
	var eye := camera.global_position if camera else Vector3.INF
	var now: float = casino.world.clock.seconds()
	for patron in _patrons:
		var step := _pose_delta(patron,eye,delta)
		if step>0:
			_update_patron(patron,now,step)
	for record in _vip:
		var step := _pose_delta(record,eye,delta)
		if step>0:
			_update_vip(record,now,step)
	for record in _walkers:
		_walk(record.guest,now)
		record.actor.transform = record.guest.node.transform
		record.actor.animate(delta,Vector2(0,-float(record.guest.speed)),true,0.0,0.0,0.0)
	for record in _players:
		record.wait -= delta
		var station: Node3D = record.station
		var in_use: bool = casino.current_station == casino.get_path_to(station)
		record.actor.visible = not in_use
		if station.game == 1 and not in_use:
			record.elapsed += delta
			if _pose_delta(record,eye,delta)>0:
				record.actor.slot_pose(record.elapsed,record.angry)
		if record.wait > 0.0 or casino.entry.transitioning() or in_use:
			continue
		record.wait = 4.0 + record.offset
		if station.game == 1:
			record.elapsed = 0.0
			record.angry = not record.angry
			var symbols := [0,1,2,3]
			symbols.shuffle()
			station.present({"symbols":symbols.slice(0,3)})
		else:
			station.present({"hand":[4,17],"dealer":[11,-1],"fresh":true})


# Keep the host's sight lines available even when only a client is on this floor.
# Meshes and animation stay local to the viewed floor.
func guests(level: int) -> Array:
	if not _guests.has(level):
		var records := []
		_guests[level] = records
		var y: float = site.floor_height(level)
		if level < site.storeys:
			for index in 4:
				var seat := Vector3(-site.footprint.x/2+2.10,y+0.80,4 if index<2 else -5)
				seat.z += -0.56 if index%2==0 else 0.56
				_guest(records,"vip",level*4+index,seat,-PI/2)
		if level==0:
			var bar: Node3D = casino.lounge
			for i in bar.STOOLS.size():
				if i not in bar.PLAYER_STOOLS:
					_guest(records,"bar",i,bar.position+Vector3(bar.STOOLS[i],0.88,1.02),0.12 if i%2==0 else -0.12)
		if level<site.storeys:
			for i in ROUTES.size():
				var walker := _guest(records,"walk",i,Vector3(0,y+0.86,0),0)
				walker.speed = 1.1 + i*0.25
			for i in 4:
				var game := 0 if i==3 else 1
				var station := site.get_node_or_null("CasinoStation_%d_%d_%d" % [level,game,1 if game==0 else i+2]) as Node3D
				if station:
					var at := station.transform * Vector3(0,0.70,-0.40 if game==1 else 0.12)
					var guest := _guest(records,"game",i,at,station.rotation.y)
					guest.station = station
	for guest in _guests[level]:
		if guest.kind=="vip":
			guest.node.rotation.y = -PI/2 + _conversation_turn(guest.index,_vip_time(guest.index,casino.world.clock.seconds()))
		elif guest.kind=="walk":
			_walk(guest,casino.world.clock.seconds())
	return _guests[level]


func _guest(records: Array, kind: String, index: int, at: Vector3, yaw: float) -> Dictionary:
	var marker := Node3D.new()
	add_child(marker)
	marker.position = at
	marker.rotation.y = yaw
	var guest := {"node":marker,"kind":kind,"index":index}
	records.append(guest)
	return guest


func _walk(guest: Dictionary, now: float) -> void:
	var route: Array = ROUTES[guest.index]
	var length := 0.0
	for i in route.size():
		length += route[i].distance_to(route[i-1])
	var offset := fposmod(now*guest.speed+guest.index*12.0,length)
	for i in route.size():
		var a: Vector2 = route[i]
		var b: Vector2 = route[(i+1)%route.size()]
		var span := a.distance_to(b)
		if offset<=span:
			var at := a.move_toward(b,offset)
			var heading := a.direction_to(b)
			guest.node.position.x = at.x
			guest.node.position.z = at.y
			var previous: Vector2 = route[i-1].direction_to(a)
			guest.node.rotation.y = lerp_angle(atan2(-previous.x,-previous.y),atan2(-heading.x,-heading.y),smoothstep(0.0,0.65,offset))
			return
		offset -= span


func _dress_vip(actor: Node3D,index: int) -> void:
	var gold := Props.material("#e3b659",0.6)
	var silk := Props.material("#f7eadd")
	var tie := Props.material("#8c2842")
	Props.box(actor._torso,Vector3(0.06,0.23,0.012),Vector3(0,0.26,-0.14),silk)
	Props.box(actor._torso,Vector3(0.12,0.042,0.024),Vector3(0,0.38,-0.15),tie)
	Props.box(actor._torso,Vector3(0.078,0.035,0.02),Vector3(0.143,0.32,-0.135),silk)
	Props.box(actor._forearms[0],Vector3(0.128,0.04,0.13),Vector3(0,-0.16,0),gold)
	_vip.append(cash_props(actor,index))


static func cash_props(actor: Node3D, index: int) -> Dictionary:
	var silk := Props.material("#f7eadd")
	var cash := Props.material("#7dba89")
	var ink := Props.material("#285844")
	var stack := Props.pivot(actor._torso,Vector3(-0.09,0.21,-0.32))
	Props.box(stack,Vector3(0.18,0.048,0.09),Vector3.ZERO,cash)
	Props.box(stack,Vector3(0.036,0.052,0.094),Vector3.ZERO,silk)
	var bill := Props.pivot(actor._torso,Vector3.ZERO)
	Props.box(bill,Vector3(0.174,0.005,0.086),Vector3.ZERO,cash)
	Props.box(bill,Vector3(0.052,0.007,0.05),Vector3.ZERO,ink)
	return {"actor":actor,"bill":bill,"stack":stack,"index":index}


# Partners share a conversation every 16 seconds and alternate solo activities.
func _vip_time(index: int, now: float) -> float:
	return fposmod(now+floori(index/2.0)*9.7,48.0)


func _conversation_turn(index: int, time: float) -> float:
	var t := fposmod(time,16.0)
	var weight := smoothstep(0,0.55,t)*(1.0-smoothstep(6.4,7.0,t))
	return (-1.0 if index%2==0 else 1.0)*weight*1.35


func _update_vip(record: Dictionary, now: float, delta: float) -> void:
	var actor: Node3D = record.actor
	var index: int = record.index
	var time := _vip_time(index,now)
	var t := fposmod(time,16.0)
	var activity := (floori(time/16.0)+index%2)%3
	record.stack.visible = t>=7 and activity==0
	record.bill.visible = false
	if t<7:
		var turn := _conversation_turn(index,time)
		var speaking := (floori(t/1.75)+index)%2==0
		var gesture := sin(fposmod(t,1.75)*PI/1.75) if speaking else 0.0
		actor.animate(delta,Vector2.ZERO,true,0,0,0)
		actor.stool_pose()
		actor._torso.rotation.y = turn*0.40
		actor._head.rotation.y = turn*0.60
		actor._head.rotation.x = sin(now*(7.0 if speaking else 4.6))*0.085
		actor._reach_hand(0,Vector3(-0.18,0.05+gesture*0.13,-0.26),1.0)
		actor._reach_hand(1,Vector3(0.16,0.06+gesture*0.28,-0.25-gesture*0.09),1.0)
	elif activity==0:
		_count_cash(record,now,delta)
	elif activity==1:
		var drink: int = [1,2,3,7][index%4]
		var sip := clampf((fposmod(t-7,4.5)-1.0)/Drinks.MENU[drink].duration,0,1)
		var left := int(Drinks.MENU[drink].sips) - int(t>=11.5)
		actor.bar_pose(delta,sip,StringName("lounge_%d_%d" % [drink,left]),0.0)
	else:
		var phase := fposmod(t-7,4.5)/4.5
		actor.animate(delta,Vector2.ZERO,true,0.0,0.0,0.0,0,0.0,&"",0.0,-1.0,
			Vector3.ZERO,Vector2(phase,-18.0),&"vip_cigar")
		actor.stool_pose()
		actor._reach_hand(0,Vector3(-0.18,0.04,-0.24),1.0)


static func _count_cash(record: Dictionary, now: float, delta: float) -> void:
	var actor: Node3D = record.actor
	var phase := fposmod(now*1.35+record.index*0.37,1.0)
	var pull := smoothstep(0.05,0.53,phase)
	var return_hand := smoothstep(0.62,1.0,phase)
	actor.animate(delta,Vector2.ZERO,true,-0.36,0,0)
	actor.stool_pose()
	actor._head.rotation.x = -0.43-0.09*sin(phase*TAU)
	actor._reach_hand(0,Vector3(-0.13,0.18,-0.31),1.0)
	var bill := Vector3(-0.09+0.22*pull,0.24+0.10*sin(pull*PI)-0.07*return_hand,-0.32)
	record.bill.position = bill
	record.bill.rotation.x = -0.46*pull
	record.bill.visible = phase<0.76
	actor._reach_hand(1,(bill+Vector3(0.075,0,0)).lerp(Vector3(-0.015,0.24,-0.32),return_hand),1.0)


func _update_patron(patron: Dictionary, now: float, delta: float) -> void:
	# The shared clock keeps the drink and fill level consistent across floor changes.
	var time: float = now+patron.offset
	var round_id := floori(time/32.0)
	if patron.round!=round_id:
		patron.round = round_id
		patron.index = posmod(hash([site.profile.seed,patron.seat,round_id]),Drinks.MENU.size())
	var drink: Dictionary = Drinks.MENU[patron.index]
	var interval := 28.0/float(drink.sips)
	var elapsed := fposmod(time,32.0)
	var consumed := floori(elapsed/interval)
	var phase := clampf((fposmod(elapsed,interval)-interval+drink.duration)/drink.duration,0,1)
	var glass: StringName = &""
	if consumed<drink.sips:
		glass = StringName("lounge_%d_%d" % [patron.index,drink.sips-consumed])
	var glance := sin(time*0.68)*0.32*(1.0-sin(phase*PI))
	patron.actor.bar_pose(delta,phase,glass,glance)


func _stream() -> void:
	var local := casino.world.players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	var next := -1
	if is_instance_valid(local) and local.health > 0 and site.inside_footprint(local.global_position,-0.10):
		var height: float = site.to_local(local.global_position).y
		var roof: float = site.floor_height(site.storeys+1)
		if height > 0.0 and height < roof:
			next = site.floor_for(local.global_position-Vector3.UP*0.68)
	if _floor == next:
		return
	_clear()
	_floor = next
	if _floor < 0:
		return
	for guest in guests(_floor):
		var index: int = guest.index
		var actor := _person(guest)
		actor.rotation.y = -PI/2 if guest.kind=="vip" else guest.node.rotation.y
		match guest.kind:
			"vip": _dress_vip(actor,index)
			"bar": _patrons.append({"actor":actor,"seat":index,"round":-1,"offset":index*4.37})
			"walk": _walkers.append({"actor":actor,"guest":guest})
			"game":
				actor.slot_pose(5.0,false)
				_players.append({"elapsed":5.0,"angry":index%2==0,"actor":actor,"station":guest.station,"wait":1.25+index*0.85,"offset":index*0.75})


func _person(guest: Dictionary) -> Node3D:
	var vip: bool = guest.kind=="vip"
	var index: int = guest.index+2 if guest.kind=="game" else guest.index
	var actor := Crew.new()
	actor.position = guest.node.position
	add_child(actor)
	actor.npc_render = true
	var suit: String = ["#202034","#56203b","#e6cc98","#153d39"][index%4] if vip else Colors[index%Colors.size()]
	# Stable by floor and seat, including after streaming back in on a client.
	var appearance := {"style":2 if vip else 1+index%2,"skin":index%5}
	if (index + _floor + int(guest.kind=="bar")) % 2 == 0:
		var variant := index/2 + _floor*3 + (2 if vip else 1 if guest.kind=="walk" else 0)
		suit = ["#8e2949","#1b665f","#5d3977","#253959","#bb7756"][variant%5]
		appearance.merge({"women_style":variant,"hair":(variant+index)%5,"cut":2,"pants":1,"face":1})
		appearance.style = 1
	actor.build(Color(suit),false,"",appearance)
	return actor


func _clear() -> void:
	for record in _players:
		var station: Node3D = record.station
		if casino.current_station != casino.get_path_to(station):
			station.clear_cards()
	_vip.clear()
	_patrons.clear()
	_players.clear()
	_walkers.clear()
	for actor in get_children():
		if not actor is Crew:
			continue
		remove_child(actor)
		actor.queue_free()
