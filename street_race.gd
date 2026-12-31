extends Node3D
## Straßenrennen zu fünft: Im Verkehr fährt ab und zu einer der vier getunten Fahrer mit (merchants.gd, "racer"). Wer
## mit dem Auto neben ihm anhält, kann ihn vom Sitz aus herausfordern; die anderen drei kommen dann auch. Die Straße wird
## geräumt, alle stehen am Start. Gefahren wird ein Rundkurs mit mehreren Runden: Start und Ziel sind dieselbe Linie, Pfeile
## und Tafeln zeigen den Weg, vor dem Start ist die ganze Strecke als Karte zu sehen. Gegner bleiben normale Fahrten im Verkehr
## (county_road_traffic.gd), nur mit eigener Fahrweise: Kampflinie, Überholen, Driften, Rempeln.
## Wer hinten seitlich getroffen wird, dreht sich (PIT), wer zu viel abbekommt, fliegt raus und stirbt manchmal.
## Gewertet wird, bis alle im Ziel sind; nach dem Ersten läuft eine Uhr, danach zählt der Rest als DNF.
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
## Eine Runde: so lang soll sie sein, so kurz und so lang darf sie sein. Zusammen kommt etwa DISTANCE heraus.
const LAP := 850.0
const LAP_MIN := 430.0
const LAP_MAX := 1500.0
const DISTANCE := 2700.0
const REACH := 9.0
const PASSING := 5.3
## Erst die Streckenkarte, dann 3, 2, 1.
const COUNTDOWN := 9.0
const COPS := 0.45
## So lange nach dem Sieger darf man noch ins Ziel kommen.
const LATE := 40.0
## Anteil am Preisgeld für Platz 1, 2, 3
const SHARES := [1.0,0.4,0.15]
## Startaufstellung: Meter hinter dem Ersten, Meter links der Spur. Der Spieler steht vorn links.
const GRID := [Vector2(0.0,0.0),Vector2(-8.5,PASSING),Vector2(-8.5,0.0),Vector2(-17.0,2.65)]
const OUT_CHANCE := 0.35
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
var _preview: PanelContainer
var _plan: Plan
var _plan_text: Label
var _off := false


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
	_preview = PanelContainer.new()
	_preview.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_preview.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_preview.grow_vertical = Control.GROW_DIRECTION_BOTH
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_theme_stylebox_override("panel",plate)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(column)
	_plan_text = _label(18)
	column.add_child(_plan_text)
	_plan = Plan.new()
	_plan.custom_minimum_size = Vector2(430,380)
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_plan)
	_preview.hide()
	_layer.add_child(_preview)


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
	return car if car.get("driver_id")==multiplayer.get_unique_id() and car.get("civilian_style")!=null and not car.is_in_group("player_helicopter") and not car.is_in_group("two_wheeler") and not car.is_in_group("player_fighter") and not car.is_in_group("player_tank") else null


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
		world.traffic_stops._tell(peer,"Von hier aus gibt es keine Runde. Versuch es an der nächsten Straße.")
		return
	traffic.reroute(id,plan.nodes,plan.at)
	if not multiplayer.get_peers().is_empty():
		traffic.reroute.rpc(id,plan.nodes,plan.at)
	var ride: Dictionary = traffic.rides[id]
	var total: float = ride.length[-1]
	# Hinter der ersten Reihe muss noch Platz für die anderen sein.
	var from: float = maxf(ride.gone,18.5)
	var lap := _lap_length(ride,from)
	if lap<=0.0 or from+lap*int(plan.laps)>total-10.0:
		world.traffic_stops._tell(peer,"Von hier aus gibt es keine Runde. Versuch es an der nächsten Straße.")
		return
	var goal: float = from+lap*int(plan.laps)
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
	var field := [{"ride":id,"who":data.who,"state":"drive","side":0.0,"gone":from,"skill":float(data.skill)}]
	for model in range(FIRST,FIRST+CARS.size()):
		if CARS[model-FIRST].who==data.who:
			continue
		var place: Vector2 = GRID[field.size()]
		traffic._sequence += 1
		var number: int = traffic._sequence
		for old: int in traffic.rides.keys():
			# Wer von ihnen gerade anderswo herumfährt, ist jetzt hier.
			if int(traffic.rides[old].car.get_meta("model"))==model:
				traffic._end(old)
				if not multiplayer.get_peers().is_empty():
					traffic._end.rpc(old)
		traffic._begin(number,plan.nodes,plan.at,model,from+place.x)
		if not multiplayer.get_peers().is_empty():
			traffic._begin.rpc(number,plan.nodes,plan.at,model,from+place.x)
		field.append({"ride":number,"who":CARS[model-FIRST].who,"state":"drive","side":place.y,"gone":from+place.x,"skill":float(CARS[model-FIRST].skill)})
	var finish: Vector3 = traffic._point_at(ride,goal)
	var race := {"peer":peer,"phase":LINE,"from":from,"goal":goal,"finish":finish,"way":(finish-traffic._point_at(ride,goal-3.0)).normalized(),
		"start":at,"start_way":way,"until":world.clock.seconds()+COUNTDOWN,"prize":int(data.prize),"who":data.who,"car":world.get_path_to(car),
		"cops":from+(goal-from)*randf_range(0.3,0.6) if randf()<COPS else -1.0,"bust":0.0,"done":from,"field":field,"place":0,"home":0,"late":0.0,"laps":int(plan.laps),"lap":lap}
	race.merge(_one_lap(ride,from,lap))
	_publish(id,race)


