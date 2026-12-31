extends Node3D

const BankGuard := preload("res://bank_guard.gd")
const Citizen := preload("res://city_resident.gd")
const Vision := preload("res://county_vision.gd")
const Vehicle := preload("res://citizen_car.gd")
const Property := preload("res://property_profile.gd")
const GarageFleet := preload("res://county_garage_fleet.gd")
const SpawnSpace := preload("res://vehicle_spawn_space.gd")
const Helicopter := preload("res://county_police_helicopter.gd")
const Ragdoll := preload("res://county_ragdoll.gd")
const SimLod := preload("res://sim_lod.gd")
const Catalog := preload("res://weapon_catalog.gd")
const ACTIVITY := {"sleep":"Schläft","bath":"Im Bad","home":"Zu Hause","cook":"Kocht","park":"Spaziert","market":"Kauft ein","errand":"Erledigt Besorgungen","parking":"Unterwegs","work":"Arbeitet","calling":"Ruft die Polizei"}
const MAX_ACTIVE := 38
const MAX_CIVILIAN_TRIPS := 13
const MAX_EMERGENCY_UNITS := 10
const MAX_PENDING_UNITS := 24
## Beamte je Wagen bei einer Fahndung, und so lange dauert es, bis ein ausgeschalteter Wagen ersetzt wird.
const PURSUIT_CREW := 2
## So weit sieht und schießt ein Beamter vom Gitter aus durch den Lüftungsschacht.
const REPLACE_AFTER := 20.0
## Wagen ohne lebende Besatzung bleiben mindestens so lange stehen, und solange ein Spieler in der Nähe ist.
const DESERTED_TIME := 180.0
const DESERTED_LIMIT := 8
const SPAWN_NPCS := ["npc","civilian","armed_civilian","police","stash_guard","armored_guard","shady_dealer","hero","hero_taser","influencer","rich","drunk","granny","thief","prophet","fbi_ghost",
	"blitzer","rammbock","nadel","nebelkraehe","zuendler","knallfrosch","einpeitscher","fallensteller","kettenhund","schattenklinge","schlafwandler","opa_flinte","sammlerin","putzkraft","zocker"]
const MAX_CHEAT_NPCS := 16
## Schüsse ohne Schalldämpfer: Hörweite im Freien, durch Wände, Dauer und Tempo der Flucht.
const PANIC_RANGE := 45.0
const PANIC_THROUGH_WALLS := 21.0
const PANIC_TIME := 45.0
const PANIC_CALL_AFTER := 12.0
## Geflohene verschwinden, sobald sie so weit weg sind, bzw. früher, wenn kein Spieler sie sehen kann.
const VANISH_RANGE := 75.0
const VANISH_HIDDEN := 40.0
const GONE_TIME := 240.0
## Ein abgeschossener Hubschrauber wird erst nach dieser Zeit ersetzt.
const AIR_REPLACEMENT := 75.0
## Festgefahrene Streifen kommen woanders neu auf die Straße (Sekunden; länger, wenn ein Spieler daneben steht).
const STUCK_TIME := 10.0
const STUCK_TIME_NEAR := 18.0
const LEFT_BEHIND_TIME := 25.0
const STUCK_DRIVER := 30.0
const NEAR_STATION := 170.0
## Sekunden, die eine Streife an einer Kreuzung steht.
const PATROL_POST := 16.0
## Weiter weg löst sich eine Streife auf, damit eine neue bei den Spielern fahren kann.
const PATROL_REACH := 330.0
## Unfallwagen werden so lange nicht zur Seite geräumt.
const CRASH_SCENE := 180.0
## So dicht dran zählt als "fast gefunden" und hält den Flucht-Countdown zurück.
const PANIC_SPEED := 4.8
var _cheat_npcs := {}
var _cheat_npc_serial := 0
const DEALER_POLICE_ROLES := ["police","patrol_police","swat","military"]

var world: Node3D
var clock: Node
var city: Node3D
var land: Node3D
var roads
var _homes: Array[Dictionary] = []
var _active := {}
var _destinations := {"park": [], "market": [], "parking": [], "work": [], "police": []}
const PLANS_PER_STEP := 8
var _plan_index := 0
var _steps := 1
var _refresh := 0.0
var _dispatches: Array[Dictionary] = []
var _deserted: Array[Dictionary] = []
var _deserted_look := 0.0
## Schlüssel: Vector2i(Spieler, Platz im Verband)
var _air_units := {}
var _air_ready := {}
var _station_gone := {}
var _pending_units: Array[Dictionary] = []
var _dispatch_sequence := 0
var _next_spawn_check := -1.0
var _incident_cooldown := {}
var _pursuit_seen := {}
var _pursuit_wait := {}
var _siren_source: Vehicle
var _occupancy := {}
var _resident_tick := 0
var _shoulder_jobs := {}
var _shoulder_scan := 0.0
var _reports := {}
var _parking: Array[Dictionary] = []
var _collision_reports := {}
var _patrol_at := 4.0
var _patrol_started := false
var _station_people: Array[Dictionary] = []
var _event_at := 48.0
var _fights: Array[Dictionary] = []
var _actor_states := {}
var newcomers: Node
var _corpse_at := {}
var _mafia_sighting_at := 0.0
var fleet: GarageFleet
var road_traffic: Node3D
var rough: Node3D


func build(host: Node3D, landscape: Node3D, county: Node3D, county_clock: Node) -> void:
	world = host
	land = landscape
	city = county
	clock = county_clock
	roads = land.roads
	for building in city.get_children():
		var kind: String = building.get_meta("kind","")
		if kind in ["market","jeweler","cafe","fuel"]:
			_destinations.market.append(building)
		elif kind=="police":
			_destinations.police.append(building)
		elif kind=="hospital":
			_destinations.hospital = building
		elif kind=="firehouse":
			_destinations.fire = _destinations.get("fire",[])+[building]
		elif kind in ["office","hotel"]:
			_destinations.work.append(building)
		elif String(building.name).begins_with("Parking"):
			_destinations.parking.append(building)
		if building.has_method("parking_slots"):
			_parking.append_array(building.parking_slots())
		if kind=="park":
			_destinations.park.append(building)
	for home in city.residences:
		if home.get_meta("underground_bar",false):
			continue
		var options := {}
		for task in ["park","market","errand","parking","work"]:
			var nearby: Array = _destinations["market" if task=="errand" else task].duplicate()
			if task=="errand" and nearby.size()>1:
				nearby.erase(options.get("market"))
			nearby.sort_custom(func(a,b): return home.global_position.distance_squared_to(a.global_position)<home.global_position.distance_squared_to(b.global_position))
			if not nearby.is_empty():
				options[task] = nearby[posmod(hash([home.profile.seed,task]),mini(nearby.size(),4))]
		_homes.append({"home": home, "destinations": options, "day": -1, "routine": []})
	fleet = GarageFleet.new()
	fleet.name = "GarageFleet"
	add_child(fleet)
	fleet.setup(host,_homes)
	road_traffic = preload("res://county_road_traffic.gd").new()
	road_traffic.name = "RegionalTraffic"
	add_child(road_traffic)
	road_traffic.setup(host,land)
	newcomers = preload("res://county_newcomers.gd").new()
	newcomers.name = "Newcomers"
	add_child(newcomers)
	newcomers.setup(self)
	rough = preload("res://county_rough_drive.gd").new()
	rough.name = "RoughDrive"
	add_child(rough)
	rough.setup(host,city)


func _nearest(options: Array, from: Vector3) -> Node3D:
	var best := INF
	var result: Node3D
	for entry: Node3D in options:
		var distance := entry.global_position.distance_squared_to(from)
		if distance < best:
			best = distance
			result = entry
	return result


func reset_session() -> void:
	for serial in _cheat_npcs.keys():
		_remove_cheat_npc(serial)
	road_traffic.reset()
	_survey = {}
	_shoulder_jobs.clear()
	_set_occupancy({})
	for data: Dictionary in _active.values():
		_remove(data)
	_active.clear()
	for data in _dispatches:
		_free_unit(data)
	_dispatches.clear()
	for data in _deserted:
		_free_unit(data)
	_deserted.clear()
	for unit in _air_units.keys():
		_remove_air(unit)
	_air_ready.clear()
	_station_gone.clear()
	for record in _homes:
		record.erase("gone_until")
	_pending_units.clear()
	_next_spawn_check = -1.0
	_incident_cooldown.clear()
	_pursuit_seen.clear()
	_pursuit_wait.clear()
	_siren_source = null
	_reports.clear()
	_collision_reports.clear()
	_fights.clear()
	_actor_states.clear()
	newcomers.reset_session()
	_corpse_at.clear()
	_mafia_sighting_at = 0.0
	for corpse in get_tree().get_nodes_in_group("county_corpses"):
		corpse.queue_free()
	_patrol_at = 4.0
	_patrol_started = false
	_clear_station_people()
	_event_at = 48.0
	for slot in _parking:
		slot.erase("car")
	fleet.reset_session()
	_refresh = 0.0


func _routine(record: Dictionary, day: int) -> Array:
	if record.day == day:
		return record.routine
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([record.home.profile.seed, day])
	var work := rng.randi_range(472,565)
	var work_end := work+rng.randi_range(55,95)
	var second_shop := rng.randf()<0.45
	var cook_start := work_end+(69 if second_shop else 35)
	var cook_end := cook_start+rng.randi_range(16,26)
	var leisure := maxi(cook_end+20,rng.randi_range(910,990))
	var evening := maxi(leisure+40,rng.randi_range(1035,1110))
	var bath_start := rng.randi_range(396,438)
	var routine := [[0,"sleep"],[bath_start,"bath"],[bath_start+rng.randi_range(8,16),"home"],
		[work,"work" if rng.randf()<0.70 else "park"],
		[work_end,"market"],[cook_start,"cook"],[cook_end,"home"],
		[leisure,"park" if rng.randf()<0.65 else "errand"],
		[evening,"home"],[rng.randi_range(1215,1330),"sleep"]]
	if second_shop:
		routine.append([work_end+31,"errand"])
	if rng.randf() < 0.39:
		var wake := rng.randi_range(25,285)
		routine.append([wake,"bath" if rng.randf()<0.84 else "market"])
		routine.append([wake+rng.randi_range(10,45),"sleep"])
	# Auch mittags und am Abend ist jemand im Park, nicht nur zur Freizeit am Nachmittag.
	var stroll := RandomNumberGenerator.new()
	stroll.seed = hash([record.home.profile.seed,day,"park"])
	if stroll.randf()<0.62:
		var out := cook_end+stroll.randi_range(4,95)
		var back := out+stroll.randi_range(55,130)
		if back<leisure-12:
			routine.append_array([[out,"park"],[back,"home"]])
	if stroll.randf()<0.34:
		var out := evening+stroll.randi_range(12,70)
		routine.append_array([[out,"park"],[mini(1205,out+stroll.randi_range(40,90)),"home"]])
	routine.sort_custom(func(a,b): return a[0] < b[0])
	record.day = day
	record.routine = routine
	return routine


func activity_at(record: Dictionary, minute: float) -> String:
	var routine := _routine(record,floori(minute/1440.0))
	var hour := fposmod(minute,1440.0)
	for index in range(routine.size()-1,-1,-1):
		if hour >= routine[index][0]:
			return routine[index][1]
	return "sleep"


func virtual_activity(record: Dictionary, minute: float) -> Dictionary:
	var routine := _routine(record,floori(minute/1440.0))
	var hour := fposmod(minute,1440.0)
	var slot := 0
	for index in range(routine.size()-1,-1,-1):
		if hour>=routine[index][0]:
			slot = index
			break
	var task: String = routine[slot][1]
	var previous: String = routine[maxi(0,slot-1)][1]
	var home: Node3D = record.home
	var old: Node3D = record.destinations.get(previous)
	var site: Node3D = record.destinations.get(task)
	old = old if is_instance_valid(old) else home
	site = site if is_instance_valid(site) else home
	var from := old.global_position
	var to := site.global_position
	var distance := from.distance_to(to)
	var trip := distance>60.0 and is_instance_valid(home.garage_bay)
	var duration := minf(38.0,distance/(13.0 if trip else 4.5))
	var blend := clampf((hour-float(routine[slot][0]))/maxf(0.01,duration),0.0,1.0)
	var at := from.lerp(to,blend)
	var moving := trip and blend<0.98
	var car_at := at if moving else Vector3.INF
	var car_heading := from.direction_to(to)
	var parked := false
	if not moving and is_instance_valid(home.garage_bay):
		for i in range(slot,0,-1):
			var last: Node3D = record.destinations.get(routine[i-1][1],home)
			var arrived: Node3D = record.destinations.get(routine[i][1],home)
			last = last if is_instance_valid(last) else home
			arrived = arrived if is_instance_valid(arrived) else home
			if last.global_position.distance_squared_to(arrived.global_position)<=60.0*60.0:
				continue
			parked = arrived!=home
			car_at = arrived.global_position if parked else home.garage_bay.global_position
			car_heading = last.global_position.direction_to(arrived.global_position)
			break
	return {"task":task,"site":site,"at":at,"trip":moving,"car_at":car_at,"heading":car_heading,"parked":parked}


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	delta = SimLod.per_frame(self,delta)
	if delta<=0.0:
		return
	# Wie viele 60stel Sekunden dieser Durchlauf nachholt; hält die Taktung ferner Figuren gleich.
	_steps = maxi(1,roundi(delta*60.0))
	_refresh -= delta
	_plan_ahead()
	if not _survey.is_empty():
		if _step_survey(SURVEY_HOMES,1):
			_survey = {}
			_refresh = 0.72
	elif _refresh <= 0.0:
		_begin_survey()
		_stream_station_people()
	var crossing_people := _crossing_people()
	if multiplayer.is_server():
		_clear_unattended_lanes(delta)
	_resident_tick += _steps
	var close_distance := 28.0 if clock.crowded_combat else 53.0
	for data: Dictionary in _active.values():
		var avatar: Citizen = data.avatar
		# Simulationsweite (sim_lod.gd): nah jeder Schritt, mittel jeder 4., weit jeder 12. –
		# gemessen an allen Spielern, nicht nur an der eigenen Kamera.
		if SimLod.held(avatar.global_position):
			continue
		var tier := SimLod.tier(avatar.global_position, close_distance, 130.0)
		var elapsed := float(data.get("update_elapsed",0.0))+delta
		if tier>0 and not is_instance_valid(data.car) and avatar.call_progress<0.0 and avatar.panic_until<0.0:
			data.update_elapsed = elapsed
			if int((_resident_tick+avatar.get_instance_id())%(4 if tier==1 else 12))>=_steps:
				continue
		data.erase("update_elapsed")
		_update_resident(data,elapsed,crossing_people)
	_update_station_people(delta)
	for actor: Citizen in _cheat_npcs.values():
		if actor.health<=0 or SimLod.held(actor.global_position):
			continue
		var model: String = actor.get_meta("cheat_npc")
		if model=="police":
			var rivals: Array = actor.get_meta("mafia_rivals",[])
			if _fight_mafia_rival(actor,rivals,delta) or _update_police_dealer(actor,delta):
				continue
		if model in ["stash_guard","armored_guard","armed_civilian","police"]:
			watch_hostile(actor,model in ["armed_civilian","police"])
		if not world.security.pose_subdued(actor,delta) and not react_with_sidearm(actor,delta) and not flee_gunshot(actor,delta):
			actor.pose(delta,Vector3.ZERO,actor.profile.description,false)
	for data in _dispatches.duplicate():
		# Einsatzwagen fern aller Spieler rechnen seltener (sim_lod.gd); ohne Wagen wie bisher.
		var unit_car: Node3D = data.get("car") if is_instance_valid(data.get("car")) else null
		var unit_delta := delta
		if unit_car:
			if SimLod.held(unit_car.global_position):
				continue
			unit_delta = SimLod.step(unit_car,delta,80.0,200.0,&"_lod_dispatch")
			if unit_delta<=0.0:
				continue
		_update_dispatch(data,unit_delta,crossing_people)
	_tidy_deserted(delta)
	_update_air(delta)
	_update_sirens()
	if multiplayer.is_server():
		_pump_dispatches()
		_scan_mafia_sightings()
		_tick_incidents()
		_drop_side_jobs(delta)


## Tagesplan je Haushalt, über die Bilder zwischen zwei _stream-Läufen verteilt vorausberechnet
## (über 300 Haushalte auf einmal kosten spürbar Zeit). Höchstens knapp eine Sekunde alt.
func _plan_ahead() -> void:
	for step in mini(PLANS_PER_STEP,_homes.size()):
		_plan_index = posmod(_plan_index+1,_homes.size())
		var record: Dictionary = _homes[_plan_index]
		record.planned = virtual_activity(record,clock.minutes)
		record.planned_at = clock.minutes


func _planned_activity(record: Dictionary) -> Dictionary:
	# Nach einem Zeitsprung (/time, Spielstand) oder beim ersten Mal sofort frisch rechnen.
	if not record.has("planned") or absf(clock.minutes-float(record.planned_at))>1.6 or not is_instance_valid(record.planned.site):
		return virtual_activity(record,clock.minutes)
	return record.planned.duplicate()


## Wer gerade wo zu sehen ist: Alle Haushalte in einem Bild durchzugehen und gleich mehrere Leute zu bauen war ein
## Ruckler von über 10 ms. Der Durchgang läuft darum in Stücken über mehrere Bilder, höchstens eine neue Person je Bild.
const SURVEY_HOMES := 48
var _survey := {}


## Alles auf einmal (Sprünge, Tests).
func _stream() -> void:
	_begin_survey()
	while not _step_survey(1000000,1000000):
		pass
	_survey = {}


func _begin_survey() -> void:
	var visitors := PackedVector3Array()
	for player in world.players.get_children():
		visitors.append(world.vents.whereabouts(player))
	_survey = {"at":0,"visitors":visitors,"candidates":[],"projected":{},"occupancy":{},"wanted":{},"next":-1}


## true, wenn der Durchgang fertig ist.
func _step_survey(homes: int, births: int) -> bool:
	var visitors: PackedVector3Array = _survey.visitors
	var candidates: Array = _survey.candidates
	var projected: Dictionary = _survey.projected
	var occupancy: Dictionary = _survey.occupancy
	if int(_survey.next)<0:
		var until := mini(int(_survey.at)+homes,_homes.size())
		_look_at_homes(int(_survey.at),until,visitors,candidates,projected,occupancy)
		_survey.at = until
		if until<_homes.size():
			return false
		_survey.next = 0
	else:
		return _fill_up(candidates,births)
	_share_survey(visitors,projected,occupancy)
	candidates.sort_custom(func(a,b): return a[0]<b[0])
	return homes>=1000000 and _fill_up(candidates,births)


func _look_at_homes(from: int, until: int, visitors: PackedVector3Array, candidates: Array, projected: Dictionary, occupancy: Dictionary) -> void:
	for index in range(from,until):
		var home: Node3D = _homes[index].home
		if home.get_meta("private_property",false):
			continue
		var score := INF
		var resident: Dictionary = _active.get(index,{})
		var timeline := _planned_activity(_homes[index])
		if multiplayer.is_server() and int(_actor_states.get(NodePath("Resident%d" % index),{}).get("health",100))>0:
			var location: Node3D = timeline.site if not timeline.trip and timeline.at.distance_squared_to(timeline.site.global_position)<4.0 else null
			if not resident.is_empty():
				location = resident.location
				if not is_instance_valid(location) or not location.has_method("pursuit_contains") or not location.pursuit_contains(resident.avatar.global_position):
					location = null
			if location!=home:
				_count_visit(occupancy,home,-1)
				if location:
					_count_visit(occupancy,location,1)
		var car_point: Vector3 = timeline.car_at
		var car_near := false
		var position := Vector3.INF
		if not resident.is_empty():
			var vehicle: Variant = resident.get("car")
			position = vehicle.global_position if is_instance_valid(vehicle) else resident.avatar.global_position
		for visitor: Vector3 in visitors:
			score = minf(score,_xy(timeline.at).distance_squared_to(_xy(visitor)))
			if not resident.is_empty():
				score = minf(score,position.distance_squared_to(visitor))
			elif car_point.is_finite():
				car_near = car_near or _xy(visitor).distance_squared_to(_xy(car_point))<140.0*140.0
		var visit: Dictionary = _homes[index].get("newcomer",{})
		if not visit.is_empty():
			# Unterwegs zu einem leeren Haus (county_newcomers.gd): geht allen anderen vor.
			candidates.append([0.0,index,timeline])
			continue
		if car_near and not timeline.trip and not timeline.parked:
			projected[String(home.name)] = home.garage_bay.global_transform
		elif car_near and timeline.trip:
			var record: Dictionary = _homes[index]
			var cell := Vector2i((_xy(car_point)/10.0).floor())
			if record.get("road_cell")!=cell:
				record.road_cell = cell
				record.road_edge = roads.travel.start_edge(_xy(car_point))
			var edge: Dictionary = record.road_edge
			if not edge.is_empty():
				var tangent: Vector2 = edge.direction
				if tangent.dot(_xy(timeline.heading))<0.0:
					tangent = -tangent
				var shoulder: float = maxf(2.65,float(edge.segment.width)-1.12) if timeline.parked else 2.65
				var lane := Vector2(-tangent.y,tangent.x)*shoulder
				var road_point: Vector2 = edge.at+tangent*clampf(tangent.dot(_xy(car_point)-edge.at),-10.0,10.0)
				var pose := Transform3D(Basis(Vector3.UP,atan2(-tangent.x,-tangent.y)),_ground(road_point+lane))
				projected[String(home.name)] = pose
				if timeline.trip:
					timeline.at = pose.origin
		# Wer schon da ist, bleibt bis 200 m und hat Vorrang vor Neuen; neue erscheinen erst unter 150 m.
		if score >= (150.0*150.0 if resident.is_empty() else 200.0*200.0):
			continue
		if not resident.is_empty():
			score *= 0.4
		elif float(_homes[index].get("gone_until",0.0))>clock.seconds():
			continue
		var abandoned: bool = world.crime != null and world.crime.remaining(home)>0.0
		var calling: bool = not resident.is_empty() and resident.avatar.call_progress>=0.0
		if (not abandoned or calling or not resident.is_empty()) and (not resident.is_empty() or int(_actor_states.get(NodePath("Resident%d" % index),{}).get("health",100)) > 0):
			candidates.append([score,index,timeline])


func _share_survey(visitors: PackedVector3Array, projected: Dictionary, occupancy: Dictionary) -> void:
	fleet.update(visitors,_active,projected)
	if multiplayer.is_server() and occupancy!=_occupancy:
		var changes := {}
		for id in occupancy:
			if occupancy[id]!=_occupancy.get(id,0):
				changes[id] = occupancy[id]
		for id in _occupancy:
			if not occupancy.has(id):
				changes[id] = 0
		_change_occupancy(changes)
		for peer in world.motion_targets():
			_change_occupancy.rpc_id(peer,changes)


func _fill_up(candidates: Array, births: int) -> bool:
	var wanted: Dictionary = _survey.wanted
	var active_feet := PackedVector3Array()
	for data: Dictionary in _active.values():
		var resident: Citizen = data.avatar
		if resident.health>0 and not is_instance_valid(resident.seated_car):
			active_feet.append(resident.global_position)
	while int(_survey.next)<candidates.size():
		if wanted.size()>=MAX_ACTIVE-_station_people.size():
			break
		var item: Array = candidates[_survey.next]
		var index: int = item[1]
		if not _active.has(index) and births<=0:
			return false
		_survey.next = int(_survey.next)+1
		if not _active.has(index):
			births -= 1
			var visit: Dictionary = _homes[index].get("newcomer",{})
			var at: Vector3 = visit.from if not visit.is_empty() else _resident_spawn_position(_homes[index],item[2])
			if not _resident_spawn_room(at,active_feet):
				continue
			_spawn(index,item[2] if visit.is_empty() else {"site":visit.site})
			if not visit.is_empty():
				newcomers.walk_in(_active[index])
			var resident: Citizen = _active[index].avatar
			if not is_instance_valid(resident.seated_car):
				active_feet.append(resident.global_position)
		wanted[index] = true
		var data: Dictionary = _active[index]
		var task := activity_at(data.record,clock.minutes)
		if data.task != task and not data.has("arriving"):
			_plan(data,task)
	for index in _active.keys():
		if wanted.has(index):
			continue
		_remove(_active[index])
		_active.erase(index)
	return true


func _stream_station_people() -> void:
	var nearby := false
	for player in world.players.get_children():
		var at: Vector3 = player.global_position
		if absf(at.x)<104 and at.z>-98 and at.z<55 and at.y<27.0:
			nearby = true
			break
	if not nearby or not world.in_game:
		_clear_station_people()
		return
	_station_people = _station_people.filter(func(entry): return is_instance_valid(entry.actor))
	var station: Node3D = land.station
	var transit: Node3D = world.transit
	var train_lines: Array[int] = []
	for index in transit.lines.size():
		if transit.lines[index].has("rail"):
			train_lines.append(index)
	if train_lines.is_empty():
		return
	for i in 8:
		var guest_name := "StationGuest%d" % i
		if get_node_or_null(guest_name) or float(_station_gone.get(guest_name,0.0))>clock.seconds():
			continue
		var actor := Citizen.new()
		actor.name = guest_name
		var path := NodePath(actor.name)
		if int(_actor_states.get(path,{}).get("health",100))<=0:
			actor.free()
			continue
		add_child(actor)
		actor.build({"owner":["Mara Reed","Yusuf Stone","Ella Hayes","Noah Brooks","Lina Jones","Arun Miller","Jo Bell","Jules Hart"][i],
			"description":"Reisender","seed":4400+i},false)
		if i<3:
			actor.global_position = station.waiting_seats[i*2]
			_station_people.append({"actor":actor,"route":PackedVector3Array()})
			continue
		if i>=6:
			var upper: PackedVector3Array = station.upper_route(i==6)
			actor.global_position = upper[0]
			_station_people.append({"actor":actor,"route":upper,"step":1,"upper":true})
			continue
		var use_south := i==5
		actor.global_position = Vector3(40.4,station.LOBBY,27.05) if use_south else Vector3(30.0,station.LOBBY,4.0+1.6*float(i-3))
		var index := train_lines[i-2]
		var line: Dictionary = transit.lines[index]
		var stop: Dictionary = line.stops[0]
		var boarding := Vector3(stop.at.x,stop.height,stop.at.y)
		var route: PackedVector3Array = station.pedestrian_route(stop.platform,actor.global_position,boarding,use_south)
		_station_people.append({"actor":actor,"route":route,"step":0,
			"plan":{"line":index,"board":0,"exit":1}})


func _clear_station_people() -> void:
	for entry in _station_people:
		if not is_instance_valid(entry.actor):
			continue
		if is_instance_valid(entry.actor.seated_car) and entry.has("plan"):
			var line: Dictionary = world.transit.lines[entry.plan.line]
			if line.stop<0:
				continue
			world.transit.release_citizen(entry.actor)
		entry.actor.queue_free()
	_station_people = _station_people.filter(func(entry): return is_instance_valid(entry.actor) and not entry.actor.is_queued_for_deletion())


func _update_station_people(frame_delta: float) -> void:
	for entry in _station_people:
		if not is_instance_valid(entry.actor):
			continue
		var actor: Citizen = entry.actor
		if actor.health<=0 or actor.is_queued_for_deletion():
			continue
		# Wartende am Bahnhof fern aller Spieler rechnen seltener (sim_lod.gd).
		var delta := SimLod.step(actor,frame_delta,60.0,150.0,&"_lod_station")
		if delta<=0.0:
			continue
		if is_instance_valid(actor.seated_car):
			var line: Dictionary = world.transit.lines[entry.plan.line]
			if multiplayer.is_server() and line.stop==entry.plan.exit:
				world.transit.release_citizen(actor)
				actor.queue_free()
			else:
				actor.pose_driver(delta)
			continue
		if actor.call_progress>=0.0 or react_with_sidearm(actor,delta) or flee_gunshot(actor,delta) or investigate(actor,delta):
			continue
		var route: PackedVector3Array = entry.route
		if route.is_empty():
			actor.chair_hip_height = 0.59
			actor.seated_at = actor.global_position
			actor.pose(delta,Vector3.ZERO,"Wartet auf den Zug",false,true)
			continue
		var movement := Vector3.ZERO
		if entry.step<route.size():
			var target := route[int(entry.step)]
			movement = actor.walk_to(target,3.15,delta)
			if actor.global_position.distance_squared_to(target)<0.14*0.14:
				entry.step += 1
		elif entry.get("upper",false):
			route.reverse()
			entry.route = route
			entry.step = 1
		elif multiplayer.is_server():
			world.transit.board_citizen(actor,entry.plan)
		actor.pose(delta,movement,"Zum Bahnsteig" if entry.step<route.size() else "Wartet am Gleis",false)


