extends "res://city_resident.gd"

const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Pose := preload("res://heist_central/pose_track.gd")
const Vision := preload("res://county_vision.gd")
const Models := preload("res://heist_central/blender_models.gd")
const Sounds := preload("res://field_audio.gd")
const BLAST_RADIUS := 2.85
const TIME_RADIUS := 4.1
const STRETCH := Vector3(0.95,1.15,0.95)

var mission: Node3D
var maximum := 2400
var combat_phase := 1
var next_action := 0.0
var shot_at := INF
var shot_count := 0
var action_index := 0
var dodge_after := 0.0
var guns_drawn := false
var back_clock: Node3D
var time_field: Node3D
var remote_coins: Array = []
var coins: Array = []
var coin_visuals: Array[Node3D] = []
var revolvers: Array[Node3D] = []
var gold := P.material("#dca737",0.76,0.22)
var grip := P.material("#432525",0.08,0.63)
var jacket := Color("#281b20")
var _hour_hand: Node3D
var _minute_hand: Node3D
var _pendulum: Node3D
var _steam: Array[CPUParticles3D] = []
var _clock_time := 0.0
var _last_phase := 1
## Umfallen nach der Todesszene: -1 = noch nicht, 0..1 = fällt, danach liegt er (city_resident).
var _death_fall := -1.0


func setup(heist: Node3D,crew_size: int) -> void:
	mission = heist
	maximum = roundi(2400.0*(0.6+0.4*crew_size))
	health = maximum
	always_detailed = true
	detail_reach = 90.0
	var looks := {"skin":1,"hair":4,"eyes":1,"shirt":5,"pants":1,"shoes":0,"face":1,"cut":0,"build":1,"style":2,
		"detail_seed":30517,"face_detail":{"beard":2,"brow":1.7,"brow_tilt":-0.08,"eye_height":0.9,"nose":1.25,"cheer":false,"freckles":false,"blush":false,"mole":true}}
	build({"seed":30517,"owner":"Direktor Aurel Kranich","description":"Hüter der gezählten Stunden","uniform":"kranich","uniform_color":jacket,"appearance":looks},true)
	duty_weapon = &"double_revolver"
	_jacket = jacket
	armed = false
	nameplate.text = "Direktor Aurel Kranich"
	scale = STRETCH
	_fit_collider()
	back_clock = P.pivot(self,Vector3(0,1.17,0.18))
	if Models.exists("heist_boss"):
		_build_back_clock()
	else:
		P.cylinder(back_clock,0.16,0.115,Vector3.ZERO,gold).rotation.x = PI*0.5
		P.cylinder(back_clock,0.107,0.12,Vector3(0,0,0.02),P.material("#789197")).rotation.x = PI*0.5
	time_field = P.pivot(get_parent(),Vector3.ZERO)
	time_field.hide()
	for side in [-1,1]:
		var gun := P.pivot(self,Vector3.ZERO)
		var model := Models.part("heist_boss","Revolver")
		if model:
			gun.add_child(model)
		else:
			P.box(gun,Vector3(0.088,0.096,0.35),Vector3(0,0.042,-0.15),gold)
			P.box(gun,Vector3(0.059,0.059,0.22),Vector3(0,0.076,-0.37),gold)
			P.cylinder(gun,0.067,0.15,Vector3(0,0.044,-0.11),gold).rotation.x = PI*0.5
			P.box(gun,Vector3(0.064,0.14,0.088),Vector3(0,-0.06,0.012),grip).rotation.x = -0.25
		gun.hide()
		revolvers.append(gun)


## Jolt kann Körper nur gleichmäßig skalieren und nimmt sonst den Mittelwert. Die Kapsel gleicht das
## aus, damit Kopf- und Schultertreffer genau dort zählen, wo man Kranich sieht.
func _fit_collider() -> void:
	if ProjectSettings.get_setting("physics/3d/physics_engine")!="Jolt Physics":
		return
	var even := (STRETCH.x+STRETCH.y+STRETCH.z)/3.0
	for child in get_children():
		var collider := child as CollisionShape3D
		if collider and collider.shape is CapsuleShape3D:
			var fitted := CapsuleShape3D.new()
			fitted.radius = collider.shape.radius*STRETCH.x/even
			fitted.height = collider.shape.height*STRETCH.y/even
			collider.shape = fitted
			collider.position.y *= STRETCH.y/even


