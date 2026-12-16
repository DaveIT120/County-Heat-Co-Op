extends Node3D
## Figuren der Underground Bar: Vesper (immer da) und täglich drei von fünf Händlerinnen.
## Rosalie behandelt Spieler mit dem Namen Dowompi als „Darling“.
## Der Host entscheidet über Aufträge, Drinks und Geschenke; Gäste erhalten den Stand per RPC.
## Entfernen: den Ordner bar_cast/ löschen. Die Bar lädt das Paket nur, wenn es existiert.

const C := preload("res://underground_bar_config.gd")
const P := preload("res://prop_mesh.gd")
const Pack := preload("res://bar_cast/cast_pack.gd")
const Member := preload("res://bar_cast/cast_member.gd")
const Property := preload("res://property_profile.gd")
const Valuables := preload("res://city_valuables.gd")
const Sounds := preload("res://field_audio.gd")
const Bindings := preload("res://keybindings.gd")
const Drinks := preload("res://bar_cast/bar_drinks.gd")
const Affection := preload("res://bar_cast/cast_affection.gd")
const Disguise := preload("res://bar_cast/cast_disguise.gd")
const SPOOK_REACH := 2.6
const DISGUISE_RANGE := 70.0

const OFFERS_PER_DEALER := 2
const TALK_REACH := 4.2
const DRINK_PRICE := 20
const GIFT := 150
const TARGET_KINDS := ["house","villa","terrace"]

var world: Node3D
var rooms: Node3D
var characters := {}
var owner_id := ""
## Figur mit DARLING = true (Rosalie): nur sie behandelt Dowompi als Darling.
var darling_id := ""
var dealer_ids: Array[String] = []
var members := {}
var dialog: PanelContainer
## Synchronisierter Zustand (Host ist maßgeblich).
var offers := {}
var active: Dictionary = {}
var darlings: Array = []
var gifts := {}
var shift := 0
## Figuren laufen nach Tagesablauf herum (für Tests abschaltbar).
var wander := true
var _roster_key := -1
var _applied: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _tick := 0.0
var _speaker := ""
var _line := ""
var _spoken := ""
const Voice := preload("res://voice_bank.gd")
var _title: Label
var _quote: Label
var _status: Label
var _list: VBoxContainer
var _options: HFlowContainer
var drinks: Node3D
var _menu := false
var _bond_view := false
var _bond_label: Label
## Händlerinnen ohne Schicht sitzen verkleidet in Parks. vanished: id -> Spieltag der Rauchbombe.
var disguised := {}
var vanished := {}
var _spook_scan := 0.0
var _disguise_key := -999
## Zuneigung der Figuren zum lokalen Spieler (lokal pro Profil gespeichert).
var affection := Affection.new()


func setup(host: Node3D, bar_rooms: Node3D) -> void:
	world = host
	rooms = bar_rooms
	_rng.randomize()
	for character in Pack.load_all():
		characters[str(character.ID)] = character
		if character.get("DARLING")==true:
			darling_id = character.ID
		if character.ROLE=="owner":
			owner_id = character.ID
		else:
			dealer_ids.append(character.ID)
	dealer_ids.sort()
	_dress_lounge(rooms.rooms["E Lounge"])
	if not owner_id.is_empty():
		_spawn(owner_id, Pack.OWNER_SPOT)
	_spawn_roster()
	_build_dialog()
	drinks = Drinks.new()
	add_child(drinks)
	drinks.setup(self, world)


# --- Figuren und Tagesrotation --------------------------------------------------

func day() -> int:
	var clock: Node = world.get("clock")
	return (clock.day_index() if clock else 0)+shift


