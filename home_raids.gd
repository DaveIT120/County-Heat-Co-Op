extends Node3D
## Überfälle auf das eigene Haus oder Grundstück: Diebe wollen Geld und Beute, Banden wollen dich. Ist jemand in der
## Nähe, laufen echte Figuren (county_extras.gd, Art „raider“); sonst rechnet der Host den Überfall aus und die Kamera
## meldet sich auf dem Handy. Wachen: home_staff.gd, Technik: home_tech.gd.

const Looks := preload("res://gang_looks.gd")
const Sounds := preload("res://field_audio.gd")
const Parts := preload("res://plot_parts.gd")
## Pause zwischen zwei Überfällen auf dieselbe Person (s) und Schonfrist nach dem Einzug
const REST := Vector2(1700,3300)
const GRACE := 1500.0
const NEAR := 120.0
## Türen: Sekunden zum Aufbrechen
const MOST_CASH := 6000
const WOOD := 6.0
const STEEL := 13.0
const POLICE := Vector2(26,40)
## Wie viel ein Gerät zählt, wenn niemand zusieht
const WORTH := {"sec_turret":2.2,"sec_drone":1.0,"sec_gas":0.7,"sec_fogger":0.5,"sec_shock":0.5,"sec_shutter":0.4,"sec_tripwire":0.2}
const THIEF_LINES := ["Leise jetzt.","Schnapp dir das Zeug!","Hier ist noch mehr!","Beeil dich."]
const PANIC_LINES := ["Weg hier!","Da ist jemand!","Raus, raus, raus!","Lass es liegen!"]
const GANG_LINES := ["Wir wissen, dass du hier bist!","Kleine Grüße vom Boss!","Durchsucht das Haus!","Komm raus!"]

var world: Node3D
## Haus -> Überfall; auf allen Rechnern. Host-Felder zusätzlich: men, bag …
var active := {}
var _tick := 0.0
var _law := {}


func setup(host: Node3D) -> void:
	world = host
	name = "HomeRaids"
	world.extras.brains[&"raider"] = _think
	world.extras.deaths[&"raider"] = _dead
	world.extras.brains[&"home_cop"] = _think_cop


func reset_session() -> void:
	active.clear()
	_law.clear()


func members(key: String) -> Array:
	return world.extras.of(&"raider").filter(func(record): return record.data.get("key","")==key)


func sync_peer(peer: int) -> void:
	for key in active:
		_receive.rpc_id(peer,key,_public(active[key]))


func _public(raid: Dictionary) -> Dictionary:
	return {"kind":raid.kind,"alarm":raid.alarm,"since_alarm":raid.since_alarm,"count":raid.count,"seen":raid.seen,"police":raid.police,"by":raid.by}


func _share(key: String) -> void:
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(key,_public(active[key]) if active.has(key) else {})


@rpc("authority","call_remote","reliable")
func _receive(key: String, raid: Dictionary) -> void:
	if raid.is_empty():
		active.erase(key)
	else:
		active[key] = raid


# ---------------------------------------------------------------- Wann (Host)

func _physics_process(delta: float) -> void:
	if not world or not world.in_game or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	for key in active.keys():
		_run(key,active[key],now)
	for key: String in world.property_owners:
		var owner: Dictionary = world.property_owners[key]
		if owner.get("starter",false) or active.has(key) or owner.has("equipment") and world.city.get_node_or_null(NodePath(key))!=null and world.city.get_node(NodePath(key)).has_meta("stash_tier"):
			continue
		if not owner.has("raid_at"):
			owner.raid_at = now+GRACE+randf_range(0.0,REST.x)
		if now<float(owner.raid_at):
			continue
		var boss: CharacterBody3D = world.staff.owner_of(key)
		if not boss or boss.health<=0 or world.crime.heist_locks.has(boss.get_multiplayer_authority()) or world.canals.level_at(boss.global_position)>0 or not active.is_empty():
			owner.raid_at = now+60.0
			continue
		owner.raid_at = now+randf_range(REST.x,REST.y)
		var kind := str(owner.get("raid_kind",""))
		owner.erase("raid_kind")
		if kind=="":
			var money: int = world.market.account(boss.get_multiplayer_authority()).money
			kind = "gang" if randf()<clampf(float(money)/60000.0,0.08,0.45) else "thief"
		# Eine zweite Adresse desselben Spielers bekommt nicht gleich danach Besuch.
		for other in world.staff.homes(boss.get_multiplayer_authority()):
			var record: Dictionary = world.property_owners[other]
			record.raid_at = maxf(float(record.get("raid_at",0.0)),now+REST.x*0.5)
		start(key,kind)


