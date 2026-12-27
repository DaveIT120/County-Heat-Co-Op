extends Node3D
## Straßenrennen: Im Verkehr fahren vier getunte Fahrer mit (merchants.gd, "racer"). Wer mit dem Auto neben ihnen
## anhält, kann sie vom Sitz aus herausfordern. Die Straße wird geräumt, beide stehen nebeneinander am Start, dann
## geht es gut 600 m quer durch die Stadt. Nach dem Start fließt der Verkehr wieder. Der Gegner bleibt dabei eine
## normale Fahrt im Verkehr (county_road_traffic.gd), nur mit eigener Fahrweise: Kampflinie, Überholen, Driften.
## Der Host entscheidet, alle sehen dasselbe (_receive).

const Mods := preload("res://car_mods.gd")
const Paint := preload("res://paint_kit.gd")
const Merchants := preload("res://merchants.gd")
const Bindings := preload("res://keybindings.gd")
const Sounds := preload("res://field_audio.gd")
## Modellnummern der Rennwagen, damit sie auf jedem Rechner gleich aussehen.
const FIRST := 1000
const CARS := [
	{"who":&"nele","style":"sport","paint":"#f4f4f0","accent":"#ff69b4","mods":[&"mod_gt_wing",&"mod_scoop",&"mod_splitter",&"mod_skirts",&"mod_twin",&"mod_glow_pink"],"prize":600,"skill":0.93},
	{"who":&"kalle","style":"muscle","paint":"#f58a1f","accent":"#17191c","mods":[&"mod_ducktail",&"mod_blower",&"mod_horns",&"mod_sidepipes",&"mod_stacks"],"prize":450,"skill":0.89},
	{"who":&"vera","style":"supercar","paint":"#17191c","accent":"#dca737","mods":[&"mod_crane_wings",&"mod_ornament",&"mod_splitter",&"mod_skirts",&"mod_jet",&"mod_glow_gold"],"prize":1200,"skill":1.0},
	{"who":&"toni","style":"supercar","paint":"#d02027","accent":"#f4f4f0","mods":[&"mod_biplane",&"mod_scoop",&"mod_fin",&"mod_sidepipes",&"mod_twin",&"mod_glow_cyan"],"prize":800,"skill":0.96},
]
const LENGTH := 640.0
const SHORTEST := 300.0
const REACH := 9.0
const PASSING := 5.3
const COUNTDOWN := 5.0
const TIME_LIMIT := 150.0
const COPS := 0.45
enum { LINE, RUN }

var world: Node3D
## Fahrt-Nummer -> {peer, phase, from, finish, way, until, prize, who, cops, bust}
var races := {}
var _layer: CanvasLayer
var _offer: PanelContainer
var _offer_text: Label
var _big: Label
var _bar: Label
var _offered := 0
var _tick := 0.0
var _shown := -1
var _gates := {}
var _beep: AudioStreamWAV
var _voice := AudioStreamPlayer.new()


func setup(owner: Node3D) -> void:
	world = owner
	name = "StreetRace"
	_voice.bus = &"Effects"
	add_child(_voice)
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	_offer = PanelContainer.new()
	_offer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_offer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_offer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_offer.offset_bottom = -138
	_offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#12191ef0")
	plate.border_color = Color("#ff3f9a")
	plate.border_width_left = 5
	plate.set_corner_radius_all(7)
	plate.set_content_margin_all(12)
	_offer.add_theme_stylebox_override("panel",plate)
	_offer_text = _label(17)
	_offer.add_child(_offer_text)
	_offer.hide()
	_layer.add_child(_offer)
	_big = _label(92)
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.offset_bottom = -180
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_layer.add_child(_big)
	_bar = _label(20)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -138
	var strip := plate.duplicate()
	strip.border_color = Color("#ffc46b")
	strip.set_content_margin_all(8)
	_bar.add_theme_stylebox_override("normal",strip)
	_bar.hide()
	_layer.add_child(_bar)


