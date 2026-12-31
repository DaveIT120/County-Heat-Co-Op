extends Node3D
## Tanken an jeder Zapfsäule: aussteigen, [Benutzen] an der Säule, der Schlauch hängt am nächsten Wagen und füllt, bis
## der Tank voll ist, das Geld ausgeht oder man weggeht. Abgerechnet wird laufend beim Host.

const Sounds := preload("res://field_audio.gd")
const Props := preload("res://prop_mesh.gd")
const SPEED := 7.0
## Dollar je Prozent
const PRICE := 0.9
const REACH := 2.5
const HOSE := 5.6

var world: Node3D
var _pumps := PackedVector3Array()
## Spieler -> {car, pump, paid, due, from, node}; auf allen Rechnern, Geld nur beim Host
var filling := {}
var _tick := 0.0


func setup(host: Node3D) -> void:
	world = host
	name = "FuelStations"


func reset_session() -> void:
	for peer in filling.keys():
		_stop(peer)


func pumps() -> PackedVector3Array:
	if _pumps.is_empty():
		for site in world.city.buildings:
			if site.get_meta("kind","")=="fuel":
				for side in [-1.0,1.0]:
					_pumps.append(site.to_global(Vector3(side*4.0,0.1,site.footprint.y*0.5+6.2)))
	return _pumps


func _pump_near(at: Vector3) -> Vector3:
	for pump in pumps():
		if absf(pump.y-at.y)<2.5 and Vector2(pump.x-at.x,pump.z-at.z).length()<REACH:
			return pump
	return Vector3.INF


func _car_near(pump: Vector3) -> Node3D:
	var best: Node3D = null
	var nearest := HOSE
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		if not "fuel" in car or not "condition" in car or car.wrecked or car.get("pedal") or absf(car.speed)>0.6:
			continue
		var gap: float = car.global_position.distance_to(pump)
		if gap<nearest:
			nearest = gap
			best = car
	return best


func offers(player: CharacterBody3D) -> Array:
	var peer := player.get_multiplayer_authority()
	if filling.has(peer):
		return [{"id":"stop","text":"Zapfhahn einhängen · %d %% · $%d" % [roundi(filling[peer].car.fuel) if is_instance_valid(filling[peer].car) else 0,ceili(filling[peer].paid)],"sign":"drop"}]
	if player.car_pose>0.03 or world.city==null:
		return []
	var pump := _pump_near(player.global_position)
	if not pump.is_finite():
		return []
	var car := _car_near(pump)
	if not car:
		return [{"id":"none","text":"Zapfsäule: Stell deinen Wagen daneben","sign":"drop"}]
	if car.fuel>=99.5:
		return [{"id":"none","text":"Der Tank ist voll","sign":"drop"}]
	return [{"id":"start","text":"Tanken (%d %% · voll für $%d)" % [roundi(car.fuel),ceili((100.0-car.fuel)*PRICE)],"sign":"drop"}]


func act(_player: CharacterBody3D, id: String) -> void:
	if id=="none":
		return
	if multiplayer.is_server():
		_ask(multiplayer.get_unique_id(),id=="start")
	else:
		_request.rpc_id(1,id=="start")


@rpc("any_peer","call_remote","reliable")
func _request(on: bool) -> void:
	if multiplayer.is_server():
		_ask(multiplayer.get_remote_sender_id(),on)


func _ask(peer: int, on: bool) -> void:
	if not on:
		_end(peer)
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or filling.has(peer):
		return
	var pump := _pump_near(player.global_position)
	var car := _car_near(pump) if pump.is_finite() else null
	if not car or car.fuel>=99.5 or filling.values().any(func(job): return job.car==car):
		return
	if world.market.account(peer).money<1:
		world.traffic_stops._tell(peer,"Kein Geld, kein Sprit.")
		return
	_start(peer,car.get_path(),pump)
	if not multiplayer.get_peers().is_empty():
		_start.rpc(peer,car.get_path(),pump)


