extends PanelContainer

const Catalog := preload("res://weapon_catalog.gd")
const Book := preload("res://encyclopedia.gd")
const Fleet := preload("res://county_garage_fleet.gd")
const Population := preload("res://county_population.gd")
const AMMO_ALIASES := ["primary_ammo", "secondary_ammo"]
const USAGE := "/give <Name> [Menge]  ·  /collector <Nummer oder Name>  ·  /fly <true|false>  ·  /noclip [an|aus]  ·  /godmode [an|aus]  ·  /full kit  ·  /time <day|night>  ·  /schießstand  ·  /geheim  ·  /tauchen  ·  /testsite  ·  /redesign  ·  /bar <house|stairs|enter|exit|cast|rotate|park [name]>  ·  /money <+/-Betrag> [Peer-ID]  ·  /spawn <fahrzeug|npc>  ·  /heist <go|inside|unlock|start|stage|alarm|boss|drill|cine|reset>  ·  /spielstand [liste|speichern|laden|neu|name|löschen]  ·  /enzyklopädie max  ·  /scpgenstart  ·  /zuneigung [figur|alle] [+/-Punkte|stufe 0-10]"
@onready var entry: LineEdit = $Fields/Entry
@onready var hint: Label = $Fields/Hint
@onready var history: Label = $Fields/History
var player
var choices := PackedStringArray()
var selected := 0
## Was man eintippt (Name aus dem Spiel, klein geschrieben) → Kennung des Gegenstands.
static var _items := {}
const CAR_NAMES := {"sedan":"limousine","sportscar":"sportwagen","offroad":"geländewagen","van":"transporter","bigvan":"großraumtransporter",
	"hatchback":"kleinwagen","wagon":"kombi","muscle":"muscle-car","helicopter":"hubschrauber","fighterjet":"kampfjet","motorbike":"motorrad","bicycle":"fahrrad",
	"military_jeep":"militärjeep","military_truck":"militärlaster","ambulance":"rettungswagen","fire_engine":"löschfahrzeug","tank":"panzer","military_helicopter":"militärhubschrauber","ambulance_helicopter":"rettungshubschrauber","news_helicopter":"nachrichtenhubschrauber","fire_helicopter":"löschhubschrauber"}


func _ready() -> void:
	_items = item_names()
	entry.text_changed.connect(_suggest)
	entry.text_submitted.connect(_submit)


## Name aus dem Spiel, wie man ihn in der Befehlszeile schreibt: klein, ohne Zusätze in Klammern und Sonderzeichen.
static func command_name(title: String) -> String:
	var plain := title.to_lower()
	var bracket := plain.find("(")
	if bracket>0:
		plain = plain.left(bracket)
	for mark in ["„","“","\"","·",",",":","’","'"]:
		plain = plain.replace(mark," ")
	return " ".join(plain.split(" ",false))


static func item_names() -> Dictionary:
	var result := {"primärmunition nachfüllen":"primary_ammo","sekundärmunition nachfüllen":"secondary_ammo"}
	for id in Catalog.item_ids():
		var name_of := command_name(str(Catalog.item(StringName(id)).get("name",id)))
		# Zwei Dinge mit gleichem Namen: Das zweite bekommt seine Kennung dahinter.
		result[name_of if not result.has(name_of) else "%s %s" % [name_of,id.replace("_"," ")]] = id
	return result


## Umlaute, Leerzeichen und Striche spielen beim Suchen keine Rolle.
static func _fold(text: String) -> String:
	var plain := text.to_lower()
	for pair in [["ä","ae"],["ö","oe"],["ü","ue"],["ß","ss"],["é","e"]]:
		plain = plain.replace(pair[0],pair[1])
	for mark in [" ","_","-",".","×"]:
		plain = plain.replace(mark,"")
	return plain