func _label(size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("#f7f3e6"))
	label.add_theme_color_override("font_outline_color",Color("#14100c"))
	label.add_theme_constant_override("outline_size",maxi(4,size/6))
	return label


static func racer(model: int) -> Dictionary:
	return CARS[model-FIRST] if model>=FIRST and model<FIRST+CARS.size() else {}


static func prepare(car: Node3D, model: int) -> void:
	var data := racer(model)
	car.civilian_style = data.style


## Lack, Anbauteile und bessere Technik, nachdem der Wagen gebaut ist.
static func tune(car: Node3D, model: int) -> void:
	var data := racer(model)
	car.set_body_paint(Color(data.paint))
	var job := {}
	for zone in [Paint.Zone.HOOD,Paint.Zone.ROOF,Paint.Zone.TRUNK,Paint.Zone.RIMS,Paint.Zone.MODS]:
		job[zone] = Color(data.accent)
	job[Paint.Zone.GLASS] = Color("#17191c")
	car.set_paint_job(job)
	var fitted := {}
	for id: StringName in data.mods:
		fitted[Mods.slot_of(id)] = id
	car.set_mods(fitted)


# ---------------------------------------------------------------- Herausfordern

func _own_car() -> Node3D:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if not player or player.health<=0 or not is_instance_valid(player.vehicle) or player.car_pose<0.9:
		return null
	var car: Node3D = player.vehicle
	return car if car.get("driver_id")==multiplayer.get_unique_id() and car.get("civilian_style")!=null and not car.is_in_group("player_helicopter") and not car.is_in_group("player_fighter") else null


## Rennfahrer neben diesem Wagen, 0 = keiner.
func beside(car: Node3D) -> int:
	if absf(car.speed)>7.0:
		return 0
	for id: int in world.population.road_traffic.rides:
		var ride: Dictionary = world.population.road_traffic.rides[id]
		if not is_instance_valid(ride.car) or ride.has("race") or ride.has("dead") or ride.crash>0.0 or racer(int(ride.car.get_meta("model"))).is_empty():
			continue
		var gap: Vector3 = ride.car.to_local(car.global_position)
		if absf(gap.x)<6.2 and absf(gap.z)<REACH and absf(gap.y)<2.5:
			return id
	return 0


func handle(event: InputEvent) -> bool:
	if _offered==0 or not event.is_action_pressed("race_challenge"):
		return false
	_offer.hide()
	if multiplayer.is_server():
		_challenge(multiplayer.get_unique_id(),_offered)
	else:
		_request.rpc_id(1,_offered)
	return true


@rpc("any_peer","call_remote","reliable")
func _request(id: int) -> void:
	if multiplayer.is_server():
		_challenge(multiplayer.get_remote_sender_id(),id)


func _challenge(peer: int, id: int) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(peer))
	var traffic: Node3D = world.population.road_traffic
	if not player or not is_instance_valid(player.vehicle) or player.vehicle.driver_id!=peer or not traffic.rides.has(id) or races.has(id) or races.values().any(func(race): return race.peer==peer):
		return
	var car: Node3D = player.vehicle
	if beside(car)!=id:
		return
	if world.crime.wanted(peer)>0 or world.traffic_stops.phase(peer)>=0:
		world.traffic_stops._tell(peer,"Nicht mit der Polizei im Nacken.")
		return
	if not car._can_run():
		world.traffic_stops._tell(peer,"So fährt dein Wagen nirgendwohin.")
		return
	var plan := _course(traffic.rides[id])
	if plan.is_empty():
		world.traffic_stops._tell(peer,"Hier ist die Strecke zu kurz. Versuch es an der nächsten Straße.")
		return
	traffic.reroute(id,plan.nodes,plan.at)
	if not multiplayer.get_peers().is_empty():
		traffic.reroute.rpc(id,plan.nodes,plan.at)
	var ride: Dictionary = traffic.rides[id]
	var total: float = ride.length[-1]
	var from: float = ride.gone
	var goal := minf(from+LENGTH,total-14.0)
	traffic.clear_way(ride,id,from-30.0,from+190.0)
	var at: Vector3 = traffic._point_at(ride,from)
	var way: Vector3 = (traffic._point_at(ride,from+3.0)-traffic._point_at(ride,from-1.0)).normalized()
	var left := Vector3.UP.cross(way).normalized()
	var pose := Transform3D(Basis.looking_at(way,Vector3.UP),at+left*PASSING+Vector3.UP*0.12)
	world.traffic_stops._place_car(world.get_path_to(car),pose)
	if not multiplayer.get_peers().is_empty():
		world.traffic_stops._place_car.rpc(world.get_path_to(car),pose)
	car.race_hold = true
	car.engine_on = true
	car._publish_state()
	var data := racer(int(ride.car.get_meta("model")))
	var finish: Vector3 = traffic._point_at(ride,goal)
	var race := {"peer":peer,"phase":LINE,"from":from,"goal":goal,"finish":finish,"way":(finish-traffic._point_at(ride,goal-3.0)).normalized(),
		"start":at,"start_way":way,"until":world.clock.seconds()+COUNTDOWN,"prize":int(data.prize),"who":data.who,"car":world.get_path_to(car),
		"cops":from+(goal-from)*randf_range(0.3,0.6) if randf()<COPS else -1.0,"bust":0.0,"done":from}
	_publish(id,race)