## Auch für Tests und /raid.
func start(key: String, kind: String, count := 0) -> bool:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not site or active.has(key) or not world.property_owners.has(key):
		return false
	var boss: CharacterBody3D = world.staff.owner_of(key)
	var money: int = world.market.account(boss.get_multiplayer_authority()).money if boss else 0
	var worth := clampf(log(1.0+money/1500.0)/3.6,0.0,1.0)
	if count<=0:
		count = randi_range(3,3+roundi(worth*3.0)) if kind=="gang" else randi_range(1,1+roundi(worth*2.0))
	var now: float = world.clock.seconds()
	active[key] = {"kind":kind,"count":count,"alarm":false,"since_alarm":0.0,"seen":false,"by":"","police":0.0,"since":now,"worth":worth,"door":_door_time(key,site),"broke":0.0,"real":false,"sim":now,"bag":[],"cash":0,"men":0,"tint":["#7a1f2a","#24486b","#3f5a2a","#5a3a6b","#8a6a20"].pick_random(),"signs":Looks.SIGNS.pick_random()}
	_share(key)
	return true


func _door_time(key: String, site: Node3D) -> float:
	var time := WOOD
	if site.has_method("walkable"):
		for part: Dictionary in site.parts.values():
			for hole: Array in part.get("holes",[]):
				if Parts.OPENINGS[hole[0]].get("tough",false):
					time = STEEL
	return time*(2.0 if not world.home_tech.owned(key,"sec_bolt").is_empty() else 1.0)


func _run(key: String, raid: Dictionary, now: float) -> void:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not site:
		_finish(key)
		return
	var close: CharacterBody3D = world.extras.nearest_player(site.global_position)
	var near: bool = close!=null and close.global_position.distance_to(site.global_position)<NEAR+site.footprint.x*0.5
	if raid.alarm and not raid.police and not world.home_tech.owned(key,"sec_siren").is_empty() and now>float(raid.since_alarm)+25.0:
		# Die Nachbarn halten die Sirene nicht mehr aus.
		_send_police(key,raid,now)
	if near and not raid.real:
		_arrive(key,raid,site,now)
	elif not near and raid.real and members(key).all(func(record): return record.actor.health<=0) and now>float(raid.since)+4.0:
		_finish(key)
		return
	if raid.real:
		_law_arrives(key,raid,site,now)
		var left := members(key).filter(func(record): return record.actor.health>0 and record.actor.ko==0)
		if left.is_empty() and now>float(raid.since)+4.0:
			_finish(key)
		elif not near or now>float(raid.since)+420.0:
			for record in left:
				_escape(record)
			_finish(key)
	else:
		_pretend(key,raid,now)


# ---------------------------------------------------------------- Niemand in der Nähe: ausrechnen

func _pretend(key: String, raid: Dictionary, now: float) -> void:
	var gone := now-float(raid.sim)
	var inside: float = float(raid.door)+12.0
	if not raid.alarm:
		if gone>8.0 and not raid.get("heard",false):
			raid.heard = true
			if not world.home_tech.owned(key,"sec_microphone").is_empty():
				alarm(key,"sec_microphone")
		if gone>inside and not raid.get("checked",false):
			raid.checked = true
			for item in ["sec_camera","sec_dome","sec_blinker","sec_plate","sec_motion","sec_tripwire","sec_shock"]:
				if not world.home_tech.owned(key,item).is_empty() and randf()<0.85:
					alarm(key,item,item in world.home_tech.EYES)
		if gone>inside and not raid.alarm and world.staff.of(key).any(func(man): return world.staff.fights(man) and man.mode!="follow" and man.get("hit",{}).is_empty() and float(man.get("out",0.0))<=now) and randf()<0.05:
			alarm(key,"staff")
	if raid.police and now>=float(raid.police) and not raid.get("caught",false):
		raid.caught = true
		if randf()<0.85:
			_end_away(key,raid,"Die Polizei hat %s festgenommen. Es fehlt nichts." % _crowd(raid))
			return
	if raid.alarm and gone>inside+14.0 and not raid.get("fought",false):
		raid.fought = true
		var defence := _defence(key,now)
		var attack: float = float(raid.count)*(1.5 if raid.kind=="gang" else 0.8)
		if defence>0.0:
			for man: Dictionary in world.staff.of(key).duplicate():
				if world.staff.fights(man) and man.mode!="follow" and float(man.get("out",0.0))<=now and man.get("hit",{}).is_empty() and randf()<attack/(attack+defence)*0.45:
					world.staff._hurt(key,man,_peer(key),0.7)
			world.furniture._sync()
			if randf()<defence/(attack+defence)*1.15:
				_end_away(key,raid,"Deine Leute und die Technik haben %s verjagt." % _crowd(raid))
				return
	if gone>inside+62.0:
		var lost := _rob(key,raid,1.0)
		_end_away(key,raid,"Einbruch: %s." % lost if lost!="" else "Einbruch, aber es war nichts zu holen.")