func receive_shot(amount: int, from: Vector3, attacker: int, shove: float, point := Vector3.INF) -> bool:
	var now: float = mission.world.clock.seconds()
	if multiplayer.is_server() and mission.quest.roof_reached and mission.quest.scene.is_empty() and health>0 and attacker in mission.crew and now>=dodge_after:
		dodge_after = now+2.7
		if randf()<0.32:
			var side := (from-global_position).slide(Vector3.UP).normalized().cross(Vector3.UP)
			for sign_value in [-1,1]:
				var step := side*float(sign_value)*1.25
				if step.length_squared()>0.1 and _on_roof(global_position+step) and not test_move(global_transform,step):
					move_and_collide(step)
					mission.world_sound(&"heist_skill_miss",global_position,18.0,-11.0,0.75)
					return false
	var relative := to_local(point) if point.is_finite() else Vector3.ZERO
	var multiplier := 1.65 if relative.z>0.15 else (1.45 if relative.y>1.31 else 1.0)
	return suffer(roundi(amount*multiplier),from,attacker,shove)


func receive_strike(amount: int,from: Vector3,attacker: int,shove: float,heavy := false, _blade := false) -> bool:
	return suffer(roundi(amount*(0.64 if heavy else 0.40)),from,attacker,shove)


func suffer(amount: int,from: Vector3,attacker := 0,shove := 1.0) -> bool:
	if not multiplayer.is_server() or not mission.quest.boss_awake or health<=0 or (attacker!=0 and (attacker not in mission.crew or not mission.quest.roof_reached or not mission.quest.scene.is_empty())):
		return false
	health = maxi(0,health-amount)
	reaction = minf(0.34,float(amount)*0.007)
	combat_phase = 3 if float(health)/maximum<=0.33 else (2 if float(health)/maximum<=0.66 else 1)
	if health<=0:
		for peer in mission.crew:
			mission.world.bestiary.award(peer,&"kranich")
		collision_layer = 0
		nameplate.hide()
		update_revolvers(false)
	if health<=0 or combat_phase>mission._boss_stage:
		coins.clear()
		remote_coins.clear()
		show_coins([],mission.world.clock.seconds())
		shot_at = INF
		if health>0:
			action_index = 0
			next_action = mission.world.clock.seconds()+(6.0 if combat_phase==2 else 3.0)+0.4
	mission.boss_changed(self)
	return true


func start_death_fall() -> void:
	_death_fall = 0.0
	impact_left = 0.0
	if is_instance_valid(body):
		body.rotation = Vector3.ZERO
		body.position = Vector3.UP*0.84


## Nach vorn umkippen wie ein gefällter Baum: Drehung um die Füße (Hüfte sinkt mit cos), beschleunigt
## wie im freien Fall, kleiner Aufprall. Endlage = Liegepose von city_resident (−90°, Hüfte 0.19).
## Läuft auf Host und Gästen im eigenen _process; pose() setzt die Fallhaltung danach erneut.
func _process(delta: float) -> void:
	if _death_fall<0.0 or _death_fall>=1.0:
		return
	_death_fall = minf(1.0,_death_fall+minf(delta,0.1)/0.8)
	_apply_death_fall()
	follow_back_clock()
	if _death_fall>=1.0:
		Sounds.play_effect(self,&"object_impact",-6.0,0.7)


func pose(delta: float, movement: Vector3, activity: String, lying_down: bool, seated := false, surrender := false) -> void:
	super(delta,movement,activity,lying_down,seated,surrender)
	if _death_fall>=0.0 and _death_fall<1.0:
		_apply_death_fall()
	if health<=0:
		follow_back_clock()


