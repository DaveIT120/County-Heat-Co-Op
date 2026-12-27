extends SubViewportContainer

const Crew := preload("res://crew_model.gd")
const Van := preload("res://market_van.gd")
const Props := preload("res://prop_mesh.gd")

var merchant: StringName
var _dealer: Node3D
var _glass: Node3D
var _receiving_hand: Node3D
var _received_cash: Node3D
var _receipt: Label
var _progress := 0.0
var _closing := -1.0
var _payout := 0


func _ready() -> void:
	custom_minimum_size = Vector2(280,176)
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	add_child(view)
	_dealer = Crew.new()
	view.add_child(_dealer)
	_dealer.build(Van.JACKET,false,"",{"merchant":merchant,"cut":2} if merchant!=&"" else {})
	var frame := Node3D.new()
	view.add_child(frame)
	var paint := Props.material("#222831")
	Props.box(frame,Vector3(1.38,0.17,0.10),Vector3(0,0.09,-0.55),paint)
	Props.box(frame,Vector3(1.38,0.14,0.10),Vector3(0,0.85,-0.55),paint)
	for x in [-0.65,0.65]:
		Props.box(frame,Vector3(0.10,0.75,0.10),Vector3(x,0.50,-0.55),paint)
	_glass = Props.box(frame,Vector3(1.19,0.61,0.025),Vector3(0,0.47,-0.56),Props.material("#304459",0.26))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-27,159,0)
	light.light_energy = 1.38
	view.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-11,-139,0)
	fill.light_energy = 0.56
	view.add_child(fill)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.92
	camera.position = Vector3(0,0.51,-2.8)
	camera.look_at(Vector3(0,0.48,0))
	camera.make_current()

	_receiving_hand = Props.pivot(view,Vector3(0.38,0.16,-1.20))
	var skin := Props.material("#ca8e6e")
	Props.box(_receiving_hand,Vector3(0.11,0.083,0.14),Vector3.ZERO,skin)
	Props.box(_receiving_hand,Vector3(0.105,0.075,0.27),Vector3(0,-0.016,-0.18),skin)
	_received_cash = Props.pivot(_receiving_hand,Vector3(0,0.053,0.025))
	_received_cash.scale = Vector3.ONE*0.69
	preload("res://item_models.gd").build(_received_cash,&"cash_bundle")
	_receiving_hand.hide()
	_receipt = Label.new()
	_receipt.position = Vector2(10,8)
	_receipt.add_theme_color_override("font_color",Color("#b9f1a5"))
	_receipt.add_theme_color_override("font_shadow_color",Color("#1a2025"))
	_receipt.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_receipt)
	_receipt.hide()


func finish(payout: int) -> void:
	_payout = payout
	_closing = 0.0


func _process(delta: float) -> void:
	var target := 1.0
	if _closing>=0.0:
		_closing += delta
		target = 0.0 if _closing>=Van.CLOSE_WINDOW and _closing<Van.REOPEN_WINDOW else 1.0
		var reached := _closing>=Van.CASH_PASSED
		var catch_ratio := smoothstep(0.31,Van.CASH_PASSED,_closing)*(1.0-smoothstep(Van.CASH_PASSED,1.11,_closing))
		_receiving_hand.visible = catch_ratio>0.01
		_receiving_hand.position = Vector3(0.38,0.16,-1.20).lerp(Vector3(-0.15,0.44,-0.70),catch_ratio)
		_received_cash.visible = reached
		if reached and not _receipt.visible:
			_receipt.text = "+$%d erhalten" % _payout
			_receipt.show()
	_progress = move_toward(_progress,target,delta*2.8)
	_dealer.dealer_pose(_progress,Van.cash_reach(_closing),_closing>=0.12 and _closing<Van.CASH_PASSED)
	_glass.scale.y = maxf(0.003,1.0-_progress)
	_glass.position.y = 0.47-_progress*0.3
