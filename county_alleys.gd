extends Node3D
## Leben in den Gassen: Pausen, Raucher, Obdachlose, Trinker, kleine Geschäfte, Nachbarn, Spaziergänger. Wer was sagt und
## tut, steht in assets/street_talk.json (tools/city/street_talk.py). Der Host verteilt die Szenen rund um die Spieler auf
## freie Plätze an den Hauswänden; Figuren und Bewegung laufen über county_extras.gd.

const Dressing := preload("res://alley_dressing.gd")
const Voices := preload("res://voice_bank.gd")
const TALK := "res://assets/street_talk.json"
const SCENES := 3
const NEAREST := 24.0
const FARTHEST := 62.0
const GONE := 92.0
const GIFT := 5
## Tagsüber oder abends lieber gesehen
const DAY := ["nachbarn","katzenfrau","leser","fahrrad","haendler","sport","rentner","tourist","muellmann","umzug","pause_bau","geht_oma","karten"]
const NIGHT := ["trinker","trinker_solo","deal","paket","clique","sprayer","obdach_gruppe","obdach_schlaeft","paar"]

var world: Node3D
var talk := {}
## Szene: {key, ids, at, next, line, step, talk}
var scenes := {}
var _grid := {}
var _tick := 3.0
var _speak := 0.0
var _recent: Array[String] = []
var _next := 0


func setup(owner: Node3D) -> void:
	world = owner
	name = "Alleys"
	talk = JSON.parse_string(FileAccess.get_file_as_string(TALK))
	world.extras.brains[&"alley"] = _think
	world.extras.deaths[&"alley"] = _dead


func reset_session() -> void:
	scenes.clear()
	_recent.clear()
	_tick = 3.0


func _index() -> void:
	for spot in world.city.infill.spots:
		var cell := Vector2i(floori(float(spot[0])/32.0),floori(float(spot[1])/32.0))
		if not _grid.has(cell):
			_grid[cell] = []
		_grid[cell].append(spot)


# ---------------------------------------------------------------- Szenen verteilen (Host)

func _physics_process(delta: float) -> void:
	if not world.in_game or not multiplayer.is_server():
		return
	_speak -= delta
	if _speak<=0.0:
		_speak = 0.25
		_converse()
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.9
	if _grid.is_empty():
		_index()
	for id in scenes.keys():
		var scene: Dictionary = scenes[id]
		scene.ids = scene.ids.filter(func(one): return world.extras.all.has(one))
		if scene.ids.is_empty():
			scenes.erase(id)
		elif not scene.get("held",false) and not world.extras.nearest_player(scene.at,GONE):
			remove(id)
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player) or absf(player.global_position.y)>9.0:
			continue
		var near := 0
		for scene in scenes.values():
			near += int(scene.at.distance_squared_to(player.global_position)<FARTHEST*FARTHEST*1.4)
		if near<SCENES:
			_seek(player)


func remove(id: int) -> void:
	for one in scenes.get(id,{}).get("ids",[]):
		world.extras.remove(one)
	scenes.erase(id)


func _seek(player: CharacterBody3D) -> void:
	var here := player.global_position
	var cell := Vector2i(floori(here.x/32.0),floori(here.z/32.0))
	var space := get_world_3d().direct_space_state
	for attempt in 7:
		var list: Array = _grid.get(cell+Vector2i(randi_range(-2,2),randi_range(-2,2)),[])
		if list.is_empty():
			continue
		var spot: Array = list.pick_random()
		var at := Vector3(float(spot[0]),0.0,float(spot[1]))
		var gap := at.distance_to(Vector3(here.x,0,here.z))
		if gap<NEAREST or gap>FARTHEST or _taken(at):
			continue
		if gap<46.0:
			# Niemand soll vor den Augen des Spielers auftauchen.
			var ray := PhysicsRayQueryParameters3D.create(here+Vector3.UP*0.6,at+Vector3(sin(float(spot[2])),1.3,cos(float(spot[2]))),1)
			if space.intersect_ray(ray).is_empty():
				continue
		stage(pick(str(spot[4]),float(spot[3])),spot)
		return


func _taken(at: Vector3) -> bool:
	for scene in scenes.values():
		if scene.at.distance_squared_to(at)<15.0*15.0:
			return true
	return false


