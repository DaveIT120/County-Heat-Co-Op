extends Node3D
## Wer in der Anlage lebt, wacht, einmarschiert und jagt (facility.gd). Der Host denkt, gehen über extras an alle.
## Seiten: "objekt" gegen jeden, "stiftung" (Wachen, Einheiten, Rat), "gruppe/<Nr>" (Eindringlinge), "d" (Häftlinge).

const Plan := preload("res://facility/plan.gd")
const Teams := preload("res://facility/teams.gd")
const Beast := preload("res://facility/beast.gd")
const Looks := preload("res://gang_looks.gd")
const Props := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")
const Citizen := preload("res://city_resident.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Aims := preload("res://facility/aims.gd")
const Kits := preload("res://facility/kits.gd")
const Breeds := preload("res://facility/breeds.gd")
const Response := preload("res://facility/response.gd")
const Warhead := preload("res://facility/warhead.gd")
## So nah darf jemand einer Kreatur kommen, die gerade die anderen befreit
const AWAY := 10.0
const KINDS := [&"anlage_forscher",&"anlage_objekt",&"anlage_einheit",&"anlage_gruppe",&"anlage_wache",&"anlage_rat",&"anlage_dklasse"]
const HIT := {&"smg":9,&"bullpup":11,&"pistol":15,&"revolver":26,&"pump":30,&"tube":24,&"break":36,&"carbine":14,&"rifle":17,&"lever":28,&"bolt":44,&"belt":10,&"mounted":16}
const CRY := {
	"wache":["D-Klasse außerhalb der Zelle!","Auf den Boden! Sofort!","Kontakt! Feuer frei!"],
	"einheit":["Ziel gesichtet.","Kontakt voraus. Feuer frei.","Waffe! Er hat eine Waffe!"],
	"gruppe":["Alles mitnehmen, keiner bleibt übrig!","Da drüben bewegt sich was!","Die Anlage gehört jetzt uns!"],
	"hilfe":["Hier, nimm. Und dann lauf.","Du gehörst nicht hierher. Wir auch nicht."],
	"d":["Lasst mich hier raus!","Nicht hinsehen! Nicht hinsehen!","Es ist noch da drin!","Ich will nach Hause."],
	"gierig":["Meins! Das hab ich zuerst gesehen!","Wenn ich schon sterbe, dann reich.","Pfoten weg, das ist meine Beute!"],
	"wild":["Endlich schlage ich mal zurück!","Komm her! Komm doch her!","Heute gibt es keine Wärter mehr!"],
	"wahn":["Es singt! Hört ihr das auch?","Ich lass sie alle raus. Alle!","Welcher Knopf macht wohl das Licht aus?"],
	"held":["Bleib bei mir, wir schaffen das!","Hinter dir! Ich übernehme das.","Zusammen kommen wir hier raus."],
	"schlau":["Leise. Ich bin gleich weg hier.","Zwei Jahre hab ich das geplant.","Hier war ich noch nicht."],
	"suche":["Sackgasse. Schon wieder.","Zu. Natürlich ist die zu.","Hier waren wir doch schon!","Irgendwo muss es doch rausgehen."],
	"raus":["Hier geht es raus! Hier!","Ich sehe Licht. Ich sehe Licht!"],
	"neid":["Gib mir die Waffe!","Die Knarre gehört jetzt mir."],
	"gefolge":["Ich komme mit dir. Du siehst aus, als wüsstest du, was du tust.","Zusammen schaffen wir das. Ich halte dir den Rücken frei.","Allein sterbe ich hier drin. Darf ich mit?"],
	"schutz":["Weg von ihm!","Lasst ihn in Ruhe!"],
	"enttaeuscht":["Du hättest uns helfen können. Ich gehe allein.","Vergiss es. Dir traue ich nicht mehr."],
	"halt":["Stehen bleiben! Hände hoch!","D-Klasse, keine Bewegung!","Auf die Knie, dann passiert dir nichts."],
	"evak":["Abmarsch. Alle bleiben hinter mir.","Wir gehen raus. Zusammenbleiben!"],
	"befreier":["Orange? Du gehörst jetzt zu uns. Mitkommen!","Die Stiftung ist erledigt. Wir holen euch hier raus.","Bleib dicht hinter uns, dann lebst du."],
	"befreit":["Endlich! Ich folge euch überallhin.","Raus hier, egal mit wem!"],
	"ergeben":["Nicht schießen! Ich ergebe mich!","Schon gut, schon gut! Hände sind oben."],
	"frei":["Der Wärter ist tot. Lauft!","Nichts wie weg hier!"],
	"forscher":["Das stand so nicht im Protokoll.","Ich habe eine Familie. Und einen Doktortitel.","Wo bleibt denn die Sicherheit?","Ruhig bleiben. Ausgang suchen. Ruhig bleiben."],
	"rettung":["Gott sei Dank, Sicherheit! Nehmen Sie mich mit!","Endlich! Bringen Sie mich hier raus!"],
	"petze":["Wache! Hier drüben ist noch einer!","Da ist er! Nehmt den, nicht mich!","Ich hab nichts gemacht, der da war es!"],
}

## Alle Häftlinge wollen raus, und keiner weiß, wo es rausgeht: Sie laufen dahin, wo sie noch nicht waren (_search), rütteln
## an Türen und erkennen einen Ausgang erst, wenn sie davorstehen. Wie sie dabei sind (Gewicht): angst rennt vor allem weg,
## gierig bückt sich nach allem, wahn drückt jeden Knopf und lässt Kreaturen frei, held bleibt bei einem Spieler, schlau
## sucht am gründlichsten, petze ruft die Wachen. wild wird man erst mit einer Waffe in der Hand, und auch dann selten.
const NATURES := {"angst":26,"gierig":18,"wahn":14,"held":12,"schlau":20,"petze":10}
const FISTS := [&"bat",&"pan",&"cleaver",&"machete",&""]

## Womit sich die Maske tarnt
const MASKS := [&"first_aid",&"cash_bundle",&"card_3",&"grenade",&"stim_speed",&"bandage",&"card_2"]

var world: Node3D
var facility: Node3D
## Augen, Kopf auf: id -> 0..1, auf jedem Rechner weich nachgezogen
var _open := {}
var aims := Aims.new()
var breeds := Breeds.new()
var response := Response.new()
var warhead := Warhead.new()
var _peek := {}


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	facility = home
	name = "Besatzung"
	aims.setup(world,facility,self)
	breeds.setup(world,facility,self)
	response.setup(world,facility,self)
	warhead.setup(world,facility,self)
	for kind: StringName in KINDS:
		world.extras.brains[kind] = _think
		world.extras.deaths[kind] = _dead


func locals() -> Array:
	return world.extras.live().filter(func(record): return record.kind in KINDS)


func clear() -> void:
	for record in locals():
		if not record.data.has("hold"):
			facility.dismiss(record.id)
	_peek.clear()
	_fallen.clear()
	aims.reset()
	warhead.reset()


# ---------------------------------------------------------------- Aufstellen (Host)

func _spawn(kind: StringName, side: String, level: int, at: Vector3, row: Dictionary, extra := {}) -> Dictionary:
	var seed_value: int = extra.get("seed",randi())
	var guns: Array = row.get("guns",[])
	var gun: StringName = guns.pick_random() if not guns.is_empty() else &""
	var tool := &""
	if gun!=&"" and not Catalog.WEAPONS.has(gun):
		tool = gun
		gun = &""
	var life := roundi(float(row.life)*float(facility.run.get("hard",1.0)))
	var meta := {"stash_guard":true,"villain":true,"canal":true,"anlage":str(extra.get("id",side))}
	if extra.has("wesen"):
		meta.wesen = extra.wesen
	if kind in [&"anlage_objekt",&"anlage_einheit",&"anlage_gruppe",&"anlage_rat"] and side!="klein":
		# Sonst kippt jeder nach dem ersten Treffer um, egal wie viel Leben in teams.gd steht (city_resident.gd receive_shot)
		meta.tough = true
	if str(extra.get("id",""))=="objekt/457":
		meta.fireproof = true
	if "schild" in row.get("traits",[]):
		meta.front_shield = true
	# Kleidung und Ausrüstung zieht kits.gd an; die Zufallszahl bestimmt, welches Mitglied des Trupps es ist.
	var worn: Dictionary = extra.get("appearance",{})
	var look := {"title":row.name,"sidearm":gun,"seed":seed_value,"health":life,"voice":extra.get("voice",["bande_1","bande_2","bande_3","mann_2"][seed_value%4]),"meta":meta,"appearance":worn}
	for key in ["outfit","dyes"]:
		if extra.has(key):
			look[key] = extra[key]
	return world.extras.spawn(kind,at+Vector3.UP*0.03,randf()*TAU,look,{"side":side,"level":level,"row":row,"id":str(extra.get("id","")),"tool":tool,"next":0.0,"ready":world.clock.seconds()+1.0,"stage":"","since":0.0,"life":life,"mood":int(row.get("mood",0)),"revive":"unsterblich" in row.get("traits",[])})


func object(id: String, level: int, at: Vector3) -> Dictionary:
	var row: Dictionary = {}
	for entry in Teams.OBJECTS:
		if entry.id==id:
			row = entry
	if row.is_empty():
		return {}
	var extra := {"id":"objekt/"+id,"wesen":row.size,"appearance":{},"voice":["mann_1","mann_2","frau_1","frau_2"].pick_random()}
	var made := _spawn(&"anlage_objekt","objekt",level,at,row,extra)
	if not made.is_empty():
		breeds.born(made,id)
	return made


## 131: zwei harmlose Äuglein, die einem nachlaufen und 173 anstarren
func pod(level: int, at: Vector3) -> Dictionary:
	var row: Dictionary = Teams.OBJECTS.filter(func(entry): return entry.id=="131")[0]
	return _spawn(&"anlage_objekt","klein",level,at,row,{"id":"klein/131","wesen":row.size,"appearance":{},"voice":"frau_1"})


## Wen 049 zusammengeflickt hat
func patient(level: int, at: Vector3) -> Dictionary:
	return _spawn(&"anlage_gruppe","gruppe/049",level,at,{"name":"Geheilter","life":130,"speed":2.9,"traits":[],"guns":[&""],"mood":0},{"id":"patient","appearance":{},"outfit":{&"shirt":&"d_shirt",&"pants":&"d_pants"},"voice":["mann_1","mann_2"].pick_random()})


func squad(kind: StringName, side: String, level: int, at: Vector3, row: Dictionary, count := 0) -> Array:
	var made := []
	var there: Plan = facility.plan(level)
	var base := randi_range(0,200000)*4
	for i in (count if count>0 else randi_range(row.count[0],row.count[1])):
		var spot := there.somewhere(there.cell_of(at),0,3) if i>0 else there.cell_of(at)
		if spot.x>=0:
			made.append(_spawn(kind,side,level,there.place(spot),row,{"seed":base+i,"id":"%s/%s" % ["einheit" if side=="stiftung" else "gruppe",row.name]}))
	made = made.filter(func(record): return not record.is_empty())
	if not made.is_empty():
		aims.muster(made)
	return made


const DOCTORS := ["Weber","Lindqvist","Okafor","Brandt","Moreau","Ishikawa","Novak","Alvarez","Petrov","Sommer","Kaya","Hartmann"]


## Forscher: weißer Kittel, keine Waffe, manchmal ein Ausweis.
func scientist(level: int, at: Vector3) -> Dictionary:
	var made := _spawn(&"anlage_forscher","forscher",level,at,{"name":"Dr. %s" % DOCTORS.pick_random(),"life":80,"speed":4.6,"traits":[],"guns":[]},{"id":"forscher","appearance":{},"voice":["mann_1","mann_2","frau_1","frau_2"].pick_random()})
	if not made.is_empty() and randf()<0.6:
		made.data.sack = [[&"card_2" if randf()<0.55 else &"card_3",1,{}]]
	return made


func guard(level: int, at: Vector3) -> Dictionary:
	return _spawn(&"anlage_wache","stiftung",level,at,{"name":"Wache","guns":[&"police_smg",&"pistol",&"pump_shotgun",&"light_carbine"],"life":110,"speed":4.0,"traits":[]},{"id":"wache"})


func prisoner(level: int, at: Vector3, nature := "", gun := &"", old := {}) -> Dictionary:
	if nature=="":
		var dice := randi()%100
		for id: String in NATURES:
			dice -= int(NATURES[id])
			if dice<0:
				nature = id
				break
	var guns := []
	if gun!=&"":
		guns = [gun]
	elif nature=="wild":
		guns = FISTS
	var extra := {"id":"d","appearance":{},"outfit":{&"shirt":&"d_shirt",&"pants":&"d_pants",&"shoes":&"white_sneakers"},"voice":["mann_1","mann_2","frau_1","frau_2"].pick_random()}
	if not old.is_empty():
		extra.voice = old.look.voice
		extra.seed = old.look.seed
	var made := _spawn(&"anlage_dklasse","d",level,at,{"name":"Häftling D-%d" % randi_range(1000,9999) if old.is_empty() else str(old.look.title),"life":85,"speed":5.2,"traits":[],"guns":guns},extra)
	for key in ["sack","been","tried","party","trust","asked"]:
		if not old.is_empty() and old.data.has(key):
			made.data[key] = old.data[key]
	made.data.armed = gun!=&""
	made.data.nature = nature
	made.data.stubborn = randf()<0.35
	return made


func council(level: int, at: Vector3, row: Dictionary) -> void:
	var made := [_spawn(&"anlage_rat","stiftung",level,at,row,{"id":"rat/"+str(row.name),"voice":["bodyguard","boss_2","boss_f"].pick_random()})]
	made.append_array(squad(&"anlage_einheit","stiftung",level,at,Teams.UNITS[0],3))
	# Erst im Bunker, dann zu Fuß zum Sprengkopf
	var wait := maxf(0.0,float(facility.run.get("breach",0.0))-facility.now())+randf_range(12.0,40.0)
	for record in made:
		if not record.is_empty():
			warhead.set_off(record,"an",wait)
			record.data.stay = record.actor.global_position


# ---------------------------------------------------------------- Sehen, gehen, Türen

func _clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).is_empty()


