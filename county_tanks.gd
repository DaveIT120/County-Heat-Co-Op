extends Node3D
## Sechster Stern: Panzer. Sie kommen über die Straße, drehen den Turm und schießen schnelle Granaten, denen man
## ausweichen kann (county_ordnance.gd). Nur Explosionen beschädigen sie. Der Host fährt, die anderen sehen zu.

const Props := preload("res://prop_mesh.gd")
const Merge := preload("res://static_merge.gd")
const Sounds := preload("res://field_audio.gd")
const MOST := 2
const REPLACE := 45.0
const PACE := 7.5
## Panzerung: ein direkter Raketentreffer kostet 160, eine Explosion daneben 60, eine Panzergranate das Doppelte.
const HEALTH := 1000
## So lange schiebt ein Panzer ein Auto vor sich her, bis es zerdrückt ist und explodiert.
const CRUSH := 0.75
const RANGE := 85.0
const RELOAD := 5.0
const WARN := 1.0

var world: Node3D
## Nummer -> {body, turret, barrel, peer, path, health, aim, load, seen, wreck, lamp, at, yaw, look, stuck}
var units := {}
var _next := 1
var _ready_at := {}
var _tick := 0.0
var _send := 0.0
var heavy := false
var _shoved := {}


func setup(host: Node3D) -> void:
	world = host
	name = "Tanks"


func reset_session() -> void:
	for id in units.keys():
		_gone(id)
	units.clear()
	_ready_at.clear()


func _all(method: Callable, args: Array) -> void:
	method.callv(args)
	if not multiplayer.get_peers().is_empty():
		method.rpc.callv(args)


func sync_peer(peer: int) -> void:
	for id in units:
		_arrive.rpc_id(peer,id,units[id].body.global_position,units[id].body.rotation.y,units[id].peer)


func _player(peer: int) -> CharacterBody3D:
	return world.players.get_node_or_null(str(peer))


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	if multiplayer.is_server():
		_tick -= delta
		if _tick<=0.0:
			_tick = 1.0
			_manage()
		for id in units.keys():
			_drive(id,units[id],delta)
		_send -= delta
		if _send<=0.0 and not units.is_empty() and not multiplayer.get_peers().is_empty():
			_send = 0.12
			var state := []
			for id in units:
				state.append([id,units[id].body.global_position,units[id].body.rotation.y,units[id].look,units[id].aim])
			_receive.rpc(state)
	for id in units:
		_show(units[id],delta)


func _manage() -> void:
	var now: float = world.clock.seconds()
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var mine: Array = units.keys().filter(func(id): return units[id].peer==peer and not units[id].wreck)
		if world.crime.wanted(peer)<6 or player.health<=0:
			for id in mine:
				units[id].leaving = true
			continue
		if mine.size()<MOST and now>=float(_ready_at.get(peer,0.0)):
			var start := _entry(player)
			if start.is_empty():
				continue
			_ready_at[peer] = now+(12.0 if mine.is_empty() else REPLACE)
			_next += 1
			_all(_arrive,[_next,start.at,start.yaw,peer])
	for id in units.keys():
		var unit: Dictionary = units[id]
		var far := INF
		for player in world.players.get_children():
			far = minf(far,player.global_position.distance_to(unit.body.global_position))
		if unit.get("leaving",false) and far>70.0 or unit.wreck and now>unit.wreck_until and far>25.0 or far>330.0:
			_all(_gone,[id])
			units.erase(id)


## Ein Stück Straße in passender Entfernung, von dem aus ein Weg zum Spieler führt.
func _entry(player: Node3D) -> Dictionary:
	var goal := Vector2(player.global_position.x,player.global_position.z)
	for attempt in 8:
		var turn := randf()*TAU
		var from := goal+Vector2.from_angle(turn)*randf_range(105.0,140.0)
		var route: Array = world.population.roads.travel.route(from,goal)
		if route.size()<3:
			continue
		var at: Vector2 = route[0].at
		var gap := at.distance_to(goal)
		if gap<70.0 or gap>190.0 or units.values().any(func(unit): return Vector2(unit.body.global_position.x,unit.body.global_position.z).distance_to(at)<16.0):
			continue
		var next: Vector2 = route[1].at
		var way := at.direction_to(next)
		return {"at":world.population._ground(at),"yaw":atan2(-way.x,-way.y)}
	return {}


