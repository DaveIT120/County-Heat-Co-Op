extends RefCounted
## Was die Leute in der Anlage erreichen wollen (crew.gd ruft das auf, wenn gerade keiner auf sie schießt). Nur der Host.
##   Wachen und Task Forces  "bergen":   Forscher hinausbringen, D-Klasse festnehmen und mitnehmen
##   Chaos Insurgency        "befreien": D-Klasse einsammeln, auch Spieler, und nach draußen bringen
##   Forscher                kennen die Anlage: verstecken sich, suchen Wachen, legen Hebel um, fliehen
##   Kreaturen               jagen im Rudel und holen sich gegenseitig aus den Zellen
## Wer mitgenommen wird, hat data.escort = Nummer des Anführers; Festgenommene außerdem data.captive.

const Plan := preload("res://facility/plan.gd")
const Citizen := preload("res://city_resident.gd")
const HANDS_UP := "Hände hoch"
const EXITS := ["gate","train","manhole"]
const MOST := 4

var world: Node3D
var facility: Node3D
var crew: Node3D
## Spieler, auf die die Stiftung schießt, obwohl sie gerade nichts in der Hand haben: Nummer -> bis wann
var hot := {}
var _tased := {}
var _troops := 0


func setup(owner: Node3D, home: Node3D, people: Node3D) -> void:
	world = owner
	facility = home
	crew = people


func reset() -> void:
	hot.clear()
	_tased.clear()


# ---------------------------------------------------------------- Wer ist gefährlich

func merciless(record: Dictionary) -> bool:
	return record.kind==&"anlage_rat" or str(record.data.row.get("code",""))=="Alpha-1"


## Geschossen wird erst, wenn jemand auf die Stiftung schießt oder vor ihren Augen Forscher umbringt. Sonst: umstoßen, fesseln.
func threat(player: CharacterBody3D) -> bool:
	return world.clock.seconds()<float(hot.get(player.get_multiplayer_authority(),0.0)) or "hart" in facility.run.get("twists",[])


## Ein Spieler hat jemanden umgebracht. Haben es Wachen gesehen, ist Schluss mit Festnehmen.
func witnessed(record: Dictionary, killer: int) -> void:
	if killer<=0 or record.data.get("side","") not in ["forscher","stiftung"]:
		return
	var player := world.players.get_node_or_null(str(killer)) as CharacterBody3D
	if not player:
		return
	for other in facility.near(record.actor.global_position,28.0):
		if other.id!=record.id and other.actor.health>0 and other.data.get("side","")=="stiftung" and (_sees(other,record.actor.global_position) or _sees(other,crew._feet(player))):
			if not threat(player):
				facility.effect(killer,"text:Das haben sie gesehen. Ab jetzt wird geschossen.",3.5)
			provoke(killer,60.0)
			return


## Ein Mitglied der Stiftung wurde von einem Spieler getroffen: mit der Schusswaffe gibt es Feuer zurück, mit Fäusten Prügel.
func struck(record: Dictionary, peer: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player:
		return
	if world.characters.armed(player):
		provoke(peer,40.0)
	elif not threat(player) and not facility.rope.holds(peer):
		record.data.catch = player
		record.data.catch_at = world.clock.seconds()
		record.data.seen_at = record.data.catch_at
		record.data.brawl = record.data.catch_at+12.0


func provoke(peer: int, seconds: float) -> void:
	if peer>0:
		hot[peer] = maxf(float(hot.get(peer,0.0)),world.clock.seconds()+seconds)


## Schießt record auf diesen Spieler?
func shoots(record: Dictionary, player: CharacterBody3D) -> bool:
	return record.data.side!="stiftung" or merciless(record) or threat(player)


## Schießt record auf diesen anderen? Festgenommene und Unbewaffnete lässt die Stiftung leben.
func spares(record: Dictionary, other: Dictionary) -> bool:
	if crew.response.friends(record,other):
		return true
	if record.data.side!="stiftung" or other.data.get("side","")!="d":
		return false
	return other.data.has("captive") or not merciless(record) and not other.data.get("armed",false) and other.data.get("nature","")!="wild"


## Die Liste ist bis zu sechs Schritte alt, wer inzwischen gestorben ist, fehlt hier.
func _crowd() -> Array:
	return facility.cast().filter(func(record): return is_instance_valid(record.actor))


func _alive(id: Variant) -> Dictionary:
	var record: Dictionary = world.extras.all.get(int(id),{}) if id!=null else {}
	return record if not record.is_empty() and is_instance_valid(record.actor) and record.actor.health>0 else {}


func _record_of(actor: Node3D) -> Dictionary:
	return _alive(actor.get_meta("extra",-1)) if is_instance_valid(actor) else {}


func _sees(record: Dictionary, at: Vector3) -> bool:
	return crew._clear(record.actor.global_position+Vector3.UP*1.5,at+Vector3.UP*1.2)


# ---------------------------------------------------------------- Trupps

## Eine Einheit teilt sich am Eingang in Trupps zu zweit oder dritt auf. Alle merken sich gemeinsam, wo schon jemand war.
func muster(made: Array) -> void:
	var size := 3 if made.size()>5 else 2
	var teams := maxi(1,made.size()/size)
	var been := {}
	var now: float = world.clock.seconds()
	for team in teams:
		_troops += 1
		var there: Plan = facility.plan(int(made[0].data.level))
		var first := there.somewhere(there.cell_of(made[0].actor.global_position),10,45)
		for i in made.size():
			if mini(i/size,teams-1)!=team:
				continue
			var data: Dictionary = made[i].data
			data.troop = _troops
			data.lead = made[team*size].id
			data.been = been
			if first.x>=0:
				data.aim = there.place(first)
				data.aim_until = now+30.0


## Der Anführer, notfalls ein neuer. Wer allein unterwegs ist, führt sich selbst.
func leader(record: Dictionary) -> Dictionary:
	var data: Dictionary = record.data
	if not data.has("troop") or int(data.lead)==int(record.id):
		return record
	var lead := _alive(data.lead)
	if not lead.is_empty():
		return lead
	var next := record
	for other in _crowd():
		if other.data.get("troop",-1)==data.troop and other.actor.health>0 and int(other.id)<int(next.id):
			next = other
	for other in _crowd():
		if other.data.get("troop",-1)==data.troop:
			other.data.lead = next.id
		elif other.data.get("escort",-1)==data.lead and not other.data.has("captive"):
			other.data.escort = next.id
	data.lead = next.id
	return next


func _follow(record: Dictionary, delta: float, lead: Dictionary) -> void:
	var gap: float = record.actor.global_position.distance_to(lead.actor.global_position)
	if gap>2.6+float(int(record.id)%3)*0.7:
		crew.walk(record,delta,lead.actor.global_position,float(record.data.row.speed)*(1.2 if gap>8.0 else 0.75),"")
	else:
		world.extras.stand(record,delta,"")


## Einfach überall nachsehen, zuerst dort, wo noch keiner war. scent: Orte, an denen vermutlich etwas zu holen ist.
func sweep(record: Dictionary, delta: float, now: float, scent: Array) -> void:
	var data: Dictionary = record.data
	var here: Vector3 = record.actor.global_position
	var there: Plan = facility.plan(int(data.level))
	if data.has("goal") and now<float(data.get("goal_until",0.0)) and here.distance_to(data.goal)>2.0:
		# Ein Geräusch oder ein Hinweis
		crew.walk(record,delta,data.goal,float(data.row.speed),"")
		return
	var been: Dictionary = data.get_or_add("been",{})
	var spot := there.cell_of(here)
	if data.get("block",Vector2i(-9,-9))!=spot/3:
		data.block = spot/3
		been[data.block] = int(been.get(data.block,0))+1
	if not data.has("aim") or now>float(data.get("aim_until",0.0)) or here.distance_to(data.aim)<1.6:
		var best := Vector2i(-1,-1)
		if not scent.is_empty() and randf()<0.45:
			best = there.somewhere(there.cell_of(scent.pick_random()),0,5)
		else:
			var rating := INF
			for attempt in 6:
				var cell := there.somewhere(spot,4,16)
				if cell.x>=0 and float(been.get(cell/3,0))+randf()<rating:
					rating = float(been.get(cell/3,0))+randf()
					best = cell
		data.aim = there.place(best) if best.x>=0 else here
		data.aim_until = now+20.0
		data.pause = now+randf_range(0.0,1.8)
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,"")
		return
	crew.walk(record,delta,data.aim,float(data.row.speed)*0.62,"")


