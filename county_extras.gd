extends Node3D
## Besondere Figuren (Auftragsziele, Banden, Zivilisten mit eigenen Eigenschaften). Der Host denkt für sie, die
## anderen bekommen Ort und Haltung geschickt. Verhalten steht in den angemeldeten "Gehirnen" (brains):
## brain(record, delta) stellt die Figur in jedem Schritt mit stand() oder go() hin.

const Citizen := preload("res://city_resident.gd")
const Property := preload("res://property_profile.gd")
const SimLod := preload("res://sim_lod.gd")
const OUTLINE := preload("res://outline.gdshader")
const Voices := preload("res://voice_bank.gd")
const SYNC := 0.12
const TELL := 150.0
const AMBIENT := [&"hero",&"influencer",&"rich",&"bodyguard",&"drunk",&"granny",&"thief",&"prophet",&"nerd",&"neighbor",&"jogger",&"tourist",&"geek",&"alley",&"schlafwandler",&"sammlerin",&"putzkraft",&"zocker"]

var world: Node3D
## id: {id, kind, actor, data (nur Host), label, look, net…}
var all := {}
var brains := {}
## kind: Callable(record, killer), einmal beim Tod (Host)
var deaths := {}
var _next_id := 0
var _sync := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	name = "Extras"


func reset_session() -> void:
	for id in all.keys():
		_drop(id)
	_next_id = 0


func record_of(actor: Node) -> Dictionary:
	return all.get(actor.get_meta("extra",-1),{}) if is_instance_valid(actor) else {}


## Alle, deren Figur es noch gibt.
func live() -> Array:
	return all.values().filter(func(record): return is_instance_valid(record.actor))


func of(kind: StringName) -> Array:
	return all.values().filter(func(record): return record.kind==kind and is_instance_valid(record.actor))


## Nur Host. look: name, title, seed, sidearm, appearance, outfit, dyes, uniform, uniform_color, health, meta {…}
func spawn(kind: StringName, at: Vector3, yaw: float, look: Dictionary, data := {}) -> Dictionary:
	if not multiplayer.is_server():
		return {}
	_next_id += 1
	_build(_next_id,kind,at,yaw,look,int(look.get("health",100)))
	if not multiplayer.get_peers().is_empty():
		_build.rpc(_next_id,kind,at,yaw,look,int(look.get("health",100)))
	var record: Dictionary = all[_next_id]
	record.data = data
	return record


@rpc("authority","call_remote","reliable")
func _build(id: int, kind: StringName, at: Vector3, yaw: float, look: Dictionary, health: int) -> void:
	if all.has(id):
		return
	var actor := Citizen.new()
	actor.name = "Extra_%d" % id
	world.population.add_child(actor)
	var identity: Dictionary = Property.make(int(look.get("seed",id*77+5)),"house")
	identity.description = str(look.get("title","Zivilist"))
	identity.sidearm = StringName(look.get("sidearm",&""))
	if look.has("name"):
		identity.owner = look.name
	for key in ["appearance","uniform_color","uniform","outfit","dyes","merchant"]:
		if look.has(key):
			identity[key] = look[key]
	var police: bool = look.get("police",false)
	actor.build(identity,police)
	if police:
		actor.duty_weapon = StringName(look.get("sidearm",&"pistol"))
	elif StringName(look.get("sidearm",&""))!=&"":
		actor.duty_weapon = StringName(look.sidearm)
	actor.global_position = at
	actor.rotation.y = yaw
	actor.health = health
	actor.set_meta("full_health",int(look.get("health",health)))
	actor.set_meta("extra",id)
	if look.has("seat"):
		actor.chair_hip_height = float(look.seat)
	if look.has("props"):
		preload("res://county_alleys.gd").furnish(actor,look.props,look.furnish,float(look.get("flip",1.0)))
	if look.has("reach"):
		actor.detail_reach = float(look.reach)
	for key in look.get("meta",{}):
		actor.set_meta(key,look.meta[key])
	if look.get("meta",{}).has("wesen"):
		var size: Array = look.meta.wesen
		for child in actor.get_children():
			if child is CollisionShape3D and child.shape is CapsuleShape3D:
				child.shape.radius = size[0]
				child.shape.height = maxf(size[1],size[0]*2.0)
				child.position.y = child.shape.height*0.5+0.02
	all[id] = {"id":id,"kind":kind,"actor":actor,"look":look,"data":{},"label":identity.description,"seated":false,"lying":false,
		"to":at,"yaw":yaw,"aim":Vector3.INF,"armed":false,"lag":0.0,"dead":-1.0}


