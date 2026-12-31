extends Node3D
## Angeheuerte Leute im eigenen Haus oder auf dem eigenen Grundstück: Wachen, Leibwächter, Handwerker, Söldner, Roboter
## und eingezogene Auftraggeber. Der Stand hängt als „staff“ am Haus (coop.gd, property_owners) und steht damit in jedem
## Spielstand. Der Host stellt die Figuren über county_extras.gd hin und denkt für sie; Überfälle: home_raids.gd.

const Looks := preload("res://looks.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Merchants := preload("res://merchants.gd")
const Profiles := preload("res://county_profiles.gd")

## price: einmalig, wage: je Spieltag, life: Leben
const ROLES := {
	"guard":{"name":"Wachmann","price":900,"wage":60,"life":140,"text":"Bewacht dein Haus. Läuft die Punkte ab, die du festlegst, und schießt auf Einbrecher."},
	"bodyguard":{"name":"Leibwächter","price":1600,"wage":110,"life":190,"text":"Folgt dir zu Fuß und im Auto und schießt auf jeden, der dich angreift."},
	"worker":{"name":"Handwerker","price":500,"wage":40,"life":100,"text":"Repariert kaputte Sicherheitstechnik. Mit einer Werkbank im Haus stellt er Waren her und bringt dir Geld."},
	"mercenary":{"name":"Söldner","price":3500,"wage":160,"life":200,"text":"Erledigt Aufträge für dich. Das kann schiefgehen. Dazwischen bewacht er das Haus."},
	"robot":{"name":"Roboter","price":6000,"wage":15,"life":200,"text":"Will kein Gehalt, nur Strom. Gas und Nebel stören ihn nicht."},
	"resident":{"name":"Auftraggeber","price":15000,"wage":0,"life":200,"text":"Zieht bei dir ein und vergibt seine Aufträge ab jetzt in deinem Wohnzimmer."},
}
const ROBOTS := {"r_diener":{"price":6000,"life":160,"tint":"#8a1f2a"},"r_wache":{"price":9500,"life":280,"tint":"#d8dcdd"},"r_panzer":{"price":26000,"life":600,"tint":"#c8862a"}}
const MODES := {"patrol":"Läuft seine Runde","stand":"Bleibt am ersten Punkt","follow":"Folgt dir"}
## Aufträge für Söldner: Dauer (s), Grundchance, Lohn von–bis
const HITS := {
	"courier":{"name":"Geldboten überfallen","cost":300,"time":200.0,"odds":0.70,"pay":[1100,2300],"text":"Ein Bote, eine Tasche, eine Seitenstraße."},
	"shark":{"name":"Kredithai einschüchtern","cost":500,"time":260.0,"odds":0.58,"pay":[1900,3600],"text":"Er gibt das Geld zurück. Oder die Zähne."},
	"witness":{"name":"Zeugen verschwinden lassen","cost":900,"time":320.0,"odds":0.48,"pay":[3400,5600],"text":"Polizeischutz, zwei Mann vor der Tür."},
	"boss":{"name":"Bandenboss ausschalten","cost":2500,"time":420.0,"odds":0.22,"pay":[5000,8000],"text":"Klappt es, zerfällt die Bande und ihr Viertel wird frei."},
}
## Schussfolge, Schaden, Reichweite, Trefferchance je Bauart
const GUNS := {&"pistol":[0.95,20,24.0,0.44],&"revolver":[1.35,34,26.0,0.44],&"smg":[0.34,11,20.0,0.34],&"bullpup":[0.42,17,30.0,0.40],&"pump":[1.25,46,13.0,0.52],&"tube":[0.8,40,13.0,0.48],
	&"break":[1.7,60,11.0,0.52],&"carbine":[0.48,21,34.0,0.42],&"rifle":[0.55,26,38.0,0.44],&"lever":[1.2,44,34.0,0.46],&"bolt":[2.1,85,46.0,0.55],&"belt":[0.17,12,32.0,0.26]}
const BARE := [&"minigun",&"crossbow",&"flare_pistol",&"gold_revolvers"]
const MOST := 14
const FOLLOWERS := 3
const NEAR := 95.0
const HOSPITAL := 480.0
const MEN := ["Anton Falk","Bruno Keller","Cem Aydin","Dario Voss","Emil Brandt","Faruk Demir","Gero Lindt","Hauke Petersen","Ivo Novak","Jonas Reuter","Kasimir Wolf","Levin Hartmann","Milan Kovac","Nils Behrens","Oskar Thiel","Pavel Zeman","Rocco Bassi","Sandro Moretti","Timo Kranz","Yusuf Kaya"]
const WOMEN := ["Aylin Yildiz","Britta Sommer","Carla Neumann","Dina Haas","Elif Arslan","Frieda Lang","Greta Vogt","Hanna Busch","Ines Marquardt","Jule Seidel","Katja Roth","Lena Winter","Mira Kovac","Nora Stein","Olga Petrova","Paula Engel","Rosa Bianchi","Selma Koch","Tanja Wolf","Vera Lindner"]

var world: Node3D
## Nummer der Person -> Nummer der Figur (Host)
var actors := {}
## Punkte setzen: {"key","id"}
var marking := {}
var _tick := 0.0
var _signs: Array[Node3D] = []
var _sat := {}
var _day := -1


func setup(host: Node3D) -> void:
	world = host
	name = "HomeStaff"
	world.extras.brains[&"staff"] = _think
	world.extras.deaths[&"staff"] = _fallen


func reset_session() -> void:
	actors.clear()
	_sat.clear()
	_day = -1
	stop_marking()


func of(key: String) -> Array:
	return world.property_owners.get(key,{}).get("staff",[])


func find(key: String, id: int) -> Dictionary:
	for man: Dictionary in of(key):
		if int(man.id)==id:
			return man
	return {}


## Eigene Häuser und Grundstücke dieses Spielers.
func homes(peer: int) -> Array:
	return world.property_owners.keys().filter(func(key): return world.furniture.can_order(peer,key))


func owner_of(key: String) -> CharacterBody3D:
	for player in world.players.get_children():
		if world.furniture.can_order(player.get_multiplayer_authority(),key):
			return player
	return null


func label_of(key: String) -> String:
	var listing: Dictionary = world.city.estate_listings if "estate_listings" in world.city else {}
	return str(world.property_owners.get(key,{}).get("title",listing[key].profile.title if listing.has(key) else key))


static func life_of(man: Dictionary) -> int:
	return int(ROBOTS[man.model].life) if man.role=="robot" else int(ROLES[man.role].life)


static func fights(man: Dictionary) -> bool:
	return man.get("gun",&"")!=&"" and man.role!="resident"


func state_of(man: Dictionary) -> String:
	var now: float = world.clock.seconds()
	if not man.get("hit",{}).is_empty():
		return "Unterwegs: %s · noch %d s" % [HITS[man.hit.kind].name,maxi(0,ceili(float(man.hit.until)-now))]
	if float(man.get("out",0.0))>now:
		return "%s · noch %d s" % ["In der Werkstatt" if man.role=="robot" else "In Haft" if man.get("jail",false) else "Im Krankenhaus",ceili(float(man.out)-now)]
	if man.role=="resident":
		return "Wohnt hier"
	return MODES[man.mode]+(" (%d Punkte)" % man.points.size() if man.mode=="patrol" and not man.points.is_empty() else "")


## Waffen, die Angeheuerte tragen können.
static func guns() -> Array:
	return Catalog.WEAPONS.keys().filter(func(id): return GUNS.has(Catalog.WEAPONS[id][Catalog.STYLE]) and id not in BARE)


# ---------------------------------------------------------------- Anfragen (jeder Rechner -> Host)

func ask(what: String, key: String, id := 0, data := {}) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_unique_id(),what,key,id,data)
	else:
		_request.rpc_id(1,what,key,id,data)


