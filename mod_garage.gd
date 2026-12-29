extends Node3D
## Lackierwerkstatt am Ende einer Gasse (Platz: county_city.gd → mod_garage). Wer mit einem Auto hineinfährt und
## anhält, wird eingeschlossen: Tor runter, Licht an, dann öffnet sich die Lackierung (paint_view.gd). Der Host
## entscheidet, wer drin ist, und rechnet ab.

const Props := preload("res://prop_mesh.gd")
const Merge := preload("res://static_merge.gd")
const Kit := preload("res://paint_kit.gd")
const Mods := preload("res://car_mods.gd")
const Sounds := preload("res://field_audio.gd")
const PRICE := 150
## Einbau je Anbauteil.
const MOUNT := 60
const DEPTH := 8.8
const WIDTH := 6.6
const DOOR := Vector2(4.9,2.95)
const CLOSE_TIME := 1.1

var world: Node3D
var ready_to_use := false
## Wer gerade lackiert, 0 = frei.
var peer := 0
var car_path := NodePath()
var _closed := 0.0
var _lit := 0.0
var _opened_view := false
var _wait := 0.0
## Dieser Wagen muss erst wieder herausfahren.
var _done_car: Node3D
var _door: Node3D
var _door_body: StaticBody3D
var _door_shape: CollisionShape3D
var _lamps: Array[OmniLight3D] = []
var _tubes: StandardMaterial3D
var _alley_lamp: OmniLight3D


func setup(host: Node3D) -> void:
	world = host
	var place: Dictionary = world.city.mod_garage
	if place.is_empty():
		return
	var at: Vector2 = place.axis+place.forward*(place.back+DEPTH)
	position = Vector3(at.x,place.building.position.y,at.y)
	rotation.y = atan2(place.forward.x,place.forward.y)
	_build(place.front-place.back-DEPTH,-place.side)
	ready_to_use = true
	var painter := preload("res://merchant_stand.gd").new()
	painter.name = "Neonfuchs"
	add_child(painter)
	painter.setup(world,"paint")
	painter.position = Vector3(WIDTH*0.5-0.75,0.08,-3.4)
	painter.rotation.y = PI*0.62


## Stelle in der Gasse vor dem Tor, für Karte und Tests.
func approach() -> Vector3:
	return to_global(Vector3(0,0.1,5.5))


func _solid(body: StaticBody3D, look: Node3D, size: Vector3, at: Vector3, surface: Material) -> void:
	Props.box(look,size,at,surface)
	Props.solid_box(body,size,at)