## Die heutigen Händlerinnen in Platz-Reihenfolge. Hängt nur vom Spieltag ab, daher sehen
## Host und Gast ohne Abstimmung dieselbe Besetzung.
func roster(for_day := day()) -> Array[String]:
	var pool: Array[String] = dealer_ids.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bar_cast_%d" % for_day)
	for i in range(pool.size()-1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	return pool.slice(0, mini(Pack.DEALERS_PER_DAY, mini(pool.size(), Pack.DEALER_SPOTS.size())))


func _spawn_roster() -> void:
	_roster_key = day()
	for id in members.keys():
		if id!=owner_id:
			_despawn(id)
	var today := roster(_roster_key)
	for i in today.size():
		_spawn(today[i], Pack.DEALER_SPOTS[i])
	if multiplayer.is_server() and not offers.is_empty():
		offers.clear()
		_publish()
	if is_instance_valid(dialog) and dialog.visible and not members.has(_speaker):
		world._show_panel(null)
	_spawn_disguises()


## Verkleidete Händlerinnen auf Parkbänken. Bank und Tätigkeit folgen nur aus Tag und Name,
## damit Host und Gäste dieselbe Stadt sehen.
func _spawn_disguises() -> void:
	for id in disguised.keys():
		var node: Node3D = disguised[id]
		if is_instance_valid(node) and not node.gone:
			node.queue_free()
	disguised.clear()
	if not is_inside_tree():
		return
	var seats: Array = get_tree().get_nodes_in_group("park_seat").filter(func(seat): return seat is Node3D and seat.is_inside_tree())
	if seats.is_empty():
		return
	_disguise_key = _roster_key
	seats.sort_custom(func(a: Node3D, b: Node3D):
		var pa := a.global_position.snappedf(0.01)
		var pb := b.global_position.snappedf(0.01)
		return pa.x<pb.x or (pa.x==pb.x and pa.z<pb.z))
	var today := roster(_roster_key)
	var taken := {}
	for id in dealer_ids:
		if id in today or int(vanished.get(id, -1))==_roster_key:
			continue
		var index := absi(hash([id, _roster_key, "park"]))%seats.size()
		while taken.has(index) and taken.size()<seats.size():
			index = (index+1)%seats.size()
		taken[index] = true
		var node := Disguise.new()
		add_child(node)
		node.setup(characters[id], seats[index], -1.0 if absi(hash([id, "side"]))%2==0 else 1.0)
		disguised[id] = node


func disguise_of(id: String) -> Node3D:
	return disguised.get(id)


@rpc("any_peer","call_remote","reliable")
func _request_spook(id: String) -> void:
	if not multiplayer.is_server():
		return
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_remote_sender_id()))
	var node: Node3D = disguised.get(id)
	if player and node and player.global_position.distance_to(node.global_position)<SPOOK_REACH+2.5:
		_spook(id)


## Host: Rauchbombe zünden und allen mitteilen.
func _spook(id: String) -> void:
	if not disguised.has(id):
		return
	vanished[id] = _roster_key
	_poof(id)
	if not multiplayer.get_peers().is_empty():
		_poof.rpc(id)


@rpc("authority","call_remote","reliable")
func _poof(id: String) -> void:
	vanished[id] = _roster_key
	var node: Node3D = disguised.get(id)
	disguised.erase(id)
	if not is_instance_valid(node):
		return
	node.vanish()
	var viewer: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id())) if world.players else null
	if viewer and viewer.global_position.distance_to(node.global_position)<14.0:
		var name_text: String = characters[id].NAME
		_notice("Puff! Die Frau auf der Bank war %s – weg in einer Rauchwolke." % name_text if id!=darling_id or not is_darling(multiplayer.get_unique_id())
			else "%s zwinkert dir zu, Darling – und verschwindet in einer pinken Rauchwolke." % name_text)


@rpc("authority","call_remote","reliable")
func _receive_vanished(next: Dictionary) -> void:
	vanished = next.duplicate()
	_spawn_disguises()


func _tick_disguises(delta: float, players: Array) -> void:
	for id in disguised.keys():
		var node: Node3D = disguised[id]
		if not is_instance_valid(node):
			disguised.erase(id)
			continue
		var close := false
		for player: Node3D in players:
			if player.global_position.distance_squared_to(node.global_position)<DISGUISE_RANGE*DISGUISE_RANGE:
				close = true
		if close:
			node.tick(delta, players)
	_spook_scan -= delta
	if not multiplayer.is_server() or _spook_scan>0.0:
		return
	_spook_scan = 0.2
	for id in disguised.keys():
		var node: Node3D = disguised[id]
		for player: Node3D in players:
			if is_instance_valid(node) and player.global_position.distance_to(node.global_position)<SPOOK_REACH:
				_spook(id)
				break


func _spawn(id: String, spot: Array) -> void:
	var member := Member.new()
	member.setup(characters[id], spot, rooms)
	members[id] = member


func _despawn(id: String) -> void:
	var member: Node3D = members.get(id)
	members.erase(id)
	if is_instance_valid(member):
		member.get_parent().remove_child(member)
		member.queue_free()


func member(id: String) -> Node3D:
	return members.get(id)


func present_names() -> String:
	var names: Array[String] = []
	for id in roster():
		names.append(str(characters[id].NAME))
	if names.size()<=1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size()-1))+" und "+names[-1]


