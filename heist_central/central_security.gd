extends Node3D
const L := preload("res://heist_central/central_layout.gd")
const P := preload("res://prop_mesh.gd")
const Scenario := preload("res://heist_central/central_scenario.gd")
const Vision := preload("res://county_vision.gd")
const Citizen := preload("res://city_resident.gd")
const Ragdoll := preload("res://county_ragdoll.gd")
const FIRST := ["Alex","Erik","Lena","Mara","Nina","Jule","Martin","Cem","Johann","Sven","Leonie","Tobias"]
const LAST := ["Fink","Baum","Brenner","Hahn","Falk","Walter","Hess","Demir","Schuster","Lenz","Kraft","Weber"]

var manager: Node3D
var deployment: Dictionary
var equipment := Node3D.new()
var cameras := {}
var lasers := {}
var plates := {}
var units := {}
var disabled := {}
var awareness := {}
var _scan_delay := 0.0
var _network_tick := 0.0
var _torch_tick := 0.0
var _last_seen := -INF
var _locked_since := -INF
var _alarm_started := -INF
var _next_reinforcements := INF
var _shadow_occupants := {}
var _suspect_at := Vector3.INF
# Sturm nach dem Bossschlüssel: Wellen von vier Seiten, gemischt aus SWAT, Schildträgern und Sanitätern.
const ASSAULT_ROLES := ["swat","swat_shield","swat_medic"]
const ASSAULT_SIDES := ["yard_gate","yard_service","yard_nw","yard_ne"]
const ASSAULT_CAP := 6
## Anfahrt der SWAT-Transporter (Weltkoordinaten XZ): von außerhalb durch ein Tor bis zum Absetzpunkt.
## Danach laufen die Einheiten über das Wegenetz (yard_south vorne am Brunnen, service_out am Rolltor).
const VAN_ROUTES := [
	{"path":[Vector2(-628,-492),Vector2(-628,-533),Vector2(-606,-546),Vector2(-560,-549.5),Vector2(-527,-549.5)],"node":"yard_south"},
	{"path":[Vector2(-470,-492),Vector2(-470,-534),Vector2(-487,-548),Vector2(-487,-582),Vector2(-489,-592)],"node":"service_out"},
	{"path":[Vector2(-470,-492),Vector2(-470,-536),Vector2(-482,-548),Vector2(-492,-549.5),Vector2(-503,-549.5)],"node":"yard_south"},
	{"path":[Vector2(-628,-492),Vector2(-628,-533),Vector2(-606,-546),Vector2(-570,-551),Vector2(-538,-551)],"node":"yard_south"},
]
const VAN_SPEED := 13.0
var vans := {}
const ASSAULT_INTERVAL := 30.0
const OVERHEAL := 124
const MAX_CORPSES := 28
const REINFORCE_FIRST := 20.0
const REINFORCE_EVERY := 45.0
const REINFORCE_WAVE := 2
const REINFORCE_MAX := 5
const Catalog := preload("res://weapon_catalog.gd")
var _assault_next := INF
## Gefechtsplätze der SEK-Einheiten (id -> lokale Position), alle 0,8 s neu verteilt (_plan_slots).
var _slots := {}
var _slots_next := 0.0
var _assault_wave := 0
var brass := P.material("#8a7a52",0.48)
var glass := P.material("#59717b",0.23,0.12)
var led := P.material("#e74643")
var glow := P.material("#ef3141")
var charcoal := P.material("#373137")


func setup(heist: Node3D) -> void:
	manager = heist
	add_child(equipment)
	led.emission_enabled = true
	led.emission = Color("#ff504a")
	glow.emission_enabled = true
	glow.emission = Color("#ff2838")


func install(day: int,difficulty: int,repeated := false,night_shift := false) -> void:
	clear()
	deployment = Scenario.select(day,difficulty,repeated)
	for spec in deployment.cameras:
		var id: StringName = StringName("camera_"+spec.id)
		var mount := P.pivot(equipment,spec.at)
		mount.rotation.y = spec.yaw
		P.box(mount,Vector3(0.13,0.12,0.36),Vector3.BACK*0.21,brass)
		P.box(mount,Vector3(0.18,0.18,0.045),Vector3.BACK*0.39,charcoal)
		var head := P.pivot(mount,Vector3.ZERO)
		P.box(head,Vector3(0.23,0.17,0.42),Vector3.ZERO,brass)
		P.box(head,Vector3(0.17,0.10,0.033),Vector3.FORWARD*0.218,glass)
		P.box(head,Vector3(0.044,0.03,0.025),Vector3(0.085,0.043,-0.23),led)
		var target := StaticBody3D.new()
		head.add_child(target)
		P.solid_box(target,Vector3(0.24,0.19,0.43),Vector3.ZERO)
		target.set_meta("heist_camera",id)
		P.area(head,Vector3(0.50,0.46,0.61),Vector3(0,0,-0.08),StringName("heist_"+String(id)))
		cameras[id] = head
	for index in deployment.lasers:
		var segment: Array = L.LASER_ANCHORS[index]
		var first: Vector3 = segment[0]
		var last: Vector3 = segment[1]
		var id := StringName("laser_%d" % index)
		var beam := P.pivot(equipment,(first+last)*0.5)
		for height in [0.4,1.3]:
			P.box(beam,Vector3(0.017,0.017,first.distance_to(last)),Vector3.UP*height,glow)
			for z in [-first.distance_to(last)*0.5,first.distance_to(last)*0.5]:
				P.box(beam,Vector3(0.10,0.10,0.09),Vector3(0,height,z),brass)
		beam.look_at(manager.building.to_global(last))
		var switch := P.pivot(equipment,first+Vector3.UP*1.12)
		P.box(switch,Vector3(0.16,0.21,0.12),Vector3.ZERO,brass)
		P.area(switch,Vector3(0.36,0.44,0.36),Vector3.ZERO,StringName("heist_"+String(id)))
		lasers[id] = {"beam":beam,"a":first,"b":last,"switch":switch}
	for index in deployment.plates:
		var at: Vector3 = L.PLATE_ANCHORS[index]
		var mesh := P.box(equipment,Vector3(0.6,0.027,0.6),at+Vector3.UP*0.015,charcoal)
		P.box(equipment,Vector3(0.547,0.006,0.547),at+Vector3.UP*0.032,brass)
		plates[index] = mesh
	if not night_shift:
		for index in deployment.desks:
			var pos: Vector2 = L.DESKS[index]
			var toward: float = -1.0 if index%4 in [0,1] else 1.0
			_spawn("desk_%02d" % index,Vector3(pos.x,-0.6,pos.y+toward*0.78),"clerk",day,PI if toward<0 else 0)
		_spawn("porter",manager.building.to_local(L.point(Vector2(-619,-533))),"porter",day,PI)
		_spawn("cellar_porter",Vector3(6.5,L.CELLAR,6.51),"porter",day)
	for index in deployment.posts:
		_spawn("post_%02d" % index,L.POST_ANCHORS[index],"guard",day)
	var circuits := [
		["south","west_south","west","west_mid","west_north","north_west","north","east_north","east_mid","east"],
		["gallery","gallery_west","gallery","gallery_east"],
		["foyer","hallway","vault","hallway"],
		["east","east_mid","east_north","east_mid"]]
	for i in deployment.patrol_count:
		var route: Array = circuits[i%circuits.size()]
		_spawn_patrol("patrol_%02d" % i,route,i%route.size(),day)
	_spawn("supervisor",L.PATROL_NODES.gallery_east,"supervisor",day,1.0,["gallery_east","gallery","gallery_west","gallery"])
	var perimeter := ["yard_sw","yard_nw","yard_ne","yard_east","yard_service","yard_lane","yard_gate"]
	for i in deployment.perimeter_count:
		_spawn_patrol("perimeter_%02d" % i,perimeter,i*perimeter.size()/deployment.perimeter_count,day)


