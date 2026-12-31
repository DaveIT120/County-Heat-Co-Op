extends Node3D
## Wer in den Kanälen lebt (county_canals.gd). Drei Seiten, die sich gegenseitig bekämpfen: Monster, Kanalbewohner und
## die Polizei, die Gesuchten nach unten folgt. Der Host lässt Gruppen außer Sicht rund um die Spieler entstehen und denkt
## für sie. Über jedem Kopf stehen Stufe, Name und Lebensbalken. Tiefer heißt: mehr, zäher und bessere Beute.

const Props := preload("res://prop_mesh.gd")
const Looks := preload("res://gang_looks.gd")
const Sounds := preload("res://field_audio.gd")
const Citizen := preload("res://city_resident.gd")
const Plan := preload("res://canal_plan.gd")
const SIGHT := 17.0
const MOST := 18
const LEVELS := [4,9,16,23,31,40,50,60]
## side, name, life, speed, damage, pause, from (ab Ebene), group [von, bis], sets, tint, skin, tool, money
const KINDS := {
	&"kanal_ratte":{"side":"monster","name":"Rattenmensch","life":70,"speed":5.0,"damage":8,"pause":0.9,"from":1,"group":[2,4],"sets":["b_tank"],"tint":"#4a4038","skin":"#6d6058","money":35,"voice":"bande_3","lines":["Fiep! Frisches!","Meins! Meins!","Knabbern!"],
		"where":"In allen Kanälen, immer im Rudel","text":"Schnell, schwach und nie allein. Im Gang mit dem Rücken zur Wand kommen sie nur einzeln heran.","rarity":2},
	&"kanal_pilz":{"side":"monster","name":"Pilzkopf","life":120,"speed":2.2,"damage":10,"pause":1.4,"from":1,"group":[1,2],"sets":["b_mantel"],"tint":"#5a4a6a","skin":"#b9ab98","money":50,"voice":"boss_2","lines":["Atme … tief … ein …","Wir wachsen."],
		"where":"Feuchte Ecken aller Ebenen, oft im Pilzgewölbe","text":"Hüllt sich in eine Sporenwolke, die in der Nähe wehtut. Beim Sterben platzt er. Auf Abstand erledigen.","rarity":2},
	&"kanal_schleim":{"side":"monster","name":"Schlammling","life":170,"speed":2.6,"damage":14,"pause":1.6,"from":2,"group":[1,2],"sets":["b_daune"],"tint":"#4f6a2a","skin":"#5f8a34","money":70,"voice":"boss_3","lines":["Blubb.","Komm … bleib … kleben …"],
		"where":"Ab Ebene 2, am Wasser","text":"Spuckt Säure im Bogen dorthin, wo du stehst. Seitlich weggehen, dann ist er wehrlos.","rarity":3},
	&"kanal_angler":{"side":"monster","name":"Laternenfisch","life":150,"speed":3.6,"damage":18,"pause":1.3,"from":3,"group":[1,1],"sets":["b_kutte"],"tint":"#1f3440","skin":"#33505a","money":95,"voice":"boss_1","lines":["Folge dem Licht …","Näher. Näher."],
		"where":"Ab Ebene 3. Das kleine Licht im Dunkeln ist keine Lampe","text":"Lockt mit einem Licht und reißt dich aus sieben Metern zu sich heran. Deckung hilft.","rarity":4},
	&"kanal_assel":{"side":"monster","name":"Panzerassel","life":260,"speed":2.4,"damage":22,"pause":1.7,"from":4,"group":[1,2],"sets":["b_weste"],"tint":"#3f3a34","skin":"#7a7468","money":120,"voice":"boss_3","lines":["KRRRK.","Klack. Klack."],
		"where":"Ab Ebene 4","text":"Vorn hält der Panzer fast alles ab. Lauf um sie herum, der Rücken ist weich.","rarity":4,"meta":{"front_shield":true}},
	&"kanal_kroko":{"side":"monster","name":"Abwasserkrokodil","life":380,"speed":3.0,"damage":26,"pause":1.5,"from":5,"group":[1,1],"sets":["b_leder"],"tint":"#2f4a30","skin":"#4a6b3f","money":190,"voice":"boss_1","lines":["GRRRAAH!","Handtasche? HANDTASCHE?!"],
		"where":"Ab Ebene 5, liebt Wasserbecken","text":"Duckt sich kurz und schnellt dann geradeaus vor. Im letzten Moment ausweichen.","rarity":4},
	&"kanal_koenig":{"side":"monster","name":"Der Abflusskönig","life":2600,"speed":3.2,"damage":34,"pause":1.4,"from":99,"group":[1,1],"sets":["b_pelz","x_kette"],"tint":"#7a2430","skin":"#7f8f5a","money":6000,"voice":"boss_1","lines":["WER PLANSCHT IN MEINEM REICH?!","Alles, was ihr wegspült, gehört MIR!","Ratten! Zu mir!"],
		"where":"Auf seinem Thron, Ebene 8","text":"Stürmt, spuckt und ruft Ratten. Nach zwei Spieltagen sitzt wieder einer auf dem Thron.","rarity":5},
	&"kanal_penner":{"side":"hobo","name":"Kanalgänger","life":90,"speed":3.4,"damage":9,"pause":1.2,"from":1,"group":[1,3],"sets":["h_binden","b_mantel"],"tint":"#5b5142","tool":&"bat","money":25,"voice":"mann_2","calm":0.6,"lines":["Das ist MEIN Schlafplatz!","Hier unten gelten keine Gesetze.","Hast du 'ne Dose Bohnen?"],
		"where":"In den oberen Ebenen, oft friedlich","text":"Viele lassen dich in Ruhe, solange du sie in Ruhe lässt. Monster und Polizei können sie nicht leiden.","rarity":1},
	&"kanal_ritter":{"side":"hobo","name":"Müllritter","life":230,"speed":3.0,"damage":18,"pause":1.5,"from":2,"group":[1,1],"sets":["h_eisen","b_weste"],"tint":"#7a7f84","tool":&"pan","money":90,"voice":"boss_2","calm":0.25,"lines":["Für die Tonne und die Ehre!","Knie nieder vor dem Deckel!"],
		"where":"Ab Ebene 2","text":"Rüstung aus Topfdeckeln, vorn schwer zu treffen. Von der Seite scheppert es am besten.","rarity":3,"meta":{"front_shield":true}},
	&"kanal_flasche":{"side":"hobo","name":"Flaschengeist","life":110,"speed":3.6,"damage":8,"pause":1.3,"from":3,"group":[1,2],"sets":["h_tuch","b_kutte"],"tint":"#7a4a2a","money":80,"voice":"bande_2","calm":0.0,"lines":["Prost!","Das brennt im Abgang!"],
		"where":"Ab Ebene 3","text":"Wirft brennende Flaschen und rennt danach weg.","rarity":3},
	&"kanal_narbe":{"side":"hobo","name":"Vernarbter Kobun","life":240,"speed":4.4,"damage":20,"pause":1.0,"from":3,"group":[1,2],"sets":["h_klappe","b_tank"],"tint":"#c9c4bb","tool":&"","money":140,"voice":"bande_1","calm":0.0,"lines":["Der Oyabun hat mich hier vergessen.","Fäuste reichen."],
		"where":"Ab Ebene 3, verstoßen aus Kurogane","text":"Kämpft mit bloßen Fäusten, aber schnell und hart. Nicht einkreisen lassen.","rarity":3},
	&"kanal_putzer":{"side":"hobo","name":"Dunkler Putzmann","life":280,"speed":3.4,"damage":24,"pause":1.5,"from":5,"group":[1,1],"sets":["h_gas","b_weste"],"tint":"#7a3a9a","tool":&"sledge","money":170,"voice":"boss_3","calm":0.0,"lines":["Hier war sauber.","Ich wische dich weg."],
		"where":"Ab Ebene 5","text":"Holt weit aus und trifft schwer. Zwischen zwei Schlägen hast du viel Zeit.","rarity":4},
	# gun: Schusswaffe, burst [Schüsse, Abstand, Pause], shot Schaden je Kugel, keep [zu nah, zu weit]
	&"kanal_schuetze":{"side":"monster","name":"Rattenschütze","life":85,"speed":4.4,"damage":8,"pause":1.0,"from":1,"group":[2,3],"sets":["b_weste"],"tint":"#3d4436","skin":"#6d6058","gun":&"machine_pistol","burst":[4,0.11,1.5],"shot":6,"keep":[4.0,13.0],"money":60,"voice":"bande_3","lines":["Fiep! Feuer frei!","Der hat auch 'ne Knarre!","Nachladen! Nachladen!"],
		"where":"In allen Kanälen, oft zu zweit oder dritt","text":"Kurze Feuerstöße aus der Maschinenpistole. Zwischen den Stößen ist Zeit genug, um die Ecke zu kommen.","rarity":2},
	&"kanal_tonne":{"side":"hobo","name":"Tonnenschreck","life":190,"speed":3.0,"damage":14,"pause":1.3,"from":1,"group":[1,1],"sets":["h_eisen","b_weste"],"tint":"#6a5a3a","gun":&"pump_shotgun","burst":[1,0.0,1.7],"shot":26,"keep":[2.2,8.0],"money":90,"voice":"boss_2","calm":0.15,"lines":["Klopf, klopf.","Runter von meinem Gulli!"],
		"where":"In allen Kanälen","text":"Trägt ein halbes Fass am Leib und eine Schrotflinte in der Hand. Nah tut sie sehr weh, ab zehn Metern kaum noch.","rarity":3,"meta":{"front_shield":true}},
	&"kanal_frosch":{"side":"monster","name":"Harpunenfrosch","life":110,"speed":4.0,"damage":10,"pause":1.2,"from":2,"group":[1,2],"sets":["b_tank"],"tint":"#2f5a48","skin":"#5fa04a","gun":&"crossbow","burst":[1,0.0,2.3],"shot":24,"keep":[5.0,15.0],"money":95,"voice":"boss_3","lines":["Quak. Getroffen.","Halt mal still. Quak."],
		"where":"Ab Ebene 2, gern am Wasser","text":"Zielt in Ruhe und trifft gut, braucht nach jedem Bolzen aber lange. Geh ihn direkt danach an.","rarity":3},
	&"kanal_spore":{"side":"monster","name":"Sporenwerfer","life":130,"speed":2.8,"damage":9,"pause":1.4,"from":2,"group":[1,1],"sets":["b_mantel"],"tint":"#6a2f2a","skin":"#c9b8a4","lob":true,"money":100,"voice":"boss_2","lines":["Fang … meine … Kinder …","Blüh."],
		"where":"Ab Ebene 2, oft hinter Pilzköpfen","text":"Wirft Sporenbälle im hohen Bogen, die als Wolke liegen bleiben. Nicht am selben Fleck stehen bleiben.","rarity":3},
	&"kanal_platzer":{"side":"monster","name":"Säureplatzer","life":45,"speed":5.8,"damage":22,"pause":1.0,"from":2,"group":[1,3],"sets":["b_tank"],"tint":"#7a8a2a","skin":"#b8d13a","money":45,"voice":"bande_3","lines":["Hihihihi!","Umarmung!"],
		"where":"Ab Ebene 2","text":"Rennt auf dich zu und platzt. Schieß früh oder stoß ihn mit der Waffe weg.","rarity":3},
	&"kanal_fleder":{"side":"monster","name":"Fledermensch","life":120,"speed":5.2,"damage":16,"pause":1.1,"from":3,"group":[1,2],"sets":["b_mantel"],"tint":"#2a2230","skin":"#5a4a52","money":110,"voice":"boss_f","lines":["Skriiii!","Ich höre dein Herz."],
		"where":"Ab Ebene 3","text":"Springt weit und schreit so laut, dass es dich zurückwirft. Nach dem Schrei steht er still.","rarity":4},
	&"kanal_jaeger":{"side":"hobo","name":"Rattenfänger","life":150,"speed":3.4,"damage":12,"pause":1.2,"from":4,"group":[1,1],"sets":["h_tuch","b_mantel"],"tint":"#4a3a2a","gun":&"light_carbine","burst":[3,0.16,1.9],"shot":15,"keep":[8.0,17.0],"laser":true,"money":190,"voice":"boss_2","calm":0.0,"lines":["Ich fange nicht nur Ratten.","Nicht zappeln."],
		"where":"Ab Ebene 4","text":"Sein roter Zielstrahl verrät ihn. Wenn er still auf dir steht, kommt gleich der Feuerstoß.","rarity":4},
	&"kanal_kroete":{"side":"monster","name":"Krötenkoloss","life":620,"speed":2.0,"damage":28,"pause":1.6,"from":5,"group":[1,1],"sets":["b_leder","x_kette"],"tint":"#5a4a2a","skin":"#7a8a4a","gun":&"minigun","burst":[16,0.075,3.2],"shot":6,"keep":[3.0,14.0],"weight":0.45,"money":420,"voice":"boss_1","lines":["QUOOOAAK!","Mittagessen mit Beilage."],
		"where":"Ab Ebene 5, selten","text":"Die Trommel muss erst anlaufen, dann wird es laut. Hinter eine Säule, warten, und wenn sie ausläuft, alles auf ihn.","rarity":5},
	# Nur in Rauschwellen (canal_happenings.gd)
	&"kanal_echo":{"side":"monster","name":"Trugbild","life":1,"speed":6.2,"damage":0,"pause":1.0,"from":99,"group":[3,5],"sets":["b_kutte"],"tint":"#a04ad0","skin":"#d08aff","money":2,"voice":"boss_f","lines":["Bin ich echt?","Hinter dir."],
		"where":"Nur wenn der Rausch richtig zuschlägt","text":"Gibt es nicht. Verschwindet, sobald es dich oder eine Kugel berührt.","rarity":3},
}
const PAULE := &"kanal_paule"
const OPFER := &"kanal_opfer"
const COP := &"canal_cop"
const LOOT := [
	[&"bandage",&"cash_bundle",&"stim_speed",&"knife",&"ammo_45acp",&"stim_pain"],
	[&"bandage",&"first_aid",&"cash_bundle",&"stim_regen",&"stim_tough",&"antique_coin",&"stim_sense"],
	[&"gold_watch",&"cash_bundle",&"grenade",&"stim_power",&"first_aid",&"stim_reload",&"antique_coin"],
	[&"stim_health",&"stim_second",&"pearl_necklace",&"cash_bundle",&"gold_watch",&"scarab_amulet"],
	[&"gold_watch",&"briefcase",&"coin_album",&"grenade",&"heavy_vest",&"stim_aim",&"ruby_necklace"],
	[&"gold_ingot",&"briefcase",&"stim_full",&"ruby_necklace",&"heavy_vest",&"stim_revive"],
	[&"gold_ingot",&"diamond_ring",&"scarab_amulet",&"ming_vase",&"stim_full",&"stim_second"],
	[&"gold_ingot",&"diamond_ring",&"diamond_ring",&"gold_ingot",&"stim_full"],
]

