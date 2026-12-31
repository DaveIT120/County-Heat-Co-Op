extends Node

const Outfits := preload("res://outfit_catalog.gd")
const Citizen := preload("res://city_resident.gd")
const MASK_TIME := 1.15
const CALL_TIME := 3.2
const ABANDONED_FOR := 2880.0
## Ablauf einer Fahndung:
## 1. Alle Einheiten fahren zum gemeldeten Ort und suchen dort (kein Countdown).
## 2. Finden sie den Spieler, beginnt die Jagd; danach suchen sie dort, wo er zuletzt gesehen wurde.
## 3. SEARCH_TIME Sekunden erfolglose Suche vor Ort, auch wenn sie dicht dran sind: Der Flucht-Countdown
##    läuft, gesucht wird im ungefähren Gebiet. Bei 0 sind alle Sterne weg.
## Kommt gar keine Einheit an, geht es nach RESPONSE_TIME trotzdem mit Schritt 3 weiter.
const SEARCH_TIME := 30.0
const RESPONSE_TIME := 120.0
## So lange nach dem letzten Kontakt laufen die Einheiten noch auf den Punkt selbst zu, dann suchen sie drumherum.
const SWEEP_AFTER := 4.0
const ESCAPE_BASE := 20.0
const ESCAPE_PER_STAR := 12.0
## Während der Flucht kennt die Polizei nur ein ungefähres Gebiet um den Spieler. Alle AREA_INTERVAL
## Sekunden gibt es ein neues; je länger die Flucht dauert, desto weiter liegt es daneben.
const AREA_INTERVAL := 12.0
## Punkte bis zum nächsten Stern ab 1, 2, 3, 4 Sternen: Zivilist 1, Polizist 2.
const STAR_POINTS := [0,5,8,12,18,26]
const STAR_GAP := 25.0
## Bei einem Massaker (anderthalbmal so viele Punkte wie nötig) geht es schneller.
const RAMPAGE_GAP := 9.0
const AREA_ERROR := 18.0
## So lange und so nah gilt ein Mord für einen Zeugen als beobachtet.
const MURDER_FRESH := 12.0
const MURDER_SIGHT := 18.0
const AREA_ERROR_GROWTH := 0.6
const AREA_ERROR_MAX := 50.0

var world: Node3D
var states := {}
var robbed_until := {}
var _mask_jobs := {}
var _mask_visuals := {}
var _calls := {}
var _call_views := {}
var _local_hud_tick := 0.0
var _loot_manifest := {}
var _loot_progress := {}
var _loot_tokens := {}
var _loot_owner := {}
var _next_loot_token := 0
## Feste Fahndungsstufe pro Spieler (z. B. Uhrwerk-Heist): 0 = keine Sterne, 1-5 = genau so viele,
## kein Eintrag = normales Verhalten.
var heist_locks := {}


## Notwehr (nur Host): Wer selbst eine Schlägerei mit einem Spieler anfängt, um den kümmert sich die Polizei nicht.
## [Figur, letzter Ort, gültig bis]
var _brawlers := []
const DEFENSE_TIME := 60.0
const DEFENSE_REACH := 28.0


## Diese Figur geht auf den Spieler los. Polizei und wer sich nur wehrt, zählt nicht.
func struck_first(peer: int, actor: Node3D) -> void:
	if not multiplayer.is_server() or not actor is Citizen or actor.uniform or actor.response_uniform in ["swat","military","fbi","ghost"] or actor.last_attacker==peer and not actor.has_meta("struck_first"):
		return
	actor.set_meta("struck_first",peer)
	for entry in _brawlers:
		if is_same(entry[0],actor):
			entry[1] = actor.global_position
			entry[2] = world.clock.seconds()+DEFENSE_TIME
			return
	_brawlers.append([actor,actor.global_position,world.clock.seconds()+DEFENSE_TIME])


## Läuft hier gerade Notwehr? Dann ruft niemand wegen Schlägerei, Waffe oder Schüssen an.
func defended(at: Vector3, reach := DEFENSE_REACH) -> bool:
	for i in range(_brawlers.size()-1,-1,-1):
		var entry: Array = _brawlers[i]
		if world.clock.seconds()>float(entry[2]):
			_brawlers.remove_at(i)
			continue
		if is_instance_valid(entry[0]):
			entry[1] = entry[0].global_position
		if at.distance_to(entry[1])<reach:
			return true
	return false


## Ist der Tote hier einer, der selbst angefangen hat?
func _asked_for_it(at: Vector3) -> bool:
	for entry in _brawlers:
		if is_instance_valid(entry[0]) and entry[0].health<=0 and not entry[0].has_meta("struck_done") and at.distance_to(entry[0].global_position)<2.6:
			entry[0].set_meta("struck_done",true)
			entry[1] = entry[0].global_position
			entry[2] = world.clock.seconds()+DEFENSE_TIME
			return true
	return false