## Von hier aus möglichst geradeaus durch die Stadt, bis es lang genug ist.
func _course(ride: Dictionary) -> Dictionary:
	var traffic: Node3D = world.population.road_traffic
	var travel = world.population.roads.travel
	var graph: AStar2D = travel.graph
	var here := Vector2(ride.car.global_position.x,ride.car.global_position.z)
	var way := Vector2(-ride.car.global_basis.z.x,-ride.car.global_basis.z.z).normalized()
	var edge: Dictionary = travel.start_edge(here)
	if edge.is_empty():
		return {}
	var a: int = edge.segment.a
	var b: int = edge.segment.b
	if edge.direction.dot(way)<0.0:
		a = edge.segment.b
		b = edge.segment.a
	if not travel.lanes.has(Vector2i(a,b)):
		return {}
	var best := {}
	for attempt in 16:
		var nodes := PackedInt32Array([a,b])
		var length := here.distance_to(graph.get_point_position(b))
		while length<LENGTH+60.0 and nodes.size()<40:
			var next := _straight_on(traffic,graph,nodes,attempt)
			if next<0:
				break
			length += graph.get_point_position(nodes[-1]).distance_to(graph.get_point_position(next))
			nodes.append(next)
		var turns := 0
		for i in range(2,nodes.size()):
			var before := graph.get_point_position(nodes[i-2]).direction_to(graph.get_point_position(nodes[i-1]))
			turns += int(absf(before.angle_to(graph.get_point_position(nodes[i-1]).direction_to(graph.get_point_position(nodes[i]))))>0.7)
		# Ein bis drei echte Kurven, damit auch gedriftet wird.
		var worth := minf(length,LENGTH+50.0)+(120.0 if turns in [1,2,3] else 0.0)
		if worth>float(best.get("worth",0.0)):
			best = {"nodes":nodes,"length":length,"at":here,"worth":worth}
		if worth>LENGTH+160.0:
			break
	if best.is_empty() or best.length<SHORTEST or best.nodes.size()<4:
		return {}
	# Zu dicht an der Kreuzung: Start auf dem nächsten Stück.
	if here.distance_to(graph.get_point_position(b))<34.0:
		var c: int = best.nodes[2]
		best.nodes = best.nodes.slice(1)
		best.at = graph.get_point_position(b).move_toward(graph.get_point_position(c),minf(26.0,graph.get_point_position(b).distance_to(graph.get_point_position(c))*0.4))
	return best