@rpc("authority","call_remote","reliable")
func _arrive(id: int, at: Vector3, yaw: float, peer: int) -> void:
	if units.has(id):
		return
	var body := AnimatableBody3D.new()
	body.name = "Tank%d" % id
	body.sync_to_physics = false
	body.set_meta("tank",id)
	add_child(body)
	body.global_position = at
	body.rotation.y = yaw
	Props.solid_box(body,Vector3(3.3,1.35,6.2),Vector3(0,0.85,0))
	var parts := _build(body)
	Props.solid_box(body,Vector3(2.1,0.75,2.6),Vector3(0,1.95,0.2))
	units[id] = {"body":body,"turret":parts[0],"barrel":parts[1],"peer":peer,"path":[],"health":HEALTH,"look":yaw,"aim":-1.0,"load":3.0,"wreck":false,
		"wreck_until":0.0,"at":at,"yaw":yaw,"stuck":0.0,"plan":0.0,"kick":0.0,"smoke":0.0,"roll":0.0}
	Sounds.play_at(self,&"heist_van_rear",at,120.0,2.0,0.55)


@rpc("authority","call_remote","unreliable_ordered")
func _receive(state: Array) -> void:
	for row in state:
		if units.has(row[0]):
			var unit: Dictionary = units[row[0]]
			unit.at = row[1]
			unit.yaw = row[2]
			unit.look = row[3]
			unit.aim = row[4]


@rpc("authority","call_remote","reliable")
func _gone(id: int) -> void:
	if units.has(id):
		units[id].body.queue_free()
		units.erase(id)


# ---------------------------------------------------------------- Fahren und Schießen (Host)

func _drive(id: int, unit: Dictionary, delta: float) -> void:
	if unit.wreck:
		return
	var body: AnimatableBody3D = unit.body
	var player := _player(unit.peer)
	var leaving: bool = unit.get("leaving",false) or not player
	var target: Vector3 = player.global_position if player else body.global_position+body.global_basis.z*60.0
	var eye := body.global_position+Vector3.UP*2.3
	var gap := eye.distance_to(target)
	unit.seen = not leaving and player.health>0 and gap<RANGE and _clear(body,eye,target,player) and not world.ordnance.smoked(eye,target)
	# Fahren: der Straße nach bis in Schussweite.
	unit.plan -= delta
	if unit.plan<=0.0:
		unit.plan = 3.0
		var goal := Vector2(target.x,target.z) if not leaving else Vector2(body.global_position.x,body.global_position.z)+Vector2(body.global_basis.z.x,body.global_basis.z.z)*150.0
		var here := Vector2(body.global_position.x,body.global_position.z)
		var points: Array = []
		for hop in world.population.roads.travel.route(here,goal):
			if hop.at.distance_to(here)>6.0 or not points.is_empty():
				points.append(hop.at)
		unit.path = points
	var speed := 0.0
	if not unit.path.is_empty() and (leaving or not unit.seen or gap>32.0):
		var next: Vector2 = unit.path[0]
		var here := Vector2(body.global_position.x,body.global_position.z)
		if here.distance_to(next)<4.0:
			unit.path.pop_front()
		else:
			var way := here.direction_to(next)
			var want := atan2(-way.x,-way.y)
			var off := angle_difference(body.rotation.y,want)
			body.rotation.y += clampf(off,-0.85*delta,0.85*delta)
			speed = PACE*clampf(1.2-absf(off)*1.3,0.0,1.0)
	if speed>0.0:
		var step := -body.global_basis.z*speed*delta
		var ground: Vector3 = world.population._ground(Vector2(body.global_position.x+step.x,body.global_position.z+step.z))
		var ahead := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye-Vector3.UP*1.2,eye-Vector3.UP*1.2-body.global_basis.z*(3.6+speed*0.12),1,[body.get_rid()]))
		plough(body,-body.global_basis.z,speed,delta,0)
		var car := ahead.get("collider") as Node3D
		if ahead.is_empty() or car and car.is_in_group("county_vehicle") or ground.y>body.global_position.y+0.1:
			body.global_position = Vector3(body.global_position.x+step.x,lerpf(body.global_position.y,ground.y,1.0-exp(-8.0*delta)),body.global_position.z+step.z)
			unit.stuck = 0.0
		else:
			unit.stuck += delta
			if unit.stuck>2.5 and not unit.path.is_empty():
				unit.stuck = 0.0
				unit.path.pop_front()
		for actor in get_tree().get_nodes_in_group("county_actor") if Engine.get_physics_frames()%6==0 else []:
			var local: Vector3 = body.to_local(actor.global_position)
			if absf(local.x)<1.75 and local.z<-1.0 and local.z>-3.9 and actor.health>0 and not actor.uniform:
				actor.hit_by_vehicle(body,-body.global_basis.z,16.0)
	# Turm und Schuss.
	unit.load = maxf(0.0,unit.load-delta)
	if unit.seen:
		var flat := target-body.global_position
		var want := atan2(-flat.x,-flat.z)
		unit.look = rotate_toward(unit.look,want,1.15*delta)
		if unit.aim<0.0 and unit.load<=0.0 and absf(angle_difference(unit.look,want))<0.05 and gap>9.0:
			unit.aim = WARN
	elif unit.aim<0.0:
		unit.look = rotate_toward(unit.look,body.rotation.y,0.5*delta)
	if unit.aim>=0.0:
		unit.aim -= delta
		if unit.aim<0.0:
			unit.aim = -1.0
			unit.load = RELOAD
			var muzzle: Vector3 = unit.barrel.global_transform*Vector3(0,0,-3.7)
			var at := target-Vector3.UP*0.35
			_all(_fire,[id])
			world.ordnance.launch(0,&"tank",muzzle,muzzle.direction_to(at))