func _state(peer: int) -> Dictionary:
	if not states.has(peer):
		states[peer] = {"masked":false,"stars":0,"traffic":false,"victims":0,"nonlethal":false,"kill_at":Vector3.INF,"kill_time":-100.0,"star_at":-100.0,"last_seen":-100.0,
			"position":Vector3.INF,"next_dispatch":0.0,"lead_time":-100.0,
			"engaged":false,"since":0.0,"arrived":0.0,"escape_until":0.0,"escape_start":0.0,"area":Vector3.INF,"next_area":0.0}
	return states[peer]


func masked(peer: int) -> bool:
	return _state(peer).masked


func wanted(peer: int) -> int:
	return _state(peer).stars


## Nur ein Einbruch, kein Toter bekannt: Die Polizei will festnehmen, benutzt Taser und der Stern ist blau.
func nonlethal(peer: int) -> bool:
	var state := _state(peer)
	return int(state.stars)>0 and bool(state.get("nonlethal",false))


## Es gibt einen Beweis für einen Toten: Aus dem blauen Stern wird ein gelber.
func turn_lethal(peer: int) -> void:
	if multiplayer.is_server() and nonlethal(peer):
		var state := _state(peer)
		state.nonlethal = false
		state.star_at = world.clock.seconds()
		state.victims = 0
		_publish(peer)


## Festgenommen: Fahndung vorbei, Maske ab.
func arrested(peer: int) -> void:
	drop_calls(peer)
	var state := _state(peer)
	state.stars = 0
	state.masked = false
	state.traffic = false
	state.nonlethal = false
	state.victims = 0
	state.next_dispatch = 0.0
	_mask_jobs.erase(peer)
	_publish(peer)


## Hat dieser Zeuge gerade einen Mord des Spielers gesehen?
func _saw_murder(peer: int, witness: Node3D) -> bool:
	var state := _state(peer)
	var at: Vector3 = state.get("kill_at",Vector3.INF)
	if not at.is_finite() or world.clock.seconds()-float(state.kill_time)>MURDER_FRESH or not is_instance_valid(witness) or not witness is Citizen or witness.global_position.distance_to(at)>MURDER_SIGHT:
		return false
	return world.population._can_see(witness,at+Vector3.UP*0.5)


func last_position(peer: int) -> Vector3:
	return _state(peer).position


func last_contact(peer: int) -> float:
	return _state(peer).last_seen


## Zeitpunkt der letzten Meldung (last_position).
func lead_time(peer: int) -> float:
	return _state(peer).lead_time


## Restliche Sekunden bis zum Entkommen, -1 ohne laufende Flucht.
func escape_left(peer: int) -> float:
	var until := float(_state(peer).escape_until)
	return maxf(0.0,until-world.clock.seconds()) if until>0.0 and wanted(peer)>0 else -1.0


## Mitte des Gebiets, das die Polizei gerade absucht: vor der Flucht der letzte bekannte Ort, während der
## Flucht die ungefähre Gegend des Spielers. Vector3.INF, solange sie ihn sieht.
func search_area(peer: int) -> Vector3:
	var state := _state(peer)
	if int(state.stars)<=0:
		return Vector3.INF
	if float(state.escape_until)>0.0:
		return state.area
	return state.position if world.clock.seconds()-float(state.lead_time)>SWEEP_AFTER else Vector3.INF


## Eine Einheit ist am gesuchten Ort angekommen (nur Host).
func unit_on_scene(peer: int) -> void:
	var state := _state(peer)
	if float(state.arrived)<=0.0:
		state.arrived = world.clock.seconds()


## Sekunden, die noch gesucht wird, bevor das Entkommen anfängt; -1 = keine Fahndung oder schon auf der Flucht.
## Solange man gesehen wird, bleibt die Uhr oben stehen.
func chase_left(peer: int) -> float:
	var state := _state(peer)
	if int(state.stars)<=0 or float(state.escape_until)>0.0 or int(heist_locks.get(peer,-1))>0:
		return -1.0
	return maxf(0.0,float(state.get("cold_at",0.0))-world.clock.seconds()) if float(state.get("cold_at",0.0))>0.0 else -1.0


## Nur Host: Wann ist die Spur kalt? Nur große Sprünge gehen übers Netz, den Rest zählt jeder selbst.
func _share_chase(peer: int, state: Dictionary, now: float) -> void:
	var from := maxf(float(state.last_seen),float(state.arrived)) if float(state.arrived)>0.0 else float(state.last_seen)
	var cold := float(state.since)+RESPONSE_TIME if float(state.arrived)<=0.0 and not state.engaged else from+SEARCH_TIME
	if absf(cold-float(state.get("cold_at",0.0)))<0.8 and now<cold:
		return
	state.cold_at = cold
	if peer!=multiplayer.get_unique_id() and multiplayer.get_peers().has(peer):
		_receive_chase.rpc_id(peer,cold)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_chase(cold: float) -> void:
	_state(multiplayer.get_unique_id()).cold_at = cold


## Bestechen: was es kostet, die Fahndung am Telefon verschwinden zu lassen. Jeder weitere Anruf am selben Tag
## kostet die Hälfte mehr.
const BRIBE := [0,350,900,2000,4200,8000]


func bribe_price(peer: int) -> int:
	var stars := clampi(wanted(peer),0,5)
	if stars==0:
		return 0
	var state := _state(peer)
	var again: int = int(state.get("bribes",0)) if int(state.get("bribe_day",-1))==world.clock.day_index() else 0
	return roundi((150 if nonlethal(peer) else int(BRIBE[stars]))*(1.0+0.5*again)/10.0)*10