## Eine Runde um ein paar Blocks, die hier vorbeiführt: {nodes, at, laps}. nodes enthält alle Runden hintereinander.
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
	if not _open(traffic,travel,a,b):
		return {}
	var best := PackedInt32Array()
	var length := 0.0
	var worth := -INF
	for attempt in 14:
		_budget = 260
		var path := PackedInt32Array([a,b])
		var round := _walk(traffic,travel,path,graph.get_point_position(a).distance_to(graph.get_point_position(b)),randf_range(0.25,0.6)*LAP)
		if round<0.0:
			continue
		var value := -absf(round-LAP)+minf(8.0,_corners(graph,path))*22.0
		if value>worth:
			worth = value
			best = path
			length = round
	if best.is_empty():
		return {}
	# Zu dicht an der Kreuzung: Start auf dem nächsten Stück.
	var at := here
	if here.distance_to(graph.get_point_position(b))<34.0:
		best = best.slice(1)+PackedInt32Array([a])
		var c := graph.get_point_position(best[1])
		at = graph.get_point_position(b).move_toward(c,minf(26.0,graph.get_point_position(b).distance_to(c)*0.4))
	var laps := clampi(roundi(DISTANCE/length),2,5)
	var nodes := PackedInt32Array()
	for lap in laps+1:
		nodes.append_array(best)
	return {"nodes":nodes,"at":at,"laps":laps,"loop":best,"length":length}


var _budget := 0


func _open(traffic: Node3D, travel, from: int, to: int) -> bool:
	return travel.lanes.has(Vector2i(from,to)) and not traffic._dead_ends.has(to) and not traffic._closed_roads.has(Vector2i(from,to))


## Zufälliger Weg, der nach „out“ Metern wieder nach Hause strebt. Füllt path und liefert die Rundenlänge, -1 = keine.
func _walk(traffic: Node3D, travel, path: PackedInt32Array, length: float, out: float) -> float:
	var graph: AStar2D = travel.graph
	_budget -= 1
	if _budget<=0:
		return -1.0
	var last := path[-1]
	var here := graph.get_point_position(last)
	var way := graph.get_point_position(path[-2]).direction_to(here)
	var home := graph.get_point_position(path[0])
	var options := []
	for next in graph.get_point_connections(last):
		if next!=path[0] and next in path or not _open(traffic,travel,last,next):
			continue
		var there := graph.get_point_position(next)
		var step := here.distance_to(there)
		# Keine Spitzkehren, und der Heimweg muss noch hineinpassen.
		if way.dot(here.direction_to(there))< -0.35 or length+step+there.distance_to(home)>LAP_MAX:
			continue
		if next==path[0]:
			if length+step<LAP_MIN or here.direction_to(home).dot(home.direction_to(graph.get_point_position(path[1])))< -0.35:
				continue
			return length+step
		var pull := here.direction_to(there).dot(here.direction_to(home))
		options.append([randf()+(pull*1.6 if length>out else -pull*0.3),next,step])
	options.sort_custom(func(x,y): return x[0]>y[0])
	for option in options:
		path.append(option[1])
		var found := _walk(traffic,travel,path,length+option[2],out)
		if found>=0.0:
			return found
		path.remove_at(path.size()-1)
	return -1.0


static func _corners(graph: AStar2D, path: PackedInt32Array) -> int:
	var count := 0
	for i in path.size():
		var here := graph.get_point_position(path[i])
		var before := graph.get_point_position(path[i-1]).direction_to(here)
		var after := here.direction_to(graph.get_point_position(path[(i+1)%path.size()]))
		count += int(absf(before.angle_to(after))>0.7)
	return count


## Wo die Strecke zum zweiten Mal über die Startlinie führt.
func _lap_length(ride: Dictionary, from: float) -> float:
	var traffic: Node3D = world.population.road_traffic
	var start: Vector3 = traffic._point_at(ride,from)
	var best := 6.0*6.0
	var result := 0.0
	for i in range(ride.points.size()-1):
		var gone: float = ride.length[i]
		if gone<from+LAP_MIN*0.6:
			continue
		if result>0.0 and gone>result+20.0:
			break
		var a := Vector2(ride.points[i].x,ride.points[i].z)
		var b := Vector2(ride.points[i+1].x,ride.points[i+1].z)
		var near := Geometry2D.get_closest_point_to_segment(Vector2(start.x,start.z),a,b)
		var gap := near.distance_squared_to(Vector2(start.x,start.z))
		if gap<best:
			best = gap
			result = gone+a.distance_to(near)
	return result-from if result>0.0 else 0.0


## Punkte einer einzigen Runde, damit beim Mitspieler nicht jedes Mal die ganze Strecke ankommt.
static func _one_lap(ride: Dictionary, from: float, lap: float) -> Dictionary:
	var points := PackedVector3Array()
	var lengths := PackedFloat32Array()
	for i in ride.points.size():
		if float(ride.length[i])>=from and float(ride.length[i])<from+lap:
			points.append(ride.points[i])
			lengths.append(ride.length[i])
	return {"points":points,"lengths":lengths}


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


func _judge(id: int, race: Dictionary, _delta: float) -> void:
	var traffic: Node3D = world.population.road_traffic
	var car: Node3D = world.get_node_or_null(race.car)
	var now: float = world.clock.seconds()
	var driving: bool = car!=null and car.driver_id==race.peer and not car.wrecked
	if race.phase==LINE:
		if not driving:
			_finish(id,"Rennen abgebrochen.")
		elif now>=float(race.until):
			car.race_hold = false
			race.phase = RUN
			race.until = now+45.0+(float(race.goal)-float(race.from))/8.0
			_publish(id,race)
		return
	var changed := false
	if race.place==0 and not race.get("dnf",false):
		if not driving:
			race.dnf = true
			race.why = "Ohne Wagen kein Rennen."
			changed = true
		elif world.traffic_stops.phase(race.peer) in [world.traffic_stops.ARREST,world.traffic_stops.STUN]:
			race.dnf = true
			race.why = "Die Polizei hat dich erwischt."
			changed = true
		else:
			race.done = _progress(race,car)
			if race.done>float(race.goal)-35.0 and Vector2(car.global_position.x-race.finish.x,car.global_position.z-race.finish.z).length()<13.0:
				race.home += 1
				race.place = race.home
				_reward(id,race)
				changed = true
	for rival: Dictionary in race.field:
		if rival.state!="drive":
			continue
		var ride: Dictionary = traffic.rides.get(int(rival.ride),{})
		if ride.is_empty() or ride.has("dead") or ride.car.wrecked:
			rival.state = "out"
			changed = true
			continue
		rival.gone = ride.gone
		if ride.gone>=float(race.goal):
			race.home += 1
			rival.state = "home"
			rival.place = race.home
			_let_go(int(rival.ride))
			changed = true
		elif race.cops>0.0 and maxf(ride.gone,race.done)>race.cops:
			race.cops = -1.0
			_send_police(id,race,rival,ride,car)
		elif race.bust>0.0 and now>float(race.bust) and int(race.get("wanted",0))==int(rival.ride):
			_bust(id,race,rival,ride)
			changed = true
	if race.home>0 and float(race.late)<=0.0:
		race.late = now+LATE
		changed = true
	if changed:
		_publish(id,race)
	var out: bool = race.place>0 or race.get("dnf",false)
	if out and not race.field.any(func(rival): return rival.state=="drive") or race.late>0.0 and now>float(race.late) or now>float(race.until):
		_finish(id,str(race.get("why","")))