## Autos vor der Kette (Host): Sie werden geschoben, an Wänden oder nach kurzer Zeit zerdrückt und explodieren. Wracks rutschen zur
## Seite. Rückgabe: Tempo-Anteil, der dem Panzer bleibt.
func plough(body: PhysicsBody3D, way: Vector3, speed: float, delta: float, peer: int) -> float:
	var kept := 1.0
	var now: float = world.clock.seconds()
	var flat := way.slide(Vector3.UP).normalized()
	var side := flat.cross(Vector3.UP)
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		if car==body or car.is_in_group("player_tank") or not car.has_method("_update_damage_state"):
			continue
		var offset: Vector3 = car.global_position-body.global_position
		if offset.length_squared()>64.0 or absf(offset.y)>1.8:
			continue
		# Ausdehnung des Wagens längs und quer zur Fahrtrichtung
		var nose: Vector3 = -car.global_basis.z
		var along := absf(nose.dot(flat))
		var length := 2.6 if car.get("civilian_style")=="bigvan" else 1.1 if car.is_in_group("two_wheeler") else 2.05
		var across := sqrt(maxf(0.0,1.0-along*along))
		var deep := along*(length+0.12)+across*1.02
		var wide := along*1.0+across*length
		var front := offset.dot(flat)
		var beside := offset.dot(side)
		var inside := 3.25+deep-front
		if front<0.5 or inside<=-speed*delta or absf(beside)>1.62+wide:
			continue
		car.add_collision_exception_with(body)
		var id: int = car.get_instance_id()
		var entry: Dictionary = _shoved.get(id,{"time":0.0,"last":now})
		if now-float(entry.last)>1.5:
			entry.time = 0.0
		entry.last = now
		entry.time += delta
		_shoved[id] = entry
		car.set_meta("blame",peer)
		if is_instance_valid(car.get("traffic_driver")):
			world.population.road_traffic.kill_driver(car,peer,car.global_position+Vector3.UP,body.global_position+Vector3.UP,3,false)
		var push := flat*maxf(0.0,inside+speed*delta)
		if car.wrecked or entry.time>0.35:
			push += side*(1.0 if beside>=0.0 else -1.0)*speed*delta*0.55
		var from: Vector3 = car.global_position
		var hit: KinematicCollision3D = car.move_and_collide(push,false,0.02)
		car.global_position.y = lerpf(car.global_position.y,world.population._ground(Vector2(car.global_position.x,car.global_position.z)).y,minf(1.0,delta*8.0))
		if absf(beside)>0.35:
			car.rotation.y += signf(beside)*-speed*0.05*delta
			car.set("_heading",car.horizontal_heading())
		var pinned: bool = hit!=null and from.distance_to(car.global_position)<push.length()*0.4
		if not car.wrecked:
			kept = minf(kept,0.985)
			car.condition.x = maxf(1.0,car.condition.x-delta*100.0/CRUSH)
			if Engine.get_physics_frames()%8==0:
				for i in 3:
					world.ordnance.puff(body.global_position+flat*3.3+Vector3(0,0.5,0)+side*randf_range(-1,1),Vector3(randf_range(-2,2),randf_range(1,3),randf_range(-2,2)),0.4,0.05,0.02,4,1.0)
			if entry.time>=CRUSH or pinned and entry.time>0.2:
				car.condition.x = 0.0
				car._update_damage_state(0.0)
				car._publish_condition()
				if peer>0 and world.players.has_node(str(peer)):
					world.population.gunshot(car.global_position,peer)
		elif pinned or entry.time>4.0:
			car._hide_wreck()
			car._publish_condition()
			_shoved.erase(id)
		if not multiplayer.get_peers().is_empty() and Engine.get_physics_frames()%5==0 and car.is_inside_tree():
			_slide.rpc(car.get_path(),car.global_transform)
	return kept