func _straight_on(traffic: Node3D, graph: AStar2D, nodes: PackedInt32Array, attempt: int) -> int:
	var here := graph.get_point_position(nodes[-1])
	var way := graph.get_point_position(nodes[-2]).direction_to(here)
	var best := -1
	var score := -9.0
	for next in graph.get_point_connections(nodes[-1]):
		if next in nodes or traffic._dead_ends.has(next) or traffic._closed_roads.has(Vector2i(nodes[-1],next)):
			continue
		var ahead := way.dot(here.direction_to(graph.get_point_position(next)))
		if ahead< -0.5:
			continue
		# Ab und zu eine Kurve, sonst wäre es ein Beschleunigungsrennen.
		var value := ahead+randf()*(0.7+attempt*0.15)
		if value>score:
			score = value
			best = next
	return best


# ---------------------------------------------------------------- Ablauf (Host)

func _publish(id: int, race: Dictionary) -> void:
	_receive(id,race)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(id,race)


func _physics_process(delta: float) -> void:
	if not world or not world.in_game or not multiplayer.is_server():
		return
	for id: int in races.keys():
		_judge(id,races[id],delta)


func _judge(id: int, race: Dictionary, delta: float) -> void:
	var traffic: Node3D = world.population.road_traffic
	var car: Node3D = world.get_node_or_null(race.car)
	var now: float = world.clock.seconds()
	var ride: Dictionary = traffic.rides.get(id,{})
	if not car or car.driver_id!=race.peer or car.wrecked:
		_finish(id,"Rennen abgebrochen.",0)
		return
	if race.phase==LINE:
		if now>=float(race.until):
			car.race_hold = false
			race.phase = RUN
			race.until = now+TIME_LIMIT
			_publish(id,race)
		return
	race.done = _progress(ride,race,car) if not ride.is_empty() else race.done
	var gap: float = Vector2(car.global_position.x-race.finish.x,car.global_position.z-race.finish.z).length()
	var home := gap<13.0
	if world.traffic_stops.phase(race.peer) in [world.traffic_stops.ARREST,world.traffic_stops.STUN]:
		_finish(id,"Die Polizei hat dich erwischt. Rennen verloren.",0)
	elif home:
		_finish(id,"",int(race.prize))
	elif not race.get("caught",false) and (ride.is_empty() or ride.has("dead") or ride.crash>0.0):
		_finish(id,"Dein Gegner fährt nicht mehr. Rennen vorbei.",0)
	elif not race.get("caught",false) and ride.gone>=float(race.goal):
		_finish(id,"lost",0)
	elif now>float(race.until):
		_finish(id,"Zu langsam. Das Rennen ist vorbei.",0)
	elif race.cops>0.0 and not ride.is_empty() and maxf(ride.gone,race.done)>race.cops:
		race.cops = -1.0
		_send_police(id,race,ride,car)
	elif race.bust>0.0 and now>float(race.bust):
		_bust(id,race,ride)


## Wie weit der Spieler auf der Strecke ist. Abkürzungen zählen erst, wenn er wieder darauf ist.
func _progress(ride: Dictionary, race: Dictionary, car: Node3D) -> float:
	var at := Vector2(car.global_position.x,car.global_position.z)
	var best := 28.0*28.0
	var result: float = race.done
	for i in range(ride.points.size()):
		var gone: float = ride.length[i]
		if gone<float(race.done)-20.0 or gone>float(race.done)+150.0:
			continue
		var gap := at.distance_squared_to(Vector2(ride.points[i].x,ride.points[i].z))
		if gap<best:
			best = gap
			result = gone
	return maxf(race.done,result)


func _finish(id: int, why: String, won: int) -> void:
	var race: Dictionary = races[id]
	var car: Node3D = world.get_node_or_null(race.car)
	if car:
		car.race_hold = false
	var gift := &""
	if won>0:
		world.market.pay(race.peer,-won)
		if randf()<0.35:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			gift = Mods.roll(rng)
	_over(id,why,won,gift)
	if not multiplayer.get_peers().is_empty():
		_over.rpc(id,why,won,gift)