func _process(delta: float) -> void:
	# Lippen der sprechenden Figur folgen der Stimme.
	if Voice.speaking(self):
		var talker: Node3D = members.get(_speaker)
		if is_instance_valid(talker) and is_instance_valid(talker.body) and is_instance_valid(talker.body.face):
			talker.body.face.talk = Voice.level(self)
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.5
		if day()!=_roster_key:
			_spawn_roster()
		elif _disguise_key!=_roster_key:
			_spawn_disguises()
	var players: Array = world.players.get_children() if world.players else []
	_tick_disguises(delta, players)
	var viewer: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id())) if world.players else null
	if viewer==null or not world.bar.contains(viewer.global_position):
		return
	var clock: Node = world.get("clock")
	var now: float = clock.seconds() if clock else float(Time.get_ticks_msec())/1000.0
	var talking := dialog.visible
	for id in members:
		var figure: Node3D = members[id]
		figure.wander = wander
		figure.frozen = talking and id==_speaker
		figure.tick(delta, players, now)


func _dress_lounge(room: Node3D) -> void:
	var table := Vector3(-1.10,0,0.30)
	var top := table+Vector3.UP*0.43
	rooms._box(room,top,Vector3(0.50,0.05,0.90),C.WALNUT,true)
	for x in [-0.20,0.20]:
		for z in [-0.38,0.38]:
			rooms._rod(room,table+Vector3(x,0,z),table+Vector3(x,0.41,z),0.022,C.TIMBER)
	var surface := top+Vector3.UP*0.025
	P.cylinder(room,0.034,0.09,surface+Vector3(-0.13,0.045,0.30),rooms.mat(C.GLASS,0.4))
	P.cylinder(room,0.029,0.035,surface+Vector3(-0.13,0.02,0.30),rooms.mat("#9a5a1e",0.2,0.25))
	P.cylinder(room,0.045,0.20,surface+Vector3(-0.15,0.10,0.15),rooms.mat(C.BOTTLES[0],0.3))
	P.cylinder(room,0.016,0.08,surface+Vector3(-0.15,0.24,0.15),rooms.mat(C.BOTTLES[0],0.3))
	rooms._box(room,surface+Vector3(0.06,0.012,0.05),Vector3(0.065,0.024,0.095),C.CREAM)
	for i in 3:
		rooms._box(room,surface+Vector3(0.14,0.003+i*0.002,0.10),Vector3(0.065,0.002,0.095),C.WHITE_TILE,false,0.35*(i-1))
	rooms._box(room,surface+Vector3(-0.04,0.008,-0.22),Vector3(0.24,0.016,0.32),C.RED_DARK,false,0.12)
	var label := Label3D.new()
	label.text = "AUFTRÄGE"
	label.font_size = 26
	label.pixel_size = 0.0016
	label.modulate = Color(C.CREAM)
	room.add_child(label)
	label.position = surface+Vector3(-0.04,0.018,-0.22)
	label.rotation = Vector3(-PI*0.5,0.12-PI*0.5,0)
	P.cylinder(room,0.05,0.025,surface+Vector3(0.12,0.012,-0.30),rooms.mat(C.STEEL,0.4))
	rooms._lantern(room,table+Vector3(0,2.30,0),C.WARM,true)
	rooms._set_render_layer(room)


# --- Darling ---------------------------------------------------------------------

static func is_darling_name(value: String) -> bool:
	return value.strip_edges().to_lower()==Pack.DARLING_NAME


func is_darling(peer: int) -> bool:
	return darlings.has(peer)


func darling_present() -> bool:
	return not darlings.is_empty()


func _scan_darlings() -> Array:
	var found := []
	for player in world.players.get_children():
		var look: Variant = player.get("appearance")
		if look is Dictionary and is_darling_name(str(look.get("name",""))):
			found.append(int(str(player.name)))
	return found


# --- Dialog und Aktionen -------------------------------------------------------

func prompt(action: StringName) -> String:
	if str(action).begins_with("bar_cast_disguise_"):
		return "[%s] Die Frau auf der Bank ansprechen" % Bindings.display_name(&"interact")
	var id := str(action).trim_prefix("bar_cast_")
	var character: GDScript = characters.get(id)
	return "[%s] Mit %s sprechen" % [Bindings.display_name(&"interact"), character.NAME] if character else ""


