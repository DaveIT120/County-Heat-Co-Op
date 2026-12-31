extends Node3D
## Zivilisten mit Eigenheiten. Gewöhnliche Bewohner haben eine Laune und reden einen beim Vorbeigehen an, manche
## nerven dabei gewaltig. Dazu kommen besondere Leute mit eigenem Verhalten (county_extras.gd): Helden, Nerds mit
## Kameras und Drohne, Reiche mit Leibwächtern, Influencer, Taschendiebe, Betrunkene und mehr.

const Props := preload("res://prop_mesh.gd")
const Property := preload("res://property_profile.gd")
const Sounds := preload("res://field_audio.gd")
const Citizen := preload("res://city_resident.gd")
const Voices := preload("res://voice_bank.gd")

## Laune: [Häufigkeit, wie gern jemand redet, Sprüche]
const MOODS := {
	"ruhig":[40,0.12,["Moin.","Schöner Tag, oder?","Hallo.","Tach auch.","Schönen Tag noch."]],
	"freundlich":[38,0.30,["Guten Tag! Steht Ihnen gut, das Oberteil.","Haben Sie heute schon gelächelt?","Wenn Sie Hilfe brauchen, ich wohne gleich da vorn!","Na, auch unterwegs? Schön.","Vorsicht, die Stufe da ist locker.","Riechen Sie das? Der Bäcker hat auf.","Kommen Sie gut nach Hause!"]],
	"mürrisch":[5,0.35,["Was glotzt du so?","Geh weiter.","Früher war mehr Platz auf dem Gehweg.","Ruhestörung! Schon dein Gang ist laut."]],
	"nervig":[3,0.80,["Ey! Ey! Ey du! Ey! … Ach, verwechselt.","Rate mal, was ich heute gefrühstückt habe. Los, rate!","Hast du mal Feuer? Rauchst du? Rauchen ist ungesund. Hast du mal Feuer?","Weißt du, was witzig ist? Nein? Ich auch nicht.","Darf ich dir meinen Podcast empfehlen? Folge eins bis vierhundert.","Ich hab meinem Hamster beigebracht zu schweigen. Er hat es sofort verstanden."]],
	"verschwörer":[2,0.70,["Die Tauben laden sich auf den Stromleitungen auf.","Der Supermarkt? Gibt's gar nicht. Denk mal drüber nach.","Drei Ampeln, alle rot. Zufall? ICH GLAUBE NICHT.","Du bist auch einer von denen. Zwinker zweimal."]],
	"ängstlich":[5,0.40,["Bitte nicht ansprechen.","Haben Sie das auch gehört?","Ich hab nichts gesehen. Noch nicht mal Sie."]],
	"angeber":[3,0.55,["Meine Uhr? Kennst du eh nicht.","Ich hab heute 200 gedrückt. Türen.","Mein Auto ist schneller. Ich hab nur keins dabei."]],
	"poet":[2,0.55,["Der Asphalt, grau. Mein Herz, auch grau. Mein Brot: vergessen.","Ein Vogel. Oder ein Gedicht. Vermutlich ein Vogel."]],
	"schwätzer":[2,0.90,["Meine Schwägerin, also die Gerda, nicht die andere, die hat jetzt Laminat. LAMINAT!","Kennen Sie den Unterschied zwischen Schrauben und Bolzen? Setzen Sie sich.","Und dann sag ich: Horst, sag ich. Und der Horst: Was? Und ich: Horst!"]],
}
const LIMIT := 5
const REACH := 85.0
## Häufigkeit je tausend: vor allem normale, nette Leute. Diebe und Mörder sind die absolute Ausnahme.
const KINDS := {&"neighbor":340,&"jogger":170,&"tourist":150,&"granny":105,&"rich":60,&"influencer":50,&"drunk":45,&"hero":40,&"prophet":20,&"thief":8,&"psycho":6,&"geek":4,&"crooked":2}
const NERD_HOMES := 7
const Looks := preload("res://gang_looks.gd")

var world: Node3D
var _chat := 0.0
var _said := {}
var _cast_tick := 4.0
## Haus: {nerd, laptop, drone, cameras, broken, at, …} auf jedem Rechner
var _nerds := {}
var _nerd_done := {}
var _drone_sync := 0.0


func setup(owner: Node3D) -> void:
	world = owner
	name = "Characters"
	for kind in [&"hero",&"influencer",&"rich",&"drunk",&"granny",&"thief",&"prophet",&"nerd",&"neighbor",&"jogger",&"tourist",&"psycho",&"geek"]:
		world.extras.brains[kind] = Callable(self,"_think_"+str(kind))
	world.extras.brains[&"bodyguard"] = _think_bodyguard
	world.extras.deaths[&"rich"] = _rich_dead
	world.extras.deaths[&"thief"] = _thief_dead
	world.extras.deaths[&"psycho"] = _psycho_dead


func reset_session() -> void:
	for key in _nerds.keys():
		_clear_nerd(key)
	_nerd_done.clear()
	_said.clear()
	Voices.forget_lines()
	_cast_tick = 4.0


# ---------------------------------------------------------------- Laune gewöhnlicher Leute

static func mood_of(actor: Node) -> String:
	var pick := absi(hash([str(actor.name),"laune"]))%100
	for mood in MOODS:
		pick -= int(MOODS[mood][0])
		if pick<0:
			return mood
	return "ruhig"


## Wer nah vorbeigeht, wird vielleicht angesprochen. Nur auf dem eigenen Rechner.
func _small_talk() -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or player.health<=0 or player.car_pose>0.03 or world.bar.contains(player.global_position):
		return
	var now := Time.get_ticks_msec()
	if world.crime.masked(multiplayer.get_unique_id()) or world.crime.wanted(multiplayer.get_unique_id())>0:
		return
	var best: Citizen = null
	var gap := 2.9*2.9
	for body in get_tree().get_nodes_in_group("county_actor"):
		var there: float = body.global_position.distance_squared_to(player.global_position)
		if there<gap and body is Citizen and body.health>0 and not body.uniform and body.response_uniform=="" and not body.has_meta("extra") and not body.has_meta("cashier") \
			and not body.has_meta("stash_guard") and not body.has_meta("shady_dealer") and body.is_visible_in_tree() and body.call_progress<0.0 and body.panic_until<0.0 and body.defense_peer==0 \
			and not is_instance_valid(body.seated_car) and not body.profile.has("merchant") and int(_said.get(body.name,-99999))+45000<now and not world.security.is_subdued(body) and not body.is_injured():
			gap = there
			best = body
	if not best:
		return
	_said[best.name] = now
	var mood: Array = MOODS[mood_of(best)]
	if randf()<float(mood[1]):
		var line := Voices.fresh_line(str(best.name),mood[2])
		if line!="":
			bubble(best,line)


func bubble(actor: Node3D, text: String) -> void:
	if not Voices.may_talk(actor.global_position,2.6+text.length()*0.035) or not Voices.first_time(str(actor.name),text):
		return
	var label := actor.get_node_or_null("Blase") as Label3D
	if not label:
		label = Label3D.new()
		label.name = "Blase"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 32
		label.pixel_size = 0.0038
		label.outline_size = 10
		label.modulate = Color("#f4efe0")
		label.outline_modulate = Color("#14110c")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = 520.0
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.position = Vector3(0,2.18,0)
		actor.add_child(label)
		label.visibility_range_end = 14.0
	label.text = "„%s“" % text
	label.show()
	var pick := absi(hash(str(actor.name)))%2+1
	var lady: bool = actor.has_method("appearance_choices") and actor.appearance_choices().has("women_style")
	Voices.speak(actor,("frau_%d" if lady else "mann_%d") % pick,text)
	var shown := label.text
	get_tree().create_timer(2.6+text.length()*0.035).timeout.connect(func():
		if is_instance_valid(label) and label.text==shown:
			label.hide())