@rpc("authority","call_remote","unreliable_ordered")
func _slide(path: NodePath, pose: Transform3D) -> void:
	var car := get_node_or_null(path) as Node3D
	if car:
		car.global_transform = pose
		car.set("_remote_transform",pose)


func _clear(body: Node3D, from: Vector3, to: Vector3, player: CharacterBody3D) -> bool:
	var skip: Array[RID] = [body.get_rid(),player.get_rid()]
	if is_instance_valid(player.vehicle):
		skip.append(player.vehicle.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to+Vector3.UP*0.3,1,skip)).is_empty()


@rpc("authority","call_remote","reliable")
func _fire(id: int) -> void:
	if not units.has(id):
		return
	var unit: Dictionary = units[id]
	unit.kick = 1.0
	muzzle_fire(unit.barrel.global_transform*Vector3(0,0,-3.7),-unit.barrel.global_basis.z)


func muzzle_fire(muzzle: Vector3, way: Vector3) -> void:
	Sounds.play_at(self,&"car_blast",muzzle,130.0,1.0,1.35)
	for i in 7:
		world.ordnance.puff(muzzle,way*randf_range(3.0,9.0)+Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*1.6,randf_range(0.2,0.5),0.3,1.0,1,3.0)
		world.ordnance.puff(muzzle,way*randf_range(1.0,5.0)+Vector3(randf_range(-1,1),randf_range(0,1),randf_range(-1,1)),1.6,0.3,1.2,2,2.0)


## Explosion in der Nähe (Host). Nur Raketen und Granaten kratzen ihn.
func blast(at: Vector3, reach: float, peer: int, direct: Variant, power: float) -> void:
	if peer<=0:
		return
	for id in units.keys():
		var unit: Dictionary = units[id]
		if unit.wreck:
			continue
		var hit: bool = direct==unit.body
		if hit or unit.body.global_position.distance_to(at)<reach*0.45+1.5:
			var left: int = unit.health-roundi((160.0 if hit else 60.0)*(2.0 if heavy else 1.0)*minf(power,1.0))
			_all(_hurt,[id,maxi(0,left)])
			if left<=0:
				_ready_at[unit.peer] = world.clock.seconds()+REPLACE
				unit.wreck_until = world.clock.seconds()+60.0
				world.market.reward(peer,1500,90,"Panzer zerstört")