@rpc("any_peer","call_remote","reliable")
func _request(what: String, key: String, id: int, data: Dictionary) -> void:
	if multiplayer.is_server():
		_do(multiplayer.get_remote_sender_id(),what,key,id,data)


func hire_price(role: String, model := "") -> int:
	return int(ROBOTS[model].price) if role=="robot" and ROBOTS.has(model) else resident_price(model) if role=="resident" else int(ROLES[role].price)


func resident_price(who: String) -> int:
	return 15000+absi(hash(who+"miete"))%11*1000


func hit_odds(man: Dictionary, kind: String) -> float:
	var row: Array = GUNS.get(Catalog.weapon(man.get("gun",&"pistol")).style,GUNS[&"pistol"])
	var bite := clampf(float(row[1])/float(row[0])/75.0,0.0,0.16)
	return clampf(float(HITS[kind].odds)+float(man.skill)*0.26+bite-0.05,0.05,0.95)


func _tell(peer: int, text: String) -> void:
	world.traffic_stops._tell(peer,text)


func _do(peer: int, what: String, key: String, id: int, data: Dictionary) -> void:
	if not world.furniture.can_order(peer,key):
		return
	var owner: Dictionary = world.property_owners[key]
	var crew: Array = owner.get("staff",[])
	var man := find(key,id)
	if what=="hire":
		_hire(peer,key,owner,crew,data)
		return
	if man.is_empty():
		return
	var away: bool = not man.get("hit",{}).is_empty() or float(man.get("out",0.0))>world.clock.seconds()
	match what:
		"fire":
			crew.erase(man)
			_drop(man)
		"look":
			var label: Variant = data.get("name")
			if label is String and not label.strip_edges().is_empty():
				man.name = label.strip_edges().left(28)
			if data.get("look") is Dictionary:
				man.look = clean_look(man,data.look)
			if data.get("outfit") is Dictionary and data.get("dyes") is Dictionary:
				man.outfit = _clean_clothes(data.outfit)
				man.dyes = data.dyes.duplicate() if data.dyes.size()<30 else {}
			_drop(man)
		"gun":
			var gun := StringName(str(data.get("gun","")))
			if gun==man.gun or man.role=="resident" or gun not in guns():
				return
			var cost: int = world.market.price(gun)
			if world.furniture.blocked(peer,"ware:"+str(gun))!="" or not world.market.pay(peer,cost):
				_tell(peer,"Dafür reicht es noch nicht.")
				return
			man.gun = gun
			_drop(man)
		"mode":
			var mode := str(data.get("mode",""))
			if not MODES.has(mode) or man.role=="resident" and mode!="stand":
				return
			if mode=="follow" and _followers(peer)>=FOLLOWERS and man.mode!="follow":
				_tell(peer,"Mehr als %d Leute können dir nicht folgen." % FOLLOWERS)
				return
			man.mode = mode
		"point":
			var at: Variant = data.get("at")
			var site := world.city.get_node_or_null(NodePath(key)) as Node3D
			if not at is Vector3 or not at.is_finite() or not site or not site.inside_footprint(at,6.0) or man.points.size()>=12:
				return
			if man.role=="resident" or data.get("only",false):
				man.points = []
			man.points.append(at)
			man.turn = clampf(float(data.get("turn",0.0)),-TAU,TAU)
			if man.mode=="follow":
				man.mode = "patrol"
		"clear":
			man.points = []
		"cops":
			man.cops = not man.get("cops",false)
		"heal":
			var bill := heal_price(man)
			if float(man.get("out",0.0))<=world.clock.seconds() or not world.market.pay(peer,bill):
				return
			man.out = 0.0
			man.jail = false
		"hit":
			var kind := str(data.get("kind",""))
			if man.role!="mercenary" or away or not HITS.has(kind):
				return
			var area := int(data.get("area",-1))
			if kind=="boss" and (area<0 or area>=world.gangs.areas.size() or world.gangs.areas[area].phase!="held"):
				return
			if not world.market.pay(peer,int(HITS[kind].cost)):
				_tell(peer,"Dafür fehlt dir das Geld.")
				return
			man.hit = {"kind":kind,"area":area,"until":world.clock.seconds()+float(HITS[kind].time)*randf_range(0.8,1.2),"peer":peer}
			_drop(man)
	owner.staff = crew
	world.furniture._sync()


