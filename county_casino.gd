extends Node

const GAMES := preload("res://county_casino_floor.gd").GAMES
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["♣", "♦", "♥", "♠"]
const RED := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const REELS := ["Kirsche", "Glocke", "Bar", "Sieben"]
const STOPS := [0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3]
const SLOT_PAYOUT := [4, 8, 24, 80]
const LIMIT := 500
const REACH := 2.2

var lounge := preload("res://casino_bar.gd").new()
var world: Node
var entry := preload("res://county_casino_entry.gd").new()
var dialog: PanelContainer
var title: Label
var result: Label
var wallet_label: Label
var stake_picker: SpinBox
var roulette_bet: OptionButton
var roulette_number: SpinBox
var action_list: HBoxContainer
var current_station: NodePath
var active: Dictionary = {}
var revision := 0
var _last_action: Dictionary = {}
var _view_camera: Camera3D
var _previous_camera: Camera3D
var _sitting_player: Node3D
var _presenting := false
var _can_double := false


func setup(owner: Node, interface: Node) -> void:
	world = owner
	add_child(entry)
	entry.setup(world,interface)
	for site in world.city.buildings:
		if site.get_meta("kind","") == "casino":
			lounge.name = "GoldRoom"
			site.add_child(lounge)
			lounge.setup(world,site,interface)
			var crowd := preload("res://county_casino_crowd.gd").new()
			crowd.name = "CasinoCrowd"
			crowd.casino = self
			crowd.site = site
			site.add_child(crowd)
			break
	dialog = PanelContainer.new()
	interface.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dialog.offset_left = -340
	dialog.offset_right = 340
	dialog.offset_bottom = -18
	dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog.custom_minimum_size.x = 680
	_view_camera = Camera3D.new()
	_view_camera.fov = 52.0
	add_child(_view_camera)
	set_process(false)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#241d2c")
	style.border_color = Color("#ba9655")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	dialog.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 5)
	dialog.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	wallet_label = Label.new()
	header.add_child(wallet_label)
	result = Label.new()
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size = Vector2(0, 34)
	layout.add_child(result)
	var stake := HBoxContainer.new()
	layout.add_child(stake)
	var stake_label := Label.new()
	stake_label.text = "Einsatz ($)"
	stake.add_child(stake_label)
	stake_picker = SpinBox.new()
	stake_picker.min_value = 2
	stake_picker.max_value = LIMIT
	stake_picker.step = 2
	stake_picker.value = 10
	stake.add_child(stake_picker)
	roulette_bet = OptionButton.new()
	for option in ["Rot", "Schwarz", "Einzelzahl"]:
		roulette_bet.add_item(option)
	stake.add_child(roulette_bet)
	roulette_number = SpinBox.new()
	roulette_number.max_value = 36
	stake.add_child(roulette_number)
	roulette_bet.item_selected.connect(func(index): roulette_number.visible = index == 2)
	action_list = HBoxContainer.new()
	stake.add_child(action_list)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stake.add_child(spacer)
	var close := Button.new()
	close.text = "Verlassen"
	close.pressed.connect(func(): world._show_panel(null))
	stake.add_child(close)
	dialog.hide()
	multiplayer.peer_disconnected.connect(_clear_peer)


func reset() -> void:
	lounge.reset()
	entry.finish(false)
	if dialog.visible:
		world._show_panel(null)
	active.clear()
	_last_action.clear()


func _clear_peer(peer: int) -> void:
	lounge.clear_peer(peer)
	active.erase(peer)
	_last_action.erase(peer)


