extends Node3D
## Aufträge aller besonderen Figuren (Händler und Bar): Häuser zu einem zufälligen Anteil ausräumen oder ein Ziel
## erledigen. Dazu Kontakte: Wen man getroffen hat, der steht im Handy. Der Host verwaltet die Aufträge für die
## ganze Crew, Zuneigung und Kontakte gehören dem einzelnen Spieler (bar_cast/cast_affection.gd).

const Merchants := preload("res://merchants.gd")
const Property := preload("res://property_profile.gd")
const Valuables := preload("res://city_valuables.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Gifts := preload("res://friend_rewards.gd")
const Sounds := preload("res://field_audio.gd")
const Stories := preload("res://county_stories.gd")
const MAX_ACTIVE := 3
const HOMES := ["house","villa","terrace"]
const YELLOW := Color("#ffd23e")
const TARGET := Color("#ff4a2e")
## Ab hier (m) ist das Ziel mit der Polizei entkommen.
const ESCAPED := 165.0
const SHOWS := 95.0
const TRADES := ["Buchhalter der Mafia","Kronzeuge","Schlüsseldienst-Betrüger","Kredithai","Falschspieler","Verräter","Kunstfälscher","Erpresser","Schmuggler","Zwielichtiger Anwalt","Spitzel","Schutzgeldeintreiber"]

var world: Node3D
## Geber: [Auftrag, Auftrag] und Geber: laufender Auftrag, beides vom Host.
var offers := {}
var active := {}
var tracked := ""
var _tick := 0.0
var _own: RefCounted


func setup(owner: Node3D) -> void:
	world = owner
	name = "Quests"
	world.extras.brains[&"target"] = _think_target
	world.extras.brains[&"target_guard"] = _think_guard
	world.extras.deaths[&"target"] = _target_dead


func reset_session() -> void:
	offers.clear()
	active.clear()
	tracked = ""
	_led = []
	_told.clear()
	_asked.clear()
	_show_finds()


# ---------------------------------------------------------------- Figuren und Kontakte

func _cast() -> Node3D:
	return world.bar.cast if is_instance_valid(world.bar.cast) else null


## Alle besonderen Figuren in fester Reihenfolge.
func everyone() -> Array[String]:
	var ids: Array[String] = []
	var cast := _cast()
	if cast:
		if cast.characters.has(cast.owner_id):
			ids.append(cast.owner_id)
		ids.append_array(cast.dealer_ids)
	for place in Merchants.PLACES:
		for id in Merchants.PLACES[place]:
			ids.append(str(id))
	return ids


func person(id: String) -> Dictionary:
	var cast := _cast()
	if cast and cast.characters.has(id):
		return {"name":str(cast.characters[id].NAME),"title":"%s · Underground Bar" % cast.characters[id].TITLE,"place":"bar"}
	var who: Dictionary = Merchants.person(StringName(id))
	if who.is_empty():
		return {}
	var place := ""
	for key in Merchants.PLACES:
		if StringName(id) in Merchants.PLACES[key]:
			place = key
	# Stirbt ein Rennfahrer, übernimmt jemand anderes. Zuneigung und Aufträge bleiben.
	return {"name":world.races.name_of(StringName(id)) if place=="racer" else who.name,"title":who.title,"place":place}


## Auftraggeber und Zielpersonen: Man kann sie anschießen und schlagen, aber nicht hinrichten oder lautlos töten.
static func protected(actor: Node3D) -> bool:
	if actor.has_meta("quest_target"):
		return true
	var worn: StringName = actor.profile.get("merchant",&"") if "profile" in actor else &""
	return worn!=&"" and worn!=&"mix" and not Merchants.Bosses.PEOPLE.has(worn)


const HINTS := {"bar":"In der Underground Bar","black":"Handelt nachts mit heißer Ware","van":"Kauft Beute aus einem Lieferwagen","guns":"In einem Waffenladen","clothing":"Bei County Clothing",
	"market":"In einem Supermarkt","cafe":"In einem Café","jeweler":"Bei einem Juwelier","fuel":"An einer Tankstelle","garage":"In einer Werkstatt","dealer":"Im Autohaus","paint":"In der Lackierwerkstatt",
	"mechanic":"Baut in Werkstätten ein","racer":"Fährt Straßenrennen","electrician":"Kommt, wenn der Strom weg ist"}


func bonds() -> RefCounted:
	var cast := _cast()
	if cast:
		if cast.affection.profile!=cast._progress_key():
			cast.affection.load_for(cast._progress_key())
		return cast.affection
	if not _own:
		_own = load("res://bar_cast/cast_affection.gd").new() if ResourceLoader.exists("res://bar_cast/cast_affection.gd") else null
	return _own


func met(id: String) -> bool:
	var book := bonds()
	return book!=null and book.met.has(id)


## Der Spieler hat jemanden angesprochen: über Aufträge geredet oder etwas bei ihm gekauft. Erst dann ist es ein Kontakt.
func spoken_to(player: Node3D) -> void:
	var best: Node3D
	var nearest := 4.5
	for rig: Node3D in get_tree().get_nodes_in_group("merchant"):
		var gap: float = rig.global_position.distance_to(player.global_position)
		if gap<nearest and rig.is_visible_in_tree():
			nearest = gap
			best = rig
	if best:
		meet(str(best.id),best.global_position)


## at: wo man sich getroffen hat (für Figuren ohne festen Laden).
func meet(id: String, at: Vector3) -> void:
	var book := bonds()
	if not book or person(id).is_empty():
		return
	var spot := Vector2(at.x,at.z)
	if book.met.has(id):
		if (book.met[id] as Vector2).distance_to(spot)>12.0:
			book.met[id] = spot
		return
	book.met[id] = spot
	book.save()
	_notice("Neuer Kontakt: %s · steht jetzt im Handy" % person(id).name)
	_ping()


func _ping() -> void:
	var player := _me()
	if player:
		Sounds.play_effect(player,&"confirm",-8.0)


func _me() -> CharacterBody3D:
	return world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


## Händler direkt vor dem Spieler, mit dem man über Aufträge reden kann.
func partner(player: CharacterBody3D) -> String:
	for rig in get_tree().get_nodes_in_group("merchant"):
		if rig.is_visible_in_tree() and rig.global_position.distance_squared_to(player.global_position)<2.9*2.9 and is_instance_valid(rig.figure) \
			and (-player.global_basis.z).dot((rig.global_position-player.global_position).slide(Vector3.UP).normalized())>0.35:
			var owner_actor: Node = rig.figure.get_parent()
			if not "health" in owner_actor or int(owner_actor.health)>0:
				return str(rig.id)
	return ""


## Zeichen über dem Kopf: ? = hat einen Auftrag, ! = wartet auf dich.
func sign_for(id: String) -> String:
	if active.has(id):
		return "!" if active[id].ready else ""
	return "?" if has_offer(id) else ""


## Schild an einer Figur setzen oder auffrischen.
func badge(node: Node3D, id: String, height: float) -> void:
	var text := sign_for(id)
	var label := node.get_node_or_null("Auftragszeichen") as Label3D
	if not label:
		if text=="":
			return
		label = Label3D.new()
		label.name = "Auftragszeichen"
		label.font_size = 96
		label.pixel_size = 0.0036
		label.outline_size = 20
		label.modulate = YELLOW
		label.outline_modulate = Color("#17130a")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node.add_child(label)
		label.visibility_range_end = 32.0
	label.position.y = height
	label.visible = text!=""
	label.text = text


## Wo die Figur heute zu finden ist, INF wenn unbekannt.
func whereabouts(id: String) -> Vector2:
	var home: String = world.staff.lives_at(id) if world.staff else ""
	if home!="":
		var man: Dictionary = world.staff.of(home).filter(func(one): return one.model==id)[0]
		var house := world.city.get_node_or_null(NodePath(home)) as Node3D
		if not man.points.is_empty() or house:
			return _flat(man.points[0] if not man.points.is_empty() else house.global_position)
	var place: String = person(id).get("place","")
	if place=="bar":
		return _flat(world.bar.building.global_position) if is_instance_valid(world.bar.building) else Vector2.INF
	var list := Merchants.of(place)
	if place in ["guns","clothing","market","cafe","jeweler","fuel","garage","dealer"]:
		var shops: Array = world.city.buildings.filter(func(site): return site.get_meta("kind","")==place)
		var here := _flat(_me().global_position) if _me() else Vector2.ZERO
		var best := Vector2.INF
		for i in shops.size():
			if posmod(i+world.clock.day_index(),list.size())==list.find(StringName(id)):
				var at := _flat(shops[i].global_position)
				if not best.is_finite() or at.distance_to(here)<best.distance_to(here):
					best = at
		if best.is_finite():
			return best
	return bonds().met.get(id,Vector2.INF) if bonds() else Vector2.INF


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


# ---------------------------------------------------------------- Zuneigung

func bond(peer: int, id: String, reason: String) -> void:
	if peer==multiplayer.get_unique_id():
		gain(id,reason)
	elif peer in multiplayer.get_peers():
		gain.rpc_id(peer,id,reason)


@rpc("authority","call_remote","reliable")
func gain(id: String, reason: String) -> void:
	var book := bonds()
	if not book or not book.GAIN.has(reason) or person(id).is_empty():
		return
	add_points(id,int(book.GAIN[reason]))


func add_points(id: String, amount: int) -> void:
	var book := bonds()
	for step in book.add(id,amount):
		_notice("♥ %s: Stufe %d – %s." % [person(id).name,step,book.STAGES[step]])
	check_gift(id)
	var cast := _cast()
	if cast and cast.dialog and cast.dialog.visible:
		cast._refresh()
	if world.phone and world.phone.visible:
		world.phone.refresh_people()


## Volle Zuneigung: Die Figur hat jetzt eine persönliche Bitte (Beziehungsquest).
func check_gift(id: String) -> void:
	if wants_bond(id) and not _asked.has(id):
		_asked[id] = true
		_notice("♥ %s hat eine persönliche Bitte an dich (Beziehungsquest)." % person(id).name)
		_ping()
		if offers.has(id):
			request(&"open",id)


var _asked := {}


func wants_bond(id: String) -> bool:
	var book := bonds()
	return book!=null and Gifts.GIFTS.has(id) and book.level(id)>=1 and not book.gifted.has(id)


## Was der eigene Spieler bei dieser Figur noch vor sich hat: 1 Beziehungsquest, 2 Nebenquest.
func _open_stories(id: String) -> int:
	var book := bonds()
	return int(wants_bond(id)) | int(Stories.SIDE.has(id) and book!=null and not book.stories.has(id))<<1


## Belohnung der Beziehungsquest: das Geschenk, das nur diese Figur hat.
@rpc("authority","call_remote","reliable")
func _story_done(id: String, kind: String) -> void:
	var book := bonds()
	if not book:
		return
	if kind=="side":
		book.stories[id] = true
		book.save()
		return
	if not Gifts.GIFTS.has(id) or book.level(id)<1 or book.gifted.has(id):
		return
	var player := _me()
	if not player:
		return
	var item: StringName = Gifts.GIFTS[id]
	book.gifted[id] = true
	book.save()
	if player.gear.receive_stack(item,1,{})==0:
		# Kein Platz: vor die Füße.
		if multiplayer.is_server():
			_drop_gift(player.get_multiplayer_authority(),item)
		else:
			_request_gift.rpc_id(1,item)
	_notice("🎁 Geschenk von %s: %s" % [person(id).name,Outfits.item(item).name])
	_ping()


@rpc("any_peer","call_remote","reliable")
func _request_gift(item: StringName) -> void:
	if multiplayer.is_server() and item in Gifts.GIFTS.values():
		_drop_gift(multiplayer.get_remote_sender_id(),item)


func _drop_gift(peer: int, item: StringName) -> void:
	var player := world.players.get_node_or_null(str(peer)) as Node3D
	if player:
		world.field_site.spawn_collectible(item,1,{},player.global_position-player.global_basis.z*0.8)


func _notice(text: String) -> void:
	var player := _me()
	if player:
		player.gear.notice(text)


# ---------------------------------------------------------------- Aufträge holen, annehmen, abgeben

## Braucht der Spieler hier noch ein Fragezeichen?
func has_offer(id: String) -> bool:
	return not active.has(id) and active.size()<MAX_ACTIVE


func request(action: StringName, id: String, index := -1) -> void:
	if action==&"open":
		index = _open_stories(id)
	if multiplayer.is_server():
		_handle(multiplayer.get_unique_id(),action,id,index)
	else:
		_request.rpc_id(1,action,id,index)


@rpc("any_peer","call_remote","reliable")
func _request(action: StringName, id: String, index: int) -> void:
	if multiplayer.is_server():
		_handle(multiplayer.get_remote_sender_id(),action,id,index)


func _handle(peer: int, action: StringName, id: String, index: int) -> void:
	var player := world.players.get_node_or_null(str(peer)) as CharacterBody3D
	if not player or person(id).is_empty():
		return
	match action:
		&"open":
			if active.has(id) or offers.has(id) and not offers[id].is_empty() and int(offers[id][0].get("open",0))==index:
				_publish()
				return
			offers[id] = roll(id,index)
		&"accept":
			var list: Array = offers.get(id,[])
			if active.has(id) or index<0 or index>=list.size():
				return
			if active.size()>=MAX_ACTIVE:
				_tell(peer,"Mehr als drei Aufträge auf einmal schafft ihr nicht.")
				return
			var quest: Dictionary = list[index].duplicate(true)
			active[id] = quest
			if quest.type=="story":
				_begin_step(id,quest)
			offers.erase(id)
			bond(peer,id,"accept")
			_announce("%s von %s: %s" % [Stories.CLASSES[class_of(quest)][0],person(id).name,quest.title],id)
		&"found":
			if active.has(id) and findable(player)==id:
				_next_step(id,active[id])
		&"cancel":
			if not active.has(id):
				return
			_end(id)
			_announce("Auftrag abgebrochen.")
		&"turn_in":
			if not active.has(id) or not active[id].ready:
				return
			var quest: Dictionary = active[id]
			for member in _crew():
				world.market.reward(member,int(quest.reward),int(quest.xp),"%s erledigt" % Stories.CLASSES[class_of(quest)][0])
				bond(member,id,"done")
				if quest.type=="story":
					if member==multiplayer.get_unique_id():
						_story_done(id,class_of(quest))
					else:
						_story_done.rpc_id(member,id,class_of(quest))
			world.world_xp.gain(Stories.WORLD[class_of(quest)],Stories.CLASSES[class_of(quest)][0])
			_end(id)
		_:
			return
	_publish()


func _crew() -> Array[int]:
	var crew: Array[int] = [multiplayer.get_unique_id()]
	for peer in multiplayer.get_peers():
		crew.append(peer)
	return crew


static func class_of(quest: Dictionary) -> String:
	return str(quest.get("class","hustle"))


func _end(id: String) -> void:
	_clear_step(active.get(id,{}))
	for record in world.extras.live():
		if record.data.get("giver","")==id and record.actor.health>0:
			world.extras.remove(record.id)
	active.erase(id)
	offers.erase(id)


## Zwei Nebenjobs (ein Haus und ein Ziel), davor offene Beziehungs- und Nebenquests. open: siehe _open_stories.
func roll(id: String, open := 0) -> Array:
	var result := []
	if open&1:
		result.append(Stories.roll_bond(id,person(id).name))
	if open&2:
		result.append(Stories.roll_side(id))
	var house := _steal(id)
	if not house.is_empty():
		result.append(house)
	var hit := _hit(id)
	if not hit.is_empty():
		result.append(hit)
	for quest in result:
		quest.open = open
	return result


func _pool() -> Array:
	var taken := {}
	for list in offers.values()+[active.values()]:
		for quest in list:
			taken[quest.id] = true
	return world.city.residences.filter(func(home): return is_instance_valid(home) and not home.get_meta("underground_bar",false) and not home.player_owned_layout \
		and str(home.get_meta("kind","")) in HOMES and home.uses_generated_rooms() and not taken.has(str(home.name)) and not world.property_owners.has(str(home.name)))


func _specialty(id: String) -> String:
	var cast := _cast()
	return str(cast.characters[id].SPECIALTY) if cast and cast.characters.has(id) else ""


func _steal(id: String) -> Dictionary:
	var pool := _pool()
	var special := _specialty(id)
	var fits := pool.filter(func(home): return str(home.get_meta("kind",""))=="villa" if special=="villa" else float(home.profile.get("difficulty",0.0))>=6.8 if special=="hard" else true)
	if fits.is_empty():
		fits = pool
	if special=="near" and world.bar.building:
		var origin: Vector3 = world.bar.building.global_position
		fits.sort_custom(func(a,b): return a.global_position.distance_squared_to(origin)<b.global_position.distance_squared_to(origin))
		fits = fits.slice(0,10)
	if fits.is_empty():
		return {}
	var home: Node3D = fits.pick_random()
	var kind := str(home.get_meta("kind","house"))
	var stars := clampi(1+int(float(home.profile.get("difficulty",3.0))/3.4),1,3)
	# Immer das halbe Haus.
	var share := 50
	var reward := (320+stars*340+(300 if kind=="villa" else 0))*(0.40+share/100.0*1.15)
	reward *= {"villa":1.3,"near":0.8,"hard":1.3,"cheap":0.75,"safe":1.2}.get(special,1.0)
	var names: Array[String] = []
	var items: Array = Property.POOLS["villa" if kind=="villa" else "house"].duplicate()
	items.shuffle()
	for item in items:
		if Valuables.ITEMS.has(item) and names.size()<2 and item not in [&"bandage",&"first_aid"]:
			names.append(str(Valuables.ITEMS[item][0]))
	return {"type":"steal","giver":id,"id":str(home.name),"title":"%s: halb ausräumen" % home.profile.get("title","Haus"),
		"text":"Raub die Hälfte des Hauses aus, was genau, ist egal. Mögliche Beute: %s" % " · ".join(names),
		"stars":stars,"share":share,"progress":0,"ready":false,"reward":int(round(reward/10.0))*10,"xp":roundi(15+stars*12+share*0.25),"x":home.global_position.x,"z":home.global_position.z}


func _hit(id: String) -> Dictionary:
	var pool := _pool().filter(func(home): return is_instance_valid(home.front_door))
	if pool.is_empty():
		return {}
	# Meistens sitzt das Ziel in seiner Wohnung, selten steht es draußen herum.
	var blocks: Array = pool+world.city.buildings.filter(func(site): return site.get_meta("kind","")=="apartment" and not site.get_meta("underground_bar",false) and not world.property_owners.has(str(site.name)))
	var home: Node3D = blocks.pick_random()
	var inside: bool = randf()<0.90 and home.uses_generated_rooms()
	var level := randi()%mini(3,maxi(1,home.storeys+1)) if inside else -1
	var seed_value := randi()
	var stars := randi_range(1,3)
	var who: String = Property.make(seed_value,"house").owner
	var trade: String = TRADES.pick_random()
	var at: Vector3 = home.front_door.to_global(Vector3(0,0,5.5))
	return {"type":"hit","giver":id,"id":str(home.name),"title":"Ziel: %s" % who,"who":who,"trade":trade,"seed":seed_value,
		"text":"%s, %s. Hält sich %s %s auf%s. Lass dich nicht mit Stern erwischen, sonst rennt das Ziel zur Polizei und wird weggefahren." % [who,trade,"vor dem" if level<0 else ["im Erdgeschoss:","im 1. Stock:","im 2. Stock:"][level],home.profile.get("title","Haus"),["",", ein Leibwächter ist dabei",", zwei Leibwächter sind dabei"][stars-1]],
		"floor":level,"stars":stars,"stage":"waiting","ready":false,"reward":700+stars*650+randi_range(0,20)*10,"xp":35+stars*25,"x":at.x,"z":at.z}


func state_text(quest: Dictionary) -> String:
	if quest.ready:
		return "Erledigt! Belohnung abholen."
	if quest.type=="story":
		return "%d/%d · %s" % [int(quest.step)+1,quest.steps.size(),quest.steps[quest.step][2]]
	if quest.type=="steal":
		return "%d %% von %d %% ausgeräumt" % [quest.progress,quest.share]
	return {"waiting":"Ziel noch nicht gesehen","seen":"Ziel gesichtet und markiert"}.get(quest.stage,"")


## Wegpunkt mit gelber Spur.
func track(id: String) -> void:
	if not active.has(id):
		return
	tracked = id
	_led = []
	_lead()


## Wohin die Spur zuletzt zeigte: [Auftrag, Ziel, fertig]
var _led := []


func goal_of(id: String) -> Vector2:
	var quest: Dictionary = active.get(id,{})
	return Vector2.INF if quest.is_empty() else whereabouts(id) if quest.ready else Vector2(quest.x,quest.z)


## Neuer Schritt, Ziel weitergezogen oder Auftrag fertig: Die Spur zieht mit, zum Schluss zurück zum Auftraggeber.
func _lead() -> void:
	if tracked=="" and world.in_game:
		# Nichts verfolgt, aber gerade etwas fertig geworden: dann dorthin.
		for id: String in active:
			if active[id].ready and not world.waypoints.marker.is_finite() and not _told.has(id):
				tracked = id
	for id: String in _told.keys():
		if not active.has(id):
			_told.erase(id)
	if not active.has(tracked):
		_led = []
		return
	var ready: bool = active[tracked].ready
	if ready:
		_told[tracked] = true
	var goal := goal_of(tracked)
	if not goal.is_finite() or not _led.is_empty() and _led[0]==tracked and _led[2]==ready and goal.distance_to(_led[1])<(6.0 if ready else 12.0):
		return
	_led = [tracked,goal,ready]
	world.waypoints.place(goal,true)


## Fertige Aufträge, zu denen die Spur schon einmal geführt hat.
var _told := {}


func _announce(text: String, follow := "") -> void:
	_heard(text,follow)
	if not multiplayer.get_peers().is_empty():
		_heard.rpc(text,follow)


@rpc("authority","call_remote","reliable")
func _heard(text: String, follow: String) -> void:
	if not text.is_empty():
		_notice(text)
	if not follow.is_empty():
		tracked = follow
		(func(): track(follow)).call_deferred()


func _tell(peer: int, text: String) -> void:
	world.market._workshop_feedback(peer,text)


func _publish() -> void:
	_receive(offers,active)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(offers,active)


func sync_peer(peer: int) -> void:
	_receive.rpc_id(peer,offers,active)


@rpc("authority","call_remote","reliable")
func _receive(next_offers: Dictionary, next_active: Dictionary) -> void:
	var before := active
	offers = next_offers.duplicate(true)
	active = next_active.duplicate(true)
	if tracked!="" and not active.has(tracked):
		tracked = ""
		if world.waypoints.quest:
			world.waypoints.clear()
	for id in active:
		if id==tracked and not before.has(id):
			track(id)
	_lead()
	_show_finds()
	if world.phone and world.phone.visible:
		world.phone.refresh_people()
	var cast := _cast()
	if cast and cast.dialog and cast.dialog.visible:
		cast._refresh()


# ---------------------------------------------------------------- Fortschritt (Host)

func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick>0.0 or not world.in_game:
		return
	_tick = 0.5
	_lead()
	if not multiplayer.is_server():
		return
	var changed := false
	for id: String in active.keys():
		var quest: Dictionary = active[id]
		if quest.ready:
			continue
		if quest.type=="steal":
			changed = _watch_house(id,quest) or changed
		elif quest.type=="story":
			changed = _watch_story(id,quest) or changed
		else:
			changed = _watch_target(id,quest) or changed
	if changed:
		_publish()


func _watch_house(id: String, quest: Dictionary) -> bool:
	var home := world.city.get_node_or_null(NodePath(quest.id)) as Node3D
	if not home or not world.extras.nearest_player(home.global_position,75.0):
		return false
	var list: Dictionary = world.crime.loot_manifest(home)
	if list.next<=home.storeys:
		return false
	var part: float = world.crime.raid_details(home).progress
	var now := 100 if list.items.is_empty() else roundi(maxf(0.0,part)*100.0)
	if now<=int(quest.progress):
		return false
	quest.progress = now
	if now>=int(quest.share):
		quest.ready = true
		_announce("Genug Beute! %s wartet auf dich. Abgeben geht auch per Handy." % person(id).name)
	else:
		_announce("%d %% von %d %% ausgeräumt" % [now,quest.share])
	return true


# --- Neben- und Beziehungsquests: Schritt für Schritt ---

## Ort und Beteiligte des laufenden Schritts festlegen.
func _begin_step(id: String, quest: Dictionary) -> void:
	var from := Vector3(quest.x,0,quest.z)
	if int(quest.step)==0 or quest.x==0.0:
		var home := whereabouts(id)
		var near: Node3D = world.players.get_child(0)
		from = Vector3(home.x,0,home.y) if home.is_finite() else near.global_position
	if world.alleys._grid.is_empty():
		world.alleys._index()
	var kind: String = quest.steps[quest.step][0]
	var spot := []
	# Ein Schläger steht dort, wo der nächste Schritt spielt; sonst ein paar Gassen weiter.
	for reach: float in [150.0,260.0,420.0,900.0]:
		spot = world.events._place(from,35.0 if int(quest.step)>0 else 60.0,reach,3.0)
		if not spot.is_empty():
			break
	if spot.is_empty():
		spot = world.city.infill.spots.pick_random()
	quest.spot = spot
	quest.x = float(spot[0])+sin(float(spot[2]))*1.2
	quest.z = float(spot[1])+cos(float(spot[2]))*1.2
	quest.stage = "there"
	quest.erase("scene")
	quest.erase("since")
	quest.kind = kind


func _clear_step(quest: Dictionary) -> void:
	if quest.has("scene"):
		var scene: Dictionary = world.alleys.scenes.get(quest.scene,{})
		if not scene.is_empty():
			scene.held = false
			for one in scene.ids:
				var record: Dictionary = world.extras.all.get(one,{})
				if not record.is_empty():
					record.data.erase("quest")
					record.data.phase = "gone"
	quest.erase("scene")


func _watch_story(id: String, quest: Dictionary) -> bool:
	if quest.stage=="way":
		_begin_step(id,quest)
		if tracked==id or tracked=="":
			_heard("",id)
		return true
	var step: Array = quest.steps[quest.step]
	var at := Vector3(quest.x,0,quest.z)
	var close: CharacterBody3D = world.extras.nearest_player(at,80.0)
	if not close:
		return false
	var gap := Vector2(close.global_position.x-at.x,close.global_position.z-at.z).length()
	match step[0]:
		"go":
			if gap<4.5 and close.car_pose<0.03:
				return _next_step(id,quest)
		"meet","fight":
			if not quest.has("scene"):
				quest.scene = world.alleys.stage("st_"+str(step[1]) if step[0]=="meet" else "ev_schlaeger",quest.spot,true)
				var ids: Array = world.alleys.scenes[quest.scene].ids
				if step[0]=="fight":
					while ids.size()>int(step[1]):
						world.extras.remove(ids.pop_back())
					for one in ids:
						world.extras.all[one].data.quest = id
				return false
			var crew: Array = world.alleys.scenes.get(quest.scene,{"ids":[]}).ids.map(func(one): return world.extras.all.get(one,{})).filter(func(record): return not record.is_empty() and is_instance_valid(record.actor) and record.actor.health>0 and record.actor.ko==0)
			if step[0]=="fight":
				if crew.is_empty():
					return _next_step(id,quest)
				if not quest.get("angry",false) and gap<9.0:
					quest.angry = true
					world.extras.say(crew[0],crew[0].data.role.says.los[0],3.5)
			elif crew.is_empty():
				# Der Gesprächspartner ist weg oder tot: Der Hinweis lag in seiner Tasche.
				return _next_step(id,quest)
			elif gap<3.6:
				if not quest.has("since"):
					quest.since = world.clock.seconds()
					var line: String = world.alleys.talk["st_"+str(step[1])].talk[0][0][1]
					world.extras.say(crew[0],line,2.0+line.length()*0.065)
					crew[0].data.watch = close.global_position
					crew[0].data.watch_until = world.clock.seconds()+8.0
				elif world.clock.seconds()-float(quest.since)>2.2+step[2].length()*0.03:
					return _next_step(id,quest)
	return false


func _next_step(id: String, quest: Dictionary) -> bool:
	_clear_step(quest)
	quest.erase("angry")
	quest.step += 1
	if int(quest.step)>=quest.steps.size():
		quest.step = quest.steps.size()-1
		quest.ready = true
		quest.kind = ""
		_announce("Geschafft! %s wartet auf dich." % person(id).name)
	else:
		_begin_step(id,quest)
		_announce(str(quest.steps[quest.step][2]),id if tracked==id else "")
	return true


## Schläger aus einem Quest-Schritt: gehen auf den nächsten Spieler los (county_alleys.gd fragt).
func fight(record: Dictionary, delta: float) -> bool:
	var quest: Dictionary = active.get(str(record.data.get("quest","")),{})
	if quest.is_empty():
		return false
	var actor: Node3D = record.actor
	var foe: CharacterBody3D = world.extras.nearest_player(actor.global_position,20.0)
	if not quest.get("angry",false) or not foe or foe.car_pose>0.03:
		actor.response_look = foe.global_position if foe else Vector3.INF
		world.extras.stand(record,delta,"Lauert")
		return true
	var foot: Vector3 = foe.global_position-Vector3.UP*0.85
	actor.response_look = foe.global_position
	record.data.next = record.data.get("next",0.0)
	if actor.global_position.distance_to(foot)<1.45:
		world.characters._hit(record,foe,7,1.3)
		world.extras.stand(record,delta,"Kämpft")
	else:
		world.extras.go(record,delta,foot,3.9+0.25*int(record.data.index),"Kämpft")
	return true


## Liegt hier etwas für einen Auftrag? Nummer des Auftraggebers oder "".
func findable(player: CharacterBody3D) -> String:
	for id: String in active:
		var quest: Dictionary = active[id]
		if not quest.ready and quest.get("kind","")=="find" and Vector2(player.global_position.x-quest.x,player.global_position.z-quest.z).length()<2.6 and absf(player.global_position.y)<4.0:
			return id
	return ""


func take_find(player: CharacterBody3D) -> void:
	var id := findable(player)
	if id!="":
		request(&"found",id)


## Leuchtendes Päckchen am Fundort, auf jedem Rechner.
var _finds := {}


func _show_finds() -> void:
	for id in _finds.keys():
		if not active.has(id) or active[id].get("kind","")!="find" or active[id].ready:
			_finds[id].queue_free()
			_finds.erase(id)
	for id: String in active:
		var quest: Dictionary = active[id]
		if quest.ready or quest.get("kind","")!="find" or _finds.has(id):
			continue
		const Props := preload("res://prop_mesh.gd")
		var pack := Node3D.new()
		add_child(pack)
		pack.global_position = world.population._ground(Vector2(quest.x,quest.z))
		var paper := Props.material("#c79a5a")
		Props.box(pack,Vector3(0.42,0.28,0.32),Vector3(0,0.14,0),paper)
		Props.box(pack,Vector3(0.44,0.05,0.06),Vector3(0,0.16,0),Props.material("#a33a32"))
		Props.box(pack,Vector3(0.06,0.29,0.34),Vector3(0,0.145,0),Props.material("#a33a32"))
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(Stories.CLASSES[class_of(quest)][1],0.22)
		var beam := Props.box(pack,Vector3(0.16,3.4,0.16),Vector3(0,1.9,0),glow)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_finds[id] = pack


func _targets(id: String) -> Array:
	return world.extras.of(&"target").filter(func(record): return record.data.get("giver","")==id)


func _watch_target(id: String, quest: Dictionary) -> bool:
	var at := Vector3(quest.x,0,quest.z)
	var ground: Vector3 = world.population._ground(Vector2(quest.x,quest.z))
	at.y = ground.y
	var found := _targets(id)
	if found.is_empty():
		if world.extras.nearest_player(at,SHOWS):
			_place_target(id,quest,at)
		return false
	var record: Dictionary = found[0]
	var actor: Node3D = record.actor
	if actor.health<=0:
		return false
	if quest.stage=="waiting":
		if not world.extras.nearest_player(actor.global_position,SHOWS+45.0):
			if record.data.phase=="calm":
				_clear_target(id)
			return false
		for player in world.players.get_children():
			if player.health>0 and player.global_position.distance_to(actor.global_position)<60.0 and _looks_at(player,actor):
				quest.stage = "seen"
				world.extras.mark(record.id,TARGET)
				_announce("Ziel gesichtet: %s" % quest.who)
				return true
	# Der Kartenpunkt folgt dem Ziel, sobald es einmal gesehen wurde.
	elif Vector2(quest.x,quest.z).distance_to(_flat(actor.global_position))>6.0:
		quest.x = actor.global_position.x
		quest.z = actor.global_position.z
		return true
	return false


func _looks_at(player: CharacterBody3D, actor: Node3D) -> bool:
	var eye := player.global_position+Vector3.UP*0.6
	var to := actor.global_position+Vector3.UP*1.3
	var way: Vector3 = player.gaze() if player.is_multiplayer_authority() else -player.global_basis.z
	if way.dot(eye.direction_to(to))<0.55:
		return false
	var ignored: Array[RID] = [player.get_rid(),actor.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,to,1,ignored)).is_empty()


