extends PanelContainer

const Catalog := preload("res://weapon_catalog.gd")
const Book := preload("res://encyclopedia.gd")
const Fleet := preload("res://county_garage_fleet.gd")
const Population := preload("res://county_population.gd")
const AMMO_ALIASES := ["primary_ammo", "secondary_ammo"]
const USAGE := "/give <item> <amount>  ·  /collector <Nummer>  ·  /fly <true|false>  ·  /noclip [an|aus]  ·  /godmode [an|aus]  ·  /full kit  ·  /time <day|night>  ·  /testsite  ·  /redesign  ·  /bar <house|stairs|enter|exit|cast|rotate|park [name]>  ·  /money <+/-Betrag> [Peer-ID]  ·  /spawn <fahrzeug|npc>  ·  /heist <go|inside|unlock|start|stage|alarm|boss|drill|cine|reset>  ·  /spielstand [liste|speichern|laden|neu|name|löschen]  ·  /zuneigung [figur|alle] [+/-Punkte|stufe 0-10]"
@onready var entry: LineEdit = $Fields/Entry
@onready var hint: Label = $Fields/Hint
@onready var history: Label = $Fields/History
var player
var choices := PackedStringArray()
var selected := 0
var give_choices := Catalog.item_ids()


func _ready() -> void:
	give_choices.append_array(PackedStringArray(AMMO_ALIASES))
	give_choices.sort()
	entry.text_changed.connect(_suggest)
	entry.text_submitted.connect(_submit)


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
	var candidates := PackedStringArray(["/give", "/collector", "/fly", "/noclip", "/godmode", "/full kit", "/fullkit", "/time", "/testsite", "/redesign", "/bar", "/money", "/spawn", "/heist", "/spielstand", "/zuneigung"])
	if not words.is_empty() and (words.size() > 1 or value.ends_with(" ")):
		prefix = words[0] + " "
		match words[0]:
			"/give": candidates = give_choices
			"/collector": candidates = PackedStringArray(range(1,Book.entries("Sammlerstücke").size()+1).map(func(n): return str(n)))
			"/bar": candidates = PackedStringArray(["house","stairs","enter","exit","cast","rotate","park"])
			"/spawn":
				candidates = PackedStringArray(Fleet.SPAWN_MODELS.keys()+Population.SPAWN_NPCS)
				if player and player.field_site.get_parent().heist:
					candidates.append("vesper_van")
			"/heist": candidates = PackedStringArray(["go","inside","unlock","start","stage","alarm","boss","drill","cine","reset"])
			"/time": candidates = PackedStringArray(["day","night"])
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
	for candidate in candidates:
		var completion := prefix + candidate
		if completion.begins_with(value.to_lower()):
			choices.append(completion)
	selected = 0
	_update_hint()


func _update_hint() -> void:
	hint.text = USAGE if choices.is_empty() else "%s    ↑↓ auswählen · Tab ergänzen" % choices[selected]


func handle_key(key: Key) -> bool:
	if choices.is_empty():
		return key == KEY_TAB
	match key:
		KEY_TAB: _fill(choices[selected] + " ")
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
	elif words.size()==1 and words[0]=="/redesign":
		var city: Node3D = player.field_site.get_parent().city
		if multiplayer.is_server():
			result = city.redesign_near(multiplayer.get_unique_id())
		else:
			city.request_redesign.rpc_id(1)
			result = "Neuaufbau beim Host angefragt."
	elif not words.is_empty() and words[0]=="/collector":
		result = _give_collector(words[1] if words.size()==2 else "")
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
	elif not words.is_empty() and words[0]=="/spawn":
		var model := words[1] if words.size()==2 else ""
		if model=="sport":
			model = "sportscar"
		elif model=="supercar":
			model = "rambo"
		elif model=="dealer":
			model = "shady_dealer"
		var heist: Node3D = player.field_site.get_parent().heist
		if model=="vesper_van" and heist:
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
	elif words.size() == 3 and words[0] == "/give":
		if not give_choices.has(words[1]):
			result = "Unbekanntes Item. /give eingeben und mit Tab ergänzen."
		elif not words[2].is_valid_int() or words[2].length() > 7 or words[2].to_int() < 1:
			result = "Menge: positive ganze Zahl (max. 9999999)"
		else:
			var amount := words[2].to_int()
			var item := StringName(words[1])
			if words[1] in AMMO_ALIASES:
				item = player.gear.ammo_for_slot(AMMO_ALIASES.find(words[1]))
			var quantity := mini(amount, 1) if Catalog.WEAPONS.has(item) else amount
			var accepted: int = player.gear.take_loot(item, quantity)
			result = "+%d %s" % [accepted, item]
			if accepted < amount:
				result += " (angefordert: %d)" % amount
	record_result(value.strip_edges(),result)
	_fill("/")


## Sammlerstück nach seiner Nummer im Reiter „Sammlerstücke“: ins Inventar und sofort freigeschaltet.
func _give_collector(number: String) -> String:
	var list := Book.entries("Sammlerstücke")
	var index := number.to_int()-1 if number.is_valid_int() else -1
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
