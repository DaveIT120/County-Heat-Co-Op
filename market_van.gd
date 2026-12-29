extends AnimatableBody3D

const Props := preload("res://prop_mesh.gd")
const Crew := preload("res://crew_model.gd")
const CASH_PASSED := 0.74
const CLOSE_WINDOW := 1.13
const REOPEN_WINDOW := 2.26
const WINDOW := Vector3(-1.11,1.43,-1.45)
const JACKET := Color("#706143")
const Storage := preload("res://market_trunk.gd")
var trunk := Storage.new()
const Merchants := preload("res://merchants.gd")
var merchant: StringName
var market: Node3D
var action: StringName
var dealer_action: StringName
var _vendor: Node3D
var _driver_glass: Node3D
var _window_open := 0.0
var _sale_at := -100.0
var tax := 0.24
var wrecked := false
var speed := 0.0


func build(manager: Node3D, key: StringName, rate: float) -> void:
	market = manager
	action = key
	dealer_action = StringName("dealer_"+str(key))
	sync_to_physics = false
	tax = rate
	var paint := Props.material("#161c22")
	var inner := Props.material("#363539")
	var glass := Props.material("#293e54",0.18)
	_panel(Vector3(2.22,0.26,5.25),Vector3.UP*0.45,paint)
	_panel(Vector3(2.22,0.55,1.71),Vector3(0,0.74,-1.7),paint)
	_panel(Vector3(2.22,0.12,1.71),Vector3(0,1.99,-1.7),paint)
	_panel(Vector3(2.22,0.16,0.09),Vector3(0,1.89,-2.51),paint)
	_panel(Vector3(2.12,0.49,0.05),Vector3(0,1.49,-2.49),glass)
	for x in [-1.05,1.05]:
		for z in [-2.46,-0.87]:
			_panel(Vector3(0.12,0.96,0.12),Vector3(x,1.47,z),paint)
	_panel(Vector3(0.055,0.73,1.54),Vector3(1.07,1.40,-1.66),glass)
	var seat := Props.material("#373137")
	Props.box(self,Vector3(0.49,0.21,0.47),Vector3(-0.49,0.84,-1.41),seat)
	Props.box(self,Vector3(0.49,0.48,0.12),Vector3(-0.49,1.05,-1.15),seat)
	_driver_glass = Props.box(self,Vector3(0.035,0.74,1.42),Vector3(-1.055,1.39,-1.67),glass)
	for direction in [-1,1]:
		_panel(Vector3(0.12,1.47,3.50),Vector3(direction*1.05,1.27,0.86),paint)
		_panel(Vector3(0.58,1.37,0.12),Vector3(direction*1.32,1.25,2.38),paint)
		Props.box(self,Vector3(0.23,0.28,0.035),Vector3(direction*0.90,0.68,2.65),Props.material("#a74040"))
		for z in [-1.6,1.54]:
			var wheel := Props.cylinder(self,0.34,0.24,Vector3(direction*1.04,0.34,z),Props.material("#1d2022"))
			wheel.rotation.z = PI/2.0
	_panel(Vector3(2.22,0.12,3.56),Vector3(0,2.02,0.86),paint)
	_panel(Vector3(1.90,0.08,2.89),Vector3(0,0.60,1.13),inner)
	var ramp_size := Vector3(1.52,0.08,Vector2(1.82,0.64).length())
	var ramp_center := Vector3(0,0.29,3.44)
	var ramp_angle := atan2(0.64,1.82)
	Props.box(self,ramp_size,ramp_center,inner).rotation.x = ramp_angle
	Props.solid_box(self,ramp_size,ramp_center).rotation.x = ramp_angle
	Props.area(self,Vector3(1.8,1.4,0.42),Vector3(0,1.22,2.7),action)
	Props.area(self,Vector3(0.25,0.86,1.40),WINDOW+Vector3.LEFT*0.06,dealer_action)
	_vendor = Crew.new()
	add_child(_vendor)
	merchant = Merchants.at_work("van",str(key).get_slice("_",2).to_int(),0)
	_vendor.npc_render = true
	_vendor.build(JACKET,false,"",{"merchant":merchant,"cut":2})
	_vendor.position = Vector3(-0.52,1.02,-1.46)
	preload("res://static_merge.gd").plain(self,[_driver_glass,_vendor],1000.0)
	trunk.name = "BlackMarketTrunk"
	add_child(trunk)


func _panel(size: Vector3, at: Vector3, material: Material) -> void:
	Props.box(self,size,at,material)
	Props.solid_box(self,size,at)


func world_site() -> Node3D:
	return market.world.field_site


func contains_cargo(at: Vector3) -> bool:
	var here := to_local(at)
	return absf(here.x)<0.98 and here.z>0.0 and here.z<2.66 and here.y>0.55 and here.y<2.05


func at_driver_window(player: Node3D) -> bool:
	if not is_instance_valid(player) or player.car_pose>0.03 or absf(speed)>0.6:
		return false
	var at := to_local(player.global_position)
	return at.x < -1.16 and at.x > -2.80 and absf(at.z-WINDOW.z)<1.02 and absf(at.y-WINDOW.y)<1.40


func handing_over_payment() -> bool:
	return market.world.clock.seconds()-_sale_at<REOPEN_WINDOW


func close_after_sale() -> void:
	_sale_at = market.world.clock.seconds()


func reset_payment() -> void:
	_sale_at = -100.0


static func cash_reach(elapsed: float) -> float:
	return smoothstep(0.06,0.54,elapsed)*(1.0-smoothstep(CASH_PASSED,1.05,elapsed))


func _process(delta: float) -> void:
	if not visible:
		return
	var near_window := false
	var near_van := false
	for player in market.world.players.get_children():
		near_window = near_window or at_driver_window(player)
		near_van = near_van or global_position.distance_squared_to(player.global_position)<28.0*28.0
	_vendor.visible = near_van
	if not near_van:
		return
	var elapsed: float = market.world.clock.seconds()-_sale_at
	var open: bool = near_window and (elapsed<CLOSE_WINDOW or elapsed>=REOPEN_WINDOW)
	_window_open = move_toward(_window_open,1.0 if open else 0.0,delta*2.9)
	_driver_glass.scale.y = maxf(0.002,1.0-_window_open)
	_driver_glass.position.y = 1.39-_window_open*0.365
	_vendor.rotation.y = PI*0.5*_window_open
	_vendor.dealer_pose(_window_open,cash_reach(elapsed),elapsed>=0.12 and elapsed<CASH_PASSED)