## Freier Stehplatz bei at: Boden darunter, nichts im Weg, kein Schacht und keine Wand. site = Haus, wenn die Person drinnen steht.
func fit(at: Vector3, site: Node3D = null) -> Vector3:
	var space := get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.5
	probe.shape = shape
	probe.collision_mask = 1
	for ring in 9:
		for step in (1 if ring==0 else 10):
			var spot := at+Vector3.FORWARD.rotated(Vector3.UP,TAU*step/10.0+ring*0.3)*ring*0.65
			if not site:
				spot.y = world.population._ground(Vector2(spot.x,spot.z)).y
			probe.transform.origin = spot+Vector3.UP*1.0
			if not space.intersect_shape(probe,1).is_empty():
				continue
			var chest := spot+Vector3.UP*1.0
			if site:
				if not site.inside_footprint(chest,-0.3) or space.intersect_ray(PhysicsRayQueryParameters3D.create(chest,spot-Vector3.UP*0.25,1)).is_empty():
					continue
			elif not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest+Vector3.UP*40.0,chest,1)).is_empty():
				continue
			var free := 0
			for i in 8:
				free += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(chest,chest+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/8.0)*1.7,1)).is_empty())
			if free>=3:
				return spot
	return at


func remove(id: int) -> void:
	if not multiplayer.is_server() or not all.has(id):
		return
	_drop(id)
	if not multiplayer.get_peers().is_empty():
		_drop.rpc(id)


@rpc("authority","call_remote","reliable")
func _drop(id: int) -> void:
	var record: Dictionary = all.get(id,{})
	all.erase(id)
	if not record.is_empty() and is_instance_valid(record.actor):
		record.actor.queue_free()


func sync_peer(peer: int) -> void:
	for record in all.values():
		var actor: Node3D = record.actor
		if is_instance_valid(actor) and actor.health>0:
			_build.rpc_id(peer,record.id,record.kind,actor.global_position,actor.rotation.y,record.look,actor.health)
			if actor.has_meta("outlined"):
				_mark.rpc_id(peer,record.id,actor.get_meta("outlined"))


# ---------------------------------------------------------------- Haltung (Host, aus den Gehirnen)

func stand(record: Dictionary, delta: float, label: String, seated := false, surrender := false) -> void:
	record.label = label
	record.seated = seated
	record.lying = false
	record.actor.pose(delta,Vector3.ZERO,label,false,seated,surrender)


## Läuft zum Ziel (auch durch Häuser). true, wenn er da ist.
func go(record: Dictionary, delta: float, goal: Vector3, speed: float, label: String) -> bool:
	record.label = label
	record.seated = false
	record.lying = false
	var actor: Citizen = record.actor
	var gap := Vector2(goal.x-actor.global_position.x,goal.z-actor.global_position.z).length()
	if gap<0.9 and absf(goal.y-actor.global_position.y)<2.0:
		actor.pose(delta,Vector3.ZERO,label,false)
		return true
	var motion: Vector3 = world.population._follow_building_route(actor,goal,speed,delta,world.clock.seconds())
	actor.pose(delta,motion,label,false)
	return false