func _place_target(id: String, quest: Dictionary, at: Vector3) -> void:
	var look := {"name":quest.who,"title":quest.trade,"seed":int(quest.seed),"health":120,"reach":34.0,
		"outfit":{&"shirt":[&"navy_suit",&"white_suit",&"red_suit",&"leather_jacket"][int(quest.seed)%4],&"headwear":[&"",&"fedora",&""][int(quest.seed)%3]}}
	var home := world.city.get_node_or_null(NodePath(quest.id)) as Node3D if int(quest.get("floor",-1))>=0 else null
	if home:
		at = world.security._staff_spot(home,int(quest.floor),int(quest.seed)%97,0)
	if home:
		# Zimmer jetzt bauen, damit der Platz zwischen den Möbeln stimmt.
		if int(quest.floor)==0:
			home.ensure_ground_room()
		else:
			home._load_upper_room(int(quest.floor)-1)
	at = world.extras.fit(at,home)
	look.meta = {"quest_target":true}
	var record: Dictionary = world.extras.spawn(&"target",at,randf()*TAU,look,{"giver":id,"home":at,"phase":"calm","pause":0.0,"goal":at,"site":home,"floor":int(quest.get("floor",-1))})
	for i in int(quest.stars)-1:
		var side := Vector3(1.4 if i==0 else -1.4,0,0.8)
		world.extras.spawn(&"target_guard",world.extras.fit(at+side*0.7 if home else world.population._ground(_flat(at+side)),home),0.0,{"title":"Leibwächter","seed":int(quest.seed)+91+i,"sidearm":&"heavy_pistol","health":150,
			"outfit":{&"shirt":&"navy_suit",&"eyewear":&"sunglasses",&"pants":&"suit_pants"},"meta":{"stash_guard":true,"quest_target":true}},{"giver":id,"boss":record.id,"side":side})