func _resident_spawn_room(at: Vector3, neighbors: PackedVector3Array) -> bool:
	var nearby := 0
	for other in neighbors:
		if absf(other.y-at.y)<1.50 and _xy(other).distance_squared_to(_xy(at))<5.0*5.0:
			nearby += 1
			if nearby>=4:
				return false
	return true


func _count_visit(occupancy: Dictionary, site: Node3D, change: int) -> void:
	var id := String(site.name)
	var count: int = occupancy.get(id,0)+change
	if count==0:
		occupancy.erase(id)
	else:
		occupancy[id] = count


@rpc("authority","call_remote","reliable")
func _set_occupancy(value: Dictionary) -> void:
	var changes := _occupancy.duplicate()
	for id in changes:
		changes[id] = 0
	changes.merge(value,true)
	_change_occupancy(changes)


@rpc("authority","call_remote","reliable")
func _change_occupancy(changes: Dictionary) -> void:
	for id in changes:
		if int(changes[id])==0:
			_occupancy.erase(id)
		else:
			_occupancy[id] = changes[id]
		var site := city.get_node_or_null(NodePath(id))
		if site and not site.get_meta("private_property",false) and site.get("profile")!=null and (not world.security or not world.security._test_profiles.has(site)):
			if not site.has_meta("unoccupied_difficulty"):
				site.set_meta("unoccupied_difficulty",site.profile.difficulty)
			site.profile.difficulty = clampf(float(site.get_meta("unoccupied_difficulty"))+float(changes[id])*0.5,0.1,10.0)


func _resident_spawn_position(record: Dictionary, scheduled: Dictionary) -> Vector3:
	var site: Node3D = scheduled.get("site",record.home)
	if scheduled.get("trip",false):
		return scheduled.get("at",_inside(record.home))
	if site.get_meta("kind","")=="park":
		return _entrance(site)
	return _inside(site) if site.get("footprint")!=null else site.global_position


func _spawn(index: int, scheduled := {}) -> void:
	var record: Dictionary = _homes[index]
	record.home.ground_room_pinned = true
	record.home.ensure_ground_room()
	var model := Citizen.new()
	model.name = "Resident%d" % index
	add_child(model)
	model.build(newcomers.profile(record))
	var site: Node3D = scheduled.get("site",record.home)
	var at := _resident_spawn_position(record,scheduled)
	model.global_position = at
	var saved: Dictionary = _actor_states.get(NodePath(String(model.name)),{})
	if not saved.is_empty():
		model.health = saved.health
		model.injured_until = saved.get("injured",-1.0)
		if model.is_injured():
			world.execution.watch(model)
	_active[index] = {"record":record,"avatar":model,"task":"","walking":[],"car":null,"parked":null,"location":site,
		"driving":[],"step":0,"crossing":false,"until":0.0,"car_destination":null}
	if scheduled.get("trip",false) and _can_use_car(record.home.parked_car) and record.home.parked_car.global_position.distance_squared_to(at)<8.0*8.0:
		var data: Dictionary = _active[index]
		data.task = scheduled.task
		data.parked = record.home.parked_car
		_depart(data,site,true)
	elif scheduled.get("parked",false) and _can_use_car(record.home.parked_car) and record.home.parked_car.global_position.distance_squared_to(at)<72.0*72.0:
		_active[index].parked = record.home.parked_car


func vacate_home(site: Node3D) -> void:
	for index in _active.keys():
		var resident: Dictionary = _active[index]
		var avatar: Node3D = resident.avatar
		var inside := false
		if is_instance_valid(avatar):
			var local: Vector3 = site.to_local(avatar.global_position)
			var ceiling: float = site.floor_height(site.storeys) + site.STOREY
			inside = local.y >= -0.15 and local.y < ceiling and site.inside_footprint(avatar.global_position,0.0)
		if resident.record.home!=site and not inside:
			continue
		_remove(resident)
		_active.erase(index)
	if is_instance_valid(fleet) and multiplayer.is_server():
		fleet.vacate_home(str(site.name))


func _remove(data: Dictionary) -> void:
	if is_instance_valid(world.transit):
		world.transit.release_citizen(data.avatar)
	_release_car(data)
	data.record.home.ground_room_pinned = false
	data.avatar.queue_free()


func _inside(home: Node3D) -> Vector3:
	return home.to_global(Vector3(0,0.10,home.footprint.y*0.18))


func _entrance(building: Node3D) -> Vector3:
	if building.get_meta("kind","")=="park":
		return building.to_global(Vector3(0,0.08,8.4))
	if not is_instance_valid(building):
		return Vector3.ZERO
	var toward := float(building.footprint.y)*0.5+1.6 if building.get("footprint") != null else 17.0
	return building.to_global(Vector3(0,0.1,toward))


func _xy(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x,land._ground_y(p.x,p.y)+0.085,p.y)


## Liegt der Punkt auf der Fahrbahn?
func _street_at(p: Vector2) -> bool:
	return roads.paved_at(p)


func _pavement(p: Vector2) -> Vector3:
	var location := _ground(p)
	var surface: Color = roads.atlas.get_pixelv(Vector2i(p.round()) + Vector2i.ONE*roads.HALF)
	if surface.r < 0.1 and surface.g > 0.4 and surface.b > 0.9:
		location.y += 0.14
	return location


func _walk(at: Vector3, controlled := false, door: Node3D = null) -> Dictionary:
	return {"p":at,"controlled":controlled,"door":door}


## Ohne festen Typ: Die Tür kann mit ihrem Haus inzwischen abgebaut sein.
func _open_door(door: Variant) -> void:
	if is_instance_valid(door) and not door.opened:
		door.apply(1)


func _plan(data: Dictionary, task: String) -> void:
	var home: Node3D = data.record.home
	var avatar: Node3D = data.avatar
	var building: Node3D = data.record.destinations.get(task)
	var previous: String = data.task
	data.task = task
	if is_instance_valid(data.car) or data.has("transit_trip"):
		data.task = previous
		return
	data.walking = []
	data.erase("idle_center")
	_leave_bench(data)
	data.erase("park_activity")
	data.crossing = false
	data.until = 0.0
	if building == null:
		building = home
	var current: Node3D = data.location
	if current and current.get("footprint") != null:
		var local := current.to_local(avatar.global_position)
		if absf(local.x) < current.footprint.x/2 and absf(local.z) < current.footprint.y/2:
			if current == home and previous in ["sleep","bath"]:
				var room: Node3D = home.ground_room
				var name_value := "bed_entry" if previous == "sleep" else "bath_entry"
				if is_instance_valid(room) and room.has_meta(name_value):
					_room_entry(data,room,room.get_meta(name_value))
				data.walking.append(_walk(_inside(home)))
			if building == current and building.get("ground_height")!=null and building.ground_height>0.0:
				building.ensure_ground_room()
				_append_inside(data,building,building.ground_room)
				return
			data.walking.append(_walk(_entrance(current),false,current.front_door))
	if is_instance_valid(data.parked):
		data.walking.append(_walk(_driver_side(data.parked)))
		data.car_destination = building
		return
	if multiplayer.is_server() and is_instance_valid(world.transit) and current!=building and not data.record.home.is_queued_for_deletion():
		var from := avatar.global_position if data.walking.is_empty() else (data.walking.back().p as Vector3)
		var target := _entrance(building)
		if from.distance_squared_to(target)>145.0*145.0 and int(avatar.profile.seed)%3!=0:
			var plan: Dictionary = world.transit.journey(_xy(from),_xy(target),"",true)
			if not plan.is_empty() and plan.walk<150.0 and plan.last_walk<150.0 and plan.seconds<from.distance_to(target)/1.20+95.0:
				data.transit_trip = {"plan":plan,"target":building,"expires":clock.seconds()+maxf(90.0,float(plan.seconds)+55.0)}
				for step in roads.travel.foot_route(_xy(from),plan.board_at):
					data.walking.append(_walk(_pavement(step.at),step.controlled))
				data.walking.append(_walk(_pavement(plan.board_at)))
				return
	if current == home and _can_use_car(home.parked_car) and _entrance(home).distance_to(_entrance(building)) > 60.0:
		data.walking.append(_walk(_driver_side(home.parked_car)))
		data.car_destination = building
	else:
		_travel(data,building)


func _append_inside(data: Dictionary, home: Node3D, room: Node3D) -> void:
	data.walking.append(_walk(_inside(home)))
	var room_name: String = "bed" if data.task == "sleep" else "bath" if data.task == "bath" else "cook" if data.task == "cook" else ""
	if room_name.is_empty():
		return
	if not room or not room.has_meta(room_name+"_waypoint"):
		return
	_append_station(data,home,room,room_name,_inside(home))


func _append_station(data: Dictionary, home: Node3D, room: Node3D, room_name: String, from: Vector3) -> void:
	var waypoint: Vector3 = room.get_meta(room_name+"_waypoint")
	if home.uses_generated_rooms():
		for step in home.pursuit_route(from,room.to_global(waypoint)):
			data.walking.append(_walk(step.p,false,step.tower.tower_door(step.floor,step.key) if step.has("tower") else step.door))
	else:
		var entry: Vector3 = room.get_meta(room_name+"_entry")
		_room_entry(data,room,entry)
		data.walking.append(_walk(room.to_global(waypoint)))


## Wer schläft, steht nachts ab und zu auf, geht in Küche oder Bad und wieder ins Bett.
func _night_stroll(data: Dictionary) -> void:
	var now: float = clock.seconds()
	var seed_value := int(data.avatar.profile.seed)
	if not data.has("stroll_at"):
		data.stroll_at = now+15.0+float(posmod(seed_value,80))
	if now<float(data.stroll_at):
		return
	data.stroll_at = now+95.0+float(posmod(seed_value,120))
	var home: Node3D = data.location
	if not is_instance_valid(home) or home!=data.record.home or home.get("ground_room")==null:
		return
	var room: Node3D = home.ground_room
	if not room.has_meta("bed_waypoint"):
		return
	var stations := ["cook","bath"].filter(func(station): return room.has_meta(station+"_waypoint"))
	if stations.is_empty():
		return
	data.stroll = int(data.get("stroll",seed_value))+1
	var station: String = stations[posmod(data.stroll,stations.size())]
	var hub := _inside(home)
	if not home.uses_generated_rooms():
		_room_entry(data,room,room.get_meta("bed_entry"))
		data.walking.append(_walk(hub))
	_append_station(data,home,room,station,data.avatar.global_position)
	if not home.uses_generated_rooms():
		_room_entry(data,room,room.get_meta(station+"_entry"))
		data.walking.append(_walk(hub))
	_append_station(data,home,room,"bed",room.to_global(room.get_meta(station+"_waypoint")))
	# Führt der Weg vor die Tür (manche Wohnungen), bleibt er oder sie lieber liegen.
	if data.walking.any(func(step): return not home.inside_footprint(step.p,0.1)):
		data.walking = []
		return
	for step in data.walking:
		step.pace = 1.7


func _room_entry(data: Dictionary, room: Node3D, entry: Vector3) -> void:
	for door in room.get_children():
		if door.get("kind") == "door" and door.position.distance_to(entry) < 0.9:
			data.walking.append(_walk(room.to_global(entry),false,door))
			return
	data.walking.append(_walk(room.to_global(entry)))


func _travel(data: Dictionary, building: Node3D) -> void:
	var avatar: Node3D = data.avatar
	var destination := _entrance(building)
	var from := avatar.global_position as Vector3
	if not data.walking.is_empty():
		from = data.walking.back().p
	for crossing in roads.travel.foot_route(_xy(from),_xy(destination)):
		if _xy(from).distance_to(_xy(destination)) < 16.0:
			break
		data.walking.append(_walk(_pavement(crossing.at),crossing.controlled))
	data.walking.append(_walk(destination,false,building.get("front_door")))
	if building == data.record.home:
		_append_inside(data,building,building.ground_room)
	elif building.get("footprint") != null:
		data.walking.append(_walk(_inside(building)))
	data.location = building