## Weg von danger, solange der Weg frei ist.
func run_from(record: Dictionary, delta: float, danger: Vector3, speed: float, label: String) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var here := actor.global_position
	if not data.has("escape") or here.distance_to(data.escape)<1.6 or actor.nav_blocked>0.5 or world.clock.seconds()>float(data.get("escape_until",0.0)):
		var best := Vector3.INF
		var rating := -INF
		var space := get_world_3d().direct_space_state
		for i in 10:
			var way := Vector2.from_angle(TAU*i/10.0+randf()*0.4)
			var goal: Vector3 = world.population._ground(Vector2(here.x,here.z)+way*randf_range(12.0,20.0))
			if absf(goal.y-here.y)>4.0:
				continue
			var value: float = goal.distance_to(danger)-here.distance_to(danger)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(here+Vector3.UP*0.9,goal+Vector3.UP*0.9,1,[actor.get_rid()]))
			if not hit.is_empty():
				value -= 9.0
				goal = hit.position.move_toward(here,1.0)
				goal.y = here.y
			if value>rating:
				rating = value
				best = goal
		data.escape = best if best.is_finite() else here
		data.escape_until = world.clock.seconds()+5.0
		actor.navigation.clear()
		actor.nav_blocked = 0.0
	go(record,delta,data.escape,speed,label)


## Sieht die Figur diesen Spieler?
func sees(actor: Node3D, player: CharacterBody3D, reach: float, wide := false) -> bool:
	var eye := actor.global_position+Vector3.UP*1.4
	var target: Vector3 = player.global_position+Vector3.UP*0.3
	if player.health<=0 or world.hideout.controls(player) or eye.distance_to(target)>reach:
		return false
	if not wide and (-actor.global_basis.z).dot(eye.direction_to(target))<0.05:
		return false
	var ignored: Array[RID] = [actor.get_rid(),player.get_rid()]
	if is_instance_valid(player.vehicle):
		ignored.append(player.vehicle.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,target,1,ignored)).is_empty() \
		and not world.ordnance.smoked(eye,target,actor.has_meta("gang"))


func nearest_player(at: Vector3, reach := INF) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var gap := reach*reach if reach<9000.0 else INF
	for player in world.players.get_children():
		var there: float = player.global_position.distance_squared_to(at)
		if player.health>0 and there<gap:
			gap = there
			best = player
	return best


## Auf diesen Spieler schießen lassen (läuft danach über react_with_sidearm wie bei anderen Bewaffneten).
func attack(actor: Citizen, peer: int, seconds := 14.0) -> void:
	if actor.defense_peer==peer and actor.defense_until-world.clock.seconds()>seconds-3.0:
		return
	var path: NodePath = world.population.get_path_to(actor)
	var until: float = world.clock.seconds()+seconds
	world.population._receive_civilian_defense(path,peer,until)
	if not multiplayer.get_peers().is_empty():
		world.population._receive_civilian_defense.rpc(path,peer,until)


## Kurzer Schlag, den auch die anderen sehen sollen.
func flash(record: Dictionary, _bits: int) -> void:
	if not multiplayer.get_peers().is_empty():
		_flash.rpc(record.id)


@rpc("authority","call_remote","reliable")
func _flash(id: int) -> void:
	if all.has(id) and is_instance_valid(all[id].actor):
		all[id].actor.strike = 0.30


## Blitz vom Taser zum Spieler.
func zap(record: Dictionary, player: Node3D) -> void:
	_zap(record.actor.global_position+Vector3.UP*1.25,player.global_position)
	if not multiplayer.get_peers().is_empty():
		_zap.rpc(record.actor.global_position+Vector3.UP*1.25,player.global_position)


@rpc("authority","call_remote","reliable")
func _zap(from: Vector3, to: Vector3) -> void:
	var line := ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("#8fe9ff")
	line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,paint)
	for i in 13:
		var jag := Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*0.07*float(i>0 and i<12)
		line.surface_add_vertex(from.lerp(to,i/12.0)+jag)
	line.surface_end()
	var bolt := MeshInstance3D.new()
	bolt.mesh = line
	bolt.top_level = true
	add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY
	get_tree().create_timer(0.16).timeout.connect(bolt.queue_free)