func _apply_death_fall() -> void:
	if not is_instance_valid(body):
		return
	var t := _death_fall*_death_fall
	var angle := PI*0.5*t
	body.rotation = Vector3(-angle,0,0)
	body.position = Vector3(0,maxf(0.84*cos(angle),0.19),0)


## Rückenuhr aus Blender: Gehäuse mit Dampfrohren, laufende Zeiger, Pendel, Dampfwolken aus den Rohren.
func _build_back_clock() -> void:
	var case := Models.part("heist_boss","Rueckenuhr")
	back_clock.add_child(case)
	_hour_hand = Models.part("heist_boss","Stundenzeiger")
	_minute_hand = Models.part("heist_boss","Minutenzeiger")
	_pendulum = Models.part("heist_boss","Pendel")
	back_clock.add_child(_hour_hand)
	back_clock.add_child(_minute_hand)
	back_clock.add_child(_pendulum)
	_hour_hand.position = Vector3(0,0,0.041)
	_minute_hand.position = Vector3(0,0,0.045)
	_pendulum.position = Vector3(0,-0.15,0.03)
	var puff := QuadMesh.new()
	puff.size = Vector2(0.09,0.09)
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5,0.5)
	soft.fill_to = Vector2(0.5,0.0)
	soft.width = 32
	soft.height = 32
	var falloff := Gradient.new()
	falloff.set_color(0,Color(1,1,1,1))
	falloff.set_color(1,Color(1,1,1,0))
	soft.gradient = falloff
	var smoke := StandardMaterial3D.new()
	smoke.albedo_texture = soft
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.vertex_color_use_as_albedo = true
	smoke.albedo_color = Color(1,1,1,1)
	puff.material = smoke
	var fade := Gradient.new()
	fade.set_color(0,Color(0.93,0.93,0.92,0.42))
	fade.set_color(1,Color(0.85,0.86,0.88,0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0,0.35))
	grow.add_point(Vector2(1,1.6))
	for side in [-1.0,1.0]:
		var steam := CPUParticles3D.new()
		steam.mesh = puff
		steam.amount = 14
		steam.lifetime = 1.1
		steam.position = Vector3(side*0.12,0.37,0.0)
		steam.direction = Vector3(side*0.25,1,0.45)
		steam.spread = 14.0
		steam.gravity = Vector3(0,0.35,0)
		steam.initial_velocity_min = 0.35
		steam.initial_velocity_max = 0.6
		steam.damping_min = 0.4
		steam.damping_max = 0.8
		steam.scale_amount_curve = grow
		steam.color_ramp = fade
		steam.local_coords = false
		steam.emitting = true
		back_clock.add_child(steam)
		_steam.append(steam)


func follow_back_clock() -> void:
	if is_instance_valid(body) and is_instance_valid(body._torso):
		back_clock.global_transform = body._torso.global_transform*Transform3D(Basis(),Vector3(0,0.22,0.15))
	_animate_back_clock()


## Die Uhr zeigt Kranichs eigene Zeit: ruhig im Stand, gehetzt in Phase 2, rückwärts in Phase 3.
func _animate_back_clock() -> void:
	if not is_instance_valid(_minute_hand):
		return
	var delta := get_process_delta_time()
	var calm: bool = health>0 and is_instance_valid(mission) and mission.quest.scene.is_empty() and mission.quest.boss_awake
	var speed := 1.0 if not calm else (1.0 if combat_phase==1 else 9.0 if combat_phase==2 else -14.0)
	if health<=0:
		speed = 0.0
	_clock_time += delta*speed
	var minute := _clock_time*TAU/60.0
	# Sekundengenau tickend statt gleitend, damit es nach Uhrwerk aussieht.
	var tick := floorf(minute*60.0/TAU*4.0)/(4.0*60.0)*TAU if absf(speed)<=1.0 else minute
	_minute_hand.rotation.z = -tick
	_hour_hand.rotation.z = -tick/12.0-1.2
	_pendulum.rotation.z = sin(_clock_time*PI*1.1)*0.32 if health>0 else lerpf(_pendulum.rotation.z,0.0,0.05)
	var phase := combat_phase if health>0 else 0
	if phase!=_last_phase:
		_last_phase = phase
		for steam in _steam:
			steam.amount = 10 if phase==0 else 16+phase*8
			steam.restart()
	for steam in _steam:
		steam.emitting = health>0
		steam.initial_velocity_max = 0.55+0.25*phase


