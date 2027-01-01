extends CharacterBody3D

const Crew := preload("res://crew_model.gd")
const Merchants := preload("res://merchants.gd")
const Proxy := preload("res://citizen_proxy.gd")
const Catalog := preload("res://weapon_catalog.gd")
const ACTOR_LAYER := 16
const PALETTE := ["#667a71","#9b5b51","#637d99","#a4895e","#545968","#986f93"]
var body: Node3D
var nameplate: Label3D
var profile: Dictionary
static var LAMP_PARTS: int = preload("res://weapon_catalog.gd").encode_parts({&"light":&"weapon_light"}) << 4
var health := 100
var uniform := false
var armed := false:
	set(value):
		armed = value and ko==0 and not _helpless()
## 0 wach, 1 bewusstlos, 2 festgenommen (county_knockout.gd). Liegt am Boden und tut nichts.
var ko := 0:
	set(value):
		if value!=ko:
			ko = value
			_lay_down()
## Abgeschossene Arme (Bits wie Gore.ARM). Bewaffnete kämpfen mit dem anderen Arm und einer Pistole weiter; wer
## beide verliert (oder unbewaffnet ist), rennt weg. Verbluten tun alle, Kämpfer langsamer.
var lost_arms := 0
var bleed_until := -1.0
const BLEED_TIME := 7.0
const BLEED_FIGHTING := 22.0
var _dropped_main := false
var idle_time := 0.0
var reaction := 0.0
var impact_left := 0.0
var impact_length := 0.0
var impact_velocity := Vector3.ZERO
var impact_car: PhysicsBody3D
var knock := Vector3.ZERO
var last_attacker := 0
var strike := 0.0
var seated_car: Node3D
var chair_hip_height := 0.59
var seat_side := 0
var next_response_action := 0.0
var fatal_point := Vector3.INF
var fatal_impulse := Vector3.ZERO
## Letzter Treffer (Host): Wucht 1 leicht, 2 Gewehr, 3 Schrot/schwer, 4 Explosion; 0 = kein Blut.
var wound_power := 0
## Letzter Treffer kam aus einer Handkanone: niemand kniet verletzt oder verliert nur einen Arm.
var torn := false
var by_hand := false
var _spared_until := -1.0
var wound_point := Vector3.INF
## Körperteile nach county_gore.gd plus Wucht ab Bit 8; steht erst beim Tod fest.
var wound := 0
## Schwer verletzt am Boden: Uhrzeit, zu der die Figur verblutet. -1 = nicht verletzt.
var injured_until := -1.0
const INJURED_TIME := 10.0
static var injure_chance := 0.28
var reaction_target := 0
var reaction_last_seen := -INF
var reaction_ready_at := 0.0

var ejected := 0.0
var call_progress := -1.0
## Wer getroffen wird, verliert das Telefon: bis dahin (ms) kann er nicht anrufen (county_crime.gd).
var phone_lost := 0
const PHONE_LOST := 9000


func no_phone() -> bool:
	return ko!=0 or Time.get_ticks_msec()<phone_lost
var navigation: Array[Dictionary] = []
var nav_target := Vector3.INF
var nav_retry := 0.0
var nav_blocked := 0.0
var civilian_sidearm: StringName
var _holster: Node3D
var duty_weapon: StringName = &"pistol"
var response_look := Vector3.INF
var response_uniform := ""
var defense_peer := 0
var defense_last_seen := Vector3.INF
var defense_until := 0.0
var resting := false
var seated_at := Vector3.INF
var heard_at := Vector3.INF
var heard_until := -1.0
var search_started := -1.0
var search_origin := ""
## Setzt county_lighting.gd: Waffen- bzw. Taschenlampe leuchtet.
var torch_lit := false
var phone_lamp := false
var panic_until := -1.0
var panic_at := Vector3.INF
var panic_peer := 0
var panic_saw := false
var panic_goal := Vector3.INF
var panic_cower := 0.0
var panic_since := 0.0
var panic_leaving := false
var panic_trapped := false
var panic_check := 0.0
var _spacing_tick := 0.0
var _spacing_velocity := Vector3.ZERO
static var _spacing_shape := SphereShape3D.new()
var avoidance_side := 1.0
var _proxy: MeshInstance3D
var _jacket: Color
var dealer_style := -1
const DEALER_JACKETS := [Color("#3c3048"),Color("#52604b"),Color("#2b485b"),Color("#744439")]
var _detail_tick := 0.0
## Bosse: immer das volle Modell bis detail_reach, nie auf den Aufbau anderer Figuren warten.
var always_detailed := false
var detail_reach := 28.0
static var _detail_frame := -1
static var _detail_builds := 0



func can_fire_on_sight(target: int, now: float) -> bool:
	if target != reaction_target or now - reaction_last_seen > 0.45:
		reaction_target = target
		reaction_ready_at = now + randf_range(0.10, 0.24)
	reaction_last_seen = now
	return now >= reaction_ready_at

func build(identity: Dictionary, police := false) -> void:
	set_physics_process(false)
	profile = identity
	avoidance_side = -1.0 if int(identity.seed)%2 else 1.0
	uniform = police
	response_uniform = identity.get("uniform","")
	civilian_sidearm = identity.get("sidearm",&"") if not police else &""
	collision_layer = ACTOR_LAYER
	collision_mask = 1 | ACTOR_LAYER
	add_to_group("county_actor")
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.68
	capsule.radius = 0.28
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.84
	add_child(collider)
	_jacket = Color("#2c2a26" if response_uniform=="fire" else "#364954" if response_uniform=="security" else "#566349" if response_uniform=="military" else "#0e0f11" if response_uniform=="swat_shield" else "#9c1c1c" if response_uniform=="swat_medic" else "#303740" if response_uniform=="swat" else "#28282d" if response_uniform=="mafia" else "#141d2b" if response_uniform=="fbi" else "#0d0e10" if response_uniform=="ghost" else "#354e75" if police else PALETTE[int(identity.seed)%PALETTE.size()])
	_jacket = identity.get("uniform_color",_jacket)
	_proxy = Proxy.new()
	add_child(_proxy)
	_proxy.build(_jacket)
	nameplate = Label3D.new()
	nameplate.position.y = 1.99
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.font_size = 27
	nameplate.pixel_size = 0.004
	nameplate.visibility_range_end = 9.0
	nameplate.outline_size = 5
	add_child(nameplate)