var world: Node3D
var canals: Node3D
var _tick := 0.0
var _calm := {}
var _patrol := {}
## Ebene/Feld -> Spieltag, an dem dort Beute lag
var _taken := {}
var king_day := -9.0
var _balls: Array = []
var _clouds: Array = []


func setup(owner: Node3D, home: Node3D) -> void:
	world = owner
	canals = home
	name = "Bewohner"
	for kind: StringName in KINDS:
		world.extras.brains[kind] = _think
		world.extras.deaths[kind] = _dead
	world.extras.brains[COP] = _think
	world.extras.deaths[COP] = _cop_dead


func reset_session() -> void:
	_calm.clear()
	_patrol.clear()
	_taken.clear()
	king_day = -9.0
	for entry in _balls+_clouds:
		entry.node.queue_free()
	_balls.clear()
	_clouds.clear()


static func side_of(kind: StringName) -> String:
	return "cop" if kind==COP else str(KINDS[kind].side) if KINDS.has(kind) else ""


func _days() -> float:
	return world.clock.minutes/1440.0


# ---------------------------------------------------------------- Wer wann kommt (Host)

func locals() -> Array:
	return world.extras.live().filter(func(record): return side_of(record.kind)!="")


func place(kind: StringName, level: int, at: Vector3) -> Dictionary:
	var row: Dictionary = KINDS[kind]
	var grade: int = 60 if kind==&"kanal_koenig" else maxi(1,LEVELS[level-1]+randi_range(-2,2))
	var life := roundi(float(row.life)*(1.0+(0.0 if kind==&"kanal_koenig" else grade*0.022)))
	var seed_value := randi()
	var worn: Dictionary = Looks.mix(row.sets,seed_value,Color(row.tint))
	if row.has("skin"):
		worn.tints.skin = row.skin
	var meta := {"stash_guard":true,"villain":true,"canal":true}
	meta.merge(row.get("meta",{}))
	return world.extras.spawn(kind,at,randf()*TAU,{"title":row.name,"sidearm":row.get("gun",&""),"seed":seed_value,"health":life,"voice":row.voice,"meta":meta,"appearance":worn,"grade":grade},
		{"level":level,"next":0.0,"ready":world.clock.seconds()+1.0,"stage":"","since":0.0,"calm":randf()<float(row.get("calm",0.0)),"strength":1.0+grade*0.014,"life":life})