func try_open(player: Node3D) -> bool:
	if lounge.near_seat(player):
		lounge.interact(player)
		return true
	if not is_instance_valid(player) or player.health <= 0 or player.car_pose > 0.03:
		return false
	var site: Node3D = world.city.nearest_building(player.global_position, 2.5)
	if not is_instance_valid(site) or site.get_meta("kind", "") != "casino":
		return false
	var nearest: Node3D
	var distance := REACH * REACH
	for station in get_tree().get_nodes_in_group("casino_station"):
		var candidate: float = player.global_position.distance_squared_to(station.global_position)
		if candidate < distance:
			distance = candidate
			nearest = station
	if not nearest:
		return false
	nearest.clear_cards()
	current_station = get_path_to(nearest)
	revision += 1
	var game: int = nearest.get_meta("casino_game")
	_sitting_player = player
	_previous_camera = get_viewport().get_camera_3d()
	nearest.viewpoint(_view_camera)
	_view_camera.make_current()
	set_process(true)
	title.text = GAMES[game]
	title.tooltip_text = _rules(game)
	world._show_panel(dialog)
	_render(game, "", false, world.market.account(multiplayer.get_unique_id()).money)
	_send("view")
	return true


func closed() -> void:
	var station := get_node_or_null(current_station) if not current_station.is_empty() else null
	if is_instance_valid(station):
		station.clear_cards()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	else:
		_view_camera.clear_current()
	_previous_camera = null
	_sitting_player = null
	_presenting = false
	_can_double = false
	set_process(false)
	current_station = NodePath()
	revision += 1


func _process(_delta: float) -> void:
	var station := get_node_or_null(current_station) as Node3D
	if not is_instance_valid(_sitting_player) or _sitting_player.health <= 0 or not station:
		world._show_panel(null)
	elif _sitting_player.global_position.distance_squared_to(station.global_position) > REACH * REACH:
		world._show_panel(null)


func _rules(game: int) -> String:
	match game:
		0: return "Blackjack zahlt 3:2. Der Dealer zieht bis 17 und bleibt auch bei Soft 17 stehen. Verdoppeln ist mit den ersten zwei Karten möglich."
		1: return "Drei gleiche Symbole gewinnen. Auszahlung pro Einsatz: Kirschen 4×, Glocken 8×, Bars 24×, Siebenen 80×."
		2: return "Europäisches Roulette (0–36). Rot und Schwarz zahlen 1:1, eine Einzelzahl zahlt 35:1."
		3: return "Pass Line: 7 oder 11 gewinnt beim ersten Wurf, 2, 3 oder 12 verliert. Sonst muss der Punkt vor der 7 erneut fallen."
	return ""


func _render(game: int, message: String, pending: bool, balance: int) -> void:
	wallet_label.text = "Guthaben: $%d" % balance
	result.text = message
	stake_picker.editable = not pending
	roulette_bet.visible = game == 2
	roulette_number.visible = game == 2 and roulette_bet.selected == 2
	for child in action_list.get_children():
		action_list.remove_child(child)
		child.queue_free()
	if pending:
		if game == 0:
			_button("Karte", "hit")
			_button("Halten", "stand")
			if _can_double:
				_button("Verdoppeln", "double")
		elif game == 3:
			_button("Würfeln", "roll")
		return
	_button(["Geben", "Drehen", "Kugel werfen", "Würfeln"][game], "bet")


func _button(label: String, action: String) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(_send.bind(action))
	action_list.add_child(button)


func _send(action: String) -> void:
	if _presenting or current_station.is_empty():
		return
	if multiplayer.is_server():
		_play(multiplayer.get_unique_id(), current_station, revision, action,
			int(stake_picker.value), roulette_bet.selected, int(roulette_number.value))
	else:
		_request.rpc_id(1, current_station, revision, action,
			int(stake_picker.value), roulette_bet.selected, int(roulette_number.value))


@rpc("any_peer", "call_remote", "reliable")
func _request(station: NodePath, request_id: int, action: String, stake: int, choice: int, number: int) -> void:
	_play(multiplayer.get_remote_sender_id(), station, request_id, action, stake, choice, number)