func _process(delta: float) -> void:
	if not world.in_game:
		return
	_chat -= delta
	if _chat<=0.0:
		_chat = 0.35
		_small_talk()


# ---------------------------------------------------------------- Besondere Leute auf der Straße (Host)

func _physics_process(delta: float) -> void:
	if not world.in_game:
		return
	_tick_gadgets(delta)
	if not multiplayer.is_server():
		return
	_cast_tick -= delta
	if _cast_tick>0.0:
		return
	_cast_tick = 2.5
	_clean_up()
	_find_nerds()
	for player in world.players.get_children():
		if player.health<=0 or world.bar.contains(player.global_position) or world.heist and world.heist.controls(player):
			continue
		var near := 0
		for record in world.extras.live():
			near += int(KINDS.has(record.kind) and record.actor.global_position.distance_squared_to(player.global_position)<120.0*120.0)
		if near<LIMIT and randf()<0.55:
			_cast(player)


func _clean_up() -> void:
	for record in world.extras.live():
		if (KINDS.has(record.kind) or record.kind==&"bodyguard") and record.actor.health>0 and not world.extras.nearest_player(record.actor.global_position,140.0):
			if record.actor.call_progress<0.0:
				world.extras.remove(record.id)


## Gehweg neben der nächsten Straße.
func sidewalk(near: Vector2, side := 1.0) -> Dictionary:
	var edge: Dictionary = world.population.roads.travel.start_edge(near)
	if edge.is_empty():
		return {}
	var out: Vector2 = edge.direction.orthogonal()*side
	var at: Vector2 = edge.at+out*(float(edge.segment.width)+1.6)
	return {"at":world.population._ground(at),"direction":edge.direction,"side":side}


func _cast(player: CharacterBody3D) -> void:
	var here := Vector2(player.global_position.x,player.global_position.z)
	var wish := here+Vector2.from_angle(randf()*TAU)*randf_range(38.0,62.0)
	var spot := sidewalk(wish,1.0 if randf()<0.5 else -1.0)
	if spot.is_empty() or Vector2(spot.at.x,spot.at.z).distance_to(here)<28.0 or Vector2(spot.at.x,spot.at.z).distance_to(here)>85.0 or absf(spot.at.y-player.global_position.y)>6.0:
		return
	if not world.city.nearest_building(spot.at,45.0) or _blocked(spot.at):
		return
	var total := 0
	for kind in KINDS:
		total += KINDS[kind]
	var pick := randi()%total
	for kind: StringName in KINDS:
		pick -= KINDS[kind]
		if pick<0:
			place(kind,spot.at)
			return


func _blocked(at: Vector3) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.5
	probe.shape = shape
	probe.collision_mask = 1 | Citizen.ACTOR_LAYER
	probe.transform.origin = at+Vector3.UP*1.0
	return not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()


## Eine besondere Figur an diesen Ort stellen (auch für /spawn und Tests).
func place(kind: StringName, at: Vector3, options := {}) -> Dictionary:
	var seed_value := randi()
	var data := {"phase":"calm","goal":at,"pause":0.0,"side":1.0 if randf()<0.5 else -1.0,"next":0.0}
	var look := {"seed":seed_value,"health":100}
	match kind:
		&"hero":
			var taser: bool = options.get("taser",randf()<0.35)
			look.merge({"title":["Held des Alltags","Kampfsportler","Nachbarschaftswache"].pick_random(),"outfit":{&"shirt":[&"red_track_jacket",&"white_tee",&"olive_tee"].pick_random(),&"pants":&"track_pants",&"headwear":[&"",&"red_cap"].pick_random()}},true)
			look.health = 130
			data.taser = taser
		&"influencer":
			look.merge({"title":["Influencer","Streamer","Content Creator"].pick_random(),"outfit":{&"shirt":&"pink_hoodie",&"eyewear":[&"heart_glasses",&"round_glasses"].pick_random(),&"shoes":&"white_sneakers",&"headwear":[&"",&"bucket_hat"].pick_random()}},true)
		&"rich":
			look.merge({"title":["Erbe","Investor","Immobilienhai"].pick_random(),"outfit":{&"shirt":[&"gold_suit",&"white_suit",&"red_suit"].pick_random(),&"shoes":&"dress_shoes",&"watch":&"watch_rolax_gold",&"eyewear":&"sunglasses"}},true)
		&"drunk":
			look.merge({"title":["Stammgast","Lebenskünstler"].pick_random(),"outfit":{&"shirt":&"flannel_shirt",&"headwear":&"beanie"}},true)
		&"granny":
			look.merge({"title":["Rentnerin","Rentner mit Handtasche"].pick_random(),"appearance":{"hair":4,"style":3,"skin":1,"build":1},"outfit":{&"shirt":&"brown_leather_jacket",&"eyewear":&"round_glasses"}},true)
		&"thief":
			look.merge({"title":"Passant","outfit":{&"shirt":&"grey_hoodie",&"pants":&"cargo_pants",&"headwear":&"black_cap"}},true)
			data.loot = 0
		&"neighbor":
			look.merge({"title":["Nachbarin","Nachbar","Anwohnerin","Lehrerin","Bäcker","Krankenpfleger","Postbote","Gärtnerin"].pick_random(),"outfit":{&"shirt":[&"white_shirt",&"flannel_shirt",&"white_tee",&"olive_tee"].pick_random()}},true)
		&"jogger":
			look.merge({"title":["Joggerin","Jogger","Trainiert für den Halbmarathon"].pick_random(),"outfit":{&"shirt":[&"white_tee",&"red_track_jacket",&"olive_tee"].pick_random(),&"pants":&"track_pants",&"shoes":&"white_sneakers"}},true)
		&"tourist":
			look.merge({"title":["Tourist","Touristin","Auf Städtereise"].pick_random(),"outfit":{&"shirt":&"white_tee",&"headwear":&"bucket_hat",&"eyewear":[&"sunglasses",&""].pick_random()}},true)
		&"geek":
			look.merge({"title":["Technik-Nerd an der Sonne","Hacker auf Futtersuche"].pick_random(),"outfit":{&"shirt":&"black_hoodie",&"eyewear":&"round_glasses"}},true)
		&"psycho":
			# Einer sieht aus wie jeder andere, der zweite trägt eine Maske.
			var wild: bool = options.get("masked",randf()<0.5)
			look.merge({"title":"Passant","health":130,"meta":{"psycho":true},"outfit":{&"shirt":&"grey_hoodie",&"pants":&"cargo_pants"}},true)
			look.health = 130
			if wild:
				look.appearance = Looks.mix([["h_schaedel","h_haube","h_gas","h_binden"].pick_random(),["b_leder","b_mantel","b_kutte"].pick_random(),["x_axt","x_macheten","x_schlaeger"].pick_random()],seed_value,Color("#5a1f1f"))
				look.title = "Maskierter"
			data.next_hunt = world.clock.seconds()+randf_range(12.0,30.0)
			data.wild = wild
		&"crooked":
			look.merge({"title":"Streifenpolizist","police":true,"sidearm":&"heavy_pistol","health":140},true)
			look.health = 140
		&"prophet":
			look.merge({"title":["Prophet","Wahrheitssucher"].pick_random(),"outfit":{&"shirt":&"white_shirt",&"headwear":&"cowboy_hat"}},true)
	var record: Dictionary = world.extras.spawn(kind,at,randf()*TAU,look,data)
	if kind==&"rich":
		for i in randi_range(1,2):
			var side := Vector3(1.3 if i==0 else -1.3,0,0.9)
			bodyguard(record,side)
	return record