func occupy_vehicle(inside: bool, car: Node3D = null, side := 0) -> void:
	seated_car = car if inside else null
	seat_side = side
	if inside and is_instance_valid(car) and car.is_in_group("county_vehicle"):
		add_to_group("county_seated_vehicle_actor")
	else:
		remove_from_group("county_seated_vehicle_actor")
	visible = true
	collision_layer = 0 if inside or health == 0 else ACTOR_LAYER
	nameplate.visible = not inside and health > 0


func pose_driver(delta: float) -> void:
	if not is_instance_valid(seated_car):
		return
	if is_mafia_rider():
		_pose_mafia_rider(delta)
		return
	global_transform = seated_car.global_transform
	var in_transit := seated_car.is_in_group("transit_vehicle")
	idle_time += delta
	if in_transit:
		global_position = seated_car.seat(seat_side)-seated_car.global_basis.y*0.56
		rotation.y = seated_car.seat_heading(seat_side)
	else:
		global_position = seated_car.crew_seat_position(seat_side)-seated_car.global_basis.y*0.56
	_select_detail(delta)
	_proxy.position.x = 0.0
	_proxy.position.z = 0.0
	_proxy.scale.y = 0.75
	if _proxy.visible:
		_proxy.pose(delta,0.0,armed,true)
	if is_instance_valid(body) and body.visible:
		var aiming := armed and response_look.is_finite() and health>0
		var look := _response_angles() if aiming else Vector2.ZERO
		var kit := (1 | preload("res://weapon_catalog.gd").AIM_KIT) if aiming else 0
		body.position = Vector3(0.19 if aiming else 0.0,0.56,0.0)
		body.rotation.x = 0.0
		var activity := _casual_activity(false) if in_transit and not aiming and health>0 else Vector2(-1,0)
		var item := &"county_phone" if activity.y==-13.0 else &""
		if activity.x<0.0 and in_transit:
			activity.y = -12.0
		body.animate(delta,Vector2.ZERO,true,look.x,look.y,0.0,kit,1.0,duty_weapon,0.0,-1.0,
			Vector3.ZERO,activity,item,Vector2.ZERO,look.y,aiming)


func is_mafia_rider() -> bool:
	return seat_side>0 and is_instance_valid(seated_car) and seated_car.has_method("has_mafia_rails") and seated_car.has_mafia_rails()


func _pose_mafia_rider(delta: float) -> void:
	global_transform = seated_car.global_transform
	global_position = seated_car.mafia_rail_stance(seat_side)
	collision_layer = ACTOR_LAYER if health>0 else 0
	if is_in_group("county_seated_vehicle_actor"):
		remove_from_group("county_seated_vehicle_actor")
	_select_detail(delta)
	_proxy.scale.y = 1.0
	if _proxy.visible:
		_proxy.pose(delta,0.0,armed,false)
	if is_instance_valid(body) and body.visible:
		body.position = Vector3.UP*0.84
		body.rotation.x = 0.0
		var aim := _response_angles() if armed and response_look.is_finite() else Vector2.ZERO
		body.pose_mafia_rider(delta,seated_car.mafia_rail_side(seat_side),aim,armed,duty_weapon)


func _response_angles() -> Vector2:
	var local := global_basis.inverse()*(response_look-(global_position+Vector3.UP*1.35))
	return Vector2(clampf(atan2(local.y,Vector2(local.x,local.z).length()),-0.8,0.8),
		clampf(atan2(-local.x,-local.z),-1.28,1.28))


## Aussehen aus dem Figuren-Generator, auch für Polizei, Militär und Wachen (Uniform bleibt).
## detail_seed schaltet zufällige Gesichtsmerkmale frei (crew_face.gd).
func appearance_choices() -> Dictionary:
	var choices: Dictionary = profile.get("appearance",{}).duplicate()
	if choices.is_empty():
		choices = preload("res://county_profiles.gd").appearance(hash(str(name)))
	if not choices.has("detail_seed"):
		choices["detail_seed"] = absi(hash([str(name), "face"]))
	return choices


func _body_top(variation: Dictionary) -> Color:
	return _jacket if uniform or profile.has("uniform_color") else preload("res://county_profiles.gd").color(variation,"shirt")


## Körper für die Leiche: der sichtbare Körper oder, wenn die Figur weit weg ist, ein frisch gebauter
## (der Aufrufer gibt einen frisch gebauten danach frei).
func corpse_model() -> Node3D:
	if is_instance_valid(body):
		return body
	var temporary := Crew.new()
	temporary.npc_render = true
	add_child(temporary)
	temporary.position = Vector3.UP*0.84
	var variation := appearance_choices()
	temporary.build(_body_top(variation),uniform,response_uniform,variation)
	if profile.has("outfit"):
		temporary.set_outfit(profile.outfit,profile.get("dyes",{}))
	if has_meta("anlage"):
		# Außer Sicht gestorben: Auch diese Leiche trägt ihre Uniform.
		load("res://facility/crew.gd").clothe(temporary,self)
	if profile.get("office_glasses",false):
		temporary._glasses.show()
	if dealer_style>=0 and not profile.has("merchant"):
		temporary.dress_dealer(dealer_style)
	return temporary


## Gesichtsausdruck aus dem Zustand: tot, Angst, Schmerz, Wut beim Zielen, Schlaf, sonst automatisch.
func _expression(activity: String, laying: bool, surrender: bool) -> StringName:
	if health<=0:
		return &"dead"
	if surrender or activity.begins_with("Flieht") or call_progress>=0.0:
		return &"fear"
	if reaction>0.3 or impact_left>0.0:
		return &"pain"
	if armed and response_look.is_finite() or brawl!=Vector3.ZERO or strike>0.0:
		return &"angry"
	if laying or activity.begins_with("Schläft"):
		return &"sleep"
	return &""


func set_dealer_style(style: int) -> void:
	if style==dealer_style or style<0 or style>=DEALER_JACKETS.size():
		return
	dealer_style = style
	profile = Merchants.identity(Merchants.of("black")[style],profile)
	_jacket = DEALER_JACKETS[style]
	_proxy.build(_jacket)
	if is_instance_valid(body):
		remove_child(body)
		body.queue_free()
		body = null
	_detail_tick = 0.0


