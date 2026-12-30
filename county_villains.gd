extends Node3D
## Zehn Spezialgegner. Jeder hat eine Fähigkeit mit klarer Vorwarnung, gegen die man etwas tun kann. Vier kommen mit der
## Polizei ab drei Sternen, drei mit einer Bande im Kampf, drei jagen Maskierte auf eigene Rechnung. Der Host denkt (brains
## in county_extras.gd), Ausrüstung am Körper, Laser und Netz zeichnet jeder Rechner selbst.

const Props := preload("res://prop_mesh.gd")
const Citizen := preload("res://city_resident.gd")
const Looks := preload("res://gang_looks.gd")
const Powers := preload("res://boss_powers.gd")
const Sounds := preload("res://field_audio.gd")

## name, side (police, gang, hunter), life, sets, tint, gun, tool (Nahkampfwaffe in der Hand), voice, money, lines
const KINDS := {
	&"blitzer":{"name":"Blitzer","side":"police","life":140,"sets":["h_visier","b_swat"],"tint":"#2f7f9a","tool":&"prod","voice":"bodyguard","money":120,
		"lines":["Stromkreis geschlossen!","Volle Ladung!","Finger weg von der Leitung!"]},
	&"rammbock":{"name":"Rammbock","side":"police","life":320,"sets":["h_swat","b_swat"],"tint":"#6a5a2a","tool":&"","voice":"boss_1","money":220,
		"lines":["Aus dem Weg!","Ich komme durch!","Kopf runter!"]},
	&"nadel":{"name":"Nadel","side":"police","life":100,"sets":["h_haube","b_streife"],"tint":"#4a5a3a","gun":&"bolt_rifle","tool":&"","voice":"frau_2","money":200,
		"lines":["Ziel erfasst.","Halt still.","Ein Schuss reicht."]},
	&"nebelkraehe":{"name":"Nebelkrähe","side":"police","life":130,"sets":["h_gas","b_swat"],"tint":"#59636b","gun":&"pump_shotgun","tool":&"","voice":"bande_3","money":160,
		"lines":["Rauch raus!","Siehst du mich noch?","Nebel hilft!"]},
	&"zuendler":{"name":"Zündler","side":"gang","life":150,"sets":["h_brand","b_leder"],"tint":"#c2561c","tool":&"","voice":"bande_2","money":180,
		"lines":["Heiß genug?","Es wird warm!","Brenn, Baby!"]},
	&"knallfrosch":{"name":"Knallfrosch","side":"gang","life":110,"sets":["h_irokese","b_weste","x_patronen"],"tint":"#a3212b","tool":&"","voice":"bande_1","money":150,
		"lines":["Fang auf!","Drei, zwei, eins!","Überraschung!"]},
	&"einpeitscher":{"name":"Einpeitscher","side":"gang","life":130,"sets":["h_grinsen","b_samt"],"tint":"#6d3a8a","tool":&"","voice":"boss_2","money":170,
		"lines":["Los, ihr Schlafmützen!","Steht auf und kämpft!","Weiter, weiter, weiter!"]},
	&"fallensteller":{"name":"Fallensteller","side":"hunter","life":140,"sets":["h_klappe","b_pelz","x_schal"],"tint":"#5b6b3a","tool":&"baton","voice":"treibjagd","money":260,
		"lines":["Hab ich dich!","Ins Netz gegangen!","Auf dich gibt es Geld."]},
	&"kettenhund":{"name":"Kettenhund","side":"hunter","life":230,"sets":["h_eisen","b_kutte","x_kette"],"tint":"#7a2a1c","tool":&"chainsaw","voice":"boss_3","money":300,
		"lines":["Hörst du sie singen?","Komm her, Brennholz!","Lauf ruhig!"]},
	&"schattenklinge":{"name":"Schattenklinge","side":"hunter","life":120,"sets":["h_witwe","b_mantel"],"tint":"#2a2438","tool":&"katana","voice":"boss_f","money":320,
		"lines":["Hinter dir.","Zu langsam.","Du siehst nur Schatten."]},
}
const TICK := 3.0
const NET_TIME := 3.2
const BLUE := Color("#8fe9ff")

var world: Node3D
var _tick := 8.0
## Laser der Nadel: id -> Knoten
var _beams := {}
## Netze in der Luft: {from, to, t, node}
var _nets: Array[Dictionary] = []
## Eigener Spieler im Netz: Restzeit und Bild
var _snared := 0.0
var _mesh_over: Control
var _hunt_at := 0.0
## Schattenklinge und der Schatten vom FBI tauchen aus dem Nichts hinter einem auf. Das bleibt etwas Besonderes:
## ungefähr alle zwei Spielwochen einmal. {Art: Spielminute, ab der er wieder darf}, steht im Spielstand.
const RARE_DAYS := 14.0
var rare := {}


## Darf er heute? Wer noch keinen Termin hat, bekommt einen.
func rare_due(kind: StringName) -> bool:
	if not rare.has(kind):
		rare[kind] = world.clock.minutes+randf_range(0.3,1.0)*RARE_DAYS*world.clock.DAY
	return world.clock.minutes>=float(rare[kind])


func rare_came(kind: StringName) -> void:
	rare[kind] = world.clock.minutes+randf_range(0.85,1.15)*RARE_DAYS*world.clock.DAY


func import_rare(value: Variant) -> void:
	rare = {}
	if value is Dictionary:
		for kind: Variant in value:
			if (value[kind] is float or value[kind] is int) and is_finite(value[kind]):
				rare[StringName(str(kind))] = float(value[kind])