func open(action: StringName, player: Node3D) -> void:
	if str(action).begins_with("bar_cast_disguise_"):
		var hidden := str(action).trim_prefix("bar_cast_disguise_")
		if multiplayer.is_server():
			var node: Node3D = disguised.get(hidden)
			if node and is_instance_valid(player) and player.global_position.distance_to(node.global_position)<SPOOK_REACH+2.5:
				_spook(hidden)
		else:
			_request_spook.rpc_id(1, hidden)
		return
	var id := str(action).trim_prefix("bar_cast_")
	var figure: Node3D = members.get(id)
	if not figure or not is_instance_valid(player) or player.global_position.distance_to(figure.global_position)>TALK_REACH:
		return
	if is_instance_valid(drinks) and drinks.playing():
		return
	_menu = false
	_bond_view = false
	if affection.profile!=_progress_key():
		affection.load_for(_progress_key())
	_speaker = id
	if multiplayer.is_server():
		darlings = _scan_darlings()
	_line = _greeting(id)
	_spoken = ""
	request(&"open", id)
	world._show_panel(dialog)
	_refresh()


func _pick(id: String, key: String) -> String:
	var lines: Array = characters[id].LINES.get(key, [])
	return str(lines[_rng.randi()%lines.size()]) if not lines.is_empty() else ""


func _greeting(id: String) -> String:
	var me := multiplayer.get_unique_id()
	if id==darling_id and is_darling(me):
		return _pick(id, "greet_darling")
	if darling_present() and not is_darling(me) and _rng.randf()<0.6:
		return _pick(id, "greet_with_darling")
	return _pick(id, "greet")


func request(action: StringName, id: String, index := -1) -> void:
	if multiplayer.is_server():
		_handle(multiplayer.get_unique_id(), action, id, index)
	else:
		_request.rpc_id(1, action, id, index)


@rpc("any_peer","call_remote","reliable")
func _request(action: StringName, id: String, index: int) -> void:
	if multiplayer.is_server():
		_handle(multiplayer.get_remote_sender_id(), action, id, index)


func _handle(peer: int, action: StringName, id: String, index: int) -> void:
	var player: Node3D = world.players.get_node_or_null(str(peer))
	var figure: Node3D = members.get(id)
	if not player or not figure or player.global_position.distance_to(figure.global_position)>TALK_REACH+1.0:
		return
	darlings = _scan_darlings()
	var dealer := id!=owner_id
	match action:
		&"open":
			if dealer and not offers.has(id):
				offers[id] = _roll(id)
		&"accept":
			var list: Array = offers.get(id, [])
			if not dealer or not active.is_empty() or index<0 or index>=list.size():
				return
			active = list[index].duplicate()
			active.looted = false
			offers.erase(id)
			_announce("Auftrag von %s angenommen: %s. Wegpunkt gesetzt." % [characters[id].NAME, active.title])
			_reply(peer, _pick(id, "accept_darling" if id==darling_id and is_darling(peer) else "accept"))
			if characters[id].SPECIALTY=="cheap":
				_grant(peer, &"lockpick")
			_bond(peer, id, "accept")
		&"cancel":
			if active.is_empty() or (dealer and str(active.dealer)!=id):
				return
			_announce("Auftrag abgebrochen.")
			active = {}
		&"turn_in":
			if active.is_empty() or not active.looted or (dealer and str(active.dealer)!=id):
				return
			_pay(int(active.reward), int(active.xp))
			for member_peer in _crew():
				_bond(member_peer, str(active.dealer), "done")
			_announce("Auftrag erledigt: +$%d für jeden in der Crew." % int(active.reward))
			_reply(peer, _pick(id, "done"))
			active = {}
		&"drink":
			if dealer or index<0 or index>=Drinks.MENU.size():
				return
			var order: Dictionary = Drinks.MENU[index]
			var wallet: Dictionary = world.market.account(peer).duplicate()
			if int(wallet.get("money", 0))<int(order.price):
				_reply(peer, _pick(id, "no_money"))
				return
			if int(order.price)>0:
				wallet.money = int(wallet.money)-int(order.price)
				world.market._publish(peer, wallet)
				_bond(peer, owner_id, "drink")
			if peer==multiplayer.get_unique_id():
				_serve(index)
			else:
				_serve.rpc_id(peer, index)
		&"gift":
			if id!=darling_id or not is_darling(peer):
				return
			if int(gifts.get(str(peer), -999))==day():
				_reply(peer, _pick(id, "darling_gift_done"))
				return
			gifts[str(peer)] = day()
			_pay_one(peer, GIFT)
			_reply(peer, _pick(id, "darling_gift"))
			_bond(peer, id, "gift")
		_:
			return
	_publish()