## Mit denen, die sie freilassen, legen sich Kreaturen nicht an, und umgekehrt.
static func truce(side: String) -> bool:
	var row: Dictionary = Teams.GROUPS[int(side.trim_prefix("gruppe/"))] if side.begins_with("gruppe/") and side!="gruppe/049" else {}
	return row.get("aim","")=="freilassen" or row.get("pakt",false)


func _enemy(record: Dictionary, side: String) -> bool:
	var mine: String = record.data.side
	if side=="klein" or mine=="klein":
		return false
	var nature: String = record.data.get("nature","")
	if nature=="wild":
		return true
	if mine==side:
		return false
	if mine=="objekt" and truce(side) or side=="objekt" and truce(mine):
		return false
	if mine=="forscher":
		return side=="objekt" or side.begins_with("gruppe")
	if side=="forscher":
		return mine=="objekt" or mine.begins_with("gruppe") and (int(record.data.mood)==0 or record.data.row.get("aim","")=="befreien" and not record.data.row.get("retter",false))
	if mine=="d" and side=="stiftung":
		return true
	if int(record.data.mood)>0 and side=="d":
		return record.data.has("anger")
	return mine!="d" or side=="objekt"


func _feet(foe: Node3D) -> Vector3:
	return foe.global_position if foe is Citizen else foe.global_position-Vector3.UP*0.92


func _target(record: Dictionary, reach: float) -> Node3D:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	if actor.health<int(data.life):
		if actor.last_attacker>0:
			data.anger = actor.last_attacker
			if data.side=="stiftung":
				aims.struck(record,int(actor.last_attacker))
		data.life = actor.health
	var eye := actor.global_position+Vector3.UP*1.5
	var best: Node3D = null
	var gap := reach
	if data.has("anger") and data.side=="d" or world.clock.seconds()<float(data.get("envy",0.0)) or _enemy(record,"d"):
		if data.get("nature","")=="wild":
			gap = minf(reach,11.0)
		for player: CharacterBody3D in facility.inside():
			if player.health<=0 or facility.level_at(player.global_position)!=int(data.level) or not aims.shoots(record,player):
				continue
			var there := eye.distance_to(player.global_position)
			var sneaky := 0.55 if player._crouched and player.velocity.length()<4.0 and not facility.lit(player) else 1.0
			if there<gap*sneaky and _clear(eye,player.global_position+Vector3.UP*0.45):
				gap = there
				best = player
	# Spieler sind auch nur Leute: Getroffen wird, wer am nächsten ist.
	for other in facility.near(actor.global_position,reach if data.side=="objekt" else minf(reach,20.0)):
		if other.actor==actor or other.actor.health<=0 or not _enemy(record,other.data.get("side","")) and not (data.side=="forscher" and other.data.get("nature","")=="wild") or aims.spares(record,other):
			continue
		var there := eye.distance_to(other.actor.global_position)
		if there<gap and _clear(eye,other.actor.global_position+Vector3.UP*1.3):
			gap = there
			best = other.actor
	return best


## Weg über die Felder. Steht eine verschlossene Tür im Weg, schließen Leute mit Ausweis auf, und Kreaturen treten sie ein.
func walk(record: Dictionary, delta: float, goal: Vector3, speed: float, label: String) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var there: Plan = facility.plan(int(data.level))
	goal.y = there.base.y+0.03
	var here := actor.global_position
	var target := goal
	if data.side not in ["objekt","klein"]:
		speed = _pace(data,speed,delta,now)
	elif response.bound(data) and data.id.trim_prefix("objekt/") not in Breeds.IDS:
		speed *= 0.4
	if here.distance_to(goal)>2.4:
		if now>=float(data.get("repath",0.0)) or data.get("path",PackedVector3Array()).is_empty():
			data.repath = now+0.7+randf()*0.5
			data.path = there.path(here,goal)
		var path: PackedVector3Array = data.path
		while not path.is_empty() and Vector2(path[0].x-here.x,path[0].z-here.z).length()<0.6:
			path = path.slice(1)
		data.path = path
		if not path.is_empty():
			target = path[0]
			_doors(record,there,path,now)
	target.y = here.y+clampf(there.base.y+0.03-here.y,-0.1,0.1)
	var motion := actor.walk_to(target,speed,delta)
	record.label = label
	record.seated = false
	record.lying = false
	actor.pose(delta,motion,label,false)


## Leute rennen, wenn es eilt (ab Tempo 5), aber nicht ewig: Nach etwa sieben Sekunden geht ihnen die Luft aus.
func _pace(data: Dictionary, speed: float, delta: float, now: float) -> float:
	var idle := now-float(data.get("breath_at",now))
	data.breath_at = now
	var air := minf(1.0,float(data.get("breath",1.0))+(maxf(0.0,idle-delta)/7.0))
	if speed<5.0 or data.get("winded",false):
		air = minf(1.0,air+delta/7.0)
		if air>0.6:
			data.winded = false
		data.breath = air
		return minf(speed,4.6)
	air -= delta/7.0
	data.breath = air
	if air<=0.0:
		data.winded = true
	var traits: Array = data.row.get("traits",[])
	return 9.6 if "flink" in traits else 6.6 if "schwer" in traits else 8.4 if data.side!="stiftung" else 8.8