## Fahrt wieder normaler Verkehr.
func _let_go(ride_id: int) -> void:
	_free(ride_id)
	if not multiplayer.get_peers().is_empty():
		_free.rpc(ride_id)


@rpc("authority","call_remote","reliable")
func _free(ride_id: int) -> void:
	var ride: Dictionary = world.population.road_traffic.rides.get(ride_id,{})
	if not ride.is_empty():
		ride.erase("race")
		ride.look = 0.0
		if is_instance_valid(ride.car):
			ride.car.race_safe = false


func _reward(id: int, race: Dictionary) -> void:
	if race.place>SHARES.size():
		return
	var won := roundi(int(race.prize)*SHARES[race.place-1])
	world.market.pay(race.peer,-won)
	race.won = won
	if race.place==1 and randf()<0.35:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		race.gift = Mods.roll(rng)


## Rennen, in dem diese Fahrt mitfährt.
func _race_of(ride_id: int) -> Dictionary:
	for race: Dictionary in races.values():
		for rival: Dictionary in race.field:
			if int(rival.ride)==ride_id:
				return race
	return {}


# --- Rempeln: PIT, Ausfall, Tod ---

## Ein anderer Wagen hat diesen Rennwagen getroffen (county_road_traffic.gd, crashed). true: hier geregelt.
func bumped(ride_id: int, ride: Dictionary, by: Node3D) -> bool:
	var race := _race_of(ride_id)
	if race.is_empty() or race.phase!=RUN:
		return not race.is_empty()
	var now: float = world.clock.seconds()
	if now<float(ride.get("bump_at",0.0)):
		return true
	ride.bump_at = now+1.1
	var car: Node3D = ride.car
	var spot: Vector3 = car.to_local(by.global_position) if is_instance_valid(by) else Vector3.ZERO
	if spot.z>0.6 and absf(spot.x)>0.55:
		# Hinten seitlich erwischt: Er dreht sich ein.
		_whirl(ride_id,-signf(spot.x))
		if not multiplayer.get_peers().is_empty():
			_whirl.rpc(ride_id,-signf(spot.x))
	else:
		ride.speed *= 0.72
	return true


@rpc("authority","call_remote","reliable")
func _whirl(ride_id: int, side: float) -> void:
	var ride: Dictionary = world.population.road_traffic.rides.get(ride_id,{})
	if ride.is_empty():
		return
	ride.whirl = 1.0
	ride.whirl_side = side
	ride.speed *= 0.45
	world.police_moves._bang(ride.car.global_position)


## Raus aus dem Rennen. Manchmal überlebt es der Fahrer nicht; beim nächsten Mal sitzt jemand anderes am Steuer.
func _knock_out(race: Dictionary, ride_id: int, ride: Dictionary) -> void:
	for rival: Dictionary in race.field:
		if int(rival.ride)==ride_id:
			rival.state = "out"
			rival.dead = randf()<OUT_CHANCE
			rival.old = name_of(rival.who)
			_let_go(ride_id)
			if rival.dead:
				world.population.road_traffic.kill_driver(ride.car,0,ride.car.to_global(Vector3(-0.4,1.0,0)),ride.car.to_global(Vector3(-3,1,0)),1,false)
			else:
				world.population.road_traffic.crashed(ride.car)
			world.traffic_stops._tell(race.peer,"%s ist raus%s." % [name_of(rival.who)," – und steht nicht mehr auf" if rival.dead else ""])
	_publish(races.find_key(race),race)


## Neben dem Spieler wird auch mal gerempelt: aus der Lücke heraus gegen sein Heck.
func _nudge(ride: Dictionary, race: Dictionary) -> bool:
	var target: Node3D = world.get_node_or_null(race.car)
	var now: float = world.clock.seconds()
	if not target or race.place>0 or absf(target.speed)<9.0 or now<float(ride.get("pit_at",0.0)):
		return false
	var spot: Vector3 = target.to_local(ride.car.global_position)
	if spot.z<0.8 or spot.z>5.5 or absf(spot.x)>4.2 or absf(spot.x)<1.2:
		return false
	if not ride.has("pit_on"):
		if randf()>0.10:
			return false
		ride.pit_on = now+1.8
	ride.side_goal = float(ride.side)+(1.6 if spot.x>0.0 else -1.6)*(1.0 if target.global_basis.z.dot(ride.car.global_basis.z)>0.0 else -1.0)
	ride.race_limit = absf(target.speed)+3.0
	if absf(spot.x)<2.15 and spot.z<3.2:
		world.police_moves._spin(target,1.0 if spot.x>0.0 else -1.0)
		ride.erase("pit_on")
		ride.pit_at = now+14.0
		ride.speed *= 0.9
	elif now>float(ride.pit_on):
		ride.erase("pit_on")
		ride.pit_at = now+6.0
	return true


## Zwei Gegner nebeneinander drängeln sich auch gegenseitig weg.
func _brawl(ride_id: int, ride: Dictionary, race: Dictionary) -> void:
	for rival: Dictionary in race.field:
		if int(rival.ride)==ride_id or rival.state!="drive":
			continue
		var other: Dictionary = world.population.road_traffic.rides.get(int(rival.ride),{})
		if other.is_empty() or other.get("whirl",0.0)>0.0:
			continue
		var spot: Vector3 = other.car.to_local(ride.car.global_position)
		if spot.z>0.8 and spot.z<4.6 and absf(spot.x)<3.2 and randf()<0.010:
			bumped(int(rival.ride),other,ride.car)
			return