func _play(peer: int, path: NodePath, request_id: int, action: String, stake: int, choice: int, number: int) -> void:
	if not multiplayer.is_server() or not world.in_game:
		return
	var station := get_node_or_null(path) as Node3D
	var player := world.field_site._pickup_player(peer) as Node3D
	if not station or not station.is_in_group("casino_station") or not player or player.health <= 0 or player.car_pose > 0.03:
		return
	if player.global_position.distance_squared_to(station.global_position) > REACH * REACH:
		return
	var now := Time.get_ticks_msec()
	if action != "view" and now < int(_last_action.get(peer, 0)):
		return
	if action != "view":
		_last_action[peer] = now + 250
	var game: int = station.get_meta("casino_game")
	var wallet: Dictionary = world.market.account(peer).duplicate(true)
	var round: Dictionary = active.get(peer, {})
	if not round.is_empty() and round.game != game:
		_reply(peer, request_id, game, "Beende zuerst deine laufende Runde bei %s." % GAMES[round.game], false, wallet.money)
		return
	var message := ""
	if action == "view":
		if not round.is_empty():
			message = _pending_text(round)
		_reply(peer, request_id, game, message, not round.is_empty(), wallet.money, _visuals(round, not round.is_empty(), false, wallet.money))
		return
	if action == "bet":
		if not round.is_empty() or stake < 2 or stake > LIMIT or stake % 2 != 0 or stake > wallet.money:
			_reply(peer, request_id, game, "Einsatz nicht möglich.", not round.is_empty(), wallet.money)
			return
		if game == 2 and (choice < 0 or choice > 2 or number < 0 or number > 36):
			return
		wallet.money -= stake
		round = {"game": game, "stake": stake}
		active[peer] = round
		match game:
			0: message = _deal(peer, round, wallet)
			1: message = _slots(peer, round, wallet)
			2: message = _roulette(peer, round, wallet, choice, number)
			3: message = _craps(peer, round, wallet)
	elif not round.is_empty() and game == 0 and action in ["hit", "stand", "double"]:
		message = _blackjack_action(peer, round, wallet, action)
	elif not round.is_empty() and game == 3 and action == "roll":
		message = _craps(peer, round, wallet)
	else:
		return
	world.market._publish(peer, wallet)
	_reply(peer, request_id, game, message, active.has(peer), wallet.money,
		_visuals(round, active.has(peer), action == "bet", wallet.money))


func _visuals(round: Dictionary, pending: bool, fresh: bool, balance: int) -> Dictionary:
	if round.is_empty():
		return {}
	if round.game == 0:
		return {"hand": round.hand, "dealer": [round.dealer[0], -1] if pending else round.dealer,
			"fresh": fresh, "double": pending and round.hand.size() == 2 and balance >= round.stake}
	return round.get("visual", {})


func _reply(peer: int, request_id: int, game: int, message: String, pending: bool, balance: int, visual := {}) -> void:
	if peer == multiplayer.get_unique_id():
		_receive(request_id, game, message, pending, balance, visual)
	else:
		_receive.rpc_id(peer, request_id, game, message, pending, balance, visual)


@rpc("authority", "call_remote", "reliable")
func _receive(request_id: int, game: int, message: String, pending: bool, balance: int, visual: Dictionary) -> void:
	if request_id != revision or not dialog.visible:
		return
	var station := get_node_or_null(current_station)
	if not is_instance_valid(station):
		return
	_can_double = visual.get("double", _can_double)
	var duration: float = station.present(visual)
	if duration > 0.0:
		_presenting = true
		for button in action_list.get_children():
			button.disabled = true
		stake_picker.editable = false
		result.text = ""
		await get_tree().create_timer(duration + 0.03).timeout
		if request_id != revision or not dialog.visible:
			return
		_presenting = false
	_render(game, message, pending, balance)


func _deal(peer: int, round: Dictionary, wallet: Dictionary) -> String:
	round.deck = range(52)
	round.deck.shuffle()
	round.hand = [round.deck.pop_back(), round.deck.pop_back()]
	round.dealer = [round.deck.pop_back(), round.deck.pop_back()]
	var natural := hand_value(round.hand) == 21
	var dealer_natural := hand_value(round.dealer) == 21
	if natural and dealer_natural:
		return _finish(peer, wallet, round.stake, _hands(round) + "\nBeide haben Blackjack.")
	if natural:
		return _finish(peer, wallet, round.stake * 5 / 2, _hands(round) + "\nBlackjack!")
	if dealer_natural:
		return _finish(peer, wallet, 0, _hands(round) + "\nDer Dealer hat Blackjack.")
	return _pending_text(round)