func setup(owner: Node3D) -> void:
	world = owner
	name = "Villains"
	for kind: StringName in KINDS:
		world.extras.brains[kind] = _think
		world.extras.deaths[kind] = _dead


func reset_session() -> void:
	for beam in _beams.values():
		beam.queue_free()
	_beams.clear()
	for net in _nets:
		net.node.queue_free()
	_nets.clear()
	_snared = 0.0
	_hunt_at = 0.0
	rare = {}
	_tick = 8.0


func place(kind: StringName, at: Vector3, peer := 0) -> Dictionary:
	var row: Dictionary = KINDS[kind]
	var seed_value := randi()
	var meta := {"stash_guard":true,"villain":true}
	if kind==&"zuendler":
		meta["fireproof"] = true
	if row.side=="police":
		meta["armor"] = true
	var look := {"title":row.name,"seed":seed_value,"health":row.life,"voice":row.voice,"meta":meta,"appearance":Looks.mix(row.sets,seed_value,Color(row.tint))}
	if row.has("gun"):
		look.sidearm = row.gun
	var now: float = world.clock.seconds()
	return world.extras.spawn(kind,at,randf()*TAU,look,{"hunt":peer,"ready":now+0.5,"stage":"","since":now,"next":0.0,"goal":at,"pause":0.0})


# ---------------------------------------------------------------- Wer wann kommt (Host)

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_tick_own(delta)
	_draw_kit()
	_move_nets(delta)
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = TICK
	for record in world.extras.live():
		if KINDS.has(record.kind) and record.actor.health>0 and not world.extras.nearest_player(record.actor.global_position,130.0):
			world.extras.remove(record.id)
	for player: CharacterBody3D in world.players.get_children():
		_send_for(player)


func _alive(side: String, near: Vector3) -> int:
	return world.extras.live().filter(func(record): return KINDS.has(record.kind) and KINDS[record.kind].side==side and record.actor.health>0 and record.actor.global_position.distance_squared_to(near)<140.0*140.0).size()


func _send_for(player: CharacterBody3D) -> void:
	var peer := player.get_multiplayer_authority()
	if player.health<=0 or player.swimming or world.bar.contains(player.global_position) or world.undercity.contains(player.global_position) or world.canals.contains(player.global_position) or world.secret.contains(player.global_position) or world.heist and world.heist.controls(player):
		return
	var stars: int = world.crime.wanted(peer)
	var side := ""
	if stars>=3 and _alive("police",player.global_position)<mini(3,stars-2) and randf()<0.05+0.03*(stars-3):
		side = "police"
	else:
		var area: int = world.gangs.area_at(player.global_position)
		if area>=0 and world.gangs.areas[area].kind=="gang" and world.gangs.hostile(area,peer) and _alive("gang",player.global_position)<1 and randf()<0.13:
			side = "gang"
		elif stars==0 and world.crime.masked(peer) and world.clock.seconds()>_hunt_at and _alive("hunter",player.global_position)<1 and randf()<(0.010 if world.lighting.night_weight>0.5 else 0.004):
			side = "hunter"
			_hunt_at = world.clock.seconds()+420.0
	if side=="":
		return
	var pool := KINDS.keys().filter(func(kind): return KINDS[kind].side==side and world.extras.of(kind).filter(func(r): return r.actor.health>0).is_empty())
	var at := spot_near(player)
	if pool.is_empty() or not at.is_finite():
		return
	var kind: StringName = pool.pick_random()
	if kind==&"schattenklinge":
		if not rare_due(kind):
			return
		rare_came(kind)
	place(kind,at,peer)


func spot_near(player: CharacterBody3D) -> Vector3:
	var here := Vector2(player.global_position.x,player.global_position.z)
	for attempt in 8:
		var spot: Dictionary = world.characters.sidewalk(here+Vector2.from_angle(randf()*TAU)*randf_range(30.0,52.0),1.0 if attempt%2==0 else -1.0)
		if spot.is_empty():
			continue
		var gap: float = spot.at.distance_to(player.global_position)
		if gap>24.0 and gap<70.0 and absf(spot.at.y-player.global_position.y)<7.0 and not world.characters._blocked(spot.at):
			return spot.at
	return Vector3.INF


# ---------------------------------------------------------------- Denken (Host)

## Wen er angreift: Maskierte, Gesuchte und jeden, der auf ihn geschossen hat.
func _prey(record: Dictionary) -> CharacterBody3D:
	var actor: Citizen = record.actor
	if actor.health<int(record.data.get("life",record.look.health)) and actor.last_attacker>0:
		record.data.hunt = actor.last_attacker
		record.data.angry = true
	record.data.life = actor.health
	var player := world.players.get_node_or_null(str(record.data.hunt)) as CharacterBody3D
	if not player or player.health<=0 or player.global_position.distance_to(actor.global_position)>75.0:
		player = world.extras.nearest_player(actor.global_position,45.0)
	if not player or world.crime.hidden_in_bar(player.get_multiplayer_authority()):
		return null
	var peer := player.get_multiplayer_authority()
	if not record.data.get("angry",false) and not world.crime.masked(peer) and world.crime.wanted(peer)==0:
		return null
	if KINDS[record.kind].side=="police" and world.crime.wanted(peer)==0 and not record.data.get("angry",false):
		return null
	return player


func _set_stage(record: Dictionary, stage: String) -> void:
	record.data.stage = stage
	record.data.since = world.clock.seconds()