func _update_resident(data: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var avatar: Citizen = data.avatar
	avatar.seated_at = Vector3.INF
	avatar.chair_hip_height = 0.59
	if is_instance_valid(avatar.seated_car) and avatar.seated_car.is_in_group("transit_vehicle"):
		var trip: Dictionary = data.get("transit_trip",{})
		if multiplayer.is_server() and not trip.is_empty():
			var line: Dictionary = world.transit.lines[trip.plan.line]
			if avatar.health<=0 or line.stop==trip.plan.exit and line.dwell>0.95:
				world.transit.release_citizen(avatar)
				data.erase("transit_trip")
				if avatar.health>0:
					_travel(data,trip.target)
				return
		avatar.pose_driver(delta)
		return
	if avatar.health <= 0:
		if is_instance_valid(data.car):
			_exit_driver(data)
		avatar.pose(delta,Vector3.ZERO,"",false)
		return
	if world.security.pose_subdued(avatar,delta):
		return
	if react_with_sidearm(avatar,delta):
		return
	if avatar.call_progress>=0.0:
		avatar.pose(delta,Vector3.ZERO,ACTIVITY.calling,false)
		return
	if avatar.panic_until>0.0 and not is_instance_valid(data.car):
		if flee_gunshot(avatar,delta):
			return
		if avatar.panic_until<0.0:
			_resume_after_panic(data)
	if world.security.repair_device(avatar,delta):
		return
	if is_instance_valid(data.car) and not _traffic_car_live(data.car):
		_release_car(data)
	if is_instance_valid(data.car):
		if data.car.player_owned or data.car.wrecked:
			_exit_driver(data)
			return
		if _drive(data,delta,11.0,pedestrians):
			var target: Node3D = data.car_destination
			_park(data)
			data.car_destination = null
			var parking_garage: Node3D = data.get("parking",{}).get("garage")
			if parking_garage:
				for point: Vector3 in parking_garage.pedestrian_exit(avatar.global_position,int(avatar.profile.seed)):
					data.walking.append(_walk(point))
			_travel(data,target)
			if data.task != activity_at(data.record,clock.minutes):
				_plan(data,activity_at(data.record,clock.minutes))
		elif is_instance_valid(data.car):
			avatar.pose_driver(delta)
			if multiplayer.is_server():
				_watch_progress(data,delta)
		return
	if investigate(avatar,delta):
		return
	var rival := _fight_rival(avatar)
	if is_instance_valid(rival):
		var offset := avatar.global_position.direction_to(rival.global_position)
		var steps := avatar.walk_to(rival.global_position-offset*1.35,2.1,delta) if avatar.global_position.distance_to(rival.global_position) > 1.4 else Vector3.ZERO
		avatar.rotation.y = atan2(-offset.x,-offset.z)
		avatar.pose(delta,steps,"Streitet",false)
		return
	var motion := Vector3.ZERO
	if not data.walking.is_empty():
		var waypoint: Dictionary = data.walking.front()
		if waypoint.controlled and not data.crossing and not clock.walk_signal():
			avatar.pose(delta,motion,ACTIVITY[data.task],false)
			return
		data.crossing = waypoint.controlled
		_open_door(waypoint.door)
		motion = avatar.walk_to(waypoint.p,3.25 if data.crossing else float(waypoint.get("pace",2.65)),delta)
		var obstructed: float = data.get("obstructed",0.0)
		data.obstructed = obstructed+delta if motion.length_squared() < delta*delta*0.20 else 0.0
		if avatar.global_position.distance_to(waypoint.p) < 0.13:
			data.walking.pop_front()
			data.crossing = false
		elif data.obstructed > 1.0 and not data.crossing:
			var heading: Vector3 = (waypoint.p-avatar.global_position).slide(Vector3.UP).normalized()
			var side := heading.cross(Vector3.UP) * (-1.0 if int(avatar.profile.seed)%2 else 1.0)
			var avoid: Vector3 = avatar.global_position + side*0.95
			if not waypoint.get("avoid",false):
				var recovery := _walk(avoid)
				recovery.avoid = true
				data.walking.push_front(recovery)
			else:
				data.walking.pop_front()
				if not data.walking.is_empty():
					data.walking.pop_front()
			data.obstructed = 0.0
	elif data.has("transit_trip"):
		var trip: Dictionary = data.transit_trip
		if clock.seconds()>float(trip.expires):
			data.erase("transit_trip")
			_travel(data,trip.target)
		elif multiplayer.is_server():
			world.transit.board_citizen(avatar,trip.plan)
		if not is_instance_valid(avatar.seated_car):
			avatar.pose(delta,Vector3.ZERO,"Wartet an der Haltestelle",false)
		return
	elif is_instance_valid(data.car_destination):
		_depart(data,data.car_destination)
	elif data.task in ["home","work","cook","market","errand"] and _visit_room_station(data,avatar,delta):
		return
	elif data.task in ["work","cook"] and is_instance_valid(data.location) and data.location.get("ground_room")!=null:
		var room: Node3D = data.location.ground_room
		var station := "study_waypoint" if data.task=="work" else "cook_waypoint"
		if room.has_meta(station):
			var target := room.to_global(room.get_meta(station))
			var seated: bool = data.task=="work" and avatar.global_position.distance_to(target)<0.40
			if seated and get_tree().get_nodes_in_group("county_actor").any(func(worker):
				return worker!=avatar and worker.health>0 and worker.seated_at.distance_squared_to(target)<0.55*0.55):
				avatar.pose(delta,Vector3.ZERO,"Wartet",false)
				return
			if seated:
				avatar.seated_at = target
			if avatar.global_position.distance_to(target)>0.40:
				motion = avatar.walk_to(target,1.8,delta)
			else:
				avatar.rotation.y = room.global_rotation.y
			avatar.pose(delta,motion,ACTIVITY[data.task],false,seated)
			return
	elif data.task=="park" and is_instance_valid(data.location):
		var activity := _park_activity(data,avatar)
		avatar.pose(delta,Vector3.ZERO,activity,false,activity=="Liest auf der Bank")
		return
	elif data.task in ["home","market","errand","work"] and clock.seconds() >= float(data.get("idle_at",0.0)):
		data.idle_at = clock.seconds()+4.0+float(int(avatar.profile.seed)%7)
		var angle := avatar.idle_time*0.52+float(int(avatar.profile.seed)%9)
		var offset := Vector3(cos(angle),0,sin(angle))*1.18
		if not data.has("idle_center"):
			data.idle_center = avatar.global_position
		data.walking.append(_walk(data.idle_center+offset))
	if data.task=="sleep" and data.walking.is_empty():
		_night_stroll(data)
	var resting: bool = data.task == "sleep" and data.walking.is_empty()
	var activity: String = ACTIVITY.calling if data.until>clock.seconds() else data.get("park_activity",{}).get("label",ACTIVITY[data.task]) if data.task=="park" else ACTIVITY[data.task]
	if data.task=="sleep" and not resting and data.has("stroll"):
		activity = "Geht durchs Haus"
	if data.has("arriving"):
		var arriving: String = newcomers.label(data)
		activity = activity if arriving.is_empty() else arriving
	avatar.pose(delta,motion,activity,resting)


func _visit_room_station(data: Dictionary,actor: Citizen,delta: float) -> bool:
	var site := data.location as Node3D
	if not is_instance_valid(site) or not site.uses_generated_rooms() or not site.pursuit_contains(actor.global_position):
		return false
	var schedule: Dictionary = world.security._staff_activity(site,0,int(actor.profile.seed))
	var target: Vector3 = schedule.at
	if not target.is_finite():
		return false
	var seated: bool = schedule.seated and actor.global_position.distance_to(target)<.82
	if seated and get_tree().get_nodes_in_group("county_actor").any(func(worker):
		return worker!=actor and worker.health>0 and worker.seated_at.distance_squared_to(target)<.55*.55):
		target = world.security._staff_spot(site,site.floor_for(actor.global_position),int(actor.profile.seed),schedule.shift)
		seated = false
	var arrived := seated or actor.global_position.distance_to(target)<.57
	if seated:
		actor.seated_at = target
		actor.rotation.y = float(schedule.get("yaw",site.global_rotation.y))
		actor.chair_hip_height = float(schedule.get("hip",0.60))
	var motion := _follow_building_route(actor,target,2.1,delta,clock.seconds()) if not arrived else Vector3.ZERO
	actor.pose(delta,motion,schedule.label if arrived else "Unterwegs",false,seated)
	return true


func _park_activity(data: Dictionary, avatar: Citizen) -> String:
	var now: float = clock.seconds()
	var current: Dictionary = data.get("park_activity",{})
	if current.has("seat"):
		var seat: Node3D = current.seat
		var approach := seat.to_global(Vector3(0,0,-0.95))
		if not current.get("sitting",false):
			if now>current.until or avatar.global_position.distance_to(approach)>0.85:
				_leave_bench(data)
				data.erase("park_activity")
				return "Spaziert"
			current.sitting = true
			current.until = now+10.0
			avatar.global_position = seat.global_position
			avatar.rotation.y = seat.global_rotation.y
		if now<current.until:
			return "Liest auf der Bank"
		_leave_bench(data)
	if not current.is_empty() and now<float(current.until):
		return current.label
	var index: int = data.get("park_visit",0)
	data.park_visit = index+1
	var park: Node3D = data.location
	var mode := posmod(int(avatar.profile.seed)+index,5)
	if mode in [0,1]:
		var pads := [Vector3(-11,0.10,7),Vector3(-11,0.10,-7),Vector3(11,0.10,-7),Vector3(11,0.10,7)]
		var corner := posmod(int(avatar.profile.seed)+index,4)
		for i in 3:
			var point: Vector3 = park.to_global(pads[(corner+i)%4])
			var waypoint := _walk(_walk_surface(point))
			waypoint.pace = 4.7 if mode==0 else 2.1
			data.walking.append(waypoint)
		var label := "Joggt" if mode==0 else "Dreht eine Runde"
		data.park_activity = {"label":label,"until":now+9.0}
		return label
	var hobbies := ["Trinkt Wasser","Dehnt sich","Liest auf der Bank"]
	var label: String = hobbies[mode-2]
	var until := now+8.0+posmod(int(avatar.profile.seed),6)
	if mode==4:
		for seat in park.get_children():
			if not seat.is_in_group("park_seat") or _active.values().any(func(other): return other.get("park_activity",{}).get("seat")==seat):
				continue
			var approach: Vector3 = seat.to_global(Vector3(0,0,-0.95))
			data.walking.append(_walk(_walk_surface(approach)))
			data.park_activity = {"label":"Geht zur Parkbank","until":now+40,"seat":seat}
			return "Geht zur Parkbank"
		label = "Trinkt Wasser"
	data.park_activity = {"label":label,"until":until}
	return label


func _leave_bench(data: Dictionary) -> void:
	var activity: Dictionary = data.get("park_activity",{})
	if activity.get("sitting",false):
		data.avatar.global_position = activity.seat.to_global(Vector3(0,0,-0.95))
		activity.sitting = false


func _depart(data: Dictionary, destination: Node3D, on_road := false) -> void:
	var home: Node3D = data.record.home
	var car: Vehicle = data.parked if is_instance_valid(data.parked) else home.parked_car
	var trips := 0
	for active: Dictionary in _active.values():
		trips += int(is_instance_valid(active.car))
	if trips >= MAX_CIVILIAN_TRIPS or not _can_use_car(car):
		data.car_destination = null
		_travel(data,destination)
		return
	var source := roads.travel.start_edge(_xy(car.global_position)) as Dictionary
	if source.is_empty() or car.global_position.distance_to(_ground(source.at)) > 48.0:
		data.car_destination = null
		_travel(data,destination)
		return
	var parking: Dictionary = _select_parking(car,destination) if destination != home else {}
	if parking.is_empty() and destination != home:
		data.car_destination = null
		_travel(data,destination)
		return
	var exit_points := PackedVector3Array()
	var previous: Dictionary = data.get("parking",{})
	var bay: Vector3 = car._initial_transform.origin
	var driveway: Vector3 = bay + home.global_basis.z * 7.5
	var roadside := previous.is_empty() and is_instance_valid(data.parked) and car.global_position.distance_squared_to(bay)>32.0*32.0
	if on_road or roadside:
		exit_points.append(car.global_position)
	elif previous.is_empty():
		exit_points.append(driveway)
	else:
		if previous.has("exit_route"):
			exit_points = previous.exit_route
		else:
			var approach: PackedVector3Array = previous.route
			for i in range(approach.size()-2,-1,-1):
				exit_points.append(approach[i])
		if previous != parking:
			previous.erase("car")
	if not parking.is_empty():
		parking.car = car
	var arrival: PackedVector3Array = parking.get("route",PackedVector3Array([driveway,bay]))
	var drive: Array[Dictionary] = []
	for point in exit_points:
		drive.append(_garage_waypoint(point) if previous.get("underground",false) else _car_waypoint(point))
	drive.append_array(roads.travel.route(_xy(exit_points[-1]),_xy(arrival[0])))
	if parking.get("underground",false):
		for point in arrival:
			drive.append(_garage_waypoint(point))
	else:
		_append_parking_route(drive,arrival)
	data.parking = parking
	data.parked = null
	data.car = car
	data.car_destination = destination
	data.driving = drive
	data.step = 0
	data.turn = 0
	data.committed = false
	data.blocked = 0.0
	car.traffic_driver = data.avatar
	data.avatar.occupy_vehicle(true,car)


## Bewohner im Auto, der nicht vorankommt (rote Ampel zählt nicht): erst am Hindernis vorbei, nach
## STUCK_DRIVER Sekunden verschwindet er, und sein Wagen steht wieder zu Hause.
func _watch_progress(data: Dictionary, delta: float) -> void:
	var car: Vehicle = data.car
	var at := _xy(car.global_position)
	var waiting: bool = data.step<data.driving.size() and data.driving[data.step].controlled and not clock.cars_may_cross(data.driving[data.step].east) and at.distance_to(data.driving[data.step].at)<2.0
	if not data.has("progress_at") or at.distance_to(data.progress_at)>2.5:
		data.progress_at = at
		data.stuck = 0.0
		data.freed = false
	elif not waiting:
		data.stuck += delta
	if data.stuck>STUCK_DRIVER*0.4 and not data.freed:
		data.freed = true
		var nearest: Node3D
		var gap := 9.0
		for other: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
			if other!=car and other.driver_id==0 and other.global_position.distance_to(car.global_position)<gap:
				gap = other.global_position.distance_to(car.global_position)
				nearest = other
		if nearest:
			_pass_through(world.get_path_to(car),world.get_path_to(nearest))
			if not multiplayer.get_peers().is_empty():
				_pass_through.rpc(world.get_path_to(car),world.get_path_to(nearest))
	elif data.stuck>STUCK_DRIVER:
		var path := get_path_to(data.avatar)
		_give_up_trip(path)
		if not multiplayer.get_peers().is_empty():
			_give_up_trip.rpc(path)


@rpc("authority","call_remote","reliable")
func _give_up_trip(path: NodePath) -> void:
	for data: Dictionary in _active.values():
		if get_path_to(data.avatar)==path and is_instance_valid(data.car):
			var car: Vehicle = data.car
			_vanish(path)
			if _can_use_car(car):
				car.global_transform = car._initial_transform
				car.reset_physics_interpolation()
			return


func _can_use_car(car: Node3D) -> bool:
	return _traffic_car_live(car) and not car.has_meta("county_taxi") and not car.player_owned and not car.wrecked and car.driver_id == 0


func _select_parking(car: Node3D, destination: Node3D) -> Dictionary:
	var best := {}
	var distance := 760.0*760.0
	var vehicles := get_tree().get_nodes_in_group("county_vehicle")
	for slot in _parking:
		if not slot.get("underground",false):
			continue
		if float(slot.get("blocked_until",0.0)) > clock.seconds() or is_instance_valid(slot.get("car")) and slot.car != car:
			continue
		var spot: Vector3 = slot.route[-1]
		var distance_sq := 0.0 if slot.garage==destination else spot.distance_squared_to(destination.global_position)
		if distance_sq >= distance:
			continue
		var blocked := false
		for other in vehicles:
			if other != car and _traffic_car_live(other) and other.global_position.distance_squared_to(spot) < 3.8:
				blocked = true
				break
		if not blocked:
			best = slot
			distance = distance_sq
	if not best.is_empty():
		best.car = car
	return best


func _car_waypoint(at: Vector3) -> Dictionary:
	return {"at":_xy(at),"controlled":false,"east":false,"turn":0,"parking":true}


func _append_parking_route(path: Array[Dictionary], points: PackedVector3Array) -> void:
	for i in points.size():
		var corner := points[i]
		if i==0 or i==points.size()-1:
			path.append(_car_waypoint(corner))
			continue
		var before := points[i-1]
		var after := points[i+1]
		var inset := minf(2.75,minf(corner.distance_to(before),corner.distance_to(after))*0.45)
		var entry := corner.move_toward(before,inset)
		var exit := corner.move_toward(after,inset)
		for step in range(5):
			var t := float(step)*0.25
			path.append(_car_waypoint(entry.lerp(corner,t).lerp(corner.lerp(exit,t),t)))


func _driver_side(car: Node3D) -> Vector3:
	return car.exit_position() - Vector3.UP*0.85


func _response_door(car: Vehicle, seat: int) -> Vector3:
	if car.has_mafia_rails() and seat>0:
		var step := car.mafia_rail_stance(seat)
		return _walk_surface(step+car.global_basis.x*car.mafia_rail_side(seat)*0.45-car.global_basis.y*0.54)
	var location := car.to_local(car.crew_seat_position(seat))
	var width := 2.01 if car.civilian_style=="bigvan" else 1.86 if car.response_model=="swat" else 1.66
	var at := car.to_global(Vector3(signf(location.x)*width,0.06,location.z))
	return _walk_surface(at)


func _walk_surface(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.58,at-Vector3.UP*0.63,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y>0.60 and not hit.collider.is_in_group("county_vehicle"):
		at.y = hit.position.y+0.023
	return at


func _park(data: Dictionary) -> void:
	var car: Vehicle = data.car
	car.blink(0,0)
	car._traffic_end()
	data.parked = car
	data.avatar.global_position = _driver_side(car)
	data.car = null
	data.avatar.occupy_vehicle(false)


func _exit_driver(data: Dictionary) -> void:
	if not is_instance_valid(data.car):
		return
	var car: Vehicle = data.car
	data.avatar.global_position = _driver_side(car)
	car._traffic_end()
	data.car = null
	data.car_destination = null
	data.walking = []
	data.avatar.occupy_vehicle(false)
	data.get("parking",{}).erase("car")
	data.parking = {}


func eject_driver(vehicle: Node3D, peer: int) -> void:
	if vehicle.has_meta("dead_driver"):
		if not road_traffic.release(vehicle,peer):
			road_traffic.pull_out(vehicle)
		return
	for data: Dictionary in _active.values():
		if data.car == vehicle:
			_exit_driver(data)
			data.avatar.ejected = 1.0
			data.avatar.suffer(5,vehicle.global_position,peer,3.8)
			return
	for data in _dispatches:
		if data.car == vehicle and data.arrival < 0.0:
			_disembark(data)
			var driver: Citizen = data.crew.front()
			driver.ejected = 1.0
			driver.suffer(5,vehicle.global_position,peer,3.8)
			return
	if not road_traffic.release(vehicle,peer):
		vehicle.traffic_driver = null


## Nur hinauswerfen, ohne selbst einzusteigen (nur Host). Der Wagen bleibt stehen, wo er ist.
func throw_out(vehicle: Node3D, peer: int) -> void:
	var path := get_path_to(vehicle)
	if not multiplayer.get_peers().is_empty():
		_vacate.rpc(path)
	eject_driver(vehicle,peer)
	_door_slam(path)
	if not multiplayer.get_peers().is_empty():
		_door_slam.rpc(path)


## Beim Mitspieler steigt der Bewohner oder die Streife ebenfalls aus; der Verkehr meldet sich selbst.
@rpc("authority","call_remote","reliable")
func _vacate(path: NodePath) -> void:
	var vehicle := get_node_or_null(path)
	if not vehicle:
		return
	for data: Dictionary in _active.values():
		if data.car==vehicle:
			_exit_driver(data)
			return
	for data in _dispatches:
		if data.car==vehicle and data.arrival<0.0:
			_disembark(data)
			return


@rpc("authority","call_remote","reliable")
func _door_slam(path: NodePath) -> void:
	var vehicle := get_node_or_null(path) as Vehicle
	if vehicle:
		vehicle.set_meta("abandoned",true)
		vehicle._door_time = vehicle.DOOR_TIME
		vehicle._latch.play()


## Vertriebener Fahrer aus dem fließenden Verkehr: steigt aus und läuft weg (nur Host).
func leave_car(at: Vector3, yaw: float, thief: int, look := -1) -> void:
	var driver := _put_beside(at,yaw,look)
	if not driver:
		return
	driver.ejected = 1.0
	if thief>0:
		var paths: Array[NodePath] = [get_path_to(driver)]
		var seen: Array[bool] = [true]
		_panic(paths,seen,at,clock.seconds()+PANIC_TIME,thief)
		if not multiplayer.get_peers().is_empty():
			_panic.rpc(paths,seen,at,clock.seconds()+PANIC_TIME,thief)


## Der Tote aus dem Wagen: eine Leiche wie jede andere, zum Tragen und Verstecken (nur Host).
func leave_corpse(at: Vector3, yaw: float, look: int, wound: int, killer: int) -> void:
	var driver := _put_beside(at,yaw,look)
	if not driver:
		return
	driver.wound = wound | preload("res://county_gore.gd").COLD
	driver.suffer(9999,at+Vector3.UP,killer,0.4)


func _put_beside(at: Vector3, yaw: float, look: int) -> Citizen:
	for serial in _cheat_npcs.keys():
		if _cheat_npcs[serial].health<=0 or _cheat_npcs[serial].has_meta("driver") and _out_of_sight(_cheat_npcs[serial]):
			_remove_cheat_npc(serial)
			if not multiplayer.get_peers().is_empty():
				_remove_cheat_npc.rpc(serial)
	if _cheat_npcs.size()>=MAX_CHEAT_NPCS:
		return null
	_cheat_npc_serial += 1
	var pose := Transform3D(Basis(Vector3.UP,yaw),_ground(_xy(at)))
	_spawn_cheat_npc(_cheat_npc_serial,"civilian",pose,95,look)
	if not multiplayer.get_peers().is_empty():
		_spawn_cheat_npc.rpc(_cheat_npc_serial,"civilian",pose,95,look)
	var driver: Citizen = _cheat_npcs[_cheat_npc_serial]
	driver.set_meta("driver",true)
	return driver


func _release_car(data: Dictionary) -> void:
	for key in ["car","parked"]:
		var car: Vehicle = data.get(key)
		if _can_use_car(car):
			car._traffic_end()
		data[key] = null
	data.get("parking",{}).erase("car")
	data.car_destination = null
	data.avatar.occupy_vehicle(false)


func _crossing_people() -> PackedVector2Array:
	var positions := PackedVector2Array()
	for data: Dictionary in _active.values():
		if data.crossing:
			positions.append(_xy(data.avatar.global_position))
	return positions


func _clear_unattended_lanes(delta: float) -> void:
	_shoulder_scan -= delta
	if _shoulder_scan<=0.0:
		_shoulder_scan = 1.4
		for node in get_tree().get_nodes_in_group("county_vehicle"):
			var car := node as Vehicle
			if not _traffic_car_live(car) or car.get_meta("commuter",false) or car.has_meta("abandoned") or car.has_meta("county_taxi") or car.emergency!="" or car.player_owned or car.wrecked or car.driver_id!=0 or is_instance_valid(car.traffic_driver) or clock.seconds()<float(car.get_meta("crash_until",0.0)):
				continue
			var id := car.get_instance_id()
			var at := _xy(car.global_position)
			if _shoulder_jobs.has(id) or not roads.in_city(at) or absf(car.global_position.y-_ground(at).y)>1.45:
				continue
			var pixel := Vector2i(at.round()) + Vector2i.ONE*int(roads.HALF)
			if roads.atlas.get_pixelv(pixel).r<0.7 or _parking.any(func(slot): return slot.get("car")==car):
				continue
			var property: Node3D = city.nearest_building(car.global_position,115.0)
			if not property:
				continue
			var space := _select_parking(car,property)
			if space.is_empty():
				continue
			var route: Array[Dictionary] = roads.travel.route(at,_xy(space.route[0]))
			for point in space.route:
				route.append(_garage_waypoint(point))
			_shoulder_jobs[id] = {"car":car,"driving":route,"step":0,"committed":false,"blocked":0.0,"parking":space,"car_destination":property}
	for id in _shoulder_jobs.keys():
		var job: Dictionary = _shoulder_jobs[id]
		var car: Vehicle = job.get("car") if is_instance_valid(job.get("car")) else null
		if not _traffic_car_live(car) or car.has_meta("county_taxi") or car.player_owned or car.wrecked or car.driver_id!=0 or is_instance_valid(car.traffic_driver):
			var reserved: Variant = job.parking.get("car")
			if not is_instance_valid(reserved) or reserved.get_instance_id()==id:
				job.parking.erase("car")
			_shoulder_jobs.erase(id)
		elif _drive(job,delta,7.0,PackedVector2Array()):
			car.global_rotation.y = job.parking.yaw
			car._traffic_end()
			_shoulder_jobs.erase(id)



static func response_speed(role: String, chasing: bool) -> float:
	var limit := Vehicle.response_limit(role)
	return limit if chasing else minf(17.0,limit)


static func _traffic_car_live(car: Node) -> bool:
	return is_instance_valid(car) and car.is_inside_tree() and not car.is_queued_for_deletion()


func _drive(data: Dictionary, delta: float, speed: float, pedestrians: PackedVector2Array) -> bool:
	var car: Vehicle = data.get("car") if is_instance_valid(data.get("car")) else null
	if not _traffic_car_live(car):
		return false
	var path: Array = data.driving
	if data.step >= path.size():
		return true
	var location := _xy(car.global_position)
	var urgent: bool = (car.emergency=="police" or data.has("fleeing")) and car.siren_on
	if (urgent or car.emergency=="") and not path[data.step].get("rough",false) and not path[data.step].get("passing",false) and not path[data.step].get("bypass",false):
		var now: float = clock.seconds()
		if now >= float(data.get("check_traffic_at",0.0)):
			# Kein Platz zum Vorbeifahren: später wieder fragen, die Prüfung kostet Physikabfragen.
			data.check_traffic_at = now+(0.25 if _plan_pass(car,path,data.step,location) or urgent else 1.5)
	var waypoint: Dictionary = path[data.step]
	var target: Vector2 = waypoint.at
	var distance := location.distance_to(target)
	var parking: bool = waypoint.get("parking",false) and not data.has("crew")
	if parking and distance<0.44:
		data.step += 1
		data.committed = false
		return false
	var turn: int = waypoint.turn
	if turn == 0 and data.step+1 < path.size():
		turn = path[data.step+1].turn
	car.blink(turn,clock.seconds())
	var lamps: bool = clock.night and not (data.has("crew") and world.lighting.driver_forgets(car))
	if car.headlights_on != lamps:
		car.headlights_on = lamps
		car._refresh_dashboard()
	var stop_for_red: bool = waypoint.controlled and not urgent and not data.committed and not clock.cars_may_cross(waypoint.east)
	if stop_for_red and distance <= 0.45:
		car.speed = 0.0
		return false
	if waypoint.controlled and not stop_for_red and distance < 1.0:
		data.committed = true
	var direction := location.direction_to(target)
	for person in pedestrians:
		if _in_lane(location,direction,person,12.0,2.4):
			car.speed = 0.0
			return false
	for player in world.players.get_children():
		if player.car_pose < 0.03 and absf(player.global_position.y-car.global_position.y) < 2.0 and _in_lane(location,direction,_xy(player.global_position),7.0,1.9):
			car.speed = 0.0
			return false
	var response := data.has("crew")
	var bypass: bool = waypoint.get("bypass",false) or waypoint.get("passing",false)
	if response and not bypass and _wait_for_response_obstacle(data,location,direction,minf(13.0,distance+3.0),delta):
		return false
	if world.transit.vehicle_ahead(car.global_position,direction,3.4+minf(4.0,absf(car.speed)*0.25)):
		car.speed = 0.0
		data.blocked = float(data.get("blocked",0.0))+delta if response else 0.0
		return false
	var near_vehicle := false
	var ignored := instance_from_id(int(car.get_meta("ignores",0))) if car.has_meta("ignores") else null
	for other in get_tree().get_nodes_in_group("county_vehicle"):
		if other==car or other==ignored or not _traffic_car_live(other) or absf(other.global_position.y-car.global_position.y)>1.65:
			continue
		var gap := 5.2+minf(4.0,absf(car.speed)*0.25)
		var other_at := _xy(other.global_position)
		near_vehicle = near_vehicle or location.distance_squared_to(other_at)<9.0*9.0
		if _in_lane(location,direction,other_at,gap,1.75):
			car.speed = 0.0
			if response and _stationary_obstacle(other):
				data.blocked = float(data.get("blocked",0.0))+delta
				_push_aside(data,other,direction)
			else:
				data.blocked = 0.0
			return false
	var limit := minf(speed,3.5) if waypoint.get("parking",false) else minf(speed,8.0) if bypass else speed
	var off_road: bool = waypoint.get("rough",false)
	if off_road:
		# Gelände: langsamer, und vor engen Kurven bremsen.
		var bend := absf(angle_difference(car.rotation.y,atan2(-direction.x,-direction.y)))
		if data.step+1<path.size() and distance<car.speed*0.9:
			bend = maxf(bend,absf(direction.angle_to(target.direction_to(path[data.step+1].at))))
		limit = minf(speed,16.0)*lerpf(1.0,0.30,smoothstep(0.35,1.5,bend))
	if stop_for_red:
		limit = minf(limit, sqrt(2.0 * 8.0 * maxf(0.0, distance - 0.35)))
	var yaw := car.rotation.y
	var wanted_yaw := atan2(-direction.x,-direction.y)
	var reverse := false
	if parking:
		if not waypoint.has("reverse"):
			waypoint.reverse = absf(angle_difference(yaw,wanted_yaw))>deg_to_rad(105)
		reverse = waypoint.reverse
		if reverse:
			wanted_yaw = wrapf(wanted_yaw+PI,-PI,PI)
		yaw = rotate_toward(yaw,wanted_yaw,2.1*delta)
		limit *= clampf(cos(angle_difference(yaw,wanted_yaw)),0.12,1.0)
	else:
		car.slip = 0.0
		if urgent and data.get("chasing",false) and car.speed>8.0:
			wanted_yaw += _drift_lean(path,data.step,direction,distance,car.speed)
			if distance>0.05:
				yaw = lerp_angle(yaw,wanted_yaw,1.0-exp(-5.5*delta))
			car.slip = angle_difference(atan2(-direction.x,-direction.y),yaw)
		elif distance>0.05:
			yaw = lerp_angle(yaw,wanted_yaw,1.0-exp(-4.2*delta))
	car.speed = move_toward(car.speed,limit,delta*8.0)
	var next := location.move_toward(target,car.speed*delta)
	if parking:
		direction = Vector2(-sin(yaw),-cos(yaw))*(-1.0 if reverse else 1.0)
		next = location+direction*minf(car.speed*delta,distance)
	var destination := _traffic_destination(car,next,true)
	if waypoint.has("deck"):
		destination.y = lerpf(car.global_position.y,float(waypoint.deck),clampf(location.distance_to(next)/maxf(0.05,distance),0.0,1.0))
	if near_vehicle:
		var pose := Transform3D(Basis(Vector3.UP,yaw),car.global_position)
		var forecast := KinematicCollision3D.new()
		if car.test_move(pose,destination-car.global_position,forecast,0.001,true):
			var obstacle := forecast.get_collider() as Node
			if obstacle and obstacle.is_in_group("county_vehicle"):
				car.speed = 0.0
				if response and _stationary_obstacle(obstacle):
					data.blocked = float(data.get("blocked",0.0))+delta
					_push_aside(data,obstacle,direction)
				return false
	car.rotation.y = yaw
	if parking:
		var step := destination-car.global_position
		step.y = 0.0
		car._step_over_low_obstacle(step)
		destination.y = maxf(destination.y,car.global_position.y-Vehicle.STEP_HEIGHT*delta*3.0)
	var lost_speed := car.speed
	var hit := _move_traffic_car(car,destination)
	if hit and hit.get_collider() is Citizen and lost_speed >= 1.5:
		if hit.get_collider().hit_by_vehicle(car,Vector3(direction.x,0,direction.y),lost_speed):
			car.speed *= 0.92
			return false
	if hit and hit.get_normal().y < 0.66:
		car.speed = 0.0
		data.blocked = float(data.get("blocked",0.0))+delta
		if off_road and hit.get_collider() is StaticBody3D:
			rough.bumped(location+direction*2.8)
		if hit.get_collider() is Vehicle and not response and hit.get_collider().emergency=="" and lost_speed>3.8:
			car._damage(lost_speed,0.2)
			hit.get_collider()._damage(lost_speed*0.63,0.1)
			traffic_collision(car,hit.get_collider(),lost_speed)
		if data.blocked > 6.0 and waypoint.get("parking",false):
			_retry_parking(data)
	else:
		data.blocked = 0.0
	if not stop_for_red and _xy(car.global_position).distance_to(target) < 0.44:
		data.step += 1
		data.committed = false
	return false


## Verfolger werfen den Wagen in die Kurve: Die Nase zeigt schon hinein, bevor die Straße abbiegt.
static func _drift_lean(path: Array, step: int, direction: Vector2, distance: float, speed: float) -> float:
	var reach := speed*0.9
	var bend := 0.0
	var from: Vector2 = path[step].at
	var way := direction
	for i in range(step+1,mini(path.size(),step+9)):
		if distance>reach:
			break
		var next: Vector2 = from.direction_to(path[i].at)
		if next!=Vector2.ZERO:
			bend += way.angle_to(next)
			way = next
		distance += from.distance_to(path[i].at)
		from = path[i].at
	return -signf(bend)*0.62*smoothstep(0.45,1.3,absf(bend))


# Splice a short passing lane into this car's private route, then resume at the merge point.
# Falsch: Ein Hindernis steht im Weg, aber es gibt gerade keinen Platz.
func _plan_pass(car: Vehicle, path: Array, step: int, origin: Vector2) -> bool:
	var look := step
	while look+1 < path.size() and origin.distance_squared_to(path[look].at)<16.0:
		look += 1
	var forward := origin.direction_to(path[look].at)
	var nearest := 19.0
	var obstacle := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("county_vehicle"):
		if not other is Vehicle or other == car or absf(other.global_position.y-car.global_position.y)>2.0:
			continue
		if car.emergency=="":
			# Auch Zivilisten fahren um leere Autos herum, nicht nur um Streifenwagen. Entfernung zuerst:
			# Das läuft für jedes Auto gegen jedes andere.
			if origin.distance_squared_to(_xy(other.global_position))>370.0 or not _stationary_obstacle(other):
				continue
		elif other.emergency!="" or _stationary_obstacle(other):
			continue
		var point := _xy(other.global_position)
		if _in_lane(origin,forward,point,nearest,2.1):
			obstacle = point
			nearest = forward.dot(point-origin)
	if nearest == 19.0:
		return true
	var join := look
	while join < path.size() and forward.dot(path[join].at-obstacle)<7.0:
		join += 1
	if join == path.size() or origin.distance_to(path[join].at)>42.0:
		return false
	for side: float in [-1.0,1.0]:
		var offset := Vector2(-forward.y,forward.x)*side*4.2
		var entry := obstacle-forward*4.8+offset
		var exit_point := obstacle+forward*5.0+offset
		if not _pass_clear(car,origin,[entry,exit_point,path[join].at]):
			continue
		var traffic_light := {}
		if car.emergency=="":
			for i in range(step,join):
				if path[i].controlled:
					traffic_light = path[i]
					break
		for i in range(join-step):
			path.remove_at(step)
		for point: Vector2 in [exit_point,entry]:
			path.insert(step,{"at":point,"turn":0,"east":traffic_light.get("east",false),"controlled":point==entry and not traffic_light.is_empty(),"passing":true})
		return true
	return false


func _pass_clear(car: Vehicle, start: Vector2, points: Array) -> bool:
	for end: Vector2 in points:
		var direction := start.direction_to(end)
		var across := Vector2(-direction.y,direction.x)*1.1
		var basis := Basis(Vector3.UP,atan2(-direction.x,-direction.y))
		var samples := maxi(1,ceili(start.distance_to(end)/1.8))
		for i in range(1,samples+1):
			var point := start.lerp(end,float(i)/samples)
			for edge: Vector2 in [point-across,point+across]:
				var pixel := Vector2i(edge.round())+Vector2i.ONE*int(roads.HALF)
				if not Rect2i(Vector2i.ZERO,roads.atlas.get_size()).has_point(pixel) or roads.atlas.get_pixelv(pixel).r<0.5:
					return false
			var pose := Transform3D(basis,_ground(point)+Vector3.UP*0.1)
			if not SpawnSpace.clear_at(self,pose,world.players,car):
				return false
		start = end
	return true


func _stationary_obstacle(vehicle: Node3D) -> bool:
	return vehicle.wrecked or (absf(vehicle.speed)<0.40 and vehicle.driver_id==0 and not is_instance_valid(vehicle.traffic_driver))


## Leeres Auto im Weg: Die Streife drückt es zur Seite. Geht das nirgends, fährt sie hindurch, statt
## endlos davor zu rangieren.
func _push_aside(data: Dictionary, obstacle: Node3D, direction: Vector2) -> void:
	if not multiplayer.is_server() or float(data.get("blocked",0.0))<0.45 or not obstacle is CharacterBody3D or not _stationary_obstacle(obstacle):
		return
	var now: float = clock.seconds()
	if now<float(obstacle.get_meta("pushed_until",0.0)):
		return
	obstacle.set_meta("pushed_until",now+1.2)
	var car: Vehicle = data.car
	var right := Vector2(-direction.y,direction.x)
	var lateral := right.dot(_xy(obstacle.global_position)-_xy(car.global_position))
	var first := 1.0 if lateral>=0.0 else -1.0
	for room: float in [2.9,3.8]:
		for side: float in [first,-first]:
			var shift := right*(side*room-lateral)
			var target := _xy(obstacle.global_position)+shift
			var destination := Vector3(target.x,obstacle.global_position.y+_ground(target).y-_ground(_xy(obstacle.global_position)).y,target.y)
			if absf(destination.y-obstacle.global_position.y)<0.9 and not obstacle.test_move(obstacle.global_transform.translated(Vector3.UP*0.25),Vector3(shift.x,0,shift.y)):
				var path := world.get_path_to(obstacle)
				_slide_car(path,destination)
				if not multiplayer.get_peers().is_empty():
					_slide_car.rpc(path,destination)
				return
	var pair := [world.get_path_to(car),world.get_path_to(obstacle)]
	_pass_through(pair[0],pair[1])
	if not multiplayer.get_peers().is_empty():
		_pass_through.rpc(pair[0],pair[1])


@rpc("authority","call_remote","reliable")
func _slide_car(path: NodePath, destination: Vector3) -> void:
	var obstacle := world.get_node_or_null(path) as CharacterBody3D
	if obstacle:
		obstacle.set("_remote_transform",Transform3D(obstacle.global_basis,destination))
		obstacle.create_tween().tween_property(obstacle,"global_position",destination,0.7).set_trans(Tween.TRANS_SINE)


@rpc("authority","call_remote","reliable")
func _pass_through(path: NodePath, blocker: NodePath) -> void:
	var car := world.get_node_or_null(path) as CharacterBody3D
	var obstacle := world.get_node_or_null(blocker) as CharacterBody3D
	if not car or not obstacle:
		return
	car.set_meta("ignores",obstacle.get_instance_id())
	car.add_collision_exception_with(obstacle)
	await get_tree().create_timer(5.0).timeout
	if is_instance_valid(car):
		car.remove_meta("ignores")
		if is_instance_valid(obstacle):
			car.remove_collision_exception_with(obstacle)


func _wait_for_response_obstacle(data: Dictionary, from: Vector2, direction: Vector2, reach: float, delta: float) -> bool:
	var now: float = clock.seconds()
	var car: Vehicle = data.car
	if now>=float(data.get("obstacle_scan",0.0)):
		data.obstacle_scan = now+0.20
		data.obstacle_id = 0
		var closest := reach*reach
		for vehicle in get_tree().get_nodes_in_group("county_vehicle"):
			if vehicle==car or vehicle.get_instance_id()==int(car.get_meta("ignores",0)) or absf(vehicle.global_position.y-car.global_position.y)>1.65 or not _stationary_obstacle(vehicle):
				continue
			var at := _xy(vehicle.global_position)
			var distance := from.distance_squared_to(at)
			if distance<closest and _in_lane(from,direction,at,reach,2.0):
				closest = distance
				data.obstacle_id = vehicle.get_instance_id()
		if int(data.obstacle_id)!=0:
			var obstacle := instance_from_id(data.obstacle_id) as Node3D
			if _bypass_response_obstacle(data,obstacle,direction):
				car.speed = 0.0
				return true
	var id := int(data.get("obstacle_id",0))
	var ahead := instance_from_id(id) as Node3D if id!=0 else null
	if ahead and id!=int(car.get_meta("ignores",0)) and _stationary_obstacle(ahead) and _in_lane(from,direction,_xy(ahead.global_position),5.8,2.0):
		car.speed = 0.0
		data.blocked = float(data.get("blocked",0.0))+delta
		_push_aside(data,ahead,direction)
		return true
	return false


func _bypass_response_obstacle(data: Dictionary, obstacle: Node3D, heading: Vector2) -> bool:
	var car: Vehicle = data.car
	var from := _xy(car.global_position)
	var blocked := _xy(obstacle.global_position)
	var road: Dictionary = roads.travel.start_edge(blocked)
	if road.is_empty() or road.at.distance_to(blocked)>float(road.segment.width)+0.4:
		return false
	var forward: Vector2 = road.direction
	if forward.dot(heading)<0.0:
		forward = -forward
	if forward.dot(blocked-from)<4.0:
		return false
	var right := Vector2(-forward.y,forward.x)
	var lane_offset := float(road.segment.width)-1.12
	var center: Vector2 = road.at
	var original_lane := clampf(right.dot(from-center),-lane_offset,lane_offset)
	var old_route: Array = data.driving
	for offset in [lane_offset,-lane_offset,0.0]:
		var side := center+right*float(offset)
		if absf(right.dot(side-blocked))<2.10:
			continue
		var leave := side+forward*7.0
		var points: Array[Vector2] = [side-forward*5.2,leave,center+right*original_lane+forward*12.0]
		if not _response_path_clear(car,from,points):
			continue
		var bypass_route: Array[Dictionary] = []
		for point in points:
			bypass_route.append({"at":point,"controlled":false,"east":false,"turn":0,"bypass":true})
		var next_step: int = data.step
		while next_step<old_route.size()-1 and forward.dot(old_route[next_step].at-blocked)<12.0 and not old_route[next_step].controlled:
			next_step += 1
		bypass_route.append_array(old_route.slice(next_step))
		data.driving = bypass_route
		data.step = 0
		data.committed = false
		data.blocked = 0.0
		return true
	return false


func _response_path_clear(car: Vehicle, start: Vector2, points: Array[Vector2]) -> bool:
	var at := car.global_position
	var position := start
	for step in points:
		var heading := position.direction_to(step)
		var destination := _traffic_destination(car,step)
		var pose := Transform3D(Basis(Vector3.UP,atan2(-heading.x,-heading.y)),at)
		if pose.origin.distance_squared_to(destination)>0.09 and car.test_move(pose,destination-at,null,0.022):
			return false
		at = destination
		position = step
	return true


func _traffic_destination(car: Vehicle, next: Vector2, align := false) -> Vector3:
	var destination := _ground(next)
	var nearby := _xy(car.global_position).distance_squared_to(next)<4.0
	var ray_start := destination
	if nearby:
		ray_start.y = maxf(ray_start.y,car.global_position.y)
	var ground_ray := PhysicsRayQueryParameters3D.create(ray_start+Vector3.UP*0.65,destination-Vector3.UP*0.25,1)
	ground_ray.exclude = [car.get_rid()]
	var ground := car.get_world_3d().direct_space_state.intersect_ray(ground_ray)
	if not ground.is_empty() and ground.normal.y > 0.55 and not ground.collider.is_in_group("county_vehicle"):
		destination.y = float(ground.position.y) + 0.075
		if align:
			var surface: Vector3 = ground.normal
			var up := car.global_basis.y.lerp(surface,0.22).normalized()
			car.global_basis = Basis.looking_at(-car.global_basis.z.slide(up).normalized(),up)
	return destination


func _move_traffic_car(car: Vehicle, destination: Vector3) -> KinematicCollision3D:
	var hit := car.move_and_collide(destination-car.global_position)
	if hit and hit.get_normal().y<0.66:
		var remaining := (destination-car.global_position).slide(Vector3.UP)
		var before := car.global_position.y
		car._step_over_low_obstacle(remaining)
		if car.global_position.y>before:
			hit = car.move_and_collide(remaining)
	if hit and hit.get_normal().y>=0.66:
		var along_surface := hit.get_remainder().slide(hit.get_normal())
		if along_surface.length_squared()>0.000001:
			hit = car.move_and_collide(along_surface)
	return hit


func _retry_parking(data: Dictionary) -> void:
	var previous: Dictionary = data.get("parking",{})
	if previous.is_empty():
		return
	previous.blocked_until = clock.seconds()+28.0
	previous.erase("car")
	var car: Vehicle = data.car
	var parking := _select_parking(car,data.car_destination)
	if parking.is_empty():
		previous.car = car
		data.blocked = 0.0
		return
	var escape := car.global_position+car.global_basis.z*3.1
	var next: Array[Dictionary] = []
	if previous.get("underground",false) and previous.garage.parking_contains(car.global_position):
		for point in previous.garage.parking_route(car.global_position,escape):
			next.append(_garage_waypoint(point))
		if not next.is_empty():
			escape = Vector3(next.back().at.x,0.09,next.back().at.y)
	else:
		next.append(_car_waypoint(escape))
	next.append_array(roads.travel.route(_xy(escape),_xy(parking.route[0])))
	if parking.get("underground",false):
		for point in parking.route:
			next.append(_garage_waypoint(point))
	else:
		_append_parking_route(next,parking.route)
	data.parking = parking
	data.driving = next
	data.step = 0
	data.blocked = 0.0
	data.committed = false


func _in_lane(from: Vector2, forward: Vector2, point: Vector2, length: float, half_width: float) -> bool:
	var difference := point-from
	var ahead := forward.dot(difference)
	return ahead > 0 and ahead < length and absf(forward.cross(difference)) < half_width


@rpc("authority","call_remote","reliable")
func _receive_civilian_defense(path: NodePath, peer: int, until: float) -> void:
	var actor := get_node_or_null(path) as Citizen
	if actor:
		actor.defense_peer = peer
		actor.defense_until = until
		actor.defense_last_seen = Vector3.INF
		actor.call_progress = -1.0
		actor.next_response_action = clock.seconds()+(0.0 if actor.has_meta("stash_guard") else 0.12)
		if actor.civilian_sidearm!=&"":
			actor.duty_weapon = actor.civilian_sidearm


func vision_alert(body: Node3D, peer: int, at: Vector3, attacked := false) -> void:
	if not multiplayer.is_server():
		return
	var actor := body as Citizen
	if actor and world.security.is_subdued(actor):
		return
	if actor==null or actor.uniform:
		world.crime.evidence(peer,at,actor,true)
	elif actor.civilian_sidearm==&"":
		world.crime.evidence(peer,at,actor,false,attacked)
	elif actor.defense_peer!=peer:
		var path := get_path_to(actor)
		var until: float = clock.seconds()+13.0
		_receive_civilian_defense(path,peer,until)
		if not multiplayer.get_peers().is_empty():
			_receive_civilian_defense.rpc(path,peer,until)


func investigate(actor: Citizen, delta: float) -> bool:
	var now: float = clock.seconds()
	if actor.health<=0 or actor.call_progress>=0.0 or actor.impact_left>0.0 or actor.heard_until<=now:
		return false
	var movement := Vector3.ZERO
	if actor.search_started<0.0:
		if actor.global_position.distance_to(actor.heard_at)>1.15:
			movement = _follow_building_route(actor,actor.heard_at,1.97,delta,now)
		else:
			actor.search_started = now
			actor.heard_until = now+10.5
	else:
		var elapsed := now-actor.search_started
		var heading := floorf(elapsed*0.48)*PI*0.62+actor.avoidance_side
		var side := Vector3(sin(heading),0,cos(heading))
		var probe := actor.heard_at+side*1.35
		movement = actor.walk_to(probe,1.15,delta)
		var facing := (probe-actor.global_position).slide(Vector3.UP)
		if facing.length_squared()<0.24:
			facing = side.rotated(Vector3.UP,sin(elapsed*3.0)*0.7)
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-facing.x,-facing.z),minf(delta*6.0,1.0))
	actor.pose(delta,movement,actor.search_origin,false)
	return true