## Welche Szene passt zum Thema dieser Ecke, zur Tageszeit, und war nicht gerade erst da?
func pick(theme: String, room: float) -> String:
	var dark: bool = world.clock.darkness>0.5
	var total := 0.0
	var chances := {}
	for key: String in talk:
		var scene: Dictionary = talk[key]
		if scene.get("event",false) or theme not in scene.themes or key in _recent or scene.roles.size()>2 and room<2.8:
			continue
		var chance := float(scene.weight)
		if dark and key in DAY:
			chance *= 0.15
		elif not dark and key in NIGHT:
			chance *= 0.45
		chances[key] = chance
		total += chance
	var draw := randf()*total
	for key: String in chances:
		draw -= chances[key]
		if draw<=0.0:
			return key
	return "wartet"


## Szene an diesem Platz [x, z, Drehung, Breite, Thema] aufbauen. Liefert ihre Nummer.
func stage(key: String, spot: Array, held := false) -> int:
	var plan: Dictionary = talk[key]
	_recent.append(key)
	if _recent.size()>9:
		_recent.pop_front()
	_next += 1
	var base := Vector3(float(spot[0]),0.0,float(spot[1]))
	var turn := Basis(Vector3.UP,float(spot[2]))
	var flip := -1.0 if randf()<0.5 else 1.0
	var ids := []
	for i in plan.roles.size():
		var role: Dictionary = plan.roles[i]
		if role.has("maybe") and randf()>float(role.maybe):
			continue
		var place: Array = role.at
		var at: Vector3 = base+turn*Vector3(float(place[0])*flip+randf_range(-0.06,0.06),0,float(place[1]))
		at.y = world.population._ground(Vector2(at.x,at.z)).y
		var yaw := float(spot[2])+PI+deg_to_rad(float(place[2])*flip)
		var seat := str(role.seat)
		var look := {"seed":randi(),"title":role.title,"voice":role.voice,"outfit":_dress(role),"meta":{}}
		if role.voice in ["frau_1","frau_2","granny"]:
			look.appearance = {"women_style":randi()%3,"cut":[0,2].pick_random(),"hair":4 if role.voice=="granny" else randi()%4,"skin":randi()%4,"pants":randi()%3,"face":1}
		if role.has("beg"):
			look.meta.beggar = true
		var props := []
		if seat!="":
			props.append(seat)
		if i==0 and str(plan.get("prop",""))!="":
			props.append(str(plan.prop)+"_mitte")
		if not props.is_empty():
			look.props = props
			look.furnish = turn
			look.flip = flip
		if seat!="" or role.get("sit",false):
			look.seat = 0.52
		var record: Dictionary = world.extras.spawn(&"alley",at,yaw,look,{"role":role,"scene":_next,"index":i,"at":at,"yaw":yaw,"act":randi()%role.acts.size(),"until":world.clock.seconds()+randf_range(4.0,12.0),
			"phase":"calm","side":float(place[0])*flip})
		ids.append(record.id)
	scenes[_next] = {"key":key,"ids":ids,"at":base+turn*Vector3(0,0,1.0),"next":world.clock.seconds()+randf_range(0.5,3.0),"talk":[],"step":0,"order":randi(),"held":held}
	return _next


func _dress(role: Dictionary) -> Dictionary:
	var worn := {&"shirt":StringName(role.shirts.pick_random()),&"pants":StringName(role.pants.pick_random())}
	var hat: String = role.head.pick_random()
	if hat!="":
		worn[&"headwear"] = StringName(hat)
	if role.has("shoes"):
		worn[&"shoes"] = StringName(role.shoes)
	return worn


# ---------------------------------------------------------------- Gespräche

func _converse() -> void:
	var now: float = world.clock.seconds()
	for scene in scenes.values():
		if now<float(scene.next):
			continue
		var player: CharacterBody3D = world.extras.nearest_player(scene.at,17.0)
		if not player or not Voices.chatter:
			scene.next = now+1.0
			continue
		var lines: Array = talk[scene.key].talk
		if scene.talk.is_empty():
			if lines.is_empty():
				scene.next = now+60.0
				continue
			scene.order += 1
			scene.talk = lines[int(scene.order)%lines.size()]
			scene.step = 0
		var line: Array = scene.talk[scene.step]
		var speaker := _member(scene,int(line[0]))
		scene.step += 1
		var ended: bool = scene.step>=scene.talk.size()
		var length := 1.1+str(line[1]).length()*0.062
		if not speaker.is_empty() and speaker.data.phase=="calm":
			if not Voices.may_talk(speaker.actor.global_position,length,false):
				scene.step -= 1
				scene.next = now+0.8
				continue
			world.extras.say(speaker,str(line[1]),length+0.5)
			# Die anderen schauen den an, der spricht.
			for id in scene.ids:
				var other: Dictionary = world.extras.all.get(id,{})
				if not other.is_empty() and id!=speaker.id:
					other.data.watch = speaker.actor.global_position+Vector3.UP*1.4
					other.data.watch_until = now+length+0.6
		scene.next = now+length+0.95+(randf_range(9.0,20.0) if ended else 0.0)
		if ended:
			scene.talk = []


