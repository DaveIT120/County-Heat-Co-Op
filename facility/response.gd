extends RefCounted
## Zu jeder Kreatur gehört eine Einheit, die weiß, wie man sie wieder einsperrt. Das kann schiefgehen. Ausgewürfelt werden die Kreaturen, und danach
## richtet sich, wer anrückt (facility.gd _schedule). Ein solcher Trupp schießt nicht auf sein Ziel, er hält es mit seinem
## Gerät fest (bind), bis es im Behälter steckt. Fällt der Trupp, kommt Verstärkung. Nur der Host.

const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
## Kreatur -> [Einheit, Farbe des Geräts, Abstand, Arbeit in Mannsekunden, was die Durchsage sagt]
const EXPERTS := {
	"457":["Fire Eaters","#f4fbff",6.0,16.0,"Löschtrupp"],
	"009":["Winter Wonderland","#8fdcff",5.5,18.0,"Kältetrupp. Das Eis schmilzt nur bei Frost"],
	"217":["E.F.N.O.G.L.P.","#ff9a3a",6.0,8.0,"Mechaniker mit Störsender"],
	"066":["Savage Beasts","#c07bff",6.5,11.0,"Schalltrupp mit Gegenschall"],
	"250":["Clever Girls","#ffe14a",7.5,20.0,"Saurierjäger mit Schocknetzen"],
	"822":["Gardeners","#7dff5a",6.5,15.0,"Gärtner mit Unkrautvernichter"],
	"008":["Plague Tamers","#a8ffb0",5.5,7.0,"Seuchentrupp mit Gegenmittel"],
	"1360":["Asimov's Lawbringers","#58d8ff",6.5,16.0,"Androidenjäger mit Abschaltcode"],
	"3199":["Green Stags","#ffc070",6.5,9.0,"Wildtierfänger mit Netzen"],
	"990":["The Dream Team","#d8b0ff",7.0,9.0,"Traumtaucher"],
	"610":["Last to Fall","#ff7030",6.0,7.0,"Jäger des Fleisches"],
	"173":["See No Evil","#ffffff",6.0,10.0,"Kameratrupp, der nie blinzelt"],
	"106":["Ghostbusters","#60ffd0",6.0,16.0,"Geisterjäger mit Fangstrahl"],
	"079":["Skynet","#2082fc",0.0,12.0,"Zieht den Stecker von 079"],
	"087":["Mole Rats","#fd9dde",0.0,14.0,"Sichert das Treppenhaus"],
}
## Für alles andere ist die Einheit für Ausbrüche da
const ANYONE := ["Nine-Tailed Fox","#ffe0a0",6.5,20.0,"Eindämmungstrupp"]
## Nine-Tailed Fox kommt nur in jedem vierten Durchgang (run.fox), sonst übernimmt das einer von diesen.
const HUNTERS := ["Hammer Down","Last Hope","White Rabbits","Maxwell's Demons","Castaways","Jäeger Bombers"]
## So oft kommt dieselbe Einheit oder Gruppe noch einmal, solange die Kreatur nicht gefangen ist
const SAME := 0.75
## Wer außer der Stiftung an einer Kreatur hängt: diese Gruppe kommt mit und wird von ihr in Ruhe gelassen
const FRIENDS := {"1360":"Anderson Robotics","217":"Church of the Broken God"}
## Was eine Kreatur in die Welt setzt, gehört mit zum Auftrag
const YOUNG := {"822":"klein/822k","3199":"klein/3199e"}
const MOST := 8
## Fangen ist schwer: so viel länger als in EXPERTS dauert es, und die Kreatur wehrt sich die ganze Zeit
const HARD := 3.0
## Wer den Trupp von allein schnell tötet, braucht weniger, wer sich kaum wehrt, mehr
const EFFORT := {"457":2.3,"3199":2.5,"173":2.0,"096":2.0,"250":0.6,"066":5.0,"1360":2.6,"008":8.0,"610":13.0,"217":6.0,"035":6.0,"822":5.0,"009":4.5}
## Fällt dabei einer aus dem Trupp, ist dieser Teil der Arbeit wieder verloren
const SETBACK := 0.3

var world: Node3D
var facility: Node3D
var crew: Node3D
var _work := {}
var _freed := {}
var _visits := 0
var _soon := 0.0
var _tick := 0.0


func setup(owner: Node3D, home: Node3D, people: Node3D) -> void:
	world = owner
	facility = home
	crew = people


func reset() -> void:
	_work.clear()
	_freed.clear()
	_visits = 0
	_soon = 0.0


static func expert(id: String) -> Array:
	return EXPERTS.get(id,ANYONE)


static func number(list: Array, title: String) -> int:
	for i in list.size():
		if list[i].name==title:
			return i
	return -1