func _select_detail(delta: float) -> void:
	_detail_tick -= delta
	if _detail_tick>0.0:
		return
	_detail_tick = 0.35
	if has_meta("wesen"):
		# Kreatur mit eigenem Körper (facility/beast.gd)
		_proxy.visible = false
		return
	var camera := get_viewport().get_camera_3d()
	var detail_distance := detail_reach if not is_instance_valid(body) or not body.visible else detail_reach+5.0
	var close: bool = is_instance_valid(camera) and not get_viewport().disable_3d and camera.global_position.distance_squared_to(global_position)<detail_distance*detail_distance
	var frame := Engine.get_process_frames()
	if frame!=_detail_frame:
		_detail_frame = frame
		_detail_builds = 0
	if close and not is_instance_valid(body) and _detail_builds>=1 and not always_detailed:
		# Im nächsten Bild gleich wieder versuchen: So bekommt eine Gruppe pro Bild eine Figur.
		close = false
		_detail_tick = 0.0
	if close and not is_instance_valid(body):
		_detail_builds += 1
		body = Crew.new()
		body.npc_render = true
		add_child(body)
		var variation := appearance_choices()
		body.build(_body_top(variation),uniform,response_uniform,variation)
		if profile.has("outfit"):
			body.set_outfit(profile.outfit,profile.get("dyes",{}))
		if profile.get("office_glasses",false):
			body._glasses.show()
		if dealer_style>=0 and not profile.has("merchant"):
			body.dress_dealer(dealer_style)
		if civilian_sidearm != &"":
			_holster = body.holster_sidearm(civilian_sidearm)
	if is_instance_valid(body):
		body.visible = close
		if is_instance_valid(_holster):
			_holster.visible = health > 0
	_proxy.visible = not close and is_instance_valid(camera) and camera.global_position.distance_squared_to(global_position)<76.0*76.0


var _unseen := 0.0


func _on_screen() -> bool:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return false
	var at := global_position+Vector3.UP
	if camera.global_position.distance_squared_to(at)<9.0:
		return true
	return SimLod.seen(at,1.3)


## Blutflecken am Körper, nur Bild (county_gore.gd).
func stain(amount: float) -> void:
	if not is_instance_valid(body):
		return
	for key in ["crew_body","crew_body_female"]:
		if body.has_meta(key):
			var surface: ShaderMaterial = body.get_meta(key)
			surface.set_shader_parameter("blood",minf(0.62,maxf(0.16,float(surface.get_shader_parameter("blood") if surface.get_shader_parameter("blood")!=null else 0.0))+amount))


func set_distance_detail(delta: float) -> void:
	_select_detail(delta)


func investigation_marker() -> Vector3:
	if is_instance_valid(body) and body.visible:
		return body._head.to_global(Vector3.UP*0.43)
	return global_position+Vector3.UP*1.95


## Schläge außerhalb des Faustkampfs sammeln sich: Erst nach mehreren geht jemand zu Boden, am Boden braucht es noch einmal mehrere.
const BATTERED := 72.0
const BATTERED_DOWN := 45.0
var _battered := 0.0
var _battered_at := -100.0


## Die Kugel, die gleich trifft, kam durch eine Wand und hat kaum noch Kraft (field_site.gd).
var spent := false
const Cries := preload("res://county_cries.gd")


## blade: Messer. Alles andere schlägt nur k. o.; wer schon liegt, stirbt am nächsten Schlag.
func receive_strike(amount: int, from: Vector3, attacker: int, shove: float, heavy := false, blade := false) -> bool:
	if attacker>0:
		phone_lost = Time.get_ticks_msec()+PHONE_LOST
	if has_meta("boxer") and ko==0 and health>0:
		# Ringkämpfer der Unterstadt gehen erst zu Boden, wenn die Kraft weg ist.
		reaction = 0.35
		knock = (global_position-from).slide(Vector3.UP).normalized()*shove*0.35
		last_attacker = attacker
		Cries.give(self,"schlag")
		if health>maxi(amount,18):
			health -= maxi(amount,18)
			return true
	if attacker>0 and get("combat_phase")==null and not has_meta("boss") and health>0 and visible and execution_pose.x<0.0:
		var now := Time.get_ticks_msec()*0.001
		_battered = amount+(_battered if now-_battered_at<20.0 else 0.0)
		_battered_at = now
		if _battered<(BATTERED_DOWN if ko!=0 or is_injured() else BATTERED):
			reaction = 0.5
			last_attacker = attacker
			if ko==0:
				knock = (global_position-from).slide(Vector3.UP).normalized()*shove*0.5
				Cries.give(self,"schlag")
			return true
		_battered = 0.0
	if get("combat_phase")==null and not has_meta("boss") and ko==0 and not blade and health>0 and visible and execution_pose.x<0.0 and injured_until<0.0 \
		and (attacker>0 or maxi(amount,34)>=health) and get_parent().get("world") and get_parent().world.get("knockout"):
		reaction = 0.63
		last_attacker = attacker
		knock = (global_position-from).slide(Vector3.UP).normalized()*shove*0.5
		get_parent().world.knockout.knock(self,attacker)
		return true
	wound_power = 1
	wound_point = Vector3.INF
	by_hand = true
	var struck := suffer(health if ko!=0 else amount if has_meta("boss") or uniform and attacker<=0 else 100 if heavy or attacker>0 else maxi(amount,34),from,attacker,shove)
	by_hand = false
	return struck


func receive_shot(amount: int, from: Vector3, attacker: int, shove: float, point := Vector3.INF) -> bool:
	# Bosse kippen nicht nach einem Treffer um wie Zivilisten, und kein einzelner Schuss nimmt ihnen zu viel.
	if has_meta("robot"):
		wound_power = 0
	var damage := mini(amount,65) if has_meta("boss") else amount if has_meta("tough") or uniform or response_uniform=="security" or spent else health
	spent = false
	if damage>=health:
		fatal_point = point
		var hit := point if point.is_finite() else global_position+Vector3.UP*1.1
		fatal_impulse = from.direction_to(hit)*(2.1+shove*1.65)
	return suffer(damage,from,attacker,shove)


func receive_blast(center: Vector3, reach: float, attacker: int) -> void:
	if health<=0:
		return
	var body_center := global_position+Vector3.UP*0.96
	var distance := body_center.distance_to(center)
	if distance>reach:
		return
	var strength := 1.0-distance/reach
	var damage := roundi(148.0*strength)
	wound_power = 4
	wound_point = body_center
	if damage>=health:
		fatal_point = body_center
		fatal_impulse = center.direction_to(body_center)*lerpf(4.0,12.0,strength)+Vector3.UP*lerpf(2.0,6.0,strength)
	suffer(damage,center,attacker,4.0*strength)