## Alle Treffer, in denen das Getippte irgendwo vorkommt: erst Namen, die so anfangen, dann Wortanfänge, dann der Rest.
## hidden: weitere Suchwörter je Treffer (die alten englischen Kennungen).
static func search(list: Array, typed: String, hidden := {}) -> PackedStringArray:
	var query := _fold(typed)
	var found := []
	for entry: String in list:
		var folded := _fold(entry)
		var score := -1
		if query.is_empty() or folded.begins_with(query):
			score = 0
		elif Array(entry.replace("-"," ").replace("_"," ").split(" ",false)).any(func(word): return _fold(word).begins_with(query)):
			score = 1
		elif query in folded:
			score = 2
		elif hidden.has(entry) and query in _fold(str(hidden[entry])):
			score = 3
		if score>=0:
			found.append([score,entry.length() if not query.is_empty() else 0,entry])
	found.sort()
	var result := PackedStringArray()
	for row in found:
		result.append(row[2])
	return result


## „dietrich 3“, „keilriemen stufe 2“ oder „ietri“ → [Kennung, Menge, Name]. Leer, wenn nichts passt.
static func read_item(text: String) -> Array:
	if _items.is_empty():
		_items = item_names()
	var plain := " ".join(text.to_lower().split(" ",false))
	var amount := 1
	var exact := func(value: String) -> String:
		for name_of: String in _items:
			if _fold(name_of)==_fold(value) or _fold(_items[name_of])==_fold(value):
				return name_of
		return ""
	var name_of: String = exact.call(plain)
	if name_of.is_empty():
		var words := plain.split(" ",false)
		if words.size()>1 and words[-1].is_valid_int():
			amount = words[-1].to_int()
			plain = " ".join(words.slice(0,-1))
			name_of = exact.call(plain)
	if name_of.is_empty() and not plain.is_empty():
		var hits := search(_items.keys(),plain,_items)
		name_of = hits[0] if not hits.is_empty() else ""
	return [_items[name_of],amount,name_of] if not name_of.is_empty() else []


static func car_key(typed: String) -> String:
	for key: String in CAR_NAMES:
		if _fold(CAR_NAMES[key])==_fold(typed):
			return key
	return typed


func open_for(local_player) -> void:
	player = local_player
	show()
	entry.grab_focus()
	_fill("/")


func _fill(value: String) -> void:
	entry.text = value
	entry.caret_column = value.length()
	_suggest(value)


func _suggest(value: String) -> void:
	var words := value.to_lower().split(" ", false)
	var prefix := ""
	var candidates := PackedStringArray(["/give", "/collector", "/fly", "/noclip", "/godmode", "/full kit", "/fullkit", "/time", "/testsite", "/redesign", "/bar", "/money", "/spawn", "/heist", "/spielstand", "/zuneigung", "/boss", "/home", "/intro", "/ereignis", "/weltxp", "/gasse", "/schießstand", "/geheim", "/tauchen", "/enzyklopädie", "/scpgenstart", "/kurogane", "/raid"])
	if not words.is_empty() and (words.size() > 1 or value.ends_with(" ")):
		prefix = words[0] + " "
		match words[0]:
			"/give":
				_suggest_item(value.substr(6))
				return
			"/collector": candidates = PackedStringArray(Book.entries("Sammlerstücke").map(func(id): return command_name(str(Catalog.item(id).name))))
			"/bar": candidates = PackedStringArray(["house","stairs","enter","exit","cast","rotate","park"])
			"/spawn":
				candidates = PackedStringArray(Fleet.SPAWN_MODELS.keys().map(func(key): return CAR_NAMES.get(key,key))+Population.SPAWN_NPCS+["rennfahrer"])
				if player and player.field_site.get_parent().heist:
					candidates.append("vesper_van")
			"/heist": candidates = PackedStringArray(["go","inside","unlock","start","stage","alarm","boss","drill","cine","reset"])
			"/boss": candidates = PackedStringArray(["zufall"]+preload("res://bosses.gd").PEOPLE.keys().map(func(id): return str(id)))
			"/time": candidates = PackedStringArray(["day","night"])
			"/ereignis": candidates = PackedStringArray(preload("res://county_events.gd").KINDS.keys())
			"/kurogane": candidates = PackedStringArray(["hin","schläger","bär","käfig","pass","glut","stile"])
			"/enzyklopädie": candidates = PackedStringArray(["max"])
			"/raid": candidates = PackedStringArray(["diebe","bande"])
			"/weltxp": candidates = PackedStringArray(["0","50","120","320"])
			"/gasse": candidates = PackedStringArray(player.field_site.get_parent().alleys.talk.keys().filter(func(key): return not player.field_site.get_parent().alleys.talk[key].get("event",false)))
			"/spielstand": candidates = PackedStringArray(["liste","speichern","laden","neu","name","löschen"])
			"/zuneigung":
				var cast = player.field_site.get_parent().bar.cast if player else null
				candidates = PackedStringArray(["alle"])
				if cast:
					var ids: Array = cast.characters.keys()
					ids.sort()
					candidates.append_array(PackedStringArray(ids))
				if words.size()>=2 and (words.size()>2 or value.ends_with(" ")):
					prefix = words[0]+" "+words[1]+" "
					candidates = PackedStringArray(["+100","-100","stufe 1","stufe 5","stufe 10","stufe 0"])
			"/fly": candidates = PackedStringArray(["true", "false"])
			"/full": candidates = PackedStringArray(["kit"])
			"/noclip", "/godmode": candidates = PackedStringArray(["an", "aus", "on", "off", "true", "false"])
			_: candidates.clear()
	choices.clear()
	# Nicht nur Anfänge: „/llec“ findet /collector.
	var typed := value.to_lower().substr(prefix.length()).trim_prefix("/")
	for hit in search(Array(candidates),typed):
		choices.append(prefix+hit)
	selected = 0
	_update_hint()