static func label(id: String) -> String:
	for row: Dictionary in Teams.OBJECTS:
		if row.id==id:
			return row.name
	return {"079":"079 · Der Rechner","087":"087 · Das Treppenhaus"}.get(id,id)


func _send(id: String) -> void:
	if facility.now()<_soon:
		facility.later(_soon-facility.now()+0.1,_send.bind(id))
		return
	if _visits<MOST and open_case(id):
		_soon = facility.now()+40.0
		_visits += 1
		facility._happen({"do":"unit","pick":number(Teams.UNITS,next_unit(id)),"for":id})


## Eine Kreatur ist draußen: Nach ein bis anderthalb Minuten ist jemand für sie da.
func freed(id: String) -> void:
	if _freed.has(id) or id in ["2521","1471"]:
		return
	_freed[id] = true
	_soon = maxf(_soon,facility.now()+55.0)
	facility.later(randf_range(55.0,100.0),_send.bind(id))


## Welche Einheit als Nächstes: meistens dieselbe wie zuletzt, sonst die, die sich mit der Kreatur auskennt.
func next_unit(id: String) -> String:
	var run: Dictionary = facility.run
	var last: Array = run.get("unit",[])
	if last.is_empty() and run.get("fox",false):
		return ANYONE[0]
	if not last.is_empty() and open_case(last[1]) and randf()<SAME:
		return last[0]
	var old: String = last[0] if not last.is_empty() else ""
	var name: String = expert(id)[0]
	if name==ANYONE[0] and not run.get("fox",false) or name==old:
		name = HUNTERS.filter(func(other): return other!=old).pick_random()
	return name


func came(name: String, id: String) -> void:
	facility.run.unit = [name,id if id!="" else str(facility.run.get("unit",["",""])[1])]


## Eine Einheit ohne besonderen Anlass. Ist noch etwas los, ist es meistens wieder die vom letzten Mal.
func stray() -> void:
	var run: Dictionary = facility.run
	var last: Array = run.get("unit",[])
	var pick := -1
	if last.is_empty() and run.get("fox",false):
		pick = number(Teams.UNITS,ANYONE[0])
	elif not last.is_empty() and open_case(last[1]) and randf()<SAME:
		pick = number(Teams.UNITS,last[0])
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		pick = Teams.draw(rng,Teams.UNITS,[number(Teams.UNITS,ANYONE[0]),number(Teams.UNITS,last[0] if not last.is_empty() else "")])
	facility._happen({"do":"unit","pick":pick,"for":last[1] if not last.is_empty() and open_case(last[1]) else ""})


## Welche fremde Gruppe kommt. Chaos Insurgency: in jedem vierten Durchgang, alle anderen teilen sich den Rest.
func next_group() -> Dictionary:
	var run: Dictionary = facility.run
	var chaos := number(Teams.GROUPS,"Chaos Insurgency")
	var last: int = run.get("group",-1)
	var loose: bool = _freed.keys().any(open_case)
	var pick := -1
	var job := ""
	if last<0 and run.get("chaos",false):
		pick = chaos
	elif last>=0 and loose and randf()<SAME:
		pick = last
	else:
		for id: String in FRIENDS:
			if open_case(id) and randf()<0.5 and number(Teams.GROUPS,FRIENDS[id])!=last:
				pick = number(Teams.GROUPS,FRIENDS[id])
				job = id if id=="1360" else ""
		if pick<0:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			pick = Teams.draw(rng,Teams.GROUPS,[chaos,last])
	run.group = pick
	return {"do":"group","pick":pick,"for":job}


## Ist die Kreatur noch da? Sonst lohnt sich der Auftrag nicht.
func open_case(id: String) -> bool:
	if id=="":
		return false
	if id=="079":
		return facility.run.get("ai","")=="an"
	if id=="087":
		return facility.plan(1).spots.has("stairs") and not facility.run.get("calm",false)
	return open_case_after(id,-1)


func assign(made: Array, id: String) -> void:
	for record in made:
		record.data.task = id
		record.data.erase("aim")
		# Abwehr gegen das, worauf sie vorbereitet sind
		record.actor.set_meta("fireproof",true)


func friends(mine: Dictionary, other: Dictionary) -> bool:
	for pair: Array in [[mine,other],[other,mine]]:
		var id := str(pair[0].data.get("id","")).trim_prefix("objekt/")
		if FRIENDS.has(id) and str(pair[1].data.row.get("name",""))==FRIENDS[id]:
			return true
	return false


func bound(data: Dictionary) -> bool:
	return world.clock.seconds()<float(data.get("bound",0.0))


