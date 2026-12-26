extends Node3D

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["♣", "♦", "♥", "♠"]
const REEL_SYMBOLS := ["●●", "◆", "BAR", "7"]
const REEL_COLORS := [Color("#ac2642"), Color("#94651c"), Color("#302652"), Color("#14634b")]
const WHEEL_ORDER := [0,32,15,19,4,21,2,25,17,34,6,27,13,36,11,30,8,23,10,5,24,16,33,1,20,14,31,9,22,18,29,7,28,12,35,3,26]
const TABLE_Z := -1.52
const SLOT_TIME := 1.65

var game: int
var _dealer: Node3D
var _card_root: Node3D
var _hands: Array = [[], []]
var _reels: Array[Label3D] = []
var _reel_positions: Array[Vector3] = []
var _lever: Node3D
var _rotor: Node3D
var _ball: Node3D
var _dice: Array[Node3D] = []
var _dice_faces: Array[Label3D] = []
var _animation: Tween
var _dealer_animation: Tween


func build(kind: int, dealer_style := -1) -> void:
	game = kind
	set_meta("casino_game", game)
	add_to_group("casino_station")
	if game in [0, 2, 3]:
		_build_dealer(dealer_style)
	match game:
		0: _build_blackjack()
		1: _build_slots()
		2: _build_roulette()
		3: _build_dice()
	for mesh in find_children("*", "MeshInstance3D", true, false) + find_children("*", "MultiMeshInstance3D", true, false):
		mesh.visibility_range_end = 30.0
		mesh.visibility_range_end_margin = 4.0


func viewpoint(camera: Camera3D) -> void:
	var eye := Vector3(0, 1.77, 0.72)
	var target := Vector3(0, 1.16, TABLE_Z)
	if game == 1:
		eye = Vector3(0, 1.47, 0.68)
		target = Vector3(0, 1.25, TABLE_Z + 0.45)
	elif game != 0:
		eye = Vector3(0, 1.92, 0.50)
		target = Vector3(0, 1.02, TABLE_Z - 0.02)
	camera.look_at_from_position(to_global(eye), to_global(target))


func present(data: Dictionary) -> float:
	if data.is_empty():
		return 0.0
	if _animation and _animation.is_running():
		_animation.kill()
	_animation = create_tween()
	match game:
		0: return _deal(data)
		1: return _spin_slots(data.symbols)
		2: return _spin_wheel(int(data.pocket))
		3: return _roll_dice(data.dice)
	return 0.0


func clear_cards() -> void:
	if game != 0:
		return
	if _animation and _animation.is_running():
		_animation.kill()
	if _dealer_animation and _dealer_animation.is_running():
		_dealer_animation.kill()
	for card in _card_root.get_children():
		_card_root.remove_child(card)
		card.queue_free()
	_hands = [[], []]
	_pose_dealer(0.0)


func _build_blackjack() -> void:
	_card_root = Node3D.new()
	add_child(_card_root)
	var deck := Props.repeated_boxes(self, Vector3(0.12, 0.004, 0.17), Props.material("#633349"), 12)
	for index in deck.instance_count:
		var at := Vector3(-1.16, 1.029 + index * 0.004, TABLE_Z - 0.12)
		deck.set_instance_transform(index, Transform3D(Basis.IDENTITY, at))


func _build_dealer(dealer_style: int) -> void:
	_dealer = Crew.new()
	_dealer.position = Vector3(-0.72 if game == 2 else 0.0, 0.85, TABLE_Z - 0.98)
	_dealer.rotation.y = PI
	add_child(_dealer)
	_dealer.npc_render = true
	var appearance := {"style":2, "pants":0, "shoes":0, "skin":2}
	if dealer_style>=0:
		appearance.merge({"women_style":dealer_style, "cut":2, "hair":1+dealer_style*2, "face":1})
		appearance.style = 1
		appearance.pants = 1
		appearance.skin = (game + dealer_style)%5
	_dealer.build(Color("#222433"), false, "", appearance)
	var tuxedo := Props.material("#e8e1d7")
	var satin := Props.material("#171823", 0.38)
	var burgundy := Props.material("#88384a")
	Props.box(_dealer._torso, Vector3(0.105, 0.19, 0.01), Vector3(0, 0.31, -0.143), tuxedo)
	for side in [-1, 1]:
		var lapel := Props.box(_dealer._torso, Vector3(0.048, 0.205, 0.013), Vector3(side * 0.072, 0.309, -0.152), satin)
		lapel.rotation.z = side * 0.37
		var bow := Props.box(_dealer._torso, Vector3(0.045, 0.035, 0.019), Vector3(side * 0.022, 0.371, -0.163), burgundy)
		bow.rotation.z = side * 0.25
	Props.box(_dealer._torso, Vector3(0.052, 0.026, 0.015), Vector3(0.135, 0.27, -0.138), tuxedo)
	_pose_dealer(0.0)


