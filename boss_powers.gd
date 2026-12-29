extends Node3D
## Fähigkeiten der Bosse (Host entscheidet, alle sehen es). Ablauf: Ruf und kurzes Ausholen, dann die Fähigkeit.
## Jede lässt sich ablesen und umgehen: weglaufen, springen, Deckung, Rauch oder Feuer gegen Schwärme.

const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const WINDUP := 0.95
## Reichweite, Pause danach.
const SPEC := {"drill":[9.0,8.0],"flame":[9.0,8.0],"slam":[8.0,8.0],"batteries":[26.0,11.0],"flash":[24.0,11.0],"hook":[20.0,8.0],"bees":[30.0,15.0],
	"doubles":[40.0,24.0],"ink":[30.0,14.0],"dash":[15.0,6.5],"throw":[9.0,8.0],"rats":[24.0,14.0],"charge":[14.0,7.5],"strike":[60.0,13.0],"freeze":[18.0,9.0],
	"summon":[40.0,26.0],"poodles":[26.0,14.0],"antlers":[15.0,8.0],"grenade":[26.0,12.0],"smoke":[30.0,15.0],"backup":[40.0,30.0],"rush":[8.0,9.0],"molotov":[20.0,12.0]}
## Ansturm: Tempo, Dauer, Schaden, Stoß waagerecht, Stoß nach oben.
const RUSH := {"drill":[7.6,1.7,28,2.5,1.5],"dash":[14.0,0.95,34,5.0,2.0],"throw":[8.2,2.0,10,5.0,9.5],"charge":[9.2,2.0,20,10.0,4.0],"antlers":[9.6,2.1,22,8.0,8.0],"rush":[7.8,1.5,16,5.0,2.5]}
const CRY := {"grenade":["Fang!"],"smoke":["Du siehst mich nicht kommen."],"backup":["Alle Mann hierher!"],"flash":["Augen zu!"],"rush":["Jetzt gehörst du mir!"],"molotov":["Brenn!"]}
const SWARM_TIME := 9.5

var world: Node3D
## {kind, at, id, peer, until, tick, mesh}
var _swarms: Array[Dictionary] = []
## Einschläge: {at, when}
var _strikes: Array[Dictionary] = []
var _next_swarm := 0
var _cold := 0.0
var _bar := Control.new()
var _bar_name := Label.new()
var _bar_fill := ColorRect.new()
var _bar_back := ColorRect.new()
var _bar_actor: Node3D
var _bar_tick := 0.0
static var _meshes := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "BossPowers"
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	layer.add_child(_bar)
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for rect in [_bar_back,_bar_fill]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(rect)
	_bar_back.color = Color("#0c0d10c8")
	_bar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_name.add_theme_font_size_override("font_size",18)
	_bar_name.add_theme_color_override("font_outline_color",Color("#0b0b0d"))
	_bar_name.add_theme_constant_override("outline_size",7)
	_bar.add_child(_bar_name)
	_bar.hide()


func reset_session() -> void:
	for swarm in _swarms:
		if is_instance_valid(swarm.node):
			swarm.node.queue_free()
	_swarms.clear()
	_strikes.clear()
	_cold = 0.0
	_bar_actor = null
	_bar.hide()


func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		var call_args: Array = [method]
		call_args.append_array(args)
		callv("rpc",call_args)


# ---------------------------------------------------------------- Ablauf (Host)