func heal_price(man: Dictionary) -> int:
	return roundi(hire_price(man.role,man.get("model",""))*(0.5 if man.get("jail",false) else 0.25)/10.0)*10


func _followers(peer: int) -> int:
	var count := 0
	for key in homes(peer):
		count += of(key).filter(func(man): return man.mode=="follow").size()
	return count


func _hire(peer: int, key: String, owner: Dictionary, crew: Array, data: Dictionary) -> void:
	var role := str(data.get("role",""))
	var model := str(data.get("model",""))
	if not ROLES.has(role) or role=="robot" and not ROBOTS.has(model):
		return
	if crew.size()>=MOST:
		_tell(peer,"Mehr als %d Leute passen hier nicht rein." % MOST)
		return
	if role=="resident":
		if not Merchants.PEOPLE.has(StringName(model)) or data.get("met",false)!=true or lives_at(model)!="":
			return
	if not world.market.pay(peer,hire_price(role,model)):
		_tell(peer,"Dafür fehlt dir das Geld.")
		return
	var woman := randf()<0.4
	var man := {"id":randi()&0x7fffffff,"role":role,"model":model,"name":(WOMEN if woman else MEN).pick_random(),"look":Looks.random(woman),"outfit":{},"dyes":{},
		"gun":&"pistol","mode":"patrol","points":[],"turn":0.0,"skill":snappedf(randf_range(0.25,0.75),0.01),"seed":randi()&0xffff,"out":0.0,"hit":{},"owed":0}
	match role:
		"guard": man.outfit = {&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes"}
		"bodyguard":
			man.outfit = {&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"eyewear":&"sunglasses"}
			man.mode = "follow" if _followers(peer)<FOLLOWERS else "patrol"
		"worker":
			man.gun = &""
		"mercenary":
			man.gun = &"machine_pistol"
			man.skill = snappedf(randf_range(0.4,0.9),0.01)
		"robot":
			man.name = {"r_wache":"Sieglinde","r_panzer":"Ofen","r_diener":"Jeeves 3"}[model]
			man.look = {"merchant":&"mix","cut":2,"sets":[model],"tints":{"skin":"#8a9398","hair":"#30363b","eyes":"#46d8ff","gang":ROBOTS[model].tint,"dark":"#30363b"}}
			man.gun = {"r_wache":&"pistol","r_panzer":&"machine_pistol","r_diener":&""}[model]
			man.skill = {"r_wache":0.55,"r_panzer":0.7,"r_diener":0.4}[model]
		"resident":
			man.name = str(Merchants.person(StringName(model)).name)
			man.look = {"merchant":StringName(model),"cut":2}
			man.gun = &""
			man.mode = "stand"
	crew.append(man)
	owner.staff = crew
	world.furniture._sync()
	_tell(peer,"%s fängt bei dir an." % man.name if role!="resident" else "%s zieht bei dir ein." % man.name)


## Haus, in dem dieser Auftraggeber wohnt.
func lives_at(who: String) -> String:
	for key: String in world.property_owners:
		if of(key).any(func(man): return man.role=="resident" and man.model==who):
			return key
	return ""


static func _clean_clothes(raw: Dictionary) -> Dictionary:
	var kept := {}
	for slot: Variant in raw:
		var item := StringName(str(raw[slot]))
		if Outfits.ITEMS.has(item) and Outfits.ITEMS[item].get("slot",&"")==StringName(str(slot)):
			kept[StringName(str(slot))] = item
	return kept


static func clean_look(man: Dictionary, raw: Dictionary) -> Dictionary:
	if not raw.has("merchant"):
		return man.look if man.role in ["robot","resident"] else Looks.clean(raw)
	var tints := {}
	var given: Dictionary = raw.get("tints",{}) if raw.get("tints") is Dictionary else {}
	for field in ["skin","hair","eyes","gang","dark"]:
		var tone := str(given.get(field,"#6a6a6a"))
		tints[field] = tone if Color.html_is_valid(tone) else "#6a6a6a"
	var sets := []
	for entry: Variant in raw.get("sets",[]):
		var label := str(entry)
		if man.role=="robot":
			if ROBOTS.has(label) and label==man.model or Looks.GEARS.has(label) and label!="":
				sets.append(label)
		elif Looks.HEADS.has(label) and man.role!="resident" or Looks.BODIES.has(label) and label!="" or Looks.GEARS.has(label) and label!="" or man.role=="resident" and label in [man.model,man.model+":Kopf"]:
			sets.append(label)
	if sets.is_empty() or sets.size()>4:
		return man.look
	var look := {"merchant":StringName(man.model) if man.role=="resident" else &"mix","cut":2,"sets":sets,"tints":tints}
	if man.role=="resident" and sets==[man.model]:
		look.erase("sets")
		look.erase("tints")
	return look


# ---------------------------------------------------------------- Ablauf (Host)

func _physics_process(delta: float) -> void:
	if not world or not world.in_game:
		return
	_show_marks()
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var now: float = world.clock.seconds()
	_pay_wages()
	var changed := false
	for key: String in world.property_owners:
		var crew := of(key)
		if crew.is_empty():
			continue
		var site := world.city.get_node_or_null(NodePath(key)) as Node3D
		if not site:
			continue
		var boss := owner_of(key)
		var close: CharacterBody3D = world.extras.nearest_player(site.global_position)
		var gap: float = close.global_position.distance_to(site.global_position)-site.footprint.x*0.5 if close else INF
		for man: Dictionary in crew:
			if not man.get("hit",{}).is_empty():
				if now>=float(man.hit.until):
					_hit_done(key,man)
					changed = true
				continue
			if float(man.get("out",0.0))>now:
				continue
			var body := actor_of(man)
			var follows: bool = man.mode=="follow" and boss!=null and boss.health>0
			if body:
				if not follows and gap>NEAR+35.0:
					_drop(man)
				continue
			if follows and not is_instance_valid(boss.vehicle) and world.extras.all.size()<120:
				_place(key,man,site,_beside(boss))
			elif not follows and gap<NEAR and (not site.has_method("ready_to_walk") or site.ready_to_walk()):
				_place(key,man,site,man.points[0] if not man.points.is_empty() else inner_spot(site,key,int(man.seed)))
		if _craft(key,crew,boss,now):
			changed = true
	if changed:
		world.furniture._sync()


func actor_of(man: Dictionary) -> Node3D:
	var record: Dictionary = world.extras.all.get(actors.get(int(man.id),-1),{})
	return record.actor if not record.is_empty() and is_instance_valid(record.actor) and record.actor.health>0 else null


func _drop(man: Dictionary) -> void:
	if actors.has(int(man.id)):
		var id: int = actors[int(man.id)]
		actors.erase(int(man.id))
		_rise(id)
		world.extras.remove(id)


func _beside(boss: CharacterBody3D) -> Vector3:
	var foot := boss.global_position-Vector3.UP*0.86
	var away := boss.global_basis.z.slide(Vector3.UP).normalized()
	if world.city.nearest_building(foot,0.0) or world.canals.level_at(foot)>0 or world.plots.holds(foot):
		return foot+away*0.9
	var spot: Vector3 = world.population._ground(Vector2(foot.x+away.x*7.0,foot.z+away.z*7.0))
	return spot if absf(spot.y-foot.y)<2.5 else foot+away*0.9


## Ein Platz im Haus, an dem man stehen kann.
func inner_spot(site: Node3D, key: String, seed_value: int) -> Vector3:
	if site.has_method("walkable"):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var props: Array = world.property_owners.get(key,{}).get("furniture",[])
		var wish: Vector3 = props[rng.randi_range(0,props.size()-1)].at+Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1)) if not props.is_empty() and rng.randf()<0.7 else site.to_global(Vector3(rng.randf_range(-0.6,0.6)*site.half,0.1,rng.randf_range(-0.6,0.6)*site.half))
		return site.walkable(wish) if site.has_paths() else wish
	var floor := posmod(seed_value/7,int(site.storeys)+1)
	return world.extras.fit(world.security._staff_spot(site,floor,seed_value,0),site)