## Leibwächter: läuft mit, passt auf und schießt, wenn jemand dem Chef mit Waffe zu nahe kommt.
func bodyguard(boss: Dictionary, side: Vector3) -> Dictionary:
	var at: Vector3 = boss.actor.global_position+side
	at.y = world.population._ground(Vector2(at.x,at.z)).y if absf(boss.actor.global_position.y-world.population._ground(Vector2(at.x,at.z)).y)<1.5 else boss.actor.global_position.y
	return world.extras.spawn(&"bodyguard",at,0.0,{"title":"Leibwächter","seed":randi(),"sidearm":&"heavy_pistol","health":150,
		"outfit":{&"shirt":&"navy_suit",&"eyewear":&"sunglasses",&"pants":&"suit_pants",&"shoes":&"dress_shoes"},"meta":{"stash_guard":true}},{"boss":boss.id,"side":side})


func _say(record: Dictionary, lines: Array, pause := 6.0) -> void:
	var now: float = world.clock.seconds()
	if now<float(record.data.get("talk",0.0)):
		return
	if pause>0.0 and not Voices.may_talk(record.actor.global_position,3.4,false):
		record.data.talk = now+randf_range(1.5,3.0)
		return
	record.data.talk = now+pause
	var line := Voices.fresh_line("extra%d" % int(record.id),lines)
	if line!="":
		world.extras.say(record,line)


static func armed(player: CharacterBody3D) -> bool:
	if player.car_pose>0.03:
		return false
	return player.gear.equipped if player.is_multiplayer_authority() else (player._remote_kit&1)!=0


## Spaziert den Gehweg entlang.
func _wander(record: Dictionary, delta: float, speed: float, label: String) -> void:
	var data: Dictionary = record.data
	var now: float = world.clock.seconds()
	if not data.has("goal"):
		data.goal = record.actor.global_position
	if now<float(data.get("pause",0.0)):
		world.extras.stand(record,delta,label)
		return
	var actor: Citizen = record.actor
	if world.extras.go(record,delta,data.goal,speed,label) or actor.nav_blocked>1.2:
		var here := Vector2(actor.global_position.x,actor.global_position.z)
		var edge: Dictionary = world.population.roads.travel.start_edge(here)
		if edge.is_empty():
			data.pause = now+4.0
			return
		if actor.nav_blocked>1.2:
			data.along = -float(data.get("along",1.0))
			actor.nav_blocked = 0.0
			actor.navigation.clear()
		var side := signf((here-edge.at).dot(edge.direction.orthogonal()))
		var spot := sidewalk(edge.at+edge.direction*randf_range(9.0,16.0)*float(data.get("along",1.0)),side if side!=0.0 else 1.0)
		data.goal = spot.at if not spot.is_empty() else actor.global_position
		if randf()<0.35:
			data.pause = now+randf_range(2.0,6.0)


func _flees(record: Dictionary, delta: float) -> bool:
	var actor: Citizen = record.actor
	if actor.panic_until>=0.0 and world.population.flee_gunshot(actor,delta):
		record.label = "Flieht"
		return true
	return false


## Schlag oder Stoß gegen einen Spieler.
func _hit(record: Dictionary, player: CharacterBody3D, damage: int, pause := 1.1) -> void:
	var now: float = world.clock.seconds()
	if now<float(record.data.next):
		return
	record.data.next = now+pause
	record.actor.strike = 0.30
	world.extras.flash(record,8)
	damage = world.field_site.melee.parry(player,record.actor,damage)
	if damage>0:
		world.field_site.melee._feedback(player.get_multiplayer_authority(),damage,record.actor.global_position,&"")


func _shove(peer: int, push: Vector3, damage: int, spark := false) -> void:
	if peer==multiplayer.get_unique_id():
		_shoved(push,damage,spark)
	else:
		_shoved.rpc_id(peer,push,damage,spark)


@rpc("authority","call_remote","reliable")
func _shoved(push: Vector3, damage: int, spark: bool) -> void:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player:
		return
	if spark:
		Sounds.play_at(self,&"heist_laser_trip",player.global_position,18.0,0.0,1.4)
		player.gear.notice("Getasert!")
	world.tumble.knock(push,damage)


# --- Held: greift Maskierte mit Fäusten oder Taser an, solange keine Waffe im Spiel ist ---

func _suspicious(player: CharacterBody3D) -> bool:
	var peer := player.get_multiplayer_authority()
	return player.car_pose<0.03 and world.crime.wanted(peer)==0 and (world.crime.masked(peer) or world.bodies.carrying(peer))


func _think_hero(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	var foe := world.players.get_node_or_null(str(data.get("foe",0))) as CharacterBody3D
	if data.phase=="calm":
		if _flees(record,delta):
			return
		var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,13.0)
		var hurt: bool = actor.health<int(record.look.health) and close!=null
		if close and (hurt or _suspicious(close)) and world.extras.sees(actor,close,13.0,hurt):
			data.foe = close.get_multiplayer_authority()
			foe = close
			data.since = now
			data.phase = "scared" if armed(close) or world.crime.wanted(int(data.foe))>0 else "fight"
			_say(record,["Halt! Keinen Schritt weiter!","Nicht in MEINER Straße!","Leg dich mit jemandem in deiner Größe an!","Ich hab einen gelben Gürtel. Fast grün!"] if data.phase=="fight" else ["Oh. OH. Eine Waffe.","Ich hab nichts gesagt!"],1.0)
		else:
			_wander(record,delta,1.45,"Hält Ausschau")
			return
	if data.phase=="fight":
		if not foe or foe.health<=0 or actor.global_position.distance_to(foe.global_position)>32.0 or now-float(data.since)>40.0:
			data.phase = "calm"
			actor.response_look = Vector3.INF
			_say(record,["Und lass dich hier nie wieder blicken!","So. Gerechtigkeit."],1.0)
			return
		if armed(foe) or world.crime.wanted(foe.get_multiplayer_authority())>0:
			data.phase = "scared"
			data.since = now
			data.erase("escape")
			_say(record,["Waffe?! Das war so nicht abgemacht!","Ich ruf jetzt die Polizei! Gleich! Von weiter weg!","Heldentum hat Grenzen!"],1.0)
			return
		var foot: Vector3 = foe.global_position-Vector3.UP*0.85
		var gap := actor.global_position.distance_to(foot)
		actor.response_look = foe.global_position
		if data.taser and gap<6.0 and gap>1.2 and now>=float(data.get("shock",0.0)) and world.extras.sees(actor,foe,6.5,true):
			data.shock = now+9.0
			data.next = now+1.6
			_say(record,["Zapp!","Und Strom!"],1.0)
			world.extras.zap(record,foe)
			_shove(foe.get_multiplayer_authority(),actor.global_position.direction_to(foot).slide(Vector3.UP)*3.0+Vector3.UP*1.6,7,true)
			world.extras.stand(record,delta,"Kämpft")
		elif gap<1.45:
			_hit(record,foe,8)
			world.extras.stand(record,delta,"Kämpft")
		elif world.tumble.active(foe.get_multiplayer_authority()):
			world.extras.stand(record,delta,"Kämpft")
		else:
			world.extras.go(record,delta,foot,4.3,"Kämpft")
		return
	# Angst: weg, und in Sicherheit wird angerufen.
	actor.response_look = Vector3.INF
	var danger: Vector3 = foe.global_position if foe else actor.global_position
	var far: bool = not foe or actor.global_position.distance_to(danger)>24.0 and not world.extras.sees(actor,foe,60.0,true)
	if far or now-float(data.since)>14.0:
		if not data.get("called",false) and foe and world.crime.wanted(foe.get_multiplayer_authority())==0:
			data.called = true
			world.crime.evidence(foe.get_multiplayer_authority(),danger,actor)
		if actor.call_progress>=0.0:
			world.extras.stand(record,delta,"Ruft die Polizei")
			return
		data.phase = "calm"
		data.goal = actor.global_position
		return
	world.extras.run_from(record,delta,danger,5.3,"Flieht")


