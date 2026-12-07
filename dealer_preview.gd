extends SubViewportContainer

const Crew := preload("res://crew_model.gd")
const Van := preload("res://market_van.gd")
const Props := preload("res://prop_mesh.gd")

var _dealer: Node3D
var _glass: Node3D
var _progress := 0.0
var _closing := -1.0


func _ready() -> void:
	custom_minimum_size = Vector2(280,176)
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	add_child(view)
	_dealer = Crew.new()
	view.add_child(_dealer)
	_dealer.build(Van.JACKET,false)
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


func finish() -> void:
	_closing = 0.0


func _process(delta: float) -> void:
	var target := 1.0
	if _closing>=0.0:
		_closing += delta
		target = 0.0 if _closing<1.38 else 1.0
	_progress = move_toward(_progress,target,delta*2.8)
	_dealer.dealer_pose(_progress)
	_glass.scale.y = maxf(0.003,1.0-_progress)
	_glass.position.y = 0.47-_progress*0.3