## Die Streife hat beide gesehen: Entweder bekommt der Spieler den blauen Stern oder der Gegner fliegt auf.
func _send_police(id: int, race: Dictionary, ride: Dictionary, car: Node3D) -> void:
	var population: Node3D = world.population
	var stops: Node3D = world.traffic_stops
	var now: float = world.clock.seconds()
	if randf()<0.5:
		if stops.phase(race.peer)<0 and world.crime.wanted(race.peer)==0:
			stops._set_stop(race.peer,{"phase":stops.BLUE,"units":PackedInt32Array(),"since":now,"until":now,"at":Vector3.INF,"reason":"Illegales Rennen","contact":now+20.0})
			stops._tell(race.peer,"Die Polizei hat euch beim Rennen gesehen!")
			for i in 2:
				population._pending_units.append({"station":null,"at":car.global_position-car.global_basis.z*60.0,"departure":now+0.5+i*3.0,"role":"police","peer":0,"subject":NodePath(),"crew":2,"stop":race.peer})
	else:
		race.bust = now+randf_range(5.0,9.0)
		population._pending_units.append({"station":null,"at":ride.car.global_position-ride.car.global_basis.z*70.0,"departure":now+0.3,"role":"police","peer":0,"subject":NodePath(),"crew":2})
		stops._tell(race.peer,"Blaulicht! Die Polizei ist hinter %s her." % Merchants.person(race.who).name)


func _bust(id: int, race: Dictionary, ride: Dictionary) -> void:
	race.bust = 0.0
	_zapped(id)
	if not multiplayer.get_peers().is_empty():
		_zapped.rpc(id)
	ride.erase("race")
	world.population.road_traffic.crashed(ride.car)
	world.traffic_stops._tell(race.peer,"%s wurde erwischt und fährt nicht weiter. Bring es zu Ende!" % Merchants.person(race.who).name)
	race.cops = -1.0
	race.caught = true
	_publish(id,race)


@rpc("authority","call_remote","reliable")
func _zapped(id: int) -> void:
	var ride: Dictionary = world.population.road_traffic.rides.get(id,{})
	if ride.is_empty():
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = world.traffic_stops._buzz()
	audio.max_distance = 60.0
	audio.unit_size = 8.0
	ride.car.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


# ---------------------------------------------------------------- Der Gegner am Steuer (Host)

## Wird je Physikbild für jede Rennfahrt aufgerufen: Tempo aus den Kurven voraus, Ausweichen, etwas Gummiband.
func drive(id: int, ride: Dictionary, delta: float) -> void:
	var race: Dictionary = races.get(id,{})
	if race.is_empty() or race.phase==LINE:
		ride.speed = 0.0
		ride.side_goal = 0.0
		return
	var data := racer(int(ride.car.get_meta("model")))
	var rival: Node3D = world.get_node_or_null(race.car)
	var top: float = (rival.top_speed() if rival else 24.0)*float(data.skill)
	var ahead: float = ride.gone-float(race.done)
	top *= clampf(1.0-ahead*0.0032,0.84,1.10)
	var limit: float = minf(top,_allowed(ride,ride.gone))
	ride.look -= delta
	if ride.look<=0.0:
		ride.look = 0.12
		_line(ride,race)
	limit = minf(limit,float(ride.get("race_limit",INF)))
	ride.speed = move_toward(ride.speed,limit,delta*(8.4 if limit>ride.speed else 15.0))
	ride.stuck = 0.0


## Erlaubtes Tempo je Punkt der Strecke, von hinten gerechnet: Vor der Kurve wird rechtzeitig gebremst.
func _allowed(ride: Dictionary, gone: float) -> float:
	var fast: PackedFloat32Array = ride.get("fast",PackedFloat32Array())
	if fast.size()!=ride.points.size():
		fast = _pace(ride)
		ride.fast = fast
	return fast[mini(ride.index+1,fast.size()-1)]