# --- Influencer: läuft einem filmend nach, filmt auch Verbrechen ---

## Schüsse der letzten Sekunden: {at, until}. Wer weiter weg ist, hält sie für Dreharbeiten.
var _shots: Array[Dictionary] = []
const FILM_SET := 55.0
const REAL_SHOTS := 10.0


func shooting(at: Vector3) -> void:
	var until: float = world.clock.seconds()+7.0
	for shot in _shots:
		if shot.at.distance_squared_to(at)<16.0:
			shot.at = at
			shot.until = until
			return
	if _shots.size()<12:
		_shots.append({"at":at,"until":until})


func nearest_shots(at: Vector3) -> Vector3:
	var now: float = world.clock.seconds()
	_shots = _shots.filter(func(shot): return float(shot.until)>now)
	var best := Vector3.INF
	for shot in _shots:
		if absf(shot.at.y-at.y)<9.0 and shot.at.distance_to(at)<minf(FILM_SET,best.distance_to(at) if best.is_finite() else INF):
			best = shot.at
	return best


## Läuft aufgeregt filmend zu jeder Schießerei hin. Erst ganz nah merkt er, dass die Schüsse echt sind, und rennt um sein Leben.
func _think_influencer(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	if _flees(record,delta):
		return
	if now<float(data.get("shock",0.0)):
		world.extras.stand(record,delta,"Erstarrt")
		return
	if now<float(data.get("panic",0.0)):
		_say(record,["Das sind ECHTE Schüsse! Lauft!","HILFE! Das ist kein Film!","Chat, ruft die Polizei!"],3.5)
		world.extras.run_from(record,delta,data.danger,5.6,"Flieht")
		return
	var scene := nearest_shots(actor.global_position) if now>float(data.get("wise",0.0)) else Vector3.INF
	if scene.is_finite():
		data.film_at = now
		if actor.global_position.distance_to(scene)<REAL_SHOTS or actor.health<100:
			data.danger = scene
			data.shock = now+0.9
			data.panic = now+16.0
			data.wise = now+90.0
			data.erase("escape")
			actor.navigation.clear()
			_say(record,["Moment mal … die schießen ja wirklich!","Warte. Das ist echtes Blut?!"],0.0)
			return
		_say(record,["Schau in die Kamera!","Leute, hier drehen die einen Actionfilm!","Krasse Effekte! Die Schüsse klingen voll echt!","Schau mal hier rüber, du bist live!"],4.5)
		actor.response_look = scene
		var spot: Vector3 = world.population._ground(Vector2(scene.x,scene.z))
		world.extras.go(record,delta,spot,4.4,"Filmt")
		return
	var star: CharacterBody3D = world.extras.nearest_player(actor.global_position,16.0)
	if star and now-float(data.get("film_at",-99.0))>3.0 and (armed(star) or actor.health<100):
		data.fear = now+9.0
	if now<float(data.get("fear",0.0)):
		_say(record,["Das geht viral! HILFE!","Chat, was mach ich?!","Nicht das Handy!"],5.0)
		world.extras.run_from(record,delta,star.global_position if star else actor.global_position,5.0,"Flieht")
		return
	if star and star.car_pose<0.03 and now>float(data.get("bored",0.0)):
		if not data.has("until"):
			data.until = now+38.0
		if now>float(data.until):
			data.erase("until")
			data.bored = now+45.0
			_say(record,["Okay, langweilig. Tschüss, Leute!","Bitte liken!"],1.0)
			return
		actor.response_look = star.global_position
		var peer := star.get_multiplayer_authority()
		if _suspicious(star) and world.extras.sees(actor,star,14.0):
			_say(record,["Leute, der trägt eine MASKE! Live!","Chat, ich glaub, wir sind im True Crime!"],7.0)
			data.film = float(data.get("film",0.0))+delta
			if data.film>4.0:
				data.film = -20.0
				world.crime.alarm(peer,star.global_position)
				_say(record,["Und ich hab es alles auf Video!"],0.0)
		else:
			_say(record,["Hey Leute, heute folge ich einem Fremden!","Sag mal was in die Kamera!","Wie viele Follower hast du? Null? Süß.","Prank! War kein Prank. Oder doch?","Reagier mal natürlicher!"],7.5)
		var foot: Vector3 = star.global_position-Vector3.UP*0.85
		if actor.global_position.distance_to(foot)>3.4:
			world.extras.go(record,delta,foot+foot.direction_to(actor.global_position)*2.6,3.4,"Filmt")
		else:
			world.extras.stand(record,delta,"Filmt")
		return
	actor.response_look = Vector3.INF
	_wander(record,delta,1.3,"Sucht Content")


# --- Reicher: flaniert mit Leibwächtern, lässt Bares fallen ---

func _think_rich(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	if actor.health<100:
		data.phase = "danger"
	if _flees(record,delta):
		data.phase = "danger"
		return
	if data.phase=="danger":
		var close: Node3D = world.extras.nearest_player(actor.global_position,50.0)
		if close:
			_say(record,["Ich zahle! Ich zahle das Doppelte!","Tut doch was, dafür bezahl ich euch!"],6.0)
			world.extras.run_from(record,delta,close.global_position,4.6,"Flieht")
			return
		data.phase = "calm"
	if world.extras.nearest_player(actor.global_position,4.0):
		_say(record,["Abstand. Das ist Kaschmir.","Ich kaufe hier alles. Auch die Straße.","Geld macht nicht glücklich. Aber mich schon."],14.0)
	_wander(record,delta,1.2,"Flaniert")


func _rich_dead(record: Dictionary, _killer: int) -> void:
	var at: Vector3 = record.actor.global_position+Vector3.UP*0.6
	world.field_site.spawn_collectible(&"cash_bundle",1,{},at+Vector3(0.4,0,0))
	world.field_site.spawn_collectible([&"watch_rolax",&"watch_rolax_gold",&"diamond_ring",&"gold_ingot"].pick_random(),1,{},at+Vector3(-0.4,0,0.2))


func _think_bodyguard(record: Dictionary, delta: float) -> void:
	var actor: Citizen = record.actor
	var boss: Dictionary = world.extras.all.get(record.data.boss,{})
	var alarmed: bool = boss.is_empty() or boss.actor.health<=0 or boss.data.get("phase","calm")!="calm" or actor.health<150
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,26.0)
	if close and actor.defense_peer==0 and world.extras.sees(actor,close,26.0,alarmed):
		var gap := close.global_position.distance_to(actor.global_position)
		if alarmed and (world.crime.masked(close.get_multiplayer_authority()) or actor.health<150 or actor.last_attacker==close.get_multiplayer_authority() or not boss.is_empty() and boss.actor.last_attacker==close.get_multiplayer_authority()) or armed(close) and world.crime.masked(close.get_multiplayer_authority()) and gap<7.0 and float(record.data.get("warned",0.0))>2.2:
			world.extras.attack(actor,close.get_multiplayer_authority(),16.0)
			_say(record,["Waffe runter!","Kontakt!","Runter, Chef!"],1.0)
		elif armed(close) and gap<11.0 and world.crime.masked(close.get_multiplayer_authority()):
			record.data.warned = float(record.data.get("warned",0.0))+delta
			_say(record,["Weg mit der Waffe. Sofort.","Letzte Warnung."],3.0)
		else:
			record.data.warned = 0.0
	if world.population.react_with_sidearm(actor,delta):
		record.label = "Beschützt"
		return
	if boss.is_empty() or boss.actor.health<=0:
		_wander(record,delta,1.6,"Ohne Chef")
		if not record.data.has("goal"):
			record.data.goal = actor.global_position
		return
	var post: Vector3 = boss.actor.global_position+boss.actor.global_basis*record.data.side
	if actor.global_position.distance_to(post)>1.5:
		world.extras.go(record,delta,post,5.0 if alarmed else 1.9,"Leibwächter")
	else:
		world.extras.stand(record,delta,"Leibwächter")


# --- Betrunkener: torkelt, umarmt, fällt um ---

func _think_drunk(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	if now<float(data.get("down",0.0)):
		record.label = "Liegt kurz"
		record.lying = true
		actor.pose(delta,Vector3.ZERO,"Liegt kurz",true)
		return
	if now>float(data.get("trip",0.0)):
		data.trip = now+randf_range(14.0,32.0)
		if data.get("walked",false):
			data.down = now+randf_range(3.0,6.0)
			_say(record,["Der Boden hat angefangen!","Kurz … ausruhen …"],0.0)
			return
		data.walked = true
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,7.0)
	if not data.has("hugged"):
		# Nicht jeder Betrunkene will kuscheln.
		data.hugged = 0.0 if randf()<0.3 else INF
	if close and close.car_pose<0.03 and now>float(data.hugged):
		var foot: Vector3 = close.global_position-Vector3.UP*0.85
		_say(record,["DU! Du bist mein bester Freund!","Hicks! Tanzen wir?","Komm mal her, Kollege!","Ich liebe dich, Mann. Wie heißt du?"],7.0)
		if actor.global_position.distance_to(foot)<1.35:
			data.hugged = now+90.0
			actor.strike = 0.3
			world.extras.flash(record,8)
			_shove(close.get_multiplayer_authority(),actor.global_position.direction_to(foot).slide(Vector3.UP)*2.6+Vector3.UP*1.0,1)
			return
		world.extras.go(record,delta,foot,2.2,"Torkelt")
		return
	var before := actor.global_position
	_wander(record,delta,1.0,"Torkelt")
	if actor.global_position.distance_to(before)>0.002:
		actor.move_and_collide(actor.global_basis.x*sin(now*2.1)*delta*0.55)


# --- Oma: Handtasche gegen Rüpel ---

func _think_granny(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,9.0)
	if close and close.car_pose<0.03 and (actor.health<100 or world.crime.masked(close.get_multiplayer_authority())):
		var foot: Vector3 = close.global_position-Vector3.UP*0.85
		_say(record,["Schämen Sie sich!","Dir zieh ich die Ohren lang!","Zu meiner Zeit hätte man dir den Hintern versohlt!","Maske ab, wenn ich mit dir rede!"],3.6)
		actor.response_look = close.global_position
		if actor.global_position.distance_to(foot)<1.4:
			_hit(record,close,3,0.9)
			world.extras.stand(record,delta,"Schimpft")
		else:
			world.extras.go(record,delta,foot,2.4,"Schimpft")
		return
	actor.response_look = Vector3.INF
	if close:
		_say(record,["Kind, zieh dir was an, es wird kalt.","Haben Sie meinen Enkel gesehen? Der ist zweiundvierzig."],16.0)
	_wander(record,delta,0.8,"Geht einkaufen")


# --- Taschendieb: rempelt an, klaut Bargeld, rennt ---

func _think_thief(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,22.0)
	if int(data.loot)>0:
		if actor.health<100:
			# Erwischt: gibt das Geld zurück.
			_give_back(record)
			data.done = true
			_say(record,["Au! Hier, nimm, nimm!"],0.0)
			return
		if not world.extras.nearest_player(actor.global_position,75.0):
			data.loot = 0
			world.extras.remove(record.id)
			return
		world.extras.run_from(record,delta,close.global_position if close else actor.global_position,5.6,"Flieht mit deinem Geld")
		return
	if _flees(record,delta):
		return
	if close and close.car_pose<0.03 and not armed(close) and not data.get("done",false) and world.market.account(close.get_multiplayer_authority()).money>=40:
		var foot: Vector3 = close.global_position-Vector3.UP*0.85
		if actor.global_position.distance_to(foot)<1.15:
			var peer := close.get_multiplayer_authority()
			var amount := clampi(roundi(world.market.account(peer).money*0.06),20,400)
			if world.market.pay(peer,amount):
				data.loot = amount
				data.victim = peer
				data.erase("escape")
				world.market._workshop_feedback(peer,"Taschendieb! $%d weg. Hau ihm eine rein, dann gibt er es zurück." % amount)
				world.extras.mark(record.id,Color("#ff8a2e"))
				_say(record,["Hoppla, Verzeihung!","Tschuldigung!"],0.0)
			return
		world.extras.go(record,delta,foot,2.3 if actor.global_position.distance_to(foot)>5.0 else 3.2,"Schlendert")
		return
	_wander(record,delta,1.4,"Schlendert")


func _give_back(record: Dictionary) -> void:
	if int(record.data.loot)>0:
		world.market.reward(int(record.data.victim),int(record.data.loot),0,"Geld zurückgeholt")
		record.data.loot = 0


func _thief_dead(record: Dictionary, _killer: int) -> void:
	_give_back(record)


# --- Normale Leute: grüßen, joggen, fragen nach dem Weg ---

func _calm_walk(record: Dictionary, delta: float, lines: Array, pause: float, speed: float, label: String, reach := 4.5) -> void:
	if _flees(record,delta):
		return
	var close: CharacterBody3D = world.extras.nearest_player(record.actor.global_position,reach)
	if close and close.car_pose<0.03 and not world.crime.masked(close.get_multiplayer_authority()):
		if not record.data.get("greeted",false) and randf()<0.5:
			_say(record,lines,pause)
		record.data.greeted = true
		record.actor.response_look = close.global_position
	else:
		record.actor.response_look = Vector3.INF
	_wander(record,delta,speed,label)


func _think_neighbor(record: Dictionary, delta: float) -> void:
	_calm_walk(record,delta,["Hallo! Neu hier in der Gasse?","Schönes Wetter für einen Spaziergang.","Grüß dich! Alles gut bei dir?","Wenn du Zucker brauchst, einfach klingeln.","Pass auf dich auf, ja?","Die Kinder lieben den Park da hinten."],20.0,1.25,"Geht spazieren")


func _think_jogger(record: Dictionary, delta: float) -> void:
	record.data.pause = minf(float(record.data.pause),world.clock.seconds()+1.0)
	_calm_walk(record,delta,["Links vorbei! Danke!","Noch drei Runden!","Puh, morgen spür ich das."],18.0,3.0,"Joggt",7.0)


func _think_tourist(record: Dictionary, delta: float) -> void:
	_calm_walk(record,delta,["Entschuldigung, wo geht es zum Bahnhof?","Was für süße kleine Gassen!","Können Sie ein Foto von mir machen? Ach, ich hab gar kein Stativ.","Laut Karte ist hier eine Kirche. Laut Karte."],22.0,1.05,"Schaut sich um")


func _think_geek(record: Dictionary, delta: float) -> void:
	_calm_walk(record,delta,["Die Sonne ist heller als in der Vorschau.","Gibt es hier irgendwo WLAN?","Ich wollte nur kurz Energydrinks holen."],20.0,1.4,"Sucht WLAN")


func _think_crooked(record: Dictionary, delta: float) -> void:
	world.street_cops._think_crooked(record,delta)


# --- Mörder: sucht sich andere Leute aus. An den Spieler geht er nur, wenn der maskiert ist oder ihn angreift ---

func _prey(actor: Citizen) -> Citizen:
	var best: Citizen = null
	var gap := 26.0
	for body in get_tree().get_nodes_in_group("county_actor"):
		if body==actor or not body is Citizen or body.health<=0 or body.ko!=0 or body.uniform or not body.visible or not body.reports_to_police() or body.has_meta("psycho") or body.has_meta("cashier") or is_instance_valid(body.seated_car):
			continue
		var there: float = body.global_position.distance_to(actor.global_position)
		if there<gap and absf(body.global_position.y-actor.global_position.y)<1.5 and world.population._can_see(actor,body.global_position+Vector3.UP*1.1):
			gap = there
			best = body
	return best


func _think_psycho(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	var close: CharacterBody3D = world.extras.nearest_player(actor.global_position,16.0)
	if close and close.car_pose<0.03 and (actor.health<int(record.look.health) and actor.last_attacker==close.get_multiplayer_authority() \
		or world.crime.masked(close.get_multiplayer_authority()) and actor.global_position.distance_to(close.global_position)<6.0) and world.extras.sees(actor,close,16.0,true):
		data.phase = "duel"
		data.until = now+16.0
	match str(data.phase):
		"duel":
			if not close or now>float(data.until):
				data.phase = "calm"
				actor.response_look = Vector3.INF
				return
			_say(record,["Du siehst weich aus.","Bleib stehen. Es dauert nicht lang.","Schöne Maske. Meine ist besser."],7.0)
			actor.response_look = close.global_position
			var foot: Vector3 = close.global_position-Vector3.UP*0.85
			if actor.global_position.distance_to(foot)<1.5:
				_hit(record,close,17,0.95)
				world.extras.stand(record,delta,"Sticht zu")
			else:
				world.extras.go(record,delta,foot,4.9,"Jagt")
			return
		"hunt":
			var prey: Variant = data.get("prey")
			if not is_instance_valid(prey) or prey.health<=0 or prey.ko!=0 or now>float(data.until):
				data.phase = "flee" if is_instance_valid(prey) and prey.health<=0 else "calm"
				data.until = now+22.0
				data.next_hunt = now+randf_range(60.0,120.0)
				data.erase("escape")
				return
			actor.response_look = prey.global_position
			var gap: float = actor.global_position.distance_to(prey.global_position)
			if gap<1.35:
				if now>float(data.next):
					data.next = now+0.9
					actor.strike = 0.30
					world.extras.flash(record,8)
					prey.wound_power = 1
					prey.wound_point = prey.global_position+Vector3.UP*1.1
					prey.suffer(55,actor.global_position,0,1.4)
					world.population.scream(actor.global_position+Vector3.UP*1.2,0,22.0)
				world.extras.stand(record,delta,"Sticht zu")
			else:
				# Erst unauffällig hinterher, dann schnell.
				world.extras.go(record,delta,prey.global_position,1.7 if gap>9.0 else 4.6,"Passant" if gap>9.0 else "Jagt")
			return
		"flee":
			actor.response_look = Vector3.INF
			if now>float(data.until):
				data.phase = "calm"
				return
			world.extras.run_from(record,delta,close.global_position if close else actor.global_position-actor.global_basis.z,5.0,"Verschwindet")
			return
	if now>float(data.next_hunt):
		data.next_hunt = now+8.0
		var prey := _prey(actor)
		if prey and world.extras.nearest_player(actor.global_position,60.0):
			data.prey = prey
			data.phase = "hunt"
			data.until = now+25.0
	_wander(record,delta,1.2,record.look.title)


func _psycho_dead(_record: Dictionary, killer: int) -> void:
	if killer>0:
		world.market.reward(killer,300,25,"Mörder gestoppt")


# --- Prophet: steht herum und brüllt ---

func _think_prophet(record: Dictionary, delta: float) -> void:
	if _flees(record,delta):
		return
	if world.extras.nearest_player(record.actor.global_position,15.0):
		_say(record,["Das Ende ist nah! Der Bus auch! Linie drei!","Sie kontrollieren das Wetter! Und die Parkuhren!","Folgt dem Licht! Nein, dem anderen Licht!","Ich habe es gesehen! Es war eckig!"],5.5)
	record.data.pause = maxf(float(record.data.pause),world.clock.seconds()+0.2) if randf()<0.995 else 0.0
	_wander(record,delta,1.1,"Predigt")


# ---------------------------------------------------------------- Nerd: Laptop, Kameras und Drohne im eigenen Haus

func _nerd_home(site: Node3D) -> bool:
	return is_instance_valid(site) and not str(site.name).begins_with("row_") and str(site.get_meta("kind","")) in Property.HOMES and site.uses_generated_rooms() and not site.player_owned_layout and not site.get_meta("underground_bar",false) \
		and absi(hash([str(site.name),"nerd"]))%NERD_HOMES==0 and not world.property_owners.has(str(site.name))


func _find_nerds() -> void:
	for player in world.players.get_children():
		var site: Node3D = world.city.nearest_building(player.global_position,30.0)
		if site and _nerd_home(site) and not _nerds.has(str(site.name)) and int(_nerd_done.get(str(site.name),-1))!=world.clock.day_index():
			setup_nerd(site)
	for key in _nerds.keys():
		var home: Dictionary = _nerds[key]
		if not world.extras.nearest_player(home.at,80.0):
			_clear_nerd(key)
			if not multiplayer.get_peers().is_empty():
				_clear_nerd.rpc(key)


## Freier Platz im Erdgeschoss für Tisch und Stuhl.
func _free_spot(site: Node3D) -> Vector3:
	site.ensure_ground_room()
	var plan: Dictionary = site.generated_floor(0)
	if plan.is_empty():
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4,1.2,1.7)
	shape.shape = box
	shape.collision_mask = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([str(site.name),"platz"])
	for attempt in 70:
		var spec: Dictionary = plan.rooms[rng.randi_range(0,plan.rooms.size()-1)]
		if spec.use in ["stairs","garage","bath","hall"]:
			continue
		var rect: Rect2 = spec.rect.grow(-1.0)
		if not rect.has_area():
			continue
		var flat := Vector2(rng.randf_range(rect.position.x,rect.end.x),rng.randf_range(rect.position.y,rect.end.y))
		var at: Vector3 = site.to_global(Vector3(flat.x,site.floor_height(0),flat.y))
		shape.transform = Transform3D(site.global_basis.orthonormalized(),at+Vector3.UP*0.75)
		if space.intersect_shape(shape,1).is_empty():
			return at
	return Vector3.INF


func setup_nerd(site: Node3D) -> bool:
	var at := _free_spot(site)
	_nerd_done[str(site.name)] = world.clock.day_index()
	if not at.is_finite():
		return false
	var yaw: float = site.global_rotation.y
	_build_nerd(str(site.name),at,yaw)
	if not multiplayer.get_peers().is_empty():
		_build_nerd.rpc(str(site.name),at,yaw)
	var chair: Vector3 = at+Basis(Vector3.UP,yaw)*Vector3(0,0,0.55)
	var record: Dictionary = world.extras.spawn(&"nerd",chair,yaw,{"title":["Technik-Nerd","Hacker (sagt er)","Informatikstudent"].pick_random(),"seed":hash(site.name),
		"outfit":{&"shirt":&"black_hoodie",&"eyewear":&"round_glasses"}},{"home":str(site.name),"chair":chair,"yaw":yaw,"phase":"calm","next":0.0,"pause":0.0,"goal":chair})
	_nerds[str(site.name)].nerd = record.id
	return true


@rpc("authority","call_remote","reliable")
func _build_nerd(key: String, at: Vector3, yaw: float) -> void:
	if _nerds.has(key):
		return
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP,yaw),at)
	var wood := Props.material("#6b4a30")
	var dark := Props.material("#1b1d21",0.2,0.5)
	Props.box(root,Vector3(1.15,0.05,0.62),Vector3(0,0.74,-0.12),wood)
	for x in [-0.52,0.52]:
		Props.box(root,Vector3(0.05,0.72,0.56),Vector3(x,0.36,-0.12),wood)
	Props.solid_box(root,Vector3(1.15,0.10,0.62),Vector3(0,0.72,-0.12))
	Props.box(root,Vector3(0.44,0.06,0.42),Vector3(0,0.44,0.60),dark)
	Props.cylinder(root,0.03,0.42,Vector3(0,0.21,0.60),dark)
	# Laptop: kann man zerschießen.
	var laptop := StaticBody3D.new()
	laptop.collision_layer = 1
	laptop.collision_mask = 0
	laptop.position = Vector3(0,0.78,-0.14)
	laptop.set_meta("gadget",[key,"laptop"])
	root.add_child(laptop)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(0.38,0.28,0.30)
	hit.position.y = 0.12
	laptop.add_child(hit)
	Props.box(laptop,Vector3(0.36,0.02,0.24),Vector3(0,0,0.02),dark)
	var lid := Props.box(laptop,Vector3(0.36,0.24,0.012),Vector3(0,0.12,-0.12),dark)
	lid.rotation.x = -0.18
	var glow := Props.material("#45e0b0")
	glow.emission_enabled = true
	glow.emission = Color("#45e0b0")
	glow.emission_energy_multiplier = 1.6
	var screen := Props.box(laptop,Vector3(0.32,0.20,0.004),Vector3(0,0.12,-0.111),glow)
	screen.rotation.x = -0.18
	var cameras := []
	for i in 2:
		var camera := StaticBody3D.new()
		camera.collision_layer = 1
		camera.collision_mask = 0
		root.add_child(camera)
		var spot := _corner(site,at,i)
		camera.global_position = spot
		camera.look_at(Vector3(at.x,spot.y,at.z))
		camera.set_meta("mount_height",spot.y-at.y)
		camera.set_meta("rest",camera.rotation.y)
		camera.set_meta("gadget",[key,"camera%d" % i])
		var shell := CollisionShape3D.new()
		shell.shape = BoxShape3D.new()
		shell.shape.size = Vector3(0.22,0.18,0.28)
		camera.add_child(shell)
		Props.box(camera,Vector3(0.11,0.10,0.20),Vector3.ZERO,Props.material("#d9dde0"))
		Props.cylinder(camera,0.035,0.03,Vector3(0,0,-0.11),dark).rotation.x = PI*0.5
		var lamp := Props.box(camera,Vector3(0.02,0.02,0.02),Vector3(0.04,0.035,-0.10),glow)
		lamp.name = "Lampe"
		cameras.append(camera)
	var drone := StaticBody3D.new()
	drone.collision_layer = 1
	drone.collision_mask = 0
	drone.set_meta("mount_height",0.22)
	drone.set_meta("gadget",[key,"drone"])
	add_child(drone)
	drone.global_position = root.to_global(Vector3(0.95,0.12,0.25))
	drone.rotation.y = yaw
	var body := CollisionShape3D.new()
	body.shape = BoxShape3D.new()
	body.shape.size = Vector3(0.36,0.26,0.42)
	drone.add_child(body)
	Props.box(drone,Vector3(0.24,0.09,0.34),Vector3(0,0.02,0),Props.material("#e0762f"))
	for x in [-0.15,0.15]:
		for z in [-0.12,0.12]:
			var wheel := Props.cylinder(drone,0.065,0.05,Vector3(x,-0.05,z),dark)
			wheel.rotation.z = PI*0.5
	Props.cylinder(drone,0.012,0.16,Vector3(0,0.12,-0.06),dark)
	Props.box(drone,Vector3(0.09,0.07,0.09),Vector3(0,0.22,-0.06),Props.material("#d9dde0"))
	var eye := Props.box(drone,Vector3(0.045,0.035,0.01),Vector3(0,0.22,-0.108),glow)
	eye.name = "Lampe"
	_nerds[key] = {"root":root,"at":at,"yaw":yaw,"laptop":laptop,"cameras":cameras,"drone":drone,"nerd":-1,"broken":{},"on":true,"path":[],"to":drone.global_position,"seen":Vector3.INF,"look":0.0,"glow":glow}