# --- Wer gestorben ist, wird ersetzt. Zuneigung und Aufträge gehören dem Platz im Rennen, nicht der Person. ---

const HEIRS := {
	&"nele":["Turbo-Trixi","Lachgas-Lara","Boost-Babsi","Kick-down-Kim"],
	&"kalle":["Kurbel-Kurt","Vergaser-Veit","Hubraum-Horst","Auspuff-Achim"],
	&"vera":["Lady Lack","Madame Magnesium","Contessa Carbon","Diva Drehzahl"],
	&"toni":["Spoiler-Sergio","Ritzel-Rico","Flügel-Fabio","Slick-Silvio"]}
## Fahrer: wie oft schon ersetzt. Gehört zum Spielstand.
var heirs := {}


func name_of(who: StringName) -> String:
	var count := int(heirs.get(str(who),0))
	return Merchants.person(who).name if count==0 else HEIRS[who][(count-1)%HEIRS[who].size()]


## Ein Rennfahrer ist tot (Host), egal ob im Rennen oder davor.
func fallen(model: int, peer: int) -> void:
	var data := racer(model)
	if data.is_empty():
		return
	var old := name_of(data.who)
	heirs[str(data.who)] = int(heirs.get(str(data.who),0))+1
	_share_heirs(heirs)
	if not multiplayer.get_peers().is_empty():
		_share_heirs.rpc(heirs)
	if peer>0:
		world.traffic_stops._tell(peer,"%s fährt keine Rennen mehr. %s übernimmt den Startplatz." % [old,name_of(data.who)])


@rpc("authority","call_remote","reliable")
func _share_heirs(list: Dictionary) -> void:
	heirs = list.duplicate()


## Wie weit der Spieler auf der Strecke ist. Abkürzungen zählen erst, wenn er wieder darauf ist.
func _progress(race: Dictionary, car: Node3D) -> float:
	var at := Vector2(car.global_position.x,car.global_position.z)
	var best := 28.0*28.0
	var result: float = race.done
	var points: PackedVector3Array = race.points
	_off = true
	for i in range(points.size()):
		var gap := at.distance_squared_to(Vector2(points[i].x,points[i].z))
		if gap<40.0*40.0:
			_off = false
		if gap>=best:
			continue
		for lap in int(race.laps)+1:
			var gone: float = race.lengths[i]+lap*float(race.lap)
			if gone>float(race.done)-20.0 and gone<float(race.done)+150.0:
				best = gap
				result = gone
				break
	return clampf(result,race.done,maxf(race.done,race.goal))


func _finish(id: int, why: String) -> void:
	var race: Dictionary = races[id]
	var car: Node3D = world.get_node_or_null(race.car)
	if car:
		car.race_hold = false
	_receive(id,race)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(id,race)
		_over.rpc(id,why)
	_over(id,why)


## Die Streife hat beide gesehen: Entweder bekommt der Spieler den blauen Stern oder der Gegner fliegt auf.
func _send_police(_id: int, race: Dictionary, rival: Dictionary, ride: Dictionary, car: Node3D) -> void:
	var population: Node3D = world.population
	var stops: Node3D = world.traffic_stops
	var now: float = world.clock.seconds()
	if randf()<0.5 or car==null:
		if car and stops.phase(race.peer)<0 and world.crime.wanted(race.peer)==0:
			stops._set_stop(race.peer,{"phase":stops.BLUE,"units":PackedInt32Array(),"since":now,"until":now,"at":Vector3.INF,"reason":"Illegales Rennen","contact":now+20.0})
			stops._tell(race.peer,"Die Polizei hat euch beim Rennen gesehen!")
			for i in 2:
				population._pending_units.append({"station":null,"at":car.global_position-car.global_basis.z*60.0,"departure":now+0.5+i*3.0,"role":"police","peer":0,"subject":NodePath(),"crew":2,"stop":race.peer})
	else:
		race.bust = now+randf_range(5.0,9.0)
		race.wanted = int(rival.ride)
		population._pending_units.append({"station":null,"at":ride.car.global_position-ride.car.global_basis.z*70.0,"departure":now+0.3,"role":"police","peer":0,"subject":NodePath(),"crew":2})
		stops._tell(race.peer,"Blaulicht! Die Polizei ist hinter %s her." % name_of(rival.who))


func _bust(id: int, race: Dictionary, rival: Dictionary, ride: Dictionary) -> void:
	race.bust = 0.0
	rival.state = "out"
	_zapped(int(rival.ride))
	if not multiplayer.get_peers().is_empty():
		_zapped.rpc(int(rival.ride))
	_let_go(int(rival.ride))
	world.population.road_traffic.crashed(ride.car)
	world.traffic_stops._tell(race.peer,"%s wurde erwischt und fährt nicht weiter. Bring es zu Ende!" % name_of(rival.who))
	race.cops = -1.0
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
	var race := _race_of(id)
	if race.is_empty() or race.phase==LINE:
		ride.speed = 0.0
		return
	if ride.get("whirl",0.0)>0.0:
		# Eingedreht: rutscht aus und muss neu anfahren.
		ride.speed = move_toward(ride.speed,0.0,delta*11.0)
		ride.side_goal = ride.side
		return
	if float(ride.get("back",0.0))>0.0:
		# Festgefahren: kurz zurücksetzen, dann außen herum.
		ride.back -= delta
		ride.speed = move_toward(ride.speed,-4.5,delta*12.0)
		ride.side_goal = ride.side
		return
	var data := racer(int(ride.car.get_meta("model")))
	var rival: Node3D = world.get_node_or_null(race.car)
	var top: float = (rival.top_speed() if rival else 24.0)*float(data.skill)
	# Jeder hat gute und schlechte Abschnitte, sonst fahren sie im Zug hintereinander her.
	top *= 1.0+0.05*sin(ride.gone*0.013+float(id)*2.1)
	var ahead: float = ride.gone-float(race.done)
	top *= clampf(1.0-ahead*0.0028,0.85,1.10) if race.place==0 else 1.0
	var limit: float = minf(top,_allowed(ride,ride.gone))
	ride.look -= delta
	if ride.look<=0.0:
		ride.look = 0.12
		if not _nudge(ride,race):
			_line(ride,race)
		_brawl(id,ride,race)
	limit = minf(limit,float(ride.get("race_limit",INF)))
	ride.speed = move_toward(ride.speed,limit,delta*(8.4 if limit>ride.speed else 15.0))
	ride.stuck = 0.0
	ride.jam = maxf(0.0,float(ride.get("jam",0.0))-delta*(0.5 if ride.speed<2.5 else 3.0))
	if ride.jam>0.45:
		ride.jam = 0.0
		ride.back = randf_range(0.9,1.5)