# ---------------------------------------------------------------- Bergen und befreien

## true: hat etwas getan. Sonst streift er wie bisher herum (crew.gd _roam).
func act(record: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	if data.has("stay"):
		if record.actor.global_position.distance_to(data.stay)>4.0:
			crew.walk(record,delta,data.stay,2.5,"")
		else:
			world.extras.stand(record,delta,"")
		return true
	var aim := "bergen" if data.side=="stiftung" else str(data.row.get("aim",""))
	var lead := leader(record)
	if int(data.level)==1 and aim not in ["","bergen","befreien"] and _errand(record,lead,aim,delta,now):
		return true
	if int(data.level)!=1 or aim not in ["bergen","befreien"]:
		if lead.id!=record.id:
			_follow(record,delta,lead)
			return true
		if data.has("troop") and int(data.mood)!=1:
			sweep(record,delta,now,[])
			return true
		return false
	if now>float(data.get("scan",0.0)):
		data.scan = now+0.4+randf()*0.2
		if aim=="bergen":
			_look_for_d(record,now)
			if data.row.get("aim","")=="jagen":
				data.hunts = true
		else:
			_collect_d(record,lead,now)
	if data.has("catch") and _catch(record,lead,delta,now):
		return true
	if lead.id!=record.id:
		_follow(record,delta,lead)
		return true
	var charges := _charges(record,now)
	var led_players: Array = facility.rope.of(record.id)
	var full := charges.size()+int(data.has("guest"))+led_players.size()
	if full>0 and not data.has("leave_at"):
		data.leave_at = now+(16.0 if aim=="bergen" else 9.0)
	elif full==0:
		data.erase("leave_at")
		data.erase("way")
	if full>=3 or not led_players.is_empty() or full>0 and now>float(data.leave_at):
		_bring_out(record,charges,delta,now)
		return true
	if aim=="bergen" and not data.has("troop") and now<float(facility.run.get("breach",0.0)):
		return false
	var scent := _trace(record,["objekt"]) if data.get("hunts",false) else []
	for other in (_crowd() if scent.is_empty() else []):
		if other.actor.health>0 and int(other.data.get("level",0))==1 and not other.data.has("escort") and other.data.get("side","") in (["forscher","d"] if aim=="bergen" or data.row.get("retter",false) else ["d"]) and other.actor.global_position.distance_to(record.actor.global_position)<70.0:
			scent.append(other.actor.global_position)
	if aim=="befreien":
		for player: CharacterBody3D in facility.inside():
			if player.health>0 and facility.level_at(player.global_position)==1:
				scent.append(crew._feet(player))
	sweep(record,delta,now,scent)
	return true


# ---------------------------------------------------------------- Eigene Interessen der Gruppen

const LOAD := 6

## Wo Leute oder Kreaturen dieser Seiten gerade sind
func _trace(record: Dictionary, sides: Array) -> Array:
	return _crowd().filter(func(other): return other.actor.health>0 and int(other.data.get("level",0))==1 and other.data.get("side","") in sides and other.data.get("id","") not in LONERS and other.actor.global_position.distance_to(record.actor.global_position)<90.0).map(func(other): return other.actor.global_position)


## Was eine Gruppe hier will (teams.gd aim). true: war beschäftigt.
func _errand(record: Dictionary, lead: Dictionary, aim: String, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	var is_lead: bool = lead.id==record.id
	if aim=="helfen":
		if not is_lead:
			_follow(record,delta,lead)
		else:
			crew._help(record,delta,now)
		return true
	if aim in ["sammeln","maschine"] and not lead.data.has("leaving") and _pocket(record,lead,delta,now):
		return true
	if not is_lead:
		_follow(record,delta,lead)
		return true
	match aim:
		"jagen": sweep(record,delta,now,_trace(record,["objekt"]))
		"opfern":
			var people := _trace(record,["d","forscher","stiftung"])
			for player: CharacterBody3D in facility.inside():
				if player.health>0 and facility.level_at(player.global_position)==1:
					people.append(crew._feet(player))
			sweep(record,delta,now,people)
		"freilassen":
			if not _unlock(record,delta,now):
				sweep(record,delta,now,[])
		_:
			if aim=="maschine" and not data.has("prayed") and _machine(record,delta,now):
				return true
			_haul(record,delta,now)
	return true


## Hebt auf, was herumliegt. Alles landet beim Anführer: Wer ihn erwischt, bekommt es.
func _pocket(record: Dictionary, lead: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	var site: Node3D = facility.site_node()
	var here: Vector3 = record.actor.global_position
	if not data.has("prize") or not site._pickups.has(data.prize) or now>float(data.prize_until):
		if data.has("prize"):
			data.erase("prize")
			data.sniff = now+3.0
		if now<float(data.get("sniff",0.0)):
			return false
		data.sniff = now+1.2
		var gap := 15.0
		for id: StringName in site._pickups:
			var thing: Node3D = site._pickups[id]
			if is_instance_valid(thing) and str(id).begins_with("dropped_") and absf(thing.global_position.y-here.y)<3.0 and thing.global_position.distance_to(here)<gap and crew._clear(here+Vector3.UP*1.4,thing.global_position+Vector3.UP*0.3):
				gap = thing.global_position.distance_to(here)
				data.prize = id
				data.prize_until = now+8.0
		if not data.has("prize"):
			return false
	var thing: Node3D = site._pickups[data.prize]
	if thing.global_position.distance_to(here)>1.9:
		crew.walk(record,delta,thing.global_position,4.2,"")
		return true
	lead.data.get_or_add("sack",[]).append([thing.item,thing.quantity,thing.weapon_state.duplicate(true)])
	site._consume_pickup(data.prize,thing.quantity)
	data.erase("prize")
	return true


## Sucht Beute; ist die Tasche voll oder dauert es zu lange, geht der Trupp damit hinaus.
func _haul(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	data.get_or_add("came",now)
	if data.get("sack",[]).size()<LOAD and now-float(data.came)<200.0:
		sweep(record,delta,now,[])
		return
	if not data.has("leaving"):
		data.leaving = now
		data.way = _way_out(record)
	if not (data.way as Vector3).is_finite():
		sweep(record,delta,now,[])
		return
	if record.actor.global_position.distance_to(data.way)>2.6:
		crew.walk(record,delta,data.way,4.4,"")
		return
	world.extras.stand(record,delta,"")
	if not data.has("open_at"):
		data.open_at = now+5.0
		facility.noise(&"facility_door",record.actor.global_position,26.0,2.0)
	if now<float(data.open_at):
		return
	for player in facility.inside():
		if player.global_position.distance_to(record.actor.global_position)<30.0:
			facility.effect(player.get_multiplayer_authority(),"text:%s ist mit der Beute verschwunden." % data.row.name,3.0)
	for other in _crowd():
		if other.id!=record.id and other.data.get("troop",-1)==data.get("troop",-2) and other.actor.global_position.distance_to(record.actor.global_position)<14.0:
			facility.dismiss(other.id)
	facility.dismiss(record.id)


## Maschinengläubige und Androiden-Verkäufer zieht es zum Uhrwerk (914) und zum Rechner (079).
func _machine(record: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	var there: Plan = facility.plan(1)
	if not data.has("altar"):
		var spots: Array = ["clock","ai"].filter(func(key): return there.spots.has(key))
		if spots.is_empty():
			data.prayed = true
			return false
		data.altar = there.place(there.cell_of(there.place(there.spots[spots.pick_random()])+Vector3(0,0,2.6)))
		data.altar_until = now+70.0
	if now>float(data.altar_until):
		data.prayed = true
		return false
	if record.actor.global_position.distance_to(data.altar)>2.6:
		crew.walk(record,delta,data.altar,4.0,"")
		return true
	data.altar_until = minf(float(data.altar_until),now+14.0) if not data.has("kneels") else data.altar_until
	data.kneels = true
	record.actor.low_goal = 1.0
	world.extras.stand(record,delta,"")
	return true


## Öffnet die Zellen der Kreaturen von Hand.
func _unlock(record: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	var there: Plan = facility.plan(1)
	var here: Vector3 = record.actor.global_position
	if not data.has("cage"):
		if now<float(data.get("cage_at",0.0)):
			return false
		data.cage_at = now+6.0
		var gap := INF
		for door: Dictionary in there.doors:
			if door.kind=="halt" and not facility.is_open(1,door.id) and there.place(door.cell).distance_to(here)<gap:
				gap = there.place(door.cell).distance_to(here)
				data.cage = door.id
				data.cage_until = now+60.0
		return data.has("cage")
	var door: Dictionary = there.doors[data.cage]
	if now>float(data.cage_until) or facility.is_open(1,door.id):
		for key in ["cage","ram"]:
			data.erase(key)
		return false
	var spot := there.place(door.cell)-Vector3(door.way.x,0,door.way.y)*1.6
	if here.distance_to(spot)>1.8:
		crew.walk(record,delta,spot,4.2,"")
		return true
	if not data.has("ram"):
		data.ram = now+4.0
		facility.noise(&"heist_keypad_beep",spot,20.0,0.0)
	world.extras.stand(record,delta,"Repariert Sicherheitstechnik")
	if now>float(data.ram):
		facility.open_door(1,door.id,"kaputt")
		facility.noise(&"facility_door",spot,45.0,4.0)
	return true


func _charges(record: Dictionary, now: float) -> Array:
	var data: Dictionary = record.data
	if now>float(data.get("count_at",0.0)):
		data.count_at = now+0.4
		data.charges = _crowd().filter(func(other): return other.data.get("escort",-1)==record.id and other.actor.health>0).map(func(other): return other.id)
	return data.get("charges",[]).map(_alive).filter(func(other): return not other.is_empty() and other.data.get("escort",-1)==record.id)


func _look_for_d(record: Dictionary, now: float) -> void:
	var data: Dictionary = record.data
	if data.has("catch") or merciless(record):
		return
	var here: Vector3 = record.actor.global_position
	var gap := 20.0
	var found: Node3D = null
	for other in facility.near(here,20.0):
		if other.data.get("side","")!="d" or other.actor.health<=0 or not spares(record,other) or other.data.has("captive") or other.data.get("jailed",false) and now<float(facility.run.get("breach",0.0)):
			continue
		var hunter := _alive(other.data.get("hunter"))
		if not hunter.is_empty() and hunter.id!=record.id and hunter.data.get("catch")==other.actor:
			continue
		var far := here.distance_to(other.actor.global_position)
		if far<gap and _sees(record,other.actor.global_position):
			gap = far
			found = other.actor
	for player: CharacterBody3D in facility.inside():
		if player.health<=0 or facility.level_at(player.global_position)!=1 or threat(player) or facility.rope.holds(player.get_multiplayer_authority()) or facility.rope.slipped(player.get_multiplayer_authority()) or in_cell(player.global_position) or now<float(facility.run.get("breach",0.0)):
			continue
		var far := here.distance_to(player.global_position)
		var sneaky := 0.55 if player._crouched and player.velocity.length()<4.0 and not facility.lit(player) else 1.0
		if far<gap*sneaky and crew._clear(here+Vector3.UP*1.5,player.global_position+Vector3.UP*0.45):
			gap = far
			found = player
	if found:
		data.catch = found
		data.catch_at = now
		data.seen_at = now
		data.erase("ordered")
		var other := _record_of(found) if found is Citizen else {}
		if not other.is_empty():
			other.data.hunter = record.id


func in_cell(at: Vector3) -> bool:
	var there: Plan = facility.plan(1)
	var cell := there.cell_of(at)
	return there.spots.spawn.any(func(spot): return maxi(absi(spot.x-cell.x),absi(spot.y-cell.y))<=1)


## Hinterher, anrufen, festnehmen. Wer nicht stehen bleibt, bekommt den Taser, und Spieler irgendwann Blei.
func _catch(record: Dictionary, lead: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	var prey: Variant = data.catch
	if not is_instance_valid(prey) or prey.health<=0 or now-float(data.seen_at)>6.0 or now-float(data.catch_at)>32.0:
		data.erase("catch")
		return false
	var is_player: bool = prey is CharacterBody3D and not prey is Citizen
	var other := {} if is_player else _record_of(prey)
	if is_player and (threat(prey) or facility.rope.holds(prey.get_multiplayer_authority()) or facility.level_at(prey.global_position)!=1 or in_cell(prey.global_position)) or not is_player and (other.is_empty() or other.data.has("captive") or not spares(record,other)):
		data.erase("catch")
		return false
	var actor: Citizen = record.actor
	var there: Vector3 = crew._feet(prey)
	var gap := actor.global_position.distance_to(there)
	var clear: bool = _sees(record,there)
	if clear:
		data.seen_at = now
		data.trail = there
	actor.armed = gap<14.0
	actor.response_look = there+Vector3.UP*1.15
	if clear and gap<13.0 and not data.has("ordered"):
		data.ordered = now
		world.extras.say(record,crew.CRY.halt.pick_random(),2.6)
		if is_player:
			facility.effect(prey.get_multiplayer_authority(),"text:Sie wollen dich festnehmen. Lauf, oder bleib stehen.",3.0)
	var since := now-float(data.get("ordered",now))
	if not is_player and data.has("ordered") and not other.data.has("yield") and now>float(other.data.get("think_at",0.0)):
		other.data.think_at = now+0.6
		if clear and gap<12.0 and randf()<(0.07 if other.data.get("stubborn",false) else 0.28):
			other.data.yield = now+12.0
			world.extras.say(other,crew.CRY.ergeben.pick_random(),2.6)
	if now<float(data.get("dazed",0.0)):
		world.extras.stand(record,delta,"")
		return true
	if clear and since>9.0 and gap<8.0 and gap>2.4 and now>float(_tased.get(prey.get_instance_id(),0.0)) and (is_player or not other.data.has("yield")):
		_tased[prey.get_instance_id()] = now+9.0
		world.extras.zap(record,prey)
		if is_player:
			world.characters._shove(prey.get_multiplayer_authority(),there.direction_to(actor.global_position)*1.5+Vector3.UP,4,true)
		else:
			other.data.yield = now+12.0
	if clear and gap<2.1:
		var down: bool = prey.tumbling() if is_player else other.data.has("yield")
		# Wer still steht und nichts in der Hand hat, dem bleibt der Kolben erspart
		var tame: bool = down or is_player and prey.velocity.slide(Vector3.UP).length()<0.6 and not world.characters.armed(prey) and now>float(data.get("brawl",0.0))
		if down:
			data.floored = now
		if not tame and now>float(data.get("butt_at",0.0)) and now-float(data.get("floored",-9.0))>1.2:
			data.butt_at = now+randf_range(1.5,2.3)
			data.grip = 0.0
			facility.tell(&"_butt",[record.id])
			facility.later(0.16,_land.bind(prey.get_instance_id(),record.id,(there-actor.global_position).slide(Vector3.UP).normalized()))
		if tame or now-float(data.get("floored",-9.0))<3.0:
			data.grip = float(data.get("grip",0.0))+delta
		world.extras.stand(record,delta,"")
		if float(data.get("grip",0.0))>1.0 and not (is_player and facility.rope.slipped(prey.get_multiplayer_authority())):
			data.grip = 0.0
			data.erase("catch")
			if is_player:
				facility.arrest(prey.get_multiplayer_authority(),record.id,lead.id)
			else:
				other.data.captive = true
				other.data.escort = lead.id
				for key in ["yield","anger","hunter","flee","foe"]:
					other.data.erase(key)
				facility.rope.tie(-int(other.id),lead.id)
		return true
	data.grip = 0.0
	crew.walk(record,delta,there if clear else data.get("trail",there),6.0 if gap>3.0 else 4.6,"")
	return true


## Der Kolben kommt an: Spieler fallen um, Häftlinge taumeln und geben auf.
func _land(prey_id: int, id: int, push: Vector3) -> void:
	var prey: Object = instance_from_id(prey_id)
	var record := _alive(id)
	if not is_instance_valid(prey) or prey.health<=0 or record.is_empty() or record.actor.global_position.distance_to(crew._feet(prey))>2.7:
		return
	if not prey is Citizen:
		world.characters._shove(prey.get_multiplayer_authority(),push*5.5+Vector3.UP*1.6,6)
		return
	var path: NodePath = world.get_path_to(prey)
	world.shove._reel(path,push*5.0,1.0)
	if not facility.multiplayer.get_peers().is_empty():
		world.shove._reel.rpc(path,push*5.0,1.0)
	var other := _record_of(prey)
	if not other.is_empty():
		other.data.yield = world.clock.seconds()+8.0


## Chaos Insurgency: Wer orange trägt, kommt mit.
func _collect_d(record: Dictionary, lead: Dictionary, now: float) -> void:
	var here: Vector3 = record.actor.global_position
	var count: int = _charges(lead,now).size()
	for other in facility.near(here,17.0):
		if count>=MOST+2:
			break
		if other.data.get("side","") not in (["d","forscher"] if record.data.row.get("retter",false) else ["d"]) or other.actor.health<=0 or other.data.has("escort") or other.data.has("party") or other.data.has("hold") or other.data.get("nature","")=="wild" or not _sees(record,other.actor.global_position):
			continue
		other.data.escort = lead.id
		other.data.erase("captive")
		other.data.erase("yield")
		count += 1
		world.extras.say(record,crew.CRY.befreier.pick_random(),2.8)
		var who := int(other.id)
		facility.later(1.6,func():
			if not _alive(who).is_empty():
				world.extras.say(_alive(who),(crew.CRY.befreit if _alive(who).data.side=="d" else crew.CRY.rettung).pick_random(),2.6))
	if lead.data.has("guest") or now<float(lead.data.get("guest_wait",0.0)):
		return
	for player: CharacterBody3D in facility.inside():
		if player.health>0 and facility.level_at(player.global_position)==1 and not lead.data.has("anger") and here.distance_to(player.global_position)<15.0 and crew._clear(here+Vector3.UP*1.5,player.global_position+Vector3.UP*0.45):
			var peer := player.get_multiplayer_authority()
			lead.data.guest = peer
			lead.data.guest_seen = now
			world.extras.say(record,crew.CRY.befreier.pick_random(),2.8)
			facility.effect(peer,"text:%s: Sie wollen dich rausbringen. Bleib bei ihnen." % record.data.row.name,4.0)
			if not lead.data.get("gave",false):
				lead.data.gave = true
				var gun := &"machine_pistol" if randf()<0.4 else &"pistol"
				facility.drop(gun,here-record.actor.global_basis.z*0.7,{"loaded":crew.Catalog.weapon(gun).capacity,"parts":crew.Catalog.factory_parts(gun)})
			return


func _way_out(record: Dictionary) -> Vector3:
	var there: Plan = facility.plan(1)
	var here: Vector3 = record.actor.global_position
	var best := Vector3.INF
	for key: String in EXITS:
		if there.spots.has(key):
			var at := there.place(there.spots[key])
			if not best.is_finite() or here.distance_to(at)<here.distance_to(best):
				best = at
	return best


func _bring_out(record: Dictionary, charges: Array, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	var here: Vector3 = record.actor.global_position
	if not data.has("way"):
		data.way = _way_out(record)
		data.erase("open_at")
		world.extras.say(record,crew.CRY.evak.pick_random(),2.6)
	var guest: CharacterBody3D = null
	if data.has("guest"):
		guest = world.players.get_node_or_null(str(data.guest)) as CharacterBody3D
		if not guest or guest.health<=0 or facility.level_at(guest.global_position)!=1 or data.has("anger"):
			data.erase("guest")
			guest = null
		elif here.distance_to(guest.global_position)<11.0:
			data.guest_seen = now
		elif now-float(data.guest_seen)>14.0:
			# Will offenbar nicht
			data.erase("guest")
			data.guest_wait = now+45.0
			guest = null
	var far := 0.0
	for other: Dictionary in charges:
		var gap: float = here.distance_to(other.actor.global_position)
		if gap<10.0:
			other.data.near_at = now
		elif now-float(other.data.get("near_at",now))>9.0:
			other.data.erase("escort")
			other.data.erase("captive")
			continue
		far = maxf(far,gap)
	for peer: int in facility.rope.of(record.id):
		var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
		if player:
			far = maxf(far,here.distance_to(player.global_position)+3.0)
	if not (data.way as Vector3).is_finite():
		world.extras.stand(record,delta,"")
		return
	if here.distance_to(data.way)>2.6:
		if far>9.0 or guest and here.distance_to(guest.global_position)>9.0:
			world.extras.stand(record,delta,"")
		else:
			crew.walk(record,delta,data.way,3.7 if facility.rope.of(record.id).is_empty() else 3.0,"")
		return
	world.extras.stand(record,delta,"")
	if not data.has("open_at"):
		data.open_at = now+6.0
		facility.noise(&"facility_door",here,26.0,2.0)
		if guest:
			facility.effect(data.guest,"text:Der Ausgang geht auf. Bleib hier.",5.0)
	if now<float(data.open_at):
		return
	facility.noise(&"facility_door",here,26.0,2.0)
	for other: Dictionary in charges:
		if here.distance_to(other.actor.global_position)<9.0:
			facility.brought_out(other,data.side,str(data.row.name))
			facility.dismiss(other.id)
	for peer: int in facility.rope.of(record.id):
		facility.led_out(peer)
	if guest and here.distance_to(guest.global_position)<6.0:
		facility.set_free(data.guest)
	for key in ["guest","way","open_at","leave_at","charges","count_at"]:
		data.erase(key)
	data.guest_wait = now+30.0
	data.get_or_add("been",{}).clear()


## Wer mitgenommen wird, läuft hinterher. false: ist (wieder) auf sich gestellt.
func led(record: Dictionary, delta: float, now: float, foe: Node3D) -> bool:
	var data: Dictionary = record.data
	if data.has("yield"):
		if now<float(data.yield) and not _alive(data.get("hunter")).is_empty():
			world.extras.stand(record,delta,HANDS_UP)
			return true
		data.erase("yield")
	if not data.has("escort"):
		return false
	var boss := _alive(data.escort)
	if boss.is_empty():
		# Begleiter tot
		data.erase("escort")
		if data.has("captive"):
			data.erase("captive")
			world.extras.say(record,crew.CRY.frei.pick_random(),2.6)
		return false
	var here: Vector3 = record.actor.global_position
	if foe and foe is Citizen and here.distance_to(foe.global_position)<6.5 and str(foe.get_meta("anlage","")).begins_with("objekt/"):
		return false
	record.actor.armed = false
	var label := HANDS_UP if data.has("captive") else ""
	var gap := here.distance_to(boss.actor.global_position)
	if gap>5.0:
		crew.walk(record,delta,boss.actor.global_position,5.6 if gap>6.0 else 4.4,label)
		return true
	var spot := _behind(record,boss,now)
	var off := (spot-here).slide(Vector3.UP).length()
	if off>(0.35 if data.get("moving",false) else 0.9):
		data.moving = true
		crew.walk(record,delta,spot,5.0 if off>1.8 else 3.4,label)
	else:
		data.moving = false
		world.extras.stand(record,delta,label)
	return true


## Der Platz im Rücken des Anführers, einer hinter dem anderen. Wer noch vor ihm steht, geht erst seitlich vorbei.
func _behind(record: Dictionary, boss: Dictionary, now: float) -> Vector3:
	var data: Dictionary = record.data
	if now>float(data.get("row_at",0.0)):
		data.row_at = now+1.0
		data.rank = facility.cast().filter(func(other): return other.data.get("escort",-1)==data.escort and other.actor.health>0 and int(other.id)<int(record.id)).size()
		# Der Trupp soll niemanden vor sich herschieben
		for other in crew.locals():
			if other.id==boss.id or other.data.has("troop") and other.data.troop==boss.data.get("troop",-1):
				if is_instance_valid(other.actor) and other.actor is PhysicsBody3D and other.actor!=record.actor:
					record.actor.add_collision_exception_with(other.actor)
					other.actor.add_collision_exception_with(record.actor)
	var there: Plan = facility.plan(int(data.level))
	var at: Vector3 = boss.actor.global_position
	var back: Vector3 = boss.actor.global_basis.z.slide(Vector3.UP).normalized()
	var mine: Vector3 = (record.actor.global_position-at).slide(Vector3.UP)
	var spot := at+back*(1.5+0.95*int(data.get("rank",0)))
	if mine.dot(back)<0.2 and mine.length()<3.5:
		var side := back.cross(Vector3.UP)
		spot = at+side*(1.3 if mine.dot(side)>=0.0 else -1.3)+back*0.5
		if not there.roomy(there.cell_of(spot)):
			spot = at-side*(1.3 if mine.dot(side)>=0.0 else -1.3)+back*0.5
	return spot if there.roomy(there.cell_of(spot)) else at+back*0.9


# ---------------------------------------------------------------- Gefolge

## Ein paar Häftlinge hängen sich an einen Spieler, weil sie ihm zutrauen, hier rauszukommen. Sie heben Waffen auf und
## kämpfen für ihn. Wer sie im Stich lässt oder auf sie schießt, verliert ihr Vertrauen (data.trust, 0 bis 100).
const PARTY := 3


func followers(peer: int) -> Array:
	# Nicht _crowd(): Wer gerade erst dazukam, fehlt dort noch ein paar Schritte, und dann kämen zu viele mit
	return crew.locals().filter(func(other): return is_instance_valid(other.actor) and other.data.get("party",0)==peer and other.actor.health>0)


## true: hat etwas für den Spieler getan
func party(record: Dictionary, delta: float, now: float, foe: Node3D) -> bool:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var here := actor.global_position
	if not data.has("party"):
		if now>float(data.get("trust_at",0.0)) and data.get("nature","") not in ["wild","petze"] and not data.has("anger"):
			data.trust_at = now+1.2
			_join(record,here)
		return false
	var peer := int(data.party)
	var boss := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not boss or boss.health<=0 or facility.level_at(boss.global_position)==0:
		data.erase("party")
		return false
	if data.has("anger") and int(data.anger)==peer:
		_part(record,peer)
		return false
	var gap := here.distance_to(crew._feet(boss))
	if gap>38.0 or facility.level_at(boss.global_position)!=int(data.level):
		data.lost_for = float(data.get("lost_for",0.0))+delta
		if data.lost_for>25.0:
			_part(record,peer)
			return false
	else:
		data.lost_for = 0.0
	if float(data.get("trust",60.0))<=0.0:
		_part(record,peer)
		return false
	# Wer dem Spieler ans Leder will, ist auch ihr Gegner
	if now>float(data.get("guard_at",0.0)):
		data.guard_at = now+0.5
		for other in facility.near(boss.global_position,18.0):
			if other.actor.health<=0 or other.data.get("side","") in ["d","forscher","klein"] or not (other.data.get("foe")==boss or other.data.get("catch")==boss or facility.rope.tied.get(peer,0)==other.id):
				continue
			if _sees(record,other.actor.global_position):
				if data.get("shield")!=other.actor:
					world.extras.say(record,crew.CRY.schutz.pick_random(),2.2)
				data.shield = other.actor
				data.shield_at = now
				break
	var enemy: Node3D = data.shield if is_instance_valid(data.get("shield")) and data.shield.health>0 and now-float(data.get("shield_at",-9.0))<5.0 else foe
	var monster: bool = enemy!=null and str(enemy.get_meta("anlage","")).begins_with("objekt/")
	if enemy and here.distance_to(enemy.global_position)<24.0:
		var far := here.distance_to(enemy.global_position)
		if data.get("armed",false) and record.look.sidearm!=&"" and (not monster or far>5.0):
			actor.response_look = enemy.global_position+Vector3.UP*1.15
			crew._shoot(record,delta,enemy,enemy.global_position,far,now)
			return true
		if not monster and far<9.0:
			# Ohne Schusswaffe dazwischen, mit dem, was da ist
			if far<1.7:
				crew._strike(record,enemy,16 if data.tool==&"" else 34,1.0)
				world.extras.stand(record,delta,"")
			else:
				crew.walk(record,delta,enemy.global_position,6.0,"")
			return true
		if monster and far<9.0:
			return false
	actor.armed = false
	actor.response_look = Vector3.INF
	if foe and not monster and foe is Citizen and here.distance_to(foe.global_position)<7.0:
		return false
	if gap<13.0 and crew._grab(record,delta,now):
		return true
	var slot := 2.4+float(int(record.id)%4)*0.8
	if gap>slot:
		crew.walk(record,delta,crew._feet(boss),6.0 if gap>6.5 or boss.velocity.length()>6.5 else 4.4,"")
	else:
		if boss._crouched:
			actor.low_goal = 1.0
		world.extras.stand(record,delta,"")
	return true


func _join(record: Dictionary, here: Vector3) -> void:
	var data: Dictionary = record.data
	var asked: Dictionary = data.get_or_add("asked",{})
	for player: CharacterBody3D in facility.inside():
		var peer := player.get_multiplayer_authority()
		if asked.has(peer) or player.health<=0 or facility.level_at(player.global_position)!=int(data.level) or here.distance_to(player.global_position)>9.0 or facility.rope.holds(peer) or not crew._clear(here+Vector3.UP*1.5,player.global_position+Vector3.UP*0.45):
			continue
		if followers(peer).size()>=PARTY:
			continue
		asked[peer] = true
		if randf()<(1.0 if data.get("nature","")=="held" else 0.4):
			data.party = peer
			data.trust = 60.0
			data.lost_for = 0.0
			world.extras.say(record,crew.CRY.gefolge.pick_random(),3.0)
			facility.effect(peer,"text:%s vertraut dir und kommt mit." % data.row.name,3.0)
		return


## Die Zellen gehen auf: Wer im selben Trakt saß, kommt mit dem Spieler mit.
func befriend() -> void:
	for player: CharacterBody3D in facility.inside():
		var peer := player.get_multiplayer_authority()
		if player.health<=0 or facility.level_at(player.global_position)!=1:
			continue
		var joined := 0
		for record in facility.near(player.global_position,34.0):
			var data: Dictionary = record.data
			if not data.get("mate",false) or data.has("party") or data.has("anger") or record.actor.health<=0 or followers(peer).size()>=PARTY:
				continue
			data.party = peer
			data.trust = 75.0
			data.lost_for = 0.0
			data.get_or_add("asked",{})[peer] = true
			joined += 1
			if joined==1:
				world.extras.say(record,crew.CRY.gefolge.pick_random(),3.0)
		if joined>0:
			facility.effect(peer,"text:Deine Zellennachbarn kommen mit dir." if joined>1 else "text:Dein Zellennachbar kommt mit dir.",4.0)


func _part(record: Dictionary, peer: int) -> void:
	record.data.erase("party")
	world.extras.say(record,crew.CRY.enttaeuscht.pick_random(),2.8)
	facility.effect(peer,"text:%s geht allein weiter." % record.data.row.name,2.5)


## Jemand ist tot: Hat der Spieler seine Leute beschützt oder nicht?
func mourn(record: Dictionary, killer: int) -> void:
	var data: Dictionary = record.data
	var at: Vector3 = record.actor.global_position
	if data.has("party"):
		var ours := int(data.party)
		for other in followers(ours):
			if other.id!=record.id and other.actor.global_position.distance_to(at)<28.0:
				other.data.trust = 0.0 if killer==ours else float(other.data.get("trust",60.0))-18.0
	elif killer>0 and data.get("side","") in ["stiftung","objekt"] or killer>0 and str(data.get("side","")).begins_with("gruppe"):
		for other in followers(killer):
			if other.actor.global_position.distance_to(at)<28.0:
				other.data.trust = minf(100.0,float(other.data.get("trust",60.0))+15.0)


## Der Spieler fährt mit dem Aufzug: Wer nah genug steht, fährt mit.
func ride_along(peer: int, from: Vector3, level: int, at: Vector3) -> void:
	for other in followers(peer):
		if other.actor.global_position.distance_to(from)<13.0:
			var there: Plan = facility.plan(level)
			var cell := there.somewhere(there.cell_of(at),0,2)
			other.actor.global_position = there.place(cell if cell.x>=0 else there.cell_of(at))+Vector3.UP*0.03
			other.data.level = level
			for key in ["path","goal","aim","flee","foe","prize","been"]:
				other.data.erase(key)


# ---------------------------------------------------------------- Forscher

## Kennt sich aus, ist aber kein Held.
func scientist(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var here := actor.global_position
	if now<float(facility.run.get("breach",0.0)):
		world.extras.stand(record,delta,["Kontrolliert das Regal","Telefoniert","Unterhält sich","Repariert Sicherheitstechnik"][int(record.id)%4])
		return
	if now>float(data.get("scan",0.0)):
		data.scan = now+0.7
		for other in facility.near(here,18.0):
			if other.data.get("side","")!="stiftung" or other.actor.health<=0 or other.kind==&"anlage_rat" or other.data.has("stay") or other.data.has("hold") or not _sees(record,other.actor.global_position):
				continue
			var lead := leader(other)
			if _charges(lead,now).size()<MOST:
				data.escort = lead.id
				data.near_at = now
				data.erase("exit")
				world.extras.say(record,crew.CRY.rettung.pick_random(),2.6)
				return
	if now>float(data.get("chat",0.0)):
		data.chat = now+randf_range(12.0,30.0)
		if facility.someone_near(here,12.0):
			world.extras.say(record,crew.CRY.forscher.pick_random(),2.6)
	var there: Plan = facility.plan(1)
	if int(data.level)!=1:
		crew._roam(record,delta)
		return
	if not data.has("hide_until"):
		data.hide_until = float(facility.run.get("breach",0.0))+randf_range(0.0,20.0) if randf()<0.5 else now+randf_range(50.0,150.0)
	if now<float(data.hide_until):
		actor.low_goal = 1.0
		world.extras.stand(record,delta,"")
		return
	if data.has("exit"):
		crew._leave(record,delta,there,now)
		return
	var tried: Dictionary = data.get_or_add("tried",{})
	var power: Array = range(there.spots.power.size()).filter(func(i): return i not in facility.run.get("power",[]))
	if there.spots.has("manhole") and not tried.has("manhole"):
		data.exit = "manhole"
	elif there.spots.has("gate") and not tried.has("gate") and data.get("sack",[]).any(func(loot): return str(loot[0])=="card_3"):
		data.exit = "gate"
	elif there.spots.has("train") and power.is_empty():
		tried.erase("train")
		data.exit = "train"
	elif there.spots.has("train"):
		var lever: Vector3 = there.place(there.spots.power[power[int(record.id)%power.size()]])
		if here.distance_to(lever)<2.4:
			facility._ask_power(power[int(record.id)%power.size()])
		else:
			crew.walk(record,delta,lever,4.4,"")
	else:
		# Kein Weg, den er kennt: warten und hoffen
		data.hide_until = now+60.0
		tried.clear()


# ---------------------------------------------------------------- Kreaturen

const LONERS := ["objekt/035","objekt/087","objekt/2521","objekt/009","objekt/822","objekt/066","objekt/990"]
## Alle, die laufen können. Was festsitzt (teams.gd STILL), befreit niemanden.
const BREAKERS := ["objekt/096","objekt/173","objekt/682","objekt/106","objekt/610","objekt/966","objekt/3812","objekt/939","objekt/049","objekt/457","objekt/217","objekt/066","objekt/250","objekt/008","objekt/1360","objekt/3199"]


## Beute gesichtet: Die anderen kommen dazu, ein Teil läuft außen herum und schneidet den Weg ab.
func rally(record: Dictionary, foe: Node3D, now: float) -> void:
	if now<float(record.data.get("rally",0.0)) or record.data.id in LONERS or freeing(record,now):
		return
	record.data.rally = now+3.5
	var there: Plan = facility.plan(int(record.data.level))
	var side := 0
	for other in facility.near(record.actor.global_position,48.0):
		if other.data.get("side","")!="objekt" or other.id==record.id or other.actor.health<=0 or other.data.id in LONERS or other.data.id=="objekt/096" or is_instance_valid(other.data.get("foe")):
			continue
		var cell := there.somewhere(there.cell_of(crew._feet(foe)),0 if side%2==0 else 4,2 if side%2==0 else 7)
		side += 1
		if cell.x>=0:
			other.data.goal = there.place(cell)
			other.data.goal_until = now+12.0
			other.data.pause = 0.0
			other.data.erase("cage")


## Sitzen noch andere in ihren Zellen? Dann geht das allem vor.
func freeing(record: Dictionary, now: float) -> bool:
	var data: Dictionary = record.data
	if data.id not in BREAKERS or int(data.level)!=1 or data.get("chick",false) or now<float(facility.run.get("breach",INF)):
		return false
	if now>float(data.get("shut_at",0.0)):
		data.shut_at = now+1.0
		# Nicht, solange es selbst noch einsitzt
		data.shut = facility.run.get("cells",{}).keys().any(func(id): return not facility.is_open(1,id)) and (not data.has("home") or facility.is_open(1,data.home))
	return data.shut


## Bricht die nächste verschlossene Zelle auf. Immer das Erste, was eine freie Kreatur tut.
func rampage(record: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	if not freeing(record,now) or crew.response.bound(data):
		return false
	var there: Plan = facility.plan(1)
	var here: Vector3 = record.actor.global_position
	if not data.has("cage"):
		if now<float(data.get("cage_at",0.0)):
			return false
		data.cage_at = now+1.0
		var gap := INF
		for door: Dictionary in there.doors:
			if facility.run.cells.has(door.id) and not facility.is_open(1,door.id) and there.place(door.cell).distance_to(here)<gap:
				gap = there.place(door.cell).distance_to(here)
				data.cage = door.id
				data.cage_until = now+120.0
		return data.has("cage")
	var door: Dictionary = there.doors[data.cage]
	if now>float(data.cage_until) or facility.is_open(1,door.id):
		data.erase("cage")
		data.erase("ram")
		return false
	# Manche Zellen haben hinten noch eine Tür. Wer dort hineingekommen ist, schlägt das Tor von innen auf.
	var inside: bool = there.chambers.any(func(chamber): return chamber.door==door.id and chamber.area.has_point(there.cell_of(here)))
	var spot := there.place(door.cell)+Vector3(door.way.x,0,door.way.y)*(2.9 if inside else -2.9)
	if here.distance_to(spot)>1.8:
		crew.walk(record,delta,spot,clampf(float(data.row.speed),2.8,5.0),"")
		return true
	if not data.has("ram"):
		data.ram = now+4.0
	world.extras.stand(record,delta,"")
	if now>float(data.get("bang",0.0)):
		data.bang = now+0.9
		record.actor.strike = 0.3
		world.extras.flash(record,8)
		facility.noise(&"facility_bang",spot,45.0,4.0)
	if now>float(data.ram):
		facility.open_door(1,door.id,"kaputt")
	return true