func _member(scene: Dictionary, index: int) -> Dictionary:
	for id in scene.ids:
		var record: Dictionary = world.extras.all.get(id,{})
		if not record.is_empty() and int(record.data.index)==index and is_instance_valid(record.actor) and record.actor.health>0 and record.actor.ko==0:
			return record
	return {}


# ---------------------------------------------------------------- Verhalten

func _think(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var role: Dictionary = data.role
	var now: float = world.clock.seconds()
	if data.has("event") and world.events.drive(record,delta) or data.has("quest") and world.quests.fight(record,delta):
		return
	if world.characters._flees(record,delta):
		data.phase = "gone"
		return
	if data.phase=="gone":
		# Wer einmal weggelaufen ist, kommt nicht zurück.
		world.characters._wander(record,delta,1.5,"Unterwegs")
		return
	if data.phase=="run":
		world.extras.run_from(record,delta,data.danger,5.2,"Flieht")
		if now>float(data.until):
			data.phase = "gone"
			data.goal = actor.global_position
		return
	if role.has("walk"):
		_walk(record,delta,role,now)
		return
	if now>float(data.get("look",0.0)):
		data.look = now+0.4+randf()*0.2
		var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,9.0)
		if player and player.car_pose<0.03 and world.crime.masked(player.get_multiplayer_authority()) and world.characters.armed(player) and world.extras.sees(actor,player,9.0,true) and str(role.acts[0])!="Schläft":
			_scare(record,player.global_position,6.0)
			return
		if role.get("shady",false) and _police_near(actor.global_position):
			_scare(record,data.police,8.0)
			return
	if now>float(data.until):
		data.act = (int(data.act)+randi_range(1,maxi(1,role.acts.size()-1)))%role.acts.size()
		data.until = now+randf_range(7.0,18.0)
	var act := str(role.acts[data.act])
	var seated: bool = role.seat not in ["","matte"] or role.get("sit",false)
	if Vector2(actor.global_position.x-data.at.x,actor.global_position.z-data.at.z).length()>(0.6 if seated else 1.1) and actor.knock.length_squared()<0.01:
		world.extras.go(record,delta,data.at,1.4,"Geht zurück")
		return
	record.label = act
	record.seated = seated
	record.lying = act=="Schläft"
	var watching: bool = now<float(data.get("watch_until",0.0)) and not record.lying
	actor.response_look = data.watch if watching else Vector3.INF
	if not watching:
		actor.rotation.y = lerp_angle(actor.rotation.y,data.yaw,1.0-exp(-5.0*delta))
	actor.pose(delta,Vector3.ZERO,act,record.lying,seated)


func _scare(record: Dictionary, danger: Vector3, seconds: float) -> void:
	var scene: Dictionary = scenes.get(record.data.scene,{})
	for id in scene.get("ids",[record.id]):
		var other: Dictionary = world.extras.all.get(id,{})
		if other.is_empty() or other.data.phase!="calm" or other.actor.ko!=0:
			continue
		other.data.phase = "run"
		other.data.danger = danger
		other.data.until = world.clock.seconds()+seconds+randf()*2.0
		other.actor.response_look = Vector3.INF
	scene.talk = []
	scene.next = world.clock.seconds()+30.0


func _police_near(at: Vector3) -> bool:
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body.uniform and body.health>0 and body.ko==0 and body.visible and not is_instance_valid(body.seated_car) and body.global_position.distance_squared_to(at)<15.0*15.0:
			for record in world.extras.of(&"alley"):
				if record.actor.global_position.distance_squared_to(at)<0.01:
					record.data.police = body.global_position
			return true
	return false