static func _pace(ride: Dictionary) -> PackedFloat32Array:
	var points: PackedVector3Array = ride.points
	var length: Array = ride.length
	var fast := PackedFloat32Array()
	fast.resize(points.size())
	fast.fill(40.0)
	for i in range(points.size()):
		var a := i
		var b := i
		while a>0 and float(length[i])-float(length[a])<7.0: a -= 1
		while b<points.size()-1 and float(length[b])-float(length[i])<7.0: b += 1
		if a==i or b==i:
			continue
		var before := (points[i]-points[a])
		var after := (points[b]-points[i])
		var angle := absf(Vector2(before.x,before.z).angle_to(Vector2(after.x,after.z)))
		if angle>0.06:
			# Im Drift geht mehr als im normalen Verkehr.
			fast[i] = clampf(sqrt(17.0*(before.length()+after.length())*0.5/angle),8.5,40.0)
	for i in range(points.size()-2,-1,-1):
		fast[i] = minf(fast[i],sqrt(fast[i+1]*fast[i+1]+2.0*13.0*(float(length[i+1])-float(length[i]))))
	return fast


## Freie Spur suchen: rechts, Mitte oder Gegenspur. Ist alles zu, wird gebremst.
func _line(ride: Dictionary, race: Dictionary) -> void:
	var traffic: Node3D = world.population.road_traffic
	var car: Node3D = ride.car
	var reach: float = 12.0+ride.speed*1.7
	var room := {0.0:reach,2.65:reach,5.3:reach}
	var center: Vector3 = car.global_position
	for other in traffic._vehicles:
		if not is_instance_valid(other) or other==car or absf(other.global_position.y-center.y)>2.2 or other.global_position.distance_squared_to(center)>reach*reach*1.4:
			continue
		var local := _on_track(traffic,ride,other.global_position,reach)
		if local.x<-1.0:
			continue
		var facing: float = -other.global_basis.z.dot(-car.global_basis.z)
		var closing: float = maxf(1.0,ride.speed-other.speed*facing)
		# Zeit bis zum Zusammentreffen zählt, nicht nur der Abstand.
		var free: float = maxf(0.0,local.x-5.0)*ride.speed/closing if ride.speed>1.0 else local.x-5.0
		for lane: float in room:
			if absf(local.y-lane)<2.35:
				room[lane] = minf(room[lane],free)
	for player: Node3D in world.players.get_children():
		if player.car_pose>0.03:
			continue
		var local := _on_track(traffic,ride,player.global_position,reach)
		for lane: float in room:
			if local.x>-1.0 and absf(local.y-lane)<1.7:
				room[lane] = minf(room[lane],maxf(0.0,local.x-4.0))
	var best: float = ride.side_goal
	var score := -INF
	for lane: float in room:
		var value: float = room[lane]-absf(lane-float(ride.side))*2.0-lane*0.9
		if value>score:
			score = value
			best = lane
	ride.side_goal = best
	ride.race_limit = INF if room[best]>=reach-0.5 else sqrt(2.0*11.0*maxf(0.0,room[best]-2.0))+4.0


## Lage eines Ortes auf der Strecke: Meter voraus, Meter links der Spur. x<0: nicht voraus.
func _on_track(traffic: Node3D, ride: Dictionary, at: Vector3, reach: float) -> Vector2:
	var best := INF
	var result := Vector2(-9,0)
	var gone := 0.0
	while gone<reach:
		var here: Vector3 = traffic._point_at(ride,ride.gone+gone)
		var gap := Vector2(at.x-here.x,at.z-here.z)
		if gap.length_squared()<best:
			best = gap.length_squared()
			var way: Vector3 = traffic._point_at(ride,ride.gone+gone+2.0)-here
			result = Vector2(gone,Vector2(way.x,way.z).normalized().cross(gap)*-1.0)
		gone += 4.0
	if best>80.0:
		return Vector2(-9,0)
	return result


# ---------------------------------------------------------------- Anzeige auf jedem Rechner

@rpc("authority","call_remote","reliable")
func _receive(id: int, race: Dictionary) -> void:
	var fresh := not races.has(id)
	races[id] = race
	var ride: Dictionary = world.population.road_traffic.rides.get(id,{})
	if not ride.is_empty():
		if race.get("caught",false):
			ride.erase("race")
		else:
			ride.race = true
	if fresh:
		_gates[id] = [_gate(race.start,race.start_way,"START",Color("#2f9e44")),_gate(race.finish,race.way,"ZIEL",Color("#d02027"))]
		if _mine(race):
			world.waypoints.place(Vector2(race.finish.x,race.finish.z))
			_shown = -1
			Merchants.react(get_tree(),race.start,"greet")


