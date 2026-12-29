extends Node3D
## Fünf besondere Bewohner, die fast nur in Häusern vorkommen. Jeder verändert, wie man dort einbricht:
## Schlafwandler (leise bleiben), Opa Flinte (schläft im Sessel, bis es laut wird), Sammlerin (verrät ihren Schatz, wenn man
## sie einschüchtert), Putzkraft (nasser Boden: wer rennt, fliegt hin), Zocker (hört nichts, aber streamt alles).

const Props := preload("res://prop_mesh.gd")
const Property := preload("res://property_profile.gd")
const Citizen := preload("res://city_resident.gd")
const Sounds := preload("res://field_audio.gd")
## Von zehn Wohnhäusern hat etwa vier einen davon.
const SHARE := 4
const WET := 1.7
const TREASURE := [&"ming_vase",&"pearl_necklace",&"coin_album",&"scarab_amulet",&"antique_coin",&"ruby_necklace",&"gold_ingot"]
const KINDS := {
	&"schlafwandler":{"name":"Schlafwandler","voice":"mann_2","outfit":{&"shirt":&"white_tee",&"headwear":&"rag_beanie"}},
	&"opa_flinte":{"name":"Opa Flinte","voice":"schorsch","outfit":{&"shirt":&"flannel_shirt",&"eyewear":&"round_glasses"},"appearance":{"hair":4,"style":2,"skin":1,"build":2},"gun":&"sawed_shotgun","life":120},
	&"sammlerin":{"name":"Sammlerin","voice":"opalia","outfit":{&"shirt":&"red_suit",&"eyewear":&"round_glasses"}},
	&"putzkraft":{"name":"Putzkraft","voice":"doerte","outfit":{&"shirt":&"olive_tee",&"gloves":&"work_gloves"}},
	&"zocker":{"name":"Zocker","voice":"nerd","outfit":{&"shirt":&"pink_hoodie"}},
}

var world: Node3D
var _tick := 5.0
var _done := {}
## Nasse Stellen auf jedem Rechner: id -> {at, node, until}
var _wet := {}
var _slipped := 0.0
## Sessel und Schreibtisch: id -> Knoten
var _seats := {}


func setup(owner: Node3D) -> void:
	world = owner
	name = "HouseGuests"
	for kind: StringName in KINDS:
		world.extras.brains[kind] = Callable(self,"_think_"+str(kind))


func reset_session() -> void:
	_done.clear()
	for seat in _seats.values():
		seat.queue_free()
	_seats.clear()
	for spot in _wet.values():
		spot.node.queue_free()
	_wet.clear()
	_tick = 5.0


# ---------------------------------------------------------------- Einzug (Host)

func home(site: Node3D) -> bool:
	return is_instance_valid(site) and str(site.get_meta("kind","")) in Property.HOMES and site.uses_generated_rooms() and not site.player_owned_layout and not site.get_meta("underground_bar",false) \
		and absi(hash([str(site.name),"gast"]))%10<SHARE and not world.property_owners.has(str(site.name)) and not world.characters._nerd_home(site)


func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_slip(delta)
	_draw_kit()
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 1.5
	for record in world.extras.live():
		if KINDS.has(record.kind) and record.actor.health>0:
			_watch(record)
			if not world.extras.nearest_player(record.actor.global_position,85.0):
				world.extras.remove(record.id)
	for player: CharacterBody3D in world.players.get_children():
		var site: Node3D = world.city.nearest_building(player.global_position,24.0)
		if site and home(site) and int(_done.get(str(site.name),-1))!=world.clock.day_index():
			_done[str(site.name)] = world.clock.day_index()
			var at: Vector3 = world.characters._free_spot(site)
			if at.is_finite():
				place(KINDS.keys()[absi(hash([str(site.name),world.clock.day_index()]))%KINDS.size()],at,site)