## Ecke des Raums, in dem der Nerd sitzt, unter der Decke.
func _corner(site: Node3D, at: Vector3, index: int) -> Vector3:
	var plan: Dictionary = site.generated_floor(0)
	var local := site.to_local(at)
	var rooms: Array = plan.rooms.duplicate()
	rooms.sort_custom(func(a,b): return a.rect.get_center().distance_squared_to(Vector2(local.x,local.z))<b.rect.get_center().distance_squared_to(Vector2(local.x,local.z)))
	var rect: Rect2 = rooms[mini(index,rooms.size()-1)].rect.grow(-0.35)
	return site.to_global(Vector3(rect.position.x if index==0 else rect.end.x,site.floor_height(0)+2.15,rect.position.y if index==0 else rect.end.y))


@rpc("authority","call_remote","reliable")
func _clear_nerd(key: String) -> void:
	var home: Dictionary = _nerds.get(key,{})
	_nerds.erase(key)
	if home.is_empty():
		return
	home.root.queue_free()
	home.drone.queue_free()
	if multiplayer.is_server() and home.nerd>=0:
		world.extras.remove(home.nerd)


## Zusätzliche Augen für county_security.gd: [Knoten, Standort am Boden, Reichweite]
func watchers() -> Array:
	var found := []
	for home in _nerds.values():
		if not home.on:
			continue
		for i in 2:
			if not home.broken.has("camera%d" % i):
				var camera: Node3D = home.cameras[i]
				found.append([camera,camera.global_position-Vector3.UP*(float(camera.get_meta("mount_height"))-0.10),11.0])
		if not home.broken.has("drone"):
			found.append([home.drone,home.drone.global_position-Vector3.UP*0.02,9.0])
	return found