## Händlerinnen haben je eine Spezialität, die Auswahl und Lohn der Häuser bestimmt.
func _roll(id: String) -> Array:
	var specialty: String = characters[id].SPECIALTY
	var pool: Array = []
	for home in world.city.residences:
		if not is_instance_valid(home) or home.get_meta("underground_bar",false) or home.player_owned_layout:
			continue
		if str(home.get_meta("kind","")) in TARGET_KINDS and home.uses_generated_rooms():
			pool.append(home)
	var origin: Vector3 = world.bar.building.global_position if is_instance_valid(world.bar.building) else Vector3.ZERO
	var picked: Array = pool.filter(func(home): return _fits(home, specialty))
	if picked.size()<OFFERS_PER_DEALER:
		picked = pool
	if specialty=="near":
		picked.sort_custom(func(a, b): return a.global_position.distance_squared_to(origin)<b.global_position.distance_squared_to(origin))
		picked = picked.slice(0, 10)
	picked.shuffle()
	var result := []
	var taken := {}
	if not active.is_empty():
		taken[str(active.id)] = true
	for list in offers.values():
		for entry in list:
			taken[str(entry.id)] = true
	for home in picked:
		if result.size()>=OFFERS_PER_DEALER:
			break
		if not taken.has(str(home.name)):
			result.append(_offer(home, origin, id))
	return result


func _fits(home: Node3D, specialty: String) -> bool:
	match specialty:
		"villa": return str(home.get_meta("kind",""))=="villa"
		"hard": return float(home.profile.get("difficulty",0.0))>=6.8
		"safe": return str(home.get_meta("kind","")) in ["house","villa"]
	return true


func _offer(home: Node3D, origin: Vector3, id: String) -> Dictionary:
	var kind := str(home.get_meta("kind","house"))
	var stars := clampi(1+int(float(home.profile.get("difficulty",3.0))/3.4),1,3)
	var reward := 300+stars*300+(250 if kind=="villa" else 0)+_rng.randi_range(0,12)*10
	var note := ""
	match str(characters[id].SPECIALTY):
		"villa": reward = roundi(reward*1.4)
		"near": reward = roundi(reward*0.8)
		"hard": reward = roundi(reward*1.3)
		"cheap":
			reward = roundi(reward*0.65)
			note = "Mit Gratis-Dietrich"
		"safe":
			reward += 250
			note = "Inklusive $250 Tresor-Bonus"
	reward = int(round(reward/10.0))*10
	var names: Array[String] = []
	var items: Array = Property.POOLS.get("villa" if kind=="villa" else "house",[]).duplicate()
	items.shuffle()
	for item in items:
		if Valuables.ITEMS.has(item) and names.size()<2:
			names.append(str(Valuables.ITEMS[item][0]))
	var flat := Vector2(home.global_position.x-origin.x, home.global_position.z-origin.z)
	return {"id":str(home.name),"title":str(home.profile.get("title","Haus")),"stars":stars,"reward":reward,
		"xp":20+stars*15,"loot":" · ".join(names),"distance":roundi(flat.length()),"note":note,
		"dealer":id,"dealer_name":str(characters[id].NAME),"x":home.global_position.x,"z":home.global_position.z}


## Vom Beutesystem des Hosts aufgerufen, sobald in einem Gebäude Beute freigelegt wird.
func loot_taken(property: Node3D) -> void:
	if not multiplayer.is_server() or active.is_empty() or active.looted or not is_instance_valid(property):
		return
	if str(property.name)!=str(active.id):
		return
	active.looted = true
	_announce("Beute aus %s gesichert. Zurück zu %s oder Vesper." % [active.title, active.dealer_name])
	_publish()


func target(entry: Dictionary) -> Node3D:
	return world.city.get_node_or_null(NodePath(str(entry.id))) if not entry.is_empty() else null


func _crew() -> Array[int]:
	var crew: Array[int] = [multiplayer.get_unique_id()]
	for peer in multiplayer.get_peers():
		crew.append(peer)
	return crew


func _pay(amount: int, xp: int) -> void:
	for peer in _crew():
		_pay_one(peer, amount, xp)


func _pay_one(peer: int, amount: int, xp := 0) -> void:
	var wallet: Dictionary = world.market.account(peer).duplicate()
	wallet.money = int(wallet.get("money",0))+amount
	wallet.xp = int(wallet.get("xp",0))+xp
	world.market._publish(peer, wallet)


func _profile_id() -> String:
	return str(world.profiles.active_id) if world.get("profiles") else ""


## Zuneigung gehört zum Spielstand: Profil + aktueller Spielstand.
func _progress_key() -> String:
	return str(world.progress_key(_profile_id())) if world.has_method("progress_key") else _profile_id()


## Host meldet einem Spieler einen Zuneigungs-Anlass; gespeichert wird beim Spieler selbst.
func _bond(peer: int, id: String, reason: String) -> void:
	if not characters.has(id):
		return
	if peer==multiplayer.get_unique_id():
		_gain(id, reason)
	else:
		_gain.rpc_id(peer, id, reason)