func place(kind: StringName, at: Vector3, site: Node3D = null) -> Dictionary:
	var row: Dictionary = KINDS[kind]
	var look := {"title":row.name,"seed":randi(),"health":int(row.get("life",100)),"voice":row.voice,"outfit":row.outfit,"meta":{"house_guest":true}}
	if row.has("appearance"):
		look.appearance = row.appearance
	if row.has("gun"):
		look.sidearm = row.gun
	if kind==&"zocker":
		look.meta["deaf"] = true
	var yaw: float = site.global_rotation.y if site and kind in [&"opa_flinte",&"zocker"] else randf()*TAU
	return world.extras.spawn(kind,at,yaw,look,{"yaw":yaw,"at":at,"home":site,"goal":at,"pause":0.0,"next":0.0,"talk":0.0})


## Möbel, Mopp, Kopfhörer und die ausgestreckten Arme des Schlafwandlers, auf jedem Rechner.
func _draw_kit() -> void:
	for id in _seats.keys():
		if not world.extras.all.has(id):
			_seats[id].queue_free()
			_seats.erase(id)
	for record in world.extras.all.values():
		if not KINDS.has(record.kind) or not is_instance_valid(record.actor) or not is_instance_valid(record.actor.body):
			continue
		if record.kind in [&"opa_flinte",&"zocker"] and not _seats.has(record.id):
			_seats[record.id] = _furnish(record.kind)
			add_child(_seats[record.id])
			_seats[record.id].global_transform = Transform3D(Basis(Vector3.UP,record.actor.rotation.y),record.actor.global_position)
		var body: Node3D = record.actor.body
		if not is_instance_valid(body.get("_torso")):
			continue
		if int(record.get("kit",0))!=body.get_instance_id():
			record.kit = body.get_instance_id()
			_dress(body,record.kind)
		if record.kind==&"schlafwandler" and record.label=="Schlafwandelt" and body.visible:
			for i in 2:
				body._reach_hand(i,Vector3(-0.17 if i==0 else 0.17,0.40+0.02*sin(Time.get_ticks_msec()*0.002+i),-0.56),1.0)
		elif record.kind==&"putzkraft" and record.label=="Wischt den Boden" and body.visible:
			var sway := sin(Time.get_ticks_msec()*0.004)*0.07
			body._reach_hand(0,Vector3(0.02+sway,0.28,-0.36),1.0)
			body._reach_hand(1,Vector3(0.10+sway*1.6,0.02,-0.36),1.0)


func _furnish(kind: StringName) -> Node3D:
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	var dark := Props.material("#1b1d21",0.2,0.5)
	if kind==&"opa_flinte":
		var cloth := Props.material("#6d3a2c",0.0,0.95)
		var light := Props.material("#85503c",0.0,0.95)
		Props.box(root,Vector3(0.78,0.22,0.70),Vector3(0,0.20,0.06),cloth)
		Props.box(root,Vector3(0.52,0.12,0.56),Vector3(0,0.36,0.02),light)
		Props.box(root,Vector3(0.78,0.90,0.18),Vector3(0,0.60,0.42),cloth)
		for side in [-1,1]:
			Props.box(root,Vector3(0.15,0.30,0.72),Vector3(side*0.37,0.45,0.06),cloth)
			Props.box(root,Vector3(0.17,0.06,0.70),Vector3(side*0.37,0.62,0.05),light)
			Props.box(root,Vector3(0.12,0.34,0.14),Vector3(side*0.31,0.88,0.32),light)
			Props.cylinder(root,0.03,0.09,Vector3(side*0.32,0.045,-0.22),dark)
	else:
		var wood := Props.material("#6b4a30")
		Props.box(root,Vector3(1.20,0.05,0.60),Vector3(0,0.74,-0.72),wood)
		for side in [-1,1]:
			Props.box(root,Vector3(0.05,0.72,0.54),Vector3(side*0.55,0.36,-0.72),dark)
			var strip := Props.material("#ff4fb0" if side<0 else "#46d0ff")
			strip.emission_enabled = true
			strip.emission = Color("#ff4fb0" if side<0 else "#46d0ff")
			strip.emission_energy_multiplier = 1.6
			Props.box(root,Vector3(0.02,0.02,0.56),Vector3(side*0.59,0.71,-0.72),strip)
		var screen := Props.material("#9fd8ff")
		screen.emission_enabled = true
		screen.emission = Color("#5fb4ff")
		screen.emission_energy_multiplier = 1.1
		for side in [-1,1]:
			var panel := Props.pivot(root,Vector3(side*0.29,1.02,-0.86))
			panel.rotation.y = side*-0.28
			Props.box(panel,Vector3(0.54,0.33,0.03),Vector3.ZERO,dark)
			Props.box(panel,Vector3(0.50,0.29,0.01),Vector3(0,0,0.016),screen)
			Props.box(panel,Vector3(0.05,0.16,0.04),Vector3(0,-0.20,-0.02),dark)
		Props.box(root,Vector3(0.42,0.025,0.14),Vector3(0,0.78,-0.58),dark)
		# Kamera mit rotem Licht
		Props.box(root,Vector3(0.07,0.05,0.05),Vector3(0,1.23,-0.86),dark)
		Props.box(root,Vector3(0.016,0.46,0.016),Vector3(0,0.99,-0.90),dark)
		var rec := Props.material("#ff2a22")
		rec.emission_enabled = true
		rec.emission = Color("#ff2a22")
		Props.box(root,Vector3(0.014,0.014,0.01),Vector3(0.02,1.235,-0.832),rec)
		Props.box(root,Vector3(0.48,0.08,0.46),Vector3(0,0.42,0.04),Props.material("#c81f5a"))
		Props.box(root,Vector3(0.46,0.80,0.09),Vector3(0,0.86,0.30),Props.material("#c81f5a"))
		Props.cylinder(root,0.03,0.38,Vector3(0,0.20,0.04),dark)
		Props.solid_box(root,Vector3(1.20,0.30,0.60),Vector3(0,0.62,-0.72))
	for part: GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 45.0
	return root


