extends Node3D
## Händler an einem festen Platz ohne eigenes Personal-System (Kleidungsstand, Lackierwerkstatt). Das Modell steht
## nur, solange die Kamera in der Nähe ist.

const Merchants := preload("res://merchants.gd")
const Crew := preload("res://crew_model.gd")
const RANGE := 30.0

var place := ""
var world: Node3D
var id: StringName
var _model: Node3D
var _plate: Label3D
var _tick := 0.0
var _time := 0.0


func setup(host: Node3D, where: String) -> void:
	world = host
	place = where


func _process(delta: float) -> void:
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.4
		var camera := get_viewport().get_camera_3d()
		var close: bool = world.in_game and camera!=null and camera.global_position.distance_squared_to(global_position)<RANGE*RANGE
		var who := Merchants.at_work(place,0,world.clock.day_index())
		if close and (who!=id or not is_instance_valid(_model)):
			_build(who)
		if is_instance_valid(_model):
			_model.visible = close
	if is_instance_valid(_model) and _model.visible:
		_time += delta
		_model.animate(delta,Vector2.ZERO,true,sin(_time*0.41)*0.05,sin(_time*0.27)*0.35,0.0)


func _build(who: StringName) -> void:
	id = who
	if is_instance_valid(_model):
		_model.queue_free()
	_model = Crew.new()
	_model.npc_render = true
	add_child(_model)
	_model.position.y = 0.84
	_model.build(Color("#554f49"),false,"",{"merchant":who,"cut":2})
	if not is_instance_valid(_plate):
		_plate = Label3D.new()
		_plate.position.y = 1.99
		_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_plate.font_size = 27
		_plate.pixel_size = 0.004
		_plate.outline_size = 5
		_plate.visibility_range_end = 9.0
		add_child(_plate)
	_plate.text = "%s\n%s" % [Merchants.person(who).name,Merchants.person(who).title]