# --- Volle Kollision: Die Gegner fahren auf ihrer Strecke, stoßen aber an alles, was ein Fahrzeug ist. ---

## Fahrzeuge rund ums Rennen: [Körper oder null, Mitte, halbe Größe (Breite, Länge), Längsachse, Tempo, Höhe]. Alle 0,2 s neu.
var _solids := []
var _solids_at := -1.0
const NEAR := 75.0
const EDGE := Vector2(-1.0,6.4)


func _gather() -> void:
	var now: float = world.clock.seconds()
	if now<_solids_at and now>_solids_at-1.0:
		return
	_solids_at = now+0.2
	_solids.clear()
	var racers := []
	for race: Dictionary in races.values():
		for rival: Dictionary in race.field:
			var ride: Dictionary = world.population.road_traffic.rides.get(int(rival.ride),{})
			if rival.state=="drive" and not ride.is_empty():
				racers.append(ride.car.global_position)
	for car: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		if car.visible and racers.any(func(at): return at.distance_squared_to(car.global_position)<NEAR*NEAR):
			_solids.append(car)
	for line: Dictionary in world.transit.lines:
		if line.kind in ["bus","tram"] and racers.any(func(at): return Vector2(at.x,at.z).distance_squared_to(line.display)<NEAR*NEAR):
			_solids.append(line)


## Umriss von oben: [Mitte, halbe Größe, Längsachse, Geschwindigkeit, Höhe].
func _outline(thing: Variant) -> Array:
	if thing is Dictionary:
		var along := Vector2(sin(thing.display_yaw),cos(thing.display_yaw))
		var nose: Vector3 = -thing.car.global_basis.z
		if along.dot(Vector2(nose.x,nose.z))<0.0:
			along = -along
		return [thing.display,Vector2(thing.car._coach_width*0.5,float(thing.car.length_m)*0.5),along,along*float(thing.speed),world.transit._land._ground_y(thing.display.x,thing.display.y)]
	var car: Node3D = thing
	var ride: Dictionary = world.population.road_traffic._ride_of(car)
	var pose: Transform3D = ride.pose if ride.has("race") and ride.has("pose") else car.global_transform
	var foot := _foot(car)
	var ahead := Vector2(-pose.basis.z.x,-pose.basis.z.z).normalized()
	var middle: Vector3 = pose*Vector3(0,0,foot.z)
	return [Vector2(middle.x,middle.z),Vector2(foot.x,foot.y),ahead,ahead*float(car.speed),pose.origin.y]


## Halbe Breite, halbe Länge und Versatz nach hinten, aus den Kollisionsformen des Wagens.
static func _foot(car: Node3D) -> Vector3:
	if car.has_meta("foot"):
		return car.get_meta("foot")
	var box := AABB()
	for part in car.get_children():
		if part is CollisionShape3D and part.shape:
			var own: AABB = part.transform*part.shape.get_debug_mesh().get_aabb()
			box = own if box.size==Vector3.ZERO else box.merge(own)
	if box.size==Vector3.ZERO:
		box = AABB(Vector3(-0.95,0,-2.15),Vector3(1.9,1.5,4.3))
	var foot := Vector3(box.size.x*0.5,box.size.z*0.5,box.get_center().z)
	car.set_meta("foot",foot)
	return foot


## Kürzester Weg, um a aus b herauszuschieben (von b nach a gerichtet); null: kein Kontakt.
static func _overlap(a: Array, b: Array) -> Vector2:
	var gap: Vector2 = a[0]-b[0]
	if gap.length()>a[1].length()+b[1].length():
		return Vector2.ZERO
	var least := INF
	var out := Vector2.ZERO
	for axis: Vector2 in [a[2],a[2].orthogonal(),b[2],b[2].orthogonal()]:
		var reach := 0.0
		for box: Array in [a,b]:
			reach += box[1].x*absf(axis.dot(box[2].orthogonal()))+box[1].y*absf(axis.dot(box[2]))
		var apart := gap.dot(axis)
		var depth := reach-absf(apart)
		if depth<=0.0:
			return Vector2.ZERO
		if depth<least:
			least = depth
			out = axis*(depth if apart>=0.0 else -depth)
	return out