## Schwer verletzt: kniet am Boden, kann nichts mehr tun und wartet auf Hilfe oder Hinrichtung.
func is_injured() -> bool:
	return health>0 and (injured_until>=0.0 or execution_pose.x>=0.0)


## Ein sonst tödlicher Körpertreffer mit leichter Waffe lässt manche Figuren verletzt zurück.
func _may_be_injured() -> bool:
	# Schrot und schwere Gewehre lassen nur Treffer am Körper überleben, Explosionen nie jemanden.
	if has_meta("boss") or has_meta("wesen"):
		return false
	# In den Kopf ist immer tödlich, auch durch Wände.
	var headless := wound_point.is_finite() and not by_hand and to_local(wound_point).y>1.31
	if torn or ko!=0 or lost_arms!=0 or injured_until>=0.0 or wound_power not in [1,2,3] or headless or is_instance_valid(seated_car) or has_method("patrol"):
		return false
	var population := get_parent()
	return population.has_method("_publish_corpse") and impact_left<=0.0 and randf()<(injure_chance*1.6 if by_hand else injure_chance)


## Welche Teile reißt der tödliche Treffer ab? Nur hier, nie bei einem Treffer davor.
func _fatal_wound() -> int:
	const Gore := preload("res://county_gore.gd")
	if wound_power<=0:
		return 0
	if torn and wound_point.is_finite() and to_local(wound_point).y<=1.31:
		return Gore.fatal_parts(wound_power,to_local(wound_point))|Gore.TORSO|3<<8
	return Gore.fatal_parts(wound_power,to_local(wound_point) if wound_point.is_finite() else Vector3(0,1.1,0))


func suffer(amount: int, from: Vector3, attacker := 0, shove := 1.0) -> bool:
	if health <= 0 or not visible or execution_pose.x>=0.0 or has_meta("dying"):
		return false
	# Die übrigen Schrotkugeln desselben Schusses töten den eben Verletzten nicht.
	if (injured_until>=0.0 or lost_arms!=0) and get_parent().get("clock") and get_parent().clock.seconds()<_spared_until:
		return false
	var damage := maxi(1,roundi(amount*0.65)) if has_meta("armor") else amount
	if has_meta("front_shield") and (-global_basis.z).dot(global_position.direction_to(from).slide(Vector3.UP).normalized())>0.35:
		# Schilde und Panzerplatten vorn: von hinten oder von der Seite treffen.
		damage = maxi(1,roundi(damage*0.35))
	if has_meta("boss") and not has_meta("finished") and multiplayer.is_server():
		# Bosse sterben nicht einfach so, sie bekommen ihre Szene (county_gangs.gd). Kranich haut vorher ab.
		var floor_health := roundi(float(get_meta("full_health",health))*0.45) if response_uniform=="kranich" else 1
		if damage>=health-floor_health:
			damage = maxi(0,health-floor_health)
			set_meta("dying",true)
	var arm := _arm_hit() if multiplayer.is_server() else 0
	if arm!=0:
		damage = mini(damage,health-1)
		fatal_point = Vector3.INF
		_spared_until = get_parent().clock.seconds()+0.30
		var both: bool = lost_arms!=0
		var until: float = get_parent().clock.seconds()+(BLEED_FIGHTING if _fighter() and not both else BLEED_TIME)
		maim(lost_arms|arm,minf(until,bleed_until) if bleed_until>0.0 else until,from,attacker)
	elif damage>=health and multiplayer.is_server():
		if _may_be_injured():
			damage = health-1
			injured_until = get_parent().clock.seconds()+INJURED_TIME
			_spared_until = get_parent().clock.seconds()+0.30
			armed = false
			fatal_point = Vector3.INF
		elif wound==0:
			wound = _fatal_wound()
		if health-damage<=0 and lost_arms!=0:
			wound |= lost_arms
	health = maxi(0,health-damage)
	last_attacker = attacker
	if attacker>0:
		phone_lost = Time.get_ticks_msec()+PHONE_LOST
	reaction = 0.63
	var direction := global_position - from
	direction.y = 0.0
	knock = direction.normalized() * shove
	if health == 0:
		preload("res://voice_bank.gd").hush(self)
		Cries.quiet(self)
		injured_until = -1.0
		collision_layer = 0
		nameplate.hide()
	if health>0:
		Cries.give(self,"schlag" if by_hand else "treffer")
	var population := get_parent()
	if population.has_method("publish_actor"):
		population.publish_actor(self)
	return true


## Reißt dieser Treffer einen Arm ab, ohne gleich zu töten? 0 oder das Bit des Arms.
func _arm_hit() -> int:
	const Gore := preload("res://county_gore.gd")
	if torn or has_meta("boss") or has_meta("wesen") or by_hand or wound_power not in [1,2,3] or not wound_point.is_finite() or is_instance_valid(seated_car) or impact_left>0.0 or has_method("patrol") or not get_parent().has_method("_publish_corpse"):
		return 0
	var at := to_local(wound_point)
	if absf(at.x)<0.17 or absf(at.x)>0.9 or absf(at.z)>0.9 or at.y<0.72 or at.y>1.42:
		return 0
	var bit: int = Gore.ARM[0 if at.x<0.0 else 1]
	if has_meta("ghost") and (lost_arms&bit)==0:
		# Der Schatten hält einen Treffer am Arm aus, erst der zweite reißt ihn ab.
		var scars: int = get_meta("arm_scars",0)
		set_meta("arm_scars",scars|bit)
		return bit if (scars&bit)!=0 or wound_power==3 else 0
	return bit if (lost_arms&bit)==0 and randf()<[0.0,0.35,0.8,1.0][wound_power] else 0


func _fighter() -> bool:
	return uniform or response_uniform!="" or civilian_sidearm!=&""


func _helpless() -> bool:
	return lost_arms!=0 and (lost_arms==6 or not _fighter())


## Kann nicht mehr kämpfen und flieht.
func maimed() -> bool:
	return health>0 and _helpless()