@rpc("authority","call_remote","reliable")
func _over(id: int, why: String, won: int, gift: StringName) -> void:
	var race: Dictionary = races.get(id,{})
	races.erase(id)
	for gate in _gates.get(id,[]):
		get_tree().create_timer(9.0).timeout.connect(gate.queue_free)
	_gates.erase(id)
	var ride: Dictionary = world.population.road_traffic.rides.get(id,{})
	if not ride.is_empty():
		ride.erase("race")
		ride.look = 0.0
	if race.is_empty() or not _mine(race):
		return
	_bar.hide()
	world.waypoints.clear()
	var who: Dictionary = Merchants.person(race.who)
	var line := Merchants.line(race.who,"sale" if won>0 else "broke")
	if won>0:
		_shout("GEWONNEN",Color("#ffd23a"),3.2)
		_say("%s: %s\nPreisgeld: $%d%s" % [who.name,line,won,"" if gift==&"" else " und ein Anbauteil: %s" % Mods.ITEMS[gift][Mods.NAME]])
		var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
		if gift!=&"" and player and race.peer==multiplayer.get_unique_id():
			player.gear.receive_stack(gift,1,{})
	elif why=="lost":
		_shout("VERLOREN",Color("#ff5a4a"),3.0)
		_say("%s: %s" % [who.name,line])
	else:
		_say(why)


func _mine(race: Dictionary) -> bool:
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	return race.peer==multiplayer.get_unique_id() or player!=null and is_instance_valid(player.vehicle) and world.get_path_to(player.vehicle)==race.car


func _say(text: String) -> void:
	_offer_text.text = text
	_offer.show()
	_offered = 0
	_tick = 6.0


func _shout(text: String, tint: Color, seconds := 0.9) -> void:
	_big.text = text
	_big.modulate = tint
	_big.scale = Vector2.ONE
	_big.pivot_offset = _big.size*0.5
	var tween := create_tween()
	tween.tween_property(_big,"scale",Vector2.ONE,0.16).from(Vector2.ONE*1.7)
	tween.tween_interval(maxf(0.0,seconds-0.4))
	tween.tween_property(_big,"modulate:a",0.0,0.24)


func _process(delta: float) -> void:
	if not world or not world.in_game:
		if _layer:
			_offer.hide()
			_bar.hide()
		return
	_layer.visible = world._active_panel==null
	for id: int in races:
		var race: Dictionary = races[id]
		if _mine(race):
			_show_race(id,race)
			return
	_bar.hide()
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.2
	var car := _own_car()
	_offered = beside(car) if car else 0
	_offer.visible = _offered!=0
	if _offered==0:
		return
	var data := racer(int(world.population.road_traffic.rides[_offered].car.get_meta("model")))
	var who: Dictionary = Merchants.person(data.who)
	_offer_text.text = "%s\n%s  ·  Preisgeld $%d\n[%s] Zum Rennen herausfordern" % [who.name,preload("res://citizen_car.gd").MODEL_NAMES[data.style],data.prize,Bindings.display_name(&"race_challenge")]