func _physics_process(delta: float) -> void:
	_fly(delta)
	_signs()
	if not multiplayer.is_server() or not world.in_game:
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 1.2
	var below := []
	for player: CharacterBody3D in world.players.get_children():
		var level: int = canals.level_at(player.global_position)
		if level>0 and player.health>0:
			below.append([player,level])
	var crowd := locals()
	for record in crowd:
		if record.actor.health>0 and not below.any(func(entry): return entry[0].global_position.distance_squared_to(record.actor.global_position)<80.0*80.0):
			world.extras.remove(record.id)
	for entry in below:
		_populate(entry[0],entry[1],crowd)
		_follow_down(entry[0],entry[1],crowd)
		_lay_loot(entry[0],entry[1])


func _hidden_cell(player: CharacterBody3D, level: int, near: int, far: int) -> Vector3:
	var there: Plan = canals.plan(level)
	for attempt in 4:
		var cell := there.somewhere(there.cell_of(player.global_position),near,far)
		if cell.x<0:
			return Vector3.INF
		var at := there.place(cell)+Vector3.UP*0.03
		if at.distance_to(player.global_position)>14.0 and not _clear(player.global_position+Vector3.UP*0.5,at+Vector3.UP*1.2):
			return at
	return Vector3.INF


func _clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).is_empty()


func _populate(player: CharacterBody3D, level: int, crowd: Array) -> void:
	var peer := player.get_multiplayer_authority()
	if level==Plan.DEPTHS and _days()-king_day>2.0 and world.extras.of(&"kanal_koenig").is_empty():
		var there: Plan = canals.plan(level)
		if player.global_position.distance_to(there.place(there.throne))<60.0:
			king_day = _days()
			place(&"kanal_koenig",level,there.place(there.throne)+Vector3.UP*0.03)
	var near := crowd.filter(func(record): return record.kind!=COP and record.actor.health>0 and record.actor.global_position.distance_squared_to(player.global_position)<62.0*62.0).size()
	if near>=mini(10,4+level/2) or crowd.size()>=MOST or world.clock.seconds()<float(_calm.get(peer,0.0)):
		return
	var at := _hidden_cell(player,level,8,17)
	if not at.is_finite():
		return
	var kind := _pick(level,player)
	troop(kind,level,at)
	# Oft bringt eine Art jemanden von derselben Seite mit.
	if randf()<0.35+level*0.03:
		var friend := _pick(level,player)
		if side_of(friend)==side_of(kind):
			troop(friend,level,at,1)
	_calm[peer] = world.clock.seconds()+randf_range(7.0,16.0)


var _recent: Array[StringName] = []


## Wer als Nächstes kommt: nie zweimal dasselbe hintereinander, und wer eine Schusswaffe zieht, bekommt öfter Antwort.
func _pick(level: int, player: CharacterBody3D) -> StringName:
	var pool := KINDS.keys().filter(func(kind): return int(KINDS[kind].from)<=level and kind not in _recent)
	var sum := 0.0
	var weights := []
	for kind: StringName in pool:
		var row: Dictionary = KINDS[kind]
		var weight := float(row.get("weight",1.0))*(1.0+0.25*float(row.from))
		if row.has("gun") or row.has("lob"):
			weight *= 2.0 if player.has_drawn_firearm() else 1.0
		if level==4 and kind in [&"kanal_pilz",&"kanal_spore"]:
			weight *= 2.5
		sum += weight
		weights.append(weight)
	var dice := randf()*sum
	var found: StringName = pool[-1]
	for i in pool.size():
		dice -= weights[i]
		if dice<=0.0:
			found = pool[i]
			break
	_recent.append(found)
	if _recent.size()>2:
		_recent.pop_front()
	return found


func troop(kind: StringName, level: int, at: Vector3, count := 0) -> Array:
	var group: Array = KINDS[kind].group
	var there: Plan = canals.plan(level)
	var made := []
	for i in (count if count>0 else randi_range(group[0],group[1])):
		var spot := there.somewhere(there.cell_of(at),0,2) if i>0 or count>0 else there.cell_of(at)
		if spot.x>=0:
			made.append(place(kind,level,there.place(spot)+Vector3.UP*0.03))
	return made


## Mit Sternen kommt die Polizei hinterher, durch den nächsten Schacht.
func _follow_down(player: CharacterBody3D, level: int, crowd: Array) -> void:
	var peer := player.get_multiplayer_authority()
	var stars: int = world.crime.wanted(peer)
	var now: float = world.clock.seconds()
	if stars<=0:
		_patrol.erase(peer)
		return
	if not _patrol.has(peer):
		_patrol[peer] = now+randf_range(9.0,15.0)
	var cops := crowd.filter(func(record): return record.kind==COP and record.actor.health>0).size()
	if now<float(_patrol[peer]) or cops>=mini(7,1+stars*2):
		return
	var at := _hidden_cell(player,level,9,18)
	if not at.is_finite():
		return
	_patrol[peer] = now+maxf(9.0,30.0-stars*3.5)+level*2.0
	var there: Plan = canals.plan(level)
	for i in mini(4,1+stars/2+1):
		var spot := there.somewhere(there.cell_of(at),0,2) if i>0 else there.cell_of(at)
		if spot.x>=0 and cops+i<8:
			var gun: StringName = &"pistol" if stars<3 else [&"police_smg",&"pump_shotgun",&"light_carbine"].pick_random()
			world.extras.spawn(COP,there.place(spot)+Vector3.UP*0.03,randf()*TAU,{"title":"Kanaltrupp","police":true,"uniform":"swat" if stars>=4 else "","sidearm":gun,"seed":randi(),"health":140 if stars>=4 else 100,"voice":"mann_2","meta":{"canal":true},"grade":LEVELS[level-1]},
				{"level":level,"next":0.0,"ready":now+0.6,"stage":"","since":0.0,"calm":false,"strength":1.0,"hunt":peer,"life":100})
	_warn(peer)


func _warn(peer: int) -> void:
	if peer==multiplayer.get_unique_id():
		_warned()
	else:
		_warned.rpc_id(peer)


@rpc("authority","call_remote","reliable")
func _warned() -> void:
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if me:
		me.gear.notice("Die Polizei steigt in die Kanäle hinab.")


func _lay_loot(player: CharacterBody3D, level: int) -> void:
	var there: Plan = canals.plan(level)
	var today := floori(_days())
	if level==1:
		return
	for cell in there.loot:
		var key := "%d/%d/%d" % [level,cell.x,cell.y]
		if int(_taken.get(key,-1))==today:
			continue
		var at := there.place(cell)
		if at.distance_to(player.global_position)<26.0:
			_taken[key] = today
			for i in 2 if randf()<0.4 else 1:
				world.field_site.spawn_collectible(LOOT[level-1].pick_random(),1,{},at+Vector3(randf_range(-0.5,0.5),0.4,randf_range(-0.5,0.5)))
			return


# ---------------------------------------------------------------- Denken (Host)