@rpc("authority","call_remote","reliable")
func _hurt(id: int, left: int) -> void:
	if not units.has(id):
		return
	var unit: Dictionary = units[id]
	unit.health = left
	unit.shown = world.clock.seconds()+5.0
	if left>0:
		return
	unit.wreck = true
	unit.aim = -1.0
	var at: Vector3 = unit.body.global_position+Vector3.UP*2.0
	load("res://county_ordnance.gd").blacken(unit.body)
	world.ordnance._boom(at,8.0,Vector3.UP,1.3)
	unit.turret.position += Vector3(0.7,0.25,0.4)
	unit.turret.rotation += Vector3(0.20,0.5,-0.26)


# ---------------------------------------------------------------- Aussehen

func _show(unit: Dictionary, delta: float) -> void:
	var body: Node3D = unit.body
	if not multiplayer.is_server():
		var before := body.global_position
		body.global_position = before.lerp(unit.at,1.0-exp(-9.0*delta))
		body.rotation.y = lerp_angle(body.rotation.y,unit.yaw,1.0-exp(-9.0*delta))
	if unit.wreck:
		unit.smoke -= delta
		if unit.smoke<=0.0 and world.clock.seconds()<unit.get("burn_until",INF):
			unit.smoke = 0.14
			world.ordnance.puff(body.global_position+Vector3(randf_range(-0.5,0.5),2.3,randf_range(-0.5,0.5)),Vector3(0.4,1.6,0),3.4,0.5,2.0,0,0.2)
			world.ordnance.puff(body.global_position+Vector3(randf_range(-0.6,0.6),2.0,randf_range(-0.6,0.6)),Vector3(0,1.0,0),0.6,0.5,0.1,1,0.0)
		return
	var bar: Node3D = unit.get("bar")
	if not bar:
		bar = _bar(body)
		unit.bar = bar
	bar.visible = world.clock.seconds()<float(unit.get("shown",0.0))
	if bar.visible:
		bar.get_child(1).scale.x = maxf(0.01,float(unit.health)/HEALTH)
		bar.get_child(1).position.x = -0.9*(1.0-float(unit.health)/HEALTH)
		var view := get_viewport().get_camera_3d()
		if view:
			bar.global_rotation = Vector3(0,view.global_rotation.y,0)
	unit.turret.rotation.y = wrapf(unit.look-body.rotation.y,-PI,PI)
	unit.kick = maxf(0.0,unit.kick-delta*2.2)
	unit.barrel.position.z = -1.15+unit.kick*0.55
	# Vor dem Schuss leuchtet die Mündung: Zeit zum Ausweichen.
	var lamp: MeshInstance3D = unit.barrel.get_meta("lamp")
	lamp.visible = unit.aim>=0.0
	if lamp.visible:
		lamp.scale = Vector3.ONE*0.17*(0.7+0.5*sin(world.ordnance.now*26.0))


## Lebensleiste, erscheint ein paar Sekunden nach einem Treffer.
func _bar(body: Node3D) -> Node3D:
	var bar := Node3D.new()
	body.add_child(bar)
	bar.position.y = 3.1
	for i in 2:
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.albedo_color = Color("#15191a") if i==0 else Color("#ff6a4a")
		var plate := Props.box(bar,Vector3(1.88,0.20,0.01) if i==0 else Vector3(1.8,0.12,0.01),Vector3(0,0,i*0.012),skin)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bar