## true, solange die Fähigkeit den Boss führt.
func think(record: Dictionary, delta: float, player: CharacterBody3D) -> bool:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var power: String = data.power
	if not SPEC.has(power):
		return false
	var actor: Node3D = record.actor
	if not data.has("power_at"):
		data.power_at = now+randf_range(2.5,4.5)
	var act: Dictionary = data.get("act",{})
	if act.is_empty():
		if not player or now<float(data.power_at) or player.car_pose>0.5 and power in ["drill","slam","hook","throw","freeze"]:
			return false
		var gap := actor.global_position.distance_to(player.global_position)
		if gap>float(SPEC[power][0]) or not world.extras.sees(actor,player,float(SPEC[power][0]),true):
			return false
		data.act = {"since":now,"peer":player.get_multiplayer_authority(),"stage":0,"next":0.0}
		var lines: Array = data.cry if not data.get("cry",[]).is_empty() else CRY.get(power,["Jetzt!"])
		world.extras.say(record,lines.pick_random(),2.2)
		_all(&"_sign",["ready",actor.global_position,actor.global_position])
		return true
	var foe := world.players.get_node_or_null(str(act.peer)) as CharacterBody3D
	if not foe or foe.health<=0:
		_done(record)
		return false
	actor.armed = false
	if act.stage==0:
		actor.response_look = foe.global_position
		world.extras.stand(record,delta,"Holt aus")
		if is_instance_valid(actor.body):
			world.gangs.perform(actor.body,"laut",now-float(act.since))
		if now-float(act.since)>=WINDUP:
			act.stage = 1
			act.since = now
			_begin(record,act,foe)
		return true
	if RUSH.has(power):
		return _rush(record,act,foe,delta)
	if power=="flame":
		return _flames(record,act,foe,delta)
	world.extras.stand(record,delta,"Boss")
	if now-float(act.since)>0.5:
		_done(record)
	return true


func _done(record: Dictionary) -> void:
	var data: Dictionary = record.data
	data.act = {}
	var pause: float = SPEC[data.power][1]
	# Unter 40 % Leben wird er wild.
	var wild: bool = record.actor.health<int(record.look.get("health",100))*0.4
	data.power_at = world.clock.seconds()+pause*randf_range(0.8,1.2)*(0.6 if wild else 1.0)*float(data.get("haste",1.0))


func _begin(record: Dictionary, act: Dictionary, foe: CharacterBody3D) -> void:
	var actor: Node3D = record.actor
	var here: Vector3 = actor.global_position
	var there: Vector3 = foe.global_position
	var hand := here+Vector3.UP*1.5
	match str(record.data.power):
		"slam":
			_all(&"_sign",["slam",here,here])
			for player: CharacterBody3D in world.players.get_children():
				var away: Vector3 = (player.global_position-here).slide(Vector3.UP)
				var ground: Vector3 = world.population._ground(Vector2(player.global_position.x,player.global_position.z))
				# Wer im richtigen Moment springt, dem passiert nichts.
				if away.length()<7.5 and player.health>0 and player.car_pose<0.5 and absf(player.global_position.y-0.85-here.y)<2.0 and player.global_position.y-0.85-ground.y<0.32:
					world.characters._shove(player.get_multiplayer_authority(),away.normalized()*7.0+Vector3.UP*5.0,18)
		"batteries","grenade":
			for i in 3 if record.data.power=="batteries" else 1:
				world.ordnance.throw_item(0,&"grenade",hand,_lob(hand,there+Vector3(randf_range(-1,1),0,randf_range(-1,1))*float(i)*2.2,1.0+i*0.12))
		"flash":
			world.ordnance.throw_item(0,&"flashbang",hand,_lob(hand,there,1.0))
		"molotov":
			_all(&"_sign",["fire",hand,there])
			for i in 2:
				world.ordnance.throw_item(0,&"molotov",hand,_lob(hand,there+Vector3(randf_range(-1,1),0,randf_range(-1,1))*float(i)*3.0,1.0+i*0.15))
		"ink","smoke":
			world.ordnance.throw_item(0,&"smoke_grenade",hand,_lob(hand,here.lerp(there,0.75),0.8))
			world.ordnance.throw_item(0,&"smoke_grenade",hand,Vector3(0,1.5,0))
			if record.data.power=="ink":
				get_tree().create_timer(3.0).timeout.connect(_flank.bind(record.id,int(act.peer)))
		"hook":
			_all(&"_sign",["hook",hand-Vector3.UP*0.3,there])
			var pull := (here-there).slide(Vector3.UP)
			world.characters._shove(int(act.peer),pull.normalized()*clampf(pull.length()*1.25,5.0,17.0)+Vector3.UP*4.0,12)
		"bees","rats","poodles":
			_next_swarm += 1
			_all(&"_release",[_next_swarm,str(record.data.power),here,int(act.peer)])
		"doubles":
			_split(record)
		"strike":
			for i in 5:
				var at := there+(foe.velocity*0.35*i if i<3 else Vector3(randf_range(-5,5),0,randf_range(-5,5)))
				var spot: Vector3 = world.population._ground(Vector2(at.x,at.z))
				if absf(spot.y-there.y)<4.0:
					_strikes.append({"at":spot,"when":world.clock.seconds()+1.5+i*0.45})
					_all(&"_mark",[spot,1.5+i*0.45])
		"freeze":
			_all(&"_sign",["ice",hand,there])
			world.field_site.melee._feedback(int(act.peer),9,here,&"")
			if int(act.peer)==multiplayer.get_unique_id():
				_chill(4.5)
			else:
				_chill.rpc_id(int(act.peer),4.5)
		"summon","backup":
			var index: int = record.data.area
			for i in 3 if record.data.power=="summon" else 2:
				var side := Vector2.from_angle(TAU*i/3.0+randf())*2.4
				world.gangs.areas[index].alive += 1
				world.gangs.enlist(index,world.population._ground(Vector2(here.x,here.z)+side),true)
			world.gangs._publish()