@rpc("authority","call_remote","reliable")
func _gain(id: String, reason: String) -> void:
	if not characters.has(id) or not Affection.GAIN.has(reason):
		return
	if affection.profile!=_progress_key():
		affection.load_for(_progress_key())
	var amount := float(Affection.GAIN[reason])
	if id==darling_id and is_darling(multiplayer.get_unique_id()):
		amount *= 1.5
	for step in affection.add(id, roundi(amount)):
		_notice("♥ %s: Stufe %d – %s. Ein Spezial-Heist mit ihr wird bald freigeschaltet." % [characters[id].NAME, step, Affection.STAGES[step]]
			if id!=owner_id else "♥ %s: Stufe %d – %s." % [characters[id].NAME, step, Affection.STAGES[step]])
	if dialog and dialog.visible and _speaker==id:
		_refresh()


## Cheat: /zuneigung [figur|alle] [+/-punkte | stufe <0-10>]. Wirkt auf den eigenen Spielstand.
func cheat_affection(args: PackedStringArray) -> String:
	if affection.profile!=_progress_key():
		affection.load_for(_progress_key())
	var ids: Array = characters.keys()
	ids.sort()
	if args.is_empty():
		var lines := PackedStringArray()
		for id in ids:
			lines.append("%s %s" % [characters[id].NAME, affection.hearts(id)])
		return "  ·  ".join(lines)
	var target: String = args[0]
	var chosen: Array = ids if target=="alle" else ids.filter(func(id): return id==target or str(characters[id].NAME).to_lower()==target)
	if chosen.is_empty():
		return "Figur: alle, "+", ".join(ids)
	if args.size()==1:
		return "%s: %s" % [characters[chosen[0]].NAME, affection.summary(chosen[0])]
	var setting := args[1]=="stufe"
	var raw := args[2] if setting and args.size()>2 else args[1]
	if not raw.trim_prefix("+").is_valid_int():
		return "/zuneigung <figur|alle> <+/-Punkte>  oder  /zuneigung <figur|alle> stufe <0-10>"
	var number := raw.trim_prefix("+").to_int()
	for id in chosen:
		var goal: int = clampi(number*Affection.STEP if setting else affection.value(id)+number, 0, Affection.MAX)
		if goal>=affection.value(id):
			for step in affection.add(id, goal-affection.value(id)):
				_notice("♥ %s: Stufe %d – %s." % [characters[id].NAME, step, Affection.STAGES[step]])
		else:
			affection.points[id] = goal
			affection.save()
	if dialog and dialog.visible:
		_refresh()
	if chosen.size()==1:
		return "%s: %s" % [characters[chosen[0]].NAME, affection.summary(chosen[0])]
	return "Alle Figuren angepasst · Vesper "+affection.summary(owner_id)


@rpc("authority","call_remote","reliable")
func _serve(index: int) -> void:
	if index>=0 and index<Drinks.MENU.size():
		drinks.serve(Drinks.MENU[index].id)


func _grant(peer: int, item: StringName) -> void:
	if peer==multiplayer.get_unique_id():
		_receive_item(item)
	else:
		_receive_item.rpc_id(peer, item)


@rpc("authority","call_remote","reliable")
func _receive_item(item: StringName) -> void:
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.get("gear"):
		player.gear.inventory.add(item, 1)
		player.gear._refresh()


func _reply(peer: int, text: String) -> void:
	if text.is_empty():
		return
	if peer==multiplayer.get_unique_id():
		_receive_line(text)
	else:
		_receive_line.rpc_id(peer, text)


@rpc("authority","call_remote","reliable")
func _receive_line(text: String) -> void:
	_line = text
	if dialog.visible:
		_refresh()


func _publish() -> void:
	_set_state(offers, active, darlings, gifts, shift)
	if not multiplayer.get_peers().is_empty():
		_receive_state.rpc(offers, active, darlings, gifts, shift)


func sync_peer(peer: int) -> void:
	darlings = _scan_darlings()
	_publish()
	if peer>1 and peer in multiplayer.get_peers():
		_receive_vanished.rpc_id(peer, vanished)


@rpc("authority","call_remote","reliable")
func _receive_state(next_offers: Dictionary, next_active: Dictionary, next_darlings: Array, next_gifts: Dictionary, next_shift: int) -> void:
	_set_state(next_offers, next_active, next_darlings, next_gifts, next_shift)


