extends RefCounted
## Zehn Kreaturen und wie sie jagen (crew.gd _object ruft think). Körper: tools/creatures/more.py. Nur der Host; was alle sehen
## oder nur einen trifft (Eis, Taubheit, Fieber, Träume), liegt in perils.gd.
##
## QUELLE UND LIZENZ: Nummern und Grundideen nach den Artikeln SCP-457, -009, -217, -066, -250, -822, -008, -1360, -3199 und -990
## im SCP-Wiki (scp-wiki.wikidot.com, jeweilige Autorinnen und Autoren), CC BY-SA 3.0. Körper, Namen, Werte und Verhalten im Spiel
## sind eigene Entwürfe; diese Datei steht ebenfalls unter CC BY-SA 3.0.

const Plan := preload("res://facility/plan.gd")
const Citizen := preload("res://city_resident.gd")
const IDS := ["457","009","217","066","250","822","008","1360","3199","990"]
## So viele davon auf einmal
const CROWD := {"217":8,"008":10,"3199":6}
const MINES := 14
const EGGS := 6

var world: Node3D
var facility: Node3D
var crew: Node3D


func setup(owner: Node3D, home: Node3D, people: Node3D) -> void:
	world = owner
	facility = home
	crew = people


func _count(id: String) -> int:
	return crew.locals().filter(func(record): return record.data.get("id","")==id and record.actor.health>0).size()


## Kleines Zeug, das an einer Stelle bleibt: Minenkaktus, Ei
func seedling(kind: String, level: int, at: Vector3) -> Dictionary:
	var row: Dictionary = {"822k":{"name":"Minenkaktus","life":24,"speed":0.0,"guns":[],"traits":[]},"3199e":{"name":"Ei","life":70,"speed":0.0,"guns":[],"traits":[]}}[kind]
	var made: Dictionary = crew._spawn(&"anlage_objekt","klein",level,at,row,{"id":"klein/"+kind,"wesen":[0.19,0.42],"appearance":{},"voice":"frau_1"})
	if not made.is_empty():
		made.data.born = world.clock.seconds()
	return made


func grow(record: Dictionary, size: float) -> void:
	record.data.size = size
	facility.perils.tell(&"_grow",[record.id,size])


## Was mit einer frisch aufgestellten Kreatur noch passiert
func born(record: Dictionary, id: String) -> void:
	var now: float = world.clock.seconds()
	match id:
		"822": record.data.sprout = now+4.0
		"3199": record.data.lay = now+randf_range(14.0,24.0)
		"990": record.data.away = now+randf_range(4.0,20.0)
		"066": record.data.call = now+randf_range(2.0,6.0)