static func hand_value(hand: Array) -> int:
	var total := 0
	var aces := 0
	for card: int in hand:
		var rank := card % 13
		total += 11 if rank == 0 else mini(rank + 1, 10)
		aces += int(rank == 0)
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total


func _blackjack_action(peer: int, round: Dictionary, wallet: Dictionary, action: String) -> String:
	if action == "double":
		if round.hand.size() != 2 or wallet.money < round.stake:
			return _pending_text(round) + "\nVerdoppeln nicht möglich."
		wallet.money -= round.stake
		round.stake *= 2
	if action != "stand":
		round.hand.append(round.deck.pop_back())
	var score := hand_value(round.hand)
	if score > 21:
		return _finish(peer, wallet, 0, _hands(round) + "\nÜberkauft.")
	if action == "hit" and score < 21:
		return _pending_text(round)
	while hand_value(round.dealer) < 17:
		round.dealer.append(round.deck.pop_back())
	var dealer_score := hand_value(round.dealer)
	var payout: int = round.stake * 2 if dealer_score > 21 or score > dealer_score else round.stake if score == dealer_score else 0
	return _finish(peer, wallet, payout, _hands(round))


func _slots(peer: int, round: Dictionary, wallet: Dictionary) -> String:
	var symbols: Array[int] = [STOPS.pick_random(), STOPS.pick_random(), STOPS.pick_random()]
	round.visual = {"symbols": symbols}
	var multiplier: int = SLOT_PAYOUT[symbols[0]] if symbols[0] == symbols[1] and symbols[1] == symbols[2] else 0
	return _finish(peer, wallet, round.stake * multiplier, "%s  |  %s  |  %s" % [REELS[symbols[0]], REELS[symbols[1]], REELS[symbols[2]]])


func _roulette(peer: int, round: Dictionary, wallet: Dictionary, choice: int, number: int) -> String:
	var pocket := randi_range(0, 36)
	round.visual = {"pocket": pocket}
	var color := "Grün" if pocket == 0 else "Rot" if pocket in RED else "Schwarz"
	var multiplier := 0
	if choice == 2 and number == pocket:
		multiplier = 36
	elif choice < 2 and color == ["Rot", "Schwarz"][choice]:
		multiplier = 2
	return _finish(peer, wallet, round.stake * multiplier, "%d · %s" % [pocket, color])


func _craps(peer: int, round: Dictionary, wallet: Dictionary) -> String:
	var first := randi_range(1, 6)
	var second := randi_range(1, 6)
	round.visual = {"dice": [first, second]}
	var total := first + second
	var rolled := "%d + %d = %d" % [first, second, total]
	var point: int = round.get("point", 0)
	if point == 0:
		if total in [7, 11]:
			return _finish(peer, wallet, round.stake * 2, rolled)
		if total in [2, 3, 12]:
			return _finish(peer, wallet, 0, rolled)
		round.point = total
	elif total == point or total == 7:
		return _finish(peer, wallet, round.stake * 2 if total == point else 0, rolled)
	return rolled + "\n" + _pending_text(round)


func _pending_text(round: Dictionary) -> String:
	if round.game == 3:
		return "Punkt: %d. Würfle ihn vor der 7." % round.point
	return "Du: %s (%d)\nDealer: %s  ■" % [_cards(round.hand),
		hand_value(round.hand), _cards([round.dealer[0]])]


func _hands(round: Dictionary) -> String:
	return "Du: %s (%d)\nDealer: %s (%d)" % [_cards(round.hand),
		hand_value(round.hand), _cards(round.dealer), hand_value(round.dealer)]


func _cards(cards: Array) -> String:
	var labels := PackedStringArray()
	for card: int in cards:
		labels.append(RANKS[card % 13] + SUITS[card / 13])
	return "  ".join(labels)


func _finish(peer: int, wallet: Dictionary, payout: int, details: String) -> String:
	var stake: int = active[peer].stake
	active.erase(peer)
	wallet.money += payout
	var net := payout - stake
	var label := "Gewinn: $%d" % net if net > 0 else "Verlust: $%d" % -net if net < 0 else "Einsatz zurück"
	return details + "\n" + label
