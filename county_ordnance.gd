extends Node3D
## Raketen, Granaten, Rauch, Blendgranaten, Flammenwerfer, Explosionen und Feuer. Der Host entscheidet, was getroffen
## wird; Flugbahnen und Bilder rechnet jeder Rechner selbst. Rauch, Flammen und Staub sind ein MultiMesh
## (puff.gdshader), Brandflecken ein zweites (scorch.gdshader).

const Props := preload("res://prop_mesh.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Sounds := preload("res://field_audio.gd")
const Storm := preload("res://storm_gun.gd")
const Gore := preload("res://county_gore.gd")
const Fixture := preload("res://city_fixture.gd")
const PUFFS := 700
const SCARS := 48
const SCAR_LIFE := 240.0
## Zünder, Aussehen. Zeit bis zum Knall in Sekunden.
## Geht nicht nach Zeit los, sondern beim Aufprall.
const BREAKS := [&"molotov"]
const FUSE := {&"grenade":2.8,&"smoke_grenade":1.5,&"flashbang":1.7,&"flummi":11.0,&"schlund":4.2,&"frostglocke":1.4}
## Tempo, Schaden im Zentrum, Reichweite der Explosion.
const ROCKET := {"speed":44.0,"reach":7.5,"drop":0.5}
const TANK_ROUND := {"speed":40.0,"reach":7.0,"drop":0.0}
const ROLL_CHANCE := 0.15
const BURN_TIME := 5.2
const ROLL_TIME := 3.4
const SMOKE_TIME := 17.0
const SMOKE_RADIUS := 4.8
const MOST_FIRES := 40
const WOODEN := ["chair","table","sofa","shelf","armchair","bench","office_chair","stool","corner_sofa","ottoman","coffee_table","side_table","desk","counter","workbench","single_bed","double_bed","bunk_bed","nightstand","wardrobe","dresser","cupboard","display","tv_stand","shoe_rack","rug","planter","floor_lamp","weapon_rack","weapon_wall"]

var world: Node3D
var now := 0.0
var _flying: Array[Dictionary] = []
var _next := 1
var _puffs: MultiMeshInstance3D
var _next_puff := 0
var _puffs_end := 0.0
var _scars: MultiMeshInstance3D
var _next_scar := 0
var _scars_end := 0.0
## {at, until, size, peer, normal, tick}
var _fires: Array[Dictionary] = []
var _smokes: Array[Dictionary] = []
## Pfad der Figur -> {since, until, rolls, seed, turn}
var _burning := {}
var _stunned := {}
var _scorched := {}
var _tick := 0.0
var _flame_tick := 0.0
var _flash: OmniLight3D
var _glow: OmniLight3D
var _white: ColorRect
var _layer := CanvasLayer.new()
var _dazed := 0.0
var _shake := 0.0
var _own_fire := 0.0
var _own_heat := 0.0
var _heat_by := 0
static var _char: ShaderMaterial


func setup(host: Node3D) -> void:
	world = host
	name = "Ordnance"
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	_puffs = _batch(quad,"res://puff.gdshader",PUFFS)
	var flat := PlaneMesh.new()
	flat.size = Vector2(2,2)
	_scars = _batch(flat,"res://scorch.gdshader",SCARS)
	_scars.material_override.render_priority = -1
	_flash = OmniLight3D.new()
	_flash.light_color = Color("#ffbe6a")
	_flash.omni_range = 26.0
	_flash.light_energy = 0.0
	_flash.hide()
	add_child(_flash)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("#ff7a2c")
	_glow.omni_range = 11.0
	_glow.hide()
	add_child(_glow)
	_layer.layer = 6
	add_child(_layer)
	_white = ColorRect.new()
	_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.hide()
	_layer.add_child(_white)


func _batch(mesh: Mesh, shader: String, count: int) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = count
	multi.visible_instance_count = 0
	var surface := ShaderMaterial.new()
	surface.shader = load(shader)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 9000.0
	node.custom_aabb = AABB(Vector3.ONE*-3000.0,Vector3.ONE*6000.0)
	node.hide()
	add_child(node)
	return node


func reset_session() -> void:
	for shot in _flying:
		if is_instance_valid(shot.node):
			shot.node.queue_free()
	_flying.clear()
	_fires.clear()
	_smokes.clear()
	_burning.clear()
	_stunned.clear()
	for path in _scorched.keys():
		_restore(path)
	_scorched.clear()
	for batch in [_puffs,_scars]:
		batch.multimesh.visible_instance_count = 0
		batch.hide()
	_next_puff = 0
	_next_scar = 0
	_dazed = 0.0
	_own_fire = 0.0
	_white.hide()


func _all(method: Callable, args: Array) -> void:
	method.callv(args)
	if not multiplayer.get_peers().is_empty():
		method.rpc.callv(args)


func _ray(from: Vector3, to: Vector3, mask := 1) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask))


func _near_view(at: Vector3, reach: float) -> bool:
	var view := get_viewport().get_camera_3d()
	return view!=null and view.global_position.distance_squared_to(at)<reach*reach


# ---------------------------------------------------------------- Abschießen und Werfen (Host)