func _spawn_patrol(key: String,route: Array,index: int,day: int) -> void:
	var point: Vector3 = L.PATROL_NODES[route[index]]
	_spawn(key,point,"guard",day,0,route)
	units[key].leg = index
	units[key].patrol_wait = 0.3


func _spawn(key: String,point: Vector3,role: String,day: int,yaw := 0.0,route := []) -> void:
	var actor := Citizen.new()
	actor.name = key
	add_child(actor)
	actor.position = point
	actor.rotation.y = yaw
	var assault := role in ASSAULT_ROLES
	var armed := role in ["guard","supervisor"] or assault
	var seed_value := hash([key,day])
	var appearance: Dictionary = preload("res://county_profiles.gd").appearance(seed_value)
	var uniform: String = {"guard":"office_guard","supervisor":"office_supervisor","porter":"office_porter",
		"swat":"swat","swat_shield":"swat_shield","swat_medic":"swat_medic"}.get(role,"")
	appearance.style = 2 if not armed else 1
	var shirt := Color("#2c3342") if armed else (Color("#5d5851") if role=="porter" else Color("#675544") if seed_value%2==0 else Color("#5d6260"))
	var title: String = {"guard":"Amtswache","supervisor":"Oberwachtmeister","clerk":"Sachbearbeitung","porter":"Pförtner",
		"swat":"SWAT","swat_shield":"SWAT · Schild","swat_medic":"SWAT · Sanitäter"}.get(role,"")
	var owner: String = FIRST[posmod(seed_value,FIRST.size())]+" "+LAST[posmod(seed_value/31,LAST.size())]
	var identity := {"seed":seed_value,"owner":owner,"description":title,"uniform":uniform,"uniform_color":shirt,"appearance":appearance,
		"office_glasses":role=="clerk" and posmod(seed_value,10)<6}
	if assault:
		identity.erase("uniform_color")
	actor.build(identity,armed)
	if assault:
		actor.set_meta("armor",true)
		actor.armed = true
		if role=="swat_shield":
			_attach_shield(actor)
	actor.nameplate.text = owner+" · "+title
	if route.is_empty() and not assault:
		actor.set_meta("stationary",true)
	if not multiplayer.is_server():
		actor.collision_layer = 0
		actor.collision_mask = 0
	var torch: SpotLight3D
	if armed:
		torch = SpotLight3D.new()
		torch.position = Vector3(0.23,1.43,-0.32)
		torch.rotation.x = -0.14
		torch.light_color = Color("#ffedc5")
		torch.light_energy = 2.45
		torch.spot_range = 17.0
		torch.spot_angle = 20.0
		torch.shadow_enabled = true
		torch.hide()
		actor.add_child(torch)
		P.cylinder(torch,0.043,0.15,Vector3.BACK*0.045,charcoal).rotation.x = PI*0.5
		P.cylinder(torch,0.041,0.012,Vector3.FORWARD*0.04,brass).rotation.x = PI*0.5
	units[key] = {"actor":actor,"role":role,"route":route,"leg":0,"shoot":0.0,"home":point,"activity":"Liest am Regal" if role=="clerk" else "Wache",
		"pause":float(posmod(hash(key),91))+90.0,"work":-1,"torch":torch,"patrol_wait":0.0,"patrol_direction":1,"patrol_stall":0.0}


func clear() -> void:
	for id in vans:
		vans[id].node.queue_free()
	vans.clear()
	for child in equipment.get_children():
		equipment.remove_child(child)
		child.queue_free()
	for key in units:
		var actor: Node3D = units[key].actor
		remove_child(actor)
		actor.queue_free()
	units.clear()
	cameras.clear()
	lasers.clear()
	plates.clear()
	disabled.clear()
	awareness.clear()
	deployment.clear()
	_shadow_occupants.clear()
	_last_seen = -INF
	_locked_since = -INF
	_alarm_started = -INF
	_next_reinforcements = INF
	_suspect_at = Vector3.INF
	_assault_next = INF
	_assault_wave = 0


func start_assault(now: float) -> void:
	if multiplayer.is_server() and not is_finite(_assault_next):
		_assault_next = now+3.0


func _tick_assault(now: float) -> void:
	if now<_assault_next or not manager.phase_is_active():
		return
	_assault_next = now+ASSAULT_INTERVAL
	var alive := 0
	for data in units.values():
		if data.role in ASSAULT_ROLES and data.actor.health>0 and data.actor.visible:
			alive += 1
	var wave := _assault_wave
	_assault_wave += 1
	if alive>=ASSAULT_CAP:
		return
	# Jede Welle kommt im eigenen Transporter durch eines der Tore, abwechselnd vorne und am Rolltor.
	var route := wave%VAN_ROUTES.size()
	var id := "van_%d" % wave
	_van_arrive(id,route,now)
	if not multiplayer.get_peers().is_empty():
		_van_arrive.rpc(id,route,now)


## Transporter fährt die Route ab (Host und Gäste rechnen dieselbe Bewegung aus der Startzeit).
@rpc("authority","call_remote","reliable")
func _van_arrive(id: String,route: int,start: float) -> void:
	if vans.has(id):
		return
	while vans.size()>=4:
		var oldest: String = vans.keys()[0]
		vans[oldest].node.queue_free()
		vans.erase(oldest)
	var path := PackedVector3Array()
	var land: Node = manager.world.get_node_or_null("Landscape")
	for at: Vector2 in VAN_ROUTES[route].path:
		var y: float = land._ground_y(at.x,at.y) if land else L.FLOOR-0.65
		path.append(Vector3(at.x,y,at.y))
	var length := 0.0
	for i in range(1,path.size()):
		length += path[i-1].distance_to(path[i])
	var van := _build_van()
	add_child(van)
	# Motor läuft, solange der Transporter da ist (mit Blaulicht im Leerlauf vor dem Gebäude).
	preload("res://vehicle_engine_sound.gd").attach(van,Vector3(0,1.0,-2.2),-1.0,-17.0)
	vans[id] = {"node":van,"path":path,"length":length,"start":start,"route":route,"unloaded":false,
		"duration":length/VAN_SPEED*1.35}
	_place_van(vans[id],start)