## Jemand hat auf ein Gerät geschossen (Host).
func break_gadget(node: Node3D) -> void:
	var mark: Array = node.get_meta("gadget")
	if not multiplayer.is_server() or not _nerds.has(mark[0]) or _nerds[mark[0]].broken.has(mark[1]):
		return
	_broken(mark[0],mark[1])
	if not multiplayer.get_peers().is_empty():
		_broken.rpc(mark[0],mark[1])
	var record: Dictionary = world.extras.all.get(_nerds[mark[0]].nerd,{})
	if not record.is_empty() and record.actor.health>0:
		_say(record,{"laptop":["MEIN LAPTOP! Sechs Jahre Spielstand!","NEIN! Kein Backup!"],"drone":["Rüdiger! Die haben Rüdiger erschossen!"]}.get(mark[1],["Hey! Die Kamera war teuer!"]),0.0)


@rpc("authority","call_remote","reliable")
func _broken(key: String, part: String) -> void:
	var home: Dictionary = _nerds.get(key,{})
	if home.is_empty():
		return
	home.broken[part] = true
	var node: Node3D = home.laptop if part=="laptop" else home.drone if part=="drone" else home.cameras[int(part.right(1))]
	Sounds.play_at(self,&"glass",node.global_position,22.0,-4.0,1.3)
	var burst: Array[Color] = [Color("#1b1d21"),Color("#1b1d21"),Color("#d9dde0"),Color("#45e0b0"),Color("#e0762f")]
	world.gore._burst(node.global_position,Vector3.UP,burst,0.035,3.0)
	node.rotation.z += 0.5
	node.rotation.x += 0.25
	node.collision_layer = 0
	_lights(home)