func update_revolvers(show_guns: bool) -> void:
	guns_drawn = show_guns and health>0
	for i in revolvers.size():
		revolvers[i].visible = guns_drawn and is_instance_valid(body) and body.visible
	if not guns_drawn or not is_instance_valid(body) or not body.visible:
		return
	Pose.hands(body,to_global(Vector3(0.34,1.34,-0.49)),to_global(Vector3(-0.34,1.34,-0.49)),0.95)
	for i in revolvers.size():
		var forearm: Node3D = body._forearms[i]
		revolvers[i].global_position = forearm.to_global(Vector3(0,-0.20,-0.035))
		revolvers[i].global_basis = global_basis.orthonormalized()


func _on_roof(at: Vector3) -> bool:
	var local := get_parent_node_3d().to_local(at)
	return L.ROOF_ARENA.grow(-0.65).has_point(Vector2(local.x,local.z))


func _target() -> CharacterBody3D:
	var selected: CharacterBody3D
	var distance := INF
	for peer in mission.crew:
		var candidate: CharacterBody3D = mission._player(peer)
		if not candidate or candidate.health<=0 or absf(candidate.global_position.y-global_position.y)>2.0 or not _on_roof(candidate.global_position):
			continue
		var candidate_distance := global_position.distance_squared_to(candidate.global_position)
		if candidate_distance<distance:
			distance = candidate_distance
			selected = candidate
	return selected


func advance(delta: float) -> void:
	if health<=0:
		pose(delta,Vector3.ZERO,"",true)
		return
	var now: float = mission.world.clock.seconds()
	_resolve_coins(now)
	show_coins(coins,now)
	var player := _target()
	var moved := Vector3.ZERO
	if player:
		response_look = player.global_position
		var ahead := (player.global_position-global_position).slide(Vector3.UP)
		if ahead.length_squared()>0.01:
			rotation.y = lerp_angle(rotation.y,atan2(-ahead.x,-ahead.z),1.0-exp(-12.0*delta))
		if now>=shot_at:
			_fire_revolver(player,now)
		if now>=next_action:
			action_index += 1
			if combat_phase>=2 and action_index%3!=2:
				_throw_coin(player,now,action_index%3==1)
			elif action_index%3==0:
				_throw_coin(player,now,false)
			else:
				shot_count = 2 if combat_phase<3 else 4
				shot_at = now+0.38
			next_action = now+(2.2 if combat_phase==1 else 1.85 if combat_phase==2 else 1.5)
		if ahead.length()>5.0 and coins.is_empty():
			var step := ahead.normalized()
			if action_index%2==0:
				step = (step+step.cross(Vector3.UP)*0.7).normalized()
			if _on_roof(global_position+step):
				moved = walk_to(global_position+step,2.1 if combat_phase==1 else 4.1,delta)
	pose(delta,moved,"",false)
	follow_back_clock()
	update_revolvers(true)


func _fire_revolver(player: CharacterBody3D,now: float) -> void:
	var aim := player.global_position+Vector3.UP*0.32
	var muzzle := to_global(Vector3(0.35 if shot_count%2==0 else -0.35,1.35,-0.65))
	var exclude: Array[RID] = [get_rid(),player.get_rid()]
	if Vision.sees(muzzle,muzzle.direction_to(aim),aim,38.0,get_world_3d().direct_space_state,exclude):
		mission.world.field_site.queue_police_shot(self,aim,player,null,17,muzzle)
	shot_count -= 1
	shot_at = now+0.20 if shot_count>0 else INF


