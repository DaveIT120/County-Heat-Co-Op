extends Node
## Fußstreifen im Polizeirevier (freundlich, schnell zur Stelle) und die seltenen korrupten Polizisten, die allein
## unterwegs sind und als Einzige einen Maskierten von sich aus bedrohen. Dazu die Hauskontrollen: Sind im Viertel
## zu viele Leute umgebracht worden, gehen Streifen und Wachleute auch in die Häuser.

const LOST_TIME := 300.0
const ENOUGH := 3

var world: Node3D
## Viertel: Zeitpunkte der letzten Toten
var _losses := {}


func setup(owner: Node3D) -> void:
	world = owner
	world.extras.brains[&"officer"] = _think_officer
	world.extras.brains[&"crooked"] = _think_crooked
	world.extras.deaths[&"crooked"] = _crooked_dead


func reset_session() -> void:
	_losses.clear()


## Jemand ist hier gestorben (Host).
func lost(at: Vector3) -> void:
	var index: int = world.gangs.area_at(at)
	if index>=0:
		if not _losses.has(index):
			_losses[index] = []
		_losses[index].append(world.clock.seconds())


func uneasy(index: int) -> bool:
	if not _losses.has(index):
		return false
	var now: float = world.clock.seconds()
	_losses[index] = _losses[index].filter(func(time): return now-float(time)<LOST_TIME)
	return _losses[index].size()>=ENOUGH


func officer(index: int, at: Vector3) -> Dictionary:
	return world.extras.spawn(&"officer",at,randf()*TAU,{"title":"Fußstreife","police":true,"sidearm":&"pistol","seed":randi(),"health":100},
		{"area":index,"goal":at,"pause":0.0,"side":1.0})


## Rundgang: meistens der Gehweg, nach vielen Toten auch mal ein Haus. true, solange er eines kontrolliert.
func check_house(record: Dictionary, delta: float, index: int) -> bool:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var actor: Node3D = record.actor
	if data.has("house"):
		var site: Node3D = data.house if is_instance_valid(data.house) else null
		if not site or now>float(data.house_end):
			data.erase("house")
			data.goal = actor.global_position
			return false
		if now<float(data.get("house_look",0.0)):
			world.extras.stand(record,delta,"Sieht sich um")
		elif world.extras.go(record,delta,data.house_at,1.9,"Kontrolliert das Haus") or actor.nav_blocked>2.5:
			actor.nav_blocked = 0.0
			data.house_look = now+randf_range(2.5,5.0)
			data.house_at = world.security._staff_spot(site,randi()%mini(2,maxi(1,site.storeys+1)),randi()%97,0)
		return true
	if now<float(data.get("house_next",0.0)):
		return false
	data.house_next = now+randf_range(9.0,16.0)
	if randf()<(0.55 if uneasy(index) else 0.04):
		var site: Node3D = world.city.nearest_building(actor.global_position,24.0)
		if site and site.has_method("uses_generated_rooms") and site.uses_generated_rooms() and not world.property_owners.has(str(site.name)):
			data.house = site
			data.house_at = world.security._staff_spot(site,0,randi()%97,0)
			data.house_end = now+45.0
			return true
	return false


func _think_officer(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,34.0)
	if close and not world.crime.hidden_in_bar(close.get_multiplayer_authority()):
		var peer := close.get_multiplayer_authority()
		if (world.crime.masked(peer) or world.crime.wanted(peer)>0) and now>float(record.data.get("report",0.0)) and world.extras.sees(actor,close,34.0,world.crime.wanted(peer)>0 or actor.health<100):
			record.data.report = now+0.4
			world.crime.evidence(peer,close.global_position,actor,true)
			if world.crime.wanted(peer)>0 and not world.crime.nonlethal(peer):
				world.extras.attack(actor,peer,10.0)
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Im Einsatz"
		return
	actor.armed = false
	actor.response_look = Vector3.INF
	# Gesuchter in der Nähe: hin. Im eigenen Revier ist die Streife als Erste da.
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		if player.health<=0 or world.crime.wanted(peer)<=0:
			continue
		var at: Vector3 = world.crime.last_position(peer)
		if at.is_finite() and at.distance_to(actor.global_position)<190.0:
			if world.extras.go(record,delta,at,4.4,"Im Einsatz"):
				world.extras.stand(record,delta,"Sucht")
			return
	# Liegt da einer am Boden? Erst kümmern, dann weiter.
	for entry: Dictionary in world.knockout.fallen:
		if is_instance_valid(entry.actor) and entry.actor.global_position.distance_to(actor.global_position)<(60.0 if float(entry.called)>0.0 else 16.0):
			if world.extras.go(record,delta,entry.actor.global_position+entry.actor.global_position.direction_to(actor.global_position)*1.2,3.2,"Kümmert sich") or actor.global_position.distance_to(entry.actor.global_position)<2.4:
				world.extras.stand(record,delta,"Kümmert sich")
			return
	if check_house(record,delta,record.data.area):
		return
	world.characters._wander(record,delta,1.2,"Auf Streife")


# --- Korrupt: allein, gierig, schießt auf Maskierte statt sie zu melden ---

const GREED := [["Na, wen haben wir denn da? Maske auf, Geld raus.","Schöne Maske. Das kostet extra."],["Ich zähl nicht gern. Geld. Jetzt.","Glaubst du, dir hilft hier jemand?"],["Letzte Chance, Kleiner.","Im Bericht steht dann: Er hat zuerst gezogen."]]


func _think_crooked(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,20.0)
	if close and actor.defense_peer==0:
		var peer := close.get_multiplayer_authority()
		if actor.health<int(record.look.health) and actor.last_attacker>0:
			world.extras.attack(actor,actor.last_attacker,20.0)
			record.look.health = actor.health
		elif world.crime.masked(peer) and actor.global_position.distance_to(close.global_position)<7.0 and world.extras.sees(actor,close,8.0,true):
			actor.response_look = close.global_position
			if now>float(data.get("next",0.0)):
				data.next = now+4.2
				data.level = int(data.get("level",0))+1
				if int(data.level)<=3:
					world.extras.say(record,GREED[int(data.level)-1].pick_random())
				else:
					data.level = 0
					world.extras.say(record,["Dann eben so.","Selber schuld!"].pick_random())
					world.extras.attack(actor,peer,18.0)
			world.extras.stand(record,delta,"Hält die Hand auf")
			return
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Greift an"
		return
	actor.armed = false
	actor.response_look = Vector3.INF
	world.characters._wander(record,delta,1.1,"Auf Streife")


func _crooked_dead(record: Dictionary, killer: int) -> void:
	if killer>0:
		world.market.reward(killer,150,15,"Korrupten Polizisten erledigt")
	world.field_site.spawn_collectible(&"cash_bundle",1,{},record.actor.global_position+Vector3.UP*0.6)