func _place(key: String, man: Dictionary, site: Node3D, at: Vector3) -> void:
	var meta := {"stash_guard":true,"staff":true,"tough":true}
	if man.role=="robot":
		meta.robot = true
	if man.role=="resident":
		meta.quest_target = true
	var record: Dictionary = world.extras.spawn(&"staff",at,float(man.get("turn",0.0)),{"name":man.name,"title":ROLES[man.role].name,"seed":int(man.seed),"sidearm":man.gun,
		"appearance":man.look,"outfit":man.outfit,"dyes":man.dyes,"health":life_of(man),"meta":meta,"voice":"bodyguard" if man.role!="worker" else "mann_1"},
		{"key":key,"man":int(man.id),"doors":key,"step":0,"wait":0.0,"foe":-1,"look":0.0})
	if not record.is_empty():
		actors[int(man.id)] = int(record.id)


func _think(record: Dictionary, delta: float) -> void:
	var man := find(record.data.key,int(record.data.man))
	var site := world.city.get_node_or_null(NodePath(str(record.data.key))) as Node3D
	if man.is_empty() or not site:
		world.extras.remove(record.id)
		return
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	actor.defense_peer = 0
	if now<float(record.data.get("stun",0.0)):
		world.extras.stand(record,delta,"Benommen")
		return
	var boss := owner_of(record.data.key)
	if is_instance_valid(actor.seated_car):
		if not boss or boss.vehicle!=actor.seated_car:
			var side: Vector3 = actor.seated_car.global_basis.x*(1.9 if actor.seat_side%2 else -1.9)
			_leave(record,world.population._ground(Vector2(actor.seated_car.global_position.x+side.x,actor.seated_car.global_position.z+side.z)))
		return
	if fights(man):
		if now>=float(record.data.look):
			record.data.look = now+randf_range(0.35,0.55)
			record.data.foe = _enemy(record,man,boss)
		var foe: Node3D = instance_from_id(record.data.foe) if int(record.data.foe)>0 and is_instance_id_valid(record.data.foe) else null
		if foe and foe.health>0:
			engage(record,foe,delta,"Verteidigt dich" if man.mode=="follow" else "Bewacht das Haus",man.gun,0.75+float(man.skill)*0.7,int(boss.get_multiplayer_authority()) if boss and foe.get("uniform") else 0)
			return
	actor.armed = false
	actor.response_look = Vector3.INF
	if man.role=="worker" or man.get("model","")=="r_diener":
		var broken: Vector3 = world.home_tech.broken_at(record.data.key)
		if broken.is_finite():
			if world.extras.go(record,delta,broken,1.8,"Geht reparieren"):
				if not record.data.has("mend"):
					record.data.mend = now+6.0
				if now>float(record.data.mend):
					record.data.erase("mend")
					world.home_tech.repair(record.data.key,broken)
				world.extras.stand(record,delta,"Repariert")
			return
	if man.mode=="follow" and boss and boss.health>0:
		_follow(record,man,boss,delta,now)
		return
	var points: Array = man.points
	if man.mode=="stand" or points.size()==1:
		var post: Vector3 = points[0] if not points.is_empty() else record.data.get("home",actor.global_position)
		record.data.home = post
		if actor.global_position.distance_to(post)<1.0 or world.extras.go(record,delta,post,1.7,"Geht auf Posten"):
			actor.rotation.y = lerp_angle(actor.rotation.y,float(man.get("turn",0.0)),1.0-exp(-5.0*delta))
			world.extras.stand(record,delta,"Zu Hause bei dir" if man.role=="resident" else "Hält Wache" if fights(man) else "Macht Pause")
		return
	if now<float(record.data.wait):
		world.extras.stand(record,delta,"Schaut sich um" if fights(man) else "Arbeitet")
		return
	if points.is_empty() and not record.data.has("goal"):
		record.data.goal = inner_spot(site,record.data.key,randi()&0xffff)
		record.data.give_up = now+40.0
	var goal: Vector3 = points[int(record.data.step)%points.size()] if not points.is_empty() else record.data.goal
	if world.extras.go(record,delta,goal,1.55,"Auf Streife" if fights(man) else "Arbeitet") or points.is_empty() and now>float(record.data.give_up):
		record.data.step = int(record.data.step)+1
		record.data.wait = now+randf_range(3.0,8.0)
		record.data.erase("goal")