## Spaziergänger: von Platz zu Platz durch die Gassen.
func _walk(record: Dictionary, delta: float, role: Dictionary, now: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	if role.get("follow",false):
		var lead := _member(scenes.get(data.scene,{"ids":[]}),0)
		if not lead.is_empty() and lead.id!=record.id:
			var beside: Vector3 = lead.actor.global_position+lead.actor.global_basis.x*0.85+lead.actor.global_basis.z*0.15
			if actor.global_position.distance_to(beside)>0.95:
				world.extras.go(record,delta,beside,float(role.walk)*(1.5 if actor.global_position.distance_to(beside)>2.5 else 1.08),role.acts[0])
			else:
				world.extras.stand(record,delta,role.acts[0])
			return
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,role.acts[0])
		return
	if not data.has("goal") or actor.nav_blocked>1.5 or world.extras.go(record,delta,data.goal,float(role.walk),role.acts[0]):
		actor.nav_blocked = 0.0
		actor.navigation.clear()
		data.pause = now+randf_range(0.4,4.0)
		data.goal = _somewhere(actor.global_position)
	var scene: Dictionary = scenes.get(data.scene,{})
	if not scene.is_empty():
		scene.at = actor.global_position


func _somewhere(from: Vector3) -> Vector3:
	for attempt in 6:
		var list: Array = _grid.get(Vector2i(floori(from.x/32.0)+randi_range(-1,1),floori(from.z/32.0)+randi_range(-1,1)),[])
		if list.is_empty():
			continue
		var spot: Array = list.pick_random()
		var at := Vector3(float(spot[0])+sin(float(spot[2]))*1.5,0,float(spot[1])+cos(float(spot[2]))*1.5)
		if at.distance_to(from)>14.0:
			return world.population._ground(Vector2(at.x,at.z))
	return from


func _dead(record: Dictionary, killer: int) -> void:
	var loot := int(record.data.role.get("loot",0))
	if loot==0 or killer<=0:
		return
	var at: Vector3 = record.actor.global_position+Vector3.UP*0.6
	world.field_site.spawn_collectible(&"blunt",randi_range(1,3),{},at)
	if loot>1 or randf()<0.35:
		world.field_site.spawn_collectible(&"cash_bundle",1,{},at+Vector3(0.3,0,0))


# ---------------------------------------------------------------- Kleingeld geben

## Wer sich hier über etwas Kleingeld freut (auf jedem Rechner).
func beggar(player: CharacterBody3D) -> Node3D:
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
	for record in world.extras.of(&"alley"):
		var actor: Node3D = record.actor
		if not actor.has_meta("beggar") or actor.has_meta("thanked") or actor.health<=0 or actor.ko!=0:
			continue
		var offset: Vector3 = (actor.global_position-player.global_position).slide(Vector3.UP)
		if offset.length()<2.3 and (offset.length()<0.6 or offset.normalized().dot(facing)>0.5):
			return actor
	return null


func give(player: CharacterBody3D) -> void:
	var actor := beggar(player)
	if not actor:
		return
	var id := int(actor.get_meta("extra"))
	if multiplayer.is_server():
		_give(multiplayer.get_unique_id(),id)
	else:
		_ask.rpc_id(1,id)


@rpc("any_peer","call_remote","reliable")
func _ask(id: int) -> void:
	if multiplayer.is_server():
		_give(multiplayer.get_remote_sender_id(),id)