func _tick_vans(now: float) -> void:
	for id in vans.keys():
		var van: Dictionary = vans[id]
		_place_van(van,now)
		var blink := fposmod(now*3.2,1.0)<0.5
		van.node.get_node("Blau").visible = blink
		van.node.get_node("Rot").visible = not blink
		if multiplayer.is_server() and not van.unloaded and now>=van.start+van.duration+0.5:
			van.unloaded = true
			_unload(id,van,now)


## Weg über die Zeit: zügig einfahren, am Ende weich abbremsen.
func _place_van(van: Dictionary,now: float) -> void:
	var u := clampf((now-float(van.start))/float(van.duration),0.0,1.0)
	var travel: float = van.length*(1.0-pow(1.0-u,2.2))
	var path: PackedVector3Array = van.path
	var at := path[0]
	var heading := path[1]-path[0]
	for i in range(1,path.size()):
		var piece := path[i-1].distance_to(path[i])
		if travel<=piece or i==path.size()-1:
			var k := clampf(travel/maxf(piece,0.01),0.0,1.0)
			at = path[i-1].lerp(path[i],k)
			heading = path[i]-path[i-1]
			# Kurven weich: zum nächsten Abschnitt vordrehen.
			if i+1<path.size() and k>0.6:
				heading = heading.normalized().lerp((path[i+1]-path[i]).normalized(),(k-0.6)/0.4*0.5)
			break
		travel -= piece
	var node: Node3D = van.node
	node.global_position = at
	if heading.length_squared()>0.001:
		node.global_rotation.y = atan2(-heading.x,-heading.z)
	var rear: Node3D = node.get_node("Hecktueren")
	rear.visible = not van.unloaded


func _unload(id: String,van: Dictionary,now: float) -> void:
	var alive := 0
	for data in units.values():
		if data.role in ASSAULT_ROLES and data.actor.health>0 and data.actor.visible:
			alive += 1
	var roles := ["swat","swat_shield"]
	if int(van.route)%2==1 or _assault_wave%2==0:
		roles[1] = "swat_medic"
	var node: Node3D = van.node
	for i in roles.size():
		if alive>=ASSAULT_CAP:
			break
		var behind := node.global_transform*Vector3(float(i%2)*1.3-0.65,0.0,3.6+float(i/2)*1.1)
		_spawn("assault_%s_%d" % [id.trim_prefix("van_"),i],to_local(behind),roles[i],manager.world.clock.day_index(),node.rotation.y)
		alive += 1


## Schwarzer SWAT-Transporter aus Boxen: Kastenaufbau, Frontscheibe, Lichtbalken, Schriftzug, Räder.
func _build_van() -> Node3D:
	var van := Node3D.new()
	var black := P.material("#121315",0.35,0.42)
	var dark := P.material("#232529",0.2,0.6)
	var glass := P.material("#1a2630",0.7,0.08)
	var tyre := P.material("#0c0c0c",0.0,0.9)
	var white := P.material("#e8e8e8")
	P.box(van,Vector3(2.3,1.9,4.4),Vector3(0,1.55,0.7),black)
	P.box(van,Vector3(2.2,1.3,1.5),Vector3(0,1.25,-2.1),black)
	P.box(van,Vector3(2.0,0.62,0.06),Vector3(0,1.62,-2.86),glass).rotation.x = -0.25
	P.box(van,Vector3(2.32,0.28,6.0),Vector3(0,0.55,-0.05),dark)
	P.box(van,Vector3(2.0,0.16,0.08),Vector3(0,0.82,-2.9),dark)
	for side in [-1.0,1.0]:
		P.box(van,Vector3(0.04,0.5,0.9),Vector3(side*1.12,1.6,-1.95),glass)
		P.box(van,Vector3(0.03,0.32,3.2),Vector3(side*1.16,1.55,0.8),white)
		for z in [-1.9,1.9]:
			P.cylinder(van,0.44,0.32,Vector3(side*1.04,0.44,z),tyre).rotation.z = PI*0.5
		var label := Label3D.new()
		label.text = "POLIZEI  ·  SEK"
		label.font_size = 64
		label.pixel_size = 0.006
		label.modulate = Color("#121315")
		label.outline_size = 0
		label.position = Vector3(side*1.17,1.55,0.8)
		label.rotation.y = side*PI*0.5
		van.add_child(label)
	var bar := P.pivot(van,Vector3(0,2.08,-1.6))
	P.box(bar,Vector3(1.5,0.12,0.3),Vector3.ZERO,dark)
	var blue := P.box(bar,Vector3(0.6,0.13,0.28),Vector3(-0.38,0.02,0),P.material("#2f6dff",0.0,0.4))
	blue.name = "BlauLicht"
	var red := P.box(bar,Vector3(0.6,0.13,0.28),Vector3(0.38,0.02,0),P.material("#ff2e2e",0.0,0.4))
	for item in [[blue,"Blau",Color("#3f7bff")],[red,"Rot",Color("#ff3a3a")]]:
		var light := OmniLight3D.new()
		light.name = item[1]
		light.light_color = item[2]
		light.light_energy = 2.2
		light.omni_range = 9.0
		light.position = bar.position+(item[0] as Node3D).position+Vector3.UP*0.2
		van.add_child(light)
	var rear := P.pivot(van,Vector3(0,1.5,2.92))
	rear.name = "Hecktueren"
	P.box(rear,Vector3(2.2,1.8,0.05),Vector3.ZERO,dark)
	return van


func _physics_process(delta: float) -> void:
	if deployment.is_empty():
		return
	delta = preload("res://sim_lod.gd").per_frame(self,delta)
	if delta<=0.0:
		return
	var now: float = manager.world.clock.seconds()
	_torch_tick -= delta
	if _torch_tick<=0.0:
		_torch_tick = 0.19
		_update_torches()
	for id in cameras:
		var camera: Node3D = cameras[id]
		var phase := now*0.48+camera.position.x
		camera.rotation.y = sin(phase)*0.61 if _active(id,now) else 0.0
		camera.rotation.x = -0.22 if _active(id,now) else -0.75
	for id in lasers:
		var beam: Node3D = lasers[id].beam
		beam.visible = _active(id,now) and fposmod(now+float(id.hash()%9),6.0)<3.0 and manager.quest.scene!="c7"
	_tick_vans(now)
	if not multiplayer.is_server():
		_pose_replicas(delta)
		return
	_tick_assault(now)
	_tick_staff(delta,now)
	if manager.phase_is_active():
		_scan_delay -= delta
		if _scan_delay<=0.0:
			_scan_delay = 0.19
			_scan(now)
	_network_tick -= delta
	if _network_tick<=0.0:
		_network_tick = 0.24
		if not multiplayer.get_peers().is_empty():
			_actor_frame.rpc(_actor_state())