func _follow(record: Dictionary, man: Dictionary, boss: CharacterBody3D, delta: float, now: float) -> void:
	var actor: Node3D = record.actor
	var foot := boss.global_position-Vector3.UP*0.86
	var gap := actor.global_position.distance_to(foot)
	var car: Node3D = boss.vehicle
	if is_instance_valid(car) and boss.car_pose>0.9:
		if car.is_in_group("two_wheeler") or not car.has_method("crew_seat_position") or car.is_in_group("player_helicopter") or car.is_in_group("player_fighter"):
			if gap>70.0:
				_drop(man)
			else:
				world.extras.stand(record,delta,"Wartet auf dich")
			return
		var seat := _free_seat(car)
		if seat>0 and gap<9.0:
			_sit(record.id,car.get_path(),seat)
			if not multiplayer.get_peers().is_empty():
				_sit.rpc(record.id,car.get_path(),seat)
			return
		if gap>70.0:
			_drop(man)
			return
	elif gap>42.0 or gap>14.0 and now>float(record.data.get("near",now))+9.0:
		# Unterwegs verloren: hinter dem Chef wieder dazustoßen.
		actor.global_position = _beside(boss)
		actor.navigation.clear()
		record.data.near = now
		return
	if gap<14.0:
		record.data.near = now
	var side := (int(man.seed)%3-1)*1.3
	var post := foot+boss.global_basis.z.slide(Vector3.UP).normalized()*(1.9+(int(man.seed)%2)*0.8)+boss.global_basis.x.slide(Vector3.UP).normalized()*side
	if gap<3.4 and boss.velocity.length()<0.6:
		world.extras.stand(record,delta,"Leibwächter")
	else:
		world.extras.go(record,delta,post,clampf(boss.velocity.length()*1.08,1.8,6.4) if gap<7.0 else 6.4,"Leibwächter")