## alley: Länge der Gasse vor dem Tor. house: auf welcher Seite (x) das Haus steht.
func _build(alley: float, house: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Werkstatt"
	add_child(body)
	var look := Node3D.new()
	add_child(look)
	var brick := Props.material("#6d4438",0.0,0.92)
	var brick_dark := Props.material("#55342c",0.0,0.95)
	var concrete := Props.material("#6e7274",0.0,0.95)
	var inner := Props.material("#8d9698",0.0,0.85)
	var dark := Props.material("#1d2225",0.2,0.7)
	var steel := Props.material("#7f898d",0.45,0.45)
	var tar := Props.material("#3b3e41",0.0,0.97)
	var half := WIDTH*0.5
	# Boden: Gasse und Werkstatt auf einer Höhe mit dem Gehweg.
	_solid(body,look,Vector3(WIDTH+0.5,0.13,alley),Vector3(0,0.015,alley*0.5),tar)
	_solid(body,look,Vector3(WIDTH+0.5,0.13,DEPTH),Vector3(0,0.015,-DEPTH*0.5),concrete)
	for x in 6:
		for z in 8:
			if (x+z)%2==0:
				Props.box(look,Vector3(1.0,0.006,1.0),Vector3(-2.5+x,0.083,-0.9-z*1.0),dark)
	# Werkstatt.
	for side in [-1,1]:
		_solid(body,look,Vector3(0.24,3.7,DEPTH),Vector3(side*(half+0.02),1.85,-DEPTH*0.5),brick)
		Props.box(look,Vector3(0.02,3.5,DEPTH-0.3),Vector3(side*(half-0.11),1.78,-DEPTH*0.5),inner)
		var wing := half-DOOR.x*0.5
		_solid(body,look,Vector3(wing,3.7,0.26),Vector3(side*(half-wing*0.5),1.85,-0.13),brick)
		for stripe in 6:
			Props.box(look,Vector3(0.16,0.24,0.02),Vector3(side*(DOOR.x*0.5+0.10),0.22+stripe*0.48,0.01),Props.material("#f2c21d") if stripe%2==0 else dark)
	_solid(body,look,Vector3(WIDTH+0.2,3.7,0.24),Vector3(0,1.85,-DEPTH+0.12),brick)
	Props.box(look,Vector3(WIDTH-0.2,3.5,0.02),Vector3(0,1.78,-DEPTH+0.25),inner)
	_solid(body,look,Vector3(DOOR.x+0.2,3.7-DOOR.y,0.30),Vector3(0,(3.7+DOOR.y)*0.5,-0.15),brick_dark)
	_solid(body,look,Vector3(WIDTH+0.7,0.18,DEPTH+0.5),Vector3(0,3.79,-DEPTH*0.5+0.05),dark)
	# Regal mit Farbdosen, Werkzeugwand, Kompressor.
	for shelf in 4:
		Props.box(look,Vector3(4.6,0.05,0.42),Vector3(0,0.70+shelf*0.56,-DEPTH+0.48),steel)
		for i in 11:
			var tint := Color(Kit.SWATCHES[(shelf*11+i*7)%Kit.SWATCHES.size()])
			Props.cylinder(look,0.115,0.26,Vector3(-2.05+i*0.41,0.86+shelf*0.56,-DEPTH+0.48),steel)
			Props.cylinder(look,0.119,0.16,Vector3(-2.05+i*0.41,0.86+shelf*0.56,-DEPTH+0.48),Props.material(tint.to_html(false)))
	Props.solid_box(body,Vector3(4.7,2.6,0.5),Vector3(0,1.3,-DEPTH+0.48))
	Props.box(look,Vector3(0.05,1.2,2.4),Vector3(-half+0.16,1.75,-4.6),Props.material("#8f6a42"))
	for i in 7:
		Props.box(look,Vector3(0.05,0.30+0.06*(i%4),0.07),Vector3(-half+0.21,1.78,-5.5+i*0.30),steel if i%2 else Props.material("#a83a2e"))
	Props.cylinder(look,0.27,1.0,Vector3(half-0.45,0.62,-6.9),Props.material("#b3382c")).rotation.x = PI*0.5
	Props.box(look,Vector3(0.34,0.30,0.42),Vector3(half-0.45,1.02,-6.8),dark)
	Props.solid_box(body,Vector3(0.6,1.2,1.1),Vector3(half-0.42,0.6,-6.9))
	# Musterkarten an der Wand.
	for i in 12:
		Props.box(look,Vector3(0.02,0.24,0.34),Vector3(half-0.14,1.35+(i/6)*0.32,-1.6-(i%6)*0.42),Props.material(Color(Kit.SWATCHES[(i*5+6)%Kit.SWATCHES.size()]).to_html(false)))
	# Gasse: Mauer gegenüber vom Haus, Müll, Kisten, Graffiti.
	var outer := -house*(half+0.02)
	_solid(body,look,Vector3(0.24,2.9,alley-1.2),Vector3(outer,1.45,(alley-1.2)*0.5),brick)
	Props.box(look,Vector3(0.34,0.10,alley-1.2),Vector3(outer,2.94,(alley-1.2)*0.5),concrete)
	for i in 9:
		var tint := Color(Kit.SWATCHES[(i*11+7)%Kit.SWATCHES.size()])
		var tag := Props.box(look,Vector3(0.02,0.35+0.10*(i%3),0.65+0.18*(i%4)),Vector3(outer+house*0.135,0.95+0.38*(i%3),2.0+i*0.72),Props.material(tint.to_html(false),0.0,0.9))
		tag.rotation.x = -0.18+0.09*(i%5)
	var bin := Vector3(outer+house*0.62,0,alley-4.6)
	_solid(body,look,Vector3(0.95,1.05,1.9),bin+Vector3.UP*0.62,Props.material("#2f5d3c",0.1,0.8))
	Props.box(look,Vector3(1.02,0.08,1.98),bin+Vector3.UP*1.18,dark)
	for i in 3:
		_solid(body,look,Vector3(0.62,0.55,0.62),Vector3(outer+house*0.50,0.36+0.56*(i/2),2.0+(i%2)*0.74),Props.material("#8f6a42"))
	Props.box(look,Vector3(2.2,0.004,1.5),Vector3(house*0.7,0.084,4.2),Props.material("#1b2229",0.5,0.08))
	# Neon über dem Tor und ein Pfeil an der Straße.
	var sign := Label3D.new()
	sign.text = "LACK & CHROM"
	sign.font_size = 72
	sign.pixel_size = 0.0065
	sign.outline_size = 10
	sign.modulate = Color("#ff7ad1")
	sign.outline_modulate = Color("#5a1140")
	sign.position = Vector3(0,3.33,0.04)
	sign.visibility_range_end = 120.0
	add_child(sign)
	var arrow := Label3D.new()
	arrow.text = "LACK ▼"
	arrow.font_size = 64
	arrow.pixel_size = 0.0075
	arrow.modulate = Color("#25c2c7")
	arrow.double_sided = true
	arrow.position = Vector3(outer+house*0.45,3.35,alley-1.4)
	arrow.visibility_range_end = 160.0
	add_child(arrow)
	Props.box(look,Vector3(1.7,0.06,0.06),Vector3(outer+house*0.45,3.02,alley-1.4),steel)
	# Leuchtröhren: aus, bis das Tor zu ist.
	_tubes = Props.material("#5b6468")
	_tubes.emission_enabled = true
	_tubes.emission = Color("#eaf6ff")
	_tubes.emission_energy_multiplier = 0.0
	for side in [-1,1]:
		for row in 2:
			var tube := Props.box(self,Vector3(0.12,0.06,2.6),Vector3(side*1.75,3.55,-2.5-row*3.6),_tubes)
			tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tube.visibility_range_end = 90.0
	for row in 2:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#eaf4ff")
		lamp.omni_range = 7.5
		lamp.light_energy = 0.0
		lamp.position = Vector3(0,3.1,-2.4-row*3.8)
		lamp.hide()
		add_child(lamp)
		_lamps.append(lamp)
	_alley_lamp = OmniLight3D.new()
	_alley_lamp.light_color = Color("#ff9ad8")
	_alley_lamp.omni_range = 7.0
	_alley_lamp.light_energy = 0.9
	_alley_lamp.position = Vector3(0,3.0,1.2)
	_alley_lamp.distance_fade_enabled = true
	_alley_lamp.distance_fade_begin = 45.0
	_alley_lamp.distance_fade_length = 15.0
	add_child(_alley_lamp)
	# Rolltor: hängt oben und wird nach unten länger.
	_door = Props.pivot(self,Vector3(0,DOOR.y,-0.22))
	for slat in 14:
		Props.box(_door,Vector3(DOOR.x,DOOR.y/14.0-0.012,0.05+0.02*(slat%2)),Vector3(0,-(slat+0.5)*DOOR.y/14.0,0),steel)
	_door_body = StaticBody3D.new()
	add_child(_door_body)
	_door_shape = Props.solid_box(_door_body,Vector3(DOOR.x,DOOR.y,0.16),Vector3(0,DOOR.y*0.5,-0.22))
	_door_shape.disabled = true
	Merge.merge(look)
	Merge.merge(_door)
	for part: GeometryInstance3D in look.find_children("*","GeometryInstance3D",true,false)+_door.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 170.0
	_pose_door()


func _pose_door() -> void:
	_door.scale.y = lerpf(0.05,1.0,smoothstep(0.0,1.0,_closed))
	_door_shape.disabled = _closed<0.35


## Steht der Wagen ganz in der Werkstatt?
func holds(car: Node3D) -> bool:
	if not is_instance_valid(car):
		return false
	var at := to_local(car.global_position)
	return absf(at.x)<1.7 and at.z<-2.9 and at.z>-6.6 and absf(at.y)<1.0


func _local() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id()))


