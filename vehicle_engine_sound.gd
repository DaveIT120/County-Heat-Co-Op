extends AudioStreamPlayer3D
## Motorgeräusch für Fahrzeuge, die nicht über field_car.gd fahren (SEK-Transporter, Vespers Van).
## Misst die eigene Bewegung, damit es auf Host und Koop-Gästen gleich klingt: Tonhöhe und Lautstärke
## steigen mit dem Tempo, im Stand läuft der Motor im Leerlauf. Weit weg von der Kamera ist er aus.
const Sounds := preload("res://field_audio.gd")

## Sekunden Leerlauf nach dem Anhalten, bevor der Motor ausgeht (< 0: läuft immer).
var idle_time := 8.0
var level := -19.0
var _speed := 0.0
var _last := Vector3.INF
var _since_moved := 999.0


static func attach(vehicle: Node3D, at := Vector3(0,0.8,-1.8), idle := 8.0, loudness := -19.0) -> Node:
	var engine: AudioStreamPlayer3D = (load("res://vehicle_engine_sound.gd") as GDScript).new()
	engine.name = "Motor"
	engine.position = at
	engine.idle_time = idle
	engine.level = loudness
	vehicle.add_child(engine)
	return engine


func _ready() -> void:
	stream = Sounds.track(&"engine")
	bus = &"Effects"
	unit_size = 3.5
	max_distance = 60.0
	volume_db = level


func _process(delta: float) -> void:
	if delta<=0.0:
		return
	var at := global_position
	var ground := 0.0
	if _last.is_finite():
		var step := at-_last
		if step.length_squared()<25.0:
			ground = Vector2(step.x,step.z).length()/delta
	_last = at
	_speed = lerpf(_speed,ground,1.0-exp(-6.0*delta))
	_since_moved = 0.0 if _speed>0.4 else _since_moved+delta
	var camera := get_viewport().get_camera_3d()
	var near := camera!=null and camera.global_position.distance_squared_to(at)<max_distance*max_distance
	var running := near and (idle_time<0.0 or _since_moved<idle_time)
	pitch_scale = 0.62+minf(_speed,22.0)*0.036
	volume_db = level+minf(_speed,20.0)*0.3
	if running and not playing and stream:
		play()
	elif not running and playing:
		stop()