## Nach jedem Schritt eines Rennfahrers (Host): aus allem herausschieben, was er berührt, und Tempo abgeben.
func collide(id: int, ride: Dictionary, delta: float) -> void:
	if not ride.has("pose") or not ride.has("race"):
		return
	_gather()
	var traffic: Node3D = world.population.road_traffic
	var moved := false
	for thing: Variant in _solids:
		if not thing is Dictionary and (not is_instance_valid(thing) or thing==ride.car):
			continue
		var place: Vector2 = thing.display if thing is Dictionary else Vector2(thing.global_position.x,thing.global_position.z)
		if place.distance_squared_to(Vector2(ride.pose.origin.x,ride.pose.origin.z))>14.0*14.0:
			continue
		var own := _outline(ride.car)
		var other := _outline(thing)
		if absf(float(own[4])-float(other[4]))>2.2:
			continue
		var push := _overlap(own,other)
		if push==Vector2.ZERO:
			continue
		moved = true
		var ahead3: Vector3 = traffic._point_at(ride,ride.gone+2.0)-traffic._point_at(ride,ride.gone-1.0)
		var ahead := Vector2(ahead3.x,ahead3.z).normalized()
		var left := Vector2(ahead.y,-ahead.x)
		var across := push.dot(left)
		var along := push.dot(ahead)
		var theirs: float = other[3].dot(ahead)
		var closing: float = float(ride.speed)-theirs
		var fellow: Dictionary = {} if thing is Dictionary else traffic._ride_of(thing)
		if not fellow.has("race"):
			fellow = {}
		var shoved := clampf(float(ride.side)+across,EDGE.x,EDGE.y)
		if absf(across)>absf(along) and absf(shoved-float(ride.side))>absf(across)*0.5:
			# Seitlich: Blech an Blech. Zwei Rennfahrer teilen sich den Weg.
			var share := 0.5 if not fellow.is_empty() else 1.0
			ride.side = lerpf(ride.side,shoved,share)
			ride.side_goal = ride.side
			if share<1.0:
				fellow.side = clampf(float(fellow.side)-across*0.5,EDGE.x,EDGE.y)
				fellow.side_goal = fellow.side
			ride.speed *= 1.0-minf(0.5,delta*0.9)
			if absf(other[3].dot(left))>4.0 and thing is Dictionary:
				bumped(id,ride,thing.car)
		else:
			# Vorn oder hinten. Quer im Weg stehendes schiebt ihn nie weiter als ein Stück je Bild.
			var reach := minf(push.length()/maxf(0.35,absf(along)/push.length()),0.6+absf(closing)*delta*2.0)
			var way := -1.0 if along<0.0 or absf(along)<0.01 else 1.0
			ride.gone = clampf(float(ride.gone)+way*reach,0.0,float(ride.length[-1]))
			if way<0.0 and closing>0.0:
				ride.speed = theirs-minf(closing*0.22,3.5)
				ride.jam = float(ride.get("jam",0.0))+0.12
				if not fellow.is_empty():
					fellow.speed = float(fellow.speed)+minf(closing*0.35,5.0)
				if closing>6.0:
					_thud(ride)
			elif way>0.0:
				ride.speed = maxf(ride.speed,minf(theirs,float(ride.speed)+4.0))
				ride.back = 0.0
	if moved:
		traffic._place(ride,0.0)


func _thud(ride: Dictionary) -> void:
	var now: float = world.clock.seconds()
	if now<float(ride.get("thud_at",0.0)):
		return
	ride.thud_at = now+0.6
	world.police_moves._bang(ride.car.global_position)
	if not multiplayer.get_peers().is_empty():
		world.police_moves._bang.rpc(ride.car.global_position)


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
	_gather()
	var own := _outline(car)
	for thing: Variant in _solids:
		if not thing is Dictionary and (not is_instance_valid(thing) or thing==car):
			continue
		var box := _outline(thing)
		if absf(float(box[4])-center.y)>2.2 or box[0].distance_squared_to(own[0])>reach*reach*1.4+90.0:
			continue
		# Wer gerade daneben fährt oder steht, sperrt die Spur auf seiner Seite.
		var rel: Vector2 = box[0]-own[0]
		var next_to: float = rel.dot(Vector2(own[2].y,-own[2].x))
		if absf(rel.dot(own[2]))<own[1].y+box[1].y+0.4 and absf(next_to)>1.2 and absf(next_to)<6.0:
			var theirs: float = float(ride.side)+next_to
			for lane: float in room:
				if absf(theirs-lane)<own[1].x+box[1].x+0.15 and absf(lane-float(ride.side))>0.6:
					room[lane] = 0.0
		if thing is Dictionary:
			# Bus und Bahn sind lang: mehrere Punkte über die ganze Länge.
			var steps := ceili(box[1].y*2.0/3.5)
			for k in steps+1:
				var spot: Vector2 = box[0]+box[2]*lerpf(-box[1].y,box[1].y,float(k)/steps)
				var seen := _on_track(traffic,ride,Vector3(spot.x,center.y,spot.y),reach)
				if seen.x<-1.0:
					continue
				var pull: float = maxf(1.0,ride.speed-box[3].dot(own[2]))
				var left: float = maxf(0.0,seen.x-3.4)*maxf(1.0,ride.speed)/pull
				for lane: float in room:
					if absf(seen.y-lane)<own[1].x+box[1].x+0.2:
						room[lane] = minf(room[lane],left)
			continue
		var other: Node3D = thing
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
	var own: Node3D = world.get_node_or_null(race.car)
	if own:
		own.race_safe = not race.get("dnf",false)
	for rival: Dictionary in race.field:
		var ride: Dictionary = world.population.road_traffic.rides.get(int(rival.ride),{})
		if ride.is_empty():
			continue
		ride.car.race_safe = rival.state=="drive"
		if rival.state=="drive":
			ride.race = true
			if fresh:
				ride.side = rival.side
				ride.side_goal = rival.side
				ride.gone = rival.gone
				ride.speed = 0.0
				world.population.road_traffic._place(ride,0.0)
				ride.car.reset_physics_interpolation()
		else:
			ride.erase("race")
	if fresh:
		_gates[id] = [_gate(race.start,race.start_way,"START · ZIEL",Color("#2f9e44")),_track(race)]
		if _mine(race):
			world.waypoints.clear()
			_show_plan(race)
			_shown = -1
			_cheered = 0
			Merchants.react(get_tree(),race.start,"greet")
	if _mine(race) and int(race.place)>0 and _cheered==0:
		_cheered = race.place
		_cheer(race)


var _cheered := 0


## Du bist im Ziel: Platz und Geld sofort, die anderen fahren noch zu Ende.
func _cheer(race: Dictionary) -> void:
	world.waypoints.clear()
	var tints := [Color("#ffd23a"),Color("#d7dde2"),Color("#d08a4a")]
	_shout("GEWONNEN" if race.place==1 else "PLATZ %d" % race.place,tints[race.place-1] if race.place<=3 else Color("#ff5a4a"),3.2)
	var gift: StringName = race.get("gift",&"")
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if gift!=&"" and player and race.peer==multiplayer.get_unique_id():
		player.gear.receive_stack(gift,1,{})
		player.gear.notice("Anbauteil gewonnen: %s" % Mods.ITEMS[gift][Mods.NAME])