func request_bribe() -> void:
	if multiplayer.is_server():
		_bribe(multiplayer.get_unique_id())
	else:
		_ask_bribe.rpc_id(1)


@rpc("any_peer","call_remote","reliable")
func _ask_bribe() -> void:
	if multiplayer.is_server():
		_bribe(multiplayer.get_remote_sender_id())


func _bribe(peer: int) -> void:
	var state := _state(peer)
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	var cost := bribe_price(peer)
	if cost<=0 or not player or player.health<=0:
		return
	if heist_locks.has(peer) and int(heist_locks[peer])>0:
		world.market._workshop_feedback(peer,"„Dafür reicht kein Geld der Welt.“")
		return
	if not world.market.pay(peer,cost):
		world.market._workshop_feedback(peer,"Das kostet $%d. So viel hast du nicht." % cost)
		return
	state.bribes = 1+(int(state.get("bribes",0)) if int(state.get("bribe_day",-1))==world.clock.day_index() else 0)
	state.bribe_day = world.clock.day_index()
	if peer!=multiplayer.get_unique_id():
		_bribed.rpc_id(peer,state.bribes,state.bribe_day)
	drop_calls(peer)
	state.stars = 0
	state.traffic = false
	state.victims = 0
	state.next_dispatch = 0.0
	_set_escape(peer,0.0)
	_publish(peer)
	world.market._workshop_feedback(peer,"„Welche Akte?“ Die Sterne sind weg. · $%d" % cost)


@rpc("authority","call_remote","reliable")
func _bribed(times: int, day: int) -> void:
	_state(multiplayer.get_unique_id()).bribes = times
	_state(multiplayer.get_unique_id()).bribe_day = day


func escape_time(stars: int) -> float:
	return ESCAPE_BASE+ESCAPE_PER_STAR*stars


func can_change_mask(peer: int, player: Node3D) -> bool:
	if not is_instance_valid(player) or player.car_pose>0.03:
		return false
	var site: Node3D = world.city.nearest_building(player.global_position,12.0)
	# Uhrwerk-Einbruch: Die Maske bleibt auf, bis man stirbt, die Mission scheitert oder man in der Bar ist.
	var mission: Node = world.get("heist")
	if mission and mission.has_method("mask_locked") and mission.mask_locked(peer):
		return false
	# In den eigenen vier Wänden jederzeit auf und ab.
	if world.furniture.home_for(peer)!="" and (not masked(peer) or wanted(peer)==0):
		return true
	if masked(peer):
		# Draußen immer, auch mit Sternen. Nur drinnen bleibt sie auf.
		if world.city.garage_at(player.global_position):
			return false
		if not site or not site.inside_footprint(player.global_position,0.0):
			return true
		var height: float = site.to_local(player.global_position).y
		var roof: float = site.ground_height+site.storeys*site.STOREY if site.ground_height>0 else 0.0
		if site.has_meta("decks"):
			roof = float(site.get_meta("decks"))*3.65
		return roof<=0.0 or height<=0.0 or height>roof
	# Gelände des Zentralamts (Zaun, Hof, Gebäude): Maske erlaubt.
	var heist: Node = world.get("heist")
	if heist and heist.has_method("mask_allowed") and heist.mask_allowed(player.global_position):
		return true
	return viable(site)


func send_mask_input(held: bool) -> void:
	if held and not can_change_mask(multiplayer.get_unique_id(),world.players.get_node_or_null(str(multiplayer.get_unique_id()))):
		return
	if multiplayer.is_server():
		_mask_input(multiplayer.get_unique_id(),held)
	else:
		_request_mask.rpc_id(1,held)


@rpc("any_peer","call_remote","reliable")
func _request_mask(held: bool) -> void:
	if multiplayer.is_server():
		_mask_input(multiplayer.get_remote_sender_id(),held)


func _mask_input(peer: int, held: bool) -> void:
	if not held:
		if _mask_jobs.has(peer) and not _mask_jobs[peer].get("forced",false):
			_mask_jobs.erase(peer)
			_pose_mask(peer,-1.0,true)
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not can_change_mask(peer,player):
		return
	var state := _state(peer)
	var start: float = world.clock.seconds()
	_mask_jobs[peer] = {"at":player.global_position,"start":start,"on":not state.masked}
	_pose_mask(peer,start,not state.masked)


func force_mask(peer: int) -> void:
	if not multiplayer.is_server() or masked(peer):
		return
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or player.car_pose>0.03 or _mask_jobs.has(peer):
		return
	var start: float = world.clock.seconds()
	_mask_jobs[peer] = {"at":player.global_position,"start":start,"on":true,"forced":true}
	_pose_mask(peer,start,true)


## Sofort maskiert (ohne Aufsetz-Animation), z. B. beim Eintreffen am Zentralamt.
func put_on_mask(peer: int) -> void:
	if not multiplayer.is_server() or masked(peer):
		return
	_mask_jobs.erase(peer)
	_pose_mask(peer,-1.0,true)
	_state(peer).masked = true
	_publish(peer)