func _doors(record: Dictionary, there: Plan, path: PackedVector3Array, now: float) -> void:
	# Auch die Tür, in deren Rahmen er schon steht: Der Weg fängt erst dahinter an.
	var ahead := PackedVector3Array([there.place(there.cell_of(record.actor.global_position))])
	ahead.append_array(path.slice(0,2))
	for step in ahead.size():
		var cell := there.cell_of(ahead[step])
		if not there.door_at.has(cell):
			continue
		var door: Dictionary = there.doors[there.door_at[cell]]
		# Aus der eigenen Zelle bricht keiner von allein aus. Von außen kommen Kreaturen aber hinein.
		if door.kind=="halt" and (record.data.side!="objekt" or there.chambers.any(func(chamber): return chamber.door==door.id and chamber.area.has_point(there.cell_of(record.actor.global_position)))):
			continue
		if facility.is_open(there.depth,door.id) or record.actor.global_position.distance_to(ahead[step])>2.9:
			continue
		var data: Dictionary = record.data
		if data.side!="objekt":
			if data.side!="d":
				facility.open_door(there.depth,door.id,"")
				facility.shut_later(there.depth,door.id)
			elif int(door.card)==0 or data.has("escort"):
				facility.open_door(there.depth,door.id,"")
			return
		if int(data.get("breaking",-1))!=int(door.id):
			data.breaking = door.id
			data.broken_at = now+(0.9 if data.id in ["objekt/682","objekt/096","objekt/250"] else 2.6 if int(door.card)==0 and door.kind!="halt" else 6.0)
			data.bang = 0.0
		if now>float(data.bang):
			data.bang = now+0.9
			record.actor.strike = 0.3
			world.extras.flash(record,8)
			facility.noise(&"facility_bang",ahead[step],34.0,3.0)
		if now>float(data.broken_at):
			data.breaking = -1
			facility.open_door(there.depth,door.id,"kaputt")
		return


func _roam(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	if data.side=="objekt" and aims.rampage(record,delta,now):
		return
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,"")
		return
	if not data.has("goal") or now>float(data.get("goal_until",0.0)) or record.actor.global_position.distance_to(data.goal)<1.4:
		var there: Plan = facility.plan(int(data.level))
		var cell := Vector2i(-1,-1)
		# Jäger ziehen grob zu den Spielern, sonst passiert in den leeren Gängen nichts.
		var prey: Array = facility.inside().filter(func(player): return player.health>0 and facility.level_at(player.global_position)==int(data.level))
		var victims: Array = []
		if data.side=="objekt" and randf()<0.9:
			# Kreaturen ziehen dorthin, wo noch jemand lebt
			victims = facility.cast().filter(func(other): return other.actor.health>0 and other.data.get("side","") not in ["objekt","klein"] and int(other.data.level)==int(data.level) and other.actor.global_position.distance_to(record.actor.global_position)<110.0)
			if not victims.is_empty() and not prey.is_empty() and randi()%(victims.size()+prey.size())<prey.size():
				victims.clear()
		if not victims.is_empty():
			cell = there.somewhere(there.cell_of(victims.pick_random().actor.global_position),0,3)
		elif not prey.is_empty() and data.side!="d" and data.side!="klein" and randf()<float(facility.run.get("hunt",0.45)):
			var player: Node3D = prey.pick_random()
			cell = there.somewhere(there.cell_of(player.global_position),2,9)
		if cell.x<0:
			cell = there.somewhere(there.cell_of(record.actor.global_position),4,16)
		data.goal = there.place(cell) if cell.x>=0 else record.actor.global_position
		data.goal_until = now+14.0
		data.pause = now+randf_range(0.0,2.5)
	walk(record,delta,data.goal,float(data.row.speed)*(0.5 if data.side not in ["d","objekt"] else 0.8 if data.side=="d" else clampf(3.6/maxf(1.0,float(data.row.speed)),0.5,1.0)),"")


# ---------------------------------------------------------------- Denken

func _think(record: Dictionary, delta: float) -> void:
	if record.data.has("hold"):
		_human(record,delta)
		return
	if not facility.run.get("on",false):
		world.extras.stand(record,delta,"")
		return
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	if int(data.level)<4 and actor.global_position.y<facility.plan(int(data.level)).base.y-5.0:
		actor.suffer(9999,actor.global_position,0)
		return
	if data.has("frozen") and world.clock.seconds()<float(data.frozen):
		return
	if data.side=="klein":
		if data.id=="klein/131":
			_follow(record,delta)
		else:
			breeds.small(record,delta)
	elif record.kind==&"anlage_objekt":
		_object(record,delta)
	else:
		_human(record,delta)


