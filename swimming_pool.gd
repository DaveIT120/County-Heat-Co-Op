extends Node3D

const Props := preload("res://prop_mesh.gd")
var dimensions := Vector2.ZERO
var surface := 1.01


func build(dims: Vector2) -> void:
	dimensions = dims
	add_to_group("swimming_pool")
	var border := Props.material("#d2c8b7")
	var floor_color := Props.material("#358595")
	var bowl := StaticBody3D.new()
	add_child(bowl)
	_solid(bowl,Vector3(dims.x+0.38,0.15,dims.y+0.38),Vector3.UP*0.075,floor_color)
	for side in [-1,1]:
		_solid(bowl,Vector3(dims.x+0.46,1.15,0.23),Vector3(0,0.575,side*(dims.y/2+0.11)),border)
		_solid(bowl,Vector3(0.23,1.15,dims.y),Vector3(side*(dims.x/2+0.11),0.575,0),border)
	for step in 3:
		var rise := 0.30+step*0.28
		_solid(bowl,Vector3(0.95,rise,0.49),Vector3(dims.x/2+0.53+float(2-step)*0.46,rise/2,0),border)
	preload("res://static_merge.gd").plain(self,[],1000.0)
	var water := Props.material("#50b5ca",0.15,0.22)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.24,0.65,0.78,0.43)
	var plane := PlaneMesh.new()
	plane.size = dims
	Props.piece(self,plane,Vector3.UP*surface,water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _solid(body: StaticBody3D, size: Vector3, at: Vector3, material: Material) -> void:
	Props.box(body,size,at,material)
	Props.solid_box(body,size,at)


func overlaps(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) < dimensions.x/2 and absf(local.z) < dimensions.y/2 and local.y > -0.3 and local.y < 5.0