## Lauter Schuss (nur Host): Unbewaffnete Zivilisten in Hörweite laufen vor dem Schützen weg.
func gunshot(at: Vector3, peer: int) -> void:
	if multiplayer.is_server():
		world.characters.shooting(at)
	if not multiplayer.is_server() or not world.crime.masked(peer) or world.gangs.war_zone(at,peer):
		return
	road_traffic.scare(at)
	scream(at,peer,PANIC_RANGE)


## Alle in der Nähe, die es sehen oder hören, rennen weg.
func scream(at: Vector3, peer: int, reach: float) -> void:
	var now: float = clock.seconds()
	var space := get_world_3d().direct_space_state
	var paths: Array[NodePath] = []
	var witnesses: Array[bool] = []
	for body in get_tree().get_nodes_in_group("county_actor"):
		var actor := body as Citizen
		if not actor or not _can_panic(actor) or actor.panic_until-now>PANIC_TIME-1.5:
			continue
		var ears := actor.global_position+Vector3.UP*1.35
		var distance := ears.distance_to(at)
		# Influencer halten es für Dreharbeiten, bis sie direkt danebenstehen (county_characters.gd).
		if actor.has_meta("extra") and world.extras.all.get(actor.get_meta("extra"),{}).get("kind",&"")==&"influencer":
			continue
		var height := absf(ears.y-at.y)
		if distance>reach or height>5.0:
			continue
		var open := space.intersect_ray(PhysicsRayQueryParameters3D.create(ears,at,1)).is_empty()
		if not open and (distance>PANIC_THROUGH_WALLS or height>1.65):
			continue
		paths.append(get_path_to(actor))
		witnesses.append(open)
	if paths.is_empty():
		return
	_panic(paths,witnesses,at,now+PANIC_TIME,peer)
	if not multiplayer.get_peers().is_empty():
		_panic.rpc(paths,witnesses,at,now+PANIC_TIME,peer)


func _can_panic(actor: Citizen) -> bool:
	return actor.health>0 and not actor.uniform and actor.response_uniform=="" and actor.civilian_sidearm==&"" \
		and not actor is BankGuard and actor.reports_to_police() and not actor.has_meta("cashier") and not actor.has_meta("airbase_post") \
		and not is_instance_valid(actor.seated_car) and actor.call_progress<0.0 and not world.security.is_subdued(actor)


@rpc("authority","call_remote","reliable")
func _panic(paths: Array[NodePath], witnesses: Array[bool], at: Vector3, until: float, peer: int) -> void:
	for i in paths.size():
		var actor := get_node_or_null(paths[i]) as Citizen
		if not actor:
			continue
		if actor.panic_until<0.0:
			actor.panic_saw = false
			actor.panic_since = clock.seconds()
			actor.panic_leaving = false
			actor.panic_trapped = false
			actor.panic_check = 0.0
			actor.panic_goal = Vector3.INF
			actor.panic_cower = 0.0
			actor.navigation.clear()
			actor.nav_blocked = 0.0
		actor.panic_until = until
		actor.panic_at = at
		actor.panic_peer = peer
		actor.panic_saw = actor.panic_saw or witnesses[i]
		actor.heard_until = -1.0
		actor.resting = false


## true, solange die Figur vor einem Schuss flieht. Wer den Schützen gesehen hat, ruft danach die Polizei.
func flee_gunshot(actor: Citizen, delta: float) -> bool:
	if actor.panic_until<0.0:
		return false
	var now: float = clock.seconds()
	if now>=actor.panic_until or actor.health<=0:
		actor.panic_until = -1.0
		actor.navigation.clear()
		actor.nav_blocked = 0.0
		return false
	if actor.impact_left>0.0 or actor.call_progress>=0.0:
		return false
	if multiplayer.is_server():
		if actor.panic_saw and now-actor.panic_since>PANIC_CALL_AFTER:
			actor.panic_saw = false
			if world.crime.wanted(actor.panic_peer)==0:
				world.crime.evidence(actor.panic_peer,actor.panic_at,actor)
				return false
		if now>=actor.panic_check:
			actor.panic_check = now+0.5
			if _out_of_sight(actor):
				var path := get_path_to(actor)
				_vanish(path)
				if not multiplayer.get_peers().is_empty():
					_vanish.rpc(path)
				return true
	var shooter := world.players.get_node_or_null(str(actor.panic_peer)) as Node3D
	var danger: Vector3 = shooter.global_position if shooter else actor.panic_at
	var at := actor.global_position
	var site := _pursuit_building(at)
	var indoors: bool = site!=null and site.pursuit_contains(at)
	if actor.panic_leaving and (not indoors or actor.nav_blocked>1.1):
		# Draußen angekommen, oder der Weg hinaus ist versperrt: dann drinnen Abstand suchen.
		actor.panic_trapped = indoors
		actor.panic_leaving = false
		actor.panic_goal = Vector3.INF
	if now>=actor.panic_cower and not actor.panic_leaving and (not actor.panic_goal.is_finite() or _xy(at).distance_to(_xy(actor.panic_goal))<1.2 or actor.nav_blocked>0.45):
		actor.panic_goal = Vector3.INF
		if indoors and not actor.panic_trapped:
			actor.panic_goal = _panic_exit(actor,site,danger)
			actor.panic_leaving = actor.panic_goal.is_finite()
		if not actor.panic_goal.is_finite():
			actor.panic_goal = _panic_goal(actor,danger,indoors)
			# Nach dem Ausweichen den Ausgang wieder versuchen.
			actor.panic_trapped = false
		actor.navigation.clear()
		actor.nav_blocked = 0.0
		if not actor.panic_goal.is_finite():
			actor.panic_cower = now+1.5
	if now<actor.panic_cower:
		# Kein Fluchtweg: in Deckung kauern.
		actor.pose(delta,Vector3.ZERO,"Flieht vor Schüssen",false,true)
		return true
	var motion := Vector3.ZERO
	if indoors and not actor.panic_leaving:
		motion = actor.walk_to(Vector3(actor.panic_goal.x,at.y,actor.panic_goal.z),PANIC_SPEED,delta)
		actor.nav_blocked = actor.nav_blocked+delta if motion.length()<PANIC_SPEED*delta*0.25 else 0.0
	else:
		motion = _follow_building_route(actor,actor.panic_goal,PANIC_SPEED,delta,now)
	actor.pose(delta,motion,"Flieht vor Schüssen",false)
	return true


## Weg aus dem Gebäude, außer der Schütze steht an der Tür oder dazwischen.
func _panic_exit(actor: Citizen, site: Node3D, danger: Vector3) -> Vector3:
	var door := _entrance(site)
	var same_floor := absf(danger.y-actor.global_position.y)<2.4
	if _xy(danger).distance_to(_xy(door))<4.5 and absf(danger.y-door.y)<2.6:
		return Vector3.INF
	if same_floor and absf(door.y-actor.global_position.y)<1.6:
		var near := Geometry2D.get_closest_point_to_segment(_xy(danger),_xy(actor.global_position),_xy(door))
		if near.distance_to(_xy(danger))<2.4:
			return Vector3.INF
	return _ground(_xy(door+site.global_basis.z*5.0))


func _out_of_sight(actor: Citizen) -> bool:
	var chest := actor.global_position+Vector3.UP*1.1
	var space := get_world_3d().direct_space_state
	for player in world.players.get_children():
		var eye: Vector3 = player.tracer_eye_origin()
		var distance := eye.distance_to(chest)
		if distance>VANISH_RANGE:
			continue
		if distance<VANISH_HIDDEN or space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,chest,1)).is_empty():
			return false
	return true


## Geflohene Zivilisten aus der Welt nehmen; sie kommen erst nach GONE_TIME zurück.
@rpc("authority","call_remote","reliable")
func _vanish(path: NodePath) -> void:
	var actor := get_node_or_null(path) as Citizen
	if not actor:
		return
	var id := String(actor.name)
	for index in _active.keys():
		if _active[index].avatar==actor:
			_active[index].record.gone_until = clock.seconds()+GONE_TIME
			_remove(_active[index])
			_active.erase(index)
			return
	for serial in _cheat_npcs.keys():
		if _cheat_npcs[serial]==actor:
			_remove_cheat_npc(serial)
			return
	if world.security.staff_vanished(id):
		return
	_station_people = _station_people.filter(func(entry): return entry.actor!=actor)
	_station_gone[id] = clock.seconds()+GONE_TIME
	actor.queue_free()


func _panic_goal(actor: Citizen, danger: Vector3, indoors: bool) -> Vector3:
	var from := actor.global_position+Vector3.UP*0.9
	var away := (from-danger).slide(Vector3.UP).normalized()
	if away.is_zero_approx():
		away = actor.global_basis.z
	var space := get_world_3d().direct_space_state
	var best := 0.0
	var goal := Vector3.INF
	for angle: float in [0.0,0.5,-0.5,1.0,-1.0,1.5,-1.5]:
		var heading := away.rotated(Vector3.UP,angle*actor.avoidance_side)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+heading*18.0,1,[actor.get_rid()]))
		var free := 18.0 if hit.is_empty() else from.distance_to(hit.position)-0.6
		var score := free*(1.0-absf(angle)*0.22)
		if free>1.8 and score>best:
			best = score
			goal = actor.global_position+heading*free
	if goal.is_finite() and not indoors:
		goal.y = _ground(_xy(goal)).y
	return goal


func _resume_after_panic(data: Dictionary) -> void:
	data.walking = []
	data.crossing = false
	data.obstructed = 0.0
	if data.has("transit_trip"):
		var target: Node3D = data.transit_trip.target
		data.erase("transit_trip")
		_travel(data,target)
	else:
		_plan(data,data.task)


func cheat_spawn_npc(peer: int, model: String) -> String:
	if not multiplayer.is_server() or not model in SPAWN_NPCS:
		return "Unbekannter NPC."
	if model=="shady_dealer":
		return world.market.cheat_spawn_dealer(peer)
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03:
		return "Zum Spawnen außerhalb eines Fahrzeugs stehen."
	for serial in _cheat_npcs.keys():
		if _cheat_npcs[serial].health<=0:
			_remove_cheat_npc(serial)
			if not multiplayer.get_peers().is_empty():
				_remove_cheat_npc.rpc(serial)
	if _cheat_npcs.size()>=MAX_CHEAT_NPCS:
		return "Alle NPC-Plätze sind belegt."
	var pose := _cheat_npc_pose(player)
	if not pose.origin.is_finite():
		return "Kein freier Platz für den NPC."
	if model=="hero_taser" or world.characters.KINDS.has(StringName(model)):
		world.characters.place(&"hero" if model=="hero_taser" else StringName(model),pose.origin,{"taser":model=="hero_taser"} if model.begins_with("hero") else {})
		return "%s gespawnt." % model
	if world.villains.KINDS.has(StringName(model)):
		world.villains.place(StringName(model),pose.origin,peer).data.angry = true
		return "%s gespawnt und greift an." % world.villains.KINDS[StringName(model)].name
	if world.guests.KINDS.has(StringName(model)):
		world.guests.place(StringName(model),pose.origin,world.city.nearest_building(pose.origin,0.5))
		return "%s gespawnt." % world.guests.KINDS[StringName(model)].name
	if model=="fbi_ghost":
		world.fbi.spawn(pose.origin,player)
		return "Der Schatten ist da. Ohne Stern verschwindet er wieder."
	_cheat_npc_serial += 1
	_spawn_cheat_npc(_cheat_npc_serial,model,pose,100)
	if not multiplayer.get_peers().is_empty():
		_spawn_cheat_npc.rpc(_cheat_npc_serial,model,pose,100)
	return "%s gespawnt." % model


func _cheat_npc_pose(player: CharacterBody3D) -> Transform3D:
	var forward: Vector3 = player.view_direction().slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		forward = -player.global_basis.z
	var right := forward.cross(Vector3.UP)
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.height = 1.68
	shape.radius = 0.30
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = shape
	clearance.collision_mask = 1|Citizen.ACTOR_LAYER|player.collision_layer
	for offset: Vector2 in [Vector2(0,3.3),Vector2(-1.5,3.1),Vector2(1.5,3.1),Vector2(0,5.0)]:
		var at: Vector3 = player.collider.global_position+forward*offset.y+right*offset.x
		var probe := PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*3.0,1,[player.get_rid()])
		var floor_hit := space.intersect_ray(probe)
		if floor_hit.is_empty() or floor_hit.normal.y<0.7:
			continue
		clearance.transform = Transform3D(Basis.IDENTITY,floor_hit.position+Vector3.UP*0.89)
		if not space.intersect_shape(clearance,1).is_empty():
			continue
		var toward: Vector3 = (player.global_position-floor_hit.position).slide(Vector3.UP).normalized()
		return Transform3D(Basis.looking_at(toward),floor_hit.position+Vector3.UP*0.04)
	return Transform3D(Basis.IDENTITY,Vector3.INF)


@rpc("authority","call_remote","reliable")
func _spawn_cheat_npc(serial: int, model: String, pose: Transform3D, health: int, look := -1) -> void:
	if _cheat_npcs.has(serial):
		return
	var actor := Citizen.new()
	actor.name = "CheatNPC_%d" % serial
	add_child(actor)
	var identity := Property.make(serial+7341,"house")
	identity.description = "Zivilist"
	identity.sidearm = &""
	if look>=0:
		identity.appearance = road_traffic.driver_looks(look)
		identity.uniform_color = road_traffic.driver_color(look)
	if model in ["stash_guard","armored_guard"]:
		identity.description = "Wachposten"
		identity.sidearm = &"light_carbine" if model=="armored_guard" else &"pistol"
		actor.set_meta("stash_guard",true)
		if model=="armored_guard":
			identity.uniform = "swat"
			actor.set_meta("armor",true)
	elif model=="armed_civilian":
		identity.description = "Bewaffneter Zivilist"
		identity.sidearm = &"pistol"
	elif model=="police":
		identity.description = "Polizist"
	actor.build(identity,model=="police")
	if model=="police":
		actor.duty_weapon = &"pistol"
	actor.global_transform = pose
	actor.health = health
	actor.set_meta("cheat_npc",model)
	actor.set_meta("look",look)
	actor.set_meta("stationary",true)
	_cheat_npcs[serial] = actor


@rpc("authority","call_remote","reliable")
func _remove_cheat_npc(serial: int) -> void:
	var actor: Citizen = _cheat_npcs.get(serial)
	if is_instance_valid(actor):
		remove_child(actor)
		actor.queue_free()
	_cheat_npcs.erase(serial)


func watch_hostile(actor: Citizen, only_wanted := false) -> void:
	if not multiplayer.is_server() or actor.health<=0 or actor.defense_peer!=0:
		return
	var eye := actor.global_position+Vector3.UP*1.35
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or (only_wanted and world.crime.wanted(peer)<=0):
			continue
		var exclude: Array[RID] = [actor.get_rid(),player.get_rid()]
		if not Vision.sees(eye,-actor.global_basis.z,player.collider.global_position,minf(27.0,world.lighting.sight_limit(actor,peer)),get_world_3d().direct_space_state,exclude):
			continue
		var path := get_path_to(actor)
		var until: float = clock.seconds()+13.0
		_receive_civilian_defense(path,peer,until)
		if not multiplayer.get_peers().is_empty():
			_receive_civilian_defense.rpc(path,peer,until)
		break


func react_with_sidearm(actor: Citizen, delta: float, pursue := false) -> bool:
	if actor.defense_peer==0:
		return false
	var now: float = clock.seconds()
	var suspect := world.players.get_node_or_null(str(actor.defense_peer)) as CharacterBody3D
	if now>=actor.defense_until or not is_instance_valid(suspect) or suspect.health<=0 or is_instance_valid(actor.seated_car) or actor.health<=0:
		actor.defense_peer = 0
		actor.armed = false
		actor.response_look = Vector3.INF
		return false
	var suspect_car: Node3D = suspect.vehicle if pursue and is_instance_valid(suspect.vehicle) else null
	var target := _suspect_sight(actor,suspect,suspect_car)
	if not actor is BankGuard and not actor.has_meta("stash_guard") and actor.armed and not target.is_finite() and actor.defense_last_seen.is_finite() and actor.heard_until<=now:
		world.security._start_search(actor,actor.defense_last_seen,"Sucht nach dem Verdächtigen")
	actor.response_look = target
	if target.is_finite():
		actor.defense_last_seen = suspect.global_position-Vector3.UP*0.85
	var was_aiming := actor.armed
	var large_stash := actor.has_meta("large_stash_guard")
	actor.armed = target.is_finite() and actor.global_position.distance_squared_to(target)<28.0*28.0
	if large_stash and actor.armed and not was_aiming:
		actor.next_response_action = maxf(actor.next_response_action,now+float(actor.get_meta("stash_aim_time")))
	if actor.armed and actor.impact_left<=0.0 and (not actor is BankGuard or actor.reaction<0.25) and now>=actor.next_response_action and multiplayer.is_server():
		if not large_stash or world.security.reserve_stash_shot(actor,actor.defense_peer,now):
			actor.next_response_action = now+(randf_range(1.7,2.25) if large_stash else randf_range(1.0,1.55))
			world.field_site.police_shot(actor,target,suspect)
	if not actor.armed and not actor.has_meta("stationary") and not actor.has_meta("cashier") and not actor is BankGuard and investigate(actor,delta):
		return true
	var motion := Vector3.ZERO
	if pursue and not actor.armed:
		var foot := suspect.global_position-Vector3.UP*0.82
		motion = _follow_building_route(actor,foot,4.0,delta,now)
	var activity := "Greift an" if actor.has_meta("gang") else "Verfolgt den Autodieb" if pursue else "Verteidigt sich"
	if actor.has_meta("stash_guard") and not actor.armed:
		activity = "Alarmiert · Hält Stellung"
	actor.pose(delta,motion,activity,false)
	return true


func ensure_pursuit(peer: int, stars: int, at: Vector3) -> void:
	var station := _nearest(_destinations.police,at)
	if station == null:
		return
	# Beim Uhrwerk-Sturm ist SWAT die stärkste Einheit: kein Hubschrauber.
	var heist_lock: bool = world.crime != null and world.crime.heist_locks.has(peer)
	if not heist_lock:
		for slot in air_count(stars):
			var unit := Vector2i(peer,slot)
			if _air_units.has(unit) or clock.seconds()<float(_air_ready.get(unit,0.0)):
				continue
			var position := station.global_position+Vector3(slot*16.0,54.0+slot*7.0,0)
			_spawn_air(unit,position)
			if not multiplayer.get_peers().is_empty():
				_spawn_air.rpc(unit,position)
	var building: Node3D = city.nearest_building(at,9.0)
	var difficulty: float = building.profile.difficulty if building and building.get("profile")!=null else 0.1
	var patrols := clampi(2+floori(difficulty/2.5)+mini(stars-1,2),2,5)
	var demand := {"police":ceili(patrols/2.0),"swat":int(stars>=4),"military":int(stars>=5)}
	var assigned := {"police":0,"swat":0,"military":0}
	for unit in _dispatches:
		if unit.peer==peer and demand.has(unit.role) and _response_available(unit):
			assigned[unit.role] += 1
	for request in _pending_units.duplicate():
		if request.peer!=peer or not demand.has(request.role):
			continue
		if assigned[request.role]>=demand[request.role]:
			_pending_units.erase(request)
		else:
			assigned[request.role] += 1
			request.at = at
	var now: float = clock.seconds()
	# Neue Fahndung (sonst kommt dieser Aufruf alle 2 s): nichts vom letzten Mal mitnehmen.
	if now-float(_pursuit_seen.get(peer,-100.0))>5.0:
		for role in demand:
			_pursuit_seen.erase("%d/%s" % [peer,role])
			_pursuit_wait.erase("%d/%s" % [peer,role])
	_pursuit_seen[peer] = now
	var stagger := 0.0
	for role in ["police","swat","military"]:
		# Ist ein Wagen ausgeschaltet, bleibt erst einmal Luft, statt dass sofort der nächste kommt.
		var key := "%d/%s" % [peer,role]
		if assigned[role]<int(_pursuit_seen.get(key,0)):
			_pursuit_wait[key] = now+REPLACE_AFTER
		_pursuit_seen[key] = assigned[role]
		if now<float(_pursuit_wait.get(key,-1.0)):
			continue
		for i in range(assigned[role],demand[role]):
			_dispatch_unit(station,at,now+0.65+stagger,role,peer,NodePath(),PURSUIT_CREW)
			stagger += 0.55
		_pursuit_seen[key] = demand[role]


## Posten einer Streife: am Rand einer breiten Straße kurz vor einer Ampelkreuzung, möglichst in der Nähe
## des Wagens. Alle Rechner kommen aus Seriennummer und Runde auf denselben Ort.
func _route_patrol(data: Dictionary, pick: int, now: float, wish := Vector3.INF) -> void:
	var here := _xy(data.approach)
	var near: Array = roads.signal_junctions.filter(func(junction): return junction.centre.distance_to(here)<230.0 and junction.centre.distance_to(here)>30.0)
	if near.is_empty():
		near = roads.signal_junctions
	var junction: Dictionary = near[posmod(pick,near.size())]
	if wish.is_finite():
		for other: Dictionary in roads.signal_junctions:
			if other.centre.distance_squared_to(_xy(wish))<junction.centre.distance_squared_to(_xy(wish)):
				junction = other
	_route_response_car(data,_ground(junction.centre),now)
	data.approach = _ground(junction.centre)
	var post := _patrol_post(junction,pick)
	if post.is_empty():
		return
	var route: Array[Dictionary] = roads.travel.route(_xy(data.car.global_position),post[0])
	if route.is_empty():
		return
	for point: Vector2 in post:
		route.append({"at":point,"controlled":false,"east":false,"turn":0})
	data.driving = route
	data.step = 0
	data.approach = _ground(post[1])


func _patrol_post(junction: Dictionary, pick: int) -> Array:
	for i in 4:
		var way: Vector2 = [junction.east,junction.south,-junction.east,-junction.south][posmod(pick+i,4)]
		var edge: Dictionary = roads.travel.start_edge(junction.centre-way*27.0)
		if edge.is_empty() or float(edge.segment.width)<5.0 or roads.SPANS.any(func(span): return span.grow(12.0).has_point(edge.at)):
			continue
		var tangent: Vector2 = edge.direction if edge.direction.dot(way)>0.0 else -edge.direction
		var shoulder: float = float(edge.segment.width)-1.24
		return [edge.at-tangent*12.0+roads.travel.right(tangent)*2.65,edge.at+roads.travel.right(tangent)*shoulder]
	return []


func _response_available(unit: Dictionary) -> bool:
	return is_instance_valid(unit.car) and not unit.car.wrecked and not unit.car.player_owned and unit.crew.any(func(actor):
		return is_instance_valid(actor) and actor.health>0)


func _role_allowed(role: String, stars: int) -> bool:
	return role=="mafia" or stars>0 and (role!="swat" or stars>=4) and (role!="military" or stars>=5)


@rpc("authority","call_remote","reliable")
func _spawn_air(unit: Vector2i, at: Vector3) -> void:
	if _air_units.has(unit):
		return
	var pilot := Helicopter.new()
	pilot.slot = unit.y
	add_child(pilot)
	pilot.global_position = at
	_air_units[unit] = pilot