func _lights(home: Dictionary) -> void:
	home.glow.emission_energy_multiplier = 1.6 if home.on else 0.0
	home.glow.albedo_color = Color("#45e0b0") if home.on else Color("#20272a")


func _tick_gadgets(delta: float) -> void:
	for key in _nerds:
		var home: Dictionary = _nerds[key]
		var record: Dictionary = {}
		for candidate in world.extras.live():
			if candidate.kind==&"nerd" and candidate.actor.global_position.distance_squared_to(home.at)<900.0:
				record = candidate
				break
		# Ohne wachen Nerd am Laptop läuft nichts.
		var on: bool = not home.broken.has("laptop") and not record.is_empty() and record.actor.health>0 and not world.security.is_subdued(record.actor) and not record.actor.is_injured() \
			and record.actor.global_position.distance_to(home.at)<1.6 and record.actor.execution_pose.x<0.0
		if on!=home.on:
			home.on = on
			_lights(home)
		if not on:
			continue
		var now: float = world.clock.seconds()
		for i in 2:
			if not home.broken.has("camera%d" % i):
				home.cameras[i].rotation.y = float(home.cameras[i].get_meta("rest"))+sin(now*0.55+i*2.0)*0.7
		if home.broken.has("drone"):
			continue
		if multiplayer.is_server():
			_steer_drone(key,home,delta,now)
		else:
			home.drone.global_position = home.drone.global_position.lerp(home.to,1.0-exp(-8.0*delta))
			home.drone.rotation.y = lerp_angle(home.drone.rotation.y,home.look,1.0-exp(-8.0*delta))
	_drone_sync -= delta
	if multiplayer.is_server() and _drone_sync<=0.0 and not _nerds.is_empty() and not multiplayer.get_peers().is_empty():
		_drone_sync = 0.15
		for key in _nerds:
			_drone_at.rpc(key,_nerds[key].drone.global_position,_nerds[key].drone.rotation.y)