func _dress(body: Node3D, kind: StringName) -> void:
	var dark := Props.material("#1b1d21",0.2,0.5)
	var rig: Node3D
	match kind:
		&"zocker":
			rig = Props.pivot(body._head,Vector3.ZERO)
			for side in [-1,1]:
				var cup := Props.cylinder(rig,0.045,0.035,Vector3(side*0.130,0.115,0.01),Props.material("#c81f5a"))
				cup.rotation.z = PI*0.5
				Props.box(rig,Vector3(0.014,0.17,0.03),Vector3(side*0.135,0.20,0.01),dark)
			Props.box(rig,Vector3(0.28,0.018,0.034),Vector3(0,0.290,0.01),dark)
			Props.box(rig,Vector3(0.012,0.012,0.11),Vector3(-0.12,0.045,-0.08),dark)
		&"putzkraft":
			rig = Props.pivot(body._torso,Vector3(0.08,0.10,-0.40))
			Props.cylinder(rig,0.013,1.35,Vector3(0,-0.22,0),Props.material("#c9a26a"))
			for i in 5:
				Props.box(rig,Vector3(0.045,0.15,0.045),Vector3((i-2)*0.045,-0.92,0),Props.material("#dfe3e0" if i%2==0 else "#b9c4c8")).rotation.z = (i-2)*0.16
			Props.box(rig,Vector3(0.34,0.34,0.012),Vector3(-0.08,-0.06,0.245),Props.material("#3f8fb0"))
		&"sammlerin":
			rig = Props.pivot(body._torso,Vector3.ZERO)
			for i in 9:
				var turn := (i-4)*0.30
				Props.ellipsoid(rig,Vector3(0.015,0.015,0.015),Vector3(sin(turn)*0.12,0.36-cos(turn)*0.09,-0.160),Props.material("#f4efe2",0.1,0.2))
		&"schlafwandler":
			rig = Props.pivot(body._head,Vector3.ZERO)
			Props.box(rig,Vector3(0.240,0.052,0.016),Vector3(0,0.152,-0.126),Props.material("#5b6fb0"))
		_:
			return
	for part: GeometryInstance3D in rig.find_children("*","GeometryInstance3D",true,false):
		part.visibility_range_end = 40.0


