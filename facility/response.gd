extends RefCounted
## Zu jeder Kreatur gehört eine Einheit, die weiß, wie man sie wieder einsperrt. Ausgewürfelt werden die Kreaturen, und danach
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
const RESCUE := ["Nine-Tailed Fox","Hammer Down"]
## Wer außer der Stiftung an einer Kreatur hängt: diese Gruppe kommt mit und wird von ihr in Ruhe gelassen
const FRIENDS := {"1360":"Anderson Robotics","217":"Church of the Broken God"}
## Was eine Kreatur in die Welt setzt, gehört mit zum Auftrag
const YOUNG := {"822":"klein/822k","3199":"klein/3199e"}
const MOST := 4

var world: Node3D
var facility: Node3D
var crew: Node3D
var _work := {}
var _saved := {}
var _tick := 0.0


func setup(owner: Node3D, home: Node3D, people: Node3D) -> void:
	world = owner
	facility = home
	crew = people


func reset() -> void:
	_work.clear()
	_saved.clear()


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


## Wer kommt, sobald die Zellen auf sind: [Zeitpunkt, Ereignis]. freed: Kreatur -> wann sie ausbricht
func plan_visits(rng: RandomNumberGenerator, freed: Dictionary, ai: bool, stairs: bool) -> Array:
	var wanted := freed.duplicate()
	if ai:
		wanted["079"] = float(facility.run.breach)+60.0
	if stairs and rng.randf()<0.35:
		wanted["087"] = float(facility.run.breach)+90.0
	var ids := wanted.keys()
	ids.sort_custom(func(a,b): return wanted[a]<wanted[b])
	# Erst die mit eigener Einheit, und Nine-Tailed Fox höchstens einmal
	var own := ids.filter(func(id): return EXPERTS.has(id))
	var other := ids.filter(func(id): return not EXPERTS.has(id))
	while own.size()>(MOST if other.is_empty() else MOST-1):
		own.remove_at(rng.randi_range(0,own.size()-1))
	if not other.is_empty():
		own.append(other[0])
	own.sort_custom(func(a,b): return wanted[a]<wanted[b])
	var out := []
	var last := 0.0
	for id: String in own:
		var at := maxf(float(wanted[id])+rng.randf_range(30.0,65.0),last+28.0)
		last = at
		out.append({"at":at,"do":"unit","pick":number(Teams.UNITS,expert(id)[0]),"for":id})
		if FRIENDS.has(id):
			out.append({"at":at+rng.randf_range(10.0,50.0),"do":"group","pick":number(Teams.GROUPS,FRIENDS[id]),"for":id if id=="1360" else ""})
	return out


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
	var need := 1.2 if small else float(skill[3])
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
	for id: String in facility.run.get("cases",[]).duplicate():
		if busy.has(id):
			continue
		facility.run.cases.erase(id)
		if _saved.has(id) or not open_case(id):
			continue
		_saved[id] = true
		var name: String = RESCUE[_saved.size()%2]
		facility.announce("lost",{"id":id,"who":name})
		facility.later(randf_range(16.0,32.0),func(): facility._happen({"do":"unit","pick":number(Teams.UNITS,name),"for":id,"more":true}))