func _target(record: Dictionary) -> Node3D:
	var actor: Citizen = record.actor
	var side := side_of(record.kind)
	var data: Dictionary = record.data
	if actor.health<int(data.life):
		if actor.last_attacker>0:
			data.calm = false
			data.anger = actor.last_attacker
			# Wer daneben steht, hilft.
			for other in locals():
				if side_of(other.kind)==side and other.actor.global_position.distance_squared_to(actor.global_position)<15.0*15.0:
					other.data.calm = false
		data.life = actor.health
	var best: Node3D = null
	var gap := SIGHT
	var eye := actor.global_position+Vector3.UP*1.4
	for player: CharacterBody3D in world.players.get_children():
		if player.health<=0 or canals.level_at(player.global_position)!=int(data.level) or world.hideout.controls(player):
			continue
		var peer := player.get_multiplayer_authority()
		if side=="hobo" and data.calm or side=="cop" and world.crime.wanted(peer)==0:
			continue
		var there: float = eye.distance_to(player.global_position)
		if there<gap*(1.7 if data.get("anger",0)==peer else 1.0) and _clear(eye,player.global_position+Vector3.UP*0.4):
			gap = there
			best = player
			if side=="cop":
				world.crime.spot(peer,canals.surface(player))
	for other in locals():
		if side_of(other.kind)==side or other.actor.health<=0 or other.actor==actor:
			continue
		var there: float = eye.distance_to(other.actor.global_position)+2.0
		if there<minf(gap,14.0) and _clear(eye,other.actor.global_position+Vector3.UP*1.2):
			gap = there
			best = other.actor
	return best