func _suggest_item(typed: String) -> void:
	choices.clear()
	selected = 0
	var words := typed.strip_edges().split(" ",false)
	var amount := "1"
	var query := typed
	# Hinten steht schon eine Menge: nur den Namen suchen, außer die Zahl gehört dazu („Stufe 2“).
	if words.size()>1 and words[-1].is_valid_int() and search(_items.keys(),typed,_items).is_empty():
		amount = words[-1]
		query = " ".join(words.slice(0,-1))
	for hit in search(_items.keys(),query,_items):
		choices.append("/give %s %s" % [hit,amount])
	_update_hint()


func _update_hint() -> void:
	hint.text = USAGE if choices.is_empty() else "%s    ↑↓ auswählen · Tab ergänzen" % choices[selected]


func handle_key(key: Key) -> bool:
	if choices.is_empty():
		return key == KEY_TAB
	match key:
		KEY_TAB: _fill(choices[selected] + ("" if choices[selected].begins_with("/give ") else " "))
		KEY_UP, KEY_DOWN:
			selected = posmod(selected + (1 if key == KEY_DOWN else -1), choices.size())
			_update_hint()
		_: return false
	return true


func _submit(value: String) -> void:
	var words := value.strip_edges().to_lower().split(" ", false)
	var result := USAGE
	if words.size()==1 and words[0]=="/testsite":
		var security = player.field_site.get_parent().security
		if multiplayer.is_server():
			result = "Testgebäude: Schwierigkeit 2,5" if security.test_site(multiplayer.get_unique_id()) else "Kein Testgebäude in Reichweite."
		else:
			security.request_test_site.rpc_id(1)
			result = "Testgebäude beim Host angefragt."
	elif words.size()==1 and words[0] in ["/schießstand","/schiessstand","/schiesstand","/range"]:
		result = player.field_site.toggle_range(player)
	elif not words.is_empty() and words[0]=="/geheim":
		# Zum Testen: vor die Metalltür. Der Code steht dabei.
		var secret: Node3D = player.field_site.get_parent().secret
		player.teleport_on_foot(secret.door+Basis(Vector3.UP,secret.door_yaw)*Vector3(0,0.95,1.7))
		player._view_yaw = secret.door_yaw
		player.rotation.y = secret.door_yaw
		player._sync_cameras()
		result = "Metalltür in der Gasse. Code: %s" % secret.code
	elif not words.is_empty() and words[0] in ["/enzyklopädie","/enzyklopaedie","/encyclopedia"]:
		if words.size()>1 and words[1]=="max":
			preload("res://bestiary.gd").complete()
			result = "Enzyklopädie vollständig. Alles lässt sich ansehen."
		else:
			result = "/enzyklopädie max  ·  schaltet alle Einträge in diesem Spielstand frei"
	elif words.size()==1 and words[0]=="/scpgenstart":
		result = player.field_site.get_parent().facility.quick_start(player)
	elif not words.is_empty() and words[0]=="/tauchen":
		# Zum Testen: ans Hafenbecken der Unterstadt, mit Brille und Luftflasche im Gepäck.
		player.field_site.get_parent().undercity.show_dock(player)
		for item in [&"dive_mask",&"air_tank"]:
			if player.gear.inventory.count(item)==0 and not item in player.gear.outfit.values():
				player.gear.take_loot(item,1)
		result = "Hafenbecken. Taucherbrille und Luftflasche liegen im Inventar (Kleidung & Ausrüstung)."
	elif words.size()==1 and words[0]=="/redesign":
		var city: Node3D = player.field_site.get_parent().city
		if multiplayer.is_server():
			result = city.redesign_near(multiplayer.get_unique_id())
		else:
			city.request_redesign.rpc_id(1)
			result = "Neuaufbau beim Host angefragt."
	elif not words.is_empty() and words[0]=="/collector":
		result = _give_collector(" ".join(words.slice(1)))
	elif words.size()==2 and words[0]=="/bar" and words[1] in ["house","stairs","enter","exit","cast","rotate","park"]:
		result = player.field_site.get_parent().bar.debug(words[1],player)
	elif words.size()==3 and words[0]=="/bar" and words[1]=="park":
		result = player.field_site.get_parent().bar.debug("park",player,words[2])
	elif not words.is_empty() and words[0]=="/zuneigung":
		var cast = player.field_site.get_parent().bar.cast
		result = cast.cheat_affection(words.slice(1)) if cast else "Die Bar-Figuren fehlen."
	elif not words.is_empty() and words[0]=="/spielstand":
		result = player.field_site.get_parent().save_command(words.slice(1),value)
	elif not words.is_empty() and words[0]=="/heist":
		var heist: Node3D = player.field_site.get_parent().heist
		result = heist.debug(words.slice(1),player) if heist else "Das Zentralamt-Paket fehlt."
	elif not words.is_empty() and words[0] in ["/ereignis","/weltxp","/gasse","/kurogane"]:
		result = _world_command(words)
	elif words.size()==1 and words[0]=="/intro":
		if not multiplayer.get_peers().is_empty():
			result = "Das Intro gibt es nur allein."
		else:
			player.field_site.get_parent().intro.start.call_deferred()
			result = "Alles auf Anfang …"
	elif not words.is_empty() and words[0]=="/raid":
		var home_world: Node3D = player.field_site.get_parent()
		var own: Array = home_world.staff.homes(multiplayer.get_unique_id())
		var inside: String = home_world.furniture.home_for(multiplayer.get_unique_id())
		if words.size()!=2 or words[1] not in ["diebe","bande"]:
			result = "/raid diebe  ·  /raid bande"
		elif not multiplayer.is_server():
			result = "Das kann nur der Host."
		elif own.is_empty():
			result = "Du hast kein Haus."
		else:
			result = "Sie sind unterwegs." if home_world.raids.start(inside if inside!="" else own.back(),"thief" if words[1]=="diebe" else "gang") else "Dort läuft schon ein Überfall."
	elif words.size()==1 and words[0]=="/home":
		result = player.field_site.get_parent().go_home(player)
	elif not words.is_empty() and words[0]=="/boss":
		var gangs: Node3D = player.field_site.get_parent().gangs
		var known: Dictionary = preload("res://bosses.gd").PEOPLE
		if words.size()!=2 or words[1]!="zufall" and not known.has(StringName(words[1])):
			result = "/boss zufall  ·  "+"  ·  ".join(known.keys())
		elif not multiplayer.is_server():
			result = "Das kann nur der Host."
		else:
			result = gangs.cheat_boss(StringName(words[1]),player)
	elif not words.is_empty() and words[0]=="/spawn":
		var model := car_key(words[1]) if words.size()==2 else ""
		if model=="sport":
			model = "sportscar"
		elif model=="supercar":
			model = "rambo"
		elif model=="dealer":
			model = "shady_dealer"
		var heist: Node3D = player.field_site.get_parent().heist
		if words.size()==2 and words[1]=="rennfahrer":
			if multiplayer.is_server():
				player.field_site.get_parent().population.road_traffic.call_racer = true
				result = "Ein Rennfahrer ist unterwegs. Halte neben ihm an und drück %s." % preload("res://keybindings.gd").display_name(&"race_challenge")
			else:
				result = "Das kann nur der Host."
		elif model=="vesper_van" and heist:
			result = heist.spawn_van_preview(player)
		elif not Fleet.SPAWN_MODELS.has(model) and model not in Population.SPAWN_NPCS:
			result = "Fahrzeug oder NPC: " + ", ".join(Fleet.SPAWN_MODELS.keys()+Population.SPAWN_NPCS)
		else:
			var fleet = player.field_site.get_parent().population.fleet
			if multiplayer.is_server():
				result = fleet.cheat_spawn(multiplayer.get_unique_id(),model)
			else:
				fleet.request_cheat_spawn.rpc_id(1,model)
				result = "%s beim Host angefragt." % model
	elif words.size() in [2,3] and words[0]=="/money":
		var amount := words[1].to_int()
		var world: Node3D = player.field_site.get_parent()
		var market: Node3D = world.market
		var peer := multiplayer.get_unique_id() if words.size()==2 else words[2].to_int()
		if not words[1].is_valid_int() or words[1].length()>8 or abs(amount)>9999999 or amount==0:
			result = "Gib einen Betrag von -9999999 bis +9999999 ein."
		elif not multiplayer.is_server():
			result = "Der Host kann das Konto mit /money ändern."
		elif words.size()==3 and (not words[2].is_valid_int() or not world.players.has_node(str(peer))):
			result = "Peer-ID gehört zu keinem Spieler dieser Sitzung."
		else:
			var wallet: Dictionary = market.account(peer)
			wallet.money = maxi(0,int(wallet.money)+amount)
			market._publish(peer,wallet)
			result = "Kontostand: $%d" % wallet.money
	elif not words.is_empty() and words[0]=="/godmode":
		if words.size()==1:
			result = player.set_godmode(not player.godmode)
		elif words.size()==2 and words[1] in ["an","aus","on","off","true","false"]:
			result = player.set_godmode(words[1] in ["an","on","true"])
		else:
			result = "/godmode [an|aus]"
	elif words==PackedStringArray(["/full","kit"]) or words==PackedStringArray(["/fullkit"]):
		result = player.gear.give_full_kit()
	elif not words.is_empty() and words[0]=="/noclip":
		if words.size()==1:
			result = player.set_noclip(not player.noclip)
		elif words.size()==2 and words[1] in ["an","aus","on","off","true","false"]:
			result = player.set_noclip(words[1] in ["an","on","true"])
		else:
			result = "/noclip [an|aus]"
	elif words.size() == 2 and words[0] == "/fly" and words[1] in ["true", "false"]:
		player.flying = words[1] == "true"
		player.velocity = Vector3.ZERO
		result = "Flugmodus: " + words[1]
	elif words.size() == 2 and words[0] == "/time" and words[1] in ["day","night"]:
		var clock = player.field_site.get_parent().clock
		if multiplayer.is_server():
			clock.set_period(words[1])
		else:
			clock.set_period.rpc_id(1,words[1])
		result = "Tageszeit: " + words[1]
	elif words.size()>=2 and words[0]=="/give":
		var wanted := read_item(value.strip_edges().substr(6))
		if wanted.is_empty():
			result = "Das gibt es nicht. Tippe einen Teil vom Namen, Tab ergänzt."
		elif int(wanted[1])<1 or int(wanted[1])>9999999:
			result = "Menge: positive ganze Zahl (max. 9999999)"
		else:
			var amount: int = wanted[1]
			var item := StringName(wanted[0])
			if wanted[0] in AMMO_ALIASES:
				item = player.gear.ammo_for_slot(AMMO_ALIASES.find(wanted[0]))
			var quantity := mini(amount, 1) if Catalog.WEAPONS.has(item) else amount
			var accepted: int = player.gear.take_loot(item, quantity)
			result = "+%d %s" % [accepted, Catalog.item(item).get("name",item)]
			if accepted < amount:
				result += " (angefordert: %d)" % amount
	record_result(value.strip_edges(),result)
	_fill("/")