func _human(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var row: Dictionary = data.row
	var traits: Array = row.get("traits",[])
	var now: float = world.clock.seconds()
	if data.has("hold"):
		# Festnahme am Haupteingang: nur zielen
		actor.armed = true
		if is_instance_valid(data.hold):
			actor.response_look = data.hold.global_position+Vector3.UP*0.2
		world.extras.stand(record,delta,"")
		return
	if now>=float(data.get("look",0.0)):
		data.look = now+0.3+randf()*0.2
		var foe := _target(record,34.0 if "weit" in traits or "elite" in traits else 26.0)
		if foe:
			if not is_instance_valid(data.get("foe")):
				_cry(record)
			data.foe = foe
			data.lost = now
			data.trail = _feet(foe)
		elif now-float(data.get("lost",-99.0))>6.0:
			data.foe = null
		if "sanitaeter" in traits and now>float(data.get("heal",0.0)):
			_heal(record,now)
	var foe: Node3D = data.get("foe") if is_instance_valid(data.get("foe")) else null
	if foe and foe.health<=0:
		foe = null
		data.foe = null
	if foe is CharacterBody3D and not foe is Citizen and not aims.shoots(record,foe):
		# Hat die Waffe weggesteckt
		foe = null
		data.foe = null
	var nature: String = data.get("nature","")
	if data.get("jailed",false):
		# Noch eingesperrt: wartet an der Gittertür
		if now<float(facility.run.get("breach",0.0)):
			world.extras.stand(record,delta,"")
			return
		data.jailed = false
	if data.has("bomb") and foe==null and not data.has("captive") and warhead.work(record,delta,now):
		actor.response_look = Vector3.INF
		return
	if data.has("task") and response.work(record,delta,now,foe):
		return
	if data.side in ["d","forscher"] and aims.led(record,delta,now,foe):
		return
	if data.side=="d" and aims.party(record,delta,now,foe):
		return
	if data.side=="d" and foe is Citizen and not data.get("armed",false) and nature!="wild" and actor.global_position.distance_to(foe.global_position)<2.1 and not str(foe.get_meta("anlage","")).begins_with("objekt/") and data.get("stubborn",false):
		# In die Enge getrieben: schlägt zu
		_strike(record,foe,14,1.0)
	# Ohne Waffe kämpft nur, wer wild ist oder sich gerade wehrt; vor Kreaturen rennt jeder.
	var brave: bool = nature=="wild" or data.get("armed",false) or foe is CharacterBody3D and not foe is Citizen
	if data.side=="forscher" or data.side=="d" and not (foe and brave and not (foe is Citizen and str(foe.get_meta("anlage","")).begins_with("objekt/"))):
		actor.armed = false
		if foe:
			var away := actor.global_position+(actor.global_position-foe.global_position).slide(Vector3.UP).normalized()*7.0
			var there: Plan = facility.plan(int(data.level))
			if not data.has("flee") or now>float(data.flee_until):
				var cell := there.somewhere(there.cell_of(away),0,6)
				data.flee = there.place(cell) if cell.x>=0 else away
				data.flee_until = now+2.0
			walk(record,delta,data.flee,6.4,"")
			if randf()<delta*0.3:
				_cry(record)
		elif data.side=="forscher":
			aims.scientist(record,delta,now)
		else:
			if not _grab(record,delta,now):
				_mischief(record,delta,nature,now)
		return
	if not foe:
		actor.armed = false
		actor.response_look = Vector3.INF
		if aims.act(record,delta,now):
			pass
		elif int(data.mood)==1:
			_help(record,delta,now)
		else:
			_roam(record,delta)
		return
	var there := _feet(foe)
	var gap := actor.global_position.distance_to(there)
	actor.response_look = there+Vector3.UP*1.15
	if now-float(data.lost)>0.8 and not data.get("firing",false):
		actor.armed = true
		walk(record,delta,data.trail,maxf(5.0,float(row.speed)),"")
		return
	_tricks(record,foe,there,gap,now)
	if gap<1.7:
		_strike(record,foe,24 if data.tool==&"" else 38,1.1)
		world.extras.stand(record,delta,"")
	elif data.tool!=&"" or record.look.sidearm==&"":
		walk(record,delta,there,float(row.speed)*1.15,"")
	else:
		_shoot(record,delta,foe,there,gap,now)


## Was Häftlinge treiben, wenn gerade keiner hinter ihnen her ist.
func _mischief(record: Dictionary, delta: float, nature: String, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var here := actor.global_position
	var there: Plan = facility.plan(int(data.level))
	if now>float(data.get("chat",0.0)):
		data.chat = now+randf_range(9.0,24.0)
		if nature!="petze" and nature!="angst" and facility.someone_near(here,14.0):
			_cry(record)
	match nature if not data.has("party") else "":
		"wahn":
			if now>float(data.get("prank",0.0)):
				data.prank = now+randf_range(12.0,26.0)
				var near: Array = there.doors.filter(func(door): return there.place(door.cell).distance_to(here)<16.0)
				var cells: Array = near.filter(func(door): return door.kind=="halt" and not facility.is_open(there.depth,door.id))
				var knobs: Array = near.filter(func(door): return door.kind=="knopf")
				if not cells.is_empty() and now>float(facility.run.get("breach",0.0)) and randf()<0.35:
					data.lever = [cells.pick_random().id,"kaputt"]
				elif randf()<0.12:
					facility.blackout(9.0)
					world.extras.say(record,CRY.wahn[2],2.6)
				elif not knobs.is_empty():
					data.lever = [knobs.pick_random().id,""]
				data.lever_until = now+10.0
			if data.has("lever"):
				var door: Dictionary = there.doors[data.lever[0]]
				var spot := there.place(door.cell)-Vector3(door.way.x,0,door.way.y)*1.6
				if now>float(data.lever_until):
					data.erase("lever")
				elif here.distance_to(spot)<1.6:
					if data.lever[1]=="kaputt":
						facility.open_door(there.depth,door.id,"kaputt")
						facility.noise(&"facility_bang",spot,50.0,4.0)
						world.extras.say(record,CRY.wahn[1],2.6)
					else:
						facility._press(there.depth,door.id)
					data.erase("lever")
				else:
					walk(record,delta,spot,5.0,"")
					return
			elif int(now*0.4+record.id)%3==0:
				# Dreht sich im Kreis und lacht
				world.extras.stand(record,delta,"")
				actor.rotation.y += delta*5.0
				return
		"petze":
			var victim := _next_player(record)
			if victim and now>float(data.get("tattle",0.0)) and here.distance_to(victim.global_position)<15.0 and _clear(here+Vector3.UP*1.5,victim.global_position+Vector3.UP*0.45):
				data.tattle = now+22.0
				world.extras.say(record,CRY.petze.pick_random(),2.8)
				for other in facility.near(here,45.0):
					if other.data.get("side","")=="stiftung" and not is_instance_valid(other.data.get("foe")):
						other.data.goal = _feet(victim)
						other.data.goal_until = now+14.0
						other.data.pause = 0.0
	_search(record,delta,nature,now)


## Der Weg nach draußen, durch Ausprobieren: Ziel ist immer das Feld in der Nähe, auf dem man am seltensten war. Kommt ein
## Ausgang in Sicht, geht es darauf zu. Hebel werden umgelegt, weil sie da sind.
func _search(record: Dictionary, delta: float, nature: String, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var here := actor.global_position
	var there: Plan = facility.plan(int(data.level))
	if int(data.level)!=1:
		_roam(record,delta)
		return
	var been: Dictionary = data.get_or_add("been",{})
	var spot := there.cell_of(here)
	var block := Vector2i(spot.x/3,spot.y/3)
	if data.get("block",Vector2i(-9,-9))!=block:
		data.block = block
		been[block] = int(been.get(block,0))+1
	if not data.has("exit") and now>float(data.get("glance",0.0)):
		data.glance = now+0.8
		for key: String in ["manhole","train","gate"]:
			if there.spots.has(key) and not data.get_or_add("tried",{}).has(key):
				var way_out := there.place(there.spots[key])
				if here.distance_to(way_out)<(13.0 if nature=="schlau" else 8.0) and _clear(here+Vector3.UP*1.5,way_out+Vector3.UP*1.4):
					data.exit = key
					world.extras.say(record,CRY.raus.pick_random(),2.6)
					# Wer es hört, kommt mit
					for other in facility.near(here,14.0):
						if other.data.get("side","")=="d" and not other.data.has("exit") and not other.data.get_or_add("tried",{}).has(key):
							other.data.exit = key
		for i in there.spots.power.size():
			if i not in facility.run.get("power",[]) and here.distance_to(there.place(there.spots.power[i]))<2.8 and randf()<0.5:
				facility._ask_power(i)
	if data.has("exit"):
		_leave(record,delta,there,now)
		return
	if not data.has("aim") or now>float(data.aim_until) or here.distance_to(data.aim)<1.4:
		if data.has("aim") and here.distance_to(data.aim)>3.0:
			# Kam nicht hin: verschlossen oder verbaut
			been[Vector2i(there.cell_of(data.aim).x/3,there.cell_of(data.aim).y/3)] = 9
			if facility.someone_near(here,12.0) and randf()<0.3:
				world.extras.say(record,CRY.suche.pick_random(),2.4)
		var best := Vector2i(-1,-1)
		var rating := INF
		for attempt in (14 if nature=="schlau" else 7):
			var cell := there.somewhere(spot,3,13)
			if cell.x>=0:
				var value := float(been.get(Vector2i(cell.x/3,cell.y/3),0))+randf()*(0.4 if nature=="schlau" else 1.1)
				if value<rating:
					rating = value
					best = cell
		data.aim = there.place(best) if best.x>=0 else here
		data.aim_until = now+15.0
		data.pause = now+(randf_range(0.0,1.6) if randf()<0.4 else 0.0)
	if now<float(data.get("pause",0.0)):
		# Schaut sich um
		world.extras.stand(record,delta,"")
		actor.rotation.y += delta*1.6*(1.0 if int(record.id)%2 else -1.0)
		return
	walk(record,delta,data.aim,4.6 if nature!="angst" else 5.6,"")


## Am Ausgang: Gully aufstemmen dauert, die Bahn braucht Strom, Gate A einen Ausweis. Klappt es nicht, wird weitergesucht.
func _leave(record: Dictionary, delta: float, there: Plan, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var key: String = data.exit
	var way_out := there.place(there.spots[key])
	if actor.global_position.distance_to(way_out)>2.5:
		data.erase("work")
		walk(record,delta,way_out,5.4,"")
		return
	var ready: bool = key=="manhole" or key=="train" and facility.run.get("power",[]).size()>=there.spots.power.size() or key=="gate" and data.get("sack",[]).any(func(loot): return str(loot[0]) in ["card_3","card_4","card_5"])
	if not ready:
		data.get_or_add("tried",{})[key] = true
		data.erase("exit")
		world.extras.say(record,CRY.suche[1],2.4)
		return
	if not data.has("work"):
		data.work = now+(20.0 if key=="manhole" else 8.0)
		data.knock = now
	world.extras.stand(record,delta,"kauert" if key=="manhole" else "")
	if now>float(data.knock):
		data.knock = now+2.8
		facility._loud(actor.global_position,"heist_hatch_slam" if key=="manhole" else "heist_plug")
	if now>float(data.work):
		# Draußen. Ausweise bleiben liegen, sonst fehlen sie den anderen.
		for loot: Array in data.get("sack",[]):
			if str(loot[0]).begins_with("card_"):
				world.field_site.spawn_collectible(loot[0],loot[1],loot[2],actor.global_position+Vector3.UP*0.4)
		facility.noise(&"facility_door",actor.global_position,24.0,0.0)
		facility.gone(str(data.row.name))
		facility.dismiss(record.id)


## Meistens lassen sie liegen, was herumliegt (data.itch: wie oft nicht). Wer dem Spieler folgt, nimmt nur Waffen und Munition.
## Eine zweite Waffe nimmt keiner. Findet einer eine Waffe, hat er sie danach in der Hand, und manchen steigt das zu Kopf.
func _grab(record: Dictionary, delta: float, now: float) -> bool:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var here := actor.global_position
	var greedy: bool = data.get("nature","")=="gierig"
	if now>float(data.get("envy_look",0.0)):
		data.envy_look = now+6.0
		var rich := _next_player(record)
		if rich and rich.has_drawn_firearm() and here.distance_to(rich.global_position)<7.0 and randf()<(0.07 if greedy else 0.025) and data.get("nature","")!="held":
			data.envy = now+14.0
			world.extras.say(record,CRY.neid.pick_random(),2.6)
	var site: Node3D = facility.site_node()
	var ours: bool = data.has("party")
	var held: bool = data.get("armed",false) or data.get("tool",&"")!=&""
	if not data.has("prize") or not site._pickups.has(data.prize):
		data.erase("prize")
		if now<float(data.get("sniff",0.0)):
			return false
		var passed: Dictionary = data.get_or_add("passed",{})
		data.sniff = now+1.5
		var gap := 24.0 if greedy else 13.0
		for id: StringName in site._pickups:
			var thing: Node3D = site._pickups[id]
			if not is_instance_valid(thing) or not str(id).begins_with("dropped_") or absf(thing.global_position.y-here.y)>3.0:
				continue
			var far := thing.global_position.distance_to(here)
			var gun: bool = Catalog.WEAPONS.has(thing.item) or thing.item in FISTS
			if far>=gap or gun and held or ours and not gun and not Catalog.AMMO.has(thing.item) or not gun and data.get("sack",[]).size()>=6 or passed.has(id) and not (ours and passed[id]):
				continue
			if _clear(here+Vector3.UP*1.4,thing.global_position+Vector3.UP*0.3):
				# Einmal hingesehen, einmal entschieden
				if not ours and randf()>float(data.get("itch",0.25 if greedy else 0.07)):
					passed[id] = true
					continue
				gap = far
				data.prize = id
				data.prize_until = now+9.0
	if not data.has("prize"):
		return false
	var thing: Node3D = site._pickups[data.prize]
	if now>float(data.prize_until):
		# Kommt nicht ran
		data.erase("prize")
		data.sniff = now+6.0
		return false
	if thing.global_position.distance_to(here)>1.9:
		walk(record,delta,thing.global_position,5.4,"")
		return true
	var item: StringName = thing.item
	# Steckt es ein. Wer ihn umlegt, bekommt alles zurück.
	data.get_or_add("sack",[]).append([item,thing.quantity,thing.weapon_state.duplicate(true)])
	site._consume_pickup(data.prize,thing.quantity)
	data.erase("prize")
	if greedy:
		world.extras.say(record,CRY.gierig.pick_random(),2.6)
	if not data.get("armed",false) and (Catalog.WEAPONS.has(item) or item in FISTS):
		var nature: String = data.get("nature","")
		if nature!="held" and not ours and randf()<(0.30 if nature in ["gierig","wahn"] else 0.14):
			nature = "wild"
		data.sack = data.sack.filter(func(loot): return loot[0]!=item)
		var fresh := prisoner(int(data.level),here,nature,item,record)
		if not fresh.is_empty():
			fresh.actor.rotation.y = actor.rotation.y
			fresh.actor.health = mini(actor.health,fresh.actor.health)
			fresh.data.life = fresh.actor.health
			if nature=="wild":
				world.extras.say(fresh,CRY.wild.pick_random(),2.6)
		facility.dismiss(record.id)
	return true


func _next_player(record: Dictionary) -> CharacterBody3D:
	var best: CharacterBody3D = null
	for player: CharacterBody3D in facility.inside():
		if player.health>0 and facility.level_at(player.global_position)==int(record.data.level) and (not best or player.global_position.distance_to(record.actor.global_position)<best.global_position.distance_to(record.actor.global_position)):
			best = player
	return best


## Der nächste Mensch, egal ob Spieler oder nicht
func nearest_soul(record: Dictionary, reach: float) -> Node3D:
	var at: Vector3 = record.actor.global_position
	var best: Node3D = null
	var gap := reach
	for player: CharacterBody3D in facility.inside():
		if player.health>0 and facility.level_at(player.global_position)==int(record.data.level) and at.distance_to(player.global_position)<gap:
			gap = at.distance_to(player.global_position)
			best = player
	for other in facility.near(at,reach):
		if other.actor.health>0 and _enemy(record,other.data.get("side","")) and other.data.side!="objekt" and int(other.data.level)==int(record.data.level) and at.distance_to(other.actor.global_position)<gap:
			gap = at.distance_to(other.actor.global_position)
			best = other.actor
	return best


func _cry(record: Dictionary) -> void:
	var data: Dictionary = record.data
	# 2521 hört auch ihnen zu (wonders.gd)
	data.spoke = world.clock.seconds()
	if randf()<0.55:
		return
	var list: Array = CRY.wache if record.kind==&"anlage_wache" else CRY.get(data.get("nature",""),CRY.d) if data.side=="d" else CRY.hilfe if int(data.mood)==1 else CRY.gruppe if record.kind==&"anlage_gruppe" else CRY.forscher if data.side=="forscher" else CRY.einheit
	world.extras.say(record,list.pick_random(),2.6)


func _strike(record: Dictionary, foe: Node3D, damage: int, pause: float) -> void:
	if not foe is Citizen and damage<9999:
		world.characters._hit(record,foe,damage,pause)
		return
	var now: float = world.clock.seconds()
	if now<float(record.data.next):
		return
	record.data.next = now+pause
	record.actor.strike = 0.30
	world.extras.flash(record,8)
	if foe is Citizen:
		foe.suffer(damage+8,record.actor.global_position,0)
	else:
		# Dagegen hilft kein Blocken
		world.field_site.melee._feedback(foe.get_multiplayer_authority(),damage,record.actor.global_position,&"")


func _shoot(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var chest := there+Vector3.UP*1.1
	var free := _clear(actor.global_position+Vector3.UP*1.35,chest)
	data.firing = free
	# Kein Blick aufs Ziel, oder einer der eigenen Leute steht davor: näher heran
	if not free or now<float(data.get("flank",0.0)) and gap>2.5:
		walk(record,delta,there,float(data.row.speed),"")
		return
	actor.armed = true
	var spec: Dictionary = Catalog.weapon(actor.duty_weapon)
	var fast: bool = spec.style in [&"smg",&"bullpup",&"carbine",&"belt",&"mounted"] or actor.duty_weapon==&"full_rifle"
	if now<float(data.ready):
		# Zwischen den Feuerstößen seitlich weiter, damit der Trupp nicht als Zielscheibe steht
		var side := (there-actor.global_position).slide(Vector3.UP).normalized().cross(Vector3.UP)*(1.0 if int(now*0.4+record.id)%2==0 else -1.0)
		var step := actor.global_position+side*1.2
		if gap>16.0:
			walk(record,delta,there,float(data.row.speed)*0.8,"")
		elif "schwer" in data.row.get("traits",[]) or not _clear(actor.global_position+Vector3.UP*0.6,step+Vector3.UP*0.6):
			world.extras.stand(record,delta,"")
		else:
			walk(record,delta,step,2.2,"")
		return
	world.extras.stand(record,delta,"")
	if now<float(data.get("shot_at",0.0)):
		return
	if _own_in_way(record,chest):
		data.shot_at = now+0.25
		data.flank = now+0.9
		return
	var left := int(data.get("left",0))
	if left<=0:
		left = (14 if spec.style==&"belt" else 5) if fast else 1
	left -= 1
	data.left = left
	data.shot_at = now+maxf(0.075,float(spec.get("interval",0.1)))
	if left<=0:
		data.ready = now+(randf_range(0.9,1.5) if fast else randf_range(1.0,1.9))*(0.7 if "elite" in data.row.get("traits",[]) else 0.6 if data.has("party") else 1.0)
	var hurt := int(HIT.get(spec.style,14))
	if spec.style in [&"pump",&"tube",&"break"]:
		hurt = roundi(hurt*lerpf(1.3,0.3,smoothstep(3.0,12.0,gap)))
	hurt = roundi(hurt*float(facility.run.get("hard",1.0)))
	if foe is Citizen:
		var lucky := randf()<(0.9 if data.has("party") else 0.55)
		world.field_site.police_shot(actor,chest+Vector3(randf_range(-0.2,0.2),randf_range(-0.3,0.3),0)*(1.0 if lucky else 4.0),null)
	else:
		world.field_site.police_shot(actor,foe.global_position,foe,null,maxi(1,hurt))


## Steht einer der eigenen Leute (oder jemand, den man schützt) dort?
func _friends(record: Dictionary, reach: float) -> Array:
	var data: Dictionary = record.data
	return facility.near(record.actor.global_position,reach).filter(func(other): return other.id!=record.id and other.actor.health>0 and (other.data.side==data.side or other.data.get("escort",-1)==data.get("lead",record.id) or data.side=="stiftung" and other.data.side=="forscher"))


func _own_near(record: Dictionary, at: Vector3, reach: float) -> bool:
	return _friends(record,30.0).any(func(other): return other.actor.global_position.distance_to(at)<reach) or _boss_near(record,at,reach)


func _boss_near(record: Dictionary, at: Vector3, reach: float) -> bool:
	var player := world.players.get_node_or_null(str(record.data.get("party",0))) as Node3D
	return player!=null and player.global_position.distance_to(at)<reach


func _own_in_way(record: Dictionary, chest: Vector3) -> bool:
	var from: Vector3 = record.actor.global_position+Vector3.UP*1.3
	var list: Array = _friends(record,14.0).map(func(other): return other.actor.global_position+Vector3.UP*1.2)
	if record.data.has("party"):
		var player := world.players.get_node_or_null(str(record.data.party)) as Node3D
		if player:
			list.append(player.global_position+Vector3.UP*0.3)
	return list.any(func(at): return Geometry3D.get_closest_point_to_segment(at,from,chest).distance_to(at)<0.42 and from.distance_to(at)<from.distance_to(chest)-0.5)


## Besonderheiten der Einheiten und Fraktionen (teams.gd traits)
func _tricks(record: Dictionary, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var data: Dictionary = record.data
	if now<float(data.get("trick",0.0)):
		return
	var actor: Citizen = record.actor
	var hand := actor.global_position+Vector3.UP*1.6
	var lob := preload("res://boss_powers.gd")
	var list: Array = data.row.get("traits",[]).filter(func(item): return item in ["blend","granate","feuer","gas","zap","psi","kaelte","spuk"])
	if list.is_empty():
		data.trick = now+5.0
		return
	data.trick = now+randf_range(7.0,13.0)
	match str(list.pick_random()):
		"blend":
			if gap>5.0: world.ordnance.throw_item(0,&"flashbang",hand,lob._lob(hand,there,1.0))
		"granate":
			if gap>7.0 and not _own_near(record,there,6.5): world.ordnance.throw_item(0,&"grenade",hand,lob._lob(hand,there,1.0))
		"feuer":
			if gap>5.0 and not _own_near(record,there,4.5): world.ordnance.throw_item(0,&"molotov",hand,lob._lob(hand,there,1.0))
		"gas":
			if gap>4.0: world.ordnance.throw_item(0,&"smoke_grenade",hand,lob._lob(hand,there,1.0))
		"zap":
			if gap<9.0 and not foe is Citizen:
				world.extras.zap(record,foe)
				world.characters._shove(foe.get_multiplayer_authority(),there.direction_to(actor.global_position)*1.5+Vector3.UP,10,true)
		"psi":
			if gap<13.0 and not foe is Citizen:
				facility.effect(foe.get_multiplayer_authority(),"psi",2.5)
				world.characters._shove(foe.get_multiplayer_authority(),(there.direction_to(actor.global_position) if randf()<0.5 else actor.global_position.direction_to(there))*6.0+Vector3.UP*2.0,8)
		"kaelte":
			if gap<12.0 and not foe is Citizen:
				facility.effect(foe.get_multiplayer_authority(),"kaelte",4.0)
		"spuk":
			var home: Plan = facility.plan(int(data.level))
			var cell := home.somewhere(home.cell_of(there),2,4)
			if cell.x>=0:
				facility.noise(&"facility_flicker",actor.global_position,20.0,-4.0)
				actor.global_position = home.place(cell)+Vector3.UP*0.03
				data.path = PackedVector3Array()


func _heal(record: Dictionary, now: float) -> void:
	for other in facility.near(record.actor.global_position,9.0):
		if other.data.get("side","")==record.data.side and other.actor.health>0 and other.actor.health<int(other.look.health)*0.6:
			other.actor.health = mini(int(other.look.health),other.actor.health+60)
			other.data.life = other.actor.health
			record.data.heal = now+7.0
			return


## Freundliche Gruppen gehen zum Spieler und geben ihm etwas.
func _help(record: Dictionary, delta: float, now: float) -> void:
	var player: Node3D = null
	for other: CharacterBody3D in facility.inside():
		if other.health>0 and facility.level_at(other.global_position)==int(record.data.level) and (not player or other.global_position.distance_to(record.actor.global_position)<player.global_position.distance_to(record.actor.global_position)):
			player = other
	if not player or now<float(record.data.get("gift",0.0)):
		_roam(record,delta)
		return
	if player.global_position.distance_to(record.actor.global_position)<2.6:
		record.data.gift = now+90.0
		world.extras.say(record,CRY.hilfe.pick_random(),3.0)
		facility.drop(record.data.row.get("gifts",[&"first_aid",&"stim_health",&"bandage",&"stim_second"]).pick_random(),record.actor.global_position-record.actor.global_basis.z*0.6)
		return
	walk(record,delta,_feet(player),3.6,"")


# ---------------------------------------------------------------- Kreaturen

## Sieht irgendein Spieler dorthin? Blinzelnde zählen nicht.
func _watched(at: Vector3, tight: float, reach: float) -> CharacterBody3D:
	for player: CharacterBody3D in facility.inside():
		if player.health<=0 or facility.eyes_shut(player):
			continue
		var from := player.global_position+Vector3.UP*0.6
		var way := (at-from).slide(Vector3.UP)
		if way.length()>reach:
			continue
		var facing := Vector3.FORWARD.rotated(Vector3.UP,player.facing_heading())
		if facing.dot(way.normalized())>tight and _clear(from,at+Vector3.UP*0.3):
			return player
	return null


func _flag(record: Dictionary, open: bool) -> void:
	if bool(record.data.get("shown",false))==open:
		return
	record.data.shown = open
	facility.tell(&"_reveal",[record.id,open])


func _object(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var row: Dictionary = data.row
	var now: float = world.clock.seconds()
	actor.armed = false
	if now>=float(data.get("look",0.0)):
		data.look = now+0.25
		if data.id=="objekt/939":
			_hear(record,now)
		elif data.id not in ["objekt/087","objekt/2521"] and (data.id!="objekt/096" or data.get("rage",false)):
			var foe := _target(record,24.0)
			if foe:
				data.foe = foe
				data.lost = now
				data.trail = _feet(foe)
				aims.rally(record,foe,now)
			elif now-float(data.get("lost",-99.0))>9.0:
				data.foe = null
	var foe: Node3D = data.get("foe") if is_instance_valid(data.get("foe")) else null
	if foe and foe.health<=0:
		foe = null
		data.foe = null
	if foe and aims.freeing(record,now) and actor.global_position.distance_to(foe.global_position)>AWAY:
		# Erst die anderen herausholen. Umgebracht wird nur, wer im Weg steht.
		foe = null
	var there := _feet(foe) if foe else Vector3.INF
	var gap := actor.global_position.distance_to(there) if foe else INF
	var kind := str(data.id).trim_prefix("objekt/")
	if kind in Breeds.IDS:
		breeds.think(record,kind,delta,foe,there,gap,now)
		return
	if kind in ["173","106"] and response.bound(data):
		world.extras.stand(record,delta,"")
		return
	match kind:
		"096":
			_all_eyes(record,delta,now)
			return
		"173":
			if _watched(actor.global_position+Vector3.UP*1.2,0.45,40.0) or facility.near(actor.global_position,20.0).any(func(other): return other.data.get("id","")=="klein/131" and other.actor.health>0 and _clear(other.actor.global_position+Vector3.UP*0.4,actor.global_position+Vector3.UP*1.2)):
				# Kein pose(): Sie friert mitten in der Bewegung ein.
				data.still = true
				return
			if data.get("still",false):
				data.still = false
				facility.noise([&"facility_stone_1",&"facility_stone_2"].pick_random(),actor.global_position,26.0,-2.0)
			if not foe:
				_roam(record,delta)
			elif gap<1.6 and now>float(data.next):
				_strike(record,foe,int(row.damage),0.1)
				facility.noise(&"facility_crack",actor.global_position,24.0,2.0)
				data.next = now+2.6
			elif now>float(data.next)-1.6:
				walk(record,delta,there if gap<30.0 and now-float(data.lost)<1.0 else data.trail,float(row.speed),"")
			return
		"106":
			_drowned(record,delta,foe,there,gap,now)
			return
		"035":
			_mask(record,delta,now)
			return
		"966":
			if not foe:
				_roam(record,delta)
			elif now<float(data.get("shy",0.0)):
				walk(record,delta,actor.global_position+(actor.global_position-there).slide(Vector3.UP).normalized()*4.0,5.0,"")
			elif gap<1.7:
				_strike(record,foe,int(row.damage),0.6)
				facility.noise(&"facility_whisper_%d" % randi_range(1,3),actor.global_position,14.0,0.0)
				data.shy = now+randf_range(1.5,5.0)
			else:
				walk(record,delta,there,float(row.speed),"")
			return
		"3812":
			_nobody(record,delta,foe,there,gap,now)
			return
		"087":
			facility.wonders.climb(record,delta,now)
			return
		"2521":
			facility.wonders.hunt_voice(record,delta,now)
			return
		"049":
			_doctor(record,delta,foe,there,gap,now)
			return
		"939":
			if foe and gap<1.8:
				_strike(record,foe,int(row.damage),0.8)
				facility.noise(&"facility_crack",actor.global_position,20.0,0.0)
				world.extras.stand(record,delta,"")
			elif data.has("sound") and not (foe==null and aims.freeing(record,now)):
				# Läuft dorthin, wo es zuletzt etwas gehört hat, und schnüffelt dann herum
				walk(record,delta,data.sound,float(row.speed),"")
				if actor.global_position.distance_to(data.sound)<1.6:
					data.erase("sound")
					data.pause = now+randf_range(1.5,4.0)
			else:
				if now>float(data.get("call",0.0)):
					data.call = now+randf_range(9.0,20.0)
					# Geklaute Stimmen
					world.extras.say(record,(CRY.d+CRY.held+CRY.hilfe).pick_random(),3.0)
				_roam(record,delta)
			return
		"682":
			if now>float(data.get("roar",0.0)):
				data.roar = now+randf_range(6.0,14.0)
				facility.noise(&"facility_growl" if foe==null else &"facility_scream_3",actor.global_position,55.0,6.0)
			if foe and gap<2.6:
				if now>float(data.next):
					data.next = now+1.5
					actor.strike = 0.3
					world.extras.flash(record,8)
					facility.noise(&"facility_crack",actor.global_position,30.0,3.0)
					if foe is Citizen:
						foe.suffer(120,actor.global_position,0)
					else:
						world.characters._shove(foe.get_multiplayer_authority(),actor.global_position.direction_to(there)*8.0+Vector3.UP*3.5,int(row.damage))
				world.extras.stand(record,delta,"")
			elif foe:
				walk(record,delta,there if now-float(data.lost)<1.0 else data.trail,float(row.speed)*(1.0+0.15*int(data.get("deaths",0)))*(1.7 if gap<7.0 else 1.0),"")
			else:
				_roam(record,delta)
			return
	# 610: sehr langsam, aber eine Berührung genügt
	if foe and gap<1.25:
		_strike(record,foe,int(row.damage),2.0)
		if not foe is Citizen:
			var at := there
			facility.later(3.0,func():
				if locals().filter(func(entry): return entry.data.get("id","")=="objekt/610").size()<9:
					object("610",int(data.level),at))
			data.foe = null
		facility.noise(&"facility_gurgle",actor.global_position,30.0,4.0)
		world.extras.stand(record,delta,"")
	elif foe:
		walk(record,delta,there if now-float(data.lost)<1.0 else data.trail,float(row.speed),"")
	else:
		_roam(record,delta)


## 096 weint vor sich hin. Wer es zu lange ansieht, den verfolgt es, bis einer von beiden tot ist.
func _all_eyes(record: Dictionary, delta: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	if not data.get("rage",false):
		var viewer := _watched(actor.global_position+Vector3.UP*1.6,0.972,24.0)
		data.stare = clampf(float(data.get("stare",0.0))+(delta if viewer else -delta*0.6),0.0,2.0)
		if now>float(data.get("nosy",0.0)) and actor.global_position.y>-1000.0:
			data.nosy = now+1.0
			# Auch andere gucken hin, wenn sie nahe genug sind
			for other in facility.near(actor.global_position,9.0):
				if other.actor.health>0 and other.data.get("side","") not in ["objekt","klein"] and randf()<0.22 and _clear(actor.global_position+Vector3.UP*1.4,other.actor.global_position+Vector3.UP*1.4):
					_frenzy(record,other.actor,now)
					return
		if viewer and data.stare>0.75 or actor.health<int(record.look.health):
			data.rage = true
			data.windup = now+2.4
			data.prey = viewer.get_multiplayer_authority() if viewer else int(actor.last_attacker)
			_flag(record,true)
			facility.noise(&"facility_scream_1",actor.global_position,90.0,8.0)
			facility.effect(int(data.prey),"angestarrt",3.0)
		elif now>float(data.get("sob",0.0)):
			data.sob = now+randf_range(4.0,9.0)
			facility.noise(&"facility_groan",actor.global_position,20.0,-6.0)
		if not data.get("rage",false) and not aims.rampage(record,delta,now):
			_corner(record,delta)
		return
	if data.has("victims"):
		_butcher(record,delta,now)
		return
	var prey := world.players.get_node_or_null(str(data.prey)) as CharacterBody3D
	if not prey or prey.health<=0 or facility.level_at(prey.global_position)!=int(data.level) or now>float(data.windup)+40.0:
		data.rage = false
		data.stare = 0.0
		data.life = actor.health
		record.look.health = actor.health
		_flag(record,false)
		return
	if now<float(data.windup):
		world.extras.stand(record,delta,"")
		return
	var there := _feet(prey)
	if now>float(data.get("roar",0.0)):
		data.roar = now+3.2
		facility.noise(&"facility_scream_1",actor.global_position,60.0,5.0)
	if actor.global_position.distance_to(there)<1.7:
		_strike(record,prey,int(data.row.damage),0.75)
		world.extras.stand(record,delta,"")
	else:
		walk(record,delta,there,float(data.row.speed),"")


## 096 gegen alle anderen: Ist es einmal außer sich, hört es erst auf, wenn um es herum keiner mehr steht.
func _frenzy(record: Dictionary, victim: Node3D, now: float) -> void:
	record.data.rage = true
	record.data.victims = [victim]
	record.data.windup = now+2.0
	_flag(record,true)
	facility.noise(&"facility_scream_1",record.actor.global_position,90.0,8.0)


func _butcher(record: Dictionary, delta: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	if now<float(data.windup):
		world.extras.stand(record,delta,"")
		return
	var victim: Variant = data.victims[0]
	if not is_instance_valid(victim) or victim.health<=0:
		victim = null
		var gap := 16.0
		for other in facility.near(actor.global_position,16.0):
			var there: float = other.actor.global_position.distance_to(actor.global_position)
			if other.actor.health>0 and other.data.get("side","") not in ["objekt","klein"] and there<gap:
				gap = there
				victim = other.actor
		if victim==null or now>float(data.windup)+45.0:
			data.erase("victims")
			data.rage = false
			data.stare = 0.0
			data.life = actor.health
			record.look.health = actor.health
			_flag(record,false)
			return
		data.victims[0] = victim
	if actor.global_position.distance_to(victim.global_position)<1.7:
		_strike(record,victim,260,0.55)
		world.extras.stand(record,delta,"")
	else:
		walk(record,delta,victim.global_position,float(data.row.speed),"")


## Kauert in einer Ecke, Gesicht zur Wand. Ab und zu sucht es sich eine neue.
func _corner(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var there: Plan = facility.plan(int(data.level))
	if not data.has("nook") or now>float(data.nook_until):
		var best := Vector2i(-1,-1)
		for attempt in 24:
			var cell := there.somewhere(there.cell_of(record.actor.global_position),0 if not data.has("nook") else 5,3 if not data.has("nook") else 26)
			if cell.x<0:
				break
			var walls := [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT].filter(func(way): return not there.roomy(cell+way))
			if walls.size()>=2 and not there.door_at.has(cell):
				best = cell
				data.nook_look = Vector3(walls[0].x+walls[1].x,0,walls[0].y+walls[1].y)
				break
		data.nook = there.place(best) if best.x>=0 else record.actor.global_position
		data.nook_until = now+randf_range(45.0,120.0)
	if record.actor.global_position.distance_to(data.nook)>0.8:
		walk(record,delta,data.nook,1.6,"")
		return
	world.extras.stand(record,delta,"kauert")
	var look: Vector3 = data.get("nook_look",Vector3.ZERO)
	if look.length_squared()>0.1:
		record.actor.rotation.y = lerp_angle(record.actor.rotation.y,atan2(-look.x,-look.z),minf(1.0,delta*3.0))


## 106 geht geradeaus, Wände sind ihm egal. Wer gepackt wird, wacht woanders wieder auf.
func _drowned(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var prey: Node3D = foe
	if not prey and not aims.freeing(record,now):
		# Wände halten ihn nicht auf, also nimmt er den Nächsten, auch im Nebenraum.
		prey = nearest_soul(record,38.0)
		if prey:
			there = _feet(prey)
			gap = actor.global_position.distance_to(there)
	if now<float(data.get("full",0.0)) or not prey:
		_roam(record,delta)
		return
	var step := (there-actor.global_position).slide(Vector3.UP).limit_length(float(data.row.speed)*delta)
	actor.global_position += step
	actor.global_position.y = facility.plan(int(data.level)).base.y+0.03
	record.label = ""
	record.lying = false
	actor.pose(delta,step,"",false)
	if now>float(data.get("puddle",0.0)):
		data.puddle = now+1.3
		facility.tell(&"_puddle",[actor.global_position])
	if gap<1.25:
		data.full = now+13.0
		if prey is Citizen:
			prey.suffer(9999,actor.global_position,0)
			return
		var home: Plan = facility.plan(int(data.level))
		var cell := home.somewhere(home.cell_of(actor.global_position),18,40)
		facility.drag_under(prey.get_multiplayer_authority(),home.place(cell) if cell.x>=0 else actor.global_position,int(data.row.damage))


## 939 sieht nichts. Es hört Schritte, Stimmen und Schüsse; wer kauert oder stillsteht, ist für es nicht da.
func _hear(record: Dictionary, now: float) -> void:
	var data: Dictionary = record.data
	var here: Vector3 = record.actor.global_position
	var best: Node3D = null
	var gap := INF
	for player: CharacterBody3D in facility.inside():
		if player.health<=0 or facility.level_at(player.global_position)!=int(data.level):
			continue
		var there := here.distance_to(_feet(player))
		if there<facility.wonders.loudness(player) and there<gap:
			gap = there
			best = player
	for other in facility.near(here,16.0):
		if other.actor.health>0 and _enemy(record,other.data.get("side","")) and other.data.side!="objekt":
			var there := here.distance_to(other.actor.global_position)
			if there<(16.0 if other.actor.armed else 9.0) and there<gap:
				gap = there
				best = other.actor
	if best:
		if not data.has("sound") and now>float(data.get("howl",0.0)):
			data.howl = now+9.0
			facility.noise(&"facility_growl",here,40.0,4.0)
		data.sound = _feet(best)
		data.lost = now
	data.foe = best


## 049 geht langsam und tötet mit einer Berührung. Wo jemand gestorben ist, kniet er sich hin und näht ihn wieder auf.
var _fallen: Array = []


func _doctor(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	if data.has("surgery"):
		if now<float(data.surgery_until):
			world.extras.stand(record,delta,"kauert")
			return
		var body: Array = data.surgery
		data.erase("surgery")
		_fallen.erase(body)
		if locals().filter(func(entry): return entry.data.get("id","")=="patient").size()<8:
			patient(int(data.level),body[0])
			facility.noise(&"facility_gurgle",body[0],26.0,2.0)
	if foe and gap<1.5:
		var at := there
		_strike(record,foe,int(data.row.damage),1.6)
		facility.noise(&"facility_crack",actor.global_position,20.0,2.0)
		if not foe is Citizen:
			_fallen.append([at,int(data.level),now])
		data.foe = null
		return
	if foe and gap<14.0:
		walk(record,delta,there if now-float(data.lost)<1.0 else data.trail,float(data.row.speed),"")
		return
	for body: Array in _fallen:
		if body[1]==int(data.level) and now-float(body[2])>2.0 and actor.global_position.distance_to(body[0])<30.0:
			if actor.global_position.distance_to(body[0])<1.3:
				data.surgery = body
				data.surgery_until = now+5.0
				facility.noise(&"facility_scissors_%d" % randi_range(1,2),actor.global_position,20.0,0.0)
			else:
				walk(record,delta,body[0],float(data.row.speed),"")
			return
	if foe:
		walk(record,delta,there if now-float(data.lost)<1.0 else data.trail,float(data.row.speed),"")
	else:
		_roam(record,delta)


## 131 läuft dem nächsten Spieler nach. Ist 173 in Sicht, bleibt es stehen und starrt.
func _follow(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var statue := _statue_near(actor.global_position)
	if statue:
		world.extras.stand(record,delta,"")
		var to := statue.global_position-actor.global_position
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-to.x,-to.z),minf(1.0,delta*8.0))
		return
	var friend := _next_player(record)
	if friend and actor.global_position.distance_to(friend.global_position)<26.0:
		var gap := actor.global_position.distance_to(_feet(friend))
		if gap>2.4+float(record.id%3)*0.5:
			walk(record,delta,_feet(friend),float(record.data.row.speed) if gap>6.0 else 4.0,"")
		else:
			world.extras.stand(record,delta,"")
	else:
		_roam(record,delta)


func _statue_near(at: Vector3) -> Node3D:
	for other in facility.near(at,20.0):
		if other.data.get("id","")=="objekt/173" and other.actor.health>0 and _clear(at+Vector3.UP*0.4,other.actor.global_position+Vector3.UP*1.2):
			return other.actor
	return null


## Die Maske liegt als Gegenstand herum und lacht. Nach jedem Lachen liegt sie woanders, als etwas anderes.
## Wer sie aufhebt, setzt sie auf (facility.gd _ask_mask).
func _mask(record: Dictionary, delta: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	world.extras.stand(record,delta,"")
	if data.get("shown",false):
		if now>float(data.fury):
			_flag(record,false)
			_mask_away(record,now)
		return
	if not data.has("giggle"):
		_mask_away(record,now)
	elif now>float(data.giggle):
		facility.noise(&"facility_laugh",actor.global_position,26.0,2.0)
		var fool := nearest_soul(record,4.0)
		if fool is Citizen and _clear(actor.global_position+Vector3.UP*0.4,fool.global_position+Vector3.UP):
			# Auch andere heben gern etwas auf
			data.fury = now+2.2
			_flag(record,true)
			data.erase("giggle")
			fool.suffer(9999,actor.global_position,0)
			return
		data.giggle = INF
		data.leave = now+1.8
	elif now>float(data.get("leave",INF)):
		_mask_away(record,now)
	elif actor.health<int(record.look.health):
		# Angeschossen: Tarnung weg
		record.look.health = actor.health
		data.fury = now+2.2
		_flag(record,true)
		facility.noise(&"facility_scream_2",actor.global_position,50.0,5.0)


func _mask_away(record: Dictionary, now: float) -> void:
	var home: Plan = facility.plan(int(record.data.level))
	var cell := Vector2i(-1,-1)
	for attempt in 14:
		cell = home.somewhere(home.cell_of(record.actor.global_position),2,22)
		# Nicht neben einer Tür, sonst gilt der Griff dem Türknopf
		if cell.x>=0 and not home.doors.any(func(door): return home.place(door.cell).distance_to(home.place(cell))<5.0):
			break
	if cell.x>=0:
		record.actor.global_position = home.place(cell)+Vector3(randf_range(-0.8,0.8),0.03,randf_range(-0.8,0.8))
	record.data.giggle = now+randf_range(14.0,32.0)
	record.data.erase("leave")


## Als was die Maske gerade daliegt. Hängt nur vom Ort ab, deshalb sieht sie bei allen gleich aus.
static func mask_item(at: Vector3) -> StringName:
	return MASKS[absi(hash([roundi(at.x*2.0),roundi(at.z*2.0)]))%MASKS.size()]


## 3812, der Fehler: In seiner Nähe stimmt nichts mehr.
func _nobody(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, now: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var home: Plan = facility.plan(int(data.level))
	if foe is Citizen and gap>2.2 and now>float(data.get("trick",0.0)):
		data.trick = now+randf_range(5.0,10.0)
		# Steht auf einmal hinter ihm
		var rear: Vector3 = there+foe.global_basis.z*1.2
		if home.roomy(home.cell_of(rear)):
			actor.global_position = Vector3(rear.x,home.base.y+0.03,rear.z)
		facility.noise(&"facility_laugh",actor.global_position,40.0,2.0)
		return
	if foe and not foe is Citizen and now>float(data.get("trick",0.0)):
		data.trick = now+randf_range(6.0,12.0)
		var peer := foe.get_multiplayer_authority()
		match randi()%6:
			0:
				facility.blackout(8.0)
				facility.effect(peer,"text:LICHT NICHT GEFUNDEN",4.0)
			1:
				var back := there-Vector3.FORWARD.rotated(Vector3.UP,(foe as CharacterBody3D).facing_heading())*2.0
				if home.roomy(home.cell_of(back)):
					actor.global_position = Vector3(back.x,home.base.y+0.03,back.z)
				facility.effect(peer,"text:ORT DES OBJEKTS: HINTER DIR",4.0)
			2:
				var cell := home.somewhere(home.cell_of(there),8,20)
				if cell.x>=0:
					facility.drag_under(peer,home.place(cell),6,"text:RAUM WIRD NEU GELADEN")
			3:
				facility.effect(peer,"kopf",7.0)
				facility.effect(peer,"text:OBEN IST NICHT DEFINIERT",4.0)
			4:
				var cell := home.somewhere(home.cell_of(there),3,7)
				if cell.x>=0:
					facility.effect(peer,"text:KOPIE ERSTELLT",4.0)
					# Sieht aus wie ein Häftling und ist keiner
					prisoner(int(data.level),home.place(cell),"wild")
			5:
				world.characters._shove(peer,Vector3.UP*7.0,18)
				facility.effect(peer,"text:SCHWERKRAFT: FEHLER",3.0)
		facility.noise(&"facility_laugh",actor.global_position,40.0,2.0)
		return
	if foe and gap<2.2:
		_strike(record,foe,int(data.row.damage),1.3)
		world.extras.stand(record,delta,"")
	elif foe:
		walk(record,delta,there,float(data.row.speed),"")
	else:
		_roam(record,delta)


# ---------------------------------------------------------------- Tod

func _dead(record: Dictionary, killer: int) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var at := actor.global_position
	if not facility.run.get("on",false):
		return
	aims.witnessed(record,killer)
	aims.mourn(record,killer)
	breeds.fallen(record,killer,at)
	for loot: Array in data.get("sack",[]):
		world.field_site.spawn_collectible(loot[0],loot[1],loot[2],at+Vector3(randf_range(-0.4,0.4),0.4,randf_range(-0.4,0.4)))
	if not str(data.id) in ["patient"] and data.side not in ["objekt","klein"]:
		_fallen.append([at,int(data.level),world.clock.seconds()])
		if _fallen.size()>14:
			_fallen.pop_front()
	# Wer an 610 stirbt, wird selbst eins.
	if data.side!="objekt" and killer<=0:
		for other in facility.near(at,3.0):
			if other.data.get("id","")=="objekt/610" and other.actor.health>0 and locals().filter(func(entry): return entry.data.get("id","")=="objekt/610").size()<9:
				facility.later(4.0,func(): object("610",int(data.level),at))
				break
	if data.id=="objekt/682":
		facility.noise(&"facility_scream_3",at,60.0,6.0)
		var falls := int(data.get("deaths",0))+1
		facility.later(randf_range(25.0,45.0),func():
			var again := object("682",int(data.level),at)
			if not again.is_empty():
				again.data.deaths = falls)
		return
	if data.side=="klein":
		return
	if data.side=="objekt":
		if killer>0:
			world.market.reward(killer,0,120,"%s erledigt" % data.row.name)
			if randf()<0.35:
				facility.drop(facility.relic(),at)
		return
	if data.get("revive",false):
		data.revive = false
		var row: Dictionary = data.row.duplicate()
		row.life = roundi(float(row.life)*0.6)
		facility.later(6.0,func():
			facility.noise(&"facility_charge",at,24.0,0.0)
			var again := _spawn(record.kind,data.side,int(data.level),at,row,{"seed":int(record.look.seed),"id":str(record.look.meta.anlage),"appearance":record.look.appearance})
			if not again.is_empty():
				again.data.revive = false)
	if killer<=0 and randf()<0.5:
		return
	var gun: StringName = record.look.sidearm if record.look.sidearm!=&"" else data.tool
	if gun!=&"" and randf()<0.5:
		facility.drop(gun,at,{"loaded":maxi(1,Catalog.weapon(gun).capacity/2),"parts":Catalog.factory_parts(gun)} if Catalog.WEAPONS.has(gun) else {})
	if gun!=&"" and Catalog.WEAPONS.has(gun) and randf()<0.75:
		facility.drop(Catalog.weapon(gun).ammo,at)
	match record.kind:
		&"anlage_forscher":
			if randf()<0.4: facility.drop([&"first_aid",&"stim_speed",&"bandage"].pick_random(),at)
		&"anlage_wache":
			if randf()<0.45: facility.drop(&"card_2" if randf()<0.7 else &"card_3",at)
		&"anlage_einheit":
			if randf()<0.35: facility.drop(&"card_4" if randf()<0.5 else &"card_3",at)
			if randf()<0.2: facility.drop([&"heavy_vest",&"first_aid",&"grenade",&"stim_tough"].pick_random(),at)
		&"anlage_gruppe":
			if randf()<0.25: facility.drop([&"first_aid",&"grenade",&"stim_speed",&"cash_bundle",&"card_3"].pick_random(),at)
		&"anlage_rat":
			facility.drop(&"card_5",at)
			for i in 3:
				facility.drop(facility.relic(true),at)
			facility.announce("rat_tot",{})


# ---------------------------------------------------------------- Bild auf jedem Rechner

## Kennung einer Figur (Meta „anlage“) -> Name in dossier.gd
## Uniform nach Einheit; der Zufallswert im Profil sagt, welches Mitglied es ist.
static func clothe(body: Node3D, actor: Citizen) -> void:
	if not actor.has_meta("wesen"):
		Kits.dress(body,team_of(str(actor.get_meta("anlage",""))),int(actor.profile.get("seed",0)))


static func team_of(id: String) -> String:
	return {"wache":"Wache","forscher":"Forscher","d":"D-Klasse"}.get(id,id.get_slice("/",1) if "/" in id else "")


func reveal(id: int, open: bool) -> void:
	_open[id] = [float(_open.get(id,[0.0,0.0])[0]),1.0 if open else 0.0]


func _process(delta: float) -> void:
	if not world or not world.in_game or facility.here==0:
		return
	var view := get_viewport().get_camera_3d()
	for record in locals():
		var actor: Citizen = record.actor
		if actor.nameplate.visibility_range_end>0.06:
			actor.nameplate.visibility_range_end = 0.05
		var id := str(actor.get_meta("anlage",""))
		if not actor.has_meta("wesen"):
			if is_instance_valid(actor.body) and record.get("geared")!=actor.body and id!="d" and id!="patient":
				record.geared = actor.body
				clothe(actor.body,actor)
			continue
		id = id.get_slice("/",1)
		_animal(record,actor,id,delta,view)
	for corpse in _remains.duplicate():
		corpse[1] -= delta
		if not is_instance_valid(corpse[0]):
			_remains.erase(corpse)
		elif corpse[1]<=0.0:
			corpse[0].queue_free()
			_remains.erase(corpse)
		else:
			corpse[0].tick(delta,false,false)


## Kadaver bleiben eine Weile liegen: [Körper, Sekunden]
var _remains: Array = []


## Eigener Körper statt der Menschenfigur (beast.gd). Er hängt am Akteur, nach dem Tod bleibt er liegen.
func _animal(record: Dictionary, actor: Citizen, id: String, delta: float, view: Camera3D) -> void:
	var beast: Node3D = record.get("beast") if is_instance_valid(record.get("beast")) else null
	if not beast:
		if record.has("beast"):
			return
		if view and view.global_position.distance_squared_to(actor.global_position)>70.0*70.0:
			return
		beast = Beast.new()
		actor.add_child(beast)
		beast.build(id,actor.get_meta("wesen"))
		record.beast = beast
	if actor.health<=0:
		beast.dead = true
		beast.reparent(facility)
		beast.show()
		_remains.append([beast,45.0])
		if _remains.size()>8:
			var old: Array = _remains.pop_front()
			if is_instance_valid(old[0]):
				old[0].queue_free()
		return
	var open: Array = _open.get_or_add(record.id,[0.0,0.0])
	open[0] = move_toward(open[0],open[1],delta*2.0)
	beast.rage = open[0]
	if is_instance_valid(actor.body) and actor.body.visible:
		# Betäubte und Erstarrte rufen pose() nicht auf, dort stünde sonst ein Mensch in der Kreatur
		actor.body.hide()
	beast.swell(facility.perils.size_of(record.id),delta)
	if actor.strike>0.24:
		beast.strike()
	var gap := view.global_position.distance_to(actor.global_position) if view else 0.0
	if id=="966":
		var way := view.global_position.direction_to(actor.global_position+Vector3.UP*1.2) if view else Vector3.FORWARD
		beast.visible = facility.my_light() and view!=null and (-view.global_basis.z).dot(way)>0.90 and gap<15.0
		if gap<1.6:
			# Einen Meter vor einem sieht man ihn auch ohne Lampe
			beast.visible = true
	elif id=="990":
		beast.visible = record.label!="weg" and gap<62.0
	elif id=="035":
		beast.visible = open[1]>0.5 and gap<62.0
		_disguise(record,actor,open[1]<0.5)
	else:
		beast.visible = gap<62.0
	if beast.visible:
		beast.tick(delta,id=="173" and beast._last.is_finite() and beast._last.distance_to(beast.global_position)<0.002,record.label=="kauert" and open[1]<0.5)


## Der Gegenstand, als den sich die Maske tarnt
func _disguise(record: Dictionary, actor: Citizen, hidden: bool) -> void:
	var id := mask_item(actor.global_position)
	var thing: Node3D = record.get("thing") if is_instance_valid(record.get("thing")) else null
	if thing and thing.get_meta("id")!=id:
		thing.queue_free()
		thing = null
	if not thing:
		thing = Node3D.new()
		thing.set_meta("id",id)
		actor.add_child(thing)
		preload("res://item_models.gd").build(thing,id)
		thing.position.y = 0.12
		record.thing = thing
	thing.visible = hidden