func _tick_staff(delta: float,now: float) -> void:
	var local := get_viewport().get_camera_3d()
	for id in units:
		var data: Dictionary = units[id]
		var actor: Citizen = data.actor
		if actor.health<=0 or not actor.visible:
			continue
		if actor.is_injured():
			actor.pose_injured(delta)
			continue
		var patrol: Array = data.route
		var movement := Vector3.ZERO
		var nearby := local!=null and actor.global_position.distance_squared_to(local.global_position)<48.0*48.0
		var seated: bool = data.role=="clerk" and data.work==-1
		var hiding: bool = data.role=="clerk" and manager.alarm_level>=2
		if hiding:
			seated = false
			data.activity = "Sucht Deckung"
		elif data.role=="clerk":
			data.pause -= delta
			if seated and data.pause<=0.0 and nearby:
				data.work = posmod(hash([id,floori(now)]),L.WORK_ANCHORS.size())
				data.pause = 18.0
				seated = false
			if not seated:
				var work_position: Vector3 = L.WORK_ANCHORS[data.work] if data.pause>0.0 else data.home
				# Keep level changes on authored stairs. Desk workers use floor-level work stations.
				if absf(work_position.y-data.home.y)>0.7:
					work_position = L.WORK_ANCHORS[0]
				movement = actor.walk_to(to_global(work_position),1.25,delta)
				if data.pause<=0 and actor.position.distance_to(data.home)<0.48:
					data.work = -1
					data.pause = 90.0+absf(sin(now+float(id.hash()%11)))*90.0
		elif data.role in ASSAULT_ROLES:
			movement = _assault_move(id,data,actor,delta,now)
		elif actor.uniform and manager.alarm_level>=2 and (_hunt_target().is_finite() or _suspect_at.is_finite() and now-_last_seen<13.0):
			actor.armed = true
			movement = _respond(data,actor,delta,now)
		elif not patrol.is_empty():
			actor.armed = false
			actor.response_look = Vector3.INF
			var point: Vector3 = L.PATROL_NODES[patrol[data.leg]]
			if actor.position.distance_to(point)<0.52:
				data.patrol_wait -= delta
				if data.patrol_wait<=0.0:
					data.leg = posmod(data.leg+data.patrol_direction,patrol.size())
					data.patrol_wait = 0.9+float(posmod(hash(id),9))*0.15
			else:
				movement = actor.walk_to(to_global(point),1.50,delta)
				data.patrol_stall = data.patrol_stall+delta if movement.length()<0.23*delta else 0.0
				if data.patrol_stall>2.7:
					data.patrol_stall = 0.0
					data.patrol_direction *= -1
					data.leg = posmod(data.leg+data.patrol_direction,patrol.size())
		if nearby or not movement.is_zero_approx():
			actor.pose(delta,movement,data.activity,false,seated,hiding)
		else:
			actor.set_distance_detail(delta)


## Bei Alarm jagen alle Wachen die nächste Crew-Figur – auch die vom Hof, vom Tor und die
## Verstärkung von draußen. Ziel ist die echte Position des Spielers (lokal zum Gebäude).
func _hunt_target(from := Vector3.INF) -> Vector3:
	if manager.alarm_level<2:
		return Vector3.INF
	var player := _closest_crew(to_global(from) if from.is_finite() else manager.building.global_position)
	return to_local(player.global_position) if player else Vector3.INF


func _respond(data: Dictionary,actor: Citizen,delta: float,now: float) -> Vector3:
	var goal := _hunt_target(actor.position)
	if not goal.is_finite():
		goal = _suspect_at
	actor.response_look = to_global(goal+Vector3.UP*0.91)
	var inside_fence := L.SITE.has_point(Vector2(actor.global_position.x,actor.global_position.z))
	if not inside_fence:
		# Draußen vor dem Zaun: erst zum (offenen) Haupttor laufen, dann über das Wegenetz hinein.
		var gate := to_local(L.point(L.MAIN_GATE+Vector2(0,-5.5)))
		gate.y = actor.position.y
		return actor.walk_to(to_global(gate),2.6,delta)
	var distance := actor.position.distance_to(goal)
	var seen := distance<16.0 and absf(goal.y-actor.position.y)<1.2 and _clear_line(actor.position,goal)
	if distance<4.5 or (seen and distance<9.0):
		data.nav = []
		return Vector3.ZERO
	if seen:
		return actor.walk_to(to_global(Vector3(goal.x,actor.position.y,goal.z)),2.45,delta)
	if now>=float(data.get("nav_next",0)):
		data.nav_next = now+1.24
		var origin := _nearest_node(actor.position)
		var destination := _nearest_node(goal)
		var blocked := {}
		if "cellar" not in manager.quest.opened:
			blocked["cellar_up"] = true
		if "service" not in manager.quest.opened:
			blocked["service_out"] = true
		if "tower" not in manager.quest.opened and manager.quest.route!="d":
			blocked["t0"] = true
		var path := Scenario.route_between(origin,destination,blocked)
		# Nicht zum Knoten hinter sich zurücklaufen: liegt man schon näher am zweiten Knoten als der
		# erste, wird der erste übersprungen (sonst pendeln Wachen zwischen zwei Knoten hin und her).
		if path.size()>1:
			var first: Vector3 = L.PATROL_NODES[path[0]]
			var second: Vector3 = L.PATROL_NODES[path[1]]
			if actor.position.distance_to(first)<0.7 or actor.position.distance_to(second)<first.distance_to(second):
				path.pop_front()
		data.nav = path
	if data.get("nav",[]).is_empty():
		return Vector3.ZERO
	var target: Vector3 = L.PATROL_NODES[data.nav[0]]
	var progress := actor.walk_to(to_global(target),2.6,delta)
	if actor.position.distance_to(target)<0.48:
		data.nav.pop_front()
	# Festgelaufen (Kante, Kollege, Möbel): seitlich ausweichen und den Knoten überspringen.
	data.stall = float(data.get("stall",0.0))+delta if progress.length()<0.6*delta else 0.0
	if data.stall>0.9:
		data.stall = 0.0
		var ahead := (target-actor.position).slide(Vector3.UP).normalized()
		var side := ahead.cross(Vector3.UP)*(1.0 if posmod(hash(actor.name),2)==0 else -1.0)
		if not actor.test_move(actor.global_transform,side*0.7):
			actor.move_and_collide(side*0.7)
		elif not actor.test_move(actor.global_transform,-side*0.7):
			actor.move_and_collide(-side*0.7)
		if data.nav.size()>1:
			data.nav.pop_front()
		data.nav_next = now+2.0
	return progress


## Schild mit Sichtfenster vor dem Körper. Der Kollisionskörper liegt auf der Schuss-Ebene: Spielerkugeln
## bleiben darin stecken, Polizeischüsse ignorieren ihn (field_site.police_shot).
func _attach_shield(actor: Citizen) -> void:
	var shield := StaticBody3D.new()
	shield.name = "RiotShield"
	shield.collision_layer = 8
	shield.collision_mask = 0
	shield.add_to_group("riot_shield")
	shield.position = Vector3(0.05,1.02,-0.46)
	actor.add_child(shield)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.62,1.30,0.07)
	shape.shape = box
	shield.add_child(shape)
	var plate := P.material("#16181b",0.55,0.32)
	var trim := P.material("#2b2e33",0.5,0.4)
	var window := P.material("#0a0d10",0.9,0.06)
	P.box(shield,Vector3(0.60,1.28,0.045),Vector3.ZERO,plate)
	P.box(shield,Vector3(0.64,0.05,0.06),Vector3(0,0.64,0),trim)
	P.box(shield,Vector3(0.64,0.05,0.06),Vector3(0,-0.64,0),trim)
	for side in [-1.0,1.0]:
		P.box(shield,Vector3(0.04,1.30,0.06),Vector3(side*0.31,0,0),trim)
	P.box(shield,Vector3(0.36,0.16,0.012),Vector3(0,0.40,-0.026),window)
	var label := Label3D.new()
	label.text = "POLIZEI"
	label.font_size = 46
	label.pixel_size = 0.0036
	label.modulate = Color("#e8e8e8")
	label.position = Vector3(0,-0.05,-0.026)
	label.rotation.y = PI
	shield.add_child(label)
	if not multiplayer.is_server():
		shield.collision_layer = 0