## Nächster Platz im selben Stockwerk.
func _stroll(record: Dictionary) -> Vector3:
	var site: Variant = record.data.home
	if not is_instance_valid(site):
		return world.extras.fit(record.data.at+Vector3(randf_range(-6,6),0,randf_range(-6,6)))
	var plan: Dictionary = site.generated_floor(0)
	for attempt in 12:
		var room: Dictionary = plan.rooms.pick_random()
		var rect: Rect2 = room.rect.grow(-0.8)
		if room.use in ["stairs","garage"] or not rect.has_area():
			continue
		var at: Vector3 = site.to_global(Vector3(randf_range(rect.position.x,rect.end.x),site.floor_height(0),randf_range(rect.position.y,rect.end.y)))
		if not world.characters._blocked(at):
			return at
	return record.data.at


func _roam(record: Dictionary, delta: float, speed: float, label: String, rest: float) -> void:
	var now: float = world.clock.seconds()
	var actor: Citizen = record.actor
	if now<float(record.data.pause):
		world.extras.stand(record,delta,label)
	elif world.extras.go(record,delta,record.data.goal,speed,label) or actor.nav_blocked>1.0:
		actor.nav_blocked = 0.0
		actor.navigation.clear()
		record.data.goal = _stroll(record)
		record.data.pause = now+randf_range(0.5,1.5)*rest


func _loud(actor: Node3D, player: CharacterBody3D) -> bool:
	var gap := player.global_position.distance_to(actor.global_position)
	return gap<7.0 and player.running and not player._crouched or gap<18.0 and world.characters.nearest_shots(actor.global_position).is_finite()


func _say(record: Dictionary, lines: Array, pause := 8.0) -> void:
	if world.clock.seconds()>=float(record.data.talk):
		record.data.talk = world.clock.seconds()+pause
		world.extras.say(record,lines.pick_random())


## Wer bei ihm eingebrochen ist: jemand mit Maske in Sichtweite.
func _burglar(record: Dictionary, reach: float, wide := false) -> CharacterBody3D:
	var player: CharacterBody3D = world.extras.nearest_player(record.actor.global_position,reach)
	return player if player and (world.crime.masked(player.get_multiplayer_authority()) or world.characters.armed(player)) and world.extras.sees(record.actor,player,reach,wide) else null


# --- Schlafwandler: schlurft mit ausgestreckten Armen durchs Haus. Wach wird er durch Lärm oder einen Rempler.

func _think_schlafwandler(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,20.0)
	if not data.get("awake",false):
		if player and (_loud(actor,player) or player.global_position.distance_to(actor.global_position+Vector3.UP*0.85)<1.05) or actor.health<100:
			data.awake = true
			data.woke = world.clock.seconds()
			data.danger = player.global_position if player else actor.global_position
			world.extras.say(record,["WAS?! Wer bist du?!","HILFE! Einbrecher!","Mama?! NEIN! EIN FREMDER!"].pick_random())
			if player:
				world.security.hear(actor.global_position,26.0,player.get_multiplayer_authority())
				world.crime.evidence(player.get_multiplayer_authority(),player.global_position,actor)
			return
		_say(record,["… nur noch fünf Minuten …","… die Ente hat angefangen …","… wer hat den Käse verschoben …","… Mathe war gestern …"],14.0)
		_roam(record,delta,0.75,"Schlafwandelt",2.0)
		return
	if actor.call_progress>=0.0:
		world.extras.stand(record,delta,"Ruft die Polizei")
	elif world.clock.seconds()-float(data.woke)>25.0 and not _burglar(record,14.0):
		data.awake = false
	else:
		world.extras.run_from(record,delta,player.global_position if player else data.danger,4.6,"In Panik")


# --- Opa Flinte: schnarcht im Sitzen. Bei Lärm steht er auf und fackelt nicht lange.