@rpc("authority","call_remote","reliable")
func _start(peer: int, path: NodePath, pump: Vector3) -> void:
	var car := get_node_or_null(path) as Node3D
	if not car:
		return
	_stop(peer)
	var hose := MeshInstance3D.new()
	var side: Vector3 = car.global_basis.x*(1.0 if car.to_local(pump).x>0.0 else -1.0)
	var from := pump+Vector3.UP*1.25+pump.direction_to(car.global_position).slide(Vector3.UP).normalized()*0.42
	var to: Vector3 = car.global_position+side*0.92+car.global_basis.z*1.25+Vector3.UP*0.42
	hose.mesh = _tube(from,to)
	hose.material_override = Props.material("#17191b")
	hose.top_level = true
	add_child(hose)
	hose.global_transform = Transform3D.IDENTITY
	filling[peer] = {"car":car,"pump":pump,"paid":0.0,"due":0.0,"from":car.global_position,"node":hose,"gurgle":0.0}
	Sounds.play_at(self,&"latch",pump+Vector3.UP,12.0,-6.0,0.9)


## Durchhängender Schlauch als vierkantige Röhre.
static func _tube(from: Vector3, to: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for i in 13:
		var t := i/12.0
		var at := from.lerp(to,t)-Vector3.UP*sin(t*PI)*0.55
		at.y = maxf(at.y,minf(from.y,to.y)-0.36)
		var way := (to-from).slide(Vector3.UP).normalized()
		var wide := way.cross(Vector3.UP)*0.025
		rings.append([at+wide,at+Vector3.UP*0.025,at-wide,at-Vector3.UP*0.025])
	for i in 12:
		for side in 4:
			var a: Vector3 = rings[i][side]
			var b: Vector3 = rings[i][(side+1)%4]
			var c: Vector3 = rings[i+1][side]
			var d: Vector3 = rings[i+1][(side+1)%4]
			for point in [a,b,c,b,d,c]:
				tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


func _end(peer: int) -> void:
	if not filling.has(peer):
		return
	var job: Dictionary = filling[peer]
	if job.paid>0.0:
		world.traffic_stops._tell(peer,"Getankt für $%d." % ceili(job.paid))
	if is_instance_valid(job.car):
		job.car._publish_condition()
	_stop(peer)
	if not multiplayer.get_peers().is_empty():
		_stop.rpc(peer)


@rpc("authority","call_remote","reliable")
func _stop(peer: int) -> void:
	if filling.has(peer):
		var job: Dictionary = filling[peer]
		if is_instance_valid(job.node):
			job.node.queue_free()
		Sounds.play_at(self,&"latch_shut",job.pump+Vector3.UP,12.0,-8.0,1.0)
		filling.erase(peer)


func _physics_process(delta: float) -> void:
	if filling.is_empty():
		return
	_tick -= delta
	var tell := _tick<=0.0
	if tell:
		_tick = 0.5
	for peer in filling.keys():
		var job: Dictionary = filling[peer]
		job.gurgle -= delta
		if job.gurgle<=0.0:
			job.gurgle = 1.3
			Sounds.play_at(self,&"slosh",job.pump+Vector3.UP,10.0,-12.0,0.8)
		if not multiplayer.is_server():
			job.paid += delta*SPEED*PRICE
			continue
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		var car: Node3D = job.car if is_instance_valid(job.car) else null
		if not player or not car or player.health<=0 or player.car_pose>0.03 or player.global_position.distance_to(job.pump)>7.0 or car.global_position.distance_to(job.from)>0.8 or car.wrecked or car.fuel>=100.0:
			_end(peer)
			continue
		var more := minf(SPEED*delta,100.0-car.fuel)
		job.due += more*PRICE
		var whole := floori(job.due)
		if whole>0:
			if not world.market.pay(peer,whole):
				world.traffic_stops._tell(peer,"Das Geld ist alle.")
				_end(peer)
				continue
			job.due -= whole
			job.paid += whole
		car.fuel = minf(100.0,car.fuel+more)
		if tell:
			car._publish_condition()