func _peer(key: String) -> int:
	var boss: CharacterBody3D = world.staff.owner_of(key)
	return boss.get_multiplayer_authority() if boss else 0


func _crowd(raid: Dictionary) -> String:
	return ("%d Angreifer" if raid.kind=="gang" else "%d Einbrecher") % int(raid.count) if int(raid.count)>1 else "den Einbrecher"


func _defence(key: String, now: float) -> float:
	var sum := 0.0
	for man: Dictionary in world.staff.of(key):
		if world.staff.fights(man) and man.mode!="follow" and man.get("hit",{}).is_empty() and float(man.get("out",0.0))<=now:
			sum += float(world.staff.life_of(man))/150.0*(0.7+float(man.skill))
	for item in WORTH:
		sum += world.home_tech.owned(key,item).size()*float(WORTH[item])
	return sum


func _end_away(key: String, _raid: Dictionary, text: String) -> void:
	_message(_peer(key),"%s: %s" % [world.staff.label_of(key),text])
	_finish(key)


func _finish(key: String) -> void:
	active.erase(key)
	_share(key)


## Beute aus dem Haus holen: Bargeld und die wertvollsten Sachen aus Schränken. share: wie gründlich.
func _rob(key: String, raid: Dictionary, share: float) -> String:
	var peer := _peer(key)
	var cash := _take_cash(key,share)
	var items := 0
	for i in roundi(float(raid.count)*2.0*share):
		var good := _take_item(key,"")
		if good.is_empty():
			break
		items += 1
	if peer<=0 or cash<=0 and items<=0:
		return ""
	return "$%d%s gestohlen" % [cash," und %d Gegenstände" % items if items>0 else ""]


## Bargeld im Haus: ein Teil des Geldes, mit Tresor deutlich weniger.
func _take_cash(key: String, share: float) -> int:
	var peer := _peer(key)
	if peer<=0:
		return 0
	var money: int = world.market.account(peer).money
	var part := 0.05*share
	if world.property_owners[key].get("furniture",[]).any(func(entry): return entry.item=="safe" and not entry.get("raw",false)):
		part *= 0.35
	# Pro Überfall ist irgendwann alles eingesteckt.
	var raid: Dictionary = active.get(key,{})
	var sum := clampi(roundi(money*part/10.0)*10,0,maxi(0,MOST_CASH-int(raid.get("cash",0))))
	if sum<=0 or not world.market.pay(peer,sum):
		return 0
	raid.cash = int(raid.get("cash",0))+sum
	return sum


## Ein Gegenstand aus einem Möbel (id leer = irgendeins). {item, quantity, state, id}
func _take_item(key: String, id: Variant) -> Dictionary:
	var best := {}
	var value := 0
	for entry: Dictionary in world.property_owners[key].get("furniture",[]):
		if str(id)!="" and str(entry.get("id",""))!=str(id):
			continue
		if entry.item=="safe" and str(id)=="" and randf()<0.6:
			continue
		for source in ["slots","goods"]:
			var list: Array = entry.get(source,[])
			for i in list.size():
				var item := StringName(str(list[i].item))
				if item==&"stowed_body":
					continue
				var price: int = maxi(1,world.market.price(item)*int(list[i].get("quantity",1)))
				if price>value:
					value = price
					best = {"entry":entry,"source":source,"index":i}
	if best.is_empty():
		return {}
	var entry: Dictionary = best.entry
	var good: Dictionary = (entry[best.source][best.index] as Dictionary).duplicate(true)
	if best.source=="goods":
		entry.goods.remove_at(best.index)
		entry.version = int(entry.get("version",0))+1
	else:
		var box: Node3D = world.home_use._boxes.get("Box_%d" % int(entry.id))
		if box and best.index<box.storage.inventory.slots.size():
			box.storage.inventory.slots.remove_at(best.index)
			box.storage._publish()
		else:
			entry.slots.remove_at(best.index)
	world.furniture._sync()
	return {"item":StringName(str(good.item)),"quantity":int(good.get("quantity",1)),"state":good.get("weapon_state",good.get("state",{"loot_token":good.loot_token} if good.has("loot_token") else {}))}