## Wanne, Ketten, Turm und Rohr aus Kästen, je Gruppe zu einem Mesh verschmolzen.
static func _build(body: Node3D) -> Array:
	var green := Props.material("#58634a",0.05,0.85)
	var dark := Props.material("#3f4836",0.05,0.9)
	var rubber := Props.material("#22241f",0.0,0.95)
	var steel := Props.material("#6c716a",0.4,0.6)
	var hull := Node3D.new()
	body.add_child(hull)
	Props.box(hull,Vector3(2.35,0.75,5.7),Vector3(0,0.92,0),green)
	Props.box(hull,Vector3(3.35,0.22,5.5),Vector3(0,1.32,0.05),green)
	var nose := Props.box(hull,Vector3(2.35,0.62,1.1),Vector3(0,1.02,-2.95),green)
	nose.rotation.x = 0.62
	Props.box(hull,Vector3(2.9,0.10,1.6),Vector3(0,1.47,1.75),dark)
	for i in 6:
		Props.box(hull,Vector3(2.5,0.05,0.09),Vector3(0,1.54,1.2+i*0.23),rubber)
	for side in [-1,1]:
		Props.box(hull,Vector3(0.56,0.16,5.9),Vector3(side*1.42,1.16,0),rubber)
		Props.box(hull,Vector3(0.56,0.16,5.0),Vector3(side*1.42,0.10,0),rubber)
		for end in [-1,1]:
			Props.box(hull,Vector3(0.56,0.16,1.05),Vector3(side*1.42,0.62,end*2.82),rubber).rotation.x = -end*1.12
		for i in 6:
			var wheel := Props.cylinder(hull,0.36,0.46,Vector3(side*1.42,0.50,-2.1+i*0.84),steel)
			wheel.rotation.z = PI*0.5
		for i in 15:
			Props.box(hull,Vector3(0.60,0.06,0.12),Vector3(side*1.42,1.25,-2.7+i*0.385),dark)
		Props.box(hull,Vector3(0.05,0.42,5.2),Vector3(side*1.70,1.08,0),green)
		Props.box(hull,Vector3(0.24,0.18,0.10),Vector3(side*0.95,1.35,-2.78),Props.material("#f3e9c4"))
		Props.box(hull,Vector3(0.34,0.26,0.9),Vector3(side*1.35,1.56,2.1),dark)
	Merge.merge(hull)
	var turret := Node3D.new()
	body.add_child(turret)
	turret.position = Vector3(0,1.45,0.15)
	var shell := Node3D.new()
	turret.add_child(shell)
	Props.box(shell,Vector3(2.05,0.62,2.35),Vector3(0,0.38,0.12),green)
	Props.box(shell,Vector3(1.55,0.50,0.70),Vector3(0,0.36,-1.25),green)
	Props.box(shell,Vector3(1.75,0.42,0.75),Vector3(0,0.38,1.60),dark)
	Props.cylinder(shell,0.37,0.17,Vector3(0.48,0.76,0.25),dark)
	Props.cylinder(shell,0.30,0.12,Vector3(-0.50,0.74,0.35),dark)
	Props.box(shell,Vector3(0.10,0.10,0.95),Vector3(0.48,1.00,-0.10),rubber)
	Props.box(shell,Vector3(0.05,0.24,0.05),Vector3(0.48,0.88,0.12),rubber)
	Props.cylinder(shell,0.014,1.5,Vector3(-0.8,1.40,1.35),rubber)
	for side in [-1,1]:
		for i in 3:
			var tube := Props.cylinder(shell,0.055,0.26,Vector3(side*1.10,0.48,-0.75+i*0.17),rubber)
			tube.rotation.x = -0.9
	var star := Props.box(shell,Vector3(0.02,0.30,0.30),Vector3(1.035,0.42,0.55),Props.material("#e9e4d2"))
	star.rotation.x = PI*0.25
	Merge.merge(shell)
	var barrel := Node3D.new()
	turret.add_child(barrel)
	barrel.position = Vector3(0,0.38,-1.15)
	var gun := Node3D.new()
	barrel.add_child(gun)
	Props.box(gun,Vector3(0.62,0.46,0.40),Vector3(0,0,-0.35),dark)
	Props.cylinder(gun,0.115,3.0,Vector3(0,0,-1.9),green).rotation.x = PI*0.5
	Props.cylinder(gun,0.155,0.42,Vector3(0,0,-1.75),dark).rotation.x = PI*0.5
	Props.box(gun,Vector3(0.36,0.27,0.36),Vector3(0,0,-3.45),dark)
	Merge.merge(gun)
	var hot := Props.material("#ff5a3a")
	hot.emission_enabled = true
	hot.emission = Color("#ff4422")
	hot.emission_energy_multiplier = 2.6
	var lamp := Props.ellipsoid(barrel,Vector3.ONE*0.17,Vector3(0,0,-3.66),hot)
	lamp.hide()
	barrel.set_meta("lamp",lamp)
	return [turret,barrel]