static func _lob(from: Vector3, to: Vector3, time: float) -> Vector3:
	var span := clampf(from.distance_to(to)/14.0,0.55,1.5)*time
	var speed := (to-from)/span
	speed.y = (to.y-from.y)/span+4.9*span
	return speed


## Geradeaus stürmen: Ziel steht beim Losrennen fest, ausweichen hilft.
func _rush(record: Dictionary, act: Dictionary, foe: CharacterBody3D, delta: float) -> bool:
	var actor: Node3D = record.actor
	var spec: Array = RUSH[record.data.power]
	var now: float = world.clock.seconds()
	if not act.has("goal"):
		var way: Vector3 = (foe.global_position-actor.global_position).slide(Vector3.UP).normalized()
		act.goal = foe.global_position-Vector3.UP*0.85+way*3.5
		act.hit = {}
	var before := actor.global_position
	var there: bool = world.extras.go(record,delta,act.goal,float(spec[0]),"Stürmt")
	for player: CharacterBody3D in world.players.get_children():
		var peer := player.get_multiplayer_authority()
		if act.hit.has(peer) or player.health<=0 or player.car_pose>0.5 or player.global_position.distance_to(actor.global_position+Vector3.UP*0.85)>1.55:
			continue
		act.hit[peer] = true
		var way: Vector3 = (act.goal-before).slide(Vector3.UP).normalized()
		actor.strike = 0.30
		world.extras.flash(record,8)
		_all(&"_sign",["impact",player.global_position,player.global_position])
		world.characters._shove(peer,way*float(spec[3])+Vector3.UP*float(spec[4]),int(spec[2]))
	if there or not act.hit.is_empty() or now-float(act.since)>float(spec[1]):
		_done(record)
	return true


func _flames(record: Dictionary, act: Dictionary, foe: CharacterBody3D, delta: float) -> bool:
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	actor.response_look = foe.global_position
	world.extras.stand(record,delta,"Heizt ein")
	if is_instance_valid(actor.body):
		actor.body._reach_hand(1,Vector3(0.10,0.30,-0.40),1.0)
	var from: Vector3 = actor.global_position+Vector3.UP*1.15-actor.global_basis.z*0.7
	var wish := from.direction_to(foe.global_position)
	var way: Vector3 = act.get("way",wish)
	act.way = way.slerp(wish,1.0-exp(-1.7*delta)) if way.angle_to(wish)>0.01 else wish
	if now>=float(act.next):
		act.next = now+0.085
		world.ordnance.flame(0,from,act.way)
	if now-float(act.since)>2.0:
		_done(record)
	return true


