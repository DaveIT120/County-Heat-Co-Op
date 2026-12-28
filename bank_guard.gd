extends "res://city_resident.gd"

const WAIT := 5.0
const SPEED := 1.55
var bank: Node3D
var gate: Node3D
var path := Curve3D.new()
var travel_time := 0.0
var passing_gate := false


func assign(site: Node3D) -> void:
	bank = site
	gate = site.get_meta("bank_vault").get_meta("gate")
	for point in site.get_meta("guard_route"):
		path.add_point(point)
	travel_time = path.get_baked_length()/SPEED
	global_position = bank.to_global(path.get_point_position(0))
	rotation.y = bank.global_rotation.y
	tree_exiting.connect(close_passage)


func patrol_position(seconds: float) -> Vector3:
	var t := fposmod(seconds,2.0*(WAIT+travel_time))
	var walking := clampf(t-WAIT,0.0,travel_time)
	if t>2.0*WAIT+travel_time:
		walking = 2.0*(WAIT+travel_time)-t
	return bank.to_global(path.sample_baked(walking*SPEED))


func patrol(seconds: float, delta: float) -> void:
	if is_injured():
		pose_injured(delta)
		return
	if ko!=0:
		pose_out(delta)
		return
	var next := patrol_position(seconds)
	var movement := next-global_position
	global_position = next
	pose(delta,movement.limit_length(SPEED*delta),"Bewacht den Tresorbereich",false)
	update_passage()


func update_passage() -> void:
	var at := gate.to_local(global_position)
	var crossing := health>0 and absf(at.x)<.80 and absf(at.y)<.65 and absf(at.z)<1.50
	if crossing!=passing_gate:
		passing_gate = crossing
		if not gate.opened:
			gate.door.rotation.y = -1.65 if crossing else 0.0


func close_passage() -> void:
	if passing_gate and is_instance_valid(gate) and not gate.opened:
		gate.door.rotation.y = 0


func _keep_distance(_delta: float) -> Vector3:
	return Vector3.ZERO


func suffer(amount: int, from: Vector3, attacker := 0, shove := 1.0) -> bool:
	var hit := super.suffer(amount,from,attacker,shove)
	if hit and health>0 and attacker>0 and multiplayer.is_server():
		get_parent().vision_alert(self,attacker,from,true)
	return hit