## 3 Sterne: ein Hubschrauber, 4 Sterne: zwei, 5 Sterne: drei.
static func air_count(stars: int) -> int:
	return clampi(stars-2,0,3)


## Treffer durch einen Spieler (nur Host).
func air_hit(pilot: Helicopter, power: int) -> void:
	var unit: Variant = _air_units.find_key(pilot)
	if not multiplayer.is_server() or unit==null:
		return
	pilot.show_damage(maxi(0,pilot.health-power))
	if pilot.health<=0:
		_air_ready[unit] = clock.seconds()+AIR_REPLACEMENT
		_down_air(unit,pilot.global_position,pilot.rotation.y)
		if not multiplayer.get_peers().is_empty():
			_down_air.rpc(unit,pilot.global_position,pilot.rotation.y)
	elif not multiplayer.get_peers().is_empty():
		_air_damage.rpc(unit,pilot.health)


@rpc("authority","call_remote","reliable")
func _air_damage(unit: Vector2i, left: int) -> void:
	if _air_units.has(unit):
		_air_units[unit].show_damage(left)


@rpc("authority","call_remote","reliable")
func _down_air(unit: Vector2i, at: Vector3, heading: float) -> void:
	if _air_units.has(unit):
		_air_units[unit].fall(at,heading)
		_air_units.erase(unit)


@rpc("authority","call_remote","reliable")
func _remove_air(unit: Vector2i) -> void:
	if _air_units.has(unit):
		_air_units[unit].queue_free()
		_air_units.erase(unit)


func _update_air(delta: float) -> void:
	var now: float = clock.seconds()
	var watched := {}
	for unit: Vector2i in _air_units:
		if _air_units[unit].in_sight:
			watched[unit.x] = true
	for unit: Vector2i in _air_units.keys():
		var peer := unit.x
		if unit.y>=air_count(world.crime.wanted(peer)):
			if multiplayer.is_server():
				_remove_air(unit)
				if not multiplayer.get_peers().is_empty():
					_remove_air.rpc(unit)
			continue
		var pilot: Helicopter = _air_units[unit]
		var suspect := world.players.get_node_or_null(str(peer)) as Node3D
		var area: Vector3 = world.crime.search_area(peer)
		var known: Vector3 = area if area.is_finite() else world.crime.last_position(peer)
		pilot.patrol(known,now,delta,clock.night)
		if not multiplayer.is_server():
			pilot.follow_host(delta)
		else:
			# Gesehen wird nur, wer im roten Kreis steht und nichts über sich hat.
			if now>=pilot.next_sight:
				pilot.next_sight = now+0.15
				pilot.in_sight = suspect!=null and suspect.health>0 and pilot.sees(suspect)
				if pilot.in_sight:
					world.crime.spot(peer,suspect.global_position)
			var lead: Vector3 = suspect.global_position if watched.has(peer) and suspect else known
			pilot.track(lead,now-world.crime.last_contact(peer),delta)
			if not multiplayer.get_peers().is_empty() and now>=pilot.next_sync:
				pilot.next_sync = now+0.10
				_air_pose.rpc(unit,pilot.global_position,pilot.rotation.y,pilot.aim)
		pilot.draw_circle(suspect,clock.night)


@rpc("authority","call_remote","unreliable_ordered")
func _air_pose(unit: Vector2i, at: Vector3, heading: float, aim: Vector3) -> void:
	if _air_units.has(unit):
		_air_units[unit].receive_pose(at,heading,aim)


func sync_response(peer: int) -> void:
	road_traffic.sync_peer(peer)
	world.traffic_stops.sync_peer.call_deferred(peer)
	newcomers.sync_peer(peer)
	for serial in _cheat_npcs:
		var actor: Citizen = _cheat_npcs[serial]
		if actor.health>0:
			_spawn_cheat_npc.rpc_id(peer,serial,actor.get_meta("cheat_npc"),actor.global_transform,actor.health,int(actor.get_meta("look",-1)))
			var dealer: StringName = actor.get_meta("dealer_target",&"")
			if dealer!=&"":
				_set_officer_dealer.rpc_id(peer,actor.name,dealer)
	_set_occupancy.rpc_id(peer,_occupancy)
	for unit in _air_units:
		_spawn_air.rpc_id(peer,unit,_air_units[unit].global_position)
		_air_damage.rpc_id(peer,unit,_air_units[unit].health)
	for unit in _dispatches+_deserted:
		if not is_instance_valid(unit.car):
			continue
		var crew := []
		for actor in unit.crew:
			var seat: int = actor.seat_side if is_instance_valid(actor.seated_car) else -1
			crew.append({"at":actor.global_position,"seat":seat,"health":actor.health})
		var phase := {"arrival":unit.arrival,"returning":unit.returning,"chasing":unit.chasing,
			"target":unit.target,"crew":crew,"wrecked":unit.car.wrecked,"mafia_van":unit.role=="mafia" and unit.car.civilian_style=="bigvan"}
		dispatch.rpc_id(peer,unit.serial,unit.car.global_transform,unit.approach,unit.role,unit.peer,unit.subject,crew.size(),phase)
		unit.car.sync_peer(peer)
		if unit.has("dealer_target"):
			_set_unit_dealer.rpc_id(peer,unit.serial,unit.dealer_target)
	for unit in _dispatches:
		if unit.role in DEALER_POLICE_ROLES and unit.has("mafia_enemy"):
			_set_mafia_conflict.rpc_id(peer,unit.serial,&"",unit.mafia_enemy)
	for officer: Citizen in _cheat_npcs.values():
		if officer.health>0 and officer.has_meta("mafia_enemy"):
			_set_mafia_conflict.rpc_id(peer,0,officer.name,officer.get_meta("mafia_enemy"))


## Gesuchter Spieler (Stern egal welcher Farbe) in der Nähe, sonst 0. known: nur echte Sterne, keine Verkehrskontrolle.
func hunted_near(at: Vector3, reach: float, known := false) -> int:
	for player in world.players.get_children():
		if player.health<=0 or player.global_position.distance_squared_to(at)>reach*reach:
			continue
		var peer: int = player.get_multiplayer_authority()
		if world.crime.wanted(peer)>0 or not known and world.traffic_stops.blue(peer)>0:
			return peer
	return 0


## Solange ein Gesuchter in der Nähe ist, wird nicht ermittelt und niemand versorgt (nur Host): Streifen
## schließen sich der Jagd an, der Rettungsdienst dreht um.
func _drop_side_jobs(delta: float) -> void:
	_side_look -= delta
	if _side_look>0.0:
		return
	_side_look = 0.5
	for data in _dispatches.duplicate():
		if data.peer!=0 or not is_instance_valid(data.car) or world.traffic_stops.controls(data):
			continue
		var at: Vector3 = data.car.global_position
		for member in data.crew:
			if is_instance_valid(member) and member.health>0 and not is_instance_valid(member.seated_car):
				at = member.global_position
				break
		if data.role.ends_with("medical"):
			var threat: bool = hunted_near(at,HUNT_MEDIC)>0 or not data.has("fleeing") and hunted_near(data.approach,HUNT_MEDIC)>0
			if threat and clock.seconds()-float(data.get("fled_at",-100.0))>15.0:
				data.fled_at = clock.seconds()
				var away := _medic_retreat(at)
				_send_medics_off(data.serial,away)
				if not multiplayer.get_peers().is_empty():
					_send_medics_off.rpc(data.serial,away)
			elif data.has("fleeing") and not _anyone_within(at,HUNT_MEDIC):
				_dismiss(data)
		elif not data.has("fleeing") and (data.role=="police" or data.role=="patrol_police" and data.arrival>=0.0):
			var peer := hunted_near(at,HUNT_POLICE,true)
			if peer>0:
				_join_hunt(data.serial,peer)
				if not multiplayer.get_peers().is_empty():
					_join_hunt.rpc(data.serial,peer)


@rpc("authority","call_remote","reliable")
func _join_hunt(serial: int, peer: int) -> void:
	for data in _dispatches:
		if data.serial==serial:
			data.peer = peer
			data.role = "police"
			data.subject = NodePath()
			data.next_route = 0.0
			data.erase("evidence")
			data.erase("dismissed_at")


@rpc("authority","call_remote","reliable")
func _send_medics_off(serial: int, away: Vector3) -> void:
	for data in _dispatches:
		if data.serial==serial:
			data.fleeing = away
			data.subject = NodePath()
			data.erase("post_until")
			data.car.remove_meta("post")
			if data.arrival<0.0:
				_route_response_car(data,away,clock.seconds())


## Kreuzung, die vom Gesuchten wegführt.
func _medic_retreat(at: Vector3) -> Vector3:
	var peer := hunted_near(at,HUNT_MEDIC*2.0)
	var suspect := world.players.get_node_or_null(str(peer)) as Node3D
	var from := _xy(suspect.global_position) if suspect else _xy(at)
	var best := _xy(at)
	var rating := -INF
	for junction: Dictionary in roads.signal_junctions:
		var gap: float = junction.centre.distance_to(_xy(at))
		if gap>320.0:
			continue
		var value: float = junction.centre.distance_to(from)-gap*0.5
		if value>rating:
			rating = value
			best = junction.centre
	return _ground(best)


## Zurück zum Wagen und weg. Ohne brauchbaren Wagen laufen sie zu Fuß davon.
func _medics_leave(data: Dictionary, now: float, delta: float) -> void:
	var car: Vehicle = data.car
	if car.wrecked or car.player_owned:
		for index in data.crew.size():
			var member: Citizen = data.crew[index]
			if member.health<=0:
				member.pose(delta,Vector3.ZERO,"",false)
			elif not world.security.pose_subdued(member,delta):
				member.pose(delta,_follow_building_route(member,data.fleeing,4.7,delta,now),"Bringt sich in Sicherheit",false)
		return
	_board_pursuit(data,now,delta,data.fleeing)


const HUNT_MEDIC := 70.0
const HUNT_POLICE := 150.0
var _side_look := 0.0


func _report_incident(at: Vector3, peer: int, medical: bool, subject := NodePath(), _robbery := false) -> void:
	if not multiplayer.is_server():
		return
	if not subject.is_empty():
		var actor := get_node_or_null(subject) as Citizen
		if actor and not actor.reports_to_police():
			return
	if hunted_near(at,HUNT_POLICE)>0:
		return
	var station := _nearest(_destinations.police,at)
	if station == null:
		return
	var incident := Vector2i((_xy(at)/24.0).floor())
	if clock.seconds() < float(_incident_cooldown.get(incident,-1.0)):
		return
	_incident_cooldown[incident] = clock.seconds()+28.0
	if peer == 0:
		_dispatch_unit(station,at,clock.seconds()+4.0,"police",0,subject)
	if medical:
		_dispatch_unit(_medical_base(at,station),at,clock.seconds()+7.0,"medical",0,subject)


## Ein Brand, der nicht von selbst ausgeht: Löschfahrzeug von der nächsten Wache (county_fires.gd).
func report_fire(at: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var stations: Array = _destinations.get("fire",[])
	var station := _nearest(stations,at) if not stations.is_empty() else _nearest(_destinations.police,at)
	if station:
		_dispatch_unit(station,at,clock.seconds()+3.0,"fire",0,NodePath(),3)


## Rettungswagen kommen vom Krankenhaus, außer die nächste Wache ist deutlich näher.
func _medical_base(at: Vector3, station: Node3D) -> Node3D:
	var clinic: Node3D = _destinations.get("hospital")
	if clinic and clinic.global_position.distance_to(at)<station.global_position.distance_to(at)+260.0:
		return clinic
	return station


func actor_hurt(actor: Citizen, _peer: int) -> void:
	if actor.is_injured() or not actor.reports_to_police() or not multiplayer.is_server() or actor.health <= 0 or actor.health > 65 or clock.seconds() < float(_reports.get(actor.name,-1.0)):
		return
	if hunted_near(actor.global_position,HUNT_POLICE)>0:
		return
	_reports[actor.name] = clock.seconds()+90.0
	var station := _nearest(_destinations.police,actor.global_position)
	if station:
		_dispatch_unit(_medical_base(actor.global_position,station),actor.global_position,clock.seconds()+8.0,"medical",0,get_path_to(actor))


func _dispatch_unit(station: Node3D, at: Vector3, departure: float, role: String, peer := 0, subject := NodePath(), crew := 1) -> void:
	if role.begins_with("patrol"):
		var patrols := 0
		for unit in _pending_units + _dispatches:
			patrols += int(unit.role.begins_with("patrol"))
		if patrols >= 3:
			return
	if _pending_units.size() >= MAX_PENDING_UNITS:
		if role.begins_with("patrol"):
			return
		for i in range(_pending_units.size()-1,-1,-1):
			if _pending_units[i].role.begins_with("patrol"):
				_pending_units.remove_at(i)
				break
	if _pending_units.size() < MAX_PENDING_UNITS:
		_pending_units.append({"station":station,"at":at,"departure":departure,"role":role,"peer":peer,"subject":subject,"crew":crew})


func dispatch_mafia(peer: int, at: Vector3) -> void:
	if not multiplayer.is_server():
		return
	for i in 3:
		_pending_units.append({"station":null,"at":at,"departure":clock.seconds()+1.0+i*0.8,
			"role":"mafia","peer":peer,"subject":NodePath(),"crew":3 if i==0 else 2,"mafia_van":i==0})


func _emergency_spawn_pose(station: Node3D) -> Transform3D:
	var front := _entrance(station)
	var basis := Basis(Vector3.UP,station.global_rotation.y+PI)
	for ahead in [0.4,5.4,10.4]:
		for side in [-4.6,4.6,-9.6,9.6,0.0]:
			var center: Vector3 = front+station.global_basis.x*side+station.global_basis.z*ahead
			var pose := Transform3D(basis,_ground(_xy(center))+Vector3.UP*0.04)
			if SpawnSpace.clear_at(self,pose,world.players):
				return pose
	return Transform3D(Basis.IDENTITY,Vector3.INF)


func _pump_dispatches() -> void:
	var now: float = clock.seconds()
	if _pending_units.is_empty() or now < _next_spawn_check:
		return
	_next_spawn_check = now+0.25
	var count := 0
	var ambient := 0
	for unit in _dispatches:
		if _response_available(unit):
			count += 1
			ambient += int(unit.peer==0)
	for request in _pending_units.duplicate():
		if request.peer>0 and not _role_allowed(request.role,world.crime.wanted(request.peer)):
			_pending_units.erase(request)
			continue
		if request.departure > now:
			continue
		if request.peer==0 and (now-request.departure > 26.0 or not request.has("stop") and (request.role=="police" or request.role.ends_with("medical")) and hunted_near(request.at,HUNT_POLICE)>0):
			_pending_units.erase(request)
			continue
		if request.role!="mafia" and (count>=MAX_EMERGENCY_UNITS or (request.peer==0 and ambient>=(6 if request.role.begins_with("patrol") else 9))):
			continue
		var pose := Transform3D(Basis.IDENTITY,Vector3.INF)
		if request.peer==0 and (not request.station or request.station.global_position.distance_to(request.at)>NEAR_STATION):
			# Unfälle und Schlägereien: Eine Streife aus der Gegend, sonst ist alles vorbei, bis sie da ist.
			pose = _reinforcement_spawn_pose(request.at)
		elif request.station:
			# Im Polizeirevier steht immer schon ein Wagen um die Ecke.
			var block: int = world.gangs.area_at(request.at) if request.role=="police" else -1
			if block>=0 and block<world.gangs.areas.size() and world.gangs.areas[block].kind=="police":
				pose = _reinforcement_spawn_pose(request.at)
			if not pose.origin.is_finite():
				pose = _emergency_spawn_pose(request.station)
		if not pose.origin.is_finite() and request.peer>0:
			var suspect := world.players.get_node_or_null(str(request.peer)) as CharacterBody3D
			if request.role=="mafia" and (not suspect or suspect.health<=0):
				_pending_units.erase(request)
				continue
			var at: Vector3 = suspect.global_position if request.role=="mafia" else request.at
			if request.role=="mafia" and request.subject==world.business.CHASE_TAG:
				pose = _reinforcement_spawn_pose(at)
			if not pose.origin.is_finite():
				pose = _reinforcement_spawn_pose(at,request.get("mafia_van",false),request.role=="mafia")
		if not pose.origin.is_finite():
			continue
		_pending_units.erase(request)
		_dispatch_sequence += 1
		var phase := {"mafia_van":request.get("mafia_van",false)}
		for note in ["probe","power"]:
			if request.has(note):
				phase[note] = request[note]
		dispatch(_dispatch_sequence,pose,request.at,request.role,request.peer,request.subject,request.crew,phase)
		if not multiplayer.get_peers().is_empty():
			dispatch.rpc(_dispatch_sequence,pose,request.at,request.role,request.peer,request.subject,request.crew,phase)
		if request.has("stop"):
			world.traffic_stops.join(request.stop,_dispatch_sequence)
		count += 1
		ambient += int(request.peer==0)


func _reinforcement_spawn_pose(at: Vector3, large := false, distant := false) -> Transform3D:
	var center := _xy(at)
	var minimum := 225.0 if distant else 65.0
	var first := randi()%8
	var fallback := Transform3D(Basis.IDENTITY,Vector3.INF)
	var shortest := INF
	var tries := 0
	for radius in ([255.0,320.0,415.0,520.0] if distant else [102.0,138.0,179.0]):
		for i in 8:
			var direction := Vector2.from_angle((i+first)*TAU/8)
			var edge: Dictionary = roads.travel.start_edge(center+direction*float(radius))
			# Auf einer Brücke käme der Wagen unter der Fahrbahn heraus.
			if edge.is_empty() or center.distance_squared_to(edge.at)<minimum*minimum or roads.SPANS.any(func(span): return span.grow(9.0).has_point(edge.at)):
				continue
			var forward: Vector2 = edge.direction
			if forward.dot(center-edge.at)<0.0:
				forward = -forward
			var right := Vector2(-forward.y,forward.x)*2.65
			var basis := Basis(Vector3.UP,atan2(-forward.x,-forward.y))
			for back in [0.0,7.0]:
				var road_point: Vector2 = edge.at+right-forward*float(back)
				if distant and road_point.distance_squared_to(center)<minimum*minimum:
					continue
				var pose := Transform3D(basis,_ground(road_point)+Vector3.UP*0.04)
				if not SpawnSpace.clear_at(self,pose,world.players,null,large):
					continue
				if distant:
					return pose
				# Kurzer Weg zum Ziel; sonst weitersuchen und am Ende die kürzeste Stelle nehmen.
				var length := _route_length(roads.travel.route(road_point,center))
				if length<road_point.distance_to(center)*2.2+60.0:
					return pose
				if length<shortest:
					shortest = length
					fallback = pose
				tries += 1
				if tries>=6:
					return fallback
				break
	return fallback


func traffic_collision(first: Node3D, second: Node3D, momentum: float) -> void:
	if not multiplayer.is_server() or momentum < 3.6:
		return
	var racing: bool = [first,second].any(func(car): return road_traffic._ride_of(car).has("race"))
	for car in [first,second]:
		road_traffic.crashed(car,second if car==first else first)
		if racing:
			# Rennen: Blech ist egal, keiner hält an und niemand ruft an.
			continue
		if car.driver_id==0:
			car.set_meta("crash_until",clock.seconds()+CRASH_SCENE)
	if racing:
		return
	var site := (first.global_position+second.global_position)*0.5
	var cell := Vector2i((_xy(site)/22.0).floor())
	if clock.seconds() < float(_collision_reports.get(cell,0.0)):
		return
	_collision_reports[cell] = clock.seconds()+90.0
	var participants: Array[Citizen] = []
	for data: Dictionary in _active.values():
		if data.car == first or data.car == second:
			_exit_driver(data)
			if data.avatar.suffer(roundi(momentum*2.0),site,0,1.3):
				participants.append(data.avatar)
	if participants.size() > 1:
		_start_fight(participants[0],participants[1])
	_report_incident(site,0,true,get_path_to(participants[0]) if not participants.is_empty() else NodePath())


func _start_fight(first: Citizen, second: Citizen) -> void:
	var first_id := first.get_instance_id()
	var second_id := second.get_instance_id()
	if _fights.any(func(f): return first_id in [f.first,f.second] or second_id in [f.first,f.second]):
		return
	_fights.append({"first":first_id,"second":second_id,"ends":clock.seconds()+31.0,"next":0.0,"side":false})


func _fight_rival(actor: Citizen) -> Citizen:
	var id := actor.get_instance_id()
	for fight in _fights:
		if id == fight.first:
			return instance_from_id(fight.second) as Citizen
		if id == fight.second:
			return instance_from_id(fight.first) as Citizen
	return null


func publish_actor(actor: Citizen) -> void:
	if not multiplayer.is_server():
		return
	var path := get_path_to(actor)
	if actor.health==0 or actor.injured_until>=0.0 or actor.ko!=0:
		world.security.watcher_down(actor)
	if actor.health == 0 and int(_actor_states.get(path,{}).get("health",100)) > 0:
		newcomers.died(actor.global_position)
		world.bestiary.fallen(actor)
		var loot: Array = actor.take_death_items()
		var civilian_report := not actor.uniform and actor.reports_to_police()
		for i in loot.size():
			var item: Dictionary = loot[i]
			var offset := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/maxi(1,loot.size()))*0.38
			var drop: StringName = world.field_site.spawn_collectible(item.id,item.quantity,{},actor.global_position+offset+Vector3.UP*0.55)
			if civilian_report:
				world.field_site.tag_civilian_evidence(drop)
		# Niemand ruft von allein an: Erst wer das Blut findet, holt die Polizei (county_gore.gd).
		# Um Bandenleute kümmert sich niemand.
		var body_id: String = world.bodies.new_id(actor)
		if actor.has_meta("gang") or actor.has_meta("struck_first"):
			world.bodies.quiet[body_id] = true
		elif (actor.wound&(128|world.gore.BRIEF))==0 and not world.bodies.quiet.has(body_id):
			world.gore.add_scene(actor.global_position,actor.last_attacker)
		# Wer im Wagen stirbt, fällt aus der Tür. Mitten in der Karosserie hinge die Leiche fest.
		var fallen := actor.global_position
		if is_instance_valid(actor.seated_car) and actor.seated_car is Vehicle:
			fallen = _response_door(actor.seated_car,actor.seat_side)
		_publish_corpse(fallen,actor.rotation.y,actor._jacket,
			actor.fatal_impulse if actor.fatal_point.is_finite() else actor.knock,0,actor.fatal_point,path,actor.wound,body_id,actor.last_attacker)
		actor.hide()
	if actor.injured_until>=0.0 and actor.health>0:
		if actor.health>1:
			actor.injured_until = -1.0 # Der Rettungsdienst war da.
		else:
			world.execution.watch(actor)
	var state := {"health":actor.health,"reaction":actor.reaction,"knock":actor.knock,"injured":actor.injured_until}
	if actor.ko!=0:
		state["ko"] = actor.ko
	if actor.lost_arms!=0:
		state["arms"] = actor.lost_arms
		state["bleed"] = actor.bleed_until
		state["from"] = actor.panic_at
		state["by"] = actor.panic_peer
	if actor.impact_left > 0:
		state.merge({"impact":actor.impact_left,"velocity":actor.impact_velocity,"at":actor.global_position,
			"yaw":actor.rotation.y,"vehicle":get_tree().root.get_path_to(actor.impact_car) if is_instance_valid(actor.impact_car) else NodePath()})
	_actor_states[path] = state
	if not multiplayer.get_peers().is_empty():
		_receive_actor.rpc(path,state)


@rpc("authority","call_remote","reliable")
func _receive_actor(path: NodePath, state: Dictionary) -> void:
	_actor_states[path] = state
	var actor := get_node_or_null(path) as Citizen
	if actor:
		actor.health = state.health
		actor.reaction = state.reaction
		actor.knock = state.knock
		actor.injured_until = state.get("injured",-1.0)
		actor.ko = int(state.get("ko",0))
		if int(state.get("arms",0))!=actor.lost_arms and actor.health>0:
			actor.maim(state.arms,state.bleed,state.from,state.by)
		if actor.injured_until>=0.0 and actor.health>0:
			world.execution.watch(actor)
		if state.has("impact"):
			actor.impact_length = state.impact
			actor.impact_left = state.impact
			actor.impact_velocity = state.velocity
			actor.global_position = state.at
			actor.rotation.y = state.yaw
			actor.collision_layer = 0
			actor.impact_car = get_tree().root.get_node_or_null(state.vehicle)
			if is_instance_valid(actor.impact_car):
				actor.add_collision_exception_with(actor.impact_car)
			actor.set_physics_process(true)
		if actor.health == 0:
			preload("res://voice_bank.gd").hush(actor)
			actor.collision_layer = 0
			actor.nameplate.hide()
			actor.hide()


func _publish_corpse(at: Vector3, yaw: float, jacket: Color, push: Vector3, peer := 0, point := Vector3.INF, actor_path := NodePath(), wound := 0, id := "", killer := 0) -> void:
	if not actor_path.is_empty() and get_node_or_null(actor_path) and get_node(actor_path).has_meta("wesen"):
		return
	_spawn_corpse(at,yaw,jacket,push,peer,point,actor_path,wound,id,killer)
	if not multiplayer.get_peers().is_empty():
		_spawn_corpse.rpc(at,yaw,jacket,push,peer,point,actor_path,wound,id,killer)


@rpc("authority","call_remote","reliable")
func _spawn_corpse(at: Vector3, yaw: float, jacket: Color, push: Vector3, peer := 0, point := Vector3.INF, actor_path := NodePath(), wound := 0, id := "", killer := 0) -> void:
	var corpse := Ragdoll.new()
	add_child(corpse)
	corpse.add_to_group("county_corpses")
	if peer>0:
		corpse.set_meta("fallen_player",peer)
	# Die Leiche übernimmt das Aussehen der Figur (Spieler-Modell oder NPC-Körper).
	var source: Node3D = null
	var temporary := false
	if peer>0:
		var owner_player: Node = world.players.get_node_or_null(str(peer))
		if owner_player:
			source = owner_player.get("model")
	elif not actor_path.is_empty():
		var actor: Node = get_node_or_null(actor_path)
		if actor and actor.has_method("corpse_model"):
			if actor.global_position.distance_to(at)>0.6:
				# Aus dem Auto gefallen: Die Leiche übernimmt die Haltung von dort, wo sie jetzt liegt.
				actor.global_position = at
			temporary = not is_instance_valid(actor.get("body"))
			source = actor.corpse_model()
	corpse.build(at,yaw,jacket,push,point,source,wound)
	if not actor_path.is_empty() and get_node_or_null(actor_path):
		world.brawl.hand_over(get_node(actor_path),corpse)
	world.gore.death(point if point.is_finite() else at+Vector3.UP*1.1,push,wound,corpse.skin_color,corpse.hair_color)
	if (wound&128)==0:
		world.gore.pool_under(corpse.torso(),randf_range(0.75,1.10))
	if id!="" and source:
		world.bodies.adopt(id,corpse,killer)
	if temporary and is_instance_valid(source):
		source.queue_free()
	preload("res://field_audio.gd").play_at(self,&"object_impact",at,18.0,-13.0,0.73)
	if peer>0:
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if player:
			_hide_downed_model(player)
		if peer==multiplayer.get_unique_id():
			world.wounds.fallen(corpse,push)


## Die Figur bleibt weg, bis der Spieler wirklich woanders aufwacht. Eine feste Zeit reichte nicht: Bei wenig FPS
## läuft das Spiel langsamer als die Uhr, dann stand er kurz über seiner eigenen Leiche.
func _hide_downed_model(player: CharacterBody3D) -> void:
	var fell := player.global_position
	var own := player.is_multiplayer_authority()
	var spent := 0.0
	player.remove_meta("woken")
	while is_instance_valid(player) and spent<20.0:
		if own and player.health>0 or not own and spent>1.5 and player.global_position.distance_to(fell)>3.0 or not own and spent>9.0:
			break
		if player.has_meta("woken"):
			break
		player.model.hide()
		spent += get_process_delta_time()
		await get_tree().process_frame
	if is_instance_valid(player):
		player.model.visible = player.third_person if own else true