## Aus dem Rauch heraus steht er plötzlich hinter einem.
func _flank(id: int, peer: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	var foe := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if record.is_empty() or record.actor.health<=0 or not foe or foe.health<=0 or foe.car_pose>0.1:
		return
	var back: Vector3 = foe.global_basis.z.slide(Vector3.UP).normalized()
	for turn in [0.0,0.5,-0.5,1.0,-1.0]:
		var way := back.rotated(Vector3.UP,turn)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foe.global_position,foe.global_position+way*6.0,1))
		if not hit.is_empty():
			continue
		var at := foe.global_position+way*5.0
		var spot: Vector3 = world.population._ground(Vector2(at.x,at.z))
		if absf(spot.y-(foe.global_position.y-0.85))<1.0 and not world.characters._blocked(spot):
			_all(&"_sign",["puff",record.actor.global_position,spot])
			record.actor.global_position = spot
			record.actor.navigation.clear()
			return


## Der Puppenspieler teilt sich: drei Doppelgänger, die nach einem Treffer verpuffen. Er tauscht mit einem den Platz.
func _split(record: Dictionary) -> void:
	for old in world.extras.of(&"gang_double"):
		world.extras.remove(old.id)
	var actor: Node3D = record.actor
	var spots := [actor.global_position]
	for i in 3:
		var side := Vector2.from_angle(TAU*(i+randf()*0.5)/3.0)*3.4
		var spot: Vector3 = world.population._ground(Vector2(actor.global_position.x,actor.global_position.z)+side)
		if absf(spot.y-actor.global_position.y)<1.2 and not world.characters._blocked(spot):
			spots.append(spot)
	spots.shuffle()
	for spot in spots:
		_all(&"_sign",["puff",spot,spot])
	actor.global_position = spots.pop_back()
	for spot in spots:
		var look: Dictionary = record.look.duplicate(true)
		look.health = 1000
		look.meta = {"gang":record.data.area,"stash_guard":true,"no_corpse":true}
		world.extras.spawn(&"gang_double",spot,actor.rotation.y,look,{"until":world.clock.seconds()+20.0})


func think_double(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,60.0)
	if world.clock.seconds()>float(record.data.until) or not player:
		_all(&"_sign",["puff",actor.global_position,actor.global_position])
		world.extras.remove(record.id)
		return
	if actor.health<1000:
		_all(&"_sign",["puff",actor.global_position,actor.global_position])
		world.extras.remove(record.id)
		return
	world.extras.attack(actor,player.get_multiplayer_authority(),8.0)
	if not world.population.react_with_sidearm(actor,delta,true):
		world.extras.stand(record,delta,"Boss")


func double_dead(record: Dictionary, _killer: int) -> void:
	_all(&"_sign",["puff",record.actor.global_position,record.actor.global_position])
	record.actor.hide()


# ---------------------------------------------------------------- Bilder (alle)