@rpc("authority","call_remote","reliable")
func _over(id: int, why: String) -> void:
	var race: Dictionary = races.get(id,{})
	races.erase(id)
	for gate in _gates.get(id,[]):
		get_tree().create_timer(9.0).timeout.connect(gate.queue_free)
	_gates.erase(id)
	if race.is_empty():
		return
	var own: Node3D = world.get_node_or_null(race.car)
	if own:
		own.race_safe = false
	for rival: Dictionary in race.field:
		_free(int(rival.ride))
	if not _mine(race):
		return
	_bar.hide()
	_preview.hide()
	world.waypoints.clear()
	if race.phase==LINE:
		_say(why)
		return
	if race.place==0:
		_shout("DNF",Color("#ff5a4a"),3.0)
	_say("%s%s" % [why+"\n" if why!="" else "",_table(race)])


## Ergebnis: Platz, Name, Ausfälle.
func _table(race: Dictionary) -> String:
	var rows := []
	if int(race.place)>0:
		rows.append([int(race.place),"Du%s" % ("  ·  $%d" % int(race.won) if race.has("won") else "")])
	for rival: Dictionary in race.field:
		if rival.state=="home":
			rows.append([int(rival.place),name_of(rival.who)])
	rows.sort_custom(func(a,b): return a[0]<b[0])
	var lines := rows.map(func(row): return "%d.  %s" % row)
	if int(race.place)==0:
		lines.append("DNF  Du")
	for rival: Dictionary in race.field:
		if rival.state!="home":
			lines.append("%s  %s" % ["†" if rival.get("dead",false) else "DNF",rival.get("old",name_of(rival.who))])
	return "\n".join(lines)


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
			_preview.hide()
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
	# Die anderen drei Wagen schon bauen, damit beim Start nichts ruckelt.
	world.population.road_traffic.ready_racer()
	_offer_text.text = "%s\n%s  ·  fünf Fahrer  ·  Preisgeld $%d\n[%s] Zum Rennen herausfordern" % [name_of(data.who),preload("res://citizen_car.gd").MODEL_NAMES[data.style],data.prize,Bindings.display_name(&"race_challenge")]


func _show_race(_id: int, race: Dictionary) -> void:
	_offer.hide()
	if race.phase==LINE:
		var left := ceili(float(race.until)-world.clock.seconds())
		_preview.visible = left>3
		if left!=_shown:
			_shown = left
			if left<=3 and left>0:
				_shout(str(left),Color("#ff5a4a") if left>1 else Color("#ffc46b"))
				_tone(440.0)
		return
	if _shown!=0:
		_shown = 0
		_lap_seen = 1
		_preview.hide()
		_shout("LOS!",Color("#5fe08a"),1.0)
		_tone(880.0)
	var car: Node3D = world.get_node_or_null(race.car)
	if not car:
		return
	if int(race.place)>0:
		var wait := maxi(0,ceili(float(race.late)-world.clock.seconds()))
		_bar.text = "Platz %d  ·  Die anderen fahren noch  ·  %d s" % [race.place,wait]
		_bar.show()
		return
	race.done = _progress(race,car)
	var place: int = int(race.home)+1
	var next := INF
	for rival: Dictionary in race.field:
		var ride: Dictionary = world.population.road_traffic.rides.get(int(rival.ride),{})
		if rival.state=="drive" and not ride.is_empty() and float(ride.gone)>float(race.done):
			place += 1
			next = minf(next,float(ride.gone)-float(race.done))
	var lap := clampi(int((float(race.done)-float(race.from))/float(race.lap))+1,1,int(race.laps))
	if lap>_lap_seen:
		_lap_seen = lap
		_shout("LETZTE RUNDE" if lap==int(race.laps) else "RUNDE %d" % lap,Color("#ffc46b"),1.4)
	if _off:
		_bar.text = "Zurück auf die Strecke! Die Pfeile auf der Straße und die Linie auf der Karte zeigen den Weg."
		_bar.show()
		return
	var text := "Runde %d/%d  ·  %d. Platz von 5  ·  noch %d m" % [lap,int(race.laps),place,roundi(maxf(0.0,float(race.goal)-float(race.done)))]
	if next<INF:
		text += "  ·  %d m zum Vordermann" % roundi(next)
	if float(race.late)>0.0:
		text += "  ·  Zeit %d s" % maxi(0,ceili(float(race.late)-world.clock.seconds()))
	_bar.text = text
	_bar.show()


var _lap_seen := 1


## Eigene Rennstrecke für die Karte (county_map.gd), leer = kein Rennen.
func own_track() -> PackedVector3Array:
	for race: Dictionary in races.values():
		if _mine(race):
			return race.points
	return PackedVector3Array()


func _show_plan(race: Dictionary) -> void:
	_plan_text.text = "Rundkurs  ·  %d Runden zu %d m  ·  zusammen %s km" % [race.laps,roundi(race.lap),("%.1f" % ((float(race.goal)-float(race.from))/1000.0)).replace(".",",")]
	_plan.roads = world.population.roads.travel
	_plan.track = race.points
	_plan.queue_redraw()
	_preview.show()