# ---------------------------------------------------------------- Alarm und Polizei

## image: Eine Kamera hat sie im Bild; dann gibt es die Meldung aufs Handy.
func alarm(key: String, by: String, image := false) -> void:
	var raid: Dictionary = active.get(key,{})
	if raid.is_empty() or not multiplayer.is_server():
		return
	var news: bool = image and not raid.seen
	if raid.alarm and not news:
		return
	if not raid.alarm:
		raid.alarm = true
		raid.since_alarm = world.clock.seconds()
		raid.by = by
	if image:
		raid.seen = true
	_share(key)
	var peer := _peer(key)
	if peer<=0:
		return
	var boss: CharacterBody3D = world.players.get_node_or_null(str(peer))
	var home: bool = boss and world.furniture.home_for(peer)==key
	if image:
		_message(peer,"%s: Kamera sieht %s! Polizei rufen im Handy unter „Leute“." % [world.staff.label_of(key),_crowd(raid)],true)
	elif by=="staff":
		_message(peer,"%s: Deine Wache meldet %s!" % [world.staff.label_of(key),_crowd(raid)],true)
	elif home:
		_message(peer,"Alarm: %s hat ausgelöst!" % world.furniture.STOCK.get(by,["Die Anlage"])[0])


func spotted(key: String, _who: String) -> void:
	alarm(key,"staff")


func _message(peer: int, text: String, ring := false) -> void:
	if peer<=0:
		return
	if peer==multiplayer.get_unique_id():
		_ring(text,ring)
	else:
		_ring.rpc_id(peer,text,ring)


@rpc("authority","call_remote","reliable")
func _ring(text: String, ring: bool) -> void:
	var player: CharacterBody3D = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.gear:
		player.gear.notice(text)
		player.gear._message_time = 6.0 if ring else 4.0
	if ring:
		for i in 3:
			get_tree().create_timer(i*0.28).timeout.connect(func(): Sounds.play_effect(self,&"heist_keypad_beep",-6.0,1.5))


func call_police(key: String) -> void:
	if multiplayer.is_server():
		_call(multiplayer.get_unique_id(),key)
	else:
		_call_request.rpc_id(1,key)


@rpc("any_peer","call_remote","reliable")
func _call_request(key: String) -> void:
	if multiplayer.is_server():
		_call(multiplayer.get_remote_sender_id(),key)


## Rufen kann nur, wer den Einbruch im Bild hat oder selbst zu Hause ist.
func can_call(peer: int, key: String) -> bool:
	var raid: Dictionary = active.get(key,{})
	return not raid.is_empty() and not raid.police and world.furniture.can_order(peer,key) and (raid.alarm or world.furniture.home_for(peer)==key)


func _call(peer: int, key: String) -> void:
	if not can_call(peer,key):
		return
	if world.crime.wanted(peer)>0:
		_message(peer,"Leitstelle: „Wir suchen Sie gerade selbst.“ Aufgelegt.")
		return
	_send_police(key,active[key],world.clock.seconds())
	_message(peer,"Polizei ist unterwegs zu %s." % world.staff.label_of(key))


func _send_police(key: String, raid: Dictionary, now: float) -> void:
	raid.police = now+randf_range(POLICE.x,POLICE.y)
	_share(key)


func _law_arrives(key: String, raid: Dictionary, site: Node3D, now: float) -> void:
	if not raid.police or now<float(raid.police) or raid.get("law",false):
		return
	raid.law = true
	var start := _outside(site,34.0)
	for i in clampi(int(raid.count)+1,2,5):
		var at: Vector3 = world.extras.fit(start+Vector3(randf_range(-1.5,1.5),0,randf_range(-1.5,1.5)))
		world.extras.spawn(&"home_cop",at,0.0,{"police":true,"title":"Streife","sidearm":&"pistol","seed":randi()&0xffff,"health":130,"meta":{"tough":true,"staff":true}},{"key":key,"doors":key,"until":now+150.0})
	Sounds.play_at(self,&"siren",start,120.0,-4.0,1.0)


