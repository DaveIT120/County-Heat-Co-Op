extends Node3D
## Brände, die nicht von selbst ausgehen: Lodern mehrere Flammen dicht beieinander eine Weile, wird daraus ein Brand.
## Er wächst, frisst Holz und brennt, bis die Feuerwehr ihn löscht (oder nach vielen Minuten nichts mehr da ist).
## Der Host verwaltet alles, die Flammen selbst malt county_ordnance.gd, die Mannschaft führt county_population.gd.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const MOST := 3
const CATCH := 4.5
const BURNOUT := 420.0
## So viel Brand löscht ein Feuerwehrmann in einer Sekunde.
const WATER := 0.042

var world: Node3D
## {id, at, strength 0..1, since, peer, called}
var blazes: Array[Dictionary] = []
var _heat := {}
var _tick := 0.0
var _next := 0
var _spray_tick := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "Fires"


func reset_session() -> void:
	blazes.clear()
	_heat.clear()


func near(at: Vector3, reach: float) -> Dictionary:
	var best := {}
	var gap := reach
	for blaze in blazes:
		var there: float = blaze.at.distance_to(at)
		if there<gap:
			gap = there
			best = blaze
	return best


## Neuer Brand (Host).
func start(at: Vector3, peer := 0, strength := 0.45) -> void:
	if not multiplayer.is_server() or blazes.size()>=MOST or not near(at,7.0).is_empty():
		return
	_next += 1
	blazes.append({"id":_next,"at":at,"strength":strength,"since":world.clock.seconds(),"peer":peer,"called":-1.0})
	_share()


func water(blaze: Dictionary, seconds: float) -> void:
	if multiplayer.is_server():
		blaze.strength -= WATER*seconds


## Löschhubschrauber: Alles Feuer unter ihm bekommt einen Schwall ab.
func drop_water(from: Vector3) -> void:
	var below: Vector3 = world.population._ground(Vector2(from.x,from.z))
	for blaze in blazes:
		if Vector2(blaze.at.x-from.x,blaze.at.z-from.z).length()<9.0 and blaze.at.y<from.y:
			blaze.strength -= 0.34
			blaze["wet"] = world.clock.seconds()
	world.ordnance._all(world.ordnance.quench,[below,5.0])


func _share() -> void:
	if multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_receive.rpc(blazes)


@rpc("authority","call_remote","unreliable_ordered")
func _receive(list: Array) -> void:
	blazes.assign(list)


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,blazes)


func _physics_process(delta: float) -> void:
	if not world or not world.in_game or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	_catch()
	for blaze in blazes.duplicate():
		var age: float = now-float(blaze.since)
		if blaze.strength<=0.03 or age>BURNOUT:
			blazes.erase(blaze)
			world.ordnance._all(world.ordnance.quench,[blaze.at,4.2])
			_share()
			continue
		var watered: bool = now-float(blaze.get("wet",-9.0))<1.5
		if not watered:
			blaze.strength = minf(1.0,blaze.strength+0.006)
		_feed(blaze)
		if age>4.0 and (blaze.called<0.0 or now-blaze.called>75.0 and not _crew_near(blaze.at)):
			blaze.called = now
			world.population.report_fire(blaze.at)
	if not blazes.is_empty():
		_share()


## Wo mehrere Flammen dicht beieinander lange genug brennen, wird es ernst.
func _catch() -> void:
	var fires: Array = world.ordnance._fires
	var hot := {}
	for fire in fires:
		if not near(fire.at,6.0).is_empty():
			continue
		var close := 0
		for other in fires:
			close += int(fire.at.distance_squared_to(other.at)<3.2*3.2)
		if close>=4:
			var cell := Vector3i((fire.at/4.0).round())
			if not hot.has(cell):
				hot[cell] = fire
	for cell in _heat.keys():
		if not hot.has(cell):
			_heat.erase(cell)
	for cell in hot:
		_heat[cell] = float(_heat.get(cell,0.0))+0.5
		if _heat[cell]>=CATCH:
			_heat.erase(cell)
			start(hot[cell].at,int(hot[cell].peer))