## Die Strecke von oben: Straßen grau, Rundkurs pink mit Pfeilen, Start und Ziel kariert.
class Plan extends Control:
	var roads
	var track := PackedVector3Array()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#1b252b"))
		if track.size()<3:
			return
		var box := Rect2(Vector2(track[0].x,track[0].z),Vector2.ZERO)
		for point in track:
			box = box.expand(Vector2(point.x,point.z))
		var scale_by := minf((size.x-70.0)/maxf(60.0,box.size.x),(size.y-70.0)/maxf(60.0,box.size.y))
		var middle := box.get_center()
		var flat := func(at: Vector2) -> Vector2: return size*0.5+(at-middle)*scale_by
		var frame := Rect2(Vector2.ZERO,size)
		for road: Dictionary in roads.street_segments:
			var a: Vector2 = flat.call(roads.graph.get_point_position(road.a))
			var b: Vector2 = flat.call(roads.graph.get_point_position(road.b))
			if not frame.intersects(Rect2(a,b-a).abs().grow(1.0)):
				continue
			# Am Rand abschneiden, damit nichts aus dem Fenster ragt.
			var from := _inside(a,b,frame)
			var to := _inside(b,a,frame)
			draw_line(from,to,Color("#46565f"),maxf(3.0,8.0*scale_by),true)
		var line := PackedVector2Array()
		for point in track:
			line.append(flat.call(Vector2(point.x,point.z)))
		line.append(line[0])
		draw_polyline(line,Color("#120a10"),9.0,true)
		draw_polyline(line,Color("#ff3f9a"),5.0,true)
		var gone := 0.0
		for i in line.size()-1:
			var step := line[i].distance_to(line[i+1])
			if fmod(gone,64.0)+step>=64.0:
				var way := line[i].direction_to(line[i+1])
				var side := way.orthogonal()
				var tip := line[i]+way*8.0
				draw_colored_polygon(PackedVector2Array([tip,line[i]-way*5.0+side*7.0,line[i]-way*5.0-side*7.0]),Color("#fff3d8"))
			gone += step
		var way := line[0].direction_to(line[1])
		for row in 2:
			for column in 6:
				var at: Vector2 = line[0]+way*(row-0.5)*5.0+way.orthogonal()*(column-2.5)*5.0
				draw_rect(Rect2(at-Vector2(2.5,2.5),Vector2(5,5)),Color("#f4f4f0") if (row+column)%2==0 else Color("#111315"))
		var spot := line[0]+Vector2(14,-12)
		draw_string_outline(ThemeDB.fallback_font,spot,"Start und Ziel",HORIZONTAL_ALIGNMENT_LEFT,-1,15,6,Color("#0c1012"))
		draw_string(ThemeDB.fallback_font,spot,"Start und Ziel",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#fff3d8"))

	static func _inside(at: Vector2, other: Vector2, frame: Rect2) -> Vector2:
		if frame.has_point(at):
			return at
		var best := at
		var near := INF
		var corners := [frame.position,Vector2(frame.end.x,frame.position.y),frame.end,Vector2(frame.position.x,frame.end.y)]
		for i in 4:
			var hit: Variant = Geometry2D.segment_intersects_segment(at,other,corners[i],corners[(i+1)%4])
			if hit is Vector2 and at.distance_squared_to(hit)<near:
				near = at.distance_squared_to(hit)
				best = hit
		return best


## Die Fahrbahn: Pfeile auf der Straße und vor jeder Kurve eine Tafel, die in die richtige Straße zeigt.
## Zwei Meshes für die ganze Strecke, ohne Kollision.
func _track(race: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var arrows := SurfaceTool.new()
	var boards := SurfaceTool.new()
	arrows.begin(Mesh.PRIMITIVE_TRIANGLES)
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: PackedVector3Array = race.points
	var count := points.size()
	var chevron := func(tool: SurfaceTool, at: Vector3, ahead: Vector3, side: Vector3, wide: float, deep: float, thick: float):
		# Zwei Balken, vorn in der Spitze verbunden.
		for hand in [-1.0,1.0]:
			var tip := at+ahead*deep
			var back: Vector3 = at+side*wide*hand
			for corner: Vector3 in [tip,back,back-ahead*thick,tip,back-ahead*thick,tip-ahead*thick]:
				tool.add_vertex(corner)
	var next_arrow := 16.0
	var next_board := 0.0
	for i in count:
		var gone: float = race.lengths[i]-float(race.from)
		var way := points[i].direction_to(points[(i+2)%count])
		way = Vector3(way.x,0,way.z).normalized()
		if way==Vector3.ZERO:
			continue
		if gone>=next_arrow and gone<float(race.lap)-10.0:
			next_arrow = gone+17.0
			chevron.call(arrows,points[i]+Vector3.UP*0.03+Vector3.UP.cross(way)*2.65,way,way.cross(Vector3.UP),1.25,2.4,1.5)
		if gone<next_board:
			continue
		# Kommt in den nächsten Metern eine echte Kurve?
		var j := i
		while j<i+count and points[i].distance_to(points[j%count])<24.0:
			j += 1
		var later := points[j%count].direction_to(points[(j+2)%count])
		var bend := Vector2(way.x,way.z).angle_to(Vector2(later.x,later.z))
		if absf(bend)<0.7:
			continue
		next_board = gone+45.0
		var right := way.cross(Vector3.UP)
		var turn := right*signf(bend)
		var stand := points[i]+way*34.0-right*2.65
		for piece in 4:
			chevron.call(boards,stand+Vector3.UP*2.1+turn*(piece-1.5)*1.7,turn,Vector3.UP,0.7,0.7,0.75)
		for post in [-1.0,1.0]:
			var foot: Vector3 = stand+right*3.6*post
			for corner: Vector3 in [Vector3(-1,0,0),Vector3(1,0,0),Vector3(1,1,0),Vector3(-1,0,0),Vector3(1,1,0),Vector3(-1,1,0)]:
				boards.add_vertex(foot+right*corner.x*0.07+Vector3.UP*corner.y*3.0)
	for pair in [[arrows,Color("#ff3f9a",0.62)],[boards,Color("#ffd23a",1.0)]]:
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		skin.albedo_color = pair[1]
		if pair[1].a<1.0:
			skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mesh := MeshInstance3D.new()
		mesh.mesh = pair[0].commit()
		mesh.material_override = skin
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
	return root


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
	for car: Node in get_tree().get_nodes_in_group("county_vehicle"):
		car.set("race_safe",false)
	races.clear()
	heirs.clear()
	_cheered = 0
	_offered = 0
	if _layer:
		_offer.hide()
		_bar.hide()
		_big.text = ""