func _process(delta: float) -> void:
	if not ready_to_use:
		return
	var goal := 1.0 if peer!=0 else 0.0
	if not is_equal_approx(_closed,goal):
		_closed = move_toward(_closed,goal,delta/CLOSE_TIME)
		_pose_door()
	var bright := 1.0 if peer!=0 and _closed>=0.999 else 0.0
	if not is_equal_approx(_lit,bright):
		_lit = move_toward(_lit,bright,delta*(1.6 if bright>0.0 else 3.0))
		# Die Röhren flackern beim Angehen.
		var glow := _lit if _lit>=0.7 or bright==0.0 else _lit*float(sin(_lit*70.0)>-0.2)
		_tubes.emission_energy_multiplier = glow*2.2
		for lamp in _lamps:
			lamp.visible = glow>0.01
			lamp.light_energy = glow*1.9
	if not world.in_game:
		return
	if multiplayer.is_server() and peer!=0:
		_watch()
	var player := _local()
	if not player:
		return
	var vehicle := player.vehicle as Node3D if is_instance_valid(player.vehicle) else null
	if peer==multiplayer.get_unique_id():
		if not _opened_view and _closed>=0.999 and _lit>=0.999 and holds(vehicle):
			_opened_view = true
			world.open_car_paint(vehicle,PRICE)
		return
	if is_instance_valid(_done_car) and not holds(_done_car):
		_done_car = null
	_wait = maxf(0.0,_wait-delta)
	if peer==0 and _wait<=0.0 and vehicle and vehicle!=_done_car and vehicle.get("driver_id")==multiplayer.get_unique_id() and holds(vehicle) and absf(vehicle.speed)<1.2 and world._active_panel==null:
		_wait = 1.5
		if multiplayer.is_server():
			_enter(multiplayer.get_unique_id())
		else:
			_request_enter.rpc_id(1)