# ---------------------------------------------------------------- Rand und Sprechblase

func mark(id: int, tint: Color) -> void:
	_mark(id,tint)
	if not multiplayer.get_peers().is_empty():
		_mark.rpc(id,tint)


@rpc("authority","call_remote","reliable")
func _mark(id: int, tint: Color) -> void:
	if all.has(id):
		all[id].actor.set_meta("outlined",tint)
		all[id].outline = 0


func _draw_outline(record: Dictionary) -> void:
	var actor: Citizen = record.actor
	if not actor.has_meta("outlined") or not is_instance_valid(actor.body) or int(record.get("outline",0))==actor.body.get_instance_id():
		return
	record.outline = actor.body.get_instance_id()
	var paint := ShaderMaterial.new()
	paint.shader = OUTLINE
	paint.set_shader_parameter("tint",actor.get_meta("outlined"))
	for mesh in actor.body.find_children("*","GeometryInstance3D",true,false):
		if mesh is Label3D:
			continue
		mesh.material_overlay = paint
	var sign := Label3D.new()
	sign.text = "!"
	sign.font_size = 90
	sign.pixel_size = 0.0045
	sign.outline_size = 18
	sign.modulate = actor.get_meta("outlined")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.position.y = 2.42
	if not actor.has_node("Zeichen"):
		sign.name = "Zeichen"
		actor.add_child(sign)
		sign.visibility_range_end = 0.0


func say(record: Dictionary, text: String, seconds := 3.4) -> void:
	if record.is_empty() or not Voices.first_time("extra%d" % int(record.id),text):
		return
	_say(record.id,text,seconds)
	if not multiplayer.get_peers().is_empty():
		_say.rpc(record.id,text,seconds)


@rpc("authority","call_remote","reliable")
func _say(id: int, text: String, seconds: float, silent := false) -> void:
	var record: Dictionary = all.get(id,{})
	if record.is_empty() or not is_instance_valid(record.actor) or record.actor.health<=0:
		return
	# Nebenbei-Gerede: immer nur einer in Hörweite, abschaltbar. Drohungen, Bosse und Ziele hört man immer.
	if record.kind in AMBIENT and not Voices.may_talk(record.actor.global_position,seconds):
		return
	var bubble := record.actor.get_node_or_null("Blase") as Label3D
	if not bubble:
		bubble = Label3D.new()
		bubble.name = "Blase"
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.font_size = 34
		bubble.pixel_size = 0.0040
		bubble.outline_size = 11
		bubble.modulate = Color("#ffe9b8")
		bubble.outline_modulate = Color("#14110c")
		bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bubble.width = 560.0
		bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		bubble.position = Vector3(0,2.18,0)
		record.actor.add_child(bubble)
		bubble.visibility_range_end = 26.0
	bubble.text = "„%s“" % text
	bubble.show()
	record.hush = seconds
	if not silent:
		Voices.speak(record.actor,_voice(record),text)


## Wer spricht: eigene Stimme für seltene Bosse und besondere Leute, sonst eine passende aus dem Vorrat.
func _voice(record: Dictionary) -> String:
	var look: Dictionary = record.look
	var seed_value := absi(int(look.get("seed",record.id)))
	var worn: Dictionary = look.get("appearance",{})
	if look.has("voice"):
		return look.voice
	match record.kind:
		&"gang_boss",&"gang_double":
			if worn.get("merchant",&"mix")!=&"mix":
				return str(worn.merchant)
			return "boss_f" if str(worn.get("sets",[""])[0]) in preload("res://gang_looks.gd").WOMEN else "boss_%d" % (seed_value%3+1)
		&"gang": return "bande_%d" % (seed_value%3+1)
		&"target": return "mann_1"
		&"target_guard": return "bodyguard"
	return {&"geek":"nerd",&"psycho":"bande_3",&"crooked":"bande_1",&"officer":"mann_2",&"neighbor":"frau_1" if seed_value%2==0 else "mann_2",&"jogger":"frau_2",&"tourist":"mann_1"}.get(record.kind,str(record.kind))


# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if all.is_empty():
		return
	var host := multiplayer.is_server()
	for record in all.values():
		if not is_instance_valid(record.actor):
			all.erase(record.id)
			continue
		var actor: Citizen = record.actor
		if float(record.get("hush",0.0))>0.0:
			record.hush -= delta
			if record.hush<=0.0 and actor.has_node("Blase"):
				actor.get_node("Blase").hide()
		if actor.health<=0:
			if record.dead<0.0:
				record.dead = 0.0
				Voices.hush(actor)
				if actor.has_node("Zeichen"):
					actor.get_node("Zeichen").hide()
				if host and deaths.has(record.kind):
					deaths[record.kind].call(record,actor.last_attacker)
			record.dead += delta
			if host and record.dead>3.0:
				remove(record.id)
			continue
		if SimLod.held(actor.global_position) and not actor.has_meta("boss"):
			continue
		var step := SimLod.step(actor,delta,70.0,170.0,&"_lod_extra") if not actor.has_meta("anlage") else delta
		if step<=0.0:
			continue
		if is_instance_valid(actor.seated_car):
			actor.pose_driver(step)
			if host and brains.has(record.kind):
				brains[record.kind].call(record,step)
		elif not world.security.pose_subdued(actor,step):
			if host:
				if brains.has(record.kind):
					brains[record.kind].call(record,step)
				else:
					stand(record,step,record.label)
			else:
				_follow(record,step)
		_draw_outline(record)
		if actor.has_meta("psycho") and is_instance_valid(actor.body) and actor.health>0:
			# Das Messer kommt erst heraus, wenn es ernst wird.
			actor.body.set_carried_item(&"knife" if record.label in ["Jagt","Sticht zu"] else &"")
	_sync -= delta
	if host and _sync<=0.0:
		_sync = SYNC
		_send()


func _send() -> void:
	if multiplayer.get_peers().is_empty():
		return
	for record in all.values():
		if not is_instance_valid(record.actor):
			continue
		var actor: Citizen = record.actor
		if actor.health<=0 or is_instance_valid(actor.seated_car):
			continue
		var flags := int(actor.armed) | int(record.seated)<<1 | int(record.lying)<<2 | int(actor.low>0.5)<<3
		for peer in multiplayer.get_peers():
			var player := world.players.get_node_or_null(str(peer)) as Node3D
			if player and player.global_position.distance_squared_to(actor.global_position)<TELL*TELL:
				_pose.rpc_id(peer,record.id,actor.global_position,actor.rotation.y,flags,record.label,actor.response_look)


@rpc("authority","call_remote","unreliable")
func _pose(id: int, at: Vector3, yaw: float, flags: int, label: String, look: Vector3) -> void:
	var record: Dictionary = all.get(id,{})
	if record.is_empty() or not at.is_finite():
		return
	record.to = at
	record.yaw = yaw
	record.armed = (flags&1)!=0
	record.seated = (flags&2)!=0
	record.lying = (flags&4)!=0
	record.low = (flags&8)!=0
	record.label = label
	record.aim = look
	if not is_instance_valid(record.actor):
		return
	if record.actor.global_position.distance_to(at)>6.0:
		record.actor.global_position = at


func _follow(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var before := actor.global_position
	actor.global_position = before.lerp(record.to,1.0-exp(-9.0*delta))
	var moved := actor.global_position-before
	if moved.length()<0.004:
		moved = Vector3.ZERO
		actor.rotation.y = lerp_angle(actor.rotation.y,record.yaw,1.0-exp(-9.0*delta))
	actor.armed = record.armed and record.aim.is_finite()
	actor.response_look = record.aim
	if record.get("low",false):
		actor.low = maxf(actor.low,0.6)
		actor.low_goal = 1.0
	actor.pose(delta,moved,record.label,record.lying,record.seated)