func _think_cop(record: Dictionary, delta: float) -> void:
	var key: String = record.data.key
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	var best: Dictionary = {}
	var nearest := INF
	for other in members(key):
		var gap: float = other.actor.global_position.distance_to(record.actor.global_position)
		if other.actor.health>0 and other.actor.ko==0 and gap<nearest:
			nearest = gap
			best = other
	if not best.is_empty():
		world.staff.engage(record,best.actor,delta,"Zugriff",&"pistol",1.0)
		return
	record.actor.armed = false
	record.actor.response_look = Vector3.INF
	if not record.data.has("off"):
		record.data.off = world.clock.seconds()+5.0
		record.data.goal = _outside(site,40.0) if site else record.actor.global_position
		world.extras.say(record,["Alles ruhig. Schönen Abend noch.","Haus gesichert.","Die sind weg oder erledigt."].pick_random())
	if world.clock.seconds()<float(record.data.off):
		world.extras.stand(record,delta,"Sichert das Haus")
	elif world.extras.go(record,delta,record.data.goal,1.8,"Rückt ab") or world.clock.seconds()>float(record.data.off)+45.0:
		world.extras.remove(record.id)


# ---------------------------------------------------------------- Echte Einbrecher (Host)

func _outside(site: Node3D, far: float) -> Vector3:
	var gate: Vector3 = site.front_door.global_position
	var out: Vector3 = (gate-site.global_position).slide(Vector3.UP).normalized()
	if out.length_squared()<0.5:
		out = site.global_basis.z
	for attempt in 14:
		var at: Vector3 = world.population._ground(Vector2(gate.x,gate.z)+Vector2(out.x,out.z).rotated(randf_range(-1.15,1.15))*far*randf_range(0.7,1.1))
		if absf(at.y-gate.y)<4.0 and not world.city.nearest_building(at,0.6) and not world.plots.holds(at):
			return at
	return world.population._ground(Vector2(gate.x+out.x*6.0,gate.z+out.z*6.0))


func _arrive(key: String, raid: Dictionary, site: Node3D, now: float) -> void:
	raid.real = true
	raid.since = now
	var start := _outside(site,32.0)
	for i in int(raid.count):
		var gang: bool = raid.kind=="gang"
		var seed_value := randi()&0xffff
		var gun: StringName = [&"pistol",&"pistol",&"machine_pistol",&"heavy_pistol",&"pump_shotgun"][seed_value%5] if gang else &"pistol" if randf()<0.35+raid.worth*0.3 else &""
		var look := {"title":"Bandenmitglied" if gang else "Einbrecher","seed":seed_value,"sidearm":gun,"health":130 if gang else 100,"voice":"bande_%d" % (seed_value%3+1),
			"meta":{"stash_guard":true,"raider":true}}
		if gang:
			look.meta.tough = true
			look.appearance = Looks.mix([raid.signs if seed_value%5<3 else Looks.FACES.pick_random(),["b_leder","b_weste","b_daune","b_tank"][seed_value%4]],seed_value,Color(raid.tint))
		else:
			look.outfit = {&"shirt":&"black_hoodie",&"pants":&"suit_pants",&"mask":&"black_balaclava" if randf()<0.7 else &"red_bandana",&"gloves":&"leather_gloves"}
		var at: Vector3 = world.extras.fit(start+Vector3(randf_range(-2,2),0,randf_range(-2,2)))
		var record: Dictionary = world.extras.spawn(&"raider",at,0.0,look,{"key":key,"gang":gang,"gun":gun,"stage":"come","since":now,"skill":0.35+raid.worth*0.4+randf()*0.2,"loot":[],"cash":0,"spots":2,"look":0.0,"foe":0,"lead":i==0,"slot":i})
		if not record.is_empty():
			record.actor.collision_mask |= world.home_tech.BAR