## Solange sie am Strahl hängt, schlägt sie nach denen, die ihn halten. Bewegen und angreifen kann sie wie sonst auch.
func _fight_back(prey: Dictionary, job: Dictionary, now: float) -> void:
	if now<float(job.get("lash",0.0)):
		return
	var first: bool = not job.has("lash")
	job.lash = now+(randf_range(0.8,1.4) if first else randf_range(1.5,2.5))
	if first:
		return
	var at: Vector3 = prey.actor.global_position
	var near: Array = job.hands.keys().filter(func(id): return now-float(job.hands[id])<0.5).map(func(id): return world.extras.all.get(id,{})).filter(func(other): return not other.is_empty() and is_instance_valid(other.actor) and other.actor.health>0 and other.actor.global_position.distance_to(at)<9.0)
	if near.is_empty():
		return
	var victim: Dictionary = near.pick_random()
	prey.actor.strike = 0.3
	world.extras.flash(prey,8)
	facility.noise(&"facility_bang",at,30.0,0.0)
	victim.actor.suffer(clampi(int(prey.data.row.damage),35,60),at,0)
	if victim.actor.health<=0:
		job.done = float(job.done)*(1.0-SETBACK)


## true: arbeitet am Auftrag. Gerufen aus crew.gd _human, bevor geschossen wird.
func work(record: Dictionary, delta: float, now: float, foe: Node3D) -> bool:
	var data: Dictionary = record.data
	var id: String = data.task
	if int(data.level)!=1:
		return false
	if id in ["079","087"]:
		return foe==null and _machine(record,delta,now,id)
	if now>=float(data.get("aim_look",0.0)) or not is_instance_valid(data.get("quarry")) or data.quarry.health<=0:
		data.aim_look = now+0.5+randf()*0.3
		data.quarry = _nearest(record,id)
	var quarry: Node3D = data.quarry
	if quarry==null:
		_done(record,id)
		return false
	if foe and foe!=quarry and foe.global_position.distance_to(record.actor.global_position)<(4.0 if quarry.global_position.distance_to(record.actor.global_position)<12.0 else 16.0) and str(foe.get_meta("anlage","")).get_slice("/",1)!=id:
		# Jemand anderes schießt: erst das, außer die Kreatur ist schon da
		return false
	var actor: Node3D = record.actor
	var skill := expert(id)
	var gap := actor.global_position.distance_to(quarry.global_position)
	var sight: bool = gap<float(skill[2])+1.5 and crew._clear(actor.global_position+Vector3.UP*1.35,quarry.global_position+Vector3.UP*0.5)
	actor.response_look = quarry.global_position+Vector3.UP*0.9
	if not sight:
		actor.armed = gap<14.0
		crew.walk(record,delta,quarry.global_position,5.6 if gap>10.0 else 3.6,"")
		return true
	actor.armed = true
	var near := 3.0
	if gap<near and not quarry.get_meta("anlage","").begins_with("klein/"):
		# Zu nah dran: rückwärts
		crew.walk(record,delta,actor.global_position+(actor.global_position-quarry.global_position).slide(Vector3.UP).normalized()*2.0,4.0,"")
	else:
		world.extras.stand(record,delta,"")
	_bind(record,quarry,delta,now,skill)
	return true


func _nearest(record: Dictionary, id: String) -> Node3D:
	var best: Node3D = null
	var gap := INF
	for other in crew.locals():
		if not is_instance_valid(other.actor) or other.actor.health<=0 or int(other.data.get("level",0))!=1 or not str(other.data.get("id","")) in ["objekt/"+id,str(YOUNG.get(id,"-"))]:
			continue
		var there: float = other.actor.global_position.distance_to(record.actor.global_position)+(6.0 if str(other.data.id).begins_with("objekt/") else 0.0)
		if there<gap:
			gap = there
			best = other.actor
	return best


func _bind(record: Dictionary, quarry: Node3D, delta: float, now: float, skill: Array) -> void:
	var key := int(quarry.get_meta("extra",-1))
	var prey: Dictionary = world.extras.all.get(key,{})
	if prey.is_empty():
		return
	# Der Strahl bremst, mehr nicht (crew.gd walk)
	prey.data.tugged = now+0.5
	if str(prey.data.id) in ["objekt/009","objekt/990"]:
		# Eis und Traum: Das eine taut zurück, das andere kann solange nicht verschwinden
		prey.data.bound = now+0.5
	var job: Dictionary = _work.get_or_add(key,{"done":0.0,"at":now,"hands":{},"told":0.0})
	if now-float(job.at)>4.0:
		job.done = maxf(0.0,float(job.done)-(now-float(job.at)))
	job.at = now
	job.hands[int(record.id)] = now
	job.done += delta
	var small := str(prey.data.id).begins_with("klein/")
	if now>float(job.told):
		job.told = now+0.22
		var hands: Array = job.hands.keys().filter(func(id): return now-float(job.hands[id])<0.4)
		facility.perils.tell(&"_beams",[hands,key,skill[1]])
		if now>float(job.get("hiss",0.0)):
			job.hiss = now+1.3
			facility.noise(&"facility_foam",quarry.global_position,28.0,0.0)
	if not small:
		_fight_back(prey,job,now)
	var need := 1.2 if small else float(skill[3])*float(EFFORT.get(str(prey.data.id).trim_prefix("objekt/"),HARD))
	if quarry.health<int(prey.look.health)*0.5:
		need *= 0.6
	if float(job.done)>=need:
		_work.erase(key)
		_lock_up(record,prey,small)


