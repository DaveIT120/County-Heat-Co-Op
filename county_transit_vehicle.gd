extends AnimatableBody3D

const Props := preload("res://prop_mesh.gd")
var tram := false
var line_name := ""
var map_color := Color("#397fc8")
var length_m := 8.6
var door_offset := 2.45
var doors_open := false
var _doors: Array[Node3D] = []
var _door_amount := 0.0
var _door_collider: CollisionShape3D


func build(is_tram: bool) -> void:
	tram = is_tram
	length_m = 11.6 if tram else 8.6
	map_color = Color("#944a9f") if tram else Color("#267c92")
	var paint := Props.material(map_color.to_html())
	var edge := Props.material("#263944")
	var glass := Props.material("#6697a9", 0.05, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.38
	var light := Props.material("#fff2c9")
	var seats := Props.material("#d1a878")
	var deck := 0.37
	var roof := 2.86 if tram else 2.75
	var width := 2.55
	collision_mask = 0
	sync_to_physics = false
	add_to_group("transit_vehicle")
	Props.box(self, Vector3(width, 0.27, length_m), Vector3(0, deck, 0), paint)
	Props.box(self, Vector3(width, 0.24, length_m), Vector3(0, roof, 0), paint)
	Props.box(self, Vector3(width, 0.58, 0.14), Vector3(0, 0.71, -length_m * 0.5), paint)
	Props.box(self, Vector3(width, 1.53, 0.12), Vector3(0, 1.78, length_m * 0.5), glass)
	Props.box(self, Vector3(2.24, 1.40, 0.11), Vector3(0, 1.74, -length_m * 0.5), glass)
	Props.solid_box(self, Vector3(width, 0.55, length_m), Vector3.UP * 0.46)
	# The body is a traffic obstacle. Its right side is split around the boarding doors.
	Props.solid_box(self, Vector3(0.13, 2.0, length_m), Vector3(-1.22, 1.51, 0))
	Props.solid_box(self, Vector3(width, 2.18, 0.14), Vector3(0, 1.51, -length_m * 0.5))
	Props.solid_box(self, Vector3(width, 2.18, 0.14), Vector3(0, 1.51, length_m * 0.5))
	for side in [-1, 1]:
		var sign_x := float(side)
		for index in range(-2, 3):
			var z := float(index) * length_m / 5.0
			if side == 1 and absf(z + door_offset) < 1.48:
				continue
			Props.box(self, Vector3(0.11, 0.56, length_m / 5.0 - 0.08), Vector3(sign_x * 1.24, 0.80, z), paint)
			Props.box(self, Vector3(0.09, 1.12, length_m / 5.0 - 0.14), Vector3(sign_x * 1.24, 1.83, z), glass)
			if side == 1:
				Props.solid_box(self, Vector3(0.12, 2.1, length_m / 5.0 - 0.08), Vector3(1.24, 1.57, z))
			Props.box(self, Vector3(0.51, 0.12, 0.43), Vector3(sign_x * 0.84, 0.83, z), seats)
			Props.box(self, Vector3(0.51, 0.47, 0.11), Vector3(sign_x * 0.84, 1.08, z + 0.2), seats)
		for z in [-0.31, 0.31]:
			var wheel := Props.cylinder(self, 0.38, 0.21, Vector3(sign_x * 1.10, 0.39, float(z) * length_m), edge)
			wheel.rotation.z = PI * 0.5
		Props.box(self, Vector3(0.42, 0.19, 0.1), Vector3(sign_x * 0.85, 0.74, -length_m * 0.5 - 0.06), light)
	_door_collider = Props.solid_box(self, Vector3(0.13, 1.90, 1.42), Vector3(1.25, 1.44, -door_offset))
	for side in [-1, 1]:
		var panel := Node3D.new()
		add_child(panel)
		_doors.append(panel)
		Props.box(panel, Vector3(0.09, 0.72, 0.67), Vector3(0, -0.61, 0), paint)
		Props.box(panel, Vector3(0.11, 1.14, 0.67), Vector3(0, 0.32, 0), glass)
	var driver := preload("res://crew_model.gd").new()
	add_child(driver)
	driver.build(Color("#325361"))
	driver.position = Vector3(-0.74, 0.47, -length_m * 0.36)
	driver.animate(0.05, Vector2.ZERO, true, 0.0, 0.0, 0.0, 0, 1.0, &"", 0.0)
	update_doors(1.0)


func update_doors(delta: float) -> void:
	_door_amount = move_toward(_door_amount, 1.0 if doors_open else 0.0, delta * 2.2)
	if _door_collider.disabled != (_door_amount >= 0.6):
		_door_collider.set_deferred("disabled", _door_amount >= 0.6)
	for index in _doors.size():
		var side := -1.0 if index == 0 else 1.0
		_doors[index].position = Vector3(1.28, 1.42, -door_offset + side * (0.34 + 0.68 * _door_amount))


func boarding_point() -> Vector3:
	return to_global(Vector3(2.6, 0, -door_offset))


func seat(index: int) -> Vector3:
	return to_global(Vector3(-0.76 if index % 2 == 0 else 0.76, 0.97, (1.0 + index / 2 * 1.1)))