func clear_mask(peer: int) -> void:
	_mask_jobs.erase(peer)
	_pose_mask(peer,-1.0,false)
	_state(peer).masked = false
	_publish(peer)


func mask_pose(peer: int) -> Vector2:
	var visual: Dictionary = _mask_visuals.get(peer,{})
	if visual.is_empty():
		return Vector2(-1,0)
	var progress: float = (world.clock.seconds()-float(visual.start))/MASK_TIME
	return Vector2(clampf(progress,0.0,1.0),-1.0 if visual.on else -2.0) if progress<1.10 else Vector2(-1,0)


func _pose_mask(peer: int, start: float, wearing: bool) -> void:
	_receive_mask_pose(peer,start,wearing)
	if not multiplayer.get_peers().is_empty():
		_receive_mask_pose.rpc(peer,start,wearing)


@rpc("authority","call_remote","reliable")
func _receive_mask_pose(peer: int, start: float, wearing: bool) -> void:
	if start<0.0:
		_mask_visuals.erase(peer)
	else:
		_mask_visuals[peer] = {"start":start,"on":wearing}


func viable(site: Node3D) -> bool:
	return is_instance_valid(site) and not site.get_meta("private_property",false) and not site.get_meta("underground_bar",false) and site.get_meta("kind","") in ["house","villa","terrace","apartment","office","hotel","market","bank","jeweler","cafe","garage","dealer","fuel","stash","casino","guns","clothing","hospital","firehouse"]


func can_fire(peer: int, at: Vector3) -> bool:
	var range_bounds: Rect2 = Rect2(world.field_site.RANGE_CENTER-world.field_site.RANGE_SIZE/2,world.field_site.RANGE_SIZE).grow(4.0)
	return masked(peer) or range_bounds.has_point(Vector2(at.x,at.z)) or world.secret.contains(at) or world.facility.contains(at)


## Meldung an alle Einheiten: Hubschrauber, Streifen, Beamte zu Fuß, Zeugen und Kameras.
func spot(peer: int, at: Vector3, contact := true) -> void:
	if multiplayer.is_server() and wanted(peer) > 0:
		if world.hideout.hides(peer):
			return
		if world.canals.contains(at):
			at = world.canals.surface(world.players.get_node(str(peer))) if world.players.has_node(str(peer)) else at
		var state := _state(peer)
		if not contact and world.lighting.hidden(peer):
			# Im Dunkeln verborgen: Gemeldet wird nur die Gegend. Genaueres weiß erst, wer ihn wirklich sieht.
			if not state.position.is_finite() or state.stars<=1 and world.clock.seconds()-float(state.last_seen)>20.0:
				state.position = _vague(at)
		else:
			state.position = at
		at = state.position
		state.last_seen = world.clock.seconds()
		state.lead_time = state.last_seen
		state.engaged = state.engaged or contact
		if state.last_seen >= float(state.get("next_lead",0.0)) and not multiplayer.get_peers().is_empty():
			state.next_lead = state.last_seen+0.40
			_receive_lead.rpc(peer,at,state.last_seen)


func _vague(at: Vector3) -> Vector3:
	var off := Vector2.from_angle(randf()*TAU)*randf_range(16.0,28.0)
	return at+Vector3(off.x,0,off.y)


@rpc("authority","call_remote","unreliable_ordered")
func _receive_lead(peer: int, at: Vector3, time: float) -> void:
	var state := _state(peer)
	state.position = at
	state.last_seen = time
	state.lead_time = time


func evidence(peer: int, at: Vector3, witness: Node3D, police := false, attacked := false) -> void:
	if not multiplayer.is_server() or not masked(peer) or int(heist_locks.get(peer,-1))==0 or world.hideout.hides(peer):
		return
	if is_instance_valid(witness) and ((witness is Citizen and not witness.reports_to_police()) or witness.has_meta("cashier") or world.security.is_subdued(witness)):
		return
	if wanted(peer)==0 and (world.gangs.war_zone(at,peer) or defended(at)) and not _saw_murder(peer,witness):
		# Bandenkrieg oder Notwehr: Niemand mischt sich ein, solange kein Unbeteiligter stirbt.
		return
	if wanted(peer)>0:
		spot(peer,at)
		if police and nonlethal(peer) and _saw_murder(peer,witness):
			turn_lethal(peer)
		if not attacked:
			return
	if police:
		_confirm(peer,at,0,_saw_murder(peer,witness))
		return
	if not is_instance_valid(witness) or witness.health <= 0 or witness.call_progress>=0.0:
		return
	_start_call(peer,at,witness,false)
	if _calls.get(peer,{}).has(witness.get_instance_id()):
		_calls[peer][witness.get_instance_id()]["murder"] = _saw_murder(peer,witness)


func office_call(peer: int, at: Vector3, owner: Node3D) -> void:
	if multiplayer.is_server() and owner.has_meta("casino_owner"):
		_start_call(peer,at,owner,true)


## Mitten im Faustkampf, gerade getroffen oder bewusstlos: Da telefoniert niemand.
func _cannot_phone(actor: Node3D) -> bool:
	return actor.has_method("no_phone") and actor.no_phone() or world.brawl.engaged(actor)