func _lock_up(record: Dictionary, prey: Dictionary, small: bool) -> void:
	var at: Vector3 = prey.actor.global_position
	facility.dismiss(prey.id)
	if small:
		facility.noise(&"facility_crack",at,20.0,-4.0)
		return
	facility.noise(&"facility_door",at,46.0,4.0)
	var who: String = record.data.row.name
	facility.perils.tell(&"_crate",[at,str(prey.data.id).trim_prefix("objekt/"),expert(str(record.data.task))[1]])
	var id: String = record.data.task
	if not open_case_after(id,prey.id):
		facility.run.get_or_add("held",[]).append(id)
		facility.announce("held",{"id":id,"who":who})


func open_case_after(id: String, gone: int) -> bool:
	# Nicht facility.cast(): Die Liste dort ist ein paar Schritte alt
	return crew.locals().any(func(record): return is_instance_valid(record.actor) and record.id!=gone and record.actor.health>0 and str(record.data.get("id",""))=="objekt/"+id)


## Auftrag erledigt: Ab jetzt ist das ein Trupp wie jeder andere.
func _done(record: Dictionary, id: String) -> void:
	for other in facility.cast():
		if is_instance_valid(other.actor) and other.data.get("task","")==id and other.data.get("troop",-1)==record.data.get("troop",-2):
			other.data.erase("task")
	record.data.erase("task")
	record.actor.response_look = Vector3.INF


## Rechner und Treppenhaus stehen fest: hingehen, arbeiten, fertig.
func _machine(record: Dictionary, delta: float, now: float, id: String) -> bool:
	var there: Plan = facility.plan(1)
	if not open_case(id):
		_done(record,id)
		return false
	var spot: Vector3 = there.place(there.spots.ai)+Vector3(0,0,2.0) if id=="079" else there.place(there.spots.stairs)
	var gap: float = record.actor.global_position.distance_to(spot)
	if gap>3.4:
		crew.walk(record,delta,spot,4.6,"")
		return true
	world.extras.stand(record,delta,"Repariert Sicherheitstechnik" if gap<2.4 else "")
	var job: Dictionary = _work.get_or_add(id,{"done":0.0})
	job.done += delta
	if now>float(job.get("click",0.0)):
		job.click = now+1.6
		facility.noise(&"heist_keypad_beep",spot,22.0,0.0)
	if float(job.done)<float(expert(id)[3]):
		return true
	_work.erase(id)
	if id=="079":
		facility.wonders.silence_machine()
	else:
		facility.run.calm = true
		for other in crew.locals():
			if other.data.get("id","")=="objekt/087":
				facility.dismiss(other.id)
	facility.run.get_or_add("held",[]).append(id)
	facility.announce("held",{"id":id,"who":record.data.row.name})
	return false


## Kommt ein Trupp nicht zurück, schickt die Stiftung den nächsten, größeren.
func watch(delta: float) -> void:
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 2.0
	var busy := {}
	for record in facility.cast():
		if is_instance_valid(record.actor) and record.actor.health>0 and record.data.has("task") and record.data.side=="stiftung":
			busy[record.data.task] = true
	var breach := float(facility.run.get("breach",INF))
	for id: String in ["079","087"]:
		# Sitzen in keiner Zelle: Es fällt erst nach einer Weile auf, dass sie los sind.
		if id in facility.run.get("four",[]) and facility.now()>breach+(40.0 if id=="079" else 70.0) and open_case(id):
			freed(id)
	for id: String in facility.run.get("cases",[]).duplicate():
		if busy.has(id):
			continue
		facility.run.cases.erase(id)
		if _visits>=MOST or not open_case(id):
			continue
		var name := next_unit(id)
		facility.announce("lost",{"id":id,"who":name})
		_visits += 1
		facility.later(randf_range(60.0,110.0),func(): facility._happen({"do":"unit","pick":number(Teams.UNITS,name),"for":id}))
