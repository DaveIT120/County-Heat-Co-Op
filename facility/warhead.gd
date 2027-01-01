extends RefCounted
## Wer den Sprengkopf will und wer nicht. Der Rat und manche Gruppen laufen ins Silo, schalten ihn an und bewachen ihn;
## andere laufen hin und schalten ihn aus. data.bomb = "an", "aus" oder "raus" (geht wieder). Nur der Host.

const Plan := preload("res://facility/plan.gd")
## Gruppen, die lieber alles sprengen: Name -> wie oft
const BURN := {"Global Occult Coalition":0.85,"Horizon Initiative":0.35,"Three Moons Initiative":0.30,"The Daevites":0.25,"Are We Cool Yet?":0.30}
const WORK := {"an":7.0,"aus":5.0}
## Ein Häftling, der alles brennen sehen will
const MADMAN := 0.12
## So kurz vorher verschwindet der Rat
const LEAVE := 6.0

var world: Node3D
var facility: Node3D
var crew: Node3D
var _next := 0.0
var _hands := {}


func setup(owner: Node3D, home: Node3D, people: Node3D) -> void:
	world = owner
	facility = home
	crew = people


func reset() -> void:
	_next = 0.0
	_hands.clear()


func set_off(record: Dictionary, wish: String, wait := 0.0) -> void:
	record.data.bomb = wish
	record.data.bomb_from = facility.now()+wait
	for key in ["stay","cage","ram","post","post_turn","way_back"]:
		record.data.erase(key)


## Wer neu in die Anlage kommt: Will der Trupp sprengen, geht er nach einer Weile los.
func arrived(made: Array) -> void:
	if made.is_empty() or randf()>=float(BURN.get(str(made[0].data.row.name),0.0)):
		return
	var wait := randf_range(45.0,110.0)
	for record in made:
		set_off(record,"an",wait)


func _council(record: Dictionary) -> bool:
	return crew.aims.merciless(record)


## Würde dieser hier ihn entschärfen?
func _saves(record: Dictionary, by: String) -> bool:
	var data: Dictionary = record.data
	if data.has("bomb") or data.has("escort") or data.has("captive") or data.has("hold") or data.has("task") or data.has("party") or data.get("jailed",false):
		return false
	match str(data.side):
		"stiftung":
			# Was der Rat oder die Anlage selbst befiehlt, rührt keine Wache an.
			return by not in ["rat","auto"] and not _council(record)
		"forscher": return by!="rat"
		"d","objekt","klein","gruppe/049": return false
	return not BURN.has(str(data.row.name))


## Ist er scharf, macht sich der nächste Trupp auf den Weg, der das nicht will.
func tick() -> void:
	var now: float = facility.now()
	if now<_next or now<float(facility.run.get("breach",INF)):
		return
	_next = now+1.5
	var all: Array = crew.locals().filter(func(record): return is_instance_valid(record.actor) and record.actor.health>0 and int(record.data.level) in [1,2])
	for record in all:
		if record.data.get("nature","")=="wahn" and not record.data.has("match") and not record.data.has("party"):
			record.data.match = true
			if randf()<MADMAN:
				set_off(record,"an",randf_range(60.0,240.0))
	if not facility.run.get("armed",false) or all.any(func(record): return record.data.get("bomb","")=="aus"):
		return
	var by: String = facility.run.get("by","")
	var lift: Vector3 = facility.plan(1).place(facility.plan(1).spots.silo)
	var best := {}
	var gap := INF
	for record in all:
		if not _saves(record,by):
			continue
		var there := 0.0 if int(record.data.level)==2 else 20.0+lift.distance_to(record.actor.global_position)+(60.0 if record.data.side=="forscher" else 0.0)
		if there<gap:
			gap = there
			best = record
	if best.is_empty():
		return
	for record in all:
		if record.id==best.id or _saves(record,by) and int(record.data.level)==int(best.data.level) and best.data.has("troop") and record.data.get("troop",-1)==best.data.troop:
			set_off(record,"aus")