func _pose_dealer(amount: float) -> void:
	_dealer.dealer_pose(amount * 0.75, amount)
	var folded := 1.0 - smoothstep(0.0,0.65,amount)
	for index in 2:
		_dealer._thighs[index].rotation.x = 0.0
		_dealer._shins[index].rotation.x = 0.0
		var side := -1.0 if index == 0 else 1.0
		var arm: Node3D = _dealer._arms[index]
		var forearm: Node3D = _dealer._forearms[index]
		var elbow_target := Vector3(side * 0.23,0.19,0.15)
		var upper := Quaternion(Vector3.DOWN,(elbow_target - arm.position).normalized())
		var elbow := arm.position + Basis(upper) * forearm.position
		var wrist := Vector3(side * 0.022,0.105,0.23 + index * 0.024)
		var lower := Quaternion(Vector3.DOWN,(Basis(upper).inverse() * (wrist - elbow)).normalized())
		arm.quaternion = arm.quaternion.slerp(upper,folded)
		forearm.quaternion = forearm.quaternion.slerp(lower,folded)


func _deal(data: Dictionary) -> float:
	var hands: Array = [data.hand, data.dealer]
	if data.get("fresh", false):
		for child in _card_root.get_children():
			_card_root.remove_child(child)
			child.queue_free()
		_hands = [[], []]
	var dealt := 0
	for index in maxi(hands[0].size(), hands[1].size()):
		for row in 2:
			if index >= hands[row].size():
				continue
			var value: int = hands[row][index]
			if index < _hands[row].size():
				var existing: Node3D = _hands[row][index]
				var face: Label3D = existing.get_node("Face")
				if existing.get_meta("card") != value:
					_animation.tween_property(existing, "scale:x", 0.04, 0.09)
					_animation.tween_callback(_card_face.bind(existing, face, value))
					_animation.tween_property(existing, "scale:x", 1.0, 0.09)
					dealt += 1
				continue
			var card := _new_card(value)
			_hands[row].append(card)
			var target := Vector3(-0.74 + index * 0.19, 1.034 + index * 0.0007, TABLE_Z + (0.32 if row == 0 else -0.34))
			_animation.tween_callback(card.show)
			_animation.tween_property(card, "position", target, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			dealt += 1
	if dealt == 0:
		_animation.kill()
		return 0.0
	var duration := dealt * 0.18
	_dealer_gesture(duration)
	return duration


func _dealer_gesture(duration: float) -> void:
	if _dealer_animation and _dealer_animation.is_running():
		_dealer_animation.kill()
	_dealer_animation = create_tween()
	var reach_time := minf(duration * 0.5, 0.20)
	_dealer_animation.tween_method(_pose_dealer, 0.0, 1.0, reach_time)
	_dealer_animation.tween_method(_pose_dealer, 1.0, 0.0, duration - reach_time)


func _new_card(value: int) -> Node3D:
	var card := Node3D.new()
	card.position = Vector3(-1.16, 1.076, TABLE_Z - 0.12)
	_card_root.add_child(card)
	Props.box(card, Vector3(0.154, 0.008, 0.225), Vector3.ZERO, Props.material("#eee4ca")).name = "Paper"
	var face := _label(card, Vector3(0, 0.006, 0), 0.00225)
	face.name = "Face"
	face.rotation.x = -PI / 2.0
	_card_face(card, face, value)
	card.hide()
	return card


func _card_face(card: Node3D, face: Label3D, value: int) -> void:
	card.set_meta("card", value)
	var paper: MeshInstance3D = card.get_node("Paper")
	paper.material_override = Props.material("#eee4ca" if value >= 0 else "#682c4e")
	face.text = "◆" if value < 0 else RANKS[value % 13] + SUITS[value / 13]
	face.modulate = Color("#eed6aa") if value < 0 else Color("#a72839") if value / 13 in [1, 2] else Color("#201b30")


func _build_slots() -> void:
	_lever = Props.pivot(self, Vector3(0.66, 0.88, TABLE_Z + 0.12))
	Props.box(_lever, Vector3(0.06, 0.43, 0.08), Vector3(0, 0.19, 0), Props.material("#d2ab5d"))
	Props.ellipsoid(_lever, Vector3.ONE * 0.13, Vector3(0, 0.42, 0), Props.material("#a63b53"))
	for index in 3:
		var at := Vector3((index - 1) * 0.244, 1.25, TABLE_Z + 0.474)
		var reel := _label(self, at, 0.0032)
		_reels.append(reel)
		_reel_positions.append(at)
		_show_symbol(index, index, 0.0)


func _show_symbol(reel: int, symbol: int, offset: float) -> void:
	var label := _reels[reel]
	label.text = REEL_SYMBOLS[symbol]
	label.modulate = REEL_COLORS[symbol]
	label.position = _reel_positions[reel] + Vector3.UP * offset


func _spin_slots(symbols: Array) -> float:
	_animation.set_parallel(true)
	_animation.tween_property(_lever, "rotation:x", 0.85, 0.22)
	_animation.tween_property(_lever, "rotation:x", 0.0, 0.34).set_delay(0.22)
	for index in 3:
		var duration := SLOT_TIME - 0.23 * (2 - index)
		var start := randi_range(0, 3)
		_animation.tween_method(_reel_frame.bind(index, start), 0.0, 18.0 + index * 3.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_animation.tween_callback(_show_symbol.bind(index, int(symbols[index]), 0.0)).set_delay(duration)
	return SLOT_TIME


func _reel_frame(frame: float, reel: int, start: int) -> void:
	_show_symbol(reel, posmod(start + floori(frame), REEL_SYMBOLS.size()), (fposmod(frame, 1.0) - 0.5) * 0.17)


func _build_roulette() -> void:
	_rotor = Props.pivot(self, Vector3(-0.88, 1.133, TABLE_Z))
	# The pockets rotate with the wheel. The ball still moves independently.
	var size := Vector3(0.051, 0.015, 0.095)
	var red := Props.repeated_boxes(_rotor, size, Props.material("#ac3341"), WHEEL_ORDER.size() / 2)
	var black := Props.repeated_boxes(_rotor, size, Props.material("#252633"), (WHEEL_ORDER.size()-1) / 2)
	Props.box(_rotor, size, Vector3(0, 0, 0.38), Props.material("#237b56"))
	for index in range(1, WHEEL_ORDER.size()):
		var angle := TAU * index / WHEEL_ORDER.size()
		var basis := Basis(Vector3.UP, angle)
		var pockets := red if index % 2 else black
		pockets.set_instance_transform((index-1) / 2, Transform3D(basis, basis.z * 0.38))
	_ball = Props.ellipsoid(_rotor, Vector3.ONE * 0.057, Vector3(0, 0.036, 0.38), Props.material("#eee2c3"))


func _spin_wheel(pocket: int) -> float:
	_dealer_gesture(0.85)
	var duration := 1.7
	var angle := TAU * WHEEL_ORDER.find(pocket) / WHEEL_ORDER.size()
	var initial := _rotor.rotation.y
	_animation.set_parallel(true)
	_animation.tween_property(_rotor, "rotation:y", initial + TAU * 2.0, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_animation.tween_method(_wheel_ball, 0.0, angle - TAU * 3.0, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return duration


func _wheel_ball(angle: float) -> void:
	_ball.position = Vector3(sin(angle) * 0.38, 0.036, cos(angle) * 0.38)


func _build_dice() -> void:
	for index in 2:
		var at := Vector3((index * 2 - 1) * 0.24, 1.095, TABLE_Z)
		var die := Props.pivot(self, at)
		Props.box(die, Vector3.ONE * 0.13, Vector3.ZERO, Props.material("#eee2cb"))
		var face := _label(die, Vector3(0, 0.066, 0), 0.0025)
		face.rotation.x = -PI / 2.0
		face.modulate = Color("#83304d")
		face.text = str(index + 1)
		_dice.append(die)
		_dice_faces.append(face)


func _roll_dice(values: Array) -> float:
	_dealer_gesture(0.85)
	var duration := 0.72
	_animation.set_parallel(true)
	for index in 2:
		_animation.tween_method(_dice_frame.bind(index), 0.0, 1.0, duration)
		_animation.tween_callback(_settle_die.bind(index, int(values[index]))).set_delay(duration)
	return duration


func _dice_frame(progress: float, index: int) -> void:
	var die := _dice[index]
	die.position.y = 1.095 + absf(sin(progress * TAU * 1.5)) * (1.0 - progress) * 0.30
	die.rotation = Vector3(progress * TAU * 2.0, progress * TAU, progress * TAU * 3.0)
	_dice_faces[index].text = str(1 + posmod(floori(progress * 19) + index, 6))


func _settle_die(index: int, value: int) -> void:
	_dice[index].rotation = Vector3.ZERO
	_dice[index].position.y = 1.095
	_dice_faces[index].text = str(value)


func _label(parent: Node3D, at: Vector3, pixels: float) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font_size = 30
	label.pixel_size = pixels
	label.outline_size = 0
	label.visibility_range_end = 22
	parent.add_child(label)
	return label