## Host: Tor wieder auf, wenn der Fahrer tot, weg oder ausgestiegen ist.
func _watch() -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var car := get_node_or_null(car_path) as Node3D
	if not player or player.health<=0 or not holds(car) or car.driver_id!=peer or car.wrecked:
		_release()
	else:
		car.speed = 0.0


@rpc("any_peer","call_remote","reliable")
func _request_enter() -> void:
	if multiplayer.is_server():
		_enter(multiplayer.get_remote_sender_id())


func _enter(who: int) -> void:
	if peer!=0 or not world.in_game:
		return
	var car: Node3D = world.field_site.occupied_car(who)
	if not is_instance_valid(car) or not holds(car) or car.driver_id!=who or car.wrecked:
		return
	if not car.get("civilian_style") is String or car.is_in_group("player_helicopter") or car.is_in_group("two_wheeler") or car.is_in_group("player_tank") or str(car.get("emergency")) not in ["","<null>"] or car.is_in_group("army_vehicle"):
		_tell(who,"Dienstwagen lackieren wir hier nicht.")
		return
	_set_state(who,get_path_to(car))
	if not multiplayer.get_peers().is_empty():
		_set_state.rpc(who,get_path_to(car))


@rpc("authority","call_remote","reliable")
func _set_state(who: int, path: NodePath) -> void:
	if who==0 and peer==multiplayer.get_unique_id():
		_done_car = get_node_or_null(car_path) as Node3D
		if world.paint_view.visible:
			world._show_panel(null)
	if (who!=0)!=(peer!=0):
		Sounds.play_at(self,&"train_door",to_global(Vector3(0,1.6,0)),26.0,-5.0,0.8)
	peer = who
	car_path = path
	_opened_view = false


func _release() -> void:
	_set_state(0,NodePath())
	if not multiplayer.get_peers().is_empty():
		_set_state.rpc(0,NodePath())