@rpc("authority","call_remote","reliable")
func _sign(kind: String, from: Vector3, to: Vector3) -> void:
	var puffs: Node3D = world.ordnance
	match kind:
		"ready":
			Sounds.play_at(self,&"swish",from,24.0,0.0,0.7)
		"slam":
			Sounds.play_at(self,&"heist_boss_slam",from,60.0,3.0,1.0)
			puffs.scorch(from+Vector3.UP*0.03,Vector3.UP,3.0)
			for i in 34:
				var way := Vector3(sin(i*TAU/34.0),0,cos(i*TAU/34.0))
				puffs.puff(from+way*0.8+Vector3.UP*0.12,way*11.0+Vector3.UP*0.5,0.75,0.35,1.15,3,1.6)
			var view := get_viewport().get_camera_3d()
			if view and view.global_position.distance_to(from)<16.0:
				puffs._shake = maxf(puffs._shake,0.9)
		"impact":
			Sounds.play_at(self,&"heist_boss_slam",from,34.0,0.0,1.3)
			for i in 7:
				puffs.puff(from,Vector3(randf_range(-2,2),randf_range(0,2),randf_range(-2,2)),0.4,0.15,0.55,3,2.0)
		"puff":
			for spot in [from,to]:
				for i in 9:
					puffs.puff(spot+Vector3(randf_range(-0.3,0.3),randf_range(0.2,1.7),randf_range(-0.3,0.3)),Vector3(randf_range(-1,1),randf_range(0,1),randf_range(-1,1)),0.8,0.4,1.0,0,1.5)
			Sounds.play_at(self,&"heist_steam",to,26.0,-6.0,1.5)
		"fire":
			Sounds.play_at(self,&"glass",to,34.0,0.0,1.0)
			for i in 10:
				puffs.puff(to,Vector3(randf_range(-2,2),randf_range(1,3),randf_range(-2,2)),0.6,0.3,0.9,1,1.5)
		"hook":
			Sounds.play_at(self,&"heist_zipline",from,40.0,0.0,1.3)
			_line(from,to,Color("#aab2b6"),0.028,0.45)
		"ice":
			Sounds.play_at(self,&"heist_time_stop",to,40.0,-3.0,1.5)
			_line(from,to,Color("#9fe4ff"),0.05,0.35)
			for i in 12:
				puffs.puff(from.lerp(to,i/12.0),Vector3(randf_range(-0.4,0.4),randf_range(-0.2,0.6),randf_range(-0.4,0.4)),0.8,0.12,0.4,3,1.0)


func _line(from: Vector3, to: Vector3, tint: Color, width: float, seconds: float) -> void:
	var rope := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(width,width,from.distance_to(to))
	rope.mesh = shape
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	rope.material_override = paint
	add_child(rope)
	if from.distance_to(to)>0.1:
		rope.look_at_from_position((from+to)*0.5,to,Vector3.UP if absf(from.direction_to(to).y)<0.98 else Vector3.RIGHT)
	get_tree().create_timer(seconds).timeout.connect(rope.queue_free)


## Roter Rahmen: Hier schlägt gleich etwas ein.
@rpc("authority","call_remote","reliable")
func _mark(at: Vector3, seconds: float) -> void:
	var ring := Node3D.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("#ff3a2a")
	for i in 4:
		var edge := Props.box(ring,Vector3(5.6,0.03,0.22),Vector3(0,0,2.7).rotated(Vector3.UP,i*PI*0.5),paint)
		edge.rotation.y = i*PI*0.5
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = at+Vector3.UP*0.08
	Sounds.play_at(self,&"heist_camera_spot",at,40.0,-4.0,1.2)
	get_tree().create_timer(seconds).timeout.connect(ring.queue_free)


## Kommissarin Frost: Der eigene Spieler wird langsamer.
@rpc("authority","call_remote","reliable")
func _chill(seconds: float) -> void:
	_cold = maxf(_cold,seconds)
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if player:
		player.gear.notice("Eiskalt! Du bist langsamer.")


func pace() -> float:
	return 0.5 if _cold>0.0 else 1.0


# ---------------------------------------------------------------- Schwärme

@rpc("authority","call_remote","reliable")
func _release(id: int, kind: String, at: Vector3, peer: int) -> void:
	var count: int = {"bees":42,"rats":16,"poodles":6}[kind]
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = _creature(kind)
	node.multimesh.instance_count = count
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE*-6.0,Vector3.ONE*12.0)
	node.top_level = true
	add_child(node)
	node.global_position = at+Vector3.UP*(1.2 if kind=="bees" else 0.0)
	_swarms.append({"id":id,"kind":kind,"peer":peer,"node":node,"left":SWARM_TIME,"tick":0.6,"sound":0.0,"speed":Vector3.ZERO,"seed":randf()*9.0})