func _clear_target(id: String) -> void:
	for record in world.extras.live():
		if record.data.get("giver","")==id:
			world.extras.remove(record.id)


func _target_dead(record: Dictionary, _killer: int) -> void:
	var id: String = record.data.get("giver","")
	if not active.has(id) or active[id].ready:
		return
	active[id].ready = true
	active[id].stage = "done"
	_announce("%s ist erledigt. Hol dir dein Geld bei %s." % [active[id].who,person(id).name])
	_publish()


func _fail(id: String, text: String) -> void:
	_clear_target(id)
	active.erase(id)
	offers.erase(id)
	_announce(text)
	_publish()


# ---------------------------------------------------------------- Verhalten des Ziels (Host)

func _hunter(actor: Node3D, reach: float) -> CharacterBody3D:
	var best: CharacterBody3D = null
	for player in world.players.get_children():
		var gap: float = player.global_position.distance_to(actor.global_position)
		if player.health>0 and gap<reach and world.crime.wanted(player.get_multiplayer_authority())>0:
			reach = gap
			best = player
	return best


func _think_target(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var hunter := _hunter(actor,150.0)
	if data.phase=="calm":
		if hunter:
			data.phase = "flee"
			data.since = now
			world.extras.say(record,["Polizei! HILFE!","Der will mich umbringen!","Hierher! Schnell!"].pick_random())
			_announce("Das Ziel rennt zur Polizei!")
			var quest: Dictionary = active.get(data.giver,{})
			if quest.get("stage","")=="waiting":
				quest.stage = "seen"
				world.extras.mark(record.id,TARGET)
				_publish()
		elif actor.panic_until>=0.0 and world.population.flee_gunshot(actor,delta):
			record.label = "Flieht"
			return
		else:
			_stroll(record,delta,now)
			return
	if data.phase=="flee":
		var unit := _rescue(actor.global_position)
		if unit.is_empty():
			var danger: Node3D = hunter if hunter else world.extras.nearest_player(actor.global_position)
			if not hunter and now-float(data.since)>25.0:
				data.phase = "calm"
				data.home = actor.global_position
			world.extras.run_from(record,delta,danger.global_position if danger else actor.global_position,5.4,"Flieht")
			return
		# Kommt er fünf Sekunden nicht vom Fleck (Möbel im Weg), steht er als Nächstes vor der Haustür.
		if not data.has("mark") or actor.global_position.distance_to(data.mark)>1.2:
			data.mark = actor.global_position
			data.mark_at = now
		elif now-float(data.mark_at)>5.0:
			var inside: Node3D = world.population._pursuit_building(actor.global_position)
			if inside and is_instance_valid(inside.get("front_door")) and inside.pursuit_contains(actor.global_position):
				actor.global_position = world.population._ground(_flat(inside.front_door.to_global(Vector3(0,0,2.4))))
			actor.navigation.clear()
			data.erase("mark")
		# Oder er pendelt vor einem Hindernis hin und her: nach zehn Sekunden im Haus ebenso.
		var house: Node3D = world.population._pursuit_building(actor.global_position)
		if house and house.pursuit_contains(actor.global_position):
			if data.get("house")!=house:
				data.house = house
				data.house_at = now
			elif now-float(data.house_at)>10.0 and is_instance_valid(house.get("front_door")):
				actor.global_position = world.population._ground(_flat(house.front_door.to_global(Vector3(0,0,2.4))))
				actor.navigation.clear()
				data.erase("house")
		# Zum nächsten Beamten oder zum Wagen, je nachdem, was näher ist.
		var car: Node3D = unit.car
		var door: Vector3 = world.population._response_door(car,2)
		var near: Vector3 = door
		for officer in unit.crew:
			if is_instance_valid(officer) and officer.health>0 and not is_instance_valid(officer.seated_car) and officer.global_position.distance_to(actor.global_position)<near.distance_to(actor.global_position):
				near = officer.global_position
		if actor.global_position.distance_to(near)<4.5 or data.get("guarded",false):
			if not data.get("guarded",false):
				data.guarded = true
				world.extras.say(record,"Bringt mich hier weg!")
			if absf(car.speed)<2.0:
				if world.extras.go(record,delta,door,5.0,"Flieht zum Streifenwagen") or actor.global_position.distance_to(door)<1.7:
					_board(record,unit)
				return
			near = door
		world.extras.go(record,delta,near,5.6,"Flieht zur Polizei")
		return
	if data.phase=="driven":
		var unit: Dictionary = data.unit
		var car: Node3D = unit.car if is_instance_valid(unit.car) else null
		var crew: bool = unit.crew.any(func(officer): return is_instance_valid(officer) and officer.health>0)
		if not car or car.wrecked or not crew or not unit in world.population._dispatches:
			_get_out(record,car)
			return
		var stuck := false
		if not data.has("wheel") or car.global_position.distance_to(data.wheel)>4.0:
			data.wheel = car.global_position
			data.wheel_at = now
			data.jams = 0
		elif now-float(data.wheel_at)>8.0:
			# Steckt fest: anderes Ziel suchen, beim dritten Mal übernimmt ein anderer Wagen.
			data.wheel_at = now
			data.jams = int(data.get("jams",0))+1
			stuck = true
			if int(data.jams)>=3 and not world.extras.nearest_player(car.global_position,25.0):
				var giver: String = data.giver
				world.population._dismiss(unit)
				_fail(giver,"Die Polizei hat das Ziel in Sicherheit gebracht. Auftrag gescheitert.")
				return
		if stuck or car.global_position.distance_to(unit.get("fleeing",car.global_position))<30.0 and world.clock.seconds()>float(data.get("onward",0.0)):
			# Angekommen, aber noch nicht weit genug weg: weiter zum nächsten Ziel.
			data.onward = world.clock.seconds()+4.0
			var onward := _way_out(car.global_position)
			world.population._send_medics_off(unit.serial,onward)
			if not multiplayer.get_peers().is_empty():
				world.population._send_medics_off.rpc(unit.serial,onward)
		if not world.extras.nearest_player(car.global_position,ESCAPED):
			var id: String = data.giver
			world.population._dismiss(unit)
			_fail(id,"Die Polizei hat das Ziel in Sicherheit gebracht. Auftrag gescheitert.")


func _stroll(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	if now<float(data.pause):
		world.extras.stand(record,delta,"Telefoniert" if int(data.pause)%2==0 else record.look.title)
		return
	if world.extras.go(record,delta,data.goal,1.25,"Spaziert"):
		data.pause = now+randf_range(3.0,9.0)
		if is_instance_valid(data.get("site")):
			data.goal = world.security._staff_spot(data.site,int(data.floor),randi()%97,0)
			return
		var spot: Vector2 = _flat(data.home)+Vector2.from_angle(randf()*TAU)*randf_range(1.5,6.0)
		data.goal = world.population._ground(spot)


## Nächste Streife, die ihn mitnehmen kann.
func _rescue(at: Vector3) -> Dictionary:
	var best := {}
	var gap := 170.0
	for unit in world.population._dispatches:
		if not unit.role in ["police","patrol_police","swat","fbi"] or not is_instance_valid(unit.car) or unit.car.wrecked or unit.car.player_owned or unit.has("fleeing") \
			or not unit.crew.any(func(officer): return is_instance_valid(officer) and officer.health>0):
			continue
		var there: float = unit.car.global_position.distance_to(at)
		if there<gap:
			gap = there
			best = unit
	return best


## Straße weit weg von allen Spielern.
func _way_out(at: Vector3) -> Vector3:
	var best := at
	var rating := -INF
	for i in 14:
		var edge: Dictionary = world.population.roads.travel.start_edge(_flat(at)+Vector2.from_angle(TAU*i/14.0)*330.0)
		if edge.is_empty():
			continue
		var spot: Vector2 = edge.at
		var value := spot.distance_to(_flat(at))*0.4
		var near := INF
		for player in world.players.get_children():
			near = minf(near,spot.distance_to(_flat(player.global_position)))
		value += minf(near,600.0)
		if value>rating:
			rating = value
			best = world.population._ground(spot)
	return best


## Auf die Rückbank, dann fährt die Streife weg.
func _board(record: Dictionary, unit: Dictionary) -> void:
	record.data.phase = "driven"
	record.data.unit = unit
	var away := _way_out(unit.car.global_position)
	_ride(record.id,unit.serial,true)
	world.population._send_medics_off(unit.serial,away)
	if not multiplayer.get_peers().is_empty():
		_ride.rpc(record.id,unit.serial,true)
		world.population._send_medics_off.rpc(unit.serial,away)
	_announce("Das Ziel sitzt im Streifenwagen! Halt ihn auf!")


func _get_out(record: Dictionary, car: Node3D) -> void:
	record.data.phase = "flee"
	record.data.since = world.clock.seconds()
	record.data.erase("guarded")
	record.data.erase("unit")
	var at: Vector3 = world.population._response_door(car,2) if car else record.actor.global_position
	_leave_car(record.id,at)
	if not multiplayer.get_peers().is_empty():
		_leave_car.rpc(record.id,at)


@rpc("authority","call_remote","reliable")
func _ride(id: int, serial: int, _inside: bool) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	for unit in world.population._dispatches:
		if unit.serial==serial and not record.is_empty():
			record.actor.occupy_vehicle(true,unit.car,2)
			# Dieser Wagen jagt niemanden mehr, er fährt nur noch weg.
			unit.peer = 0
			unit.chasing = false
			unit.erase("searching")


@rpc("authority","call_remote","reliable")
func _leave_car(id: int, at: Vector3) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	if not record.is_empty():
		record.actor.occupy_vehicle(false)
		record.actor.global_position = at
		record.actor.navigation.clear()
		record.to = at


func _think_guard(record: Dictionary, delta: float) -> void:
	var actor: Node3D = record.actor
	var boss: Dictionary = world.extras.all.get(record.data.boss,{})
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,26.0)
	if close and actor.defense_peer==0:
		var peer := close.get_multiplayer_authority()
		var threat: bool = close.gear.equipped if close.is_multiplayer_authority() else (close._remote_kit&1)!=0
		var scared: bool = boss.is_empty() or boss.actor.health<=0 or boss.data.phase!="calm" or boss.actor.health<120 or actor.health<150
		if world.extras.sees(actor,close,26.0,scared) and (scared or threat and close.global_position.distance_to(actor.global_position)<14.0):
			world.extras.attack(actor,peer,16.0)
			world.extras.say(record,["Waffe runter!","Hinter mich, Boss!","Kontakt!"].pick_random(),2.2)
	if world.population.react_with_sidearm(actor,delta):
		record.label = "Beschützt"
		return
	if boss.is_empty() or boss.actor.health<=0 or is_instance_valid(boss.actor.seated_car):
		world.extras.stand(record,delta,"Leibwächter")
		return
	var post: Vector3 = boss.actor.global_position+boss.actor.global_basis*record.data.side
	if actor.global_position.distance_to(post)>1.6:
		world.extras.go(record,delta,post,5.2 if boss.data.phase!="calm" else 1.7,"Leibwächter")
	else:
		world.extras.stand(record,delta,"Leibwächter")