func _free_seat(car: Node3D) -> int:
	var taken := []
	for record in world.extras.of(&"staff"):
		if record.actor.seated_car==car:
			taken.append(record.actor.seat_side)
	var seats := [1,2,3]
	if str(car.get("civilian_style")) in ["pickup","van","supercar","bigvan","sport"]:
		seats = [1]
	for seat: int in seats:
		if seat not in taken and not (seat==1 and int(car.get("passenger_id") if car.get("passenger_id")!=null else 0)!=0) and not (seat==3 and int(car.get("rear_id") if car.get("rear_id")!=null else 0)!=0):
			return seat
	return 0


@rpc("authority","call_remote","reliable")
func _sit(id: int, path: NodePath, seat: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	var car := get_node_or_null(path) as Node3D
	if not record.is_empty() and car and is_instance_valid(record.actor):
		record.actor.armed = false
		record.actor.navigation.clear()
		record.actor.occupy_vehicle(true,car,seat)


func _leave(record: Dictionary, at: Vector3) -> void:
	world.quests._leave_car(record.id,at)
	if not multiplayer.get_peers().is_empty():
		world.quests._leave_car.rpc(record.id,at)


func _rise(id: int) -> void:
	var record: Dictionary = world.extras.all.get(id,{})
	if not record.is_empty() and is_instance_valid(record.actor) and is_instance_valid(record.actor.seated_car):
		record.actor.occupy_vehicle(false)


## Wer gerade eine Gefahr ist: Einbrecher zuerst, dann alle, die auf den Chef losgehen.
func _enemy(record: Dictionary, man: Dictionary, boss: CharacterBody3D) -> int:
	var actor: Node3D = record.actor
	var best := 0
	var nearest := 38.0
	var raid: Dictionary = world.raids.active.get(record.data.key,{})
	for other in world.extras.of(&"raider"):
		if other.actor.health<=0 or other.actor.ko!=0:
			continue
		var gap: float = actor.global_position.distance_to(other.actor.global_position)
		var known: bool = other.data.key==record.data.key and not raid.is_empty() and raid.alarm
		if gap<(90.0 if known else 16.0) and gap<maxf(nearest,90.0*float(known)) and (known or line(actor,other.actor)):
			nearest = gap
			best = other.actor.get_instance_id()
			if not known:
				world.raids.spotted(other.data.key,man.name)
	if best!=0 or not boss or man.mode!="follow":
		return best
	var peer: int = boss.get_multiplayer_authority()
	var hunted: bool = man.get("cops",false) and world.crime.wanted(peer)>0
	for other in get_tree().get_nodes_in_group("county_actor"):
		if other==actor or not other is CharacterBody3D or other.health<=0 or other.has_meta("staff") or is_instance_valid(other.seated_car):
			continue
		var gap: float = actor.global_position.distance_to(other.global_position)
		if gap<nearest and (int(other.defense_peer)==peer and (not other.uniform or hunted) or hunted and other.uniform and other.armed) and line(actor,other):
			nearest = gap
			best = other.get_instance_id()
	return best


func line(a: Node3D, b: Node3D) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a.global_position+Vector3.UP*1.35,b.global_position+Vector3.UP*1.1,1)).is_empty()