func _throw_coin(player: CharacterBody3D,now: float,temporal: bool) -> void:
	var local := get_parent_node_3d().to_local(player.global_position+player.velocity.slide(Vector3.UP)*0.26)
	var bounds := L.ROOF_ARENA.grow(-1.0)
	var point := Vector3(clampf(local.x,bounds.position.x,bounds.end.x),L.ROOF+0.035,clampf(local.z,bounds.position.y,bounds.end.y))
	coins.append({"from":position+Vector3.UP*1.42,"point":point,"start":now,"end":now+1.20,"time":temporal})
	mission.world_sound(&"heist_skill_hit",global_position,28.0,-7.0,1.35)
	mission._publish()


func _resolve_coins(now: float) -> void:
	for i in range(coins.size()-1,-1,-1):
		var coin: Dictionary = coins[i]
		if now<coin.end:
			continue
		coins.remove_at(i)
		var center := get_parent_node_3d().to_global(coin.point)
		var radius := TIME_RADIUS if coin.time else BLAST_RADIUS
		if multiplayer.get_peers().is_empty():
			mission.roof_coin_burst(center,coin.time,radius)
		else:
			mission.roof_coin_burst.rpc(center,coin.time,radius)
		mission.world_sound(&"heist_time_stop" if coin.time else &"car_blast",center,40.0,-8.0,1.15)
		for peer in mission.crew:
			var member: CharacterBody3D = mission._player(peer)
			if not member or member.health<=0 or member.global_position.distance_squared_to(center+Vector3.UP*0.95)>radius*radius:
				continue
			if coin.time:
				mission.apply_time_effect(peer,0.38,2.5)
			else:
				var origin := center+Vector3.UP*0.24
				var exclude: Array[RID] = [get_rid(),member.get_rid()]
				if Vision.sees(origin,origin.direction_to(member.global_position),member.global_position,radius+0.5,get_world_3d().direct_space_state,exclude):
					mission.world.field_site.melee._feedback(peer,32,center,&"police",&"")
		if coin.time:
			_reposition(center)
		mission._publish()


func _reposition(threat: Vector3) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.85
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask
	var best := position
	var score := 0.0
	for point in L.ROOF_DODGE_POINTS:
		var target := Vector3(point.x,L.ROOF+0.02,point.y)
		var at := get_parent_node_3d().to_global(target)
		query.transform.origin = at+Vector3.UP*0.95
		var distance := at.distance_squared_to(threat)
		if at.distance_squared_to(global_position)>7.0 and distance>score and get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			best = target
			score = distance
	position = best
	mission.world_sound(&"heist_time_field",global_position,28.0,-9.0,1.2)


func coin_state() -> Array:
	return coins


func show_coins(state: Array,now: float) -> void:
	remote_coins = state.duplicate()
	while coin_visuals.size()<state.size():
		var visual := P.pivot(time_field,Vector3.ZERO)
		# The shared parent is removed with Kranich on mission teardown.
		var disc := P.cylinder(visual,0.14,0.046,Vector3.ZERO,gold)
		disc.name = "Coin"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.93
		ring.outer_radius = 1.0
		ring.rings = 24
		ring.ring_segments = 8
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		P.piece(visual,ring,Vector3.UP*0.03,material).name = "Warning"
		coin_visuals.append(visual)
	time_field.visible = not state.is_empty()
	for i in coin_visuals.size():
		var visual := coin_visuals[i]
		visual.visible = i<state.size()
		if not visual.visible:
			continue
		var coin: Dictionary = state[i]
		var progress := clampf((now-float(coin.start))/(float(coin.end)-float(coin.start)),0.0,1.0)
		visual.visible = now<float(coin.end)+0.15
		visual.position = coin.point
		var disc := visual.get_node("Coin") as Node3D
		var from: Vector3 = coin.from
		var at: Vector3 = coin.point
		disc.position = from.lerp(at,progress)-at+Vector3.UP*(sin(progress*PI)*2.1+0.11)
		disc.rotation.x = progress*TAU*3.0
		var ring := visual.get_node("Warning") as MeshInstance3D
		var radius := TIME_RADIUS if coin.time else BLAST_RADIUS
		ring.scale = Vector3(radius,0.04,radius)
		ring.material_override.albedo_color = (Color("#74dcff") if coin.time else Color("#ff3215")).lerp(Color("#fff18a"),pow(progress,4.0))