## Gewehr oder Flinte kann man mit einer Hand nicht halten: Sie fällt hin, er zieht die Pistole.
func _draw_sidearm() -> void:
	var main := duty_weapon if uniform else civilian_sidearm
	if main==&"" or Catalog.weapon(main).style in [&"pistol",&"revolver"]:
		return
	_dropped_main = true
	if uniform:
		duty_weapon = &"pistol"
	else:
		civilian_sidearm = &"pistol"
		duty_weapon = &"pistol"
	if multiplayer.is_server():
		get_parent().world.field_site.spawn_collectible(main,1,{},global_position+global_basis.x*0.45+Vector3.UP*0.8)


## Auf jedem Rechner: Arm fliegt weg, Waffe weg, Flucht vor dem Schützen.
func maim(arms: int, until: float, from: Vector3, attacker: int) -> void:
	const Gore := preload("res://county_gore.gd")
	var world: Node3D = get_parent().world
	for side in 2:
		if (arms&Gore.ARM[side])!=0 and (lost_arms&Gore.ARM[side])==0:
			var push := from.direction_to(global_position+Vector3.UP*1.2)*2.6
			if is_instance_valid(body):
				world.gore.fling(body._arms[side],push)
			world.gore.death(to_global(Vector3(-0.27 if side==0 else 0.27,1.22,0)),push,Gore.ARM[side]|2<<8)
	lost_arms = arms
	bleed_until = until
	injured_until = -1.0
	call_progress = -1.0
	_hide_lost()
	world.wounds.bleed_out(self)
	if not _helpless():
		_draw_sidearm()
		next_response_action = maxf(next_response_action,get_parent().clock.seconds()+1.4)
		return
	armed = false
	defense_peer = 0
	response_look = Vector3.INF
	panic_until = until+2.0
	panic_since = get_parent().clock.seconds()
	panic_peer = attacker
	panic_at = from
	panic_saw = false
	panic_goal = Vector3.INF
	panic_cower = 0.0
	panic_leaving = false
	panic_trapped = false
	panic_check = INF
	navigation.clear()


func _hide_lost() -> void:
	const Gore := preload("res://county_gore.gd")
	if not is_instance_valid(body) or body._arms.is_empty():
		return
	for side in 2:
		if (lost_arms&Gore.ARM[side])!=0 and body._arms[side].visible:
			body._arms[side].hide()
			Gore.shoulder(body._torso,body._torso,body._arms[side].position)


func take_death_items() -> Array:
	var items: Array = []
	var weapon := duty_weapon if uniform else civilian_sidearm
	if weapon!=&"" and not _dropped_main:
		items.append({"id":weapon,"quantity":1})
		items.append({"id":Catalog.weapon(weapon).ammo,"quantity":12})
	if response_uniform in ["swat","military","swat_shield","swat_medic","fbi","ghost"]:
		items.append({"id":&"light_vest" if response_uniform in ["military","fbi","ghost"] else &"heavy_vest","quantity":1})
		if absi(hash(String(name)+"/handschuhe"))%3==0:
			items.append({"id":&"tactical_gloves","quantity":1})
	elif uniform and response_uniform=="" and absi(hash(String(name)+"/stock"))%5<3:
		items.append({"id":&"baton","quantity":1})
	elif response_uniform=="mafia":
		items.append({"id":&"cash_bundle","quantity":1})
		if absi(hash(String(name)+"/handschuhe"))%3==0:
			items.append({"id":&"leather_gloves","quantity":1})
	elif not uniform:
		items.append({"id":&"cash_bundle","quantity":1})
		if posmod(int(profile.get("seed",0)),5)==1:
			items.append({"id":&"gold_watch","quantity":1})
	if not uniform or response_uniform=="mafia":
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(profile.get("seed",0)),String(name),"uhr"])
		var clock: StringName = preload("res://outfit_catalog.gd").find_watch(rng,0.30 if response_uniform=="mafia" else 0.12,1 if response_uniform=="mafia" else 0)
		if clock!=&"":
			items.append({"id":clock,"quantity":1})
	civilian_sidearm = &""
	return items


func reports_to_police() -> bool:
	return response_uniform!="mafia" and not has_meta("shady_dealer") and not has_meta("stash_guard") and not has_meta("gang")


func hit_by_vehicle(car: PhysicsBody3D, direction: Vector3, speed: float) -> bool:
	if not multiplayer.is_server() or health <= 0 or impact_left > 0 or is_instance_valid(seated_car):
		return false
	var force := clampf(speed,1.5,23)
	var heading := direction.slide(Vector3.UP).normalized()
	var lateral := global_position-car.global_position
	var side := heading.cross(Vector3.UP)
	heading = (heading + side*clampf(lateral.dot(side)*0.55,-0.65,0.65)).normalized()
	impact_length = clampf(0.40+force*0.105,0.55,2.7)
	impact_left = impact_length
	impact_velocity = heading*force*0.52 + Vector3.UP*minf(2.6,force*0.14)
	var fatal := speed*3.6>=50.0 and not has_meta("boss")
	if fatal:
		fatal_point = global_position+Vector3.UP*0.68
		fatal_impulse = heading*minf(15.0,speed*0.69)+Vector3.UP*minf(4.8,speed*0.23)
	else:
		rotation.y = atan2(-heading.x,-heading.z)
	impact_car = car
	add_collision_exception_with(car)
	collision_layer = 0
	set_physics_process(true)
	# Panzer haben keinen Fahrer als Figur.
	var driver := int(car.driver_id) if car.get("driver_id")!=null else 0
	wound_power = 3 if speed>17.0 else 0
	wound_point = global_position+Vector3.UP*0.5+global_basis.x*(0.1 if get_instance_id()%2 else -0.1)
	suffer(health if fatal else roundi(force*(7.0 if has_meta("boss") else 2.7)),car.global_position,driver,0)
	if health<=0 and driver>0 and get_parent().get("world") and get_parent().world.get("crime"):
		get_parent().world.crime.killed(driver,uniform,global_position)
	if car.get("driver_id")!=null and reports_to_police():
		var population = get_parent()
		population.actor_hurt(self,car.driver_id)
		population.world.crime.pedestrian_hit(car.driver_id,global_position)
	return true