func _start_call(peer: int, at: Vector3, witness: Node3D, trespass: bool) -> void:
	if _cannot_phone(witness):
		return
	var start: float = world.clock.seconds()
	if not _calls.has(peer):
		_calls[peer] = {}
		_publish_call(peer,start)
	_calls[peer][witness.get_instance_id()] = {"start":start,"at":at,"trespass":trespass}
	witness.call_progress = 0.0


## Ein Zivilist hat Blut gefunden (county_gore.gd) und ruft an.
func blood_call(peer: int, at: Vector3, witness: Node3D, place: int) -> void:
	if wanted(peer)>0 and not nonlethal(peer) or hidden_in_bar(peer):
		return
	_start_call(peer,at,witness,true)
	if _calls.get(peer,{}).has(witness.get_instance_id()):
		_calls[peer][witness.get_instance_id()]["blood"] = place


## Der Anrufer ist ausgeschaltet.
func drop_call(peer: int, caller: int) -> bool:
	var calls: Dictionary = _calls.get(peer,{})
	if not calls.erase(caller):
		return false
	var actor := instance_from_id(caller) as Node3D
	if is_instance_valid(actor):
		actor.call_progress = -1.0
	if calls.is_empty():
		_calls.erase(peer)
		_publish_call(peer,-1.0)
	return true


## Laufende Anrufe wegen dieses Spielers abbrechen.
func drop_calls(peer: int) -> void:
	for id in _calls.get(peer,{}):
		var actor := instance_from_id(id) as Node3D
		if is_instance_valid(actor):
			actor.call_progress = -1.0
	if _calls.erase(peer):
		_publish_call(peer,-1.0)


func confirm_blood(peer: int, at: Vector3) -> void:
	turn_lethal(peer)
	_confirm(peer,at)