@rpc("authority","call_remote","unreliable")
func _drone_at(key: String, at: Vector3, yaw: float) -> void:
	if _nerds.has(key):
		_nerds[key].to = at
		_nerds[key].look = yaw


## Fährt zuerst dorthin, wo zuletzt jemand gesehen wurde, sonst Streife durch die Räume. Hören kann sie nichts.
func _steer_drone(key: String, home: Dictionary, delta: float, now: float) -> void:
	var site := world.city.get_node_or_null(NodePath(key)) as Node3D
	var drone: Node3D = home.drone
	if not site:
		# Das Haus ist gerade abgebaut (city_infill.gd).
		return
	for scores: Dictionary in world.security._suspicion.values():
		for watch: Dictionary in scores.values():
			if watch.get("camera",false) and watch.get("seen",false) and watch.has("suspect") and site.inside_footprint(watch.suspect,0.2) and absf(watch.suspect.y-home.at.y)<1.5 and (watch.at as Vector3).distance_to(home.at)<30.0:
				if not (home.seen as Vector3).is_finite() or home.seen.distance_to(watch.suspect)>1.2:
					home.seen = watch.suspect
					home.stare = 0.0
					home.path = _drone_route(site,drone.global_position,watch.suspect)
	if home.path.is_empty():
		if now<float(home.get("rest",0.0)):
			drone.rotation.y += sin(now*0.9)*delta*0.9
			return
		home.rest = now+randf_range(2.0,5.0)
		home.seen = Vector3.INF
		var goal: Vector3 = world.security._staff_spot(site,0,randi()%97,0)
		home.path = _drone_route(site,drone.global_position,goal)
		return
	var next: Vector3 = home.path[0]
	next.y = home.at.y+0.12
	var way := next-drone.global_position
	if way.length()<0.18:
		home.path.pop_front()
		return
	if (home.seen as Vector3).is_finite() and home.path.size()==1 and way.length()<1.5 and float(home.get("stare",0.0))<4.0:
		home.stare = float(home.get("stare",0.0))+delta
		# Vor den Füßen stehen bleiben: Direkt darunter sähe die Kamera niemanden mehr.
		drone.rotation.y = rotate_toward(drone.rotation.y,atan2(-way.x,-way.z),delta*4.2)
		return
	var yaw := atan2(-way.x,-way.z)
	drone.rotation.y = rotate_toward(drone.rotation.y,yaw,delta*4.2)
	if absf(angle_difference(drone.rotation.y,yaw))<0.7:
		drone.global_position = drone.global_position.move_toward(next,delta*(2.6 if (home.seen as Vector3).is_finite() else 1.3))


func _drone_route(site: Node3D, from: Vector3, to: Vector3) -> Array:
	var path := []
	for step in site.pursuit_route(from,Vector3(to.x,from.y,to.z)):
		if absf(step.p.y-from.y)<1.2:
			path.append(step.p)
	return path


func _think_nerd(record: Dictionary, delta: float) -> void:
	var data: Dictionary = record.data
	var actor: Citizen = record.actor
	var now: float = world.clock.seconds()
	if _flees(record,delta):
		return
	if actor.call_progress>=0.0:
		world.extras.stand(record,delta,"Ruft die Polizei")
		return
	if actor.global_position.distance_to(data.chair)>0.75:
		actor.response_look = Vector3.INF
		world.extras.go(record,delta,data.chair,1.8,"Zurück an den Rechner")
		return
	actor.global_position = data.chair
	actor.rotation.y = data.yaw
	actor.seated_at = data.chair
	actor.chair_hip_height = 0.52
	if world.extras.nearest_player(actor.global_position,7.0):
		_say(record,["Moment, letzte Runde!","Rüdiger, Patrouille starten!","Wer hat das WLAN angefasst?","Noch ein Kompilierfehler und ich werde Gärtner."],11.0)
	world.extras.stand(record,delta,["Zockt","Programmiert","Steuert die Drohne"][floori(now/9.0)%3],true)