func _closest_crew(from: Vector3) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var distance := INF
	for peer in manager.crew:
		var player: CharacterBody3D = manager.world.players.get_node_or_null(str(peer))
		if not player or player.health<=0 or player.noclip or manager.is_downed(peer):
			continue
		var d := from.distance_squared_to(player.global_position)
		if d<distance:
			distance = d
			best = player
	return best


func _assault_move(id: String,data: Dictionary,actor: Citizen,delta: float,now: float) -> Vector3:
	actor.armed = true
	var target := _closest_crew(actor.global_position)
	if target==null:
		actor.response_look = Vector3.INF
		return Vector3.ZERO
	actor.response_look = target.global_position+Vector3.UP*0.9
	if now>=_slots_next:
		_slots_next = now+0.8
		_plan_slots()
	var goal := to_local(target.global_position-Vector3.UP*0.89)
	var stop := 7.5
	var speed := 2.4
	data.healing = false
	if data.role=="swat_medic":
		var patient := _closest_ally(actor.position,actor,true)
		if patient:
			goal = patient.position
			stop = 1.3
			if actor.position.distance_to(goal)<1.9:
				data.healing = true
				actor.response_look = patient.global_position+Vector3.UP*1.0
				if now>=float(data.get("heal_next",0.0)):
					data.heal_next = now+0.7
					patient.health = mini(OVERHEAL,patient.health+12)
					manager.world_sound(&"heist_ratchet",actor.global_position+Vector3.UP,10.0,-20.0,1.8)
		else:
			# Hinter der Feuerlinie bleiben, nicht davor.
			var buddy := _closest_ally(actor.position,actor,false)
			if buddy:
				goal = buddy.position+(buddy.position-goal).normalized()*2.6
				stop = 1.0
	elif _slots.has(id):
		# Eigener Platz in der Feuerlinie um den Spieler (_plan_slots): alle im Halbkreis, mit Abstand,
		# keiner steht einem anderen in der Schusslinie – auch die Schildträger nicht.
		goal = _slots[id]
		stop = 0.45
		if data.role=="swat_shield":
			speed = 2.05
	# Als Trupp vorrücken: Wer den anderen weit voraus ist, geht langsamer.
	speed *= _cohesion(actor,target)
	data.route_goal = to_local(target.global_position-Vector3.UP*0.89) if data.role!="swat_medic" else goal
	return _go_to(data,actor,goal,stop,speed,delta,now)


## Verteilt die SEK-Einheiten jedes Spielers auf Plätze in einem Bogen vor ihm (Seite, von der der
## Trupp kommt). Abstand mindestens 2,2 m, Schildträger an den Enden des Bogens, damit niemand hinter
## einem Schild steht. Plätze, die hinter einer Wand lägen, rücken an die Wand heran (Sichtlinie).
func _plan_slots() -> void:
	_slots.clear()
	var squads := {}
	for id in units:
		var data: Dictionary = units[id]
		var actor: Citizen = data.actor
		if not data.role in ["swat","swat_shield"] or actor.health<=0 or not actor.visible:
			continue
		var target := _closest_crew(actor.global_position)
		if target==null:
			continue
		if not squads.has(target):
			squads[target] = []
		squads[target].append(id)
	var space := get_world_3d().direct_space_state
	for target: CharacterBody3D in squads:
		var members: Array = squads[target]
		var center := to_local(target.global_position-Vector3.UP*0.89)
		var approach := Vector3.ZERO
		for id in members:
			approach += (units[id].actor.position-center)*Vector3(1,0,1)
		approach = approach.normalized() if approach.length()>0.1 else Vector3.BACK
		var base_angle := atan2(approach.x,approach.z)
		# Reihenfolge nach heutigem Winkel um den Spieler, damit sich niemand quer durch den Trupp drängt.
		members.sort_custom(func(a,b):
			var pa: Vector3 = units[a].actor.position-center
			var pb: Vector3 = units[b].actor.position-center
			return wrapf(atan2(pa.x,pa.z)-base_angle,-PI,PI)<wrapf(atan2(pb.x,pb.z)-base_angle,-PI,PI))
		# Schilde an die Ränder, Gewehrschützen in die Mitte.
		var shields := members.filter(func(id): return units[id].role=="swat_shield")
		var rifles := members.filter(func(id): return units[id].role!="swat_shield")
		var order: Array = []
		for i in shields.size():
			if i%2==0:
				order.push_front(shields[i])
			else:
				order.push_back(shields[i])
		var middle := order.size()/2 if shields.size()%2==0 else (order.size()+1)/2
		for rifle in rifles:
			order.insert(middle,rifle)
			middle += 1
		var count := order.size()
		var radius := clampf(5.5+count*0.45,6.0,9.5)
		var spread := minf(deg_to_rad(150.0),2.4*float(count-1)/radius)
		for i in count:
			var angle := base_angle+(0.0 if count==1 else lerpf(-spread*0.5,spread*0.5,float(i)/float(count-1)))
			var slot := center+Vector3(sin(angle),0.0,cos(angle))*radius
			_slots[order[i]] = _reachable_slot(space,center,slot)


## Liegt zwischen Spieler und Platz eine Wand, rückt der Platz bis kurz davor heran.
func _reachable_slot(space: PhysicsDirectSpaceState3D,center: Vector3,slot: Vector3) -> Vector3:
	var eye := to_global(center+Vector3.UP*1.3)
	var query := PhysicsRayQueryParameters3D.create(eye,to_global(slot+Vector3.UP*1.3),1)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var reach := to_local(hit.position)
		var flat := (reach-center)*Vector3(1,0,1)
		slot = center+flat.normalized()*maxf(1.6,flat.length()-0.7)
	return slot


## 1.0, solange der Trupp zusammen ist; 0.55 für den, der den anderen über 5 m voraus ist.
func _cohesion(actor: Citizen,target: CharacterBody3D) -> float:
	var mine := actor.global_position.distance_to(target.global_position)
	var others := 0.0
	var count := 0
	for data in units.values():
		var other: Citizen = data.actor
		if other==actor or not data.role in ASSAULT_ROLES or other.health<=0 or not other.visible:
			continue
		# Nur der eigene Trupp in der Nähe zählt – Nachzügler aus dem nächsten Wagen bremsen niemanden.
		if other.global_position.distance_to(actor.global_position)>18.0:
			continue
		others += other.global_position.distance_to(target.global_position)
		count += 1
	if count==0:
		return 1.0
	return 0.55 if mine<others/count-5.0 and mine>9.0 else 1.0