func launch(peer: int, kind: StringName, from: Vector3, way: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var spec: Dictionary = TANK_ROUND if kind==&"tank" else ROCKET
	_next += 1
	_all(_fly,[_next,kind,from,way.normalized()*float(spec.speed),peer])


func throw_item(peer: int, item: StringName, from: Vector3, velocity: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_next += 1
	_all(_fly,[_next,item,from,velocity,peer])


@rpc("authority","call_remote","reliable")
func _fly(id: int, kind: StringName, at: Vector3, velocity: Vector3, peer: int) -> void:
	var model := Node3D.new()
	add_child(model)
	model.global_position = at
	var rocket := kind in [&"rocket",&"tank"]
	if rocket:
		var steel := Props.material("#4b5340" if kind==&"rocket" else "#53585c",0.3,0.6)
		var tube := Props.cylinder(model,0.045,0.42,Vector3.ZERO,steel)
		tube.rotation.x = PI*0.5
		var tip := Props.taper(model,0.006,0.052,0.16,1.0,Vector3(0,0,-0.28),Props.material("#7a2f22"))
		tip.rotation.x = -PI*0.5
		for i in 4:
			var fin := Props.box(model,Vector3(0.012,0.10,0.09),Vector3(0,0.06,0.19).rotated(Vector3.BACK,i*PI*0.5),steel)
			fin.rotation.z = i*PI*0.5
		model.look_at(at+velocity)
		Sounds.play_at(self,&"shot_tank" if kind==&"tank" else &"shot_rocket",at,220.0 if kind==&"tank" else 140.0,6.0 if kind==&"tank" else 2.0,randf_range(0.96,1.04))
	else:
		preload("res://item_models.gd").build(model,kind)
	_flying.append({"id":id,"kind":kind,"at":at,"velocity":velocity,"peer":peer,"node":model,"born":now,"rocket":rocket,"rest":false,"trail":0.0})


func _move_shots(delta: float) -> void:
	for shot in _flying.duplicate():
		var age: float = now-shot.born
		if shot.rocket:
			var spec: Dictionary = TANK_ROUND if shot.kind==&"tank" else ROCKET
			shot.velocity.y -= float(spec.drop)*delta
			if shot.kind==&"rocket" and shot.peer>0:
				_seek(shot,delta)
			var next: Vector3 = shot.at+shot.velocity*delta
			var hit := _rocket_hit(shot,next) if age>0.02 else _ray(shot.at,next)
			shot.trail -= delta
			if shot.trail<=0.0:
				shot.trail = 0.018
				puff(shot.at,Vector3(randf_range(-0.3,0.3),randf_range(0.0,0.4),randf_range(-0.3,0.3)),0.9,0.12,0.62,0,1.0)
				puff(shot.at-shot.velocity*0.004,Vector3.ZERO,0.12,0.22,0.10,1,0.0)
			if not hit.is_empty() or age>4.5:
				var end: Vector3 = hit.get("position",next)
				_remove(shot)
				if multiplayer.is_server():
					world.tanks.heavy = shot.kind==&"tank"
					explode(end-shot.velocity.normalized()*0.15,float(spec.reach),shot.peer,hit.get("normal",Vector3.UP),1.0,hit.get("collider"))
				continue
			shot.at = next
			shot.node.look_at_from_position(next,next+shot.velocity)
		else:
			if shot.kind==&"flummi":
				_bounce(shot,delta,age)
				continue
			if shot.kind==&"schlund" and age>0.9:
				_suck(shot,delta,age)
				if age>=float(FUSE[&"schlund"]):
					_remove(shot)
					_go_off(shot)
				continue
			if not shot.rest:
				shot.velocity.y -= 9.8*delta
				var next: Vector3 = shot.at+shot.velocity*delta
				if shot.kind in BREAKS:
					var crash := _rocket_hit(shot,next+shot.velocity.normalized()*0.06) if age>0.03 else {}
					shot.trail -= delta
					if shot.trail<=0.0:
						shot.trail = 0.03
						puff(shot.at+Vector3.UP*0.12,Vector3(0,0.4,0),0.28,0.13,0.05,1,0.0)
					if not crash.is_empty() or age>7.0:
						shot.at = crash.get("position",next)
						shot["normal"] = crash.get("normal",Vector3.UP)
						_remove(shot)
						_go_off(shot)
						continue
				var hit := _ray(shot.at,next+shot.velocity.normalized()*0.06)
				if hit.is_empty():
					shot.at = next
					shot.node.rotate(Vector3(1,0.4,0).normalized(),delta*11.0)
				else:
					shot.at = hit.position+hit.normal*0.065
					var speed: float = shot.velocity.length()
					shot.velocity = shot.velocity.bounce(hit.normal)*(0.42 if hit.normal.y<0.5 else 0.36)
					if speed>1.4:
						Sounds.play_at(self,&"coin_impact",shot.at,18.0,-8.0,0.6)
					elif hit.normal.y>0.5:
						shot.rest = true
				shot.node.global_position = shot.at
			if shot.kind not in BREAKS and age>=float(FUSE.get(shot.kind,2.5)):
				_remove(shot)
				_go_off(shot)


func _remove(shot: Dictionary) -> void:
	_flying.erase(shot)
	if is_instance_valid(shot.node):
		shot.node.queue_free()


## Raketen ziehen leicht auf einen Hubschrauber zu, auf den man gezielt hat.
func _seek(shot: Dictionary, delta: float) -> void:
	var way: Vector3 = shot.velocity.normalized()
	var best := 0.17
	var goal := Vector3.INF
	for unit in world.population._air_units.values():
		var offset: Vector3 = unit.global_position+Vector3.UP*1.1-shot.at
		var angle := way.angle_to(offset)
		if offset.length_squared()<190.0*190.0 and angle<(best if offset.length()>14.0 else 0.7):
			best = angle
			goal = offset
	if goal.is_finite():
		var speed: float = shot.velocity.length()
		shot.velocity = way.slerp(goal.normalized(),minf(1.0,2.4*delta/maxf(way.angle_to(goal),0.001))).normalized()*speed


## Trifft die Rakete etwas? Figuren und Autos zählen, der eigene Schütze nicht.
func _rocket_hit(shot: Dictionary, next: Vector3) -> Dictionary:
	var skip: Array[RID] = []
	var shooter := world.players.get_node_or_null(str(shot.peer)) as CharacterBody3D
	if shooter:
		skip.append(shooter.get_rid())
		if is_instance_valid(shooter.vehicle):
			skip.append(shooter.vehicle.get_rid())
	if is_instance_valid(shot.get("tank")):
		skip.append(shot.tank.get_rid())
	var query := PhysicsRayQueryParameters3D.create(shot.at,next,1|16,skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() and shot.peer>0:
		# Annäherungszünder: Ein Hubschrauber ist in Bewegung, knapp daneben reicht.
		for unit in world.population._air_units.values():
			var middle: Vector3 = unit.global_position+Vector3.UP*1.1
			var near := Geometry3D.get_closest_point_to_segment(middle,shot.at,next)
			if near.distance_squared_to(middle)<3.2*3.2:
				return {"position":near,"normal":Vector3.UP,"collider":unit}
	if hit.is_empty():
		for player: CharacterBody3D in world.players.get_children():
			if player.get_multiplayer_authority()!=shot.peer and Geometry3D.get_closest_point_to_segment(player.global_position,shot.at,next).distance_to(player.global_position)<0.75:
				return {"position":player.global_position,"normal":Vector3.UP}
	return hit


func _go_off(shot: Dictionary) -> void:
	match shot.kind:
		&"grenade":
			if multiplayer.is_server():
				explode(shot.at+Vector3.UP*0.12,6.5,shot.peer,Vector3.UP,0.8)
		&"smoke_grenade":
			_smokes.append({"at":shot.at+Vector3.UP*1.3,"until":now+SMOKE_TIME,"next":0.0,"since":now,"peer":shot.peer})
			Sounds.play_at(self,&"heist_drill_stop",shot.at,26.0,-10.0,1.7)
		&"molotov": _shatter_bottle(shot)
		&"flashbang": _bang(shot.at+Vector3.UP*0.15,shot.peer)
		&"flummi":
			if multiplayer.is_server():
				explode(shot.at,8.5,shot.peer,Vector3.UP,1.3)
		&"schlund":
			Sounds.play_at(self,&"facility_crack",shot.at,50.0,8.0,0.6)
			if multiplayer.is_server():
				for actor in get_tree().get_nodes_in_group("county_actor"):
					if actor.health>0 and actor.global_position.distance_squared_to(shot.at)<3.4*3.4:
						actor.suffer(600,shot.at,shot.peer)
			_bite(shot.at)
		&"frostglocke":
			Sounds.play_at(self,&"heist_tower_bell",shot.at,60.0,0.0,1.7)
			for i in 26:
				puff(shot.at,Vector3(randf_range(-1,1),randf_range(0.0,0.6),randf_range(-1,1))*7.0,0.9,0.3,1.2,3,2.5)
			if multiplayer.is_server():
				for actor in get_tree().get_nodes_in_group("county_actor"):
					if actor.health>0 and actor.global_position.distance_squared_to(shot.at)<14.0*14.0:
						_all(_stun,[actor.get_path(),10.0])
						var record: Dictionary = world.extras.record_of(actor)
						if not record.is_empty():
							record.data.frozen = world.clock.seconds()+10.0


## Flummi: verliert nie Schwung, im Gegenteil. Jeder Aufprall macht ihn schneller und den nächsten Treffer schlimmer.
func _bounce(shot: Dictionary, delta: float, age: float) -> void:
	var hits := int(shot.get("hits",0))
	var left: float = shot.velocity.length()*delta
	if hits==0:
		shot.velocity.y -= 6.0*delta
	for step in 6:
		if left<=0.0001:
			break
		var way: Vector3 = shot.velocity.normalized()
		var hit := _ray(shot.at,shot.at+way*(left+0.05))
		var end: Vector3 = shot.at+way*left if hit.is_empty() else hit.position+hit.normal*0.06
		_ball_hurts(shot,shot.at,end,hits)
		left -= shot.at.distance_to(end)
		shot.at = end
		if hit.is_empty():
			break
		hits += 1
		shot.hits = hits
		# Leicht verrissen, damit er nicht ewig zwischen zwei Wänden pendelt; überall gleich gerechnet
		var twist := Vector3(sin(hits*12.9),sin(hits*7.1),cos(hits*4.7))*0.16
		shot.velocity = (way.bounce(hit.normal)+twist).normalized()*minf(62.0,maxf(14.0,shot.velocity.length())*1.09)
		if shot.velocity.normalized().dot(hit.normal)<0.05:
			shot.velocity = (shot.velocity.normalized()+hit.normal*0.4).normalized()*shot.velocity.length()
		if hits>=3 and hits%2==1:
			# Er mag Gesellschaft: Jeder zweite Abpraller geht auf den Nächsten in Sicht.
			var prey: Node3D = null
			var gap := 18.0
			for actor in get_tree().get_nodes_in_group("county_actor"):
				var there: float = shot.at.distance_to(actor.global_position+Vector3.UP)
				if actor.health>0 and there<gap and _ray(shot.at,actor.global_position+Vector3.UP).is_empty():
					gap = there
					prey = actor
			if prey:
				shot.velocity = shot.at.direction_to(prey.global_position+Vector3.UP).lerp(shot.velocity.normalized(),0.15).normalized()*shot.velocity.length()
		Sounds.play_at(self,&"coin_impact",shot.at,40.0,-4.0,minf(3.2,0.7+hits*0.05))
		puff(shot.at,hit.normal*0.8,0.25,0.12,0.05,1,0.0)
	shot.node.global_position = shot.at
	shot.node.scale = Vector3.ONE*(1.0+minf(1.4,hits*0.03))
	if age>=float(FUSE[&"flummi"]) or hits>90:
		_remove(shot)
		_go_off(shot)


func _ball_hurts(shot: Dictionary, from: Vector3, to: Vector3, hits: int) -> void:
	var hurt: int = mini(260,14+hits*7)
	if multiplayer.is_server():
		for actor in get_tree().get_nodes_in_group("county_actor"):
			var chest: Vector3 = actor.global_position+Vector3.UP*1.0
			if actor.health>0 and chest.distance_squared_to(from)<40.0*40.0 and Geometry3D.get_closest_point_to_segment(chest,from,to).distance_to(chest)<0.85+minf(0.6,hits*0.012) and now>float(shot.get(actor.get_instance_id(),0.0)):
				shot[actor.get_instance_id()] = now+0.25
				actor.suffer(hurt,from,shot.peer)
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if me and me.health>0 and hits>0 and now>float(shot.get("me",0.0)) and Geometry3D.get_closest_point_to_segment(me.global_position,from,to).distance_to(me.global_position)<0.6:
		shot["me"] = now+0.4
		me.apply_damage(mini(70,hurt/2),from)


## Schlund: schwebt, zieht alle heran und wächst.
func _suck(shot: Dictionary, delta: float, age: float) -> void:
	var share := clampf((age-0.9)/3.3,0.0,1.0)
	shot.at.y += 0.35*delta*(1.0-share)
	shot.node.global_position = shot.at
	shot.node.rotate(Vector3(0.3,1,0.2).normalized(),delta*9.0)
	shot.node.scale = Vector3.ONE*(1.0+share*9.0)
	shot.trail -= delta
	if shot.trail<=0.0:
		shot.trail = 0.05
		var out := Vector3(randf_range(-1,1),randf_range(-0.3,0.6),randf_range(-1,1)).normalized()*randf_range(3.0,8.0)
		puff(shot.at+out,-out*1.6,0.5,0.25,0.05,0,0.0)
	if multiplayer.is_server():
		for actor in get_tree().get_nodes_in_group("county_actor"):
			var way: Vector3 = (shot.at-actor.global_position).slide(Vector3.UP)
			if actor.health>0 and way.length()<11.0 and way.length()>0.8:
				actor.move_and_collide(way.normalized()*minf(way.length(),(2.5+7.0*share)*delta))
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if me and me.health>0:
		var way: Vector3 = shot.at-me.global_position
		if way.length()<9.0 and way.length()>0.8:
			me.velocity += way.slide(Vector3.UP).normalized()*(10.0+24.0*share)*delta


func _bite(at: Vector3) -> void:
	for i in 24:
		var out := Vector3(randf_range(-1,1),randf_range(-0.2,1),randf_range(-1,1)).normalized()
		puff(at,out*randf_range(3.0,8.0),0.6,0.5,0.1,0,2.0)
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if me and me.health>0 and me.global_position.distance_to(at)<3.0:
		me.apply_damage(95,at)


## Molotow: Glas springt, brennendes Benzin läuft über Boden und Leute. Das reicht für einen richtigen Brand.
func _shatter_bottle(shot: Dictionary) -> void:
	var at: Vector3 = shot.at+(shot.get("normal",Vector3.UP) as Vector3)*0.15
	Sounds.play_at(self,&"glass",at,45.0,-2.0,1.1)
	for i in 22:
		var out := Vector3(randf_range(-1,1),randf_range(0.1,1.1),randf_range(-1,1))
		puff(at,out*randf_range(1.0,3.6),randf_range(0.35,0.8),0.45,0.10,1,2.0)
	for i in 5:
		puff(at+Vector3.UP*0.6,Vector3(randf_range(-0.5,0.5),1.2,randf_range(-0.5,0.5)),2.2,0.4,1.5,0,0.3)
	_flame_glow(at+Vector3.UP*0.5)
	if not multiplayer.is_server():
		return
	for i in 7:
		var turn := i*TAU/6.0
		ignite(at+(Vector3(cos(turn),0,sin(turn))*randf_range(1.1,1.9) if i<6 else Vector3.ZERO),shot.peer,randf_range(9.0,13.0))
	for actor in get_tree().get_nodes_in_group("county_actor"):
		if actor.health>0 and actor.global_position.distance_squared_to(at)<2.3*2.3:
			burn_actor(actor,shot.peer)
	_burn_things(at,2.4,shot.peer,0.8)
	world.population.gunshot(at,shot.peer)


## Rauchsäule über einem Brand (county_fires.gd).
@rpc("authority","call_remote","unreliable")
func _column(at: Vector3, strength: float) -> void:
	if not _near_view(at,190.0):
		return
	puff(at+Vector3(randf_range(-0.8,0.8),1.6,randf_range(-0.8,0.8)),Vector3(0.35,1.5+strength,0.1),6.0,0.9,3.0+strength*2.4,0,0.05)
	for i in 7:
		puff(at+Vector3(randf_range(-1.6,1.6)*strength,0.35,randf_range(-1.6,1.6)*strength),Vector3(0,randf_range(1.0,2.6),0),randf_range(0.6,1.1),0.6+strength*0.7,0.14,1,0.0)


# ---------------------------------------------------------------- Explosion

## power 1 = Rakete. direct: getroffener Körper (ein Auto fliegt bei einem Volltreffer sofort in die Luft).
func explode(at: Vector3, reach: float, peer: int, normal := Vector3.UP, power := 1.0, direct: Variant = null) -> void:
	if not multiplayer.is_server():
		return
	_all(_boom,[at,reach,normal,power])
	for actor in get_tree().get_nodes_in_group("county_actor"):
		if actor.health>0 and actor.global_position.distance_squared_to(at)<(reach+1.0)*(reach+1.0) and _open(at,actor.global_position+Vector3.UP):
			actor.receive_blast(at,0.5+reach*(3.0 if actor==direct else 1.6*power),peer)
			_count(actor,peer)
			if actor.health>0 and randf()<0.45:
				burn_actor(actor,peer)
	var traffic: Node = world.population.road_traffic
	for car in get_tree().get_nodes_in_group("county_vehicle"):
		var gap: float = car.global_position.distance_to(at)
		if gap>reach+2.0 or not car.has_method("receive_bullet_damage") or car.wrecked:
			continue
		var share := 1.0 if car==direct or gap<reach*0.42 else clampf(1.0-(gap-1.5)/(reach+1.0),0.0,1.0)*0.9
		if car.has_method("take_blast"):
			car.take_blast(share*130.0*power,peer,car==direct)
			continue
		if car.glass:
			car.glass.blast(share)
		if share*130.0*power>=car.condition.x:
			traffic.kill_driver(car,peer,car.global_position+Vector3.UP*1.2,at,4,false)
		car.set_meta("blame",peer)
		car.condition.x = maxf(0.0,car.condition.x-share*130.0*power)
		car._update_damage_state(0.0)
		car._publish_condition()
	for window in get_tree().get_nodes_in_group("county_window"):
		if window.global_position.distance_squared_to(at)<60.0*60.0:
			_shatter(window,at,reach*1.5,peer)
	if world.population._air_units:
		for unit in world.population._air_units.values():
			if is_instance_valid(unit) and unit.global_position.distance_to(at)<reach+3.0:
				world.population.air_hit(unit,99)
				if peer>0:
					world.crime.killed(peer,true,unit.global_position)
	if world.get("tanks"):
		world.tanks.blast(at,reach,peer,direct,power)
	if world.get("gangs"):
		world.gangs.powers.blast(at,reach)
	for i in 2+randi()%3:
		var spot := at+Vector3(randf_range(-1,1),0.4,randf_range(-1,1))*reach*0.45
		if randf()<0.7:
			ignite(spot,peer,randf_range(5.0,11.0))
	_burn_things(at,reach*0.55,peer,0.55)
	world.population.gunshot(at,peer)
	world.security.hear(at,75.0,peer)


## Wer durch Explosion oder Feuer stirbt, zählt für die Fahndung wie ein Erschossener.
func _count(actor: Node3D, peer: int) -> void:
	if peer>0 and actor.health<=0 and world.players.has_node(str(peer)):
		world.crime.killed(peer,bool(actor.get("uniform")),actor.global_position)


func _open(from: Vector3, to: Vector3) -> bool:
	var hit := _ray(from+Vector3.UP*0.2,to)
	return hit.is_empty() or hit.position.distance_to(to)<0.7 or from.distance_to(to)<1.6


func _shatter(window: StaticBody3D, at: Vector3, reach: float, peer: int) -> void:
	for shape in window.get_shape_owners():
		var place: Vector3 = window.to_global(window.shape_owner_get_transform(shape).origin)
		if place.distance_squared_to(at)<reach*reach:
			world.field_site.break_window(window,window.shape_owner_get_shape_index(shape,0),peer)


## Druckwelle am eigenen Spieler. inside: Er saß im Wagen, der gerade hochgeht, und bekommt alles ab.
func _hurt_own(at: Vector3, reach: float, power: float, inside := false) -> void:
	var player := _own_player()
	if player:
		var gap: float = 0.0 if inside else player.global_position.distance_to(at)
		_shake = maxf(_shake,clampf(1.0-gap/(reach*4.5),0.0,1.0)*0.9)
		var covered: bool = not inside and is_instance_valid(player.vehicle) and player.vehicle.has_method("shelters") and player.vehicle.shelters(player.get_multiplayer_authority())
		if gap<reach and not covered and player.health>0 and not player.invulnerable() and (inside or _open(at,player.global_position)):
			var share := 1.0-gap/reach
			if is_instance_valid(player.vehicle) and not inside:
				share *= 0.35
			player.take_bullet(4 if share>0.55 else 1,player.global_position,at)
			player.apply_damage(roundi(lerpf(12.0,145.0,share)*power),at,&"blast")
			if player.health>0 and not is_instance_valid(player.vehicle):
				if share>0.40 and randf()<0.25:
					player.lose_arm(at.direction_to(player.global_position)*3.0)
				var away := at.direction_to(player.global_position+Vector3.UP*0.4)
				world.tumble.knock((away+Vector3.UP*0.45).normalized()*lerpf(5.0,19.0,share)*power)


## Ein Wagen explodiert, Schaden wie bei einer Granate. riders: wer im letzten Moment noch darin saß.
@rpc("authority","call_remote","reliable")
func car_blast(at: Vector3, riders: Array) -> void:
	_hurt_own(at,6.5,0.8,multiplayer.get_unique_id() in riders)


@rpc("authority","call_remote","reliable")
func _boom(at: Vector3, reach: float, normal: Vector3, power: float) -> void:
	Sounds.play_at(self,&"car_blast",at,150.0,5.0,randf_range(0.86,1.0))
	_hurt_own(at,reach,power)
	world.secret.blast(at,reach)
	if not _near_view(at,170.0):
		return
	_flash.global_position = at+normal*0.6
	_flash.light_energy = 9.0*power
	_flash.show()
	for i in 16:
		var way := (Vector3(randf_range(-1,1),randf_range(-0.1,1.0),randf_range(-1,1))+normal*0.6).normalized()
		puff(at+way*0.3,way*randf_range(4.0,11.0)*power,randf_range(0.35,0.75),0.5,randf_range(1.2,2.3)*power,1,3.4)
	for i in 14:
		var way := (Vector3(randf_range(-1,1),randf_range(0.1,1.3),randf_range(-1,1))+normal*0.5).normalized()
		puff(at+way*0.5,way*randf_range(2.0,6.0)*power,randf_range(2.2,4.6),0.7,randf_range(1.8,3.2)*power,0,1.7)
	for i in 10:
		var turn := randf()*TAU
		puff(at,Vector3(cos(turn),0.12,sin(turn))*randf_range(5.0,9.0)*power,randf_range(1.0,1.8),0.4,1.7,2,2.2)
	for i in 26:
		var way := (Vector3(randf_range(-1,1),randf_range(0.0,1.2),randf_range(-1,1))+normal*0.4).normalized()
		puff(at,way*randf_range(8.0,19.0),randf_range(0.3,0.9),0.05,0.02,4,1.2)
	scorch(at,normal,reach*0.48)
	# Splitter und Dreck fliegen und bleiben liegen.
	var bits: Array[Color] = []
	for i in 14:
		bits.append(Color("#2b2724") if i%3 else Color("#5d5449"))
	world.gore._burst(at+normal*0.3,normal,bits,0.07,7.0)


## Schwarzer Fleck auf der nächsten Fläche.
func scorch(at: Vector3, normal: Vector3, size: float) -> void:
	var hit := _ray(at+normal*0.5,at-normal*3.0)
	if hit.is_empty():
		hit = _ray(at+Vector3.UP*0.3,at+Vector3.DOWN*5.0)
	if hit.is_empty() or hit.collider is RigidBody3D or hit.collider is CharacterBody3D or hit.collider is AnimatableBody3D:
		return
	var up: Vector3 = hit.normal
	var side := up.cross(Vector3.FORWARD if absf(up.z)<0.9 else Vector3.RIGHT).normalized().rotated(up,randf()*TAU)
	var index := _next_scar
	_next_scar = (_next_scar+1)%SCARS
	_scars.multimesh.set_instance_transform(index,Transform3D(Basis(side,up,side.cross(up)).scaled(Vector3(size,1,size)),hit.position+up*(0.012+index*0.0004)))
	_scars.multimesh.set_instance_custom_data(index,Color(randf(),now,now+SCAR_LIFE))
	_scars.multimesh.visible_instance_count = maxi(_scars.multimesh.visible_instance_count,index+1)
	_scars.show()
	_scars_end = now+SCAR_LIFE


## Bild-Teilchen: Ort, Tempo, Lebensdauer, Größe am Anfang und Ende, Art, Bremse.
func puff(at: Vector3, velocity: Vector3, life: float, from: float, to: float, kind: int, drag := 0.0) -> void:
	var index := _next_puff
	_next_puff = (_next_puff+1)%PUFFS
	_puffs.multimesh.set_instance_transform(index,Transform3D(Basis(velocity,Vector3(now,life,drag),Vector3(from,to,kind)),at))
	_puffs.multimesh.set_instance_custom_data(index,Color(randf(),0,0))
	_puffs.multimesh.visible_instance_count = maxi(_puffs.multimesh.visible_instance_count,index+1)
	_puffs_end = maxf(_puffs_end,now+life)
	_puffs.show()


# ---------------------------------------------------------------- Blendgranate

func _bang(at: Vector3, peer: int) -> void:
	Sounds.play_at(self,&"car_blast",at,90.0,2.0,1.9)
	_flash.global_position = at
	_flash.light_energy = 16.0
	_flash.show()
	for i in 8:
		puff(at,Vector3(randf_range(-1,1),randf_range(0,1),randf_range(-1,1))*3.0,0.7,0.2,0.9,3,2.0)
	var view := get_viewport().get_camera_3d()
	if view:
		var gap := view.global_position.distance_to(at)
		if gap<17.0 and _open(at,view.global_position):
			var facing := (-view.global_basis.z).dot(view.global_position.direction_to(at))
			_dazed = maxf(_dazed,clampf(1.25-gap/17.0,0.0,1.0)*(4.6 if facing>0.25 else 1.7))
	if not multiplayer.is_server():
		return
	for actor in get_tree().get_nodes_in_group("county_actor"):
		if actor.health>0 and actor.global_position.distance_squared_to(at)<13.0*13.0 and not actor.has_meta("boss") and _open(at,actor.global_position+Vector3.UP*1.4):
			_all(_stun,[actor.get_path(),randf_range(4.0,6.0)])
	world.population.gunshot(at,peer)
	world.security.hear(at,45.0,peer)


@rpc("authority","call_remote","reliable")
func _stun(path: NodePath, seconds: float) -> void:
	_stunned[path] = now+seconds


# ---------------------------------------------------------------- Rauch

## Liegt zwischen den Punkten dichter Rauch?
## enemy: Bosse und ihre Leute lassen sich vom eigenen Rauch nicht verwirren.
func smoked(from: Vector3, to: Vector3, enemy := false) -> bool:
	for cloud in _smokes:
		if enemy and int(cloud.get("peer",0))==0:
			continue
		if now-cloud.since>1.2 and now<cloud.until-2.0 and Geometry3D.get_closest_point_to_segment(cloud.at,from,to).distance_squared_to(cloud.at)<SMOKE_RADIUS*SMOKE_RADIUS*0.72:
			return true
	return false


# ---------------------------------------------------------------- Flammenwerfer und Feuer

## Ein Schub Flamme (Host), etwa zwölf pro Sekunde.
func flame(peer: int, from: Vector3, way: Vector3) -> void:
	_all(_show_flame,[from,way])
	for actor in get_tree().get_nodes_in_group("county_actor"):
		var chest: Vector3 = actor.global_position+Vector3.UP
		var gap := from.distance_to(chest)
		if actor.health>0 and gap<9.5 and way.angle_to(chest-from)<maxf(0.16,0.75/maxf(gap,0.5)) and _open(from,chest):
			burn_actor(actor,peer)
	for player: CharacterBody3D in world.players.get_children():
		var id := player.get_multiplayer_authority()
		if id!=peer and from.distance_to(player.global_position)<9.0 and way.angle_to(player.global_position-from)<0.20 and _open(from,player.global_position):
			if id==multiplayer.get_unique_id():
				_scald(2.5)
			else:
				_scald.rpc_id(id,2.5)
	var hit := _ray(from,from+way*10.0)
	if not hit.is_empty():
		if hit.collider is CharacterBody3D and hit.collider.is_in_group("county_vehicle") and not hit.collider.wrecked:
			hit.collider.set_meta("blame",peer)
			hit.collider.condition.x = maxf(0.0,hit.collider.condition.x-2.6)
			hit.collider._update_damage_state(0.0)
		elif randf()<0.34:
			ignite(hit.position,peer,randf_range(4.0,8.0))
		_burn_things(hit.position,0.9,peer,0.5)
	elif randf()<0.14:
		var drop := _ray(from+way*7.0,from+way*7.0+Vector3.DOWN*4.0)
		if not drop.is_empty():
			ignite(drop.position,peer,randf_range(3.0,6.0))


## Blitzwerfer, siehe storm_gun.gd
func storm(peer: int, from: Vector3, way: Vector3) -> void:
	Storm.fire(self,peer,from,way)


@rpc("authority","call_remote","unreliable")
func _show_storm(peer: int, line: PackedVector3Array) -> void:
	if line.size()>1 and _near_view(line[0],90.0):
		Storm.show(self,peer,line)


var _roared := 0


@rpc("authority","call_remote","unreliable")
func _show_flame(from: Vector3, way: Vector3) -> void:
	if not _near_view(from,90.0):
		return
	if Time.get_ticks_msec()-_roared>430:
		_roared = Time.get_ticks_msec()
		Sounds.play_at(self,&"shot_flame",from,45.0,0.0,randf_range(0.92,1.08))
	for i in 4:
		var off := Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*0.09
		puff(from+way*randf_range(0.0,0.5),(way+off)*randf_range(13.0,17.0),randf_range(0.42,0.66),0.07,randf_range(0.65,1.0),1,1.1)
	if randf()<0.4:
		puff(from+way*3.0,way*7.0+Vector3.UP,1.5,0.4,1.3,0,1.0)
	_flame_glow(from+way*3.0)


func _flame_glow(at: Vector3) -> void:
	_glow.global_position = at
	_glow.light_energy = randf_range(1.6,2.4)
	_glow.show()


## Feuer auf dem Boden (Host).
func ignite(at: Vector3, peer: int, seconds: float) -> void:
	if not multiplayer.is_server() or _fires.size()>=MOST_FIRES:
		return
	var hit := _ray(at+Vector3.UP*0.3,at+Vector3.DOWN*3.0)
	var spot: Vector3 = hit.position if not hit.is_empty() else at
	for fire in _fires:
		if fire.at.distance_squared_to(spot)<0.9*0.9:
			# Nur kurz vor dem Ausgehen nachlegen, damit nicht jede Flamme dauernd über das Netz geht.
			if fire.until<now+minf(2.5,seconds):
				_all(_stoke,[fire.at,seconds])
			return
	_all(_light_fire,[spot,peer,seconds,randf_range(0.55,0.95)])


@rpc("authority","call_remote","reliable")
func _light_fire(at: Vector3, peer: int, seconds: float, size: float) -> void:
	_fires.append({"at":at,"until":now+seconds,"size":size,"peer":peer})
	scorch(at,Vector3.UP,size*1.3)


@rpc("authority","call_remote","reliable")
func _stoke(at: Vector3, seconds: float) -> void:
	for fire in _fires:
		if fire.at.distance_squared_to(at)<0.3*0.3:
			fire.until = maxf(fire.until,now+seconds)
			return
	# Hier schon ausgegangen, weil dieser Rechner schneller lief als der Host.
	_fires.append({"at":at,"until":now+seconds,"size":0.75,"peer":0})


## Flammen im Umkreis aus: Dampf statt Feuer.
@rpc("authority","call_remote","reliable")
func quench(at: Vector3, reach: float) -> void:
	for i in range(_fires.size()-1,-1,-1):
		if _fires[i].at.distance_squared_to(at)<reach*reach:
			puff(_fires[i].at+Vector3.UP*0.3,Vector3(0,0.9,0),2.4,0.4,1.5,3,0.3)
			_fires.remove_at(i)


## Schwall aus dem Löschhubschrauber.
@rpc("authority","call_remote","reliable")
func water_drop(from: Vector3, drift: Vector3) -> void:
	var ground := _ray(from,from+Vector3.DOWN*90.0)
	var fall: float = from.y-ground.position.y if not ground.is_empty() else 40.0
	var time := clampf(fall/22.0,0.25,3.0)
	for i in 70:
		var out := Vector3(randf_range(-2.4,2.4),randf_range(-26.0,-18.0),randf_range(-2.4,2.4))
		puff(from,out+drift,time*randf_range(0.8,1.1),0.35,1.6,5,0.0)
	if not ground.is_empty():
		await get_tree().create_timer(time).timeout
		for i in 14:
			puff(ground.position+Vector3(randf_range(-3,3),0.4,randf_range(-3,3)),Vector3(randf_range(-1,1),0.8,randf_range(-1,1)),1.8,0.6,2.0,3,0.8)


@rpc("authority","call_remote","reliable")
func _scald(seconds: float) -> void:
	_own_fire = maxf(_own_fire,seconds)


## Figur in Brand (Host). 15 %: wälzt sich und löscht das Feuer, sonst rennt sie brennend herum und verkohlt.
func burn_actor(actor: Node3D, peer: int) -> void:
	var path := actor.get_path()
	if not multiplayer.is_server() or _burning.has(path) or actor.health<=0 or is_instance_valid(actor.get("seated_car")) or actor.get("combat_phase")!=null or actor.has_meta("fireproof"):
		return
	if actor.has_meta("boss"):
		# Bosse rennen nicht brennend davon, es tut ihnen nur weh.
		actor.suffer(5,actor.global_position,peer,0.0)
		return
	_all(_set_alight,[path,randf()<ROLL_CHANCE,randi(),peer])


@rpc("authority","call_remote","reliable")
func _set_alight(path: NodePath, rolls: bool, dice: int, peer: int) -> void:
	_burning[path] = {"since":now,"until":now+(ROLL_TIME if rolls else BURN_TIME+float(dice%100)*0.012),"rolls":rolls,"dice":dice,"peer":peer}


@rpc("authority","call_remote","reliable")
func _put_out(path: NodePath) -> void:
	_burning.erase(path)
	var actor := get_node_or_null(path)
	if actor and is_instance_valid(actor.get("body")):
		actor.body.rotation = Vector3(0,0,0)


func is_burning(actor: Node3D) -> bool:
	return _burning.has(actor.get_path())


## Übernimmt brennende und geblendete Figuren; county_security.gd fragt das vor jeder anderen Handlung.
func controls(actor: Node3D, delta: float) -> bool:
	if _burning.is_empty() and _stunned.is_empty():
		return false
	var path := actor.get_path()
	if _burning.has(path) and actor.health>0:
		_act_burning(actor,path,delta)
		return true
	if _stunned.has(path):
		if now>=float(_stunned[path]) or actor.health<=0:
			_stunned.erase(path)
			return false
		actor.armed = false
		actor.response_look = Vector3.INF
		actor.pose(delta,Vector3.ZERO,"Geblendet",false,false)
		if is_instance_valid(actor.body) and actor.body.visible:
			# Hände vors Gesicht, taumelt.
			for i in 2:
				actor.body._reach_hand(i,Vector3((-0.07 if i==0 else 0.07),0.66,-0.17),1.0)
			actor.body.rotation.z = sin(now*3.1+float(path.hash()%10))*0.10
		return true
	return false


func _act_burning(actor: Node3D, path: NodePath, delta: float) -> void:
	var fire: Dictionary = _burning[path]
	var age: float = now-fire.since
	actor.armed = false
	actor.response_look = Vector3.INF
	actor.call_progress = -1.0
	if fire.rolls and age>0.7:
		actor.pose(delta,Vector3.ZERO,"Wälzt sich",true)
		if is_instance_valid(actor.body):
			actor.body.rotation = Vector3(-PI*0.5,0,0)
			actor.body.rotate_object_local(Vector3.UP,sin((age-0.7)*4.4)*3.0)
			actor.body.position = Vector3(sin((age-0.7)*4.4)*0.65,0.20,0)
	else:
		var beat := floori(age/0.55)
		var turn := float((int(fire.dice)>>(beat%16))%628)*0.01+beat*2.1
		var goal: Vector3 = actor.global_position+Vector3(cos(turn),0,sin(turn))*4.0
		var step: Vector3 = actor.walk_to(goal,5.6,delta)
		actor.pose(delta,step,"Flieht brennend",false)
		if is_instance_valid(actor.body) and actor.body.visible:
			for i in 2:
				var side := -1.0 if i==0 else 1.0
				actor.body._reach_hand(i,Vector3(side*(0.26+0.10*sin(now*17.0+i)),0.72+0.13*sin(now*21.0+i*2.0),-0.10),1.0)
	if not multiplayer.is_server():
		return
	preload("res://county_cries.gd").give(actor,"feuer")
	if now<fire.until:
		return
	_all(_put_out,[path])
	if fire.rolls:
		actor.health = maxi(1,actor.health-35)
		actor.get_parent().publish_actor(actor) if actor.get_parent().has_method("publish_actor") else null
		return
	actor.wound_power = 0
	actor.wound = Gore.CHARRED|Gore.DRY
	actor.fatal_point = actor.global_position+Vector3.UP
	actor.fatal_impulse = -actor.global_basis.z*1.5
	actor.suffer(actor.health+400,actor.global_position,fire.peer,0.0)
	_count(actor,int(fire.peer))


## Holz in der Nähe fängt Feuer: Türen, Schränke, eigene Möbel (Host).
func _burn_things(at: Vector3, reach: float, peer: int, chance: float) -> void:
	for body in _things_near(at,reach):
		var path: NodePath = body.get_path()
		if _scorched.has(path) or randf()>chance:
			continue
		_all(_burn_thing,[path])
		ignite(body.global_position+Vector3.UP*0.2,peer,9.0)


func _things_near(at: Vector3, reach: float) -> Array:
	var shape := SphereShape3D.new()
	shape.radius = reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at
	query.collision_mask = 1
	var found := []
	for hit in get_world_3d().direct_space_state.intersect_shape(query,16):
		var node: Node = hit.collider
		for i in 3:
			if node==null or node==world:
				break
			if burnable(node):
				if node not in found:
					found.append(node)
				break
			node = node.get_parent()
	return found


static func burnable(node: Node) -> bool:
	if node.has_meta("furniture_item"):
		return str(node.get_meta("furniture_item")) in WOODEN
	return node.get_script()==Fixture and node.kind in ["door","closet","cabinet","drawer","painting"] and not node.has_meta("open_entry")


@rpc("authority","call_remote","reliable")
func _burn_thing(path: NodePath) -> void:
	_scorched[path] = {"since":now,"gone":false}


func _tick_things() -> void:
	for path: NodePath in _scorched.keys():
		var state: Dictionary = _scorched[path]
		var node := get_node_or_null(path) as Node3D
		if not node:
			_scorched.erase(path)
			continue
		var age: float = now-state.since
		if age<7.0:
			if _near_view(node.global_position,60.0):
				for i in 2:
					puff(node.global_position+Vector3(randf_range(-0.4,0.4),randf_range(0.2,1.5),randf_range(-0.3,0.3)),Vector3(0,randf_range(0.3,1.0),0),randf_range(0.4,0.8),0.32,0.10,1,0.0)
				if randf()<0.3:
					puff(node.global_position+Vector3.UP*1.6,Vector3(0,0.9,0),2.4,0.3,1.1,0,0.3)
			if age>1.5 and not state.get("black",false):
				state.black = true
				blacken(node)
		elif not state.gone:
			state.gone = true
			for i in 10:
				puff(node.global_position+Vector3(randf_range(-0.4,0.4),randf_range(0,1.2),randf_range(-0.4,0.4)),Vector3.ZERO,1.6,0.3,0.9,0,0.0)
			world.gore._burst(node.global_position+Vector3.UP*0.6,Vector3.UP,[Color("#171310"),Color("#241c17"),Color("#171310"),Color("#3a2a1e"),Color("#171310"),Color("#241c17")] as Array[Color],0.10,2.4)
			Sounds.play_at(self,&"heist_debris",node.global_position,24.0,-6.0)
			if node.has_meta("furniture_item"):
				if multiplayer.is_server():
					_lose_furniture(str(node.get_meta("furniture_key")),int(node.get_meta("furniture_id")))
			else:
				node.hide()
				for shape in node.find_children("*","CollisionObject3D",true,false)+[node]:
					if shape is CollisionObject3D:
						shape.set_meta("layer_before",shape.collision_layer)
						shape.collision_layer = 0
		elif age>300.0 and not node.has_meta("furniture_item"):
			_restore(path)
			_scorched.erase(path)


func _restore(path: NodePath) -> void:
	var node := get_node_or_null(path) as Node3D
	if not node or node.has_meta("furniture_item"):
		return
	node.show()
	for shape in node.find_children("*","CollisionObject3D",true,false)+[node]:
		if shape is CollisionObject3D and shape.has_meta("layer_before"):
			shape.collision_layer = int(shape.get_meta("layer_before"))
	for mesh: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
		mesh.material_overlay = null


func _lose_furniture(key: String, id: int) -> void:
	var list: Array = world.property_owners.get(key,{}).get("furniture",[])
	for entry: Dictionary in list.duplicate():
		if int(entry.get("id",0))==id:
			# Was drin oder drauf war, bleibt in der Asche liegen.
			for good: Dictionary in entry.get("goods",[]):
				world.field_site.spawn_collectible(good.item,good.quantity,good.state,entry.at+Vector3.UP*0.4)
			for slot: Dictionary in entry.get("slots",[]):
				world.field_site.spawn_collectible(slot.item,slot.quantity,slot.get("weapon_state",{}),entry.at+Vector3(randf_range(-0.4,0.4),0.4,randf_range(-0.4,0.4)))
			list.erase(entry)
	world.furniture._sync()


static func charred_skin() -> ShaderMaterial:
	if not _char:
		_char = ShaderMaterial.new()
		_char.shader = load("res://charred.gdshader")
	return _char


static func blacken(node: Node) -> void:
	for mesh: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
		if not mesh is Label3D and not mesh is Sprite3D:
			mesh.material_overlay = charred_skin()


# ---------------------------------------------------------------- Bild für Bild

func _own_player() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) if world.players else null


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	now += delta
	if not _flying.is_empty():
		_move_shots(delta)
	_flame_tick -= delta
	if _flame_tick<=0.0:
		_flame_tick = 0.09
		_draw_fires()
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.4
		_hurt_fires()
		if not _scorched.is_empty():
			_tick_things()
	_own_fire = maxf(0.0,_own_fire-delta)


func _draw_fires() -> void:
	var nearest := {}
	var gap := 45.0*45.0
	var view := get_viewport().get_camera_3d()
	var eye: Vector3 = view.global_position if view else Vector3.ZERO
	for i in range(_fires.size()-1,-1,-1):
		var fire := _fires[i]
		if now>=fire.until:
			_fires.remove_at(i)
			continue
		var far: float = eye.distance_squared_to(fire.at)
		if far<gap:
			gap = far
			nearest = fire
		if far<75.0*75.0:
			var size: float = fire.size*clampf((fire.until-now)*0.8,0.25,1.0)
			puff(fire.at+Vector3(randf_range(-0.35,0.35)*size,0.12,randf_range(-0.35,0.35)*size),Vector3(randf_range(-0.2,0.2),randf_range(0.4,1.1),randf_range(-0.2,0.2)),randf_range(0.45,0.8),0.42*size,0.09,1,0.0)
			if randf()<0.16:
				puff(fire.at+Vector3.UP*1.0*size,Vector3(0.15,0.8,0),2.6,0.25,1.1*size,0,0.2)
	for path: NodePath in _burning.keys():
		var actor := get_node_or_null(path) as Node3D
		if not actor or actor.health<=0 or now>_burning[path].until+4.0:
			_burning.erase(path)
			continue
		if eye.distance_squared_to(actor.global_position)<80.0*80.0:
			var low: bool = _burning[path].rolls and now-_burning[path].since>0.7
			for k in 3:
				puff(actor.global_position+Vector3(randf_range(-0.22,0.22),randf_range(0.1,0.4 if low else 1.55),randf_range(-0.22,0.22)),Vector3(0,randf_range(0.5,1.2),0),randf_range(0.3,0.55),0.26,0.07,1,0.0)
			nearest = {"at":actor.global_position} if nearest.is_empty() else nearest
	if _own_fire>0.0 and _own_player():
		puff(_own_player().global_position+Vector3(randf_range(-0.3,0.3),randf_range(-0.7,0.3),randf_range(-0.3,0.3)),Vector3(0,0.9,0),0.5,0.26,0.08,1,0.0)
	for i in range(_smokes.size()-1,-1,-1):
		var cloud := _smokes[i]
		if now>=cloud.until:
			_smokes.remove_at(i)
			continue
		cloud.next -= 0.09
		if cloud.next<=0.0 and now<cloud.until-4.0:
			cloud.next = 0.0 if now-cloud.since<1.6 else 0.45
			for k in 3 if now-cloud.since<1.6 else 2:
				var turn := randf()*TAU
				var out := sqrt(randf())*SMOKE_RADIUS*0.8
				var start: Vector3 = cloud.at-Vector3.UP*1.0
				var life := randf_range(5.0,7.0)
				puff(start+(Vector3(cos(turn),0,sin(turn))*out if now-cloud.since>1.6 else Vector3.ZERO)+Vector3.UP*randf_range(0.0,1.9),Vector3(cos(turn),0.05,sin(turn))*out*1.1 if now-cloud.since<=1.6 else Vector3.ZERO,life,0.7,2.7,3,1.1)
	if not nearest.is_empty():
		_flame_glow(nearest.at+Vector3.UP*0.7)


func _hurt_fires() -> void:
	var player := _own_player()
	if player and player.health>0:
		var hot := _own_fire>0.0
		for fire in _fires:
			if fire.at.distance_squared_to(player.global_position-Vector3.UP*0.85)<pow(fire.size+0.35,2) and not is_instance_valid(player.vehicle):
				hot = true
				_own_fire = maxf(_own_fire,1.2)
		if hot and not player.godmode:
			player.apply_damage(5,player.global_position+Vector3.DOWN,&"fire")
	if not multiplayer.is_server() or _fires.is_empty():
		return
	for actor in get_tree().get_nodes_in_group("county_actor"):
		if actor.health<=0:
			continue
		for fire in _fires:
			if fire.at.distance_squared_to(actor.global_position)<pow(fire.size+0.25,2):
				burn_actor(actor,fire.peer)
				break
	# Feuer frisst sich an Holz weiter.
	var fire: Dictionary = _fires.pick_random()
	if randf()<0.25:
		_burn_things(fire.at+Vector3.UP*0.5,0.9,fire.peer,0.6)


func _process(delta: float) -> void:
	if not world:
		return
	if _puffs.visible:
		_puffs.material_override.set_shader_parameter("now",now)
		var light := 1.0-0.72*float(world.lighting.night_weight) if world.lighting else 1.0
		_puffs.material_override.set_shader_parameter("daylight",Color(light,light,light))
		if now>_puffs_end:
			_puffs.hide()
			_puffs.multimesh.visible_instance_count = 0
			_next_puff = 0
	if _scars.visible:
		_scars.material_override.set_shader_parameter("now",now)
		_scars.visible = now<_scars_end
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy,0.0,delta*34.0)
		_flash.visible = _flash.light_energy>0.02
	if _glow.visible:
		_glow.light_energy = move_toward(_glow.light_energy,0.0,delta*7.0)
		_glow.visible = _glow.light_energy>0.02
	if _dazed>0.0 or _white.visible:
		_dazed = maxf(0.0,_dazed-delta)
		_white.visible = _dazed>0.0
		_white.color = Color(1,1,0.96,clampf(_dazed/2.2,0.0,1.0))
	if _shake>0.0:
		_shake = maxf(0.0,_shake-delta*1.5)
		var view := get_viewport().get_camera_3d()
		if view:
			view.h_offset = sin(now*71.0)*0.10*_shake*_shake
			view.v_offset = cos(now*83.0)*0.12*_shake*_shake