func maintain_delivery_chase(peer: int, at: Vector3, tag: NodePath) -> void:
	var count := 0
	for unit in _dispatches.duplicate():
		if unit.role!="mafia" or unit.peer!=peer or unit.subject!=tag:
			continue
		if not _traffic_car_live(unit.car) or not _live_mafia_rivals(unit.crew) or unit.car.global_position.distance_to(at)>650.0:
			_remove_mafia_unit(unit.serial)
			if not multiplayer.get_peers().is_empty():
				_remove_mafia_unit.rpc(unit.serial)
		else:
			count += 1
	for request in _pending_units:
		if request.role=="mafia" and request.peer==peer and request.subject==tag:
			count += 1
	while count<2:
		_pending_units.append({"station":null,"at":at,"departure":clock.seconds()+count*0.9,
			"role":"mafia","peer":peer,"subject":tag,"crew":2,"mafia_van":false})
		count += 1


func _end_mafia_pursuit(peer: int, tag := NodePath()) -> void:
	_pending_units = _pending_units.filter(func(unit): return unit.role!="mafia" or unit.peer!=peer or (not tag.is_empty() and unit.subject!=tag))
	for unit in _dispatches.duplicate():
		if unit.role=="mafia" and unit.peer==peer and (tag.is_empty() or unit.subject==tag):
			_remove_mafia_unit(unit.serial)
			if not multiplayer.get_peers().is_empty():
				_remove_mafia_unit.rpc(unit.serial)


@rpc("authority","call_remote","reliable")
func _remove_mafia_unit(serial: int) -> void:
	for unit in _dispatches:
		if unit.serial==serial and unit.role=="mafia":
			_free_unit(unit)
			_dispatches.erase(unit)
			return


func player_down(peer: int, hit_direction: Vector3, wound := 0, at_wound := Vector3.INF) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not multiplayer.is_server() or not player or not hit_direction.is_finite():
		return
	var now: float = clock.seconds()
	if now<float(_corpse_at.get(peer,-3.0))+3.0:
		return
	_corpse_at[peer] = now
	_end_mafia_pursuit(peer)
	world.crime.drop_calls(peer)
	world.gore.forget_killer(peer)
	world.field_site.melee.confirm_melee_death(peer)
	var at := player.global_position-Vector3.UP*0.80
	_publish_corpse(at,player.rotation.y,Color("#537686"),hit_direction.limit_length(3.0),peer,at_wound,NodePath(),wound&(0xfff|(1<<13)))
	# Erst danach: Die Leiche behält ihre Maske auf.
	world.crime.clear_mask(peer)


@rpc("any_peer","call_remote","reliable")
func request_player_down(hit_direction: Vector3, wound := 0, at_wound := Vector3.INF) -> void:
	if multiplayer.is_server():
		player_down(multiplayer.get_remote_sender_id(),hit_direction,wound,at_wound)


func _tick_incidents() -> void:
	var now: float = clock.seconds()
	if now >= _patrol_at:
		_patrol_at = now+9.0
		if world.players.get_child_count()>0 and not _destinations.police.is_empty():
			var index := floori(now/9.0)
			var patrol_count := 3 if not _patrol_started else 1
			_patrol_started = true
			for i in patrol_count:
				var station: Node3D = _destinations.police[(index+i)%_destinations.police.size()]
				# Streifen fahren dort, wo Spieler sind.
				var someone: Node3D = world.players.get_child(randi()%world.players.get_child_count())
				var around: Array = roads.signal_junctions.filter(func(junction): return junction.centre.distance_to(_xy(someone.global_position))<170.0)
				if around.is_empty():
					continue
				var street: Vector2 = around[randi()%around.size()].centre
				var role := "patrol_medical" if patrol_count==1 and index%6==0 and hunted_near(_ground(street),260.0)==0 else "patrol_police"
				_dispatch_unit(station,_ground(street),now+1.0+i*0.95,role)
	if now >= _event_at:
		_event_at = now+78.0
		var nearby: Array[Citizen] = []
		for data: Dictionary in _active.values():
			if not is_instance_valid(data.avatar):
				continue
			var actor: Citizen = data.avatar
			if actor.visible and not is_instance_valid(actor.seated_car) and actor.health > 65 and data.task in ["park","market","parking"]:
				for other in nearby:
					if other.global_position.distance_to(actor.global_position) < 11.0:
						_start_fight(actor,other)
						_report_incident(actor.global_position,0,true,get_path_to(actor))
						return
				nearby.append(actor)
	for fight in _fights.duplicate():
		var first := instance_from_id(fight.first) as Citizen
		var second := instance_from_id(fight.second) as Citizen
		if now > fight.ends or first == null or second == null or first.health <= 0 or second.health <= 0:
			_fights.erase(fight)
			continue
		if now >= fight.next:
			fight.next = now+1.05
			fight.side = not fight.side
			var attacker := first if fight.side else second
			var target := second if fight.side else first
			if target.global_position.distance_to(attacker.global_position) < 2.3 and _can_see(attacker,target.global_position+Vector3.UP):
				attacker.strike = 0.30
				target.receive_strike(10,attacker.global_position,0,1.4)


func _can_see(actor: Citizen, target: Vector3) -> bool:
	var start := actor.global_position+Vector3.UP*1.41
	var ray := PhysicsRayQueryParameters3D.create(start,target,1)
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _suspect_sight(officer: Citizen, suspect: CharacterBody3D, suspect_car: Node3D = null) -> Vector3:
	var reach := 138.0 if is_instance_valid(officer.seated_car) else 70.0
	if is_instance_valid(suspect):
		# Im dunklen Zimmer entdeckt einen nur, wer eine Lampe hat oder direkt davor steht.
		reach = minf(reach,world.lighting.sight_limit(officer,suspect.get_multiplayer_authority()))
	if officer.uniform:
		var rival: Node3D = world.gangs.rival_of_police(officer)
		if rival:
			return rival.global_position+Vector3.UP*1.1
	if not is_instance_valid(suspect) or suspect.global_position.distance_squared_to(officer.global_position)>reach*reach:
		return Vector3.INF
	var from := officer.gun_point()
	var excluded: Array[RID] = [officer.get_rid()]
	if is_instance_valid(officer.seated_car):
		var escort := officer.seated_car as Vehicle
		from = escort.to_global(Vector3(0,1.39,-0.65))
		excluded.append(escort.get_rid())
	if world.ordnance and world.ordnance.smoked(from,suspect.global_position,officer.has_meta("gang")):
		return Vector3.INF
	var center: Vector3 = suspect.tracer_eye_origin() if officer.has_meta("cashier") else suspect.collider.global_position
	if is_instance_valid(suspect_car):
		center = suspect_car.to_global(Vector3(0,1.1,0))
	var points := PackedVector3Array([center+Vector3.UP*0.23,center,center+Vector3.DOWN*0.24])
	if not is_instance_valid(suspect_car) and not officer.has_meta("cashier"):
		# Liegt er oder lehnt er sich um die Ecke, zählt nur, was wirklich zu sehen ist.
		var line: PackedVector3Array = suspect.body_line()
		if not line.is_empty():
			points = line
	for point in points:
		var ray := PhysicsRayQueryParameters3D.create(from,point,1|Citizen.ACTOR_LAYER,excluded)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or (is_instance_valid(suspect_car) and hit.collider==suspect_car):
			return point
	return Vector3.INF


func _tracked_suspect(officer: Citizen, suspect: CharacterBody3D, suspect_car: Node3D = null) -> Vector3:
	var now: float = clock.seconds()
	var cache: Dictionary = officer.get_meta("suspect_sight",{})
	var peer := suspect.get_multiplayer_authority()
	var car_id := suspect_car.get_instance_id() if is_instance_valid(suspect_car) else 0
	if cache.get("peer",0)==peer and cache.get("car",-1)==car_id and now<float(cache.next) and suspect.global_position.distance_squared_to(cache.at)<4.0:
		return cache.point
	# Während der Flucht sieht die Polizei nur, was in ihrem roten Kegel liegt; ihn zeigt county_security.gd.
	var point := Vector3.INF
	if officer.response_uniform=="mafia" or world.crime.escape_left(peer)<0.0 or _in_escape_cone(officer,suspect):
		point = _suspect_sight(officer,suspect,suspect_car)
	officer.set_meta("suspect_sight",{"peer":peer,"car":car_id,"at":suspect.global_position,"point":point,
		"next":now+0.095+float(officer.get_instance_id()%5)*0.016})
	return point


func _in_escape_cone(officer: Citizen, suspect: Node3D) -> bool:
	var watcher: Node3D = officer.seated_car if is_instance_valid(officer.seated_car) else officer
	var offset := suspect.global_position-Vector3.UP*0.85-watcher.global_position
	var flat := offset.slide(Vector3.UP)
	if absf(offset.y)>2.7 or flat.length()>world.lighting.cone_reach(watcher,Vision.ESCAPE_REACH):
		return false
	return flat.length_squared()<1.0 or flat.normalized().dot(-watcher.global_basis.z.slide(Vector3.UP).normalized())>=cos(Vision.HALF_ANGLE)


## Womit ausgerückt wird. Aus der laufenden Nummer, damit alle Rechner dasselbe zeigen.
static func _issue_weapon(role: String, number: int) -> StringName:
	match role:
		"mafia","military": return &"light_carbine"
		"swat": return [&"light_carbine",&"police_smg",&"pdw",&"pump_shotgun",&"light_carbine"][number%5]
	return [&"pistol",&"police_smg",&"pistol",&"pump_shotgun",&"pistol",&"pistol",&"police_smg"][number%7]


## Pause bis zum nächsten Schuss, im Verhältnis zur Pistole: Die Maschinenpistole gibt kurze Stöße ab, die
## Flinte muss erst durchladen.
static func fire_pause(officer: Citizen) -> float:
	match Catalog.weapon(officer.duty_weapon).style:
		&"smg":
			var burst: int = int(officer.get_meta("burst",0))+1
			officer.set_meta("burst",burst%4)
			return 1.25 if burst%4==0 else 0.13
		&"pump": return 1.45
	return 1.0


## Jede vierte Streife fährt in Zivil: aus der laufenden Nummer, also überall gleich.
static func _undercover(serial: int, role: String, phase: Dictionary) -> bool:
	return phase.get("undercover",false) or role in ["police","patrol_police"] and not phase.has("post") and absi(hash([serial,"zivil"]))%4==0


@rpc("authority","call_remote","reliable")
func dispatch(serial: int, pose: Transform3D, at: Vector3, role: String, peer: int, subject: NodePath, count: int, phase := {}) -> void:
	if has_node("Response%d" % serial):
		return
	var building: Node3D = city.nearest_building(at,1.3)
	var target := _entrance(building) if building else _ground(_xy(at))
	var medical := role.ends_with("medical")
	var car := Vehicle.new()
	if role=="mafia" and phase.get("mafia_van",false):
		car.civilian_style = "bigvan"
	var trade := role=="electrician"
	if trade:
		car.civilian_style = "van"
	elif medical or role=="fire":
		car.civilian_style = "bigvan"
	car.name = "Response%d" % serial
	car.set_meta("plain_seed",serial*7+5)
	car.transform = global_transform.affine_inverse() * pose
	add_child(car)
	car.build(0,not medical and role not in ["mafia","fire"] and not trade,medical,"fbi" if phase.get("fbi",false) else "undercover" if _undercover(serial,role,phase) else role)
	if trade:
		car.set_body_paint(Color("#eef0ee"))
		for side in [-1,1]:
			var sign := Label3D.new()
			sign.text = "STROM KURZSCHLUSS\nElektro-Notdienst"
			sign.font_size = 40
			sign.pixel_size = 0.0045
			sign.outline_size = 0
			sign.modulate = Color("#d8431f")
			sign.position = Vector3(side*0.99,1.25,0.75)
			sign.rotation.y = side*PI*0.5
			car.add_child(sign)
	var crew: Array[Citizen] = []
	for index in count:
		var responder := Citizen.new()
		responder.name = "%s_Crew%d" % [car.name,index]
		add_child(responder)
		responder.build({"owner":"County Fire Dept." if role=="fire" else "County EMS" if medical else "Mafia" if role=="mafia" else "FBI" if phase.get("fbi",false) else "County SWAT" if role=="swat" else "County Military" if role=="military" else "County Police",
			"description":"Feuerwehr" if role=="fire" else "Rettungsdienst" if medical else "Spezialeinheit" if role=="swat" else "Militär" if role=="military" else "Maskierter" if role=="mafia" else "Streife",
			"seed":32+index,"uniform":"fbi" if phase.get("fbi",false) else role}.merged({"uniform_color":Color("#e2582a")} if medical else {}) if not trade else preload("res://merchants.gd").identity(&"egon",{"seed":32}),not medical and role!="fire" and not trade)
		if role=="fire":
			responder.set_meta("fireproof",true)
		if not trade and role!="fire":
			responder.duty_weapon = _issue_weapon(role,serial*3+index)
		if car.response_model=="undercover":
			responder.set_meta("undercover",true)
		responder.occupy_vehicle(true,car,index)
		responder.pose_driver(0.0)
		crew.append(responder)
	car.traffic_driver = crew.front()
	var data := {"serial":serial,"car":car,"driving":[],"step":0,
		"committed":false,"turn":0,"arrival":-1.0,"crew":crew,"target":target,"role":role,"peer":peer,"subject":subject,
		"approach":at,"next_route":0.0,"returning":false,"chasing":false}
	if phase.has("arrival"):
		data.arrival = phase.arrival
		data.returning = phase.returning
		data.chasing = phase.chasing
		data.target = phase.target
		car.wrecked = phase.wrecked
		if data.arrival>=0.0:
			car._traffic_end()
		for i in crew.size():
			var member: Dictionary = phase.crew[i]
			var responder := crew[i]
			responder.health = member.health
			responder.occupy_vehicle(member.seat>=0,car,member.seat)
			responder.global_position = member.at
	if role=="patrol_police" and data.arrival<0.0:
		_route_patrol(data,serial*17,clock.seconds(),at)
	else:
		_route_response_car(data,at,clock.seconds())
	if data.arrival>=0.0:
		data.response_stop = car.global_position
	_dispatches.append(data)
	for note in ["probe","power"]:
		if phase.has(note):
			data["power_job" if note=="power" else note] = phase[note]
	if phase.has("post"):
		world.police_moves.man(data,int(phase.post),int(phase.slot))


func _free_unit(data: Dictionary, keep_car := false) -> void:
	for responder in data.crew:
		if is_instance_valid(responder):
			responder.queue_free()
	if is_instance_valid(data.car):
		data.car.siren_on = false
		if is_instance_valid(data.car.siren):
			data.car.siren.stop()
		if not keep_car:
			data.car.queue_free()


## Nur der Host zieht Einheiten ab. Früher tat das jeder für sich: Fehlte der Wagen bei einem Mitspieler schon,
## liefen die Meldungen des Hosts ins Leere ("Node not found: World/CountyPopulation/Response23").
func _dismiss(data: Dictionary) -> bool:
	if not multiplayer.is_server():
		return false
	var keep: bool = data.car.player_owned
	if not multiplayer.get_peers().is_empty():
		_dismiss_unit.rpc(data.serial,keep)
	_dismiss_unit(data.serial,keep)
	return true


@rpc("authority","call_remote","reliable")
func _dismiss_unit(serial: int, keep_car: bool) -> void:
	for data in _dispatches:
		if data.serial==serial:
			_free_unit(data,keep_car)
			_dispatches.erase(data)
			return


func _disembark(data: Dictionary) -> void:
	var car: Vehicle = data.car
	data.arrival = clock.seconds()
	data.returning = false
	data.chasing = false
	data.response_stop = car.global_position
	car.siren_on = false
	car._traffic_end()
	data.erase("recovery")
	data.erase("recovery_failures")
	data.blocked = 0.0
	for index in data.crew.size():
		var responder: Citizen = data.crew[index]
		if responder.health <= 0:
			continue
		responder.occupy_vehicle(false)
		responder.global_position = _response_door(car,index)
		responder.armed = false
		responder.response_look = Vector3.INF
		responder.navigation.clear()
		responder.nav_target = Vector3.INF


## Gasse: Von der nächsten Straße aus kommt kein Auto bis hierher. Dann geht die ganze Besatzung zu Fuß hinein.
const ALLEY_RANGE := 62.0
var _barred := {}


func car_barred(at: Vector3) -> bool:
	if not at.is_finite() or not city.infill or at.y<-2.0:
		return false
	var cell := Vector2i((_xy(at)*0.5).floor())
	if _barred.has(cell):
		return _barred[cell]
	if _barred.size()>400:
		_barred.clear()
	var here := _xy(at)
	var road: Dictionary = roads.travel.start_edge(here)
	var shut := false
	if not road.is_empty() and here.distance_to(road.at)>float(road.segment.width)*0.5+4.5 and here.distance_to(road.at)<90.0:
		var way: Vector2 = (here-road.at).normalized().orthogonal()*1.7
		shut = not (city.infill.clear(road.at,here) and city.infill.clear(road.at+way,here+way) and city.infill.clear(road.at-way,here-way))
	_barred[cell] = shut
	return shut


## Alle tot: Der Wagen bleibt leer stehen, gehört aber zu keinem Einsatz mehr.
func _desert(data: Dictionary) -> void:
	_dispatches.erase(data)
	var car: Vehicle = data.car
	if car.despawned:
		_free_unit(data)
		return
	if data.arrival<0.0 and not car.player_owned:
		_disembark(data)
		car.speed = 0.0
	_free_unit(data,true)
	data.crew = []
	data.empty_since = clock.seconds()
	_deserted.append(data)


## Nur der Host entscheidet, wann ein leerer Wagen verschwindet.
func _tidy_deserted(delta: float) -> void:
	_deserted_look -= delta
	if _deserted_look>0.0:
		return
	_deserted_look = 1.0
	_deserted = _deserted.filter(func(data): return _traffic_car_live(data.car) and not data.car.player_owned)
	if not multiplayer.is_server():
		return
	for data in _deserted:
		if (clock.seconds()-float(data.empty_since)>DESERTED_TIME or _deserted.size()>DESERTED_LIMIT) and not _unit_near_player(data):
			_clear_deserted(data.serial)
			if not multiplayer.get_peers().is_empty():
				_clear_deserted.rpc(data.serial)
			return


@rpc("authority","call_remote","reliable")
func _clear_deserted(serial: int) -> void:
	for data in _deserted+_dispatches:
		if data.serial==serial and data.crew.is_empty():
			_free_unit(data)
			_deserted.erase(data)
			_dispatches.erase(data)
			return


const ON_FOOT_RANGE := 17.0
const RAM_CHANCE := 15


## Verdächtiger zu Fuß: In Reichweite steigen alle sofort aus, auch wenn der Wagen kurz davor festhängt (vor
## dem Spieler, vor einem zweiten Streifenwagen). Bei gelben Sternen hält selten einer stattdessen drauf.
func _close_in(data: Dictionary, suspect: CharacterBody3D, known: bool, lead: Vector3, now: float, delta: float) -> bool:
	var car: Vehicle = data.car
	if data.has("ram_since"):
		_ram(data,suspect,now,delta)
		return true
	if not known or not lead.is_finite() or absf(lead.y-car.global_position.y)>9.0:
		data.halted = 0.0
		return false
	var left := _xy(car.global_position).distance_to(_xy(lead))
	data.halted = float(data.get("halted",0.0))+delta if absf(car.speed)<0.5 else 0.0
	if left<44.0 and left>13.0 and not data.has("ram_choice") and data.role in ["police","swat"] and not world.crime.nonlethal(data.peer):
		data.ram_choice = absi(hash([data.serial,"ram"]))%100<RAM_CHANCE
		if data.ram_choice and _ram_clear(car,suspect):
			data.ram_since = now
			return true
	if left<ON_FOOT_RANGE or left<44.0 and data.halted>1.0:
		car.speed = 0.0
		_disembark(data)
		return true
	return false