func _set_state(next_offers: Dictionary, next_active: Dictionary, next_darlings: Array, next_gifts: Dictionary, next_shift: int) -> void:
	var previous: Dictionary = _applied
	offers = next_offers.duplicate(true)
	active = next_active.duplicate(true)
	darlings = next_darlings.duplicate()
	gifts = next_gifts.duplicate()
	_applied = active.duplicate(true)
	if shift!=next_shift:
		shift = next_shift
		_spawn_roster()
	var waypoints: Node3D = world.waypoints
	if waypoints:
		if not active.is_empty() and (previous.is_empty() or str(previous.id)!=str(active.id)):
			waypoints.place(Vector2(float(active.x), float(active.z)))
		elif active.is_empty() and not previous.is_empty():
			if waypoints.marker.is_finite() and waypoints.marker.distance_to(Vector2(float(previous.x), float(previous.z)))<1.0:
				waypoints.clear()
	if is_instance_valid(dialog) and dialog.visible:
		_refresh()


func _announce(text: String) -> void:
	_notice(text)
	if not multiplayer.get_peers().is_empty():
		_notice.rpc(text)


@rpc("authority","call_remote","reliable")
func _notice(text: String) -> void:
	var player: Node = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if player and player.get("gear"):
		player.gear.notice(text)


func reset() -> void:
	offers.clear()
	active = {}
	darlings = []
	gifts.clear()
	vanished.clear()
	_spawn_disguises()
	_applied = {}
	if shift!=0:
		shift = 0
		_spawn_roster()
	if is_instance_valid(dialog) and dialog.visible:
		_refresh()


## Nur zum Testen: schaltet die Besetzung einen Tag weiter (Host).
func rotate_roster() -> String:
	if not multiplayer.is_server():
		return "Nur der Host kann die Besetzung wechseln."
	shift += 1
	offers.clear()
	_spawn_roster()
	_publish()
	return "Heute in der Bar: %s" % present_names()


# --- Oberfläche -------------------------------------------------------------------

func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.name = "BarCastDialog"
	dialog.visible = false
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#160c1ef2")
	frame.border_color = Color("#9b1d33")
	frame.set_border_width_all(2)
	frame.border_width_left = 5
	frame.set_corner_radius_all(6)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_content_margin(side,18.0)
	dialog.add_theme_stylebox_override("panel",frame)
	dialog.set_anchors_preset(Control.PRESET_CENTER)
	dialog.custom_minimum_size = Vector2(600,0)
	dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",10)
	dialog.add_child(layout)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size",24)
	_title.add_theme_color_override("font_color",Color("#e05a6e"))
	layout.add_child(_title)
	_bond_label = Label.new()
	_bond_label.add_theme_color_override("font_color",Color("#f08cc0"))
	layout.add_child(_bond_label)
	_quote = Label.new()
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote.add_theme_color_override("font_color",Color(C.CREAM))
	layout.add_child(_quote)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color",Color("#b9adc6"))
	layout.add_child(_status)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation",8)
	layout.add_child(_list)
	_options = HFlowContainer.new()
	_options.add_theme_constant_override("h_separation",8)
	_options.add_theme_constant_override("v_separation",6)
	layout.add_child(_options)
	world.get_node("Interface").add_child(dialog)