func _give(peer: int, id: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	if record.is_empty() or record.kind!=&"alley" or record.actor.has_meta("thanked") or not record.data.role.has("beg"):
		return
	var player: Node3D = world.players.get_node_or_null(str(peer))
	if not player or player.global_position.distance_to(record.actor.global_position)>4.0:
		return
	if not world.market.pay(peer,GIFT):
		world.quests._tell(peer,"Du hast selbst keine $%d." % GIFT)
		return
	_thanked(id)
	if not multiplayer.get_peers().is_empty():
		_thanked.rpc(id)
	world.extras.say(record,record.data.role.beg.pick_random(),4.5)
	world.world_xp.gain(2,"Kleingeld gegeben")
	if randf()<0.14:
		# Manche haben etwas, das sie nicht mehr brauchen.
		world.field_site.spawn_collectible([&"bandage",&"lockpick",&"dollar_coin",&"blunt"].pick_random(),1,{},record.actor.global_position+record.actor.global_basis.x*0.7+Vector3.UP*0.5)


@rpc("authority","call_remote","reliable")
func _thanked(id: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	if not record.is_empty() and is_instance_valid(record.actor):
		record.actor.set_meta("thanked",true)


# ---------------------------------------------------------------- Mitgebrachte Sachen

static var _paint: StandardMaterial3D


## Sitzkiste, Matte, Tonne: ein Aufruf je Figur, verschwindet mit ihr.
static func furnish(actor: Node3D, props: Array, turn: Basis, flip := 1.0) -> void:
	var parts := []
	for prop: String in props:
		var middle := prop.ends_with("_mitte")
		var shift := Vector3(0.75,0,0.55) if middle else Vector3.ZERO
		for part in _parts(prop.trim_suffix("_mitte"),int(actor.get_meta("extra",0))):
			var at: Vector3 = part[0]+shift
			parts.append([Vector3(at.x*flip,at.y,at.z),part[1],part[2],part[3]*Vector3(1,flip,flip)])
	if parts.is_empty():
		return
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.9
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i,Transform3D(Basis.from_euler(parts[i][3])*Basis.from_scale(parts[i][1]),parts[i][0]))
		batch.set_instance_color(i,parts[i][2])
	var node := MultiMeshInstance3D.new()
	node.name = "Sachen"
	node.multimesh = batch
	node.material_override = _paint
	node.visibility_range_end = 70.0
	node.top_level = true
	actor.add_child(node)
	node.global_transform = Transform3D(turn,actor.global_position)


static func _parts(prop: String, number: int) -> Array:
	var tint := func(list: Array) -> Color: return Color(list[number%list.size()]).srgb_to_linear()
	match prop:
		"kiste": return [[Vector3(0,0.19,0),Vector3(0.44,0.38,0.36),tint.call(Dressing.PLASTIC),Vector3(0,0.1,0)],[Vector3(0,0.385,0),Vector3(0.46,0.02,0.38),tint.call(Dressing.CARTON),Vector3(0,0.1,0)]]
		"karton": return [[Vector3(0,0.19,0),Vector3(0.52,0.38,0.44),tint.call(Dressing.CARTON),Vector3(0,-0.15,0)],[Vector3(0,0.383,0),Vector3(0.07,0.008,0.45),Color("#d8c49a").srgb_to_linear(),Vector3(0,-0.15,0)]]
		"pappe": return [[Vector3(0,0.02,0.25),Vector3(1.7,0.035,0.95),tint.call(Dressing.CARTON),Vector3(0,0.05,0)],[Vector3(0,0.20,0),Vector3(0.56,0.34,0.44),tint.call(Dressing.FABRIC),Vector3(0,0.1,0)],
			[Vector3(-0.62,0.16,0.02),Vector3(0.40,0.28,0.32),tint.call(Dressing.BAG),Vector3(0.1,0.4,0)],[Vector3(0.62,0.055,0.52),Vector3(0.11,0.10,0.11),Color("#d8d2c0").srgb_to_linear(),Vector3.ZERO],[Vector3(0.62,0.30,-0.10),Vector3(0.34,0.44,0.03),tint.call(Dressing.CARTON).lightened(0.15),Vector3(-0.25,0,0)]]
		"matte": return [[Vector3(0,0.05,0),Vector3(2.0,0.09,0.95),tint.call(["#cfc6b0","#8f9aa2"]),Vector3.ZERO],[Vector3(0.78,0.13,0),Vector3(0.34,0.10,0.52),Color("#d8d2c4").srgb_to_linear(),Vector3(0,0.1,0)],[Vector3(-0.2,0.16,0.75),Vector3(0.38,0.30,0.30),tint.call(Dressing.BAG),Vector3(0,0.5,0)]]
		"bank": return [[Vector3(0.45,0.36,0),Vector3(1.9,0.06,0.42),tint.call(Dressing.WOOD),Vector3.ZERO],[Vector3(0.45,0.70,-0.24),Vector3(1.9,0.30,0.05),tint.call(Dressing.WOOD),Vector3(-0.12,0,0)],[Vector3(-0.30,0.17,0),Vector3(0.07,0.34,0.36),Color("#33383b").srgb_to_linear(),Vector3.ZERO],[Vector3(1.20,0.17,0),Vector3(0.07,0.34,0.36),Color("#33383b").srgb_to_linear(),Vector3.ZERO]]
		"tonne": return Dressing.parts(Dressing.BARREL,number).map(func(part): return [part[0]-Vector3(0,0,0.72),part[1],part[2],part[3]])
	return []