## Nächster lebender Kollege. wounded: nur wer unter dem Überheil-Maximum liegt (für Sanitäter).
func _closest_ally(from: Vector3,me: Citizen,wounded: bool) -> Citizen:
	var best: Citizen = null
	var distance := 30.0*30.0
	for data in units.values():
		var other: Citizen = data.actor
		if other==me or other.health<=0 or not other.visible or not other.uniform:
			continue
		if wounded and other.health>=OVERHEAL:
			continue
		if not wounded and data.role in ["swat_shield","swat_medic"]:
			continue
		var d := from.distance_squared_to(other.position)
		if d<distance:
			distance = d
			best = other
	return best


func _go_to(data: Dictionary,actor: Citizen,goal: Vector3,stop: float,speed: float,delta: float,now: float) -> Vector3:
	if actor.position.distance_to(goal)<stop:
		data.stuck = 0.0
		return Vector3.ZERO
	var assault: bool = data.get("role","") in ASSAULT_ROLES
	# SEK: Der Weg führt zum Spieler (route_goal), der Platz im Bogen wird erst auf den letzten Metern
	# angesteuert – sonst wechselt der Zielknoten mit jeder Neuverteilung der Plätze.
	var destination := _nearest_node(data.get("route_goal",goal) if assault else goal)
	# SEK: Den gewählten Weg behalten, solange das Ziel gleich bleibt und niemand festhängt – sonst
	# springt die Planung zwischen gleich guten Wegen hin und her und der Trupp pendelt auf der Stelle.
	var keep: bool = assault and not (data.get("nav",[]) as Array).is_empty() and data.get("nav_dest","")==destination and not data.get("force_replan",false)
	if now>=float(data.get("nav_next",0)) and not keep:
		data.nav_next = now+2.0
		data.nav_dest = destination
		data.force_replan = false
		var origin := _nearest_node(actor.position)
		var blocked := {}
		if "cellar" not in manager.quest.opened:
			blocked["cellar_up"] = true
		if "service" not in manager.quest.opened:
			blocked["service_out"] = true
		if "tower" not in manager.quest.opened and manager.quest.route!="d":
			blocked["t0"] = true
		# Wege, die Kollegen schon nehmen, kosten mehr: der Trupp fächert sich auf, wo es Alternativen gibt.
		var penalty := {}
		if assault:
			for other in units.values():
				if is_same(other,data) or not other.get("role","") in ASSAULT_ROLES:
					continue
				var route: Array = other.get("nav",[])
				for i in range(route.size()-1):
					var key := Scenario.edge_key(route[i],route[i+1])
					penalty[key] = float(penalty.get(key,0.0))+5.0
			var avoid: String = data.get("avoid_edge","")
			if not avoid.is_empty() and now<float(data.get("avoid_until",0.0)):
				penalty[avoid] = float(penalty.get(avoid,0.0))+60.0
		var path: Array[String] = []
		if assault:
			path = _route_from_here(actor.position,destination,blocked,penalty)
		else:
			path = Scenario.shortest_route(origin,destination,blocked,penalty)
			# Den Startknoten überspringen, wenn wir schon auf dem Weg zum nächsten sind – sonst läuft die
			# Einheit bei jeder Neuplanung zurück zum Startknoten und pendelt dort (blieb am Tor stehen).
			while path.size()>1:
				var first: Vector3 = L.PATROL_NODES[path[0]]
				var second: Vector3 = L.PATROL_NODES[path[1]]
				if actor.position.distance_to(first)<0.7 or actor.position.distance_to(second)<first.distance_to(second)+0.3:
					path.pop_front()
				else:
					break
		if path.size()<=1 and (not assault or path.is_empty() or _clear_line(actor.position,goal)):
			path = []
		data.nav = path
	var nav: Array = data.get("nav",[])
	# Nah am Ziel und freie Sicht: direkt hingehen statt über den letzten Wegpunkt.
	if assault and not nav.is_empty() and actor.position.distance_to(goal)<12.0 and absf(actor.position.y-goal.y)<0.4 and _clear_line(actor.position,goal):
		nav.clear()
	var target: Vector3 = goal if nav.is_empty() else L.PATROL_NODES[nav[0]]
	var aim := to_global(target)
	if assault:
		aim += _separation(actor)
		# Festgefahren (Möbel, Kollegen): kurz seitlich ausweichen und neu planen, diese Kante meiden.
		if now<float(data.get("side_until",0.0)):
			var forward := (aim-actor.global_position)*Vector3(1,0,1)
			if forward.length()>0.05:
				aim = actor.global_position+forward.normalized().rotated(Vector3.UP,float(data.get("side",1.0))*1.2)*2.0
	var progress := actor.walk_to(aim,speed,delta)
	if assault:
		# Festgefahren heißt: seit 2 s dem aktuellen Wegziel nicht nähergekommen (auch wenn die Einheit
		# an einem Hindernis hin und her rutscht).
		var remaining := actor.position.distance_to(target)
		if not (data.get("track_target",Vector3.INF) as Vector3).is_equal_approx(target):
			data.track_target = target
			data.track_best = remaining
			data.track_since = now
		elif remaining<float(data.track_best)-0.4:
			data.track_best = remaining
			data.track_since = now
		if now-float(data.track_since)>2.0:
			data.track_since = now
			data.track_best = remaining
			data.side = -float(data.get("side",1.0))
			data.side_until = now+0.9
			data.nav_next = now+0.8
			data.force_replan = true
			if nav.size()>=1:
				data.avoid_edge = Scenario.edge_key(_nearest_node(actor.position),nav[0])
				data.avoid_until = now+8.0
	if not nav.is_empty() and actor.position.distance_to(target)<0.48:
		nav.pop_front()
	return progress


## Einstieg ins Wegenetz: der Knoten, von dem aus der Weg zum Ziel insgesamt am kürzesten ist und den
## die Einheit von hier aus gerade erreichen kann (freie Linie). So gibt es kein Hin und Her zwischen
## „nächstem Knoten“ und Abkürzung, und niemand läuft quer über Hindernisse.
func _route_from_here(at: Vector3,destination: String,blocked: Dictionary,penalty: Dictionary) -> Array[String]:
	var cost := Scenario.distances_to(destination,blocked,penalty)
	var ranked: Array = []
	for node in cost:
		var point: Vector3 = L.PATROL_NODES[node]
		# Nur Knoten auf derselben Höhe als Einstieg (Schwellen, Treppen und Rampen über die Kanten).
		if absf(point.y-at.y)>0.4:
			continue
		ranked.append([at.distance_to(point)+float(cost[node]),node])
	ranked.sort_custom(func(a,b): return a[0]<b[0])
	for entry in ranked.slice(0,8):
		var node: String = entry[1]
		if at.distance_to(L.PATROL_NODES[node])<0.7 or _clear_line(at,L.PATROL_NODES[node]):
			return Scenario.shortest_route(node,destination,blocked,penalty)
	return Scenario.shortest_route(_nearest_node(at),destination,blocked,penalty)