func _button(text: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.pressed.connect(action)
	_options.add_child(button)
	return button


func _say(text: String) -> void:
	_line = text
	_refresh()


func _refresh() -> void:
	for box in [_list, _options]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var character: GDScript = characters.get(_speaker)
	if not character:
		return
	_title.text = "%s  ·  %s" % [character.NAME, character.TITLE]
	_quote.text = "„%s“" % _line if not _line.is_empty() else ""
	# Neue Zeile → die Figur spricht sie (KI-Stimme), jede Zeile nur einmal.
	if _line!=_spoken and not _line.is_empty() and dialog.visible:
		_spoken = _line
		Voice.say(self, str(character.NAME), _line)
	elif _line.is_empty():
		_spoken = ""
	var me := multiplayer.get_unique_id()
	var id := _speaker
	_status.text = ""
	_bond_label.text = "Zuneigung  %s" % affection.summary(id)
	if _bond_view:
		_status.text = "Deine Beziehung zu %s" % character.NAME
		for step in range(1, Affection.LEVELS+1):
			var row := Label.new()
			var reached := affection.level(id)>=step
			var reward := "Spezial-Heist mit %s (kommt bald)" % character.NAME if id!=owner_id else ("Questlinie: Das Uhrwerk" if step==1 else "Vesper vertraut dir ein Stück mehr")
			row.text = "%s  Stufe %d · %s  –  %s" % ["♥" if reached else "♡", step, Affection.STAGES[step], reward if reached else "noch %d Punkte" % (step*Affection.STEP-affection.value(id))]
			row.add_theme_color_override("font_color", Color("#f08cc0") if reached else Color("#8f8478"))
			_list.add_child(row)
		_button("Zurück", func():
			_bond_view = false
			_refresh())
		_button("Tschüss  [Esc]", func(): world._show_panel(null))
		return
	if id==owner_id:
		if not active.is_empty():
			_status.text = "Aktiver Auftrag von %s: %s%s" % [active.dealer_name, active.title, "  ·  Beute gesichert" if active.looted else ""]
		if is_instance_valid(drinks) and drinks.level>0.05:
			_status.text += ("  ·  " if not _status.text.is_empty() else "")+"Du bist: %s" % drinks.state_label()
		if _menu:
			for i in Drinks.MENU.size():
				var drink: Dictionary = Drinks.MENU[i]
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation",12)
				var text := Label.new()
				text.text = "%s  ·  %s\n%s" % [drink.name, "$%d" % int(drink.price) if int(drink.price)>0 else "gratis", drink.text]
				text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				text.add_theme_color_override("font_color",Color("#e7dccb"))
				row.add_child(text)
				var order := Button.new()
				order.text = "Bestellen"
				order.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				order.pressed.connect(func(): request(&"drink", id, i))
				row.add_child(order)
				_list.add_child(row)
			_button("Zurück", func():
				_menu = false
				_refresh())
			_button("Tschüss  [Esc]", func(): world._show_panel(null))
			return
		if world.heist:
			var trust := affection.level("vesper")
			var offer := _button("Ein besonderer Auftrag",func(): world.heist.request_offer(trust),trust<1)
			offer.tooltip_text = "Vertrauen Stufe 1 nötig" if trust<1 else "Das Uhrwerk"
		_button("Was gibt's Neues?", func(): _say(_pick(id, "news") % present_names()))
		_button("Getränkekarte", func():
			_menu = true
			_refresh())
		if not active.is_empty() and active.looted:
			_button("Auftrag abliefern (+$%d)" % int(active.reward), func(): request(&"turn_in", id))
	else:
		if active.is_empty():
			var list: Array = offers.get(id, [])
			_status.text = "Aufträge von %s" % character.NAME if not list.is_empty() else "%s blättert in ihren Notizen …" % character.NAME
			for i in list.size():
				var card := _card(list[i])
				var take := Button.new()
				take.text = "Annehmen"
				take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				take.pressed.connect(func(): request(&"accept", id, i))
				card.add_child(take)
				_list.add_child(card)
		elif str(active.dealer)==id:
			_status.text = "Dein Auftrag bei %s" % character.NAME
			var card := _card(active)
			var state := Label.new()
			state.text = "Beute gesichert – abliefern!" if active.looted else "Noch keine Beute aus dem Haus. Folge dem Wegpunkt."
			state.add_theme_color_override("font_color",Color("#8fd48b") if active.looted else Color("#e0b36a"))
			card.get_child(0).add_child(state)
			_list.add_child(card)
			_button("Abliefern (+$%d)" % int(active.reward), func(): request(&"turn_in", id), not active.looted)
			_button("Wegpunkt setzen", func(): world.waypoints.place(Vector2(float(active.x), float(active.z))))
			_button("Auftrag abbrechen", func(): request(&"cancel", id))
		else:
			_status.text = "Ihr habt schon einen Auftrag von %s." % active.dealer_name
			if _line.is_empty():
				_line = _pick(id, "busy")
	if id==darling_id and is_darling(me):
		_button("Wie geht's dir, %s?" % character.NAME, func(): _say(_pick(id, "darling_talk")))
		_button("Hast du was für mich?", func(): request(&"gift", id))
	_button("Plaudern", func():
		_say(_pick(id, "small_talk"))
		if affection.can_talk(id, day()):
			affection.mark_talk(id, day())
			_gain(id, "talk"))
	_button("Beziehung", func():
		_bond_view = true
		_refresh())
	_button("Tschüss  [Esc]", func(): world._show_panel(null))


func _card(entry: Dictionary) -> HBoxContainer:
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation",12)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(text)
	var head := Label.new()
	head.text = "%s   %s" % [entry.title,"★".repeat(int(entry.stars))+"☆".repeat(3-int(entry.stars))]
	head.add_theme_font_size_override("font_size",17)
	text.add_child(head)
	var details := Label.new()
	details.text = "Lohn $%d  ·  %d m entfernt  ·  Mögliche Beute: %s%s" % [int(entry.reward),int(entry.distance),entry.loot,
		("  ·  "+str(entry.note)) if not str(entry.get("note","")).is_empty() else ""]
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_color_override("font_color",Color("#b9adc6"))
	text.add_child(details)
	return card