## Sammlerstück nach seiner Nummer im Reiter „Sammlerstücke“: ins Inventar und sofort freigeschaltet.
func _give_collector(number: String) -> String:
	var list := Book.entries("Sammlerstücke")
	var index := number.to_int()-1 if number.is_valid_int() else -1
	if index<0 and not number.is_empty():
		var titles := list.map(func(id): return command_name(str(Catalog.item(id).name)))
		var hits := search(titles,number)
		index = titles.find(hits[0]) if not hits.is_empty() else -1
	if index<0 or index>=list.size():
		var names := PackedStringArray()
		for i in list.size():
			names.append("%d = %s" % [i+1,Catalog.item(list[i]).name])
		return "/collector <Nummer>:  "+"  ·  ".join(names)
	var id := list[index]
	var title := str(Catalog.item(id).name)
	Book.find(id)
	if Catalog.KEEPSAKES.has(id):
		player.field_site.get_parent().market.unlock_keepsake(id)
	if player.gear.inventory.count(id)>0 or id in player.gear.outfit.values():
		return "%s freigeschaltet, hast du schon dabei." % title
	if player.gear.receive_stack(id,1,{})==0:
		return "%s freigeschaltet, aber im Inventar ist kein Platz." % title
	return "%s erhalten und freigeschaltet." % title