## Fertig in der Garage. Leeres Ergebnis ist erlaubt: alles ab Werk. Neue Anbauteile kommen aus dem eigenen Inventar.
func finish(job: Dictionary, extras := {}) -> void:
	var car := get_node_or_null(car_path) as Node3D
	var player := _local()
	var wanted := Mods.clean(extras)
	if is_instance_valid(car) and player:
		for slot: StringName in wanted.keys():
			if wanted[slot]!=car.mods.get(slot,&"") and not player.gear.reserve_vehicle_part(wanted[slot]):
				wanted.erase(slot)
	if multiplayer.is_server():
		_settle(multiplayer.get_unique_id(),job,wanted)
	else:
		_request_settle.rpc_id(1,job,wanted)


## Preis, falls dieser Wagen noch niemandem gehört, sonst 0.
func price_for(car: Node3D) -> int:
	if car==world.field_site.car or car.has_meta("fleet_record") and world.market.account(multiplayer.get_unique_id()).get("vehicles",{}).has(str(car.get_meta("fleet_record"))):
		return 0
	return world.population.fleet.purchase_price(car)


func buy() -> void:
	if multiplayer.is_server():
		_buy(multiplayer.get_unique_id())
	else:
		_request_buy.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_buy() -> void:
	if multiplayer.is_server():
		_buy(multiplayer.get_remote_sender_id())


func _buy(who: int) -> void:
	var car := get_node_or_null(car_path) as Node3D
	if who!=peer or not is_instance_valid(car):
		return
	var cost: int = world.population.fleet.purchase_price(car)
	var error: String = world.population.fleet.buy(who,car)
	world.market._merchant_says(who,"sale" if error.is_empty() else "broke")
	_tell(who,"Gekauft für $%d. Steht jetzt in deiner Garage (Handy)." % cost if error.is_empty() else error)
	_release()


func cancel() -> void:
	if peer!=multiplayer.get_unique_id():
		return
	if multiplayer.is_server():
		_release()
	else:
		_request_leave.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _request_leave() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id()==peer:
		_release()


@rpc("any_peer","call_remote","reliable")
func _request_settle(job: Dictionary, extras: Dictionary) -> void:
	if multiplayer.is_server():
		_settle(multiplayer.get_remote_sender_id(),job,extras)


func _settle(who: int, job: Dictionary, extras: Dictionary) -> void:
	var wanted_mods := Mods.clean(extras)
	var car := get_node_or_null(car_path) as Node3D
	var added: Array[StringName] = []
	var removed: Array[StringName] = []
	if is_instance_valid(car):
		for slot: StringName in Mods.SLOTS:
			var old: StringName = car.mods.get(slot,&"")
			var new: StringName = wanted_mods.get(slot,&"")
			if old!=new:
				if new!=&"":
					added.append(new)
				if old!=&"":
					removed.append(old)
	if who!=peer or not is_instance_valid(car):
		# Zu spät: Die mitgeschickten Teile gehen zurück.
		for slot: StringName in wanted_mods:
			if not is_instance_valid(car) or car.mods.get(slot,&"")!=wanted_mods[slot]:
				world.market._hand_over(who,wanted_mods[slot],1)
		return
	var wanted := Kit.clean(job,Kit.ZONES.size())
	var painted: bool = wanted!=car.paint_job
	if painted or not added.is_empty() or not removed.is_empty():
		var cost := (PRICE if painted else 0)+MOUNT*added.size()
		world.market._merchant_says(who,"sale" if world.market.account(who).money>=cost else "broke")
		if cost==0 or world.market.pay(who,cost):
			car.set_mods(wanted_mods)
			if painted:
				car.set_paint_job(wanted)
			car._publish_condition()
			for id in removed:
				world.market._hand_over(who,id,1)
			_tell(who,"Fertig · $%d" % cost if cost>0 else "Teile abgebaut")
		else:
			for id in added:
				world.market._hand_over(who,id,1)
			_tell(who,"Nicht genug Geld. Das kostet $%d." % cost)
	_release()


func _tell(who: int, message: String) -> void:
	world.market._workshop_feedback(who,message)


func sync_peer(to: int) -> void:
	if peer!=0:
		_set_state.rpc_id(to,peer,car_path)


func reset_session() -> void:
	peer = 0
	car_path = NodePath()
	_opened_view = false
	_done_car = null