func _ram_clear(car: Vehicle, suspect: CharacterBody3D) -> bool:
	if absf(suspect.global_position.y-car.global_position.y)>2.0:
		return false
	var from := car.global_position+Vector3.UP*0.7
	var ray := PhysicsRayQueryParameters3D.create(from,Vector3(suspect.global_position.x,from.y,suspect.global_position.z),1,[car.get_rid(),suspect.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Gas geben, auf den Spieler zu. Der Wagen lenkt träge, man kann also ausweichen.
func _ram(data: Dictionary, suspect: CharacterBody3D, now: float, delta: float) -> void:
	var car: Vehicle = data.car
	for officer in data.crew:
		if is_instance_valid(officer) and officer.health>0:
			officer.pose_driver(delta)
	var here := _xy(car.global_position)
	var away := _xy(suspect.global_position)-here
	var forward := Vector2(-sin(car.rotation.y),-cos(car.rotation.y))
	var time := now-float(data.ram_since)
	if time>5.5 or suspect.health<=0 or time>1.0 and forward.dot(away)<-1.5 or data.get("ram_hit",false) and car.speed<2.0:
		_end_ram(data)
		return
	if not data.get("ram_hit",false):
		car.rotation.y = rotate_toward(car.rotation.y,atan2(-away.x,-away.y),(2.2 if car.speed<5.0 else 0.85)*delta)
		forward = Vector2(-sin(car.rotation.y),-cos(car.rotation.y))
		car.speed = move_toward(car.speed,17.0*clampf(forward.dot(away.normalized()),0.25,1.0),delta*9.0)
	else:
		car.speed = move_toward(car.speed,0.0,delta*14.0)
	var pace := car.speed
	var hit := _move_traffic_car(car,_traffic_destination(car,here+forward*pace*delta,true))
	var local := car.to_local(suspect.global_position)
	if not data.get("ram_hit",false) and pace>3.0 and absf(local.x)<1.35 and local.z>-3.0 and local.z<1.5 and absf(local.y)<2.2:
		data.ram_hit = true
		var push := Vector3(forward.x,0.32,forward.y)*pace*0.75
		if suspect.get_multiplayer_authority()==multiplayer.get_unique_id():
			_run_over(pace,push)
		elif multiplayer.is_server():
			_run_over.rpc_id(suspect.get_multiplayer_authority(),pace,push)
		return
	if hit and hit.get_collider() is Citizen and pace>1.5:
		hit.get_collider().hit_by_vehicle(car,Vector3(forward.x,0,forward.y),pace)
	elif hit and hit.get_normal().y<0.66 and hit.get_collider()!=suspect:
		_end_ram(data)


func _end_ram(data: Dictionary) -> void:
	data.erase("ram_since")
	data.car.speed = 0.0
	_disembark(data)


@rpc("authority","call_remote","reliable")
func _run_over(pace: float, push: Vector3) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03:
		return
	preload("res://field_audio.gd").play_at(self,&"object_impact",player.global_position,30.0,1.0,0.7)
	world.tumble._safe = 1.0
	world.tumble.knock(push*1.25,roundi(pace*2.0))


func _update_dispatch(data: Dictionary, delta: float, pedestrians: PackedVector2Array) -> void:
	var now: float = clock.seconds()
	var car: Vehicle = data.get("car") if is_instance_valid(data.get("car")) else null
	if not _traffic_car_live(car):
		_free_unit(data)
		_dispatches.erase(data)
		return
	var suspect := world.players.get_node_or_null(str(data.peer)) as CharacterBody3D
	var stars: int = world.crime.wanted(data.peer) if data.peer>0 else 0
	var mafia: bool = data.role=="mafia"
	if mafia and (not suspect or suspect.health<=0):
		if multiplayer.is_server():
			_end_mafia_pursuit(data.peer)
		return
	var wanted: bool = suspect!=null and (mafia or stars>0) and suspect.health>0
	if not data.crew.any(func(actor): return is_instance_valid(actor) and actor.health>0):
		_desert(data)
		return
	if data.has("fleeing") and data.arrival>=0.0:
		_medics_leave(data,now,delta)
		return
	if world.police_moves.controls(data,now,delta) or world.power.controls(data,now,delta,pedestrians):
		return
	if world.traffic_stops.controls(data):
		world.traffic_stops.tick_unit(data,delta,pedestrians)
		return
	if _update_mafia_conflict(data,delta):
		return
	if data.role in DEALER_POLICE_ROLES and _update_unit_dealer(data,delta):
		return
	if data.peer>0 and not wanted:
		if not data.has("dismissed_at"):
			data.dismissed_at = now
		if now-float(data.dismissed_at)>10.0 and not _unit_near_player(data) and _dismiss(data):
			return
		wanted = false
	else:
		data.erase("dismissed_at")
	var suspect_car: Node3D = world.field_site.occupied_car(data.peer) if wanted else null
	if suspect_car==car:
		suspect_car = null
	var sees_suspect := false
	for crew in data.crew:
		if wanted and crew.health>0 and _tracked_suspect(crew,suspect,suspect_car).is_finite():
			sees_suspect = true
			world.crime.spot(data.peer,suspect.global_position)
			if suspect_car and data.arrival>=0.0 and not car.wrecked and not car.player_owned:
				data.returning = true
			break
	var lead: Vector3 = suspect.global_position if mafia else world.crime.last_position(data.peer) if wanted else data.approach
	var contact: float = world.crime.lead_time(data.peer)
	# Flucht: Alle suchen das ungefähre Gebiet ab, jede zweite Einheit im Wagen, die anderen zu Fuß.
	var area: Vector3 = world.crime.search_area(data.peer) if wanted and not mafia else Vector3.INF
	var sweeping := area.is_finite()
	if sweeping:
		lead = area
		contact = now
	if multiplayer.is_server() and wanted and not mafia:
		var goal: Vector3 = world.crime.last_position(data.peer)
		if goal.is_finite() and _xy(car.global_position).distance_squared_to(_xy(goal))<38.0*38.0:
			world.crime.unit_on_scene(data.peer)
	# Solange sie am gemeldeten Haus suchen, steigen alle aus; Streife gefahren wird erst in der Flucht.
	var by_car: bool = sweeping and (int(data.serial)%2==0 and (world.crime.escape_left(data.peer)>=0.0 or not _search_site(area)) or is_instance_valid(suspect_car))
	# In einer Gasse nützt kein Wagen mehr etwas: alle steigen aus und laufen hinein.
	var alley: bool = wanted and not mafia and not is_instance_valid(suspect_car) and car_barred(lead)
	by_car = by_car and not alley
	if multiplayer.is_server() and wanted and not mafia and _should_relocate(data,lead,contact,now):
		_relocate_unit(data,lead,now)
		return
	# Am Unfall versperren oft die Wracks die Straße: das letzte Stück zu Fuß.
	if data.peer==0 and data.arrival<0.0 and data.role in ["police","medical","fire"] and not data.has("fleeing"):
		var left := _xy(car.global_position).distance_to(_xy(data.approach))
		if left<13.0 or left<45.0 and now-float(data.get("moved_at",now))>4.0:
			_disembark(data)
			return
	# Auch Unfallhilfe und Streifen dürfen nirgends hängen bleiben.
	if data.peer==0 and data.arrival<0.0 and not data.has("dealer_target") and not car.has_meta("post") \
		and (_should_relocate(data,data.approach,now,now) or data.role=="patrol_police" and not _anyone_within(car.global_position,PATROL_REACH)) and multiplayer.is_server():
		if data.role=="patrol_police" or data.has("fleeing"):
			_remove_unit(data.serial)
			if not multiplayer.get_peers().is_empty():
				_remove_unit.rpc(data.serial)
		else:
			_relocate_unit(data,data.approach,now)
		return
	if mafia and is_instance_valid(suspect_car) and not city.garage_at(suspect_car.global_position,true):
		var trailing: Vector3 = suspect_car.global_position+suspect_car.global_basis.z*(8.0+posmod(int(data.serial),3)*3.0)
		lead = Vector3(trailing.x,lead.y,trailing.z)
	var garage := city.garage_at(lead,true) as Node3D if lead.is_finite() else null
	if not garage and wanted and is_instance_valid(suspect_car) and now-contact<6.0:
		var covered: Node3D = city.garage_at(suspect_car.global_position)
		if covered and _xy(lead).distance_squared_to(_xy(suspect_car.global_position))<35.0*35.0:
			garage = covered
			lead = suspect_car.global_position
	if data.arrival < 0.0:
		if car.player_owned or car.wrecked or car.despawned:
			_disembark(data)
			data.target = data.crew.front().global_position
			return
		car.siren_on = not mafia and not data.role.begins_with("patrol")
		if alley and not garage and _xy(car.global_position).distance_to(_xy(lead))<ALLEY_RANGE:
			data.erase("ram_since")
			car.speed = 0.0
			_disembark(data)
			return
		if wanted and not mafia and not suspect_car and not garage and _close_in(data,suspect,sees_suspect or now-contact<4.0,lead,now,delta):
			return
		if wanted and suspect_car and (mafia or sees_suspect):
			if not data.chasing:
				data.next_route = 0.0
			data.chasing = true
		elif not suspect_car and data.chasing:
			data.chasing = false
			data.next_route = 0.0
		var recovering := _recover_response(data,lead,now,delta)
		var reroute_distance := 8.5 if data.chasing else 15.0
		var bypass := false
		if data.step<data.driving.size():
			var step: Dictionary = data.driving[data.step]
			bypass = step.get("bypass",false) or step.get("passing",false)
		var strategy_changed: bool = (data.chasing and data.has("response_stop")) or float(data.next_route)==0.0
		var search: bool = not mafia and wanted and not sees_suspect and not garage and is_instance_valid(suspect_car) and now-contact>6.0 or by_car
		if not recovering and not bypass and search and (not data.get("searching",false) or data.step>=data.driving.size()):
			_route_search_car(data,lead,now)
		elif not recovering and not bypass and not search and wanted and lead.is_finite() and now>=float(data.next_route) and (strategy_changed or data.get("searching",false) or (garage and data.get("garage_target")!=garage) or lead.distance_squared_to(data.approach)>reroute_distance*reroute_distance):
			_route_response_car(data,lead,now)
		var arrived := not recovering and _drive(data,delta,10.0 if by_car and data.get("searching",false) and _xy(car.global_position).distance_to(_xy(area))<75.0 else response_speed(data.role,data.chasing),pedestrians)
		var on_scene := car.global_position.distance_squared_to(data.approach)<48.0*48.0
		var park_and_walk: bool = not data.chasing and on_scene and not suspect_car and int(data.get("recovery_failures",0))>=4
		if arrived or park_and_walk:
			if data.has("fleeing"):
				car.speed = 0.0
			elif data.role.begins_with("patrol"):
				# An der Kreuzung eine Weile stehen und den Verkehr beobachten.
				if data.role=="patrol_police" and not data.has("post_until"):
					data.post_until = now+PATROL_POST+float(int(data.serial)%4)*4.0
					car.set_meta("post",true)
				if now<float(data.get("post_until",0.0)):
					car.speed = 0.0
					for responder in data.crew:
						responder.pose_driver(delta)
					return
				data.erase("post_until")
				car.remove_meta("post")
				var leg: int = int(data.get("patrol_leg",0))+1
				data.patrol_leg = leg
				if leg <= 5 or not _dismiss(data):
					_route_patrol(data,int(data.serial)*17+leg*13,now)
			elif search:
				_route_search_car(data,lead,now)
			elif is_instance_valid(suspect_car) and wanted and not garage:
				if now>=float(data.next_route):
					_route_response_car(data,lead,now)
			else:
				_disembark(data)
		if data.arrival<0.0 and not car.is_queued_for_deletion():
			if car.has_mafia_rails():
				_update_mafia_riders(data,suspect,suspect_car,now,delta)
			else:
				for responder in data.crew:
					_passenger_engagement(data,responder,suspect_car,now)
					responder.pose_driver(delta)
		return
	if data.role=="fire" and world.fires.near(data.approach,48.0).is_empty() and now-maxf(data.arrival,float(data.get("last_fire",0.0)))>14.0 and _dismiss(data):
		return
	if not wanted and now-data.arrival > (240.0 if data.role=="fire" else 65.0) and _dismiss(data):
		return
	car.blink(0,now)
	var can_reboard := wanted and not car.wrecked and not car.player_owned
	if mafia and not suspect_car:
		data.returning = false
	elif can_reboard and not data.returning and (mafia or _should_reboard(data,lead,now)):
		data.returning = true
	if data.returning:
		if can_reboard:
			_board_pursuit(data,now,delta,lead)
			return
		for index in data.crew.size():
			var officer: Citizen = data.crew[index]
			if is_instance_valid(officer.seated_car):
				officer.occupy_vehicle(false)
				officer.global_position = _response_door(car,index)
		data.returning = false
	for index in data.crew.size():
		var officer: Citizen = data.crew[index]
		if not clock.crowded_combat:
			_respond(data,officer,index,now,delta)
			continue
		var budget_delta: float = float(officer.get_meta("response_delta",0.0))+delta
		if (_resident_tick+officer.get_instance_id())%2>=_steps:
			officer.set_meta("response_delta",budget_delta)
			continue
		officer.set_meta("response_delta",0.0)
		_respond(data,officer,index,now,budget_delta)


## Hängt der Wagen fest (oder ist die Besatzung weit abgehängt), obwohl die Einheit weiß, wo der Spieler ist?
static func _route_length(route: Array) -> float:
	var total := 0.0
	for i in range(1,route.size()):
		total += (route[i-1].at as Vector2).distance_to(route[i].at)
	return total


func _should_relocate(data: Dictionary, lead: Vector3, contact: float, now: float) -> bool:
	var at := _xy(data.car.global_position)
	var known := lead.is_finite() and now-contact<12.0
	var gap := at.distance_to(_xy(lead)) if known else 0.0
	if data.arrival>=0.0:
		data.erase("moved_at")
		if gap<70.0 or data.crew.any(func(officer): return officer.health>0 and _xy(officer.global_position).distance_to(_xy(lead))<70.0):
			data.left_behind = now
		return now-float(data.get("left_behind",now))>LEFT_BEHIND_TIME
	data.left_behind = now
	if gap<22.0 or not data.has("moved_at") or at.distance_to(data.moved_from)>6.0:
		data.moved_from = at
		data.moved_at = now
		return false
	var near: bool = world.players.get_children().any(func(player): return _xy(player.global_position).distance_to(at)<45.0)
	return now-float(data.moved_at)>(STUCK_TIME_NEAR if near else STUCK_TIME)


func _anyone_within(at: Vector3, reach: float) -> bool:
	for player in world.players.get_children():
		if player.global_position.distance_squared_to(at)<reach*reach:
			return true
	return false


## Einheit auflösen und mit derselben Besatzung auf einer freien Straße neu losschicken.
func _relocate_unit(data: Dictionary, lead: Vector3, now: float) -> void:
	var crew: int = data.crew.filter(func(officer): return is_instance_valid(officer) and officer.health>0).size()
	_pending_units.append({"station":null,"at":lead,"departure":now+0.5,"role":data.role,"peer":data.peer,"subject":NodePath(),"crew":maxi(2,crew)})
	var serial: int = data.serial
	_remove_unit(serial)
	if not multiplayer.get_peers().is_empty():
		_remove_unit.rpc(serial)


@rpc("authority","call_remote","reliable")
func _remove_unit(serial: int) -> void:
	for unit in _dispatches:
		if unit.serial==serial:
			_free_unit(unit)
			_dispatches.erase(unit)
			return


func _scan_mafia_sightings() -> void:
	var now: float = clock.seconds()
	if now<_mafia_sighting_at:
		return
	_mafia_sighting_at = now+0.30
	var mafia := _dispatches.filter(func(unit): return unit.role=="mafia" and _traffic_car_live(unit.car))
	if mafia.is_empty():
		return
	for unit in _dispatches:
		if unit.role not in DEALER_POLICE_ROLES or not _traffic_car_live(unit.car) or _live_mafia_rivals(unit.get("mafia_rivals",[])):
			continue
		for officer: Citizen in unit.crew:
			if officer.health<=0 or world.security.is_subdued(officer):
				continue
			var enemy := _visible_mafia_unit(officer,mafia)
			if not enemy.is_empty():
				_publish_mafia_conflict(unit.serial,&"",enemy.serial)
				break
	for officer: Citizen in _cheat_npcs.values():
		if officer.get_meta("cheat_npc","")!="police" or officer.health<=0 or world.security.is_subdued(officer) or _live_mafia_rivals(officer.get_meta("mafia_rivals",[])):
			continue
		var enemy := _visible_mafia_unit(officer,mafia)
		if not enemy.is_empty():
			_publish_mafia_conflict(0,officer.name,enemy.serial)


func _visible_mafia_unit(officer: Citizen, units: Array) -> Dictionary:
	var from := officer.global_position+Vector3.UP*1.35
	var forward := -officer.global_basis.z
	var exclude: Array[RID] = [officer.get_rid()]
	var escort := officer.seated_car as Vehicle
	if is_instance_valid(escort):
		from = escort.to_global(Vector3(0,1.42,-0.65))
		forward = -escort.global_basis.z
		exclude.append_array(world.field_site._police_vehicle_exclusions(escort))
	var space := get_world_3d().direct_space_state
	var nearest := {}
	var reach := 47.0
	for unit in units:
		if not _live_mafia_rivals(unit.crew):
			continue
		var threats := PackedVector3Array()
		var car: Vehicle = unit.car
		if not car.wrecked and not car.player_owned:
			threats.append(car.global_position+Vector3.UP*1.24)
		for actor: Citizen in unit.crew:
			if actor.health>0 and (not is_instance_valid(actor.seated_car) or actor.is_mafia_rider()):
				threats.append(actor.global_position+Vector3.UP*1.18)
		for at in threats:
			var distance := from.distance_to(at)
			if distance>=reach:
				continue
			var ray_exclude := exclude.duplicate()
			ray_exclude.append_array(world.field_site._police_vehicle_exclusions(car))
			if Vision.sees(from,forward,at,reach,space,ray_exclude):
				reach = distance
				nearest = unit
	return nearest


func _publish_mafia_conflict(police_serial: int, officer_name: StringName, mafia_serial: int) -> void:
	_set_mafia_conflict(police_serial,officer_name,mafia_serial)
	if not multiplayer.get_peers().is_empty():
		_set_mafia_conflict.rpc(police_serial,officer_name,mafia_serial)


@rpc("authority","call_remote","reliable")
func _set_mafia_conflict(police_serial: int, officer_name: StringName, mafia_serial: int) -> void:
	var police := {}
	var mafia := {}
	for unit in _dispatches:
		if unit.serial==police_serial:
			police = unit
		elif unit.serial==mafia_serial:
			mafia = unit
	if mafia.is_empty():
		return
	var police_crew: Array
	if not police.is_empty():
		police.mafia_enemy = mafia_serial
		police.mafia_rivals = mafia.crew
		police_crew = police.crew
	else:
		var officer := get_node_or_null(NodePath(officer_name)) as Citizen
		if not is_instance_valid(officer):
			return
		officer.set_meta("mafia_enemy",mafia_serial)
		officer.set_meta("mafia_rivals",mafia.crew)
		police_crew = [officer]
	if not _live_mafia_rivals(mafia.get("mafia_rivals",[])):
		mafia.mafia_rivals = police_crew


func _live_mafia_rivals(crew: Array) -> bool:
	return crew.any(func(actor): return is_instance_valid(actor) and actor.health>0 and not actor.is_queued_for_deletion())


func _update_mafia_conflict(unit: Dictionary, delta: float) -> bool:
	var rivals: Array = unit.get("mafia_rivals",[])
	if not _live_mafia_rivals(rivals):
		unit.erase("mafia_rivals")
		unit.erase("mafia_enemy")
		return false
	if unit.arrival<0.0 or unit.crew.any(func(actor): return is_instance_valid(actor.seated_car)):
		_disembark(unit)
	for officer: Citizen in unit.crew:
		if officer.health>0:
			_fight_mafia_rival(officer,rivals,delta)
	return true


func _fight_mafia_rival(officer: Citizen, rivals: Array, delta: float) -> bool:
	var target: Citizen
	var best := INF
	for member in rivals:
		if not is_instance_valid(member) or member.health<=0 or member.is_queued_for_deletion():
			continue
		var rival := member as Citizen
		var distance := officer.global_position.distance_squared_to(rival.global_position)
		if distance<best:
			best = distance
			target = rival
	if not is_instance_valid(target):
		officer.remove_meta("mafia_enemy")
		officer.remove_meta("mafia_rivals")
		return false
	if world.security.pose_subdued(officer,delta):
		return true
	var now: float = clock.seconds()
	var at := target.global_position+Vector3.UP*1.05
	officer.armed = best<38.0*38.0 and _can_see(officer,at)
	officer.response_look = at if officer.armed else Vector3.INF
	if officer.armed and multiplayer.is_server() and officer.impact_left<=0.0 and now>=officer.next_response_action:
		officer.next_response_action = now+randf_range(0.9,1.4)*fire_pause(officer)
		world.field_site.queue_police_shot(officer,at,null)
	var motion := _follow_building_route(officer,target.global_position,4.0,delta,now) if not officer.armed or best>19.0*19.0 else Vector3.ZERO
	officer.pose(delta,motion,"Schusswechsel",false)
	return true


func _update_unit_dealer(unit: Dictionary, delta: float) -> bool:
	var action: StringName = unit.get("dealer_target",&"")
	var vendor = world.market.shady_dealers.get(action)
	if not is_instance_valid(vendor) or not vendor.hours_open or not vendor.pursued:
		unit.erase("dealer_target")
		if not multiplayer.is_server() or not _dealer_scan_due(unit.car):
			return false
		for officer: Citizen in unit.crew:
			if officer.health<=0 or world.security.is_subdued(officer):
				continue
			var seen := _visible_dealer(officer)
			if seen==&"":
				continue
			vendor = world.market.shady_dealers[seen]
			vendor.police_contact(unit.car.global_position if is_instance_valid(officer.seated_car) else officer.global_position)
			_set_unit_dealer(unit.serial,seen)
			if not multiplayer.get_peers().is_empty():
				_set_unit_dealer.rpc(unit.serial,seen)
			break
		if not unit.has("dealer_target"):
			return false
	for officer: Citizen in unit.crew:
		if officer.health>0 and not world.security.pose_subdued(officer,delta) and vendor.hours_open:
			_chase_dealer(officer,vendor,delta)
	return true


@rpc("authority","call_remote","reliable")
func _set_unit_dealer(serial: int, action: StringName) -> void:
	for unit in _dispatches:
		if unit.serial!=serial:
			continue
		unit.dealer_target = action
		if unit.arrival<0.0 or unit.crew.any(func(actor): return is_instance_valid(actor.seated_car)):
			_disembark(unit)
		break


func _update_police_dealer(officer: Citizen, delta: float) -> bool:
	var action: StringName = officer.get_meta("dealer_target",&"")
	var vendor = world.market.shady_dealers.get(action)
	if not is_instance_valid(vendor) or not vendor.hours_open or not vendor.pursued:
		officer.remove_meta("dealer_target")
		if not multiplayer.is_server() or not _dealer_scan_due(officer) or world.security.is_subdued(officer):
			return false
		action = _visible_dealer(officer)
		if action==&"":
			return false
		vendor = world.market.shady_dealers[action]
		vendor.police_contact(officer.global_position)
		_set_officer_dealer(officer.name,action)
		if not multiplayer.get_peers().is_empty():
			_set_officer_dealer.rpc(officer.name,action)
	if not world.security.pose_subdued(officer,delta):
		_chase_dealer(officer,vendor,delta)
	return true


@rpc("authority","call_remote","reliable")
func _set_officer_dealer(officer_id: StringName, action: StringName) -> void:
	var officer := get_node_or_null(NodePath(officer_id)) as Citizen
	if officer:
		officer.set_meta("dealer_target",action)


func _dealer_scan_due(observer: Node3D) -> bool:
	var now: float = clock.seconds()
	if now<float(observer.get_meta("next_dealer_scan",0.0)):
		return false
	observer.set_meta("next_dealer_scan",now+0.32)
	return true


func _visible_dealer(officer: Citizen) -> StringName:
	var car: Node3D = officer.seated_car
	var from := officer.global_position+Vector3.UP*1.35
	var forward := -officer.global_basis.z
	var exclude: Array[RID] = [officer.get_rid()]
	var reach := 30.0
	if is_instance_valid(car):
		if car.wrecked or car.player_owned:
			return &""
		from = car.to_global(Vector3(0,1.42,-0.65))
		forward = -car.global_basis.z
		exclude.append_array(world.field_site._police_vehicle_exclusions(car))
		reach = 43.0
	var space := get_world_3d().direct_space_state
	var best := &""
	for action in world.market.shady_dealers:
		var vendor = world.market.shady_dealers[action]
		if not vendor.hours_open or vendor.robbed or vendor.actor.health<=0:
			continue
		var point: Vector3 = vendor.actor.global_position+Vector3.UP*1.12
		var distance := from.distance_to(point)
		if distance<reach and Vision.sees(from,forward,point,reach,space,exclude):
			best = action
			reach = distance
	return best


func _chase_dealer(officer: Citizen, vendor: Node3D, delta: float) -> void:
	var at: Vector3 = vendor.actor.global_position
	var motion := _follow_building_route(officer,at,4.7,delta,clock.seconds())
	officer.armed = false
	officer.response_look = at+Vector3.UP
	officer.pose(delta,motion,"Verfolgt den Händler",false)
	if not multiplayer.is_server():
		return
	var distance := officer.global_position.distance_to(at)
	if distance<45.0 and _can_see(officer,at+Vector3.UP*1.12):
		vendor.police_contact(officer.global_position)
		if distance<1.7:
			vendor.arrest()


func _unit_near_player(data: Dictionary) -> bool:
	for player in world.players.get_children():
		if data.car.global_position.distance_squared_to(player.global_position)<90.0*90.0:
			return true
		for crew in data.crew:
			if is_instance_valid(crew) and crew.health>0 and crew.global_position.distance_squared_to(player.global_position)<90.0*90.0:
				return true
	return false


func _should_reboard(data: Dictionary, lead: Vector3, now: float) -> bool:
	if not lead.is_finite() or now-data.arrival<2.8 or _xy(data.approach).distance_squared_to(_xy(lead))<24.0*24.0:
		return false
	var reach := 110.0 if data.role!="mafia" and car_barred(lead) else 38.0
	for officer in data.crew:
		if officer.health>0 and _xy(officer.global_position).distance_squared_to(_xy(lead))<reach*reach:
			return false
	return true


func _update_mafia_riders(data: Dictionary, suspect: CharacterBody3D, suspect_car: Node3D, now: float, delta: float) -> void:
	var car: Vehicle = data.car
	var moving := absf(car.speed)>0.8
	var stopped := 0.0 if moving else float(data.get("rail_stop_time",0.0))+delta
	data.rail_stop_time = stopped
	var driver: Citizen = car.traffic_driver
	if not is_instance_valid(driver) or driver.health<=0:
		for member: Citizen in data.crew:
			if member.health>0 and member.seated_car==car:
				driver = member
				car.traffic_driver = member
				member.seat_side = 0
				break
		if not is_instance_valid(driver) or driver.health<=0:
			_disembark(data)
			return
	driver.pose_driver(delta)
	var seat := 0
	for rider: Citizen in data.crew:
		if rider==driver or rider.health<=0:
			continue
		seat += 1
		var step := _response_door(car,seat)
		if stopped>0.40 and rider.seated_car==car:
			rider.occupy_vehicle(false)
			rider.global_position = step
			rider.armed = false
			rider.response_look = Vector3.INF
		if moving and not is_instance_valid(rider.seated_car) and rider.global_position.distance_squared_to(step)<3.2*3.2:
			rider.occupy_vehicle(true,car,seat)
		if not is_instance_valid(rider.seated_car):
			var motion := _follow_building_route(rider,step,4.7,delta,now) if moving else Vector3.ZERO
			rider.pose(delta,motion,"Hält sich am Transporter",false)
			continue
		rider.seat_side = seat
		var aim := Vector3.INF
		if moving and data.chasing and is_instance_valid(suspect_car) and not suspect_car.wrecked:
			var at: Vector3 = suspect_car.driver_position()+suspect_car.global_basis.y*0.46
			var from := car.mafia_rail_shot_origin(seat)
			var local := car.to_local(at)
			if local.z<3.0 and from.distance_squared_to(at)<48.0*48.0:
				var ray := PhysicsRayQueryParameters3D.create(from,at,1,world.field_site._police_vehicle_exclusions(car))
				var hit := get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or hit.get("collider")==suspect_car:
					aim = at
		rider.armed = aim.is_finite()
		rider.response_look = aim
		rider.pose_driver(delta)
		if multiplayer.is_server() and rider.armed and now>=rider.next_response_action:
			rider.next_response_action = now+randf_range(0.8,1.35)
			world.field_site.queue_police_shot(rider,aim,suspect,car)


func _passenger_engagement(data: Dictionary, officer: Citizen, suspect_car: Node3D, now: float) -> void:
	if officer.seat_side!=1 or officer.health<=0 or not is_instance_valid(officer.seated_car):
		return
	var car: Vehicle = data.car
	var target := Vector3.INF
	if data.chasing and is_instance_valid(suspect_car) and not suspect_car.wrecked:
		var local := car.to_local(suspect_car.global_position)
		if local.z<7.0 and local.x>-7.0 and local.length_squared()<43.0*43.0:
			if now>=float(data.get("wheel_sight_at",0.0)):
				data.wheel_sight_at = now+0.14
				data.wheel_target = world.field_site.police_wheel_target(car,suspect_car)
			target = data.get("wheel_target",Vector3.INF)
	officer.armed = target.is_finite()
	officer.response_look = target
	if officer.armed and multiplayer.is_server() and officer.can_fire_on_sight(suspect_car.get_instance_id(), now) and now>=officer.next_response_action:
		officer.next_response_action = now+randf_range(0.7,1.25)*fire_pause(officer)
		# Refresh the wheel ray at the instant of the shot, since both vehicles are moving.
		target = world.field_site.police_wheel_target(car,suspect_car)
		if target.is_finite():
			world.field_site.queue_police_shot(officer,target,null,car)


func _route_response_car(data: Dictionary, at: Vector3, now: float) -> void:
	if not at.is_finite():
		return
	data.approach = at
	data.next_route = now+(0.85 if data.chasing else 1.5)
	var car: Vehicle = data.car
	data.searching = false
	var garage: Node3D = city.garage_at(at,true)
	var current_garage: Node3D = city.garage_at(car.global_position)
	data.garage_target = garage
	if garage or current_garage:
		var route: Array[Dictionary] = []
		if current_garage and current_garage!=garage:
			for point in current_garage.parking_route(car.global_position,at):
				route.append(_garage_waypoint(point))
		var from := car.global_position if route.is_empty() else Vector3(route.back().at.x,0.09,route.back().at.y)
		if garage and current_garage!=garage:
			var mouth: Vector3 = garage.to_global(Vector3(garage.parking_ramp.get_center().x,0.085,garage.parking_ramp.end.y+3.1))
			route.append_array(roads.travel.route(_xy(from),_xy(mouth)))
			route.append(_garage_waypoint(mouth))
			from = mouth
		if garage:
			for point in garage.parking_route(from,at,true):
				route.append(_garage_waypoint(point))
		else:
			route.append_array(roads.travel.route(_xy(from),_xy(at)))
		data.driving = route
		data.step = 0
		data.committed = false
		return
	if _route_off_road(data,at,now):
		return
	var destination := _xy(at)
	var stop := {}
	if not data.chasing and not String(data.get("role","")).begins_with("patrol"):
		stop = _response_stop(car,at)
	data.erase("response_stop")
	if not stop.is_empty():
		data.response_stop = stop.at
		destination = stop.approach
	var route: Array[Dictionary] = roads.travel.route(_xy(car.global_position),destination)
	if not stop.is_empty():
		# Liegt der Halteplatz auf der falschen Straßenseite, führt der Weg um den halben Bezirk.
		var direct: float = _xy(car.global_position).distance_to(_xy(at))
		if _route_length(route)>direct*3.0+140.0:
			var plain: Array[Dictionary] = roads.travel.route(_xy(car.global_position),_xy(at))
			if _route_length(plain)>direct*3.0+140.0:
				# Die Straße vor dem Haus ist kaum zu erreichen: an der besten Ecke daneben halten.
				for i in 8:
					var corner: Array[Dictionary] = roads.travel.route(_xy(car.global_position),_xy(at)+Vector2.from_angle(i*TAU/8.0)*34.0)
					if corner.size()>1 and _route_length(corner)<_route_length(plain):
						plain = corner
			if _route_length(plain)<_route_length(route)*0.6:
				route = plain
				stop = {}
				data.erase("response_stop")
	if not stop.is_empty():
		route.append(_car_waypoint(stop.at))
	data.driving = route
	data.step = 0
	data.committed = false
	data.obstacle_id = 0
	data.obstacle_scan = 0.0


## Der Flüchtige ist abseits der Straße (oder der Wagen selbst): quer über das Gelände hinterher.
## false: Auf der Straße geht es besser.
func _route_off_road(data: Dictionary, at: Vector3, now: float) -> bool:
	if String(data.get("role","")).begins_with("patrol") and not data.chasing:
		return false
	var here := _xy(data.car.global_position)
	var goal := _xy(at)
	var direct := here.distance_to(goal)
	if direct<6.0 or absf(at.y-_ground(goal).y)>3.5:
		return false
	var edge: Dictionary = roads.travel.start_edge(goal)
	var own: Dictionary = roads.travel.start_edge(here)
	if edge.is_empty() or own.is_empty():
		return false
	var off: float = edge.at.distance_to(goal)-float(edge.segment.width)
	var astray: float = own.at.distance_to(here)-float(own.segment.width)
	var wanted: bool = off>4.0 or astray>6.0
	if not data.chasing:
		# Zu Fuß Flüchtende: Nur hinfahren, wenn es von der Straße aus weit wäre.
		wanted = off>32.0 and not city.nearest_building(at,2.0) or astray>14.0 and off>8.0
	elif not wanted and direct<95.0:
		# Um den Block herum wäre der Weg viel länger als an den Häusern vorbei.
		wanted = _route_length(roads.travel.route(here,goal))>direct*2.6+30.0
	if not wanted:
		return false
	var aim := goal
	if direct>rough.REACH:
		# Erst auf der Straße so nah wie möglich heran; ist er schon neben der Straße, geradeaus weiter.
		if astray<6.0 and own.at.distance_to(edge.at)>45.0:
			return false
		aim = here.move_toward(goal,rough.REACH*0.8)
	if rough.busy():
		data.next_route = now+0.05
		return not data.driving.is_empty() and data.step<data.driving.size() and data.driving[data.step].get("rough",false)
	var points: PackedVector2Array = rough.plan(here,aim,0.0 if data.chasing or aim!=goal else 11.0)
	if points.is_empty():
		return false
	var route: Array[Dictionary] = []
	for point in points:
		route.append({"at":point,"controlled":false,"east":false,"turn":0,"rough":true})
	data.driving = route
	data.step = 0
	data.committed = false
	data.obstacle_id = 0
	data.obstacle_scan = 0.0
	data.erase("response_stop")
	return true


func _garage_waypoint(at: Vector3) -> Dictionary:
	var result := _car_waypoint(at)
	result.deck = at.y
	return result


func _route_search_car(data: Dictionary, lead: Vector3, now: float) -> void:
	if not lead.is_finite():
		return
	var index := int(data.get("search_leg",0))
	data.search_leg = index+1
	var angle := index*TAU/5.0+float(data.get("serial",0))*0.72
	var around := _ground(_xy(lead)+Vector2.from_angle(angle)*(23.0+float(index%3)*16.0))
	_route_response_car(data,around,now)
	data.searching = true


func _response_stop(car: Vehicle, incident: Vector3) -> Dictionary:
	var road: Dictionary = roads.travel.start_edge(_xy(incident))
	if road.is_empty():
		return {}
	var forward: Vector2 = road.direction
	var normal := Vector2(-forward.y,forward.x)
	var side := -1.0 if normal.dot(_xy(incident)-road.at)<0.0 else 1.0
	var shoulder := maxf(2.6,float(road.segment.width)-1.24)
	for lane in [side,-side]:
		for gap in [0.0,-9.0,9.0,-18.0,18.0,-28.0,28.0]:
			var approx: Vector2 = road.at+forward*gap
			var edge: Dictionary = roads.travel.start_edge(approx)
			if edge.is_empty() or approx.distance_to(edge.at)>5.0:
				continue
			var tangent: Vector2 = edge.direction
			if tangent.dot(forward)<0.0:
				tangent = -tangent
			var offset := Vector2(-tangent.y,tangent.x)*float(lane)
			var at := _ground(edge.at+offset*shoulder)
			if _dispatches.any(func(unit):
				return unit.car!=car and unit.has("response_stop") and _xy(unit.response_stop).distance_squared_to(_xy(at))<8.25*8.25):
				continue
			var travel := tangent*float(lane)
			var rotation := Basis(Vector3.UP,atan2(-travel.x,-travel.y))
			if not SpawnSpace.clear_at(self,Transform3D(rotation,at),world.players,car):
				continue
			return {"at":at,"approach":edge.at-travel*5.8}
	return {}


func _recover_response(data: Dictionary, lead: Vector3, now: float, delta: float) -> bool:
	var car: Vehicle = data.car
	if not data.has("recovery"):
		if float(data.get("blocked",0.0))<0.72:
			return false
		if now<float(data.get("retry_recovery_at",0.0)):
			return true
		var course := _response_escape(car,lead)
		if course.is_empty():
			data.recovery_failures = int(data.get("recovery_failures",0))+1
			data.retry_recovery_at = now+0.38
			return true
		data.recovery = course
	var recovery: Dictionary = data.recovery
	var at := _xy(car.global_position)
	var offset: Vector2 = recovery.at-at
	var reverse: bool = recovery.reverse
	var travel := offset.normalized()
	if offset.length()>0.35:
		var yaw := atan2(travel.x,travel.y) if reverse else atan2(-travel.x,-travel.y)
		var pose := car.global_transform
		pose.basis = Basis(Vector3.UP,lerp_angle(car.global_rotation.y,yaw,minf(1.0,delta*1.6)))
		if not car.test_move(pose,Vector3.ZERO,null,0.001,true):
			car.global_transform = pose
		car.speed = -4.4 if reverse else 3.8
		var destination := _traffic_destination(car,at.move_toward(recovery.at,absf(car.speed)*delta))
		_move_traffic_car(car,destination)
	var progress := at.distance_to(_xy(car.global_position))
	recovery.stalled = float(recovery.stalled)+delta if progress<delta*0.55 else 0.0
	if offset.length()<=0.35 or recovery.stalled>0.36:
		data.erase("recovery")
		car.speed = 0.0
		if recovery.stalled<=0.36:
			data.blocked = 0.0
			data.erase("recovery_failures")
			_route_response_car(data,lead,now)
		else:
			data.recovery_failures = int(data.get("recovery_failures",0))+1
	return true


func _response_escape(car: Vehicle, lead: Vector3) -> Dictionary:
	var from := _xy(car.global_position)
	var back := _xy(car.global_basis.z).normalized()
	var side := Vector2(-back.y,back.x)
	var road: Dictionary = roads.travel.start_edge(from)
	var toward: Vector2 = from.direction_to(road.get("at",_xy(lead)))
	var best := -INF
	var escape := {}
	for motion: Vector2 in [back+side*0.56,back-side*0.56,back,side,-side,-back+side*0.74,-back-side*0.74]:
		var heading := motion.normalized()
		var trace := KinematicCollision3D.new()
		var hit := car.test_move(car.global_transform,Vector3(heading.x,0,heading.y)*4.0,trace)
		var clearance := _xy(trace.get_travel()).length() if hit else 4.0
		if clearance<0.80:
			continue
		var reverse := heading.dot(back)>0.0
		var score := clearance+toward.dot(heading)*1.3+(0.46 if reverse else 0.0)
		if score>best:
			best = score
			escape = {"at":from+heading*(clearance-0.18),"reverse":reverse,"stalled":0.0}
	return escape


func _board_pursuit(data: Dictionary, now: float, delta: float, lead: Vector3) -> void:
	var car: Vehicle = data.car
	var driver: Citizen
	var everyone := true
	var seat := 0
	for officer in data.crew:
		if officer.health<=0:
			continue
		if driver == null:
			driver = officer
		if world.security.pose_subdued(officer,delta):
			everyone = false
			continue
		var door := _response_door(car,seat)
		if not is_instance_valid(officer.seated_car):
			if officer.global_position.distance_to(door)<1.55:
				officer.armed = false
				officer.occupy_vehicle(true,car,seat)
			else:
				everyone = false
				var movement := _follow_building_route(officer,door,4.7,delta,now)
				officer.pose(delta,movement,"Zum Rettungswagen" if data.has("fleeing") and data.role.ends_with("medical") else "Zum Streifenwagen",false)
		if is_instance_valid(officer.seated_car):
			officer.seat_side = seat
			officer.pose_driver(delta)
		seat += 1
	if everyone and driver:
		car.traffic_driver = driver
		data.arrival = -1.0
		data.returning = false
		data.chasing = true
		_route_response_car(data,lead,now)


func _follow_building_route(actor: Citizen, goal: Vector3, speed: float, delta: float, now: float) -> Vector3:
	if actor.impact_left>0.0:
		actor.navigation.clear()
		return Vector3.ZERO
	var crossing := false
	if not actor.navigation.is_empty():
		var current: Dictionary = actor.navigation.front()
		crossing = current.get("stair",false) or ((is_instance_valid(current.door) or current.has("tower")) and actor.global_position.distance_squared_to(current.p)<4.0)
	var moved := actor.nav_target.distance_squared_to(goal)>2.35*2.35 or absf(actor.nav_target.y-goal.y)>1.25
	if actor.navigation.is_empty() or (now>=actor.nav_retry and moved and not crossing):
		var building := _pursuit_building(goal)
		var origin := _pursuit_building(actor.global_position)
		var garage: Node3D = city.garage_at(goal)
		var in_garage: Node3D = city.garage_at(actor.global_position)
		actor.navigation.clear()
		var plot_way: Array[Dictionary] = world.plots.route(actor.global_position,goal) if world.plots else []
		if not plot_way.is_empty():
			actor.navigation.append_array(plot_way)
		elif garage or in_garage:
			var owner := garage if garage else in_garage
			for point in owner.parking_route(actor.global_position,goal,garage!=null):
				actor.navigation.append({"p":point,"door":null,"outdoor":false})
			if not garage:
				actor.navigation.append({"p":goal,"door":null,"outdoor":true})
		elif origin and origin!=building and origin.pursuit_contains(actor.global_position):
			actor.navigation.append_array(origin.pursuit_route(actor.global_position,goal))
			if building and building.pursuit_contains(goal):
				# Continue from the origin's last exterior waypoint.
				actor.navigation.pop_back()
				actor.navigation.append_array(building.pursuit_route(actor.navigation.back().p,goal))
		elif building:
			actor.navigation.append_array(building.pursuit_route(actor.global_position,goal))
		else:
			actor.navigation.append({"p":goal,"door":null,"outdoor":true})
		# In der Altstadt außen herum statt gegen die Hauswand.
		var start: Dictionary = actor.navigation.front() if not actor.navigation.is_empty() else {}
		if start.get("outdoor",false) and city.infill:
			var bends: PackedVector2Array = city.infill.route(_xy(actor.global_position),_xy(start.p))
			for i in range(bends.size()-1,-1,-1):
				actor.navigation.push_front({"p":_ground(bends[i]),"door":null,"outdoor":true})
		if actor.navigation.size()>2 and actor.navigation.back().get("outdoor",false) and origin and city.infill:
			var out: Vector3 = actor.navigation[-2].p
			var bends: PackedVector2Array = city.infill.route(_xy(out),_xy(goal))
			for spot in bends:
				actor.navigation.insert(actor.navigation.size()-1,{"p":_ground(spot),"door":null,"outdoor":true})
		actor.nav_target = goal
		actor.nav_retry = now+0.65
		actor.nav_blocked = 0.0
	var waypoint: Dictionary = actor.navigation.front()
	var at: Vector3 = waypoint.p
	var distance := _xy(actor.global_position).distance_to(_xy(at))
	var door: Node3D = waypoint.door if is_instance_valid(waypoint.door) else null
	if waypoint.has("tower") and not is_instance_valid(waypoint.tower):
		# Das Haus der Altstadt ist inzwischen abgebaut (city_infill.gd). Ein Aufruf darauf stürzt ohne Debugger ab.
		actor.navigation.clear()
		actor.nav_retry = 0.0
		return Vector3.ZERO
	if waypoint.has("tower") and distance<3.0:
		door = waypoint.tower.tower_door(waypoint.floor,waypoint.key)
	var has_door := is_instance_valid(door)
	if has_door and not door.opened:
		var alignment: Vector3 = door.to_local(actor.global_position)
		if absf(alignment.x)<0.38 and absf(alignment.z)<2.85 and absf(alignment.y)<0.50:
			if actor.uniform:
				if actor.get_meta("breaching",false):
					actor.strike = 0.26
				world.field_site.interiors.open_response_door(door)
			else:
				_open_door(door)
	var outdoor: bool = waypoint.get("outdoor",false)
	var target := at
	if outdoor:
		var ahead := _xy(actor.global_position).move_toward(_xy(at),0.38)
		var surface := _walk_surface(Vector3(ahead.x,actor.global_position.y,ahead.y))
		target.y = surface.y if distance<0.20 else actor.global_position.y+(surface.y-actor.global_position.y)*maxf(1.0,distance/0.38)
	var movement := actor.walk_to(target,speed,delta)
	var arrival_radius := 0.22 if has_door or waypoint.get("stair",false) else 0.39
	if distance<arrival_radius and (outdoor or absf(actor.global_position.y-at.y)<0.36):
		actor.navigation.pop_front()
		actor.nav_blocked = 0.0
	else:
		var advance := movement.dot(actor.global_position.direction_to(target))
		actor.nav_blocked = maxf(0.0,actor.nav_blocked+(delta if advance<speed*delta*0.19 else -delta*2.0))
		if actor.nav_blocked>0.38 and not waypoint.get("avoid_car",false) and _walk_around_vehicle(actor,at):
			actor.nav_blocked = 0.0
		elif actor.nav_blocked>1.3:
			actor.navigation.clear()
	return movement


var _sidestep_frame := -1


## An Möbeln oder einer Mauerkante hängen geblieben: an ihr entlang, bis der Weg zum nächsten Punkt frei ist.
func _sidestep(actor: Citizen, waypoint: Vector3) -> bool:
	# 128 Probeschritte: höchstens einer je Bild, die anderen kommen im nächsten dran.
	if actor.nav_blocked<0.75 or _sidestep_frame==Engine.get_physics_frames():
		return false
	var now := Engine.get_physics_frames()
	if now<int(actor.get_meta("sidestep_at",0)):
		return false
	actor.set_meta("sidestep_at",now+12)
	_sidestep_frame = Engine.get_physics_frames()
	var best := Vector3.INF
	var shortest := INF
	var toward := (waypoint-actor.global_position).slide(Vector3.UP).normalized()
	for reach: float in [0.7,1.3,2.1,3.0]:
		for i in 16:
			var step := toward.rotated(Vector3.UP,TAU*i/16.0)*reach
			if actor.test_move(actor.global_transform,step):
				continue
			var from := actor.global_transform.translated(step)
			var onward := (waypoint-from.origin).slide(Vector3.UP)
			var length := reach+onward.length()
			if length<shortest and not actor.test_move(from,onward.limit_length(2.6)):
				shortest = length
				best = from.origin
		if best.is_finite():
			break
	if not best.is_finite():
		return false
	actor.navigation.push_front({"p":best,"door":null,"outdoor":false,"avoid_car":true})
	return true


func _walk_around_vehicle(actor: Citizen, waypoint: Vector3) -> bool:
	var current := actor.global_position
	var flat := (waypoint-current).slide(Vector3.UP)
	var obstruction := KinematicCollision3D.new()
	if not actor.test_move(actor.global_transform,flat.limit_length(1.7),obstruction):
		return false
	var car := obstruction.get_collider() as Node3D
	if not car or not car.is_in_group("county_vehicle"):
		return _sidestep(actor,waypoint)
	var start := car.to_local(current)
	var side := signf(start.x) if absf(start.x)>0.12 else actor.avoidance_side
	var width := maxf(absf(start.x),1.48)
	for direction: float in [1.0,-1.0]:
		var nose := 2.45*direction
		var clear := car.to_global(Vector3(side*width,start.y,nose))
		var around := car.to_global(Vector3(-side*width,start.y,nose))
		var pose := actor.global_transform
		if actor.test_move(pose,clear-current):
			continue
		pose.origin = clear
		if actor.test_move(pose,around-clear):
			continue
		var blocked := car.to_local(waypoint)
		if absf(blocked.x)<1.17 and absf(blocked.z)<2.13 and actor.navigation.size()>1:
			actor.navigation.pop_front()
		actor.navigation.push_front({"p":around,"door":null,"outdoor":false,"avoid_car":true})
		actor.navigation.push_front({"p":clear,"door":null,"outdoor":false,"avoid_car":true})
		return true
	return false


func _pursuit_building(point: Vector3) -> Node3D:
	var building: Node3D = city.nearest_building(point,2.85)
	if building and (building.pursuit_contains(point) or building.inside_footprint(point,1.30)):
		return building
	return null


func _pursuit_same_floor(from: Vector3, to: Vector3) -> bool:
	if absf(from.y-to.y)>1.28:
		return false
	var building := _pursuit_building(to)
	if building and building.pursuit_contains(to) and building.pursuit_contains(from):
		return building.floor_for(from)==building.floor_for(to)
	return true


func _pursuit_same_area(from: Vector3, to: Vector3) -> bool:
	var building := _pursuit_building(to)
	if not building or not building.pursuit_contains(to):
		return not building or not building.pursuit_contains(from)
	return building.pursuit_contains(from) and building.balcony_at(from)==building.balcony_at(to)


func _balcony_assignment(data: Dictionary, index: int, site: Node3D) -> String:
	var units: Array[Dictionary] = []
	for unit in _dispatches:
		if unit.peer==data.peer and unit.arrival>=0.0 and _response_available(unit):
			units.append(unit)
	var center := site.global_position
	units.sort_custom(func(a,b): return center.distance_squared_to(a.car.global_position)<center.distance_squared_to(b.car.global_position))
	var position := 0
	for unit in units:
		for member in unit.crew.size():
			if not is_instance_valid(unit.crew[member]) or unit.crew[member].health<=0:
				continue
			if unit==data and member==index:
				if position<5:
					return ["breach","window","room","entrance","driver"][position]
				return "driver" if member==0 else "entrance"
			position += 1
	return "entrance"


## Nah genug für den Schlagstock? Bei Leuten ohne Tote immer, sonst nur, wenn der andere keine Waffe zieht.
func _baton_range(officer: Citizen, suspect: CharacterBody3D, peer: int, gentle: bool, now: float) -> bool:
	if not suspect or world.brawl.fights.has(peer) or world.tumble.active(peer) or suspect.car_pose>0.03 or suspect.health<=0 or not world.brawl.fair(officer) \
		or officer.global_position.distance_to(suspect.global_position-Vector3.UP*0.85)>2.1 or not gentle and suspect.has_drawn_firearm():
		return false
	if now<float(officer.get_meta("baton_at",0.0)):
		return false
	officer.set_meta("baton_at",now+1.1)
	return randf()<(0.8 if gentle else 0.4)


func _respond(data: Dictionary, officer: Citizen, index: int, now: float, delta: float) -> void:
	if officer.health<=0 or officer.impact_left>0.0:
		officer.armed = false
		officer.response_look = Vector3.INF
		officer.pose(delta,Vector3.ZERO,"",false)
		return
	if world.security.pose_subdued(officer,delta):
		return
	if data.role=="fire":
		if not world.fires.fight(data,officer,index,now,delta):
			world.fires._nozzle(officer,false)
			officer.response_look = Vector3.INF
			officer.pose(delta,Vector3.ZERO,"Räumt auf",false)
		return
	var subject := get_node_or_null(data.subject) as Citizen if not data.subject.is_empty() else null
	var suspect := world.players.get_node_or_null(str(data.peer)) as CharacterBody3D if not data.has("dismissed_at") and (data.role=="mafia" or world.crime.wanted(data.peer)>0) else null
	# Einbruch ohne bekannten Toten: Taser statt Pistole.
	var gentle: bool = suspect!=null and data.role=="police" and (world.crime.nonlethal(data.peer) or world.traffic_stops.phase(data.peer) in [world.traffic_stops.ARREST,world.traffic_stops.STUN])
	world.traffic_stops._taser(officer,gentle)
	var target: Vector3 = data.target
	var duty := ""
	officer.set_meta("breaching",false)
	target += data.car.global_basis.x*(index*1.55)
	var sweep := Vector3.INF
	officer.armed = false
	officer.response_look = Vector3.INF
	if index==0 and not suspect and hunted_near(officer.global_position,HUNT_POLICE)==0 and data.role in ["police","swat","military"] and (not subject or subject.health<=0 or not _fight_rival(subject)):
		if _collect_scene_evidence(officer,data,now,delta):
			return
	if officer.health > 0 and data.role == "medical" and subject != null and subject.health > 0:
		target = subject.global_position
		if multiplayer.is_server() and officer.global_position.distance_to(target) < 2.1:
			if subject.health < 100:
				subject.health = 100
				publish_actor(subject)
			var subject_id := subject.get_instance_id()
			_fights = _fights.filter(func(f): return subject_id not in [f.first,f.second])
	if officer.health > 0 and data.role in ["police","swat","military","mafia"] and now-data.arrival > (0.15 if data.role=="mafia" else 0.35):
		var visible_point := Vector3.INF
		var same_floor := true
		if suspect and suspect.health > 0:
			visible_point = _tracked_suspect(officer,suspect)
			var last: Vector3 = suspect.global_position if data.role=="mafia" else world.crime.last_position(data.peer)
			if last.is_finite():
				target = last-Vector3.UP*0.82
			if visible_point.is_finite():
				world.crime.spot(data.peer,suspect.global_position)
				var shape: CapsuleShape3D = suspect.collider.shape
				target = suspect.collider.global_position-Vector3.UP*(shape.height*0.5-0.045)
				same_floor = _pursuit_same_floor(officer.global_position,target)
		elif subject and subject.health > 0 and _fight_rival(subject):
			var point := subject.global_position+Vector3.UP
			if _can_see(officer,point):
				visible_point = point
			target = subject.global_position
			same_floor = _pursuit_same_floor(officer.global_position,target)
		var post := Vector3.INF
		if suspect and same_floor and not gentle and not is_instance_valid(officer.seated_car):
			post = world.cover.tend(officer,suspect,visible_point,now)
		officer.response_look = visible_point
		officer.armed = same_floor and visible_point.is_finite() and visible_point.distance_to(officer.global_position)<32.0
		if suspect and not gentle and not visible_point.is_finite() and data.role!="medical" and multiplayer.is_server() and not is_instance_valid(officer.seated_car) and suspect.car_pose<0.03:
			world.field_site.guess_shot(officer,suspect,now-world.crime.lead_time(data.peer),now)
			var guess: Array = officer.get_meta("guessing",[])
			if not guess.is_empty() and now<float(guess[0]):
				officer.response_look = guess[1]
				officer.armed = true
		var site := _pursuit_building(target) if suspect else null
		var balcony: Node3D = site.balcony_at(target) if site else null
		if post.is_finite():
			target = post
			if not visible_point.is_finite():
				# Hinter der Ecke: Waffe oben, Blick dorthin, wo er zuletzt stand.
				officer.response_look = world.cover.watching(officer)
				officer.armed = true
		elif suspect and data.role!="mafia" and not visible_point.is_finite():
			sweep = _officer_sweep(officer,world.crime.search_area(data.peer),int(data.serial),index,now)
			if sweep.is_finite():
				target = sweep
		if suspect and not post.is_finite() and not sweep.is_finite() and not visible_point.is_finite() and not site and officer.global_position.distance_squared_to(target)<22.0*22.0 and now-world.crime.lead_time(data.peer)>4.5:
			var heading := float(int(data.serial)+index)*0.93+floorf(now/8.0)*1.5
			target = _pavement(_xy(target)+Vector2.from_angle(heading)*(4.0+float(index%3)*2.8))
		var assignment := _balcony_assignment(data,index,site) if balcony and not post.is_finite() else ""
		duty = {"breach":"Öffnet Balkontür","window":"Deckt Fenster","room":"Sichert den Raum","entrance":"Sichert den Eingang","driver":"Sichert Fahrzeug"}.get(assignment,"")
		if assignment=="driver" and not data.car.wrecked and not data.car.player_owned:
			target = _response_door(data.car,officer.seat_side if is_instance_valid(officer.seated_car) else index)
			if officer.global_position.distance_to(target)<1.50 or is_instance_valid(officer.seated_car):
				officer.armed = false
				officer.occupy_vehicle(true,data.car,0)
				officer.pose_driver(delta)
				return
		elif assignment=="entrance":
			target = _entrance(site)+site.global_basis.x*(1.9+0.9*index)*(1 if int(data.get("serial",0))%2 else -1)
		elif assignment in ["window","room"]:
			var floor_index: int = site.floor_for(target)
			var flank := -1.0 if index%2 else 1.0
			target = site.to_global(Vector3(flank*minf(2.2,site.footprint.x*0.18),site.floor_height(floor_index),site.footprint.y*0.5-2.0))
			if assignment=="window" and not officer.armed and now>=officer.next_response_action and multiplayer.is_server():
				if world.field_site.police_clear_window(officer,suspect.global_position+Vector3.UP*0.22):
					officer.next_response_action = now+0.85
		elif assignment=="breach":
			officer.set_meta("breaching",true)
		if is_instance_valid(officer.seated_car):
			officer.occupy_vehicle(false)
			officer.global_position = _response_door(data.car,index)
		if officer.armed:
			if assignment in ["","breach"] and not post.is_finite() and officer.global_position.distance_to(target)<5.4 and _pursuit_same_area(officer.global_position,target):
				target = officer.global_position
			if multiplayer.is_server() and _baton_range(officer,suspect,data.peer,gentle,now):
				world.brawl._begin(data.peer,world.get_path_to(officer),0.0,-1.0,false,true)
			elif gentle:
				if multiplayer.is_server():
					world.traffic_stops.tase(data.peer,data,officer,suspect,world.field_site.occupied_car(data.peer),7.5,now,delta)
			elif multiplayer.is_server() and visible_point.is_finite() and world.cover.ready_to_fire(officer) and officer.can_fire_on_sight(suspect.get_instance_id() if suspect else subject.get_instance_id(), now) and now >= officer.next_response_action:
				officer.next_response_action = now+(randf_range(0.82,1.24)+index*0.12)*fire_pause(officer)
				world.field_site.queue_police_shot(officer,visible_point,suspect,null,24)
	var motion := _follow_building_route(officer,target,3.4 if sweep.is_finite() else 4.7 if suspect else 3.0,delta,now) if officer.global_position.distance_to(target)>0.88 else Vector3.ZERO
	if sweep.is_finite() and motion.length()<delta*0.4:
		# Angekommen: umschauen, der Sichtkegel schwenkt mit.
		officer.rotation.y += sin(now*0.8+index*1.7)*1.5*delta
	var activity := "Durchsucht das Gebäude" if sweep.is_finite() and officer.get_meta("sweep",{}).get("inside",false) else "Sucht die Umgebung ab" if sweep.is_finite() else "Versorgt Verletzte" if data.role=="medical" else "Im Einsatz" if officer.armed else "Verfolgt Verdächtigen" if suspect else "Zieht ab" if hunted_near(officer.global_position,HUNT_POLICE)>0 else "Ermittelt" if int(data.get("peer",0))==0 else "Im Einsatz"
	officer.pose(delta,motion,duty if not duty.is_empty() else activity,false)


const SEARCH_LEG := 9.0
var _search_plans := {}


## Betretbares Haus, das am gesuchten Ort steht.
func _search_site(area: Vector3) -> Node3D:
	var site: Node3D = city.nearest_building(area,6.0) if area.is_finite() else null
	return site if site and site.get("ground_height")!=null and site.ground_height>0.0 else null


## Alle Stellen, an denen ein Haus durchsucht wird: jedes Zimmer jeder Etage.
func _search_plan(site: Node3D) -> Array:
	var key := "%s/%d" % [site.name,site.room_generation()]
	if _search_plans.has(key):
		return _search_plans[key]
	if _search_plans.size()>40:
		_search_plans.clear()
	var spots := []
	for level in site.storeys+1:
		var y: float = site.floor_height(level)+0.05
		var layout: Dictionary = site.generated_floor(level)
		if layout.is_empty():
			for share in [Vector2.ZERO,Vector2(-0.27,0.25),Vector2(0.20,-0.27)]:
				spots.append({"p":Vector3(site.footprint.x*share.x,y,site.footprint.y*share.y)})
		else:
			for room in layout.rooms:
				if room.use!="stairs":
					var middle: Vector2 = room.rect.get_center()
					spots.append({"p":Vector3(middle.x,y,middle.y)})
	_search_plans[key] = spots
	return spots


## Suchpunkt eines Beamten, je Etappe einmal berechnet. Im Haus fangen alle an verschiedenen Stellen an
## und gehen von dort Zimmer für Zimmer und Etage für Etage weiter. Auf allen Rechnern gleich.
func _officer_sweep(officer: Citizen, area: Vector3, serial: int, index: int, now: float) -> Vector3:
	if not area.is_finite():
		return Vector3.INF
	var leg := floori((now+index*2.3)/SEARCH_LEG)
	var cell := Vector3i((area/3.0).round())
	var last: Dictionary = officer.get_meta("sweep",{})
	if last.get("leg",-1)==leg and last.get("cell")==cell:
		return last.point
	var site := _search_site(area)
	var next := {"leg":leg,"cell":cell,"point":Vector3.INF,"inside":false}
	if site and (world.crime==null or (serial+index)%3!=2 or not last.get("inside",false)):
		var plan := _search_plan(site)
		var first := int(fposmod(float(serial*2+index)*0.61803,1.0)*plan.size())
		var spot: Dictionary = plan[(first+leg)%plan.size()]
		next.point = site.to_global(spot.p)
		next.inside = true
	else:
		next.point = _sweep_point(area,serial,index,now)
	officer.set_meta("sweep",next)
	return next.point


## Suchpunkt eines Beamten im Gebiet; wechselt alle 9 Sekunden und ist auf allen Rechnern gleich.
func _sweep_point(area: Vector3, serial: int, index: int, now: float) -> Vector3:
	if not area.is_finite():
		return Vector3.INF
	var leg := floori((now+index*2.3)/9.0)
	var pick := absi(hash(Vector3i(serial,index,leg)))
	var angle := float(pick%360)*TAU/360.0
	var reach := 5.0+float((pick/360)%26)
	return _pavement(_xy(area)+Vector2.from_angle(angle)*reach)


func _collect_scene_evidence(officer: Citizen, data: Dictionary, now: float, delta: float) -> bool:
	if not multiplayer.is_server() or officer.health<=0 or is_instance_valid(officer.seated_car):
		return false
	var field: Node3D = world.field_site
	if field._civilian_evidence.is_empty():
		return false
	var evidence: StringName = data.get("evidence",&"")
	if now>=float(data.get("evidence_scan",0.0)):
		evidence = field.evidence_target(officer,evidence,data.target,now)
		data.evidence = evidence
		data.evidence_scan = now+0.60
	var pickup: Node3D = field._pickups.get(evidence)
	if not is_instance_valid(pickup):
		return false
	if field.secure_evidence(evidence,officer):
		data.evidence = &""
		data.evidence_scan = 0.0
		officer.pose(delta,Vector3.ZERO,"Sichert ein Beweisstück",false)
		return true
	var target := pickup.global_position
	if officer.global_position.distance_squared_to(target)>0.20:
		var movement := _follow_building_route(officer,target,2.7,delta,now)
		officer.pose(delta,movement,"Sammelt Beweismittel ein",false)
		return true
	return false


func _update_sirens() -> void:
	var camera := get_viewport().get_camera_3d()
	var selected: Vehicle
	var best := 215.0*215.0
	if camera:
		for data in _dispatches:
			var car: Vehicle = data.car
			if not car.siren_on:
				continue
			var distance := camera.global_position.distance_squared_to(car.global_position)
			if car == _siren_source:
				distance *= 0.82
			if distance < best:
				best = distance
				selected = car
	if selected == _siren_source:
		return
	if is_instance_valid(_siren_source):
		_siren_source.siren.stop()
	_siren_source = selected
	if is_instance_valid(selected):
		selected.siren.play()