## true: ist mit dem Sprengkopf beschäftigt. Gerufen aus crew.gd, wenn gerade keiner auf ihn schießt.
func work(record: Dictionary, delta: float, now: float) -> bool:
	var data: Dictionary = record.data
	if now<float(data.get("bomb_from",0.0)):
		return false
	var wish: String = data.bomb
	var armed: bool = facility.run.get("armed",false)
	var there: Plan = facility.plan(int(data.level))
	var here: Vector3 = record.actor.global_position
	# Der Rat hat es nicht eilig.
	var speed := 3.4 if _council(record) else 5.6
	if wish=="raus":
		_go_home(record,delta,now,there,here)
		return true
	if wish=="aus" and not armed:
		set_off(record,"raus",randf_range(2.0,6.0))
		return true
	if int(data.level)==1:
		_to_lift(record,delta,now,there.place(there.spots.silo),speed,2)
		return true
	if int(data.level)!=2:
		data.erase("bomb")
		return false
	var left: float = float(facility.run.nuke)-now
	if armed and wish=="an" and not _council(record) and left<62.0:
		# Wer nicht verschwinden kann, sieht zu, dass er wegkommt.
		set_off(record,"raus")
		return true
	var bomb: Vector3 = there.place(there.spots.warhead)
	if armed!=(wish=="an"):
		var job: Array = _hands.get(wish,[0.0,-1,0.0])
		if here.distance_to(bomb)>2.2:
			if int(job[1])!=int(record.id) and now-float(job[2])<1.0 and here.distance_to(bomb)<7.0:
				world.extras.stand(record,delta,"")
			else:
				crew.walk(record,delta,bomb,speed,"")
			return true
		if now-float(job[2])>1.0:
			job = [0.0,record.id,now]
			facility.noise(&"heist_keypad_beep",bomb,30.0,0.0)
		if int(job[1])==int(record.id):
			job[0] += delta
			job[2] = now
			_hands[wish] = job
			if float(job[0])>=float(WORK[wish]):
				_hands.erase(wish)
				facility.set_armed(wish=="an","rat" if _council(record) else str(data.row.name))
		world.extras.stand(record,delta,"Repariert Sicherheitstechnik")
		return true
	_guard(record,delta,now,there,here)
	return true


## Steht Wache rund um den Sprengkopf und behält die Tür im Auge.
func _guard(record: Dictionary, delta: float, now: float, there: Plan, here: Vector3) -> void:
	var data: Dictionary = record.data
	if not data.has("post") or now>float(data.post_turn):
		var cell := there.somewhere(there.spots.warhead,1,5)
		data.post = there.place(cell) if cell.x>=0 else here
		data.post_turn = now+randf_range(9.0,18.0)
	if here.distance_to(data.post)>1.4:
		crew.walk(record,delta,data.post,2.4,"")
		return
	record.actor.armed = true
	var door: Vector3 = there.place(there.spots.lift)-here
	record.actor.rotation.y = lerp_angle(record.actor.rotation.y,atan2(-door.x,-door.z),minf(1.0,delta*3.0))
	world.extras.stand(record,delta,"")


func _to_lift(record: Dictionary, delta: float, now: float, spot: Vector3, speed: float, level: int) -> void:
	var data: Dictionary = record.data
	if record.actor.global_position.distance_to(spot)>3.0:
		data.erase("lift_at")
		crew.walk(record,delta,spot,speed,"")
		return
	world.extras.stand(record,delta,"")
	if not data.has("lift_at"):
		data.lift_at = now+2.4
		facility.noise(&"facility_door",spot,22.0,0.0)
	elif now>float(data.lift_at):
		move(record,level)


## Mit dem Aufzug auf die andere Ebene
func move(record: Dictionary, level: int) -> void:
	var data: Dictionary = record.data
	var there: Plan = facility.plan(level)
	var at: Vector2i = there.spots.lift if level==2 else there.spots.silo
	var cell := there.somewhere(at,0,2)
	record.actor.global_position = there.place(cell if cell.x>=0 else at)+Vector3.UP*0.03
	data.level = level
	for key in ["path","goal","aim","flee","foe","prize","been","lift_at","post","trail","catch"]:
		data.erase(key)


func _go_home(record: Dictionary, delta: float, now: float, there: Plan, here: Vector3) -> void:
	var data: Dictionary = record.data
	if int(data.level)==2:
		_to_lift(record,delta,now,there.place(there.spots.lift),6.0,1)
		return
	if not facility.run.get("armed",false) or data.side in ["forscher","d"]:
		data.erase("bomb")
		return
	if not data.has("way_back"):
		data.way_back = crew.aims._way_out(record)
	if not (data.way_back as Vector3).is_finite():
		data.erase("bomb")
	elif here.distance_to(data.way_back)>2.6:
		crew.walk(record,delta,data.way_back,6.0,"")
	else:
		facility.noise(&"facility_door",here,26.0,2.0)
		facility.dismiss(record.id)


## Kurz vor dem Knall ist der Rat weg, samt Leibwache.
func vanish() -> void:
	var spots := []
	for record in crew.locals():
		if is_instance_valid(record.actor) and record.actor.health>0 and _council(record) and record.data.has("bomb"):
			spots.append(record.actor.global_position)
			facility.dismiss(record.id)
	if not spots.is_empty():
		facility.tell(&"_blink",[PackedVector3Array(spots)])