static func _creature(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var parts: Array = {
		"bees":[["#f5c21c",Vector3(0.035,0.032,0.060),Vector3.ZERO],["#17130c",Vector3(0.037,0.034,0.014),Vector3(0,0,0.006)],["#e8f2f4",Vector3(0.090,0.004,0.028),Vector3(0,0.020,-0.004)]],
		"rats":[["#5a534b",Vector3(0.105,0.085,0.190),Vector3(0,0.058,0.02)],["#6a6258",Vector3(0.070,0.062,0.085),Vector3(0,0.070,-0.110)],["#c98a80",Vector3(0.014,0.014,0.190),Vector3(0,0.045,0.200)],["#c98a80",Vector3(0.090,0.034,0.012),Vector3(0,0.108,-0.085)],["#c22a1e",Vector3(0.050,0.012,0.006),Vector3(0,0.082,-0.154)]],
		"poodles":[["#fbf8f4",Vector3(0.190,0.190,0.260),Vector3(0,0.340,0)],["#fbf8f4",Vector3(0.170,0.170,0.150),Vector3(0,0.500,-0.170)],["#fbf8f4",Vector3(0.130,0.110,0.120),Vector3(0,0.610,-0.150)],["#efe6dc",Vector3(0.070,0.060,0.130),Vector3(0,0.480,-0.280)],["#17130c",Vector3(0.030,0.026,0.014),Vector3(0,0.492,-0.348)],["#c22a1e",Vector3(0.110,0.018,0.006),Vector3(0,0.540,-0.247)],
			["#efe6dc",Vector3(0.036,0.250,0.036),Vector3(-0.065,0.125,-0.090)],["#efe6dc",Vector3(0.036,0.250,0.036),Vector3(0.065,0.125,-0.090)],["#efe6dc",Vector3(0.036,0.250,0.036),Vector3(-0.065,0.125,0.090)],["#efe6dc",Vector3(0.036,0.250,0.036),Vector3(0.065,0.125,0.090)],
			["#fbf8f4",Vector3(0.080,0.080,0.080),Vector3(0,0.500,0.180)],["#c2185b",Vector3(0.150,0.026,0.140),Vector3(0,0.420,-0.140)]]}[kind]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var box := BoxMesh.new()
		box.size = part[1]
		var data := box.get_mesh_arrays()
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		for index: int in data[Mesh.ARRAY_INDEX]:
			tool.set_color(Color(str(part[0])))
			tool.set_normal(normals[index])
			tool.add_vertex(points[index]+part[2])
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.8
	tool.set_material(paint)
	_meshes[kind] = tool.commit()
	return _meshes[kind]


@rpc("authority","call_remote","reliable")
func _disperse(id: int) -> void:
	for swarm in _swarms.duplicate():
		if swarm.id==id:
			swarm.node.queue_free()
			_swarms.erase(swarm)


func _move_swarms(delta: float) -> void:
	var time := Time.get_ticks_msec()*0.001
	for swarm in _swarms.duplicate():
		swarm.left -= delta
		var node: MultiMeshInstance3D = swarm.node
		var foe := world.players.get_node_or_null(str(swarm.peer)) as CharacterBody3D
		var bees: bool = swarm.kind=="bees"
		if swarm.left<=0.0:
			node.queue_free()
			_swarms.erase(swarm)
			continue
		if foe and foe.health>0:
			var goal: Vector3 = foe.global_position+Vector3.UP*(0.45 if bees else -0.85)
			var way := goal-node.global_position
			var top := 6.6 if bees else 6.2 if swarm.kind=="rats" else 7.0
			swarm.speed = swarm.speed.lerp(way.limit_length(1.0)*top,1.0-exp(-3.2*delta))
			var next: Vector3 = node.global_position+swarm.speed*delta
			if not bees:
				var floor_at: Dictionary = world.ordnance._ray(next+Vector3.UP*0.8,next-Vector3.UP*2.5)
				if not floor_at.is_empty():
					next.y = floor_at.position.y
			node.global_position = next
		var heading := atan2(-swarm.speed.x,-swarm.speed.z)
		for i in node.multimesh.instance_count:
			var phase: float = i*2.399+swarm.seed
			var at: Vector3
			var spin := Basis(Vector3.UP,heading)
			if bees:
				var r := 0.35+0.65*fposmod(i*0.618,1.0)
				at = Vector3(cos(phase+time*(3.0+r*3.0)),sin(phase*1.7+time*4.3)*0.8,sin(phase+time*(3.0+r*3.0)))*r
				spin = Basis(Vector3.UP,-phase-time*(3.0+r*3.0))
			else:
				var spread := 0.25+(0.34 if swarm.kind=="rats" else 0.55)*sqrt(float(i))
				at = Vector3(cos(phase),0,sin(phase))*spread
				at.y = absf(sin(time*13.0+phase))*(0.035 if swarm.kind=="rats" else 0.10)
				spin = Basis(Vector3.UP,heading+sin(time*5.0+phase)*0.25)
			node.multimesh.set_instance_transform(i,Transform3D(spin,at))
		swarm.sound -= delta
		if swarm.sound<=0.0:
			swarm.sound = 0.7
			Sounds.play_at(self,&"heist_tune" if bees else &"heist_crawl",node.global_position,16.0,-8.0,2.2 if bees else 1.9)
		if not multiplayer.is_server():
			continue
		swarm.tick -= delta
		if swarm.tick>0.0:
			continue
		swarm.tick = 0.5
		# Rauch und Feuer vertreiben sie.
		var here := node.global_position+Vector3.UP*0.4
		var gone: bool = world.ordnance._smokes.any(func(cloud): return cloud.at.distance_to(here)<4.0) or world.ordnance._fires.any(func(fire): return fire.at.distance_to(node.global_position)<1.8)
		if gone:
			_all(&"_disperse",[swarm.id])
			continue
		for player: CharacterBody3D in world.players.get_children():
			if player.health>0 and player.car_pose<0.5 and player.global_position.distance_to(here)<1.45:
				world.field_site.melee._feedback(player.get_multiplayer_authority(),{"bees":5,"rats":6,"poodles":8}[swarm.kind],here,&"")


## Eine Explosion in der Nähe räumt den Schwarm ab (county_ordnance.gd).
func blast(at: Vector3, reach: float) -> void:
	for swarm in _swarms.duplicate():
		if swarm.node.global_position.distance_to(at)<reach+1.0:
			_all(&"_disperse",[swarm.id])


# ---------------------------------------------------------------- Leben des Bosses im Bild

func _show_bar(delta: float) -> void:
	_bar_tick -= delta
	if _bar_tick<=0.0:
		_bar_tick = 0.4
		_bar_actor = null
		var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
		if player and player.health>0:
			for record in world.extras.of(&"gang_boss"):
				if record.actor.health>0 and record.actor.global_position.distance_to(player.global_position)<55.0:
					_bar_actor = record.actor
					_bar_name.text = str(record.look.name)
					_bar.set_meta("full",float(record.look.health))
					_bar_fill.color = Color(str(record.look.get("tint","#c42a1e")))
	_bar.visible = is_instance_valid(_bar_actor) and _bar_actor.health>0 and world.gangs._show<0.0 and world._active_panel==null
	if not _bar.visible:
		return
	var size := get_viewport().get_visible_rect().size
	var wide := minf(size.x*0.34,430.0)
	var at := Vector2((size.x-wide)*0.5,size.y*0.115)
	_bar_name.position = at-Vector2(100,27)
	_bar_name.size = Vector2(wide+200,24)
	_bar_back.position = at-Vector2(3,3)
	_bar_back.size = Vector2(wide+6,15)
	_bar_fill.position = at
	_bar_fill.size = Vector2(wide*clampf(_bar_actor.health/float(_bar.get_meta("full",400.0)),0.0,1.0),9)


func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_cold = maxf(0.0,_cold-delta)
	if not _swarms.is_empty():
		_move_swarms(delta)
	if not _strikes.is_empty() and multiplayer.is_server():
		for strike in _strikes.duplicate():
			if world.clock.seconds()>=float(strike.when):
				_strikes.erase(strike)
				world.ordnance.explode(strike.at+Vector3.UP*0.2,4.0,0,Vector3.UP,0.55)


func _process(delta: float) -> void:
	if world and world.in_game:
		_show_bar(delta)
	elif _bar.visible:
		_bar.hide()