func _cry(record: Dictionary) -> void:
	world.extras.say(record,KINDS[record.kind].lines.pick_random(),2.4)


func _think(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var foe := _prey(record)
	if not foe:
		actor.response_look = Vector3.INF
		actor.armed = false
		actor.defense_peer = 0
		if record.data.stage!="":
			_set_stage(record,"")
		world.characters._wander(record,delta,1.4,KINDS[record.kind].name)
		return
	var there: Vector3 = foe.global_position-Vector3.UP*0.85
	var gap := actor.global_position.distance_to(there)
	if foe.car_pose>0.6 and record.kind not in [&"nadel",&"knallfrosch"]:
		# Ein fahrendes Auto holt er nicht ein.
		world.extras.go(record,delta,there,4.0,"Verfolgt")
		return
	actor.response_look = foe.global_position
	call("_do_"+str(record.kind),record,delta,foe,there,gap,world.clock.seconds()-float(record.data.since))


func _wait(record: Dictionary) -> bool:
	return world.clock.seconds()<float(record.data.ready)


func _rest(record: Dictionary, seconds: float) -> void:
	_set_stage(record,"")
	record.data.ready = world.clock.seconds()+seconds*randf_range(0.85,1.15)


## Zwischen min und max bleiben. Zu nah: rückwärts weg, zu weit oder ohne Sicht: hin.
func _keep(record: Dictionary, delta: float, there: Vector3, gap: float, near: float, far: float, speed: float, seen: bool, label: String) -> void:
	if gap<near:
		world.extras.run_from(record,delta,there,speed,label)
	elif gap>far or not seen:
		world.extras.go(record,delta,there,speed,label)
	else:
		world.extras.stand(record,delta,label)


## Lädt hörbar auf und schickt einen Blitz. Hinter Deckung passiert nichts.
func _do_blitzer(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var seen: bool = world.extras.sees(record.actor,foe,16.0,true)
	if record.data.stage=="lädt":
		world.extras.stand(record,delta,"Lädt auf")
		if fmod(since,0.22)<delta:
			_all(&"_crackle",[record.actor.global_position])
		if since>1.15:
			if seen and gap<13.0:
				world.extras.zap(record,foe)
				world.characters._shove(foe.get_multiplayer_authority(),record.actor.global_position.direction_to(there).slide(Vector3.UP)*3.6+Vector3.UP*1.8,14,true)
			_rest(record,5.5)
		return
	if not _wait(record) and seen and gap<11.0:
		_set_stage(record,"lädt")
		_cry(record)
		return
	if gap<1.6 and not _wait(record):
		world.characters._hit(record,foe,9,1.2)
	_keep(record,delta,there,gap,3.5,9.0,3.9,seen,"Blitzer")


## Nimmt Anlauf und stürmt geradeaus. Wer ausweicht, lässt ihn in die Wand laufen: dann ist er benommen und verwundbar.
func _do_rammbock(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	match str(record.data.stage):
		"anlauf":
			world.extras.stand(record,delta,"Nimmt Anlauf")
			if since>0.85:
				record.data.way = (there-actor.global_position).slide(Vector3.UP).normalized()
				record.data.hit = false
				_set_stage(record,"sturm")
			return
		"sturm":
			var before := actor.global_position
			var step: Vector3 = Vector3(record.data.way)*8.6*delta
			# Kleine Kanten nimmt er mit, danach wieder auf den Boden.
			actor.move_and_collide(Vector3.UP*0.22)
			actor.move_and_collide(step)
			actor.move_and_collide(Vector3.DOWN*0.34)
			actor.pose(delta,step,"Stürmt",false)
			record.label = "Stürmt"
			var moved := (actor.global_position-before).slide(Vector3.UP).length()
			if not record.data.hit and gap<1.45 and absf(foe.global_position.y-0.85-actor.global_position.y)<1.2:
				record.data.hit = true
				_all(&"_thud",[actor.global_position])
				world.characters._shove(foe.get_multiplayer_authority(),Vector3(record.data.way)*6.0+Vector3.UP*3.0,24)
				_rest(record,4.0)
			elif since>0.25 and moved<8.6*delta*0.35:
				_all(&"_thud",[actor.global_position+Vector3(record.data.way)*0.6])
				actor.remove_meta("armor")
				_set_stage(record,"benommen")
			elif since>1.9:
				_rest(record,3.0)
			return
		"benommen":
			record.label = "Benommen"
			world.extras.stand(record,delta,"Benommen",false,false)
			actor.reaction = 0.3
			if since>2.8:
				actor.set_meta("armor",true)
				_rest(record,2.0)
			return
	if not _wait(record) and gap>2.0 and gap<15.0 and world.extras.sees(actor,foe,16.0,true):
		_set_stage(record,"anlauf")
		_cry(record)
		return
	if gap<1.7:
		world.characters._hit(record,foe,14,1.5)
		world.extras.stand(record,delta,"Rammbock")
	else:
		world.extras.go(record,delta,there,2.9,"Rammbock")


## Zielt mit sichtbarem Laser. Der hängt der Bewegung hinterher: wer in Deckung geht oder rennt, entkommt.
func _do_nadel(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	var seen: bool = world.extras.sees(actor,foe,70.0,true)
	if record.data.stage=="zielt":
		var aim: Vector3 = record.data.aim
		record.data.aim = aim.lerp(foe.global_position+Vector3.UP*0.15,1.0-exp(-2.6*delta))
		record.data.blind = 0.0 if seen else float(record.data.get("blind",0.0))+delta
		actor.armed = true
		actor.response_look = record.data.aim
		world.extras.stand(record,delta,"Zielt")
		if fmod(since,0.10)<delta:
			_all(&"_laser",[record.id,record.data.aim,clampf(since/1.9,0.0,1.0)])
		if float(record.data.blind)>0.5 or gap<5.0:
			_all(&"_laser",[record.id,Vector3.INF,0.0])
			_rest(record,1.2)
		elif since>1.9:
			_all(&"_laser",[record.id,Vector3.INF,0.0])
			var off: float = Vector3(record.data.aim).distance_to(foe.global_position+Vector3.UP*0.15)
			world.field_site.police_shot(actor,record.data.aim,null)
			if off<0.75 and seen:
				world.field_site.melee._feedback(foe.get_multiplayer_authority(),52,actor.global_position+Vector3.UP*1.3,&"police",&"ammo_308",2,foe.global_position+Vector3.UP*0.1)
			_rest(record,3.4)
		return
	actor.armed = false
	if not _wait(record) and seen and gap>8.0:
		record.data.aim = foe.global_position+Vector3(randf_range(-1.5,1.5),0.6,randf_range(-1.5,1.5))
		record.data.blind = 0.0
		_set_stage(record,"zielt")
		_cry(record)
		return
	_keep(record,delta,there,gap,14.0,42.0,4.2,seen,"Nadel")


## Wirft Rauch vor die Füße und kommt darin mit der Flinte.
func _do_nebelkraehe(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, _since: float) -> void:
	var actor: Citizen = record.actor
	var seen: bool = world.extras.sees(actor,foe,24.0,true)
	if not _wait(record) and seen and gap<20.0:
		_cry(record)
		var hand := actor.global_position+Vector3.UP*1.5
		world.ordnance.throw_item(0,&"smoke_grenade",hand,Powers._lob(hand,actor.global_position.lerp(there,0.7),0.8))
		actor.strike = 0.3
		world.extras.flash(record,8)
		_rest(record,13.0)
		return
	if gap<11.0:
		world.extras.attack(actor,foe.get_multiplayer_authority(),4.0)
		if world.population.react_with_sidearm(actor,delta,true):
			record.label = "Nebelkrähe"
			return
	world.extras.go(record,delta,there,4.4,"Nebelkrähe")


## Flammenwerfer auf kurze Strecke. Der Tank auf dem Rücken geht beim Tod hoch.
func _do_zuendler(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	var seen: bool = world.extras.sees(actor,foe,12.0,true)
	if record.data.stage=="feuer":
		world.extras.stand(record,delta,"Zündler")
		if since>0.45 and world.clock.seconds()>float(record.data.next):
			record.data.next = world.clock.seconds()+0.11
			var from := actor.global_position+Vector3.UP*1.15-actor.global_basis.z*0.6
			var way: Vector3 = from.direction_to(Vector3(record.data.aim))
			record.data.aim = Vector3(record.data.aim).move_toward(foe.global_position,0.22)
			world.ordnance.flame(0,from,way)
		if since>1.9:
			_rest(record,2.0)
		return
	if not _wait(record) and seen and gap<7.5:
		record.data.aim = foe.global_position
		_set_stage(record,"feuer")
		_cry(record)
		return
	_keep(record,delta,there,gap,3.0,6.0,3.7,seen,"Zündler")


## Granaten im Bogen, aus sicherem Abstand. Aus der Nähe ist er hilflos.
func _do_knallfrosch(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	var seen: bool = world.extras.sees(actor,foe,30.0,true)
	if record.data.stage=="wurf":
		world.extras.stand(record,delta,"Zieht den Stift")
		if since>0.7:
			var hand := actor.global_position+Vector3.UP*1.6
			actor.strike = 0.3
			world.extras.flash(record,8)
			world.ordnance.throw_item(0,&"grenade",hand,Powers._lob(hand,there+Vector3(randf_range(-1.2,1.2),0,randf_range(-1.2,1.2)),1.0))
			_rest(record,4.6)
		return
	if not _wait(record) and seen and gap>7.0 and gap<24.0:
		_set_stage(record,"wurf")
		_cry(record)
		return
	if gap<2.0:
		world.characters._hit(record,foe,5,1.4)
	_keep(record,delta,there,gap,9.0,18.0,4.6,seen,"Knallfrosch")


## Brüllt die anderen an: heilt sie und treibt sie an. Selbst kämpft er nicht.
func _do_einpeitscher(record: Dictionary, delta: float, _foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	if record.data.stage=="brüllt":
		world.extras.stand(record,delta,"Brüllt")
		if since>0.8:
			for other in friends(actor,15.0):
				var full: int = int(other.get_meta("full_health",100))
				other.health = mini(full,other.health+35)
				if "next_response_action" in other:
					other.next_response_action = minf(other.next_response_action,world.clock.seconds()+0.2)
				var pal: Dictionary = world.extras.record_of(other)
				if not pal.is_empty() and pal.data.has("ready"):
					pal.data.ready = minf(float(pal.data.ready),world.clock.seconds()+0.6)
			_all(&"_cheer",[actor.global_position])
			_rest(record,6.5)
		return
	if not _wait(record) and (gap<24.0 or not friends(actor,15.0).is_empty()):
		_set_stage(record,"brüllt")
		_cry(record)
		return
	_keep(record,delta,there,gap,11.0,20.0,4.4,true,"Einpeitscher")


## Wer gerade auf seiner Seite kämpft.
func friends(actor: Node3D, reach: float) -> Array:
	return get_tree().get_nodes_in_group("county_actor").filter(func(other): return other!=actor and other.health>0 and (other.has_meta("gang") or other.has_meta("villain")) and other.global_position.distance_squared_to(actor.global_position)<reach*reach)


## Schießt ein Netz. Drinnen kommt man kaum vom Fleck; die Benutzen-Taste reißt es schneller auf.
func _do_fallensteller(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	var seen: bool = world.extras.sees(actor,foe,18.0,true)
	if record.data.stage=="netz":
		world.extras.stand(record,delta,"Zielt mit dem Netz")
		if since>0.75:
			var from := actor.global_position+Vector3.UP*1.3
			# Das Netz fliegt dorthin, wo man beim Abschuss stand.
			_all(&"_throw_net",[from,foe.global_position,foe.get_multiplayer_authority()])
			_rest(record,7.0)
		return
	if not _wait(record) and seen and gap<13.0:
		_set_stage(record,"netz")
		_cry(record)
		return
	if gap<1.55:
		world.characters._hit(record,foe,11,1.0)
		world.extras.stand(record,delta,"Fallensteller")
	else:
		world.extras.go(record,delta,there,4.1,"Fallensteller")


## Rennt mit laufender Säge heran. Jeder harte Treffer bringt ihn kurz aus dem Tritt.
func _do_kettenhund(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, _since: float) -> void:
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	var last := int(record.data.get("felt",actor.health))
	if last-actor.health>=25:
		record.data.stagger = now+0.55
	record.data.felt = actor.health
	if now>float(record.data.get("noise",0.0)):
		record.data.noise = now+1.5
		_all(&"_saw",[record.id,gap<2.2])
	if now>float(record.data.get("yell",0.0)) and gap<16.0:
		record.data.yell = now+9.0
		_cry(record)
	if now<float(record.data.get("stagger",0.0)):
		world.extras.stand(record,delta,"Strauchelt")
	elif gap<1.65:
		world.characters._hit(record,foe,13,0.55)
		world.extras.stand(record,delta,"Kettenhund")
	else:
		world.extras.go(record,delta,there,5.0 if gap<22.0 else 3.6,"Kettenhund")


## Verschwindet im Rauch und taucht hinter einem auf. Dann bleibt ein Augenblick, sich umzudrehen oder wegzurennen.
func _do_schattenklinge(record: Dictionary, delta: float, foe: CharacterBody3D, there: Vector3, gap: float, since: float) -> void:
	var actor: Citizen = record.actor
	match str(record.data.stage):
		"weg":
			world.extras.stand(record,delta,"Löst sich auf")
			if since>0.35:
				var behind := _behind(foe,actor)
				if behind.is_finite():
					_jump(record,behind)
					_set_stage(record,"stich")
				else:
					_rest(record,2.0)
			return
		"stich":
			world.extras.stand(record,delta,"Holt aus")
			if since>0.62:
				actor.strike = 0.3
				world.extras.flash(record,8)
				if gap<2.1:
					world.field_site.melee._feedback(foe.get_multiplayer_authority(),27,actor.global_position,&"")
				_set_stage(record,"flucht")
			return
		"flucht":
			world.extras.stand(record,delta,"Schattenklinge")
			if since>0.55:
				var spot := spot_near(foe) if foe.global_position.y>-20.0 and randf()<0.5 else Vector3.INF
				if spot.is_finite() and spot.distance_to(foe.global_position)<45.0:
					_jump(record,spot)
				_rest(record,5.0)
			return
	if not _wait(record) and gap<18.0 and world.extras.sees(actor,foe,18.0,true):
		_all(&"_poof",[actor.global_position])
		_set_stage(record,"weg")
		_cry(record)
		return
	if gap<1.6:
		world.characters._hit(record,foe,12,1.3)
		world.extras.stand(record,delta,"Schattenklinge")
	else:
		world.extras.go(record,delta,there,4.3,"Schattenklinge")


func _behind(foe: CharacterBody3D, actor: Citizen) -> Vector3:
	var back := Vector3.BACK.rotated(Vector3.UP,foe.facing_heading())
	var space := get_world_3d().direct_space_state
	for turn: float in [0.0,0.5,-0.5,1.0,-1.0]:
		var at: Vector3 = foe.global_position+back.rotated(Vector3.UP,turn)*1.55
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(foe.global_position,at,1,[foe.get_rid(),actor.get_rid()])).is_empty():
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.DOWN*1.8,1,[foe.get_rid(),actor.get_rid()]))
		if not ground.is_empty() and not world.characters._blocked(ground.position):
			return ground.position
	return Vector3.INF


func _jump(record: Dictionary, at: Vector3) -> void:
	_all(&"_poof",[record.actor.global_position])
	record.actor.global_position = at
	record.actor.navigation.clear()
	_all(&"_poof",[at])


func _dead(record: Dictionary, killer: int) -> void:
	var at: Vector3 = record.actor.global_position
	var row: Dictionary = KINDS[record.kind]
	_all(&"_laser",[record.id,Vector3.INF,0.0])
	for drop: Array in drops(record.kind):
		if randf()*100.0<float(drop[1]):
			world.field_site.spawn_collectible(drop[0],1,{},at+Vector3(randf_range(-0.6,0.6),0.6,randf_range(-0.6,0.6)))
	if killer>0:
		world.market.reward(killer,int(row.money),int(row.money)/4,"%s besiegt" % row.name)
	if record.kind==&"zuendler":
		# Der Tank fängt Feuer: kurz danach knallt es, Zeit genug zum Weggehen.
		world.ordnance.ignite(at,killer,4.0)
		get_tree().create_timer(1.1).timeout.connect(func(): world.ordnance.explode(at+Vector3.UP*0.6,3.2,killer))


## Eigene Beute, auch für die Enzyklopädie (bestiary.gd).
static func drops(kind: StringName) -> Array:
	return {&"blitzer":[[&"prod",35],[&"tactical_gloves",40]],&"rammbock":[[&"heavy_vest",60],[&"sledge",30]],&"nadel":[[&"scope",30]],&"nebelkraehe":[[&"smoke_grenade",80]],
		&"zuendler":[[&"gas_cartridge",90],[&"molotov",50],[&"flamethrower",6]],&"knallfrosch":[[&"grenade",85],[&"flashbang",35]],&"einpeitscher":[[&"first_aid",60],[&"gold_ingot",20]],
		&"fallensteller":[[&"baton",50],[&"crossbow",12],[&"ammo_arrow",60]],&"kettenhund":[[&"chainsaw",100],[&"cleaver",25]],&"schattenklinge":[[&"katana",20],[&"smoke_grenade",50]]}[kind]


# ---------------------------------------------------------------- Bild und Ton auf jedem Rechner

func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv(&"rpc",[method]+args)


@rpc("authority","call_remote","unreliable")
func _crackle(at: Vector3) -> void:
	for i in 2:
		var from := at+Vector3(randf_range(-0.3,0.3),randf_range(0.8,1.6),randf_range(-0.3,0.3))
		world.extras._zap(from,from+Vector3(randf_range(-0.6,0.6),randf_range(-0.4,0.4),randf_range(-0.6,0.6)))
	Sounds.play_at(self,&"prod_zap",at+Vector3.UP,26.0,-10.0,randf_range(0.7,0.9))


@rpc("authority","call_remote","unreliable")
func _thud(at: Vector3) -> void:
	Sounds.play_at(self,&"object_impact",at+Vector3.UP,40.0,2.0,0.55)
	for i in 6:
		world.ordnance.puff(at+Vector3.UP*0.2,Vector3(randf_range(-2,2),randf_range(0.3,1.4),randf_range(-2,2)),0.8,0.2,0.8,0,2.0)


@rpc("authority","call_remote","unreliable")
func _poof(at: Vector3) -> void:
	Sounds.play_at(self,&"cloth",at+Vector3.UP,22.0,0.0,0.6)
	for i in 12:
		world.ordnance.puff(at+Vector3(randf_range(-0.3,0.3),randf_range(0.2,1.7),randf_range(-0.3,0.3)),Vector3(randf_range(-1,1),randf_range(-0.2,0.8),randf_range(-1,1)),randf_range(0.5,0.9),0.25,0.9,0,1.5)


@rpc("authority","call_remote","unreliable")
func _cheer(at: Vector3) -> void:
	Sounds.play_at(self,&"pan_gong",at+Vector3.UP,36.0,-9.0,0.6)
	for i in 14:
		var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/14.0)
		world.ordnance.puff(at+Vector3.UP*0.5+way,way*7.0,0.6,0.2,0.6,0,1.0)


@rpc("authority","call_remote","unreliable")
func _saw(id: int, cutting: bool) -> void:
	if world.extras.all.has(id) and is_instance_valid(world.extras.all[id].actor):
		Sounds.play_at(self,&"saw_cut" if cutting else &"saw_idle",world.extras.all[id].actor.global_position+Vector3.UP,48.0,-3.0,randf_range(0.96,1.04))


@rpc("authority","call_remote","unreliable")
func _laser(id: int, to: Vector3, share: float) -> void:
	if not to.is_finite():
		if _beams.has(id):
			_beams[id].queue_free()
			_beams.erase(id)
		return
	var record: Dictionary = world.extras.all.get(id,{})
	if record.is_empty() or not is_instance_valid(record.actor):
		return
	if not _beams.has(id):
		var beam := MeshInstance3D.new()
		beam.mesh = BoxMesh.new()
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.material_override = paint
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.top_level = true
		add_child(beam)
		_beams[id] = beam
	var from: Vector3 = record.actor.gun_point() if record.actor.has_method("gun_point") else record.actor.global_position+Vector3.UP*1.35
	var way := from.direction_to(to)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+way*80.0,1,[record.actor.get_rid()]))
	var end: Vector3 = hit.position if not hit.is_empty() else from+way*80.0
	var line: MeshInstance3D = _beams[id]
	var wide := lerpf(0.010,0.032,share)
	line.global_transform = Transform3D(Basis.looking_at(way,Vector3.UP if absf(way.y)<0.98 else Vector3.RIGHT)*Basis.from_scale(Vector3(wide,wide,from.distance_to(end))),(from+end)*0.5)
	line.material_override.albedo_color = Color(1.0,0.12+0.5*float(share>0.85),0.08,lerpf(0.35,0.95,share))


## Netz: fliegt in 0,45 s zum Ziel. Wer dann noch dort steht, hängt drin.
@rpc("authority","call_remote","reliable")
func _throw_net(from: Vector3, to: Vector3, peer: int) -> void:
	var web := _net_mesh(1.0)
	add_child(web)
	web.global_position = from
	_nets.append({"from":from,"to":to,"t":0.0,"node":web,"peer":peer})
	Sounds.play_at(self,&"swish",from,24.0,0.0,0.6)


func _net_mesh(wide: float) -> MeshInstance3D:
	var web := MeshInstance3D.new()
	var line := ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("#d9cfae")
	line.surface_begin(Mesh.PRIMITIVE_LINES,paint)
	for i in 9:
		var x := (i/8.0-0.5)*wide*1.7
		for k in 8:
			var a := (k/8.0-0.5)*wide*1.7
			var b := ((k+1)/8.0-0.5)*wide*1.7
			for pair in [[Vector3(x,a,0),Vector3(x,b,0)],[Vector3(a,x,0),Vector3(b,x,0)]]:
				for point: Vector3 in pair:
					line.surface_add_vertex(point+Vector3(0,0,(point.x*point.x+point.y*point.y)*0.35))
	line.surface_end()
	web.mesh = line
	return web


func _move_nets(delta: float) -> void:
	for net in _nets.duplicate():
		net.t += delta/0.45
		var web: Node3D = net.node
		var share := minf(1.0,float(net.t))
		web.global_position = Vector3(net.from).lerp(net.to,share)+Vector3.UP*0.35*sin(PI*share)
		var way: Vector3 = Vector3(net.from).direction_to(net.to)
		web.global_basis = Basis.looking_at(way,Vector3.UP if absf(way.y)<0.98 else Vector3.RIGHT)*Basis.from_scale(Vector3.ONE*lerpf(0.15,1.0,share))
		if share<1.0:
			continue
		_nets.erase(net)
		get_tree().create_timer(1.2).timeout.connect(web.queue_free)
		var player := world.players.get_node_or_null(str(net.peer)) as CharacterBody3D
		if player and player.is_multiplayer_authority() and player.global_position.distance_to(net.to)<1.25 and player.health>0:
			catch(player)


func catch(player: CharacterBody3D) -> void:
	_snared = NET_TIME
	player.gear.notice("Im Netz! [%s] mehrmals drücken, um dich loszureißen." % preload("res://keybindings.gd").display_name(&"interact"))
	Sounds.play_effect(self,&"cloth",0.0,0.7)


## Faktor für das eigene Tempo (player.gd).
func pace() -> float:
	return 0.16 if _snared>0.0 else 1.0


func _tick_own(delta: float) -> void:
	if _snared<=0.0:
		if _mesh_over and _mesh_over.visible:
			_mesh_over.hide()
		return
	_snared -= delta
	if Input.is_action_just_pressed("interact"):
		_snared -= 0.42
		Sounds.play_effect(self,&"cloth",-8.0,randf_range(0.9,1.2))
	if not _mesh_over:
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		_mesh_over = Control.new()
		_mesh_over.set_anchors_preset(Control.PRESET_FULL_RECT)
		_mesh_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mesh_over.draw.connect(_paint_net)
		layer.add_child(_mesh_over)
	_mesh_over.show()
	_mesh_over.queue_redraw()


func _paint_net() -> void:
	var area := _mesh_over.size
	var step := area.y/7.0
	var sway := sin(Time.get_ticks_msec()*0.02)*4.0*clampf(_snared,0.0,1.0)
	for i in range(-8,24):
		for way: float in [1.0,-1.0]:
			var x := i*step+sway
			var from := Vector2(x,0) if way>0.0 else Vector2(x,area.y)
			_mesh_over.draw_line(from,from+Vector2(area.y,area.y*way),Color("#1a1712"),9.0,true)
			_mesh_over.draw_line(from,from+Vector2(area.y,area.y*way),Color("#cbbd95"),5.0,true)


## Ausrüstung am Körper: Akkupack, Tank, Granatengurt … Neu angebracht, sobald die Figur einen neuen Körper hat.
func _draw_kit() -> void:
	for record in world.extras.all.values():
		if not KINDS.has(record.kind) or not is_instance_valid(record.actor):
			continue
		var body: Node3D = record.actor.body
		if not is_instance_valid(body) or not is_instance_valid(body.get("_torso")):
			continue
		if int(record.get("kit",0))!=body.get_instance_id():
			record.kit = body.get_instance_id()
			dress(body,record.kind)
		var tool: StringName = KINDS[record.kind].tool
		if tool!=&"" and record.actor.health>0:
			body.set_carried_item(tool)


static func dress(body: Node3D, kind: StringName) -> void:
	var rig := Props.pivot(body._torso,Vector3(0,0.24,0))
	rig.name = "Ruestzeug"
	var dark := Props.material("#1b1e21",0.2,0.6)
	var steel := Props.material("#8b959c",0.3,0.4)
	var tint := Props.material(KINDS[kind].tint,0.1,0.6)
	match kind:
		&"blitzer":
			var glow := Props.material("#8fe9ff")
			glow.emission_enabled = true
			glow.emission = Color("#58d8ff")
			glow.emission_energy_multiplier = 1.8
			Props.box(rig,Vector3(0.30,0.34,0.13),Vector3(0,0.02,0.20),dark)
			for side in [-1,1]:
				Props.cylinder(rig,0.030,0.30,Vector3(side*0.09,0.04,0.28),glow)
				Props.cylinder(rig,0.036,0.05,Vector3(side*0.09,0.20,0.28),steel)
				Props.box(rig,Vector3(0.05,0.30,0.02),Vector3(side*0.13,0.05,-0.15),tint)
			Props.cylinder(rig,0.008,0.26,Vector3(0.12,0.34,0.20),steel)
		&"rammbock":
			Props.box(rig,Vector3(0.44,0.34,0.07),Vector3(0,0.04,-0.17),tint)
			for i in 3:
				Props.box(rig,Vector3(0.46,0.035,0.02),Vector3(0,-0.08+i*0.12,-0.21),dark)
			for side in [-1,1]:
				Props.box(rig,Vector3(0.20,0.15,0.28),Vector3(side*0.30,0.20,0),tint)
				Props.box(rig,Vector3(0.21,0.04,0.29),Vector3(side*0.30,0.13,0),dark)
				Props.box(rig,Vector3(0.045,0.05,0.09),Vector3(side*0.30,0.30,-0.02),steel)
		&"nadel":
			# Tarnnetz-Umhang und Entfernungsmesser
			for i in 9:
				Props.box(rig,Vector3(0.12,0.05,0.04),Vector3(-0.17+(i%3)*0.17,0.18-int(i/3)*0.15,0.16+0.02*(i%2)),Props.material(["#4a5a3a","#6a6a42","#2f3a26"][i%3])).rotation.z = 0.3*(i%2*2-1)
			Props.box(rig,Vector3(0.09,0.07,0.08),Vector3(0.15,0.05,-0.18),dark)
		&"nebelkraehe":
			Props.box(rig,Vector3(0.28,0.30,0.14),Vector3(0,0.02,0.20),tint)
			for i in 4:
				Props.cylinder(rig,0.028,0.13,Vector3(-0.12+i*0.08,-0.10,-0.18),Props.material("#6f8466"))
				Props.cylinder(rig,0.030,0.03,Vector3(-0.12+i*0.08,-0.06,-0.18),Props.material("#e7e2d4"))
		&"zuendler":
			var red := Props.material("#c8452e",0.2,0.45)
			for side in [-1,1]:
				Props.cylinder(rig,0.080,0.40,Vector3(side*0.09,0.03,0.24),red)
				Props.cylinder(rig,0.050,0.07,Vector3(side*0.09,0.26,0.24),steel)
			Props.box(rig,Vector3(0.38,0.05,0.18),Vector3(0,0.10,0.22),dark)
			Props.cylinder(rig,0.016,0.46,Vector3(0.24,-0.12,0.02),dark).rotation.x = 1.2
			Props.cylinder(rig,0.034,0.26,Vector3(0.24,-0.18,-0.30),steel).rotation.x = PI*0.5
		&"knallfrosch":
			for i in 5:
				var at := Vector3(-0.17+i*0.085,0.16-i*0.075,-0.175)
				Props.ellipsoid(rig,Vector3(0.034,0.042,0.034),at,Props.material("#4f5f3a",0.1,0.6))
				Props.cylinder(rig,0.012,0.03,at+Vector3.UP*0.045,steel)
			Props.box(rig,Vector3(0.44,0.05,0.02),Vector3(0,0.01,-0.150),Props.material("#5a4030")).rotation.z = -0.72
			Props.box(rig,Vector3(0.22,0.20,0.16),Vector3(0.10,-0.16,0.22),Props.material("#5a4030"))
		&"einpeitscher":
			var horn := Props.taper(rig,0.040,0.120,0.24,1.0,Vector3(0,0.40,0.18),tint)
			horn.rotation.x = -PI*0.5
			Props.cylinder(rig,0.12,0.02,Vector3(0,0.40,0.055),steel).rotation.x = PI*0.5
			Props.box(rig,Vector3(0.26,0.24,0.12),Vector3(0,0.05,0.20),dark)
			for side in [-1,1]:
				Props.cylinder(rig,0.055,0.02,Vector3(side*0.065,0.06,0.265),steel).rotation.x = PI*0.5
			Props.cylinder(rig,0.012,0.22,Vector3(0,0.24,0.19),steel)
		&"fallensteller":
			for i in 5:
				var bow := Props.cylinder(rig,0.16-absf(i-2)*0.012,0.018,Vector3(0,0.02,0.19+i*0.022),Props.material("#cbbd95"))
				bow.rotation.x = PI*0.5
			Props.box(rig,Vector3(0.05,0.44,0.03),Vector3(-0.10,0.05,-0.15),Props.material("#5a4030")).rotation.z = 0.5
			for side in [-1,1]:
				Props.box(rig,Vector3(0.10,0.05,0.03),Vector3(side*0.12,-0.16,-0.16),steel)
		&"kettenhund":
			for i in 10:
				var turn := TAU*i/10.0
				Props.box(rig,Vector3(0.055,0.030,0.022),Vector3(sin(turn)*0.23,-0.16+0.02*(i%2),cos(turn)*0.17),steel).rotation.y = turn
			Props.box(rig,Vector3(0.30,0.40,0.02),Vector3(0,-0.08,-0.165),Props.material("#6a4a34"))
			Props.box(rig,Vector3(0.10,0.12,0.012),Vector3(0.05,-0.02,-0.180),Props.material("#6d1512"))
		&"schattenklinge":
			var scabbard := Props.box(rig,Vector3(0.035,0.70,0.045),Vector3(0.02,0.04,0.19),Props.material("#1b1622"))
			scabbard.rotation.z = 0.75
			Props.box(rig,Vector3(0.40,0.055,0.03),Vector3(0,-0.14,-0.145),tint)
			for side in [-1,1]:
				Props.box(rig,Vector3(0.05,0.42,0.012),Vector3(side*0.06,0.0,0.24),Props.material("#7a1626")).rotation.z = side*0.12
	for part: GeometryInstance3D in rig.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 70.0