func _think_opa_flinte(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var player: CharacterBody3D = world.extras.nearest_player(actor.global_position,20.0)
	if not data.get("awake",false):
		if player and _loud(actor,player) or actor.health<int(record.look.health):
			data.awake = true
			data.calm = world.clock.seconds()+30.0
			world.extras.say(record,["Wer schleicht da in meinem Haus?!","Runter von meinem Teppich!","Ich hab schon Schlimmere als dich verjagt!"].pick_random())
			return
		_say(record,["Chrrr … pfüüü …","Chrrrrr … nicht mein Rasen …"],9.0)
		world.extras.stand(record,delta,"Schläft im Sessel",true)
		return
	var foe := _burglar(record,18.0,true)
	if foe or actor.health<int(record.look.health) and player:
		data.calm = world.clock.seconds()+20.0
		world.extras.attack(actor,(foe if foe else player).get_multiplayer_authority(),10.0)
		_say(record,["Raus hier!","Meine Flinte ist älter als du!","Bleib stehen, damit ich dich treffe!"],6.0)
	if world.population.react_with_sidearm(actor,delta,true):
		record.label = "Verteidigt sein Haus"
		return
	if world.clock.seconds()>float(data.calm):
		if world.extras.go(record,delta,data.at,1.2,"Geht zurück zum Sessel"):
			data.awake = false
			actor.response_look = Vector3.INF
		return
	_roam(record,delta,1.5,"Sucht den Einbrecher",0.6)


# --- Sammlerin: führt jeden Gast herum. Eingeschüchtert rückt sie ihr bestes Stück heraus.

func _think_sammlerin(record: Dictionary, delta: float) -> void:
	var foe := _burglar(record,10.0)
	if foe:
		_say(record,["Nicht die Vase! Alles, nur nicht die Vase!","Ich verrate nichts! Außer Sie fragen noch mal böse.","Hände weg von Vitrine drei!"],5.0)
		world.extras.run_from(record,delta,foe.global_position,3.4,"Beschützt ihre Sammlung")
		return
	if world.extras.nearest_player(record.actor.global_position,5.0):
		_say(record,["Das da? Ming. Oder Baumarkt. Einer von beiden.","Bitte nur mit den Augen anfassen.","Meine Sammlung ist unbezahlbar. Ich habe es versucht."],12.0)
	_roam(record,delta,0.9,"Staubt ihre Sammlung ab",4.0)


## Was auch gilt, während jemand am Boden kniet (dann denkt das Gehirn nicht).
func _watch(record: Dictionary) -> void:
	if record.kind!=&"sammlerin" or record.data.get("told",false) or not world.security.is_subdued(record.actor) or record.actor.ko!=0:
		return
	var player: CharacterBody3D = world.extras.nearest_player(record.actor.global_position,8.0)
	if not player:
		return
	record.data.told = true
	world.extras.say(record,["Schon gut! Hier, mein bestes Stück! Bitte nicht fallen lassen!","Nehmen Sie es! Es war sowieso schlecht versichert!"].pick_random())
	var side: Vector3 = record.actor.global_position.direction_to(player.global_position).slide(Vector3.UP).normalized()*0.8
	world.field_site.spawn_collectible(TREASURE.pick_random(),1,{},record.actor.global_position+side+Vector3.UP*0.7)
	world.market.reward(player.get_multiplayer_authority(),0,40,"Schatz der Sammlerin")


# --- Putzkraft: wischt. Auf frisch Gewischtem rutscht aus, wer rennt.

func _think_putzkraft(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var foe := _burglar(record,9.0)
	if foe and world.characters.armed(foe):
		_say(record,["Ich hab nichts gesehen! Ich putz hier nur!","Schuhe aus! … Oder auch nicht!"],6.0)
		world.extras.run_from(record,delta,foe.global_position,4.2,"Lässt den Mopp fallen")
		return
	if world.extras.nearest_player(actor.global_position,6.0):
		_say(record,["Vorsicht, frisch gewischt!","Nicht rennen, hier ist nass!","Schon wieder Fußspuren. Ihre?","Wenn Sie einbrechen, dann bitte mit sauberen Schuhen."],10.0)
	if world.clock.seconds()>float(data.next) and not world.extras.nearest_player(actor.global_position,2.2):
		data.next = world.clock.seconds()+9.0
		_all(&"_puddle",[world.extras._next_id*1000+int(data.get("count",0)),actor.global_position])
		data.count = int(data.get("count",0))+1
	_roam(record,delta,0.8,"Wischt den Boden",3.0)


@rpc("authority","call_remote","reliable")
func _puddle(id: int, at: Vector3) -> void:
	while _wet.size()>=14:
		var oldest: int = _wet.keys()[0]
		_wet[oldest].node.queue_free()
		_wet.erase(oldest)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(0.72,0.86,0.94,0.34)
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.roughness = 0.03
	shine.metallic = 0.3
	for i in 4:
		var blob := Props.cylinder(root,WET*(0.72-i*0.13),0.004,Vector3(sin(i*2.1)*0.55*signf(i),0.012+i*0.002,cos(i*2.1)*0.55*signf(i)),shine)
		blob.visibility_range_end = 40.0
	# Warnschild
	var yellow := Props.material("#f2c21c")
	for side in [-1,1]:
		var board := Props.box(root,Vector3(0.24,0.48,0.012),Vector3(0.9,0.23,side*0.09),yellow)
		board.rotation.x = side*-0.36
		board.visibility_range_end = 40.0
		var mark := Props.box(root,Vector3(0.03,0.16,0.016),Vector3(0.9,0.26,side*0.085),Props.material("#1b1b1b"))
		mark.rotation.x = side*-0.36
		mark.visibility_range_end = 25.0
	_wet[id] = {"at":at,"node":root,"until":Time.get_ticks_msec()+75000}


func _slip(delta: float) -> void:
	_slipped = maxf(0.0,_slipped-delta)
	if _wet.is_empty():
		return
	for id in _wet.keys():
		if Time.get_ticks_msec()>int(_wet[id].until):
			_wet[id].node.queue_free()
			_wet.erase(id)
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0 or _slipped>0.0 or not player.running or not player.is_on_floor():
		return
	for spot in _wet.values():
		var gap: Vector3 = player.global_position-Vector3.UP*0.92-Vector3(spot.at)
		if absf(gap.y)<0.6 and gap.slide(Vector3.UP).length()<WET*0.72:
			_slipped = 6.0
			player.gear.notice("Ausgerutscht! Auf nassem Boden nicht rennen.")
			Sounds.play_effect(self,&"swish",-4.0,1.5)
			world.tumble.knock(player.velocity.slide(Vector3.UP)*0.75+Vector3.UP*2.4,4)
			return


# --- Zocker: Kopfhörer auf, hört keinen Schuss. Aber die Kamera läuft, und der Chat sieht zu.

func _think_zocker(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	actor.panic_until = -1.0
	var foe: CharacterBody3D = world.extras.nearest_player(actor.global_position,9.0)
	var peer := foe.get_multiplayer_authority() if foe else 0
	if data.get("noticed",false) or actor.health<100:
		if foe:
			_say(record,["Chat?! Der steht ECHT hinter mir!","Das ist KEIN Overlay!","Okay, ragequit! RAGEQUIT!"],4.0)
			world.extras.run_from(record,delta,foe.global_position,4.8,"Flieht")
			return
		data.noticed = false
	if foe and world.crime.masked(peer) and world.extras.sees(actor,foe,9.0,true):
		# Man läuft durchs Kamerabild: Der Chat merkt es vor ihm.
		data.film = float(data.get("film",0.0))+delta
		_say(record,["Wieso schreibt der Chat dauernd HINTER DIR?","Haha, guter Filter, Leute. Wer ist das im Spiegel?","Nein, ich dreh mich nicht um. Netter Versuch."],4.5)
		if float(data.film)>9.0 and not data.get("told",false):
			data.told = true
			world.extras.say(record,"Leute, hört auf, die Polizei zu rufen! … Warum die Polizei?")
			world.crime.alarm(peer,foe.global_position)
		if foe.global_position.distance_to(actor.global_position+Vector3.UP*0.85)<1.1:
			data.noticed = true
	else:
		data.film = maxf(0.0,float(data.get("film",0.0))-delta*0.5)
		if foe:
			_say(record,["Links! LINKS! Das andere Links!","Ein Leben noch. Ich hab das im Griff.","Lag! Das war LAG!"],8.0)
	actor.rotation.y = lerp_angle(actor.rotation.y,float(data.get("yaw",actor.rotation.y)),0.2)
	world.extras.stand(record,delta,"Streamt",true)


func _all(method: StringName, args: Array) -> void:
	callv(method,args)
	if not multiplayer.get_peers().is_empty():
		callv(&"rpc",[method]+args)