## Abstand zu Kollegen halten (weniger als 1,6 m): kleiner Schub weg von ihnen.
func _separation(actor: Citizen) -> Vector3:
	var push := Vector3.ZERO
	for other_data in units.values():
		var other: Citizen = other_data.actor
		if other==actor or other.health<=0 or not other.visible:
			continue
		var offset := (actor.global_position-other.global_position)*Vector3(1,0,1)
		var distance := offset.length()
		if distance>0.01 and distance<1.6:
			push += offset/distance*(1.6-distance)
	return push.limit_length(1.2)


## Freie gerade Strecke? Keine Wand dazwischen und kein Boden, der höher liegt als die Linie
## (Einheiten laufen gerade auf ihr Ziel zu und würden sonst in einen Hügel oder eine Kante laufen).
func _clear_line(from: Vector3,to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(to_global(from+Vector3.UP*0.6),to_global(to+Vector3.UP*0.6),1)
	if not space.intersect_ray(query).is_empty():
		return false
	var steps := clampi(int(from.distance_to(to)/2.5),1,24)
	for i in range(1,steps):
		var point := from.lerp(to,float(i)/float(steps))
		var down := PhysicsRayQueryParameters3D.create(to_global(point+Vector3.UP*1.4),to_global(point-Vector3.UP*0.6),1)
		var ground := space.intersect_ray(down)
		if ground.is_empty() or to_local(ground.position).y>point.y+0.22:
			return false
	return true


func _nearest_node(at: Vector3) -> String:
	var distance := INF
	var name := ""
	for candidate in L.PATROL_NODES:
		var offset: Vector3 = (L.PATROL_NODES[candidate]-at)*Vector3(1.0,2.0,1.0)
		if offset.length_squared()<distance:
			distance = offset.length_squared()
			name = candidate
	return name


func _update_torches() -> void:
	var camera := get_viewport().get_camera_3d()
	var nearby: Array[Dictionary] = []
	for data in units.values():
		var torch: SpotLight3D = data.torch
		if not is_instance_valid(torch):
			continue
		var actor: Citizen = data.actor
		torch.hide()
		if camera and actor.health>0 and actor.visible and (manager.world.clock.night or manager.night_required()):
			var distance := camera.global_position.distance_squared_to(actor.global_position)
			if distance<32.0*32.0:
				nearby.append({"torch":torch,"distance":distance})
	nearby.sort_custom(func(a: Dictionary,b: Dictionary): return a.distance<b.distance)
	for i in mini(4,nearby.size()):
		nearby[i].torch.show()


func _scan(now: float) -> void:
	var space := get_world_3d().direct_space_state
	var spotted := false
	var indicators := {}
	for peer in manager.crew:
		var player: CharacterBody3D = manager.world.players.get_node_or_null(str(peer))
		if not player or player.health<=0 or player.noclip or manager.is_downed(peer):
			continue
		var local := to_local(player.global_position-Vector3.UP*0.89)
		var in_area := L.SITE.has_point(Vector2(player.global_position.x,player.global_position.z))
		if not in_area:
			continue
		for id in cameras:
			var camera: Node3D = cameras[id]
			var key := "%d:%s" % [peer,id]
			var meter: float = awareness.get(key,0.0)
			var eye := camera.to_global(Vector3.FORWARD*0.237)
			var exclude: Array[RID] = [player.get_rid()]
			if _active(id,now) and Vision.sees(eye,-camera.global_basis.z,player.global_position,15.0,space,exclude):
				meter = minf(1.0,meter+0.19/1.28)
				spotted = true
				_suspect_at = local
				if meter>=1.0:
					manager.set_alarm(2)
			else:
				meter = maxf(0,meter-0.09)
			if meter>0.0 and _active(id,now):
				indicators[peer] = indicators.get(peer,[])
				indicators[peer].append({"at":eye,"value":meter,"calling":false,"camera":true})
			awareness[key] = meter
		for id in lasers:
			var laser: Dictionary = lasers[id]
			var a: Vector3 = laser.a
			var b: Vector3 = laser.b
			var path_point := Geometry3D.get_closest_point_to_segment(Vector3(local.x,a.y,local.z),a,b)
			if laser.beam.visible and absf(local.y-a.y)<0.36 and Vector2(local.x-path_point.x,local.z-path_point.z).length_squared()<0.20:
				manager.set_alarm(2)
		for id in plates:
			var at: Vector3 = plates[id].position
			if absf(local.y-at.y)<0.30 and absf(local.x-at.x)<0.39 and absf(local.z-at.z)<0.39:
				manager.set_alarm(2)
		for id in units:
			var data: Dictionary = units[id]
			var actor: Citizen = data.actor
			if not actor.visible or actor.health<=0 or actor.is_injured() or data.role=="clerk":
				continue
			var origin := actor.global_position+Vector3.UP*1.46
			var exclude: Array[RID] = [player.get_rid(),actor.get_rid()]
			var aim := -actor.global_basis.z
			var reach := 18.0
			if actor.armed and manager.alarm_level>=2:
				reach = 23.0
			var torch: SpotLight3D = data.torch
			var beam_hit := false
			if is_instance_valid(torch) and manager.night_required():
				var direction := torch.global_position.direction_to(player.global_position+Vector3.UP*0.15)
				beam_hit = direction.dot(-torch.global_basis.z)>cos(deg_to_rad(torch.spot_angle)) and Vision.sees(torch.global_position,-torch.global_basis.z,player.global_position+Vector3.UP*0.15,torch.spot_range,space,exclude)
			if beam_hit or Vision.sees(origin,aim,player.global_position,reach,space,exclude):
				spotted = true
				_suspect_at = local
				var key := "%d:%s" % [peer,id]
				var meter: float = minf(1.0,float(awareness.get(key,0.0))+0.19/(0.92 if beam_hit else 1.7))
				awareness[key] = meter
				indicators[peer] = indicators.get(peer,[])
				indicators[peer].append({"at":origin,"value":meter,"calling":false,"camera":false})
				if meter>=1.0:
					manager.set_alarm(2)
				if manager.alarm_level>=2 and actor.uniform:
					actor.response_look = player.global_position
					actor.armed = true
					if now>=float(data.shoot):
						var cadence: float = {"swat_medic":2.6,"swat_shield":1.5}.get(data.role,1.0)
						data.shoot = now+(0.79+absf(sin(now+float(id.hash()%11)))*0.60)*cadence
						if data.role!="swat_medic" or not data.get("healing",false):
							manager.world.field_site.queue_police_shot(actor,player.global_position,player,null,28 if data.role=="swat" else 24)
			else:
				var key := "%d:%s" % [peer,id]
				awareness[key] = maxf(0,float(awareness.get(key,0.0))-0.09)
	if spotted:
		_last_seen = now
		if manager.alarm_level==0:
			manager.set_alarm(1)
	elif manager.alarm_level==1 and now-_last_seen>25.0:
		manager.set_alarm(0)
	for peer in manager.crew:
		manager.send_awareness(peer,indicators.get(peer,[]))
	if manager.alarm_level>=2:
		if not is_finite(_alarm_started):
			_alarm_started = now
			# Sobald es klingelt: Verstärkung kommt in Abständen von draußen und stürmt hinein.
			_next_reinforcements = now+REINFORCE_FIRST
		if manager.alarm_level==2 and now-_alarm_started>=90.0:
			manager.set_alarm(3)
		if manager.alarm_level==3 and not is_finite(_locked_since):
			_locked_since = now
			for peer in manager.crew:
				manager.world.crime.alarm(peer,manager.building.global_position)
		if now>=_next_reinforcements:
			_next_reinforcements = now+REINFORCE_EVERY
			var living := 0
			for data in units.values():
				if String(data.actor.name).begins_with("backup_") and data.actor.health>0 and data.actor.visible:
					living += 1
			var wave := mini(REINFORCE_WAVE,REINFORCE_MAX-living)
			var gates := [L.MAIN_GATE,L.SERVICE_GATE]
			for i in wave:
				var gate: Vector2 = gates[posmod(floori(now/REINFORCE_EVERY)+i,gates.size())]
				# Im Hof direkt hinter dem Tor: sie laufen sichtbar über den Hof ins Gebäude.
				var at := L.point(gate+Vector2(-2.2+(i%4)*1.5,-4.7-float(i/4)*1.4))
				var land: Node = manager.world.get_node_or_null("Landscape")
				if land:
					at.y = land._ground_y(at.x,at.z)+0.05
				var id := "backup_%d_%d" % [floori(now),i]
				_spawn(id,to_local(at),"guard",manager.world.clock.day_index(),PI)


func publish_actor(actor: Citizen) -> void:
	if not multiplayer.is_server():
		return
	if actor.health<=0 and actor.visible:
		_make_corpse(actor,actor.knock,actor.fatal_point,actor.wound)
		if not multiplayer.get_peers().is_empty():
			_remote_corpse.rpc(String(actor.name),actor.position,actor.rotation.y,actor.knock,actor.fatal_point,actor.wound)
		_drop_ammo(actor)
		manager.world.bestiary.fallen(actor)
	# Lautlos von hinten erwürgt: Niemand hat etwas gemerkt.
	if manager.phase_is_active() and (actor.wound&128)==0:
		manager.set_alarm(2)


## Leiche mit dem Aussehen der Figur (Uniform, Gesicht, Mütze, SWAT-Ausrüstung) – auf jedem Rechner.
func _make_corpse(actor: Citizen,push: Vector3,point: Vector3,wound := 0) -> void:
	actor.set_meta("corpse_made",true)
	var temporary := not is_instance_valid(actor.get("body"))
	var source: Node3D = actor.corpse_model()
	var corpse := Ragdoll.new()
	equipment.add_child(corpse)
	corpse.add_to_group("heist_corpses")
	corpse.build(actor.global_position,actor.rotation.y,actor._jacket,push,point,source,wound)
	var gore: Node3D = manager.world.gore
	gore.death(point if point.is_finite() else actor.global_position+Vector3.UP*1.1,push,wound,corpse.skin_color,corpse.hair_color)
	if (wound&gore.DRY)==0:
		gore.pool_under(corpse.torso(),randf_range(0.70,1.0))
	if temporary and is_instance_valid(source):
		source.queue_free()
	# Lautlos Erwürgte kann man wegtragen (county_bodies.gd).
	if (wound&gore.DRY)!=0:
		corpse.remove_from_group("heist_corpses")
		manager.world.bodies.adopt("heist_"+String(actor.name),corpse,actor.last_attacker)
	actor.hide()
	var corpses := get_tree().get_nodes_in_group("heist_corpses")
	if corpses.size()>MAX_CORPSES:
		corpses.front().queue_free()


@rpc("authority","call_remote","reliable")
func _remote_corpse(id: String,at: Vector3,yaw: float,push: Vector3,point: Vector3,wound := 0) -> void:
	if not units.has(id):
		return
	var actor: Citizen = units[id].actor
	if actor.has_meta("corpse_made"):
		return
	actor.visible = true
	actor.position = at
	actor.rotation.y = yaw
	actor.health = 0
	_make_corpse(actor,push,point)


## Gefallene Wachen und SWAT lassen Munition fallen: ein Primär-Magazin (passt sich beim Aufheben
## der eigenen Primärwaffe an, also für jeden in der Crew nützlich) und lose Patronen im Kaliber
## der Waffe, mit der der Schütze gerade schießt.
func _drop_ammo(actor: Citizen) -> void:
	var site: Node = manager.world.get("field_site")
	if not site or not site.has_method("spawn_collectible"):
		return
	var at := actor.global_position+Vector3.UP*0.35
	site.spawn_collectible(&"primary_ammo",1,{},at+Vector3(-0.18,0,0.2))
	var killer: Node = manager.world.players.get_node_or_null(str(actor.last_attacker))
	var kind: StringName = Catalog.weapon(actor.duty_weapon).ammo
	if killer and killer.get("gear"):
		var held: StringName = killer.gear.weapon_id
		if held!=&"" and Catalog.WEAPONS.has(held):
			kind = Catalog.weapon(held).ammo
	if Catalog.AMMO.has(kind):
		var amount := maxi(8,roundi(float(Catalog.AMMO[kind][1])*0.5))
		site.spawn_collectible(kind,amount,{},at+Vector3(0.18,0,-0.1))


func _active(id: StringName,now: float) -> bool:
	return now>=float(disabled.get(id,-INF))


func disable(id: StringName,until: float) -> bool:
	if not cameras.has(id) and not lasers.has(id):
		return false
	disabled[id] = until
	return true


func operation_position(id: StringName) -> Vector3:
	if cameras.has(id):
		return cameras[id].global_position
	if lasers.has(id):
		return lasers[id].switch.global_position
	return Vector3.INF


func _actor_state() -> Dictionary:
	var state := {}
	for id in units:
		var unit: Dictionary = units[id]
		var actor: Citizen = unit.actor
		state[id] = [actor.position,actor.rotation.y,actor.health,actor.armed,actor.visible,unit.role,unit.work==-1]
	return state


@rpc("authority","call_remote","unreliable_ordered")
func _actor_frame(state: Dictionary) -> void:
	if deployment.is_empty():
		return
	_shadow_occupants = state
	for id in state:
		if not units.has(id):
			_spawn(id,state[id][0],state[id][5],manager.world.clock.day_index())


func _pose_replicas(delta: float) -> void:
	for id in _shadow_occupants:
		if not units.has(id):
			continue
		var frame: Array = _shadow_occupants[id]
		var actor: Citizen = units[id].actor
		var previous := actor.position
		actor.position = actor.position.lerp(frame[0],1.0-exp(-11.0*delta))
		actor.rotation.y = lerp_angle(actor.rotation.y,frame[1],1.0-exp(-11.0*delta))
		actor.health = frame[2]
		actor.armed = frame[3]
		actor.visible = frame[4]
		if actor.visible:
			actor.pose(delta,actor.position-previous,units[id].activity,false,frame[5]=="clerk" and frame[6])