func _think(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var key: String = data.key
	var now: float = world.clock.seconds()
	var raid: Dictionary = active.get(key,{})
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	if not site or raid.is_empty() and data.stage!="leave":
		_escape(record)
		return
	if now<float(data.get("down",0.0)):
		record.label = "Liegt am Boden"
		record.lying = true
		actor.armed = false
		actor.pose(delta,Vector3.ZERO,"Liegt am Boden",true)
		return
	var blind := now<float(data.get("blind",0.0))
	if data.stage!="leave" and not raid.is_empty() and raid.kind=="thief" and raid.alarm:
		# Alarm: Wer schon etwas hat oder keine Waffe trägt, haut ab.
		if not data.has("nerve"):
			data.nerve = now+(randf_range(2.0,6.0) if data.gun==&"" or not world.home_tech.owned(key,"sec_siren").is_empty() else randf_range(10.0,26.0))
		if now>float(data.nerve):
			_flee(record,site)
	if not blind and _combat(record,data,actor,key,site,now,delta):
		return
	actor.armed = false
	actor.response_look = Vector3.INF
	var pace := (3.2 if data.gang else 1.9)*(0.45 if blind else 1.0)
	match str(data.stage):
		"come":
			var door := _doorstep(site,data.slot)
			if actor.global_position.distance_to(door)<1.7 or world.extras.go(record,delta,door,pace+0.6,"Schleicht heran"):
				if float(raid.broke)>0.0:
					data.stage = "in"
				else:
					data.stage = "pick" if data.lead else "wait"
					data.since = now
			elif now>float(data.since)+70.0:
				actor.global_position = door
				data.since = now
		"pick":
			world.extras.stand(record,delta,"Bricht die Tür auf")
			if now>=float(data.get("knock",0.0)):
				data.knock = now+1.6
				world.home_tech._all(&"_sound",[&"lockpick" if not data.gang else &"heist_boss_slam",actor.global_position+Vector3.UP,16.0 if not data.gang else 34.0,-8.0,1.0])
			if now>float(data.since)+float(raid.door):
				raid.broke = now
				data.stage = "in"
				data.doors = key
				world.home_tech._all(&"_sound",[&"lock_break",actor.global_position+Vector3.UP,24.0,-3.0,1.0])
		"wait":
			world.extras.stand(record,delta,"Steht Schmiere")
			if float(raid.broke)>0.0:
				data.stage = "in"
			elif not members(key).any(func(other): return other.data.lead and other.actor.health>0 and other.actor.ko==0):
				data.lead = true
				data.stage = "pick"
				data.since = now
		"in":
			data.doors = key
			if not data.has("goal"):
				_choose(record,site,key)
				data.since = now
				world.extras.say(record,(GANG_LINES if data.gang else THIEF_LINES).pick_random())
			if world.extras.go(record,delta,data.goal,pace,"Durchsucht das Haus") or now>float(data.since)+45.0:
				data.stage = "loot"
				data.since = now
		"loot":
			world.extras.stand(record,delta,"Räumt aus")
			if now>float(data.since)+(9.0 if data.get("safe",false) else 4.5):
				_grab(record,key)
				data.erase("goal")
				data.spots = int(data.spots)-1
				data.stage = "in"
				if int(data.spots)<=0:
					_flee(record,site)
		"leave":
			if world.extras.go(record,delta,data.goal,5.0*(0.45 if blind else 1.0),"Haut ab") or now>float(data.since)+60.0:
				_escape(record)


func _doorstep(site: Node3D, slot: int) -> Vector3:
	var door: Node3D = site.front_door
	var side := (float(slot%3)-1.0)*0.9
	if site.has_method("walkable"):
		return site.to_global(Vector3(side,0.05,site.half+1.2))
	var at: Vector3 = door.global_position+door.global_basis.z.slide(Vector3.UP).normalized()*(1.7+0.5*float(slot/3))+door.global_basis.x.slide(Vector3.UP).normalized()*side
	at.y = world.population._ground(Vector2(at.x,at.z)).y
	return at


func _choose(record: Dictionary, site: Node3D, key: String) -> void:
	var data: Dictionary = record.data
	data.safe = false
	data.box = ""
	if data.gang:
		# Banden wollen zuerst den Hausherrn.
		var boss: CharacterBody3D = world.staff.owner_of(key)
		if boss and boss.health>0 and site.inside_footprint(boss.global_position,1.0):
			data.goal = boss.global_position-Vector3.UP*0.86
			return
	var rich := []
	for entry: Dictionary in world.property_owners[key].get("furniture",[]):
		if entry.get("raw",false):
			continue
		if entry.item=="safe" or not entry.get("slots",[]).is_empty() or not entry.get("goods",[]).is_empty():
			rich.append(entry)
	if not rich.is_empty() and randf()<0.85:
		var entry: Dictionary = rich.pick_random()
		var facing := Basis(Vector3.UP,site.global_rotation.y+float(entry.get("yaw",0.0)))
		var spot: Vector3 = entry.at-facing.z*(world.furniture.STOCK[entry.item][2].z*0.5+0.7)
		spot.y = entry.at.y
		data.goal = spot
		data.box = str(entry.id)
		data.safe = entry.item=="safe"
		return
	data.goal = world.staff.inner_spot(site,key,randi()&0xffff)


func _grab(record: Dictionary, key: String) -> void:
	var data: Dictionary = record.data
	if data.box!="":
		for i in 2:
			var good := _take_item(key,data.box)
			if not good.is_empty():
				data.loot.append(good)
	data.cash = int(data.cash)+_take_cash(key,0.45 if data.safe else 0.25)


func _flee(record: Dictionary, site: Node3D) -> void:
	if record.data.stage=="leave":
		return
	record.data.stage = "leave"
	record.data.since = world.clock.seconds()
	record.data.goal = _outside(site,44.0)
	record.actor.navigation.clear()
	world.extras.say(record,PANIC_LINES.pick_random() if active.get(record.data.key,{}).get("alarm",false) else "Fertig. Abmarsch.")


## Entkommen: Was er in der Tasche hat, ist weg.
func _escape(record: Dictionary) -> void:
	var data: Dictionary = record.data
	var key: String = data.key
	if int(data.cash)>0 or not data.loot.is_empty():
		_message(_peer(key),"%s: Einbrecher entkommen mit $%d%s." % [world.staff.label_of(key),int(data.cash)," und %d Gegenständen" % data.loot.size() if not data.loot.is_empty() else ""])
	data.loot = []
	data.cash = 0
	world.extras.remove(record.id)


## Kampf: auf Spieler, Wachen und Polizei. true, wenn er gerade beschäftigt ist.
func _combat(record: Dictionary, data: Dictionary, actor: Node3D, key: String, site: Node3D, now: float, delta: float) -> bool:
	if now>=float(data.look):
		data.look = now+randf_range(0.3,0.5)
		data.foe = 0
		var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,30.0)
		if close and world.extras.sees(actor,close,24.0 if data.gang else 12.0,data.gang or actor.last_attacker>0):
			if data.gun==&"" or not data.gang and data.stage=="leave":
				_flee(record,site)
			else:
				world.extras.attack(actor,close.get_multiplayer_authority(),9.0)
		if data.gun!=&"":
			var nearest := 26.0
			for other in world.extras.of(&"staff")+world.extras.of(&"home_cop"):
				var gap: float = other.actor.global_position.distance_to(actor.global_position)
				if other.actor.health>0 and gap<nearest and other.data.key==key and (other.actor.armed or data.gang) and world.staff.line(actor,other.actor):
					nearest = gap
					data.foe = other.actor.get_instance_id()
		elif actor.health<int(actor.get_meta("full_health",100)) or world.extras.of(&"staff").any(func(other): return other.actor.armed and other.actor.global_position.distance_to(actor.global_position)<12.0):
			_flee(record,site)
	if data.gun==&"":
		actor.defense_peer = 0
		return false
	if world.population.react_with_sidearm(actor,delta,data.gang):
		record.label = "Greift an"
		if actor.armed and active.has(key) and not active[key].alarm:
			# Schüsse vor der Tür hört das ganze Haus.
			alarm(key,"shots")
		return true
	var foe: Node3D = instance_from_id(data.foe) if int(data.foe)>0 and is_instance_id_valid(data.foe) else null
	if foe and foe.health>0 and data.stage!="leave":
		world.staff.engage(record,foe,delta,"Greift an",data.gun,0.62)
		return true
	return false


func _dead(record: Dictionary, killer: int) -> void:
	var data: Dictionary = record.data
	var at: Vector3 = record.actor.global_position+Vector3.UP*0.5
	var peer := _peer(data.key)
	if int(data.cash)>0 and peer>0:
		world.market.refund(peer,int(data.cash))
		_message(peer,"$%d zurückgeholt." % int(data.cash))
	for good: Dictionary in data.loot:
		world.field_site.spawn_collectible(good.item,good.quantity,good.state,at+Vector3(randf_range(-0.5,0.5),0,randf_range(-0.5,0.5)))
	data.cash = 0
	data.loot = []
	if killer>0:
		world.market.reward(killer,60 if data.gang else 30,12,"Eindringling erledigt")