func _feed(blaze: Dictionary) -> void:
	var count := ceili(blaze.strength*7.0)
	var spread: float = 0.5+2.3*blaze.strength
	var dice := RandomNumberGenerator.new()
	dice.seed = int(blaze.id)*977
	for i in count:
		var turn := dice.randf()*TAU
		var out := sqrt(dice.randf())*spread
		world.ordnance.ignite(blaze.at+Vector3(cos(turn)*out,0.4,sin(turn)*out),int(blaze.peer),6.0)
	if randf()<0.6:
		world.ordnance._all(world.ordnance._column,[blaze.at,blaze.strength])


func _crew_near(at: Vector3) -> bool:
	return world.population._dispatches.any(func(unit): return unit.role=="fire" and unit.approach.distance_to(at)<40.0) \
		or world.population._pending_units.any(func(unit): return unit.role=="fire")


# ---------------------------------------------------------------- Mannschaft (läuft auf jedem Rechner, löschen tut der Host)

## Ein Feuerwehrmann am Einsatzort. true: er ist beschäftigt.
func fight(data: Dictionary, man: Node3D, index: int, now: float, delta: float) -> bool:
	var blaze := near(data.approach,48.0)
	if blaze.is_empty():
		return false
	data.last_fire = now
	var turn: float = (data.car.global_position-blaze.at).signed_angle_to(Vector3.BACK,Vector3.UP)*-1.0+(index-1)*0.55
	var spot: Vector3 = blaze.at+Vector3(sin(turn),0,cos(turn))*(4.6+index*0.5)
	var gap: float = man.global_position.distance_to(blaze.at)
	if gap>8.5 or gap>5.4 and man.global_position.distance_to(spot)>1.2 and not _clear(man,blaze.at):
		_nozzle(man,false)
		man.pose(delta,world.population._follow_building_route(man,spot,4.4,delta,now),"Rennt zum Brand",false)
		return true
	man.response_look = blaze.at+Vector3.UP*0.5
	man.pose(delta,Vector3.ZERO,"Löscht",false)
	_nozzle(man,true)
	blaze["wet"] = now
	water(blaze,delta)
	var key := man.get_instance_id()
	_spray_tick[key] = float(_spray_tick.get(key,0.0))-delta
	if _spray_tick[key]<=0.0:
		_spray_tick[key] = 0.045
		var from: Vector3 = man.global_position-man.global_basis.z*0.75+Vector3.UP*1.16
		if world.ordnance._near_view(from,70.0):
			var to: Vector3 = blaze.at+Vector3(randf_range(-0.8,0.8),randf_range(0.1,0.9),randf_range(-0.8,0.8))
			var time := 0.42
			world.ordnance.puff(from,(to-from)/time+Vector3.UP*1.1,time,0.07,0.30,5,0.0)
			if randf()<0.35:
				world.ordnance.puff(to,Vector3(randf_range(-0.4,0.4),1.0,randf_range(-0.4,0.4)),1.3,0.25,0.9,3,0.5)
	return true


func _clear(man: Node3D, at: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(man.global_position+Vector3.UP*1.2,at+Vector3.UP*0.8,1)).is_empty()


## Strahlrohr in beiden Händen.
func _nozzle(man: Node3D, shown: bool) -> void:
	if not is_instance_valid(man.get("body")):
		return
	var tool := man.body.get_node_or_null("Strahlrohr") as Node3D
	if shown and not tool:
		tool = Node3D.new()
		tool.name = "Strahlrohr"
		man.body.add_child(tool)
		Props.cylinder(tool,0.028,0.42,Vector3.ZERO,Props.material("#c9a23c",0.6,0.35)).rotation.x = PI*0.5
		Props.cylinder(tool,0.040,0.07,Vector3(0,0,-0.21),Props.material("#1d2226",0.3,0.5)).rotation.x = PI*0.5
		var hose := Props.cylinder(tool,0.030,0.9,Vector3(0,-0.30,0.42),Props.material("#d8d2bd",0.0,0.9))
		hose.rotation.x = 0.95
		tool.position = Vector3(0.05,0.32,-0.40)
	if tool:
		tool.visible = shown
	if shown:
		man.body._reach_hand(1,Vector3(0.07,0.32,-0.26),1.0)
		man.body._reach_hand(0,Vector3(0.02,0.33,-0.46),1.0)