func _physics_process(delta: float) -> void:
	impact_velocity.y -= 15.0*delta
	var hit := move_and_collide(impact_velocity*delta)
	if hit:
		impact_velocity = impact_velocity.slide(hit.get_normal())
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))
		if hit.get_normal().y > 0.55:
			impact_velocity = impact_velocity.move_toward(Vector3.ZERO,10.0*delta)
	impact_left = maxf(0,impact_left-delta)
	if impact_left == 0:
		if is_instance_valid(impact_car):
			remove_collision_exception_with(impact_car)
		impact_car = null
		collision_layer = ACTOR_LAYER if health > 0 else 0
		set_physics_process(false)


func walk_to(destination: Vector3, speed: float, delta: float) -> Vector3:
	var before := global_position
	if health > 0 and visible:
		if reaction > 0.34 or impact_left > 0 or ko!=0 or is_injured():
			return Vector3.ZERO
		var target := before.move_toward(destination, speed*delta)
		var motion := target-before
		var hit := move_and_collide(motion)
		if hit:
			var other := hit.get_collider()
			if is_instance_valid(other) and other.is_in_group("county_actor"):
				var sidestep := motion.slide(Vector3.UP).normalized().cross(Vector3.UP)*avoidance_side
				var avoid := (motion*0.24+sidestep*speed*delta*0.82)
				if not test_move(global_transform,avoid):
					move_and_collide(avoid)
				else:
					avoidance_side = -avoidance_side
				return global_position-before
			var slide := hit.get_remainder().slide(hit.get_normal())
			var lift := Vector3.UP*0.27
			var space := Transform3D(global_basis,global_position+lift)
			if absf(hit.get_normal().y)<0.7 and destination.y >= before.y-0.28 and not test_move(global_transform,lift) and not test_move(space,hit.get_remainder()):
				move_and_collide(lift)
				move_and_collide(hit.get_remainder())
			else:
				move_and_collide(slide)
	return global_position-before


## Auf den Knien, eine Hand an der Wunde. execution_pose ist während einer Hinrichtung (Sekunden, Art).
var execution_pose := Vector2(-1,0)
const SimLod := preload("res://sim_lod.gd")
const Execution := preload("res://county_execution.gd")


func pose_injured(delta: float) -> void:
	_select_detail(delta)
	idle_time += delta
	reaction = maxf(0.0,reaction-delta)
	armed = false
	resting = false
	response_look = Vector3.INF
	call_progress = -1.0
	_proxy.position = Vector3.ZERO
	_proxy.rotation.x = 0.0
	_proxy.scale.y = 0.72
	if is_instance_valid(_holster):
		_holster.visible = true
	if is_instance_valid(body) and body.visible and (_on_screen() or execution_pose.x>=0.0):
		body.expression = &"fear" if execution_pose.x>=0.0 else &"pain"
		body.rotation.x = 0.0
		body.rotation.z = 0.0
		body.position = Vector3.UP*0.84
		if int(execution_pose.y) in Execution.SILENT:
			body.pose_choked(delta,execution_pose.x,int(execution_pose.y))
		else:
			body.pose_kneeling(delta,idle_time,execution_pose,injured_until<0.0)
	nameplate.visible = execution_pose.x<0.0
	if int(execution_pose.y) in Execution.SILENT:
		_proxy.scale.y = 1.0
	var caption := "Schwer verletzt"
	if nameplate.text!=caption:
		nameplate.text = caption


## county_knockout.gd: Bewusstlose liegen als Ragdoll da. true, solange die Puppe zu sehen ist.
static var sprawl := Callable()


## Bewusstlos auf dem Bauch; festgenommen mit den Händen auf dem Rücken.
func pose_out(delta: float) -> void:
	if sprawl.is_valid() and sprawl.call(self,delta):
		return
	_select_detail(delta)
	idle_time += delta
	reaction = maxf(0.0,reaction-delta)
	armed = false
	resting = true
	response_look = Vector3.INF
	if knock.length_squared()>0.01 and visible:
		move_and_collide(knock*delta)
		knock = knock.move_toward(Vector3.ZERO,delta*8.0)
	_proxy.position = Vector3.ZERO
	_proxy.scale.y = 1.0
	_proxy.rotation.x = -PI/2.0
	if is_instance_valid(_holster):
		_holster.visible = true
	if is_instance_valid(body) and body.visible and (_on_screen() or absf(body.rotation.x+PI/2.0)>0.02):
		body.expression = &"fear" if ko==2 else &"pain"
		body.animate(delta,Vector2.ZERO,true,0.0,0.35,0.0,0,0.0,duty_weapon,0.0,-1.0,Vector3(1,0,0),Vector2(-1,0),&"",Vector2.ZERO,0.0,false,1)
		if ko==2:
			for i in 2:
				body._reach_hand(i,Vector3(-0.05 if i==0 else 0.05,0.02,0.17),1.0)
		else:
			body._reach_hand(0,Vector3(-0.36,0.46,-0.06),1.0)
			body._reach_hand(1,Vector3(0.34,0.10,-0.05),1.0)
		_cuffs(ko==2)
		if execution_pose.x>=0.0 and int(execution_pose.y) in [Execution.STOMP,Execution.PIN]:
			# Zuckt bei jedem Tritt zusammen und hält die Hände vors Gesicht.
			var blow := maxf(0.0,Execution.stomp(execution_pose.x) if int(execution_pose.y)==Execution.STOMP else Execution.swing(Execution.PIN,execution_pose.x).y)
			body._torso.rotation.x += 0.30*blow
			body._head.rotation.x -= 0.35*blow
			body._thighs[0].rotation.x += 0.5*blow
			if ko==1:
				for i in 2:
					body._reach_hand(i,Vector3(-0.12 if i==0 else 0.12,0.62,-0.22),1.0)
		body.rotation.x = lerpf(body.rotation.x,-PI/2.0,1.0-exp(-9.0*delta))
		body.position = Vector3(0,lerpf(body.position.y,0.17,1.0-exp(-9.0*delta)),0)
	var caption := "Festgenommen" if ko==2 else "Bewusstlos"
	if nameplate.text!=caption:
		nameplate.text = caption


func _cuffs(on: bool) -> void:
	var ring := body._torso.get_node_or_null("Handschellen") as Node3D
	if on and not ring:
		const Props := preload("res://prop_mesh.gd")
		ring = Node3D.new()
		ring.name = "Handschellen"
		body._torso.add_child(ring)
		var steel := Props.material("#aeb6bd",0.8,0.3)
		for x in [-0.05,0.05]:
			Props.box(ring,Vector3(0.075,0.035,0.085),Vector3(x,0.0,0.0),steel)
		Props.box(ring,Vector3(0.05,0.012,0.012),Vector3.ZERO,steel)
		ring.position = Vector3(0,0.02,0.17)
	if ring:
		ring.visible = on