func _show_race(id: int, race: Dictionary) -> void:
	_offer.hide()
	if race.phase==LINE:
		var left := ceili(float(race.until)-world.clock.seconds())
		if left!=_shown:
			_shown = left
			if left<=3 and left>0:
				_shout(str(left),Color("#ff5a4a") if left>1 else Color("#ffc46b"))
				_tone(440.0)
			elif left>3:
				_shout(str(Merchants.person(race.who).name),Color("#f7f3e6"),1.6)
		return
	if _shown!=0:
		_shown = 0
		_shout("LOS!",Color("#5fe08a"),1.0)
		_tone(880.0)
	var ride: Dictionary = world.population.road_traffic.rides.get(id,{})
	var car: Node3D = world.get_node_or_null(race.car)
	if not car:
		return
	# Beide Abstände zum Ziel über dieselbe Strecke, auf jedem Rechner selbst gerechnet.
	if not ride.is_empty():
		race.done = _progress(ride,race,car)
	var left := maxf(0.0,float(race.goal)-float(race.done))
	var lead: float = float(race.done)-float(ride.gone) if not ride.is_empty() else 0.0
	_bar.text = "%s  ·  %s  ·  noch %d m" % ["1. Platz" if lead>=0.0 or race.get("caught",false) else "2. Platz","Gegner gefasst" if race.get("caught",false) else "%+d m" % roundi(lead),roundi(left)]
	_bar.show()


## Kurzer Ton für den Countdown.
func _tone(pitch: float) -> void:
	if not _beep:
		var pcm := PackedByteArray()
		pcm.resize(7000)
		for i in 3500:
			var t := i/22050.0
			pcm.encode_s16(i*2,roundi((sin(TAU*440.0*t)+0.4*sin(TAU*880.0*t))*9000.0*exp(-t*14.0)))
		_beep = AudioStreamWAV.new()
		_beep.format = AudioStreamWAV.FORMAT_16_BITS
		_beep.mix_rate = 22050
		_beep.data = pcm
	_voice.stream = _beep
	_voice.pitch_scale = pitch/440.0
	_voice.play()


## Tor über beiden Spuren: zwei Pfosten, kariertes Banner, Streifen auf der Straße. Ohne Kollision.
func _gate(at: Vector3, way: Vector3, text: String, tint: Color) -> Node3D:
	var gate := Node3D.new()
	add_child(gate)
	gate.global_transform = Transform3D(Basis.looking_at(way,Vector3.UP),at+Vector3.UP.cross(way).normalized()*2.65)
	var tools := [SurfaceTool.new(),SurfaceTool.new()]
	for tool: SurfaceTool in tools:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(place: Vector3, size: Vector3, color: Color):
		var mesh := BoxMesh.new()
		mesh.size = size
		var data := mesh.get_mesh_arrays()
		for index: int in data[Mesh.ARRAY_INDEX]:
			tools[0].set_color(color)
			tools[0].set_normal(data[Mesh.ARRAY_NORMAL][index])
			tools[0].add_vertex(data[Mesh.ARRAY_VERTEX][index]+place)
	for side in [-1,1]:
		for i in 9:
			box.call(Vector3(side*6.3,0.3+i*0.6,0),Vector3(0.16,0.6,0.16),Color.WHITE if i%2==0 else tint)
	for column in 24:
		for row in 2:
			var dark := (column+row)%2==0
			box.call(Vector3((column-11.5)*0.525,5.05+row*0.525,0),Vector3(0.525,0.525,0.06),Color("#17181b") if dark else Color("#f4f4f0"))
			box.call(Vector3((column-11.5)*0.46,0.02,(row-0.5)*0.46),Vector3(0.46,0.02,0.46),Color("#17181b") if dark else Color("#f4f4f0"))
	var node := MeshInstance3D.new()
	node.mesh = tools[0].commit()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.emission_enabled = true
	skin.emission = Color(0.16,0.16,0.16)
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 260.0
	gate.add_child(node)
	for side in [0.0,PI]:
		var label := Label3D.new()
		label.text = text
		label.font_size = 120
		label.pixel_size = 0.008
		label.outline_size = 26
		label.modulate = tint.lightened(0.35)
		label.position = Vector3(0,4.45,0.05 if side==0.0 else -0.05)
		label.rotation.y = side
		label.visibility_range_end = 200.0
		gate.add_child(label)
	return gate


func reset_session() -> void:
	for id in _gates:
		for gate in _gates[id]:
			gate.queue_free()
	_gates.clear()
	races.clear()
	_offered = 0
	if _layer:
		_offer.hide()
		_bar.hide()
		_big.text = ""