func think(record: Dictionary, id: String, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	match id:
		"457": _burning(record,delta,foe,there,gap,now)
		"009": _ice(record,delta,now)
		"217": _clockwork(record,delta,foe,there,gap,now)
		"066": _ball(record,delta,now)
		"250": _bones(record,delta,foe,there,gap,now)
		"822": _cactus(record,delta,now)
		"008": _hungry(record,delta,foe,there,gap,now)
		"1360": _android(record,delta,foe,there,gap,now)
		"3199": _brood(record,delta,foe,there,gap,now)
		"990": _dreamer(record,delta,now)


func _chase(record: Dictionary, delta: float, there: Vector3, now: float, speed: float) -> void:
	crew.walk(record,delta,there if now-float(record.data.get("lost",0.0))<1.0 else record.data.trail,speed*(0.38 if crew.response.bound(record.data) else 1.0),"")


func _hit(record: Dictionary, foe: Node3D, damage: int, pause: float, sound: StringName) -> bool:
	if world.clock.seconds()<float(record.data.next):
		return false
	crew._strike(record,foe,damage,pause*(1.5 if crew.response.bound(record.data) else 1.0))
	record.actor.strike = 0.3
	facility.noise(sound,record.actor.global_position,24.0,1.0)
	return true


# ---------------------------------------------------------------- 457

## Legt Feuer, wo es geht. Mit jedem, der daran stirbt, wird es größer und schneller.
func _burning(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	var at: Vector3 = record.actor.global_position
	var size := float(data.get("size",1.0))
	if now>float(data.get("spark",0.0)):
		data.spark = now+(1.1 if foe else 2.6)
		world.ordnance.ignite(at,0,9.0)
	if now>float(data.get("roar",0.0)):
		data.roar = now+randf_range(5.0,11.0)
		facility.noise(&"facility_blaze",at,40.0,3.0)
	if foe and gap<1.3+0.5*size:
		if _hit(record,foe,roundi(float(data.row.damage)*size),1.1,&"facility_blaze"):
			world.ordnance.ignite(there,0,12.0)
			if foe is Citizen:
				world.ordnance.burn_actor(foe,0)
			if foe.health<=0:
				_feed(record)
		world.extras.stand(record,delta,"")
	elif foe:
		_chase(record,delta,there,now,float(data.row.speed)*(0.8+0.2*size)*(1.5 if gap<6.0 else 1.0))
	else:
		crew._roam(record,delta)


func _feed(record: Dictionary) -> void:
	var size := minf(1.55,float(record.data.get("size",1.0))+0.11)
	record.actor.health += 110
	record.look.health = maxi(int(record.look.health),record.actor.health)
	record.data.life = record.actor.health
	grow(record,size)


# ---------------------------------------------------------------- 009

## Rührt sich nicht, aber das Eis wandert: Feld für Feld durch offene Türen. Mehr dazu in perils.gd.
func _ice(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	world.extras.stand(record,delta,"")
	if now<float(facility.run.get("breach",INF)):
		return
	if crew.response.bound(data):
		# Die Kälte holt es Feld für Feld zurück
		if now>float(data.get("thaw",0.0)):
			data.thaw = now+0.45
			facility.perils.thaw(1)
		return
	if now>float(data.get("creep",0.0)):
		data.creep = now+(1.2 if facility.perils.ice.size()<7 else 4.2)
		facility.perils.spread(int(data.level),record.actor.global_position)
	if now>float(data.get("bite",0.0)):
		# Wer auf dem Eis steht, friert fest und stirbt daran, egal wer.
		data.bite = now+0.6
		for other in facility.cast():
			if other.actor.health>0 and other.data.get("side","") not in ["objekt","klein"] and other.data.get("task","")!="009" and facility.perils.on_ice(other.actor.global_position):
				other.data.frozen = now+0.45
				other.actor.suffer(14,record.actor.global_position,0)
	if now>float(data.get("creak",0.0)):
		data.creak = now+randf_range(6.0,13.0)
		facility.noise(&"facility_ice",record.actor.global_position,40.0,0.0)


# ---------------------------------------------------------------- 217

## Läuft in Rucken. Zwischen zwei Rucken steht es still, und man hört es ticken.
func _clockwork(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	var beat := fposmod(now*1.25+float(record.id)*0.37,1.0)
	if now>float(data.get("tick",0.0)):
		data.tick = now+0.8
		facility.noise(&"facility_tick",record.actor.global_position,17.0,-4.0)
	if foe and gap<1.6:
		if _hit(record,foe,int(data.row.damage),1.0,&"facility_scissors_1"):
			_infect(foe,"217")
		world.extras.stand(record,delta,"")
	elif beat>0.62 and not foe==null:
		world.extras.stand(record,delta,"")
	elif foe:
		_chase(record,delta,there,now,float(data.row.speed)*1.55)
	else:
		crew._roam(record,delta)


func _infect(foe: Node3D, kind: String) -> void:
	if not foe is Citizen and foe.health>0:
		facility.perils.infect(foe.get_multiplayer_authority(),kind)


# ---------------------------------------------------------------- 066

## Rollt dem nächsten Menschen nach und fragt nach Eric. Kommt es nah genug heran, spielt es Musik.
func _ball(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	var at: Vector3 = record.actor.global_position
	if now>float(data.get("call",0.0)) and now>float(data.get("loud",0.0)):
		data.call = now+randf_range(4.0,8.0)
		facility.noise([&"facility_eric_1",&"facility_eric_2",&"facility_eric_3"].pick_random(),at,26.0,2.0)
	if now<float(data.get("loud",0.0)):
		world.extras.stand(record,delta,"")
		return
	var friend: Node3D = crew.nearest_soul(record,12.0 if crew.aims.freeing(record,now) else 32.0)
	var gap := at.distance_to(friend.global_position) if friend else INF
	if gap>32.0 or now<float(data.get("rest",0.0)) or crew.response.bound(data):
		crew._roam(record,delta)
		return
	if gap<4.6 and crew._clear(at+Vector3.UP*0.5,friend.global_position+Vector3.UP*0.3):
		_blare(record,at,now)
		return
	crew.walk(record,delta,crew._feet(friend),float(data.row.speed),"")


func _blare(record: Dictionary, at: Vector3, now: float) -> void:
	record.data.loud = now+3.2
	record.data.rest = now+randf_range(14.0,24.0)
	record.actor.strike = 0.3
	world.extras.flash(record,8)
	facility.noise(&"facility_blare",at,90.0,14.0)
	for player: CharacterBody3D in facility.inside():
		var gap := player.global_position.distance_to(at)
		if player.health>0 and facility.level_at(player.global_position)==int(record.data.level) and gap<13.0:
			facility.perils.deafen(player.get_multiplayer_authority(),lerpf(11.0,5.0,gap/13.0))
			world.characters._shove(player.get_multiplayer_authority(),at.direction_to(player.global_position).slide(Vector3.UP)*(5.0 if gap<6.0 else 2.0)+Vector3.UP,roundi(lerpf(float(record.data.row.damage),4.0,gap/13.0)))
	for other in facility.near(at,46.0):
		if other.id==record.id or other.actor.health<=0:
			continue
		if other.actor.global_position.distance_to(at)<6.0 and other.data.get("side","") not in ["objekt","klein"] and other.data.get("task","")!="066":
			other.actor.suffer(48,at,0)
		elif other.data.get("side","") in ["objekt","stiftung"] and not is_instance_valid(other.data.get("foe")):
			# Das hat jeder gehört
			other.data.goal = at
			other.data.goal_until = now+16.0
			other.data.pause = 0.0


# ---------------------------------------------------------------- 250

func _bones(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	if now>float(data.get("roar",0.0)):
		data.roar = now+randf_range(7.0,14.0)
		facility.noise(&"facility_rattle",actor.global_position,60.0,6.0)
	if now>float(data.get("step",0.0)) and actor.global_position.distance_to(data.get("stood",Vector3.INF))>0.9:
		data.step = now+(0.36 if foe else 0.7)
		data.stood = actor.global_position
		facility.noise(&"facility_stomp",actor.global_position,36.0,1.0)
	if foe and gap<2.9:
		if now>float(data.next):
			data.next = now+(2.2 if crew.response.bound(data) else 1.4)
			actor.strike = 0.3
			world.extras.flash(record,8)
			facility.noise(&"facility_crack",actor.global_position,34.0,5.0)
			if foe is Citizen:
				foe.suffer(130,actor.global_position,0)
			else:
				world.characters._shove(foe.get_multiplayer_authority(),actor.global_position.direction_to(there)*9.0+Vector3.UP*4.0,int(data.row.damage))
		world.extras.stand(record,delta,"")
	elif foe:
		_chase(record,delta,there,now,float(data.row.speed)*(1.45 if gap<9.0 else 1.0))
	else:
		crew._roam(record,delta)


# ---------------------------------------------------------------- 822

## Die Mutterpflanze bleibt stehen und streut Ableger in die Gänge.
func _cactus(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	world.extras.stand(record,delta,"")
	if now<float(data.get("sprout",0.0)) or now<float(facility.run.get("breach",INF)) or crew.response.bound(data):
		return
	data.sprout = now+(2.5 if _count("klein/822k")<6 else 12.0)
	if _count("klein/822k")>=MINES:
		return
	var there: Plan = facility.plan(int(data.level))
	var near := there.cell_of(record.actor.global_position)
	var others: Array = crew.locals().filter(func(other): return other.data.get("id","")=="klein/822k")
	if not others.is_empty() and randf()<0.75:
		near = there.cell_of(others.pick_random().actor.global_position)
	for attempt in 8:
		var cell := there.somewhere(near,1,4)
		if cell.x<0 or there.door_at.has(cell) or cell in there.spots.spawn:
			continue
		var at := there.place(cell)+Vector3(randf_range(-0.95,0.95),0,randf_range(-0.95,0.95))
		if others.any(func(other): return other.actor.global_position.distance_to(at)<2.2) or facility.inside().any(func(player): return player.global_position.distance_to(at)<5.0):
			continue
		seedling("822k",int(data.level),at)
		return


## Wer daran vorbeirennt, löst sie aus. Schleichen geht, und aus der Ferne sprengen auch.
func _mine(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	world.extras.stand(record,delta,"")
	if data.has("fuse"):
		if now>float(data.fuse):
			_burst(record)
		return
	if now<float(data.get("feel",0.0)) or now-float(data.get("born",now))<1.5:
		return
	data.feel = now+0.1
	var at: Vector3 = record.actor.global_position
	var set_off: bool = facility.inside().any(func(player): return player.health>0 and not player._crouched and player.velocity.slide(Vector3.UP).length()>2.4 and player.global_position.distance_to(at+Vector3.UP*0.9)<2.0)
	if not set_off:
		for other in facility.near(at,1.3):
			if other.actor.health>0 and other.data.get("side","")!="klein" and other.data.get("task","")!="822" and not other.data.get("id","") in ["objekt/822","objekt/087"]:
				# NPCs haben meistens Glück, sonst räumen sie alle Felder selbst
				if randf()<0.30:
					set_off = true
				else:
					data.feel = now+2.0
	if set_off:
		data.fuse = now+0.42
		record.actor.strike = 0.3
		world.extras.flash(record,8)
		facility.noise(&"facility_charge",at,18.0,2.0)


func _burst(record: Dictionary) -> void:
	var at: Vector3 = record.actor.global_position
	facility.dismiss(record.id)
	_bang(at)


func _bang(at: Vector3) -> void:
	world.ordnance.explode(at+Vector3.UP*0.35,2.6,0,Vector3.UP,0.55)
	facility.noise(&"facility_crack",at,26.0,3.0)


# ---------------------------------------------------------------- 008

## Hungrig und schnell. Wer daran stirbt, steht wieder auf, und herumliegende Tote auch.
func _hungry(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	if now>float(data.get("moan",0.0)):
		data.moan = now+randf_range(5.0,12.0)
		facility.noise(&"facility_groan" if foe==null else &"facility_growl",record.actor.global_position,26.0,0.0)
	if foe and gap<1.5:
		if _hit(record,foe,int(data.row.damage),0.9,&"facility_chew"):
			_infect(foe,"008")
		world.extras.stand(record,delta,"")
	elif foe:
		_chase(record,delta,there,now,float(data.row.speed)*(1.0 if gap<12.0 else 0.7))
	else:
		if now>float(data.get("smell",0.0)):
			data.smell = now+5.0
			_raise(record,now)
		crew._roam(record,delta)


func _raise(record: Dictionary, now: float) -> void:
	if _count("objekt/008")>=int(CROWD["008"]):
		return
	for body: Array in crew._fallen:
		if body[1]==int(record.data.level) and now-float(body[2])>6.0 and record.actor.global_position.distance_to(body[0])<9.0:
			crew._fallen.erase(body)
			rise("008",int(record.data.level),body[0],0.5)
			return


func rise(id: String, level: int, at: Vector3, wait: float) -> void:
	facility.later(wait,func():
		if _count("objekt/"+id)<int(CROWD[id]):
			facility.noise(&"facility_gurgle" if id=="008" else &"facility_gears",at,26.0,3.0)
			var made: Dictionary = crew.object(id,level,at)
			if not made.is_empty():
				made.data.copy = true)


## Jemand ist gestorben. killer 0: durch eine Kreatur oder einen NPC (crew.gd _dead)
func fallen(record: Dictionary, killer: int, at: Vector3) -> void:
	var data: Dictionary = record.data
	if data.side=="klein":
		if data.id=="klein/822k":
			facility.later(randf_range(0.05,0.3),func(): _bang(at))
		elif data.id=="klein/3199e":
			facility.noise(&"facility_gurgle",at,18.0,0.0)
		return
	if data.side=="objekt" or killer>0:
		return
	for other in facility.near(at,2.6):
		if other.actor.health<=0:
			continue
		match str(other.data.get("id","")):
			"objekt/008","objekt/217":
				rise(str(other.data.id).trim_prefix("objekt/"),int(data.level),at,5.0)
				return
			"objekt/457":
				_feed(other)
				return


# ---------------------------------------------------------------- 1360

## Schnell, höflich und kaputt. Lässt man ihn in Ruhe, flickt er sich wieder zusammen.
func _android(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	if actor.health<int(data.get("was",actor.health)):
		data.hurt = now
	if now-float(data.get("hurt",-99.0))>4.0 and actor.health<int(record.look.health) and now>float(data.get("mend",0.0)):
		data.mend = now+0.5
		actor.health = mini(int(record.look.health),actor.health+14)
		data.life = actor.health
	data.was = actor.health
	if now>float(data.get("hum",0.0)):
		data.hum = now+randf_range(3.0,7.0)
		facility.noise(&"facility_servo",actor.global_position,22.0,0.0)
	if foe and gap<1.8:
		_hit(record,foe,int(data.row.damage),0.75,&"facility_scissors_2")
		world.extras.stand(record,delta,"")
	elif foe:
		if gap>4.0 and gap<13.0 and now>float(data.get("dash",0.0)) and now-float(data.lost)<0.5 and not crew.response.bound(data):
			data.dash = now+randf_range(5.0,8.0)
			data.dashing = now+0.65
			facility.noise(&"facility_servo",actor.global_position,40.0,7.0)
		_chase(record,delta,there,now,15.0 if now<float(data.get("dashing",0.0)) else float(data.row.speed))
	else:
		crew._roam(record,delta)


# ---------------------------------------------------------------- 3199

## Jagt, und wenn keiner da ist, würgt es ein Ei heraus. Jedes Ei, das liegen bleibt, schlüpft.
func _brood(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	var at: Vector3 = record.actor.global_position
	if data.has("heave"):
		world.extras.stand(record,delta,"kauert")
		if now>float(data.heave):
			data.erase("heave")
			data.lay = now+randf_range(20.0,32.0)
			if _count("klein/3199e")<EGGS:
				seedling("3199e",int(data.level),at-record.actor.global_basis.z*0.8)
			facility.noise(&"facility_gurgle",at,30.0,5.0)
		return
	if now>float(data.get("cluck",0.0)):
		data.cluck = now+randf_range(3.0,8.0)
		facility.noise([&"facility_cluck_1",&"facility_cluck_2"].pick_random(),at,34.0,2.0)
	if foe and gap<1.7:
		_hit(record,foe,roundi(float(data.row.damage)*(0.6 if data.has("chick") else 1.0)),0.7,&"facility_chew")
		world.extras.stand(record,delta,"")
	elif foe:
		_chase(record,delta,there,now,float(data.row.speed))
	elif now>float(data.get("lay",INF)) and not data.has("chick") and now>float(facility.run.get("breach",INF)):
		data.heave = now+2.4
		facility.noise(&"facility_retch",at,32.0,4.0)
	else:
		crew._roam(record,delta)


func _egg(record: Dictionary, delta: float, now: float) -> void:
	world.extras.stand(record,delta,"")
	if now-float(record.data.get("born",now))<48.0:
		return
	var at: Vector3 = record.actor.global_position
	var level := int(record.data.level)
	facility.dismiss(record.id)
	facility.noise(&"facility_crack",at,24.0,2.0)
	if _count("objekt/3199")<int(CROWD["3199"]):
		var chick: Dictionary = crew.object("3199",level,at)
		if not chick.is_empty():
			chick.data.chick = true
			chick.actor.health = 130
			chick.look.health = 130
			chick.data.life = 130
			grow(chick,0.58)


## Alles, was nur dasteht
func small(record: Dictionary, delta: float) -> void:
	var now: float = world.clock.seconds()
	if record.data.id=="klein/822k":
		_mine(record,delta,now)
	else:
		_egg(record,delta,now)


# ---------------------------------------------------------------- 990

## Steht plötzlich da. Wer ihn ansieht oder ihm zu nahe kommt, schläft ein. Beim dritten Traum wacht das andere Gesicht auf.
func _dreamer(record: Dictionary, delta: float, now: float) -> void:
	var data: Dictionary = record.data
	var actor: Node3D = record.actor
	var there: Plan = facility.plan(int(data.level))
	if data.has("away"):
		world.extras.stand(record,delta,"weg")
		if now<float(data.away) or now<float(facility.run.get("breach",INF)):
			return
		var awake: Array = facility.inside().filter(func(player): return player.health>0 and facility.level_at(player.global_position)==int(data.level) and not facility.perils.asleep(player.get_multiplayer_authority()))
		for other in facility.cast():
			if other.actor.health>0 and int(other.data.level)==int(data.level) and other.data.get("side","") not in ["objekt","klein"] and now>float(other.data.get("frozen",0.0)):
				awake.append(other.actor)
		if awake.is_empty():
			data.away = now+5.0
			return
		var victim: Node3D = awake.pick_random()
		for attempt in 14:
			var cell := there.somewhere(there.cell_of(victim.global_position),3,6)
			if cell.x>=0 and not there.door_at.has(cell) and crew._clear(there.place(cell)+Vector3.UP*1.6,victim.global_position+Vector3.UP*0.5):
				actor.global_position = there.place(cell)+Vector3.UP*0.03
				data.erase("away")
				data.gone = now+randf_range(14.0,22.0)
				data.stare = 0.0
				facility.noise(&"facility_dream",actor.global_position,34.0,0.0)
				return
		data.away = now+4.0
		return
	var near: Node3D = crew.nearest_soul(record,30.0)
	if near:
		var to: Vector3 = near.global_position-actor.global_position
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-to.x,-to.z),minf(1.0,delta*2.0))
	world.extras.stand(record,delta,"")
	if crew.response.bound(data):
		return
	var viewer: CharacterBody3D = crew._watched(actor.global_position+Vector3.UP*1.7,0.93,17.0)
	data.stare = maxf(0.0,float(data.get("stare",0.0))+(delta if viewer else -delta*0.5))
	var victim: Node3D = viewer if viewer and float(data.stare)>1.3 else near if near and near.global_position.distance_to(actor.global_position)<3.4 else null
	if victim is Citizen:
		# Schläft im Stehen ein. Beim zweiten Mal wacht er nicht mehr auf.
		var soul: Dictionary = world.extras.all.get(int(victim.get_meta("extra",-1)),{})
		if not soul.is_empty() and now>float(soul.data.get("frozen",0.0)):
			soul.data.frozen = now+6.0
			facility.noise(&"facility_dream",victim.global_position,20.0,0.0)
			victim.suffer(70,actor.global_position,0)
		data.gone = minf(float(data.gone),now+1.1)
	elif victim:
		var peer := victim.get_multiplayer_authority()
		var nights: Dictionary = data.get_or_add("nights",{})
		nights[peer] = int(nights.get(peer,0))+1
		if int(nights[peer])%3==0:
			actor.strike = 0.3
			world.extras.flash(record,8)
			facility.noise(&"facility_scream_2",actor.global_position,50.0,6.0)
			crew._strike(record,victim,int(data.row.damage),2.0)
		var cell := there.somewhere(there.cell_of(victim.global_position),6,15)
		facility.perils.dream(peer,there.place(cell) if cell.x>=0 else victim.global_position,int(nights[peer]))
		data.gone = minf(float(data.gone),now+1.1)
	if now>float(data.gone):
		data.away = now+randf_range(18.0,38.0)
		data.erase("gone")