## Die Trefferfläche liegt mit am Boden.
func _lay_down() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			child.rotation.x = -PI/2.0 if ko!=0 else 0.0
			child.position.y = 0.30 if ko!=0 else 0.84
	if ko!=0:
		armed = false
		preload("res://voice_bank.gd").hush(self)
		return
	resting = false
	if is_instance_valid(body) and not body._torso==null:
		_cuffs(false)


## Deckung (county_cover.gd): liegen 0 bis 1 und um die Ecke lehnen -2 bis 2.
var low := 0.0
var peek := 0.0
## Faustkampf (county_brawl.gd): Haltung der Hände wie bei Spielern, und wie tief er geduckt ist.
var brawl := Vector3.ZERO
var brawl_low := 0.0
var keep_facing := false
var low_goal := 0.0
var peek_goal := 0.0
var _stance_sent := Vector2.ZERO


## Mündung und Augen, aus denen geschossen und gesehen wird.
func gun_point() -> Vector3:
	if low>0.5:
		return global_position+Vector3.UP*0.34-global_basis.z*0.30
	if peek!=0.0:
		return global_position+Vector3.UP*(1.35-absf(peek)*0.06)+global_basis.x*(clampf(peek,-1.0,1.0)*0.33+(peek-clampf(peek,-1.0,1.0))*0.34)
	return global_position+Vector3.UP*1.35


## Figur und Trefferfläche in die gleiche Haltung bringen.
func _apply_stance() -> void:
	if ko!=0 or health<=0:
		low = 0.0
		peek = 0.0
	if is_instance_valid(body):
		body.prone = low
		body.tilt = peek
	var now := Vector2(roundf(low),snappedf(peek,0.25))
	if now==_stance_sent or ko!=0:
		return
	_stance_sent = now
	for child in get_children():
		if child is CollisionShape3D:
			child.rotation = Vector3(-PI/2.0*now.x,0,-now.y*0.24)
			child.position = Vector3(now.y*0.17,0.30 if now.x>0.5 else 0.84,0.45*now.x)


func head_position() -> Vector3:
	if is_instance_valid(body) and body.visible:
		return body._head.to_global(Vector3.UP*0.12)
	return global_position+Vector3.UP*1.08


func _keep_distance(delta: float) -> Vector3:
	if not visible or health<=0 or ko!=0 or resting or is_instance_valid(seated_car) or impact_left>0.0 or reaction>0.3:
		return Vector3.ZERO
	_spacing_tick -= delta
	if _spacing_tick<=0.0:
		_spacing_tick = 0.18+0.013*posmod(get_instance_id(),7)
		_spacing_velocity = Vector3.ZERO
		_spacing_shape.radius = 1.65
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _spacing_shape
		query.transform.origin = global_position+Vector3.UP*0.85
		query.exclude = [get_rid()]
		query.collision_mask = ACTOR_LAYER
		for hit in get_world_3d().direct_space_state.intersect_shape(query,8):
			var other := hit.collider as CharacterBody3D
			if not other or not other.is_in_group("county_actor"):
				continue
			var offset := global_position-other.global_position
			if absf(offset.y)>0.68:
				continue
			offset.y = 0.0
			var distance := offset.length()
			if distance<1.50:
				var away := offset/distance if distance>0.02 else global_basis.x*avoidance_side
				_spacing_velocity += away*(1.50-distance)
	return _spacing_velocity.limit_length(1.0)*delta


func _casual_activity(moving: bool) -> Vector2:
	var seed := int(profile.get("seed",0))
	var period := 18.0+float(posmod(seed,13))
	var elapsed := idle_time+float(posmod(seed,101))*0.73
	var phase := fposmod(elapsed,period)
	if phase<5.4 and posmod(floori(elapsed/period)+seed,4)!=3:
		return Vector2(phase/5.4,-13)
	if not moving and phase>=9.0 and phase<11.15:
		return Vector2((phase-9.0)/2.15,float(-14-posmod(floori(elapsed/period)+seed,3)))
	return Vector2(-1,0)


