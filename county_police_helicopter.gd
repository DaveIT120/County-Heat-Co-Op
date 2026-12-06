extends Node3D

const Props := preload("res://prop_mesh.gd")
var rotor: Node3D
var tail_rotor: Node3D
var light: SpotLight3D
var angle := 0.0
var altitude_at := 0.0
var cruise_y := 58.0


func _ready() -> void:
	var hull := Props.material("#d2d7d9")
	var stripe := Props.material("#233d58")
	var glass := Props.material("#294652",0.26)
	var metal := Props.material("#292f33")
	Props.ellipsoid(self,Vector3(2.40,1.68,4.90),Vector3.ZERO,hull)
	Props.ellipsoid(self,Vector3(2.21,1.35,2.52),Vector3(0,0.12,-1.21),glass)
	Props.box(self,Vector3(2.10,0.23,2.55),Vector3(0,-0.42,0.05),stripe)
	var boom := Props.box(self,Vector3(0.43,0.49,4.4),Vector3(0,0.31,3.54),hull)
	boom.rotation.x = -0.07
	Props.box(self,Vector3(0.18,1.60,0.67),Vector3(0,0.82,5.34),stripe)
	Props.box(self,Vector3(1.62,0.13,0.47),Vector3(0,0.58,4.08),stripe)
	for side in [-1,1]:
		for z in [-0.88,0.79]:
			var strut := Props.box(self,Vector3(0.12,0.73,0.13),Vector3(side*0.84,-0.80,z),metal)
			strut.rotation.z = side*0.47
		Props.box(self,Vector3(0.15,0.12,3.20),Vector3(side*1.03,-1.12,-0.02),metal)
	rotor = Props.pivot(self,Vector3(0,1.10,0))
	Props.cylinder(rotor,0.14,0.52,Vector3.ZERO,metal)
	for turn in 2:
		var blade := Props.box(rotor,Vector3(8.9,0.035,0.19),Vector3(0,0.15,0),metal)
		blade.rotation.y = turn*PI/2
	tail_rotor = Props.pivot(self,Vector3(0.22,0.92,5.39))
	for turn in 2:
		var blade := Props.box(tail_rotor,Vector3(0.05,1.10,0.075),Vector3.ZERO,metal)
		blade.rotation.x = turn*PI/2
	light = SpotLight3D.new()
	light.position = Vector3(0,-0.78,-1.49)
	light.spot_range = 155.0
	light.spot_angle = 19.0
	light.light_energy = 3.4
	light.light_color = Color("#d0e4ff")
	add_child(light)


func patrol(lead: Vector3, now: float, delta: float, night: bool) -> void:
	if not lead.is_finite():
		return
	angle = fposmod(angle+delta*0.29,TAU)
	var destination := lead+Vector3(cos(angle)*41.0,0,sin(angle)*41.0)
	if now>=altitude_at:
		altitude_at = now+0.32
		var ahead := global_position.move_toward(destination,30.0)
		var space := get_world_3d().direct_space_state
		cruise_y = maxf(54.0,lead.y+40.0)
		for point in [global_position,ahead,destination]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(point.x,240,point.z),Vector3(point.x,-8,point.z),1)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				cruise_y = maxf(cruise_y,float(hit.position.y)+27.0)
	destination.y = cruise_y
	if global_position.y<cruise_y-4.0:
		destination.x = global_position.x
		destination.z = global_position.z
	var direction := global_position.direction_to(destination)
	global_position = global_position.move_toward(destination,25.0*delta)
	if Vector2(direction.x,direction.z).length_squared()>0.05:
		rotation.y = lerp_angle(rotation.y,atan2(-direction.x,-direction.z),1.0-exp(-2.2*delta))
	rotor.rotate_y(delta*31.0)
	tail_rotor.rotate_x(delta*38.0)
	light.visible = night and global_position.distance_squared_to(lead)<155.0*155.0
	if light.visible:
		light.look_at(lead,Vector3.FORWARD)


func sees(at: Vector3) -> bool:
	var from := global_position-Vector3.UP*0.7
	if from.distance_squared_to(at)>145.0*145.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from,at,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