func record_result(command: String, result: String) -> void:
	var lines := history.text.split("\n", false)
	lines.append(command+"   →   "+result)
	history.text = "\n".join(lines.slice(maxi(0,lines.size()-3)))


## Zum Testen: /ereignis <art>, /weltxp <Stand>, /gasse <Szene>. Nur der Host.
func _world_command(words: PackedStringArray) -> String:
	var world: Node3D = player.field_site.get_parent()
	if not multiplayer.is_server():
		return "Das geht nur beim Host."
	match words[0]:
		"/kurogane":
			return world.kuro.cheat(words[1] if words.size()>1 else "",player)
		"/ereignis":
			var kinds: Dictionary = preload("res://county_events.gd").KINDS
			var kind: String = words[1] if words.size()>1 else str(kinds.keys().pick_random())
			if not kinds.has(kind):
				return "/ereignis "+" · ".join(kinds.keys())
			return "Ereignis: %s (★ auf der Karte)" % kinds[kind][0] if world.events.start(kind,player.global_position)>0 else "Hier ist keine Gasse in der Nähe."
		"/weltxp":
			if words.size()<2 or not words[1].is_valid_int():
				return "/weltxp <Stand>, Stufe 1 ab 120, Stufe 2 ab 320"
			world.world_xp.restore(int(words[1]))
			if not multiplayer.get_peers().is_empty():
				world.world_xp._receive.rpc(world.world_xp.points,0,"")
			return "Welt-XP: %d · Stufe %d" % [world.world_xp.points,world.world_xp.level()]
	if words.size()<2 or not world.alleys.talk.has(words[1]):
		return "/gasse <Szene>"
	if world.alleys._grid.is_empty():
		world.alleys._index()
	var spot: Array = world.events._place(player.global_position,4.0,40.0,2.0)
	if spot.is_empty():
		return "Hier ist keine Gasse in der Nähe."
	world.alleys.stage(words[1],spot)
	return "Szene %s steht %d m entfernt." % [words[1],roundi(Vector2(float(spot[0])-player.global_position.x,float(spot[1])-player.global_position.z).length())]