## NPC gegen NPC: hingehen, bis freie Bahn ist, dann schießen. Gilt für Angeheuerte, Einbrecher und die Polizei.
func engage(record: Dictionary, target: Node3D, delta: float, label: String, gun: StringName, aim := 1.0, attacker := 0) -> void:
	var actor: Node3D = record.actor
	var now: float = world.clock.seconds()
	var row: Array = GUNS.get(Catalog.weapon(gun).style,GUNS[&"pistol"])
	var from: Vector3 = actor.global_position+Vector3.UP*1.35
	var chest: Vector3 = target.global_position+Vector3.UP*(1.1 if not target.is_injured() else 0.5)
	var gap := from.distance_to(chest)
	if gap>float(row[2]) or not line(actor,target):
		actor.armed = false
		actor.response_look = Vector3.INF
		record.data.shot = maxf(float(record.data.get("shot",0.0)),now+0.35)
		world.extras.go(record,delta,target.global_position,4.4,label)
		return
	actor.response_look = chest
	actor.armed = true
	world.extras.stand(record,delta,label)
	if now<float(record.data.get("shot",0.0)):
		return
	record.data.shot = now+float(row[0])*randf_range(0.85,1.35)
	var strikes: bool = randf()<clampf(float(row[3])*aim*(1.25-gap/float(row[2])*0.6),0.05,0.92) and not world.ordnance.smoked(from,chest,false)
	var way := from.direction_to(chest)
	var end := chest+Vector3(randf_range(-0.12,0.12),randf_range(-0.25,0.3),randf_range(-0.12,0.12)) if strikes else chest+way*6.0+Vector3(randf_range(-1,1),randf_range(-0.6,0.8),randf_range(-1,1))*0.9
	if strikes:
		target.wound_power = world.field_site.wound_power(gun,gap)
		target.wound_point = end
	var ends := PackedVector3Array([end])
	var hits := PackedInt32Array([world.field_site.FLESH if strikes and not target.has_meta("robot") else -1])
	world.field_site._shot_effect(from,ends,PackedVector3Array([Vector3.ZERO]),hits,false,true,Vector3.INF,Vector3.FORWARD,0,false,gun)
	if not multiplayer.get_peers().is_empty():
		world.field_site._shot_effect.rpc(from,ends,PackedVector3Array([Vector3.ZERO]),hits,false,true,Vector3.INF,Vector3.FORWARD,0,false,gun)
	if strikes:
		target.receive_shot(roundi(float(row[1])*randf_range(0.85,1.2)),from,attacker,1.0,end)


## Umgefallen: Die meisten kommen nach dem Krankenhaus wieder, Roboter immer.
func _fallen(record: Dictionary, _killer: int) -> void:
	var key: String = record.data.key
	var man := find(key,int(record.data.man))
	actors.erase(int(record.data.man))
	if man.is_empty():
		return
	var boss := owner_of(key)
	var peer: int = boss.get_multiplayer_authority() if boss else 0
	_hurt(key,man,peer,0.62)
	world.furniture._sync()


## Verletzt oder tot. saved: Chance zu überleben.
func _hurt(key: String, man: Dictionary, peer: int, saved: float) -> void:
	if man.role in ["robot","resident"] or randf()<saved:
		man.out = world.clock.seconds()+HOSPITAL*randf_range(0.7,1.2)
		man.jail = false
		_tell(peer,"%s ist %s." % [man.name,"kaputt und in der Werkstatt" if man.role=="robot" else "schwer verletzt im Krankenhaus"])
	else:
		of(key).erase(man)
		_tell(peer,"%s ist tot." % man.name)


func _hit_done(key: String, man: Dictionary) -> void:
	var job: Dictionary = man.hit
	var row: Dictionary = HITS[job.kind]
	man.hit = {}
	var boss := owner_of(key)
	var peer: int = boss.get_multiplayer_authority() if boss else int(job.peer)
	var area: Dictionary = world.gangs.areas[job.area] if int(job.area)>=0 and int(job.area)<world.gangs.areas.size() else {}
	if job.kind=="boss" and (area.is_empty() or area.phase!="held"):
		world.market.refund(peer,int(row.cost))
		_tell(peer,"%s kommt zurück: Der Boss war schon weg." % man.name)
		return
	if randf()<hit_odds(man,job.kind):
		man.skill = snappedf(minf(1.0,float(man.skill)+0.04),0.01)
		if job.kind=="boss":
			area.phase = "leaderless"
			area.alive = 0
			for member in world.gangs.members(job.area):
				if member.actor.health>0:
					world.extras.remove(member.id)
			world.gangs._check_clear(job.area)
		world.market.reward(peer,randi_range(row.pay[0],row.pay[1]),40,"%s: %s" % [man.name,row.name])
		return
	var luck := randf()
	if luck<0.30:
		man.out = world.clock.seconds()+HOSPITAL*1.4
		man.jail = true
		_tell(peer,"Fehlschlag: %s sitzt in Haft. Kaution im Handy unter „Leute“." % man.name)
	elif luck<0.85:
		_tell(peer,"Fehlschlag: %s wurde erwischt." % man.name)
		_hurt(key,man,peer,0.65)
	else:
		_tell(peer,"Fehlschlag: %s kam gerade so davon." % man.name)
	if randf()<0.35:
		# Die andere Seite weiß jetzt, wer ihn geschickt hat.
		world.property_owners[key].raid_at = world.clock.seconds()+randf_range(150.0,420.0)
		world.property_owners[key].raid_kind = "gang"