func pose(delta: float, movement: Vector3, activity: String, lying_down: bool, seated := false, surrender := false) -> void:
	if health<=0 and not visible:
		return
	surrender = surrender or activity=="Hände hoch"
	if is_injured() and ko==0:
		pose_injured(delta)
		return
	if ko!=0 and health>0:
		pose_out(delta)
		return
	_select_detail(delta)
	if lost_arms!=0:
		_hide_lost()
	low = move_toward(low,low_goal,delta*2.6)
	peek = move_toward(peek,peek_goal,delta*4.5)
	low_goal = 0.0
	peek_goal = 0.0
	if low!=0.0 or peek!=0.0 or _stance_sent!=Vector2.ZERO:
		_apply_stance()
		if low>0.3 and _proxy.visible:
			lying_down = true
	resting = lying_down
	if not seated and not has_meta("cashier") and not has_meta("stationary"):
		var spacing := _keep_distance(delta)
		if not spacing.is_zero_approx():
			move_and_collide(spacing)
	idle_time += delta
	reaction = maxf(0.0,reaction-delta)
	strike = maxf(0.0,strike-delta)
	ejected = maxf(0.0,ejected-delta*1.7)
	if knock.length_squared() > 0.01 and visible:
		move_and_collide(knock*delta)
		knock = knock.move_toward(Vector3.ZERO,delta*8.0)
	var fleeing := activity.begins_with("Flieht")
	var flat := movement.slide(Vector3.UP)
	if keep_facing:
		pass
	elif flat.length_squared()>0.00005:
		var heading := atan2(-flat.x,-flat.z)
		rotation.y = heading if fleeing else lerp_angle(rotation.y,heading,1.0-exp(-10.0*delta))
	elif response_look.is_finite():
		var heading := global_position.direction_to(response_look)
		rotation.y = lerp_angle(rotation.y,atan2(-heading.x,-heading.z),1.0-exp(-10.0*delta))
	var look := sin(idle_time*0.63)*0.46 if movement.length_squared() < 0.00005 and not armed else 0.0
	look += reaction*0.38
	var local_motion := global_basis.inverse() * movement / maxf(delta,0.001)
	if fleeing:
		local_motion = Vector3.FORWARD*(flat.length()/maxf(delta,0.001)*2.0)
	elif activity=="Joggt":
		local_motion *= 1.7
	var kit := (1 | preload("res://weapon_catalog.gd").AIM_KIT) if armed and health > 0 else 0
	if kit!=0 and torch_lit:
		kit |= LAMP_PARTS
	var laying := lying_down or health == 0
	var chair_offset := Vector3.ZERO
	if seated and seated_at.is_finite():
		chair_offset = to_local(seated_at)
		chair_offset.y = 0.0
		chair_offset = chair_offset.limit_length(0.82)
	_proxy.position.x = chair_offset.x
	_proxy.position.z = chair_offset.z
	_proxy.scale.y = 1.0
	_proxy.rotation.x = -PI/2.0 if laying else 0.0
	if _proxy.visible and not laying:
		_proxy.pose(delta,Vector2(local_motion.x,local_motion.z).length(),armed,seated,surrender)
	# Außerhalb des Bildes reicht eine grobe Haltung; sobald die Figur ins Bild kommt, läuft sie voll.
	_unseen = 0.0 if always_detailed or laying or _on_screen() else _unseen+delta
	if is_instance_valid(body) and body.visible and (_unseen<=0.0 or _unseen>=0.12):
		if _unseen>0.0:
			delta = _unseen
			_unseen = 0.0001
		if is_instance_valid(_holster):
			_holster.visible = health>0 and not armed
		var gaze := _response_angles() if response_look.is_finite() else Vector2(look*0.22,look)
		var mode := Vector2(-1,0)
		var prop := &""
		match activity:
			"Raucht einen Blunt":
				mode = Vector2(fposmod(idle_time/8.0,1.0),-18)
				prop = &"blunt"
			"Raucht":
				mode = Vector2(fposmod(idle_time/8.0,1.0),-18)
				prop = &"blunt"
			"Trinkt Wasser","Trinkt Kaffee","Trinkt Bier":
				mode = Vector2(fposmod(idle_time*0.29,1.0),-6) if activity=="Trinkt Wasser" else Vector2(fposmod(idle_time*0.14,1.0),-6)
				prop = &"water_bottle" if activity=="Trinkt Wasser" else &"beer_bottle" if activity=="Trinkt Bier" else &"coffee_cup"
			"Sprüht":
				mode = Vector2(fposmod(idle_time*0.7,1.0),-4)
				prop = &"spray_can"
			"Telefoniert","Schaut aufs Handy","Macht Fotos":
				mode = Vector2(0.5,-13)
				prop = &"county_phone"
			"Liest","Schaut in den Stadtplan","Spielt Karten":
				mode = Vector2(fposmod(idle_time*0.13,1.0),-8)
				prop = &"park_book"
			"Unterhält sich","Verhandelt","Preist an","Schimpft","Redet mit der Wand","Singt":
				mode = Vector2(fposmod(idle_time*(0.62 if activity=="Schimpft" else 0.34),1.0),-14)
			"Wühlt im Müll","Schraubt am Rad","Sortiert Kisten","Räumt auf","Füttert die Katzen","Prüft das Gemüse","Trommelt","Wärmt sich","Sucht den Schlüssel":
				mode = Vector2(fposmod(idle_time*(1.6 if activity=="Trommelt" else 0.36),1.0),-4)
			"Dehnt sich":
				mode = Vector2(fposmod(idle_time*0.19,1.0),-7)
			"Liest auf der Bank","Liest am Regal":
				mode = Vector2(fposmod(idle_time*0.13,1.0),-8)
				prop = &"park_book"
			"Bedient die Waschmaschine","Kontrolliert das Regal","Durchsucht die Lüftung","Richtet das Bett":
				mode = Vector2(fposmod(idle_time*0.36,1.0),-4)
			"Repariert Sicherheitstechnik":
				mode = Vector2(fposmod(idle_time*0.32,1.0),-5)
				prop = &"wire_cutters"
		if mode.x<0.0 and brawl==Vector3.ZERO and not armed and not laying and not surrender and strike<=0.0 and reaction<=0.0 and call_progress<0.0:
			mode = _casual_activity(local_motion.length_squared()>0.05)
			if phone_lamp:
				mode = Vector2(0.5,-13)
			if mode.y==-13.0:
				prop = &"county_phone"
		body.expression = _expression(activity,laying,surrender)
		body.animate(delta,Vector2(local_motion.x,local_motion.z),true,gaze.x,gaze.y,0.0,kit,float(seated),duty_weapon,0.0,-1.0,brawl if brawl!=Vector3.ZERO else Vector3(0.8,2.30+0.70*(1.0-clampf(strike/0.30,0.0,1.0)),0.0) if strike>0.0 else Vector3.ZERO,mode,prop,Vector2(brawl_low,0.0),0.0,false,0 if lost_arms==4 else 1)
		if activity=="Schwankt" and not laying:
			body._torso.rotation.z += sin(idle_time*1.3)*0.10
			body._head.rotation.z = sin(idle_time*0.9)*0.12
		if lost_arms!=0 and armed:
			body.aim_one_handed(0 if lost_arms==4 else 1,gaze)
		if surrender:
			body.raise_hands()
		body.rotation.x = lerpf(body.rotation.x,-PI/2.0 if laying else 0.0,1.0-exp(-7.0*delta))
		body.rotation.z = ejected*0.9
		body.position = chair_offset + Vector3(0,0.19 if laying else chair_hip_height if seated else 0.84,0)
	if impact_left > 0:
		var fall := smoothstep(0.0,0.27,impact_length-impact_left)
		var recovery := 1.0 if health==0 else smoothstep(0.0,0.46,impact_left)
		var weight := fall*recovery
		_proxy.rotation.x = -1.42*weight
		_proxy.position.y = 0.20*weight
		if is_instance_valid(body):
			body.rotation.x = -1.42*weight
			body.position.y = lerpf(0.84,0.21,weight)
	else:
		_proxy.position.y = 0
	var caption := "%s\n%s · %s" % [profile.get("owner",""),profile.get("description",""),activity]
	if call_progress >= 0.0:
		var blocks := clampi(floori(call_progress*8.0),0,8)
		caption += "\nNotruf  "+"■".repeat(blocks)+"□".repeat(8-blocks)
	if nameplate.text != caption:
		nameplate.text = caption