func _think(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	if now>=float(data.get("look",0.0)):
		data.look = now+0.35+randf()*0.15
		var target := _target(record)
		if target:
			if not is_instance_valid(data.get("foe")):
				_cry(record)
			data.foe = target
			data.lost = now
			data.trail = target.global_position
		elif now-float(data.get("lost",-99.0))>5.0:
			data.foe = null
	var foe: Node3D = data.get("foe") if is_instance_valid(data.get("foe")) else null
	if foe and foe.health<=0:
		foe = null
		data.foe = null
	if not foe:
		actor.armed = false
		actor.response_look = Vector3.INF
		if record.kind==COP and data.has("hunt"):
			_search(record,delta)
		else:
			_roam(record,delta)
		return
	var there: Vector3 = foe.global_position-Vector3.UP*0.85 if foe is CharacterBody3D and not foe is Citizen else foe.global_position
	var gap := actor.global_position.distance_to(there)
	actor.response_look = there+Vector3.UP*1.15
	if record.kind==COP:
		_fire(record,delta,foe,there,gap)
		return
	var row: Dictionary = KINDS[record.kind]
	if _special(record,delta,foe,there,gap,now-float(data.since)):
		return
	if row.has("gun") and gap>1.75:
		_shoot(record,delta,foe,there,gap,row)
		return
	if gap<1.75:
		_strike(record,foe,roundi(float(row.damage)*float(data.strength)),float(row.pause))
		world.extras.stand(record,delta,row.name)
	else:
		walk(record,delta,there,float(row.speed),row.name)


func _strike(record: Dictionary, foe: Node3D, damage: int, pause: float) -> void:
	if not foe is Citizen:
		world.characters._hit(record,foe,damage,pause)
		return
	var now: float = world.clock.seconds()
	if now<float(record.data.next):
		return
	record.data.next = now+pause
	record.actor.strike = 0.30
	world.extras.flash(record,8)
	foe.suffer(damage+6,record.actor.global_position,0)


func _stage(record: Dictionary, stage: String) -> void:
	record.data.stage = stage
	record.data.since = world.clock.seconds()


func _rest(record: Dictionary, seconds: float) -> void:
	_stage(record,"")
	record.data.ready = world.clock.seconds()+seconds*randf_range(0.85,1.2)


## Eigenheiten. true = diesen Schritt schon verbraucht.
func _special(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, since: float) -> bool:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var ready: bool = world.clock.seconds()>=float(data.ready)
	var kind: StringName = record.kind
	var king := kind==&"kanal_koenig"
	match str(data.stage):
		"duckt":
			world.extras.stand(record,delta,"Duckt sich")
			if since>(0.75 if king else 0.6):
				data.way = (there-actor.global_position).slide(Vector3.UP).normalized()
				data.hit = false
				_stage(record,"schnellt")
			return true
		"schnellt":
			var before := actor.global_position
			var step: Vector3 = Vector3(data.way)*(9.5 if king else 9.0)*delta
			actor.move_and_collide(step)
			actor.pose(delta,step,"Schnellt vor",false)
			record.label = "Schnellt vor"
			if not data.hit and gap<1.6:
				data.hit = true
				if foe is Citizen:
					foe.suffer(60,before,0)
				else:
					world.characters._shove(foe.get_multiplayer_authority(),Vector3(data.way)*5.5+Vector3.UP*2.6,roundi(float(KINDS[kind].damage)*float(data.strength)*0.7))
			if since>1.0 or (actor.global_position-before).length()<step.length()*0.3 and since>0.15:
				_rest(record,4.5)
			return true
		"spuckt":
			world.extras.stand(record,delta,"Spuckt")
			if since>0.55:
				var from := actor.global_position+Vector3.UP*1.4-actor.global_basis.z*0.4
				for i in (3 if king else 1):
					_all(&"_spit",[from,there+Vector3((i-1)*1.6 if king else 0.0,0,randf_range(-0.6,0.6)),roundi(float(KINDS[kind].damage)*float(data.strength)*0.8)])
				_rest(record,3.4)
			return true
	if not ready or not _clear(actor.global_position+Vector3.UP*1.3,there+Vector3.UP*1.1):
		return false
	if king:
		if actor.health<int(record.look.health)/2 and not data.get("called",false):
			data.called = true
			_cry(record)
			var home: Plan = canals.plan(int(data.level))
			for i in 4:
				var spot := home.somewhere(home.cell_of(actor.global_position),2,5)
				if spot.x>=0:
					place(&"kanal_ratte",int(data.level),home.place(spot)+Vector3.UP*0.03)
		if gap>3.0 and gap<13.0:
			_stage(record,"duckt" if randf()<0.5 else "spuckt")
			return true
		return false
	match kind:
		&"kanal_kroko":
			if gap>2.6 and gap<9.0:
				_stage(record,"duckt")
				return true
		&"kanal_schleim":
			if gap>3.0 and gap<13.0:
				_stage(record,"spuckt")
				return true
		&"kanal_pilz":
			if gap<4.0:
				_rest(record,6.5)
				_all(&"_puff",[actor.global_position,3.2,roundi(5.0*float(data.strength))])
		&"kanal_spore":
			if gap>3.0 and gap<15.0:
				_rest(record,3.6)
				actor.strike = 0.3
				world.extras.flash(record,8)
				_all(&"_lob",[actor.global_position+Vector3.UP*1.6,there+Vector3(randf_range(-0.8,0.8),0,randf_range(-0.8,0.8)),roundi(5.0*float(data.strength))])
		&"kanal_platzer":
			if gap<1.7:
				_all(&"_burst",[actor.global_position,2.7,roundi(float(KINDS[kind].damage)*float(data.strength))])
				actor.last_attacker = 0
				actor.suffer(9999,actor.global_position,0)
				return true
		&"kanal_echo":
			if gap<1.5:
				_all(&"_vanish",[actor.global_position])
				world.extras.remove(record.id)
				return true
		&"kanal_fleder":
			if gap>3.2 and gap<8.5:
				_stage(record,"duckt")
				return true
			if gap<3.0 and not foe is Citizen:
				_rest(record,5.5)
				_all(&"_screech",[actor.global_position])
				world.characters._shove(foe.get_multiplayer_authority(),actor.global_position.direction_to(there)*5.0+Vector3.UP*2.0,6)
				data.next = world.clock.seconds()+1.6
		&"kanal_angler":
			if gap>3.0 and gap<7.5 and not foe is Citizen:
				_rest(record,6.0)
				world.characters._shove(foe.get_multiplayer_authority(),there.direction_to(actor.global_position)*6.5+Vector3.UP*2.2,8)
				world.extras.flash(record,8)
		&"kanal_flasche":
			if gap>4.0 and gap<15.0:
				_rest(record,7.0)
				actor.strike = 0.3
				world.extras.flash(record,8)
				var hand := actor.global_position+Vector3.UP*1.6
				world.ordnance.throw_item(0,&"molotov",hand,preload("res://boss_powers.gd")._lob(hand,there,1.0))
	return false


func _fire(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var from := actor.global_position+Vector3.UP*1.35
	var chest := there+Vector3.UP*1.1
	if gap>15.0 or not _clear(from,chest):
		actor.armed = false
		walk(record,delta,there,3.9,"Kanaltrupp")
		return
	var now: float = world.clock.seconds()
	if not foe is Citizen and world.crime.nonlethal(foe.get_multiplayer_authority()):
		# Nur ein Einbruch: Knüppel statt Kugeln.
		if gap<1.7:
			world.characters._hit(record,foe,8,1.4)
			world.extras.stand(record,delta,"Kanaltrupp")
		else:
			walk(record,delta,there,4.2,"Kanaltrupp")
		return
	actor.armed = true
	world.extras.stand(record,delta,"Kanaltrupp")
	if now<float(data.ready):
		return
	data.ready = now+randf_range(0.9,1.6)
	if not foe is Citizen:
		world.field_site.police_shot(actor,foe.global_position,foe)
		return
	var hit := randf()<0.55
	world.field_site.police_shot(actor,chest+Vector3(randf_range(-0.2,0.2),randf_range(-0.3,0.3),0)*(1.0 if hit else 5.0),null)
	if hit:
		foe.suffer(randi_range(22,36),from,0)


## Bewohner mit Schusswaffen: Abstand halten, zielen, kurzer Feuerstoß, Pause. Zu nah weichen sie zurück.
func _shoot(record: Dictionary, delta: float, foe: Node3D, there: Vector3, gap: float, row: Dictionary) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var chest := there+Vector3.UP*1.1
	var free := _clear(actor.global_position+Vector3.UP*1.35,chest)
	if not free or gap>float(row.keep[1]):
		actor.armed = free
		_aim_line(record,Vector3.INF,0.0)
		data.left = 0
		walk(record,delta,there,float(row.speed),row.name)
		return
	actor.armed = true
	var left := int(data.get("left",0))
	if left<=0:
		if gap<float(row.keep[0]) and now>=float(data.get("back",0.0)):
			# Rückwärts aus der Reichweite, solange er nicht schießt.
			var away := actor.global_position+(actor.global_position-there).slide(Vector3.UP).normalized()*2.0
			if _clear(actor.global_position+Vector3.UP*0.6,away+Vector3.UP*0.6):
				walk(record,delta,away,float(row.speed)*0.7,row.name)
			else:
				data.back = now+2.0
				world.extras.stand(record,delta,row.name)
		else:
			var side := (there-actor.global_position).slide(Vector3.UP).normalized().cross(Vector3.UP)*(1.0 if int(now*0.5+record.id)%2==0 else -1.0)
			var step: Vector3 = actor.global_position+side*1.2
			if row.get("laser",false) or row.gun==&"minigun" or not _clear(actor.global_position+Vector3.UP*0.6,step+Vector3.UP*0.6):
				world.extras.stand(record,delta,row.name)
			else:
				walk(record,delta,step,1.6,row.name)
		if row.get("laser",false):
			_aim_line(record,chest,clampf(1.0-(float(data.ready)-now)/1.1,0.0,1.0))
		elif row.gun==&"minigun" and not data.get("spun",false) and float(data.ready)-now<1.0:
			data.spun = true
			_all(&"_whirr",[actor.global_position])
		if now<float(data.ready):
			return
		data.left = int(row.burst[0])
		data.shot_at = 0.0
		return
	world.extras.stand(record,delta,"%s schießt" % row.name)
	if now<float(data.shot_at):
		return
	data.shot_at = now+float(row.burst[1])
	data.left = left-1
	var hurt := roundi(float(row.shot)*float(data.strength))
	if row.gun==&"pump_shotgun":
		hurt = roundi(hurt*lerpf(1.3,0.3,smoothstep(3.0,10.0,gap)))
	if foe is Citizen:
		var lucky := randf()<0.5
		world.field_site.police_shot(actor,chest+Vector3(randf_range(-0.2,0.2),randf_range(-0.3,0.3),0)*(1.0 if lucky else 5.0),null)
	else:
		world.field_site.police_shot(actor,foe.global_position,foe,null,maxi(1,hurt))
	if int(data.left)<=0:
		data.ready = now+float(row.burst[2])*randf_range(0.85,1.25)
		data.spun = false
		_aim_line(record,Vector3.INF,0.0)


func _aim_line(record: Dictionary, to: Vector3, share: float) -> void:
	if not to.is_finite() and not record.data.get("line",false):
		return
	record.data.line = to.is_finite()
	world.villains._all(&"_laser",[record.id,to,share])


@rpc("authority","call_remote","reliable")
func _whirr(at: Vector3) -> void:
	Sounds.play_at(self,&"minigun_spin",at+Vector3.UP,26.0,-2.0)


## Der Trupp kennt ungefähr die Richtung und kämmt die Gänge durch.
func _search(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var player := world.players.get_node_or_null(str(data.hunt)) as CharacterBody3D
	var now: float = world.clock.seconds()
	if not player or canals.level_at(player.global_position)!=int(data.level) or world.crime.wanted(int(data.hunt))==0:
		_roam(record,delta)
		return
	if not data.has("goal") or now>float(data.get("goal_until",0.0)) or record.actor.global_position.distance_to(data.goal)<1.5:
		var there: Plan = canals.plan(int(data.level))
		var cell := there.somewhere(there.cell_of(player.global_position),1,6)
		data.goal = there.place(cell) if cell.x>=0 else record.actor.global_position
		data.goal_until = now+9.0
	walk(record,delta,data.goal,3.4,"Durchsucht die Kanäle")


func _roam(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var label: String = KINDS[record.kind].name if KINDS.has(record.kind) else "Kanaltrupp"
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,label)
		return
	if not data.has("goal") or now>float(data.get("goal_until",0.0)) or record.actor.global_position.distance_to(data.goal)<1.2:
		var there: Plan = canals.plan(int(data.level))
		var cell := there.somewhere(there.cell_of(record.actor.global_position),2,7)
		data.goal = there.place(cell) if cell.x>=0 else record.actor.global_position
		data.goal_until = now+14.0
		data.pause = now+(randf_range(1.0,5.0) if randf()<0.5 else 0.0)
	walk(record,delta,data.goal,1.5,label)


## Auf dem Raster ans Ziel, das letzte Stück frei.
func walk(record: Dictionary, delta: float, goal: Vector3, speed: float, label: String) -> void:
	var actor: Citizen = record.actor
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	var there: Plan = canals.plan(int(data.level))
	goal.y = there.base.y+0.03
	var here := actor.global_position
	var target := goal
	if here.distance_to(goal)>3.4:
		if now>=float(data.get("repath",0.0)) or data.get("path",PackedVector3Array()).is_empty():
			data.repath = now+0.8+randf()*0.4
			data.path = there.path(here,goal)
		var path: PackedVector3Array = data.path
		while not path.is_empty() and Vector2(path[0].x-here.x,path[0].z-here.z).length()<0.7:
			path = path.slice(1)
		data.path = path
		if not path.is_empty():
			target = path[0]
	target.y = here.y+clampf(there.base.y+0.03-here.y,-0.1,0.1)
	var motion := actor.walk_to(target,speed,delta)
	record.label = label
	record.seated = false
	record.lying = false
	actor.pose(delta,motion,label,false)


func _cry(record: Dictionary) -> void:
	if KINDS.has(record.kind) and randf()<0.5:
		world.extras.say(record,KINDS[record.kind].lines.pick_random(),2.4)


static func drops(kind: StringName) -> Array:
	return {&"kanal_ratte":[[&"cash_bundle",12],[&"bandage",10]],&"kanal_pilz":[[&"stim_regen",25],[&"stim_sense",15]],&"kanal_schleim":[[&"stim_tough",25],[&"antique_coin",30]],
		&"kanal_angler":[[&"pearl_necklace",30],[&"stim_quiet",30]],&"kanal_assel":[[&"heavy_vest",25],[&"stim_tough",30]],&"kanal_kroko":[[&"briefcase",35],[&"stim_power",40]],
		&"kanal_koenig":[[&"gold_ingot",100],[&"diamond_ring",100],[&"stim_full",100],[&"scarab_amulet",80],[&"coin_album",80]],
		&"kanal_penner":[[&"bat",20],[&"stim_pain",15],[&"cash_bundle",10]],&"kanal_ritter":[[&"pan",60],[&"antique_coin",35]],&"kanal_flasche":[[&"molotov",70]],
		&"kanal_schuetze":[[&"ammo_45acp",55],[&"machine_pistol",6]],&"kanal_tonne":[[&"ammo_12g",55],[&"pump_shotgun",10]],&"kanal_frosch":[[&"ammo_arrow",50],[&"crossbow",10]],&"kanal_spore":[[&"stim_sense",25],[&"stim_regen",20]],
		&"kanal_platzer":[[&"cash_bundle",10]],&"kanal_fleder":[[&"stim_quiet",30],[&"stim_jump",30]],&"kanal_jaeger":[[&"ammo_556",70],[&"light_carbine",14]],&"kanal_kroete":[[&"stim_full",35],[&"heavy_vest",50],[&"gold_ingot",25]],
		&"kanal_narbe":[[&"brass_knuckles",30],[&"combat_knife",15],[&"gold_watch",25]],&"kanal_putzer":[[&"sledge",40],[&"first_aid",30]]}.get(kind,[])


func _dead(record: Dictionary, killer: int) -> void:
	var at: Vector3 = record.actor.global_position
	var row: Dictionary = KINDS[record.kind]
	for drop: Array in drops(record.kind):
		if killer>0 and randf()*100.0<float(drop[1]):
			world.field_site.spawn_collectible(drop[0],1,{},at+Vector3(randf_range(-0.6,0.6),0.6,randf_range(-0.6,0.6)))
	if record.kind==&"kanal_pilz":
		_all(&"_puff",[at,2.8,9])
	if record.kind==&"kanal_echo":
		_all(&"_vanish",[at])
	if record.kind==&"kanal_platzer" and killer>0:
		_all(&"_burst",[at,2.2,14])
	_aim_line(record,Vector3.INF,0.0)
	canals.happenings.fallen(record,killer)
	if killer>0:
		var pay := roundi(float(row.money)*(1.0+int(record.look.get("grade",1))*0.02))
		world.market.reward(killer,pay,pay/4,"%s besiegt" % row.name)
	if record.kind==&"kanal_koenig":
		world.world_xp.gain(60,"Der Abflusskönig ist gefallen")


func _cop_dead(record: Dictionary, killer: int) -> void:
	if killer>0:
		var player := world.players.get_node_or_null(str(killer)) as Node3D
		if player:
			world.crime.killed(killer,true,canals.surface(player))


# ---------------------------------------------------------------- Bild auf jedem Rechner

func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv("rpc",[method]+args)


@rpc("authority","call_remote","reliable")
func _spit(from: Vector3, to: Vector3, damage: int) -> void:
	var ball := Props.ellipsoid(self,Vector3(0.20,0.20,0.20),from,_slime())
	ball.top_level = true
	ball.global_position = from
	_balls.append({"node":ball,"from":from,"to":to,"time":0.0,"damage":damage})


@rpc("authority","call_remote","reliable")
func _lob(from: Vector3, to: Vector3, damage: int) -> void:
	var ball := Props.ellipsoid(self,Vector3(0.22,0.22,0.22),from,_bright("#c08aff"))
	ball.top_level = true
	ball.global_position = from
	_balls.append({"node":ball,"from":from,"to":to,"time":0.0,"damage":0,"cloud":damage,"high":3.0})


## Säureplatzer: grüner Schwall, der allen in der Nähe wehtut, auch seinen Freunden.
@rpc("authority","call_remote","reliable")
func _burst(at: Vector3, wide: float, damage: int) -> void:
	Sounds.play_at(self,&"gore_burst",at+Vector3.UP,26.0,2.0,1.1)
	for i in 7:
		var turn := i*TAU/7.0
		var drop := Props.ellipsoid(self,Vector3.ONE*randf_range(0.10,0.22),at+Vector3.UP,_slime())
		drop.top_level = true
		drop.global_position = at+Vector3.UP
		_balls.append({"node":drop,"from":at+Vector3.UP,"to":at+Vector3(cos(turn)*wide*0.8,0.05,sin(turn)*wide*0.8),"time":0.25,"damage":0})
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if me and me.health>0 and me.global_position.distance_to(at+Vector3.UP*0.85)<wide:
		me.apply_damage(roundi(damage*(1.0-0.5*me.global_position.distance_to(at+Vector3.UP*0.85)/wide)),at)
	if multiplayer.is_server():
		for other in locals():
			if other.actor.health>0 and other.actor.global_position.distance_to(at)<wide and other.actor.global_position.distance_to(at)>0.1:
				other.actor.suffer(damage*2,at,0)


@rpc("authority","call_remote","reliable")
func _vanish(at: Vector3) -> void:
	Sounds.play_at(self,&"whirl",at+Vector3.UP,16.0,-8.0,1.7)
	_puff(at,1.4,0)
	canals.trip.surge(1.2,0.6)


@rpc("authority","call_remote","reliable")
func _screech(at: Vector3) -> void:
	Sounds.play_at(self,&"tire_squeal",at+Vector3.UP*1.5,30.0,2.0,2.1)
	canals.trip.surge(0.8,0.5)


static var _goo: StandardMaterial3D
static func _slime() -> StandardMaterial3D:
	if not _goo:
		_goo = StandardMaterial3D.new()
		_goo.albedo_color = Color("#8fd13a")
		_goo.emission_enabled = true
		_goo.emission = Color("#5f9a1f")
		_goo.roughness = 0.2
	return _goo


@rpc("authority","call_remote","reliable")
func _puff(at: Vector3, wide: float, damage: int) -> void:
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.62,0.42,0.75,0.13)
	var cloud := Node3D.new()
	add_child(cloud)
	cloud.global_position = at
	for i in 6:
		var turn := i*TAU/6.0
		Props.ellipsoid(cloud,Vector3.ONE*wide*0.42,Vector3(cos(turn)*wide*0.45,0.7+0.5*(i%2),sin(turn)*wide*0.45),paint)
	_clouds.append({"node":cloud,"paint":paint,"at":at,"wide":wide,"time":0.0,"damage":damage,"next":0.0})


func _fly(delta: float) -> void:
	var me := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	for ball in _balls.duplicate():
		ball.time += delta
		var share := minf(1.0,ball.time/0.75)
		ball.node.global_position = Vector3(ball.from).lerp(ball.to,share)+Vector3.UP*sin(share*PI)*float(ball.get("high",1.6))
		if share>=1.0:
			if ball.has("cloud"):
				_puff(ball.to,2.4,int(ball.cloud))
			if int(ball.damage)>0 and me and me.health>0 and me.global_position.distance_to(Vector3(ball.to)+Vector3.UP*0.85)<1.5:
				me.apply_damage(int(ball.damage),ball.from)
			Sounds.play_at(self,&"object_impact",ball.to,14.0,-10.0,0.7)
			ball.node.queue_free()
			_balls.erase(ball)
	for cloud in _clouds.duplicate():
		cloud.time += delta
		cloud.paint.albedo_color.a = 0.13*(1.0-smoothstep(2.6,4.0,float(cloud.time)))
		cloud.node.scale = Vector3.ONE*(0.5+0.5*minf(1.0,cloud.time*3.0))
		if int(cloud.damage)>0 and me and me.health>0 and cloud.time>float(cloud.next) and cloud.time<3.2 and me.global_position.distance_to(Vector3(cloud.at)+Vector3.UP*0.85)<float(cloud.wide):
			cloud.next = cloud.time+0.7
			me.apply_damage(int(cloud.damage),cloud.at)
		if cloud.time>4.0:
			cloud.node.queue_free()
			_clouds.erase(cloud)


## Stufe, Name und Balken über dem Kopf; dazu die Köpfe der Monster, sobald die Figur ihr Modell hat.
func _signs() -> void:
	for record in world.extras.all.values():
		if side_of(record.kind)=="" or not is_instance_valid(record.actor):
			continue
		var actor: Citizen = record.actor
		if is_instance_valid(actor.body) and is_instance_valid(actor.body.get("_torso")) and KINDS.has(record.kind) and int(record.get("kit",0))!=actor.body.get_instance_id():
			record.kit = actor.body.get_instance_id()
			dress(actor.body,record.kind)
		if actor.health>0 and KINDS.has(record.kind) and KINDS[record.kind].get("tool",&"")!=&"" and is_instance_valid(actor.body):
			actor.body.set_carried_item(KINDS[record.kind].tool)
		if not record.has("bar"):
			record.bar = _bar(record)
			record.shown = -1
			actor.nameplate.visibility_range_end = 0.05
		if float(record.get("hush",0.0))>0.0 and actor.has_node("Blase"):
			actor.get_node("Blase").position.y = 2.80 if record.kind==&"kanal_koenig" else 2.46
		if actor.health<=0:
			record.bar[0].hide()
			record.bar[1].hide()
		elif int(record.shown)!=actor.health:
			record.shown = actor.health
			record.bar[2].set_shader_parameter("share",clampf(float(actor.health)/maxf(1.0,float(record.look.get("health",100))),0.0,1.0))


func _bar(record: Dictionary) -> Array:
	var label := Label3D.new()
	var boss: bool = record.kind==&"kanal_koenig"
	label.text = "Lv.%d %s" % [int(record.look.get("grade",1)),record.look.title]
	label.font_size = 40 if boss else 30
	label.pixel_size = 0.0042
	label.outline_size = 9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.62 if boss else 2.28
	label.modulate = {"monster":Color("#ffc9b0"),"hobo":Color("#f0ead8"),"cop":Color("#a9d0ff")}[side_of(record.kind)]
	label.visibility_range_end = 26.0
	record.actor.add_child(label)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://canal_bar.gdshader")
	if record.kind==COP:
		paint.set_shader_parameter("tint",Color("#2f7fe0"))
	var strip := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6 if boss else 0.95,0.085)
	strip.mesh = quad
	strip.material_override = paint
	strip.position.y = label.position.y-0.14
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.visibility_range_end = 26.0
	record.actor.add_child(strip)
	return [label,strip,paint]


static func _bright(color: String) -> StandardMaterial3D:
	var paint := Props.material(color).duplicate() as StandardMaterial3D
	paint.emission_enabled = true
	paint.emission = Color(color)
	paint.emission_energy_multiplier = 1.8
	return paint


## Tierköpfe und Panzer auf den normalen Körper. Der Kopf blickt nach -z, Mitte etwa 0,11 über dem Halsansatz.
static func dress(body: Node3D, kind: StringName) -> void:
	var row: Dictionary = KINDS[kind]
	if not row.has("skin"):
		if kind==&"kanal_ritter":
			var plate := Props.pivot(body._torso,Vector3(0,0.24,0))
			for i in 2:
				Props.cylinder(plate,0.21-i*0.05,0.03,Vector3(0,0.02,-0.19-i*0.02),Props.material(["#a9b0b5","#8a9196"][i],0.4,0.4)).rotation.x = PI*0.5
			for side in [-1,1]:
				Props.ellipsoid(plate,Vector3(0.12,0.09,0.12),Vector3(side*0.29,0.20,0),Props.material("#9aa1a6",0.4,0.4))
		return
	var head := Props.pivot(body._head,Vector3(0,0.10,0))
	head.name = "Tierkopf"
	var back := Props.pivot(body._torso,Vector3(0,0.24,0))
	var skin := Props.material(row.skin,0.0,0.7)
	var dark := Props.material(Color(row.skin).darkened(0.45).to_html(false).insert(0,"#"),0.0,0.8)
	var white := Props.material("#e8e0c8")
	var red := _bright("#ff3a1a")
	var eyes := func(wide: float, up: float, front: float, size: float, paint: Material) -> void:
		for side in [-1,1]:
			Props.ellipsoid(head,Vector3.ONE*size,Vector3(side*wide,up,front),paint)
	match kind:
		&"kanal_ratte",&"kanal_koenig",&"kanal_schuetze":
			Props.ellipsoid(head,Vector3(0.145,0.150,0.165),Vector3(0,0.02,0.0),skin)
			Props.taper(head,0.035,0.105,0.22,1.0,Vector3(0,-0.02,-0.20),skin).rotation.x = -PI*0.5
			Props.ellipsoid(head,Vector3(0.030,0.026,0.026),Vector3(0,-0.015,-0.315),Props.material("#d08a86"))
			for side in [-1,1]:
				Props.ellipsoid(head,Vector3(0.075,0.085,0.022),Vector3(side*0.125,0.145,0.02),dark)
				Props.ellipsoid(head,Vector3(0.050,0.060,0.012),Vector3(side*0.125,0.145,-0.006),Props.material("#c08a80"))
				Props.box(head,Vector3(0.016,0.05,0.012),Vector3(side*0.012,-0.075,-0.29),white)
				for i in 3:
					Props.box(head,Vector3(0.13,0.004,0.004),Vector3(side*0.09,-0.02+i*0.014,-0.27),dark).rotation.z = side*(0.12*(i-1))
			eyes.call(0.062,0.055,-0.125,0.022,red)
			for i in 6:
				Props.cylinder(back,0.026-i*0.003,0.14,Vector3(0.0,-0.36-0.05*i,0.18+i*0.10),Props.material("#b98a80")).rotation.x = 1.15
			if kind==&"kanal_schuetze":
				# Alter Stahlhelm, die Ohren schauen heraus
				Props.ellipsoid(head,Vector3(0.165,0.10,0.175),Vector3(0,0.125,0.01),Props.material("#4a5238",0.3,0.6))
				Props.box(head,Vector3(0.36,0.02,0.36),Vector3(0,0.095,0.0),Props.material("#3c432e",0.3,0.6))
			if kind==&"kanal_koenig":
				for i in 7:
					var turn := TAU*i/7.0
					Props.cylinder(head,0.020,0.17+0.05*(i%2),Vector3(cos(turn)*0.125,0.21,sin(turn)*0.125),Props.material("#c9a23a",0.6,0.35))
				var ring := Props.cylinder(head,0.140,0.05,Vector3(0,0.145,0),Props.material("#a8842c",0.6,0.35))
				ring.name = "Krone"
				body.scale = Vector3.ONE*1.22
		&"kanal_pilz",&"kanal_spore",&"kanal_echo":
			Props.ellipsoid(head,Vector3(0.105,0.150,0.105),Vector3(0,0.0,0),skin)
			var cap := Props.ellipsoid(head,Vector3(0.31,0.165,0.31),Vector3(0,0.145,0),Props.material({&"kanal_spore":"#a8261c",&"kanal_echo":"#b04ae8"}.get(kind,"#7a2f6a"),0.0,0.5))
			cap.name = "Hut"
			for i in 9:
				var turn := i*2.4
				Props.ellipsoid(head,Vector3(0.040,0.020,0.040)*(0.7+0.1*(i%4)),Vector3(cos(turn)*0.19,0.255-0.05*(i%3),sin(turn)*0.19),_bright("#d8b0ff"))
			eyes.call(0.040,0.02,-0.100,0.018,_bright("#d8ff9a"))
			for i in 4:
				Props.ellipsoid(back,Vector3(0.09,0.045,0.09),Vector3(-0.18+i*0.12,0.18+0.03*(i%2),0.12),Props.material("#9a4a86"))
		&"kanal_platzer":
			# Praller Säurebauch, der Kopf ist nur ein Deckel
			Props.ellipsoid(head,Vector3(0.13,0.12,0.13),Vector3(0,0.0,0),skin)
			var belly := Props.ellipsoid(back,Vector3(0.34,0.32,0.36),Vector3(0,-0.10,-0.10),_bright("#a8e03a"))
			belly.name = "Bauch"
			for i in 7:
				var turn := i*0.9
				Props.ellipsoid(back,Vector3.ONE*(0.05+0.02*(i%3)),Vector3(cos(turn)*0.27,-0.05+0.05*(i%4),-0.22+sin(turn)*0.12),_slime())
			eyes.call(0.055,0.03,-0.11,0.030,white)
			eyes.call(0.055,0.03,-0.135,0.014,dark)
			Props.box(head,Vector3(0.13,0.045,0.02),Vector3(0,-0.055,-0.115),Props.material("#24330f"))
		&"kanal_frosch",&"kanal_kroete":
			Props.ellipsoid(head,Vector3(0.185,0.115,0.175),Vector3(0,0.0,-0.02),skin)
			Props.ellipsoid(head,Vector3(0.170,0.060,0.160),Vector3(0,-0.055,-0.03),Props.material("#cfd8a0"))
			Props.box(head,Vector3(0.30,0.010,0.05),Vector3(0,-0.030,-0.165),dark)
			for side in [-1,1]:
				Props.ellipsoid(head,Vector3(0.055,0.060,0.055),Vector3(side*0.095,0.105,-0.045),skin)
				Props.ellipsoid(head,Vector3(0.036,0.040,0.030),Vector3(side*0.100,0.112,-0.080),_bright("#ffd23e"))
				Props.box(head,Vector3(0.036,0.010,0.012),Vector3(side*0.100,0.112,-0.108),Props.material("#0c0c0c"))
			for i in (9 if kind==&"kanal_kroete" else 4):
				var turn := i*2.1
				Props.ellipsoid(back,Vector3.ONE*(0.035+0.012*(i%3)),Vector3(cos(turn)*0.17,0.14-0.05*i*0.6,0.15),dark)
			if kind==&"kanal_kroete":
				Props.ellipsoid(back,Vector3(0.33,0.30,0.29),Vector3(0,-0.10,-0.04),skin)
				Props.ellipsoid(back,Vector3(0.27,0.25,0.20),Vector3(0,-0.12,-0.16),Props.material("#cfd8a0"))
				body.scale = Vector3.ONE*1.24
		&"kanal_fleder":
			Props.ellipsoid(head,Vector3(0.130,0.135,0.135),Vector3(0,0.01,0),skin)
			Props.box(head,Vector3(0.060,0.050,0.050),Vector3(0,-0.01,-0.145),Props.material("#7a5a5e"))
			for side in [-1,1]:
				Props.taper(head,0.012,0.075,0.24,1.0,Vector3(side*0.095,0.215,0.0),dark).rotation.z = -side*0.28
				Props.taper(head,0.006,0.045,0.18,1.0,Vector3(side*0.093,0.205,-0.030),Props.material("#a06a70")).rotation.z = -side*0.28
				Props.box(head,Vector3(0.014,0.050,0.012),Vector3(side*0.022,-0.075,-0.130),white)
				# Flughaut vom Rücken herab
				for i in 3:
					var skinflap := Props.box(back,Vector3(0.19,0.52-0.12*i,0.012),Vector3(side*(0.20+0.15*i),-0.14+0.05*i,0.17+0.03*i),dark)
					skinflap.rotation = Vector3(0.10,side*0.35,side*(0.12+0.16*i))
			eyes.call(0.055,0.045,-0.115,0.024,red)
		&"kanal_schleim":
			Props.ellipsoid(head,Vector3(0.175,0.185,0.175),Vector3(0,0.02,0),_slime())
			Props.ellipsoid(back,Vector3(0.31,0.34,0.25),Vector3(0,-0.02,0.0),_slime())
			for i in 6:
				var turn := i*1.05
				Props.ellipsoid(back,Vector3(0.06,0.13,0.06),Vector3(cos(turn)*0.27,-0.24-0.05*(i%2),sin(turn)*0.21),_slime())
			eyes.call(0.065,0.05,-0.145,0.034,white)
			eyes.call(0.065,0.05,-0.172,0.016,Props.material("#14160f"))
			Props.box(head,Vector3(0.15,0.030,0.02),Vector3(0,-0.065,-0.165),Props.material("#24330f"))
		&"kanal_angler":
			Props.ellipsoid(head,Vector3(0.185,0.175,0.190),Vector3(0,0.0,0.01),skin)
			Props.box(head,Vector3(0.27,0.055,0.17),Vector3(0,-0.115,-0.12),dark)
			for i in 7:
				Props.box(head,Vector3(0.016,0.07,0.014),Vector3(-0.11+i*0.037,-0.060,-0.185),white)
				Props.box(head,Vector3(0.014,0.05,0.012),Vector3(-0.10+i*0.034,-0.015,-0.180),white)
			eyes.call(0.105,0.075,-0.115,0.026,_bright("#e8ffe0"))
			for i in 4:
				Props.cylinder(head,0.011,0.12,Vector3(0,0.20+0.07*i-0.012*i*i,-0.03-0.075*i),dark).rotation.x = -0.35-0.35*i
			Props.ellipsoid(head,Vector3.ONE*0.052,Vector3(0,0.27,-0.33),_bright("#aaffd8"))
			for side in [-1,1]:
				Props.box(head,Vector3(0.02,0.17,0.13),Vector3(side*0.19,0.01,0.07),dark).rotation.z = side*0.5
		&"kanal_assel":
			Props.ellipsoid(head,Vector3(0.150,0.120,0.150),Vector3(0,0.0,-0.01),dark)
			for side in [-1,1]:
				for i in 2:
					Props.cylinder(head,0.009,0.24,Vector3(side*(0.07+0.05*i),0.13,-0.12-0.03*i),dark).rotation = Vector3(-0.7,0,-side*0.5)
			eyes.call(0.085,0.02,-0.125,0.030,Props.material("#0c0c0c",0.3,0.2))
			for i in 5:
				Props.ellipsoid(back,Vector3(0.30-0.018*absf(i-2),0.085,0.13),Vector3(0,0.24-i*0.115,-0.115),skin if i%2==0 else dark)
			for side in [-1,1]:
				for i in 3:
					Props.cylinder(back,0.014,0.24,Vector3(side*0.30,0.05-i*0.12,-0.08),dark).rotation.z = side*1.1
		&"kanal_kroko":
			Props.ellipsoid(head,Vector3(0.150,0.115,0.170),Vector3(0,0.02,0.0),skin)
			Props.box(head,Vector3(0.150,0.052,0.36),Vector3(0,0.015,-0.27),skin)
			var jaw := Props.box(head,Vector3(0.135,0.038,0.33),Vector3(0,-0.055,-0.245),dark)
			jaw.rotation.x = 0.13
			for i in 7:
				for side in [-1,1]:
					Props.box(head,Vector3(0.014,0.038,0.014),Vector3(side*0.066,-0.022,-0.13-i*0.045),white)
			for side in [-1,1]:
				Props.ellipsoid(head,Vector3(0.036,0.042,0.036),Vector3(side*0.070,0.115,-0.075),skin)
				Props.ellipsoid(head,Vector3(0.018,0.018,0.018),Vector3(side*0.034,0.052,-0.44),dark)
			eyes.call(0.074,0.125,-0.105,0.017,_bright("#ffd23e"))
			for i in 5:
				Props.taper(back,0.004,0.045,0.11,1.0,Vector3(0,0.24-i*0.12,0.20),dark).rotation.x = 1.1
			for i in 5:
				Props.box(back,Vector3(0.15-i*0.024,0.12-i*0.018,0.18),Vector3(0,-0.40-0.055*i,0.22+i*0.14),skin if i%2 else dark).rotation.x = 0.35
	# Jeder Kopf besteht aus rund dreißig Teilen: zu einem Mesh je Art zusammenfassen, nur was leuchtet, bleibt einzeln.
	for group: Array in [[head,"kopf"],[back,"ruecken"]]:
		var bright := []
		for part: MeshInstance3D in group[0].find_children("*","MeshInstance3D",true,false):
			var paint := part.material_override as StandardMaterial3D
			if paint and paint.emission_enabled:
				bright.append(part)
				part.hide()
		if group[0].get_child_count()>bright.size():
			Props.fuse(group[0],"kanal_%s_%s" % [kind,group[1]])
		for part: MeshInstance3D in bright:
			part.show()
	for part: GeometryInstance3D in head.find_children("*","GeometryInstance3D",true,false)+back.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 60.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