func _pay_wages() -> void:
	var today: int = world.clock.day_index()
	if _day==today:
		return
	var first := _day<0
	_day = today
	if first:
		return
	for player in world.players.get_children():
		var peer: int = player.get_multiplayer_authority()
		var paid := 0
		var left := PackedStringArray()
		for key in homes(peer):
			for man: Dictionary in of(key).duplicate():
				var wage := int(ROLES[man.role].wage)
				if wage<=0 or world.market.pay(peer,wage):
					paid += wage
					man.owed = 0
				else:
					man.owed = int(man.get("owed",0))+1
					if int(man.owed)>=2:
						of(key).erase(man)
						_drop(man)
						left.append(man.name)
		if not left.is_empty():
			_tell(peer,"Ohne Lohn gegangen: %s" % ", ".join(left))
		elif paid>0:
			_tell(peer,"Löhne bezahlt: $%d" % paid)
	world.furniture._sync()


## Handwerker an der Werkbank bringen alle paar Minuten Geld.
func _craft(key: String, crew: Array, boss: CharacterBody3D, now: float) -> bool:
	if not boss:
		return false
	var owner: Dictionary = world.property_owners[key]
	var benches: int = owner.get("furniture",[]).filter(func(entry): return entry.item=="workbench" and not entry.get("raw",false)).size()
	var hands: Array = crew.filter(func(man): return (man.role=="worker" or man.get("model","")=="r_diener") and float(man.get("out",0.0))<=now)
	var busy := mini(benches,hands.size())
	if busy<=0:
		owner.erase("craft_at")
		return false
	if not owner.has("craft_at"):
		owner.craft_at = now+240.0
		return false
	if now<float(owner.craft_at):
		return false
	owner.craft_at = now+240.0
	var money := 0
	for i in busy:
		money += roundi(70.0+float(hands[i].skill)*60.0)
	world.market.refund(boss.get_multiplayer_authority(),money)
	_tell(boss.get_multiplayer_authority(),"Werkstatt zu Hause: +$%d" % money)
	return true


# ---------------------------------------------------------------- Runde festlegen (jeder für sich)

func start_marking(key: String, id: int) -> void:
	marking = {"key":key,"id":id}
	_stamp = ""


func stop_marking() -> void:
	marking = {}
	_show_marks()


func offers(player: CharacterBody3D) -> Array:
	var list := []
	if not marking.is_empty():
		var man := find(marking.key,marking.id)
		if man.is_empty():
			stop_marking()
			return []
		list.append({"id":"point","text":"%s: %s" % [man.name,"Platz hier" if man.role=="resident" else "Punkt %d hier" % (man.points.size()+1)],"sign":"note"})
		if not man.points.is_empty():
			list.append({"id":"clear","text":"Alle Punkte löschen","sign":"hand"})
		list.append({"id":"done","text":"Fertig","sign":"note"})
		return list
	if world.furniture.placing():
		return list
	for record in world.extras.of(&"staff"):
		var gap: float = record.actor.global_position.distance_to(player.global_position-Vector3.UP*0.86)
		if record.actor.health>0 and gap<2.3 and not is_instance_valid(record.actor.seated_car) and player.gaze().dot((record.actor.global_position+Vector3.UP*0.9-player.global_position).normalized())>0.72:
			var found := _who(record)
			if not found.is_empty():
				list.append({"id":"talk/%s/%d" % [found[0],found[1]],"text":"%s: Anweisungen" % record.actor.profile.owner,"sign":"note"})
				break
	return list


## Haus und Nummer zu einer Figur; auch ohne die Daten des Hosts.
func _who(record: Dictionary) -> Array:
	for key in homes(multiplayer.get_unique_id()):
		for man: Dictionary in of(key):
			if int(man.seed)==int(record.look.get("seed",-1)) and man.name==record.look.get("name",""):
				return [key,int(man.id)]
	return []


func act(player: CharacterBody3D, id: String) -> void:
	if id.begins_with("talk/"):
		world.open_people(id.get_slice("/",1),id.get_slice("/",2).to_int())
		return
	match id:
		"point":
			var man := find(marking.key,marking.id)
			ask("point",marking.key,marking.id,{"at":player.global_position-Vector3.UP*0.84,"turn":player.rotation.y})
			if man.get("role","")=="resident":
				stop_marking()
		"clear": ask("clear",marking.key,marking.id)
		"done":
			var from := marking
			stop_marking()
			world.open_people(from.key,from.id)


var _stamp := ""


## Fähnchen an den gesetzten Punkten, solange man eine Runde festlegt.
func _show_marks() -> void:
	var man := find(marking.key,marking.id) if not marking.is_empty() else {}
	var now := str(man.get("points",[])) if not man.is_empty() else ""
	if now==_stamp:
		return
	_stamp = now
	for old in _signs:
		old.queue_free()
	_signs.clear()
	var points: Array = man.get("points",[])
	for i in points.size():
		var label := Label3D.new()
		label.text = "%d\n▼" % (i+1)
		label.font_size = 80
		label.pixel_size = 0.0035
		label.outline_size = 18
		label.modulate = Color("#ffd23e")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		add_child(label)
		label.global_position = points[i]+Vector3.UP*0.7
		_signs.append(label)