func calling_cues(peer: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _calls.get(peer,{}):
		var actor := instance_from_id(id) as Node3D
		if is_instance_valid(actor):
			result.append({"at":actor.global_position,"value":actor.call_progress,"calling":true})
	return result


func alarm(peer: int, at: Vector3) -> void:
	if multiplayer.is_server() and masked(peer):
		_confirm(peer,at,0,false)


func pedestrian_hit(peer: int, at: Vector3) -> void:
	vehicle_alarm(peer,at)


func vehicle_alarm(peer: int, at: Vector3) -> void:
	if not multiplayer.is_server() or peer <= 0 or world.players.get_node_or_null(str(peer)) == null:
		return
	var state := _state(peer)
	var newly_identified := not bool(state.traffic)
	var previous_stars := int(state.stars)
	state.traffic = true
	_confirm(peer,at)
	if newly_identified and previous_stars == state.stars:
		_publish(peer)


func killed(peer: int, was_police: bool, at: Vector3) -> void:
	if multiplayer.is_server():
		world.street_cops.lost(at)
		if was_police and not world.gangs.fallen_here(at):
			world.gangs.police_down(at)
	if not multiplayer.is_server() or world.gangs.fallen_here(at) or _asked_for_it(at):
		return
	var state := _state(peer)
	state.kill_at = at
	state.kill_time = world.clock.seconds()
	# Wer gerade die Polizei ruft und den Mord sieht, meldet auch den.
	for id in _calls.get(peer,{}):
		var caller := instance_from_id(id) as Node3D
		if is_instance_valid(caller) and _saw_murder(peer,caller):
			_calls[peer][id]["murder"] = true
	if state.stars<=0:
		return
	if nonlethal(peer):
		# Ein toter Polizist oder ein Mord vor Zeugen ist der Beweis. Sonst muss erst jemand die Leiche finden.
		if was_police or world.clock.seconds()-float(state.last_seen)<1.5:
			turn_lethal(peer)
		else:
			state.victims += 2 if was_police else 1
			return
	# Jeder weitere Stern kostet mehr und kommt frühestens STAR_GAP Sekunden nach dem letzten.
	state.victims += 2 if was_police else 1
	_escalate(peer,state,at if world.clock.seconds()-state.last_seen < 4.0 else state.position)


## Genug Tote für den nächsten Stern? Was darüber hinausgeht, zählt schon für den übernächsten.
func _escalate(peer: int, state: Dictionary, at: Vector3) -> void:
	var need: int = STAR_POINTS[clampi(int(state.stars),1,STAR_POINTS.size()-1)]
	if int(state.stars)>=6 or int(state.victims)<need or nonlethal(peer):
		return
	if world.clock.seconds()-float(state.star_at)<(RAMPAGE_GAP if int(state.victims)*2>=need*3 else STAR_GAP):
		return
	state.victims -= need
	_confirm(peer,at,1)


## In der Bar ist man untergetaucht: Dort gibt es keine Sterne, auch keine neuen.
func hidden_in_bar(peer: int) -> bool:
	var bar: Node3D = world.get("bar")
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	return is_instance_valid(bar) and player!=null and bar.contains(player.global_position)


func _confirm(peer: int, at: Vector3, escalation := 0, lethal := true) -> void:
	if hidden_in_bar(peer):
		return
	var state := _state(peer)
	var lock := int(heist_locks.get(peer,-1))
	if lock==0:
		return
	if lock>0:
		escalation = 0
		state.nonlethal = false
		if int(state.stars)!=lock:
			state.stars = lock
			state.next_dispatch = 0.0
			_publish(peer)
		spot(peer,at)
		_send_response(peer,state)
		return
	if state.stars == 0:
		state.nonlethal = not lethal
		state.victims = 0
		state.engaged = false
		state.arrived = 0.0
		state.since = world.clock.seconds()
	if escalation>0:
		state.nonlethal = false
	var level := clampi(state.stars+escalation,1,6)
	var changed := level != int(state.stars)
	state.stars = level
	if changed:
		state.star_at = world.clock.seconds()
	spot(peer,at,false)
	if changed:
		state.next_dispatch = 0.0
		_publish(peer)
	_send_response(peer,state)


func _send_response(peer: int, state: Dictionary) -> void:
	var now: float = world.clock.seconds()
	if wanted(peer) > 0 and state.position.is_finite() and now >= float(state.next_dispatch):
		state.next_dispatch = now+2.0
		var area := search_area(peer)
		world.population.ensure_pursuit(peer,state.stars,area if area.is_finite() else state.position)


func mark_robbed(peer: int, site: Node3D) -> void:
	if not multiplayer.is_server() or not masked(peer) or not viable(site) or remaining(site)>0.0:
		return
	var id := String(site.name)
	var until: float = world.clock.minutes+ABANDONED_FOR
	_robbed(id,until)
	if not multiplayer.get_peers().is_empty():
		_robbed.rpc(id,until)


@rpc("authority","call_remote","reliable")
func _robbed(id: String, until: float) -> void:
	if until > 0.0:
		robbed_until[id] = until
	else:
		robbed_until.erase(id)
		var site := world.city.get_node_or_null(NodePath(id)) as Node3D
		if site:
			if site.has_meta("bank_vault"):
				world.security.restock_bank(site)
			site.mark_for_refurbishment()


func finish_restock(id: String) -> void:
	if not multiplayer.is_server():
		return
	_robbed(id,0.0)
	if not multiplayer.get_peers().is_empty():
		_robbed.rpc(id,0.0)


func remaining(site: Node3D) -> float:
	return maxf(0.0,float(robbed_until.get(String(site.name),0.0))-world.clock.minutes) if is_instance_valid(site) else 0.0


func loot_manifest(site: Node3D) -> Dictionary:
	var key := "%s/%d" % [site.name,site.room_generation()]
	var entry: Dictionary = _loot_manifest.get(key,{"next":0,"items":{}})
	_loot_manifest[key] = entry
	if entry.next>site.storeys:
		return entry
	var floor_index: int = entry.next
	site.ensure_ground_room()
	var room: Node3D = site.ground_room if floor_index==0 else site._load_upper_room(floor_index-1)
	if floor_index==0 and site.has_meta("drink_cases"):
		for crate in site.get_meta("drink_cases"):
			entry.items[crate.action] = [0,crate.global_position]
	if site.has_meta("bank_vault") and floor_index==(site.storeys if site.has_meta("owner_office") else 0):
		var vault: Node3D = site.get_meta("bank_vault")
		entry.items[vault.action] = [floor_index,vault.global_position]
		var lockers := site.get_node_or_null("CasinoLockers")
		if lockers:
			for locker in lockers.get_children():
				entry.items[locker.action] = [floor_index,locker.global_position]
	if room:
		for fixture in room.get_children():
			if fixture.get("reward")!=null and fixture.reward not in [&"",&"safe_key",&"lockpick"] and not Outfits.ITEMS.has(fixture.reward):
				entry.items[fixture.action] = [floor_index,fixture.global_position]
	entry.next += 1
	return entry


func stamp_loot(site: Node3D, fixture: Node3D) -> Dictionary:
	if not viable(site) or fixture.reward in [&"safe_key",&"lockpick"] or Outfits.ITEMS.has(fixture.reward):
		return {}
	_next_loot_token += 1
	var token := {"id":_next_loot_token,"item":fixture.reward,"site":String(site.name),"title":site.profile.title,"at":site.global_position,
		"difficulty":float(site.profile.difficulty),"epoch":site.layout_epoch,"fixture":fixture.action}
	_loot_tokens[_next_loot_token] = token
	return token


func loot_taken(peer: int, state: Dictionary) -> void:
	var token: Dictionary = state.get("loot_token",{})
	if token.is_empty() or not _loot_tokens.has(token.get("id",0)):
		return
	_loot_owner[token.id] = peer
	var site := world.city.get_node_or_null(NodePath(token.get("site",""))) as Node3D if not token.is_empty() else null
	if not site or site.layout_epoch!=token.epoch:
		return
	var key := "%s/%d" % [site.name,site.room_generation()]
	_record_loot(key,token.fixture)
	if not multiplayer.get_peers().is_empty():
		_record_loot.rpc(key,token.fixture)
	mark_robbed(peer,site)


@rpc("authority","call_remote","reliable")
func _record_loot(key: String, fixture: StringName) -> void:
	if not _loot_progress.has(key):
		_loot_progress[key] = {}
	_loot_progress[key][fixture] = true


func raid_details(site: Node3D, floor_index := -1) -> Dictionary:
	var key := "%s/%d" % [site.name,site.room_generation()]
	var entry: Dictionary = _loot_manifest.get(key,{})
	if entry.is_empty():
		return {"progress":-1.0,"areas":PackedVector3Array()}
	var collected: Dictionary = _loot_progress.get(key,{})
	var total: int = entry.items.size()
	var progress := float(collected.size())/maxi(total,1) if entry.next>site.storeys and total>0 else -1.0
	var areas := PackedVector3Array()
	if progress>=0.0 and collected.size()>0 and total-collected.size()<=maxi(1,floori(total*0.15)):
		for fixture in entry.items:
			if entry.items[fixture][0]==floor_index and not collected.has(fixture):
				areas.append(entry.items[fixture][1])
	return {"progress":clampf(progress,-1.0,1.0),"areas":areas}


func timer_text(site: Node3D) -> String:
	var time := ceili(remaining(site))
	return "Ausgeraubt · %02dh %02dm" % [time/60,time%60]


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	if multiplayer.is_server():
		_tick_host()
	_local_hud_tick -= delta
	if _local_hud_tick > 0.0:
		return
	_local_hud_tick = 0.08
	var peer := multiplayer.get_unique_id()
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and player.hud:
		var now: float = world.clock.seconds()
		var progress := mask_pose(peer).x
		var call: float = _call_views.get(peer,-1.0)
		player.hud.crime_display(masked(peer),wanted(peer),progress if progress<1.0 else -1.0,
			clampf((now-call)/CALL_TIME,0.0,1.0) if call>=0.0 else -1.0)
		player.hud.set_escape(escape_left(peer))
		var chase := chase_left(peer)
		player.hud.set_chase(chase,chase>=SEARCH_TIME-1.5)
		player.hud.set_blue_star(int(nonlethal(peer) or world.traffic_stops.blue(peer)>0))


func _tick_host() -> void:
	var now: float = world.clock.seconds()
	for peer in _mask_jobs.keys():
		var job: Dictionary = _mask_jobs[peer]
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if player == null or player.health <= 0 or player.car_pose > 0.03 or (not job.get("forced",false) and player.global_position.distance_to(job.at)>1.65):
			_mask_jobs.erase(peer)
			_pose_mask(peer,-1.0,job.on)
		elif now-job.start >= MASK_TIME:
			_mask_jobs.erase(peer)
			var state := _state(peer)
			if job.get("forced",false) or can_change_mask(peer,player):
				state.masked = job.on
				_publish(peer)
	for peer in _calls.keys():
		var calls: Dictionary = _calls[peer]
		for id in calls.keys():
			var call: Dictionary = calls[id]
			var actor := instance_from_id(id) as Node3D
			var silenced: bool = is_instance_valid(actor) and (world.security.is_subdued(actor) or _cannot_phone(actor))
			var finished := not silenced and now-float(call.start)>=CALL_TIME
			var reportable: bool = call.get("trespass",false) or masked(peer)
			# Bei einem blauen Stern zählt noch, wer einen Toten meldet.
			var settled: bool = wanted(peer)>0 and not (nonlethal(peer) and (call.has("blood") or call.get("murder",false)))
			if not is_instance_valid(actor) or actor.health<=0 or not reportable or settled or silenced or finished:
				calls.erase(id)
				if is_instance_valid(actor):
					actor.call_progress = -1.0
					if finished and reportable and actor.health>0 and not settled:
						if call.has("blood"):
							world.gore.report(int(call.blood))
						else:
							if call.get("murder",false):
								turn_lethal(peer)
							_confirm(peer,call.at,0,call.get("murder",false))
			else:
				actor.call_progress = (now-call.start)/CALL_TIME
		if calls.is_empty():
			_calls.erase(peer)
			_publish_call(peer,-1.0)
	for peer in states.keys():
		var state: Dictionary = states[peer]
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if hidden_in_bar(peer):
			if int(state.stars)>0:
				state.stars = 0
				state.traffic = false
				state.victims = 0
				state.next_dispatch = 0.0
				_publish(peer)
			continue
		var lock := int(heist_locks.get(peer,-1))
		if lock>0 and player and player.health>0:
			_set_escape(peer,0.0)
			if int(state.stars)!=lock:
				state.stars = lock
				state.next_dispatch = 0.0
				_publish(peer)
			if not Vector3(state.position).is_finite() and player:
				state.position = player.global_position
		if state.stars<=0:
			continue
		var before := int(state.stars)
		if player == null or player.health <= 0:
			state.stars = 0
		elif lock<=0:
			var lost := _trail_cold(state,now)
			if not lost:
				_set_escape(peer,0.0)
				if int(state.victims)>=STAR_POINTS[1]:
					_escalate(peer,state,state.position)
			elif float(state.escape_until)<=0.0:
				state.escape_start = now
				_set_escape(peer,now+escape_time(before))
				_guess_area(peer,player,now)
			elif now>=float(state.escape_until):
				state.stars = 0
			elif now>=float(state.next_area):
				_guess_area(peer,player,now)
			if not lost:
				_share_chase(peer,state,now)
		if state.stars!=before:
			state.next_dispatch = 0.0
			if state.stars==0:
				state.traffic = false
				state.victims = 0
			_publish(peer)
		if state.stars>0:
			_send_response(peer,state)
	for id in robbed_until.keys():
		if world.clock.minutes >= float(robbed_until[id]):
			finish_restock(id)


func _trail_cold(state: Dictionary, now: float) -> bool:
	if float(state.escape_until)>0.0:
		# Läuft der Countdown schon, beendet ihn nur ein neuer Kontakt.
		return now-float(state.last_seen)>1.0
	# Ab Ankunft der ersten Einheit, oder ab dem letzten Kontakt, wenn sie den Spieler schon hatten.
	var from := float(state.last_seen)
	if float(state.arrived)>0.0:
		from = maxf(from,float(state.arrived))
	elif not state.engaged:
		return now-float(state.since)>RESPONSE_TIME
	return now-from>SEARCH_TIME


func _set_escape(peer: int, until: float) -> void:
	if float(_state(peer).escape_until)==until:
		return
	_receive_escape(peer,until)
	if not multiplayer.get_peers().is_empty():
		_receive_escape.rpc(peer,until)


@rpc("authority","call_remote","reliable")
func _receive_escape(peer: int, until: float) -> void:
	_state(peer).escape_until = until
	if until<=0.0:
		_state(peer).area = Vector3.INF


func _guess_area(peer: int, player: Node3D, now: float) -> void:
	var state := _state(peer)
	state.next_area = now+AREA_INTERVAL
	var error := minf(AREA_ERROR+(now-float(state.escape_start))*AREA_ERROR_GROWTH,AREA_ERROR_MAX)
	var offset := Vector2.from_angle(randf()*TAU)*error*randf_range(0.45,1.0)
	# Wer im Dunkeln verborgen ist, wird dort vermutet, wo er zuletzt gesehen wurde.
	var middle: Vector3 = state.position if (world.lighting.hidden(peer) or world.hideout.hides(peer)) and Vector3(state.position).is_finite() else world.canals.surface(player)
	var at := middle+Vector3(offset.x,0,offset.y)
	_receive_area(peer,at)
	if not multiplayer.get_peers().is_empty():
		_receive_area.rpc(peer,at)


@rpc("authority","call_remote","reliable")
func _receive_area(peer: int, at: Vector3) -> void:
	_state(peer).area = at


func _publish(peer: int) -> void:
	var state := _state(peer)
	_receive(peer,state.masked,state.stars,state.traffic,state.get("nonlethal",false))
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(peer,state.masked,state.stars,state.traffic,state.get("nonlethal",false))


@rpc("authority","call_remote","reliable")
func _receive(peer: int, mask: bool, stars: int, traffic: bool, gentle: bool) -> void:
	var state := _state(peer)
	state.nonlethal = gentle and stars>0
	state.masked = mask
	state.traffic = traffic
	state.stars = stars
	if stars==0:
		state.escape_until = 0.0
		state.engaged = false
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if player and player.get("model"):
		player.model.set_masked(mask)


func _publish_call(peer: int, start: float) -> void:
	_receive_call(peer,start)
	if peer != multiplayer.get_unique_id() and not multiplayer.get_peers().is_empty():
		_receive_call.rpc_id(peer,peer,start)


@rpc("authority","call_remote","reliable")
func _receive_call(peer: int, start: float) -> void:
	_call_views[peer] = start


## Fahndung festsetzen (nur Host). level -1 hebt die Sperre auf; danach gilt wieder der normale Abbau.
func set_heist_lock(peer: int, level: int) -> void:
	if level<0:
		heist_locks.erase(peer)
		return
	heist_locks[peer] = level
	if not multiplayer.is_server():
		return
	var state := _state(peer)
	_calls.erase(peer)
	if level==0:
		if int(state.stars)!=0:
			state.stars = 0
			state.traffic = false
			state.victims = 0
			_publish(peer)
		return
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	_confirm(peer,player.global_position if player else Vector3(state.position))


func reset_session() -> void:
	_brawlers.clear()
	heist_locks.clear()
	states.clear()
	robbed_until.clear()
	_mask_jobs.clear()
	_mask_visuals.clear()
	_calls.clear()
	_call_views.clear()
	_loot_manifest.clear()
	_loot_progress.clear()
	_loot_tokens.clear()
	_loot_owner.clear()
	_next_loot_token = 0


func sync_peer(peer: int) -> void:
	for key in _loot_progress:
		for fixture in _loot_progress[key]:
			_record_loot.rpc_id(peer,key,fixture)
	for id in states:
		_receive.rpc_id(peer,id,states[id].masked,states[id].stars,states[id].traffic,states[id].get("nonlethal",false))
		_receive_escape.rpc_id(peer,id,states[id].escape_until)
		if Vector3(states[id].area).is_finite():
			_receive_area.rpc_id(peer,id,states[id].area)
		if states[id].position.is_finite():
			_receive_lead.rpc_id(peer,id,states[id].position,states[id].last_seen)
	for id in robbed_until:
		_robbed.rpc_id(peer,id,robbed_until[id])
