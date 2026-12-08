extends "res://county_building.gd"


func build_lot(serial: int) -> void:
	set_meta("kind","parking")
	footprint = Vector2(26,21)
	profile = Property.make(serial,"parking")
	profile.title = "Öffentlicher Parkplatz %02d" % serial
	_box(Vector3(0,0.05,0),Vector3(26,0.10,21),"#454b50",true)
	_box(Vector3(0,0.065,11.9),Vector3(8,0.11,4),"#4c5459",true)
	for side in [-1,1]:
		for i in 6:
			var z := -8.0+i*3.1
			_box(Vector3(side*8.6,0.113,z-1.42),Vector3(5.5,0.02,0.075),"#e5e2c9")
		_box(Vector3(side*12.7,0.20,0),Vector3(0.31,0.34,21),"#a4a69e",true)
	var sign_label := Label3D.new()
	sign_label.text = "P"
	sign_label.position = Vector3(-3.7,1.8,11.2)
	sign_label.font_size = 100
	sign_label.pixel_size = 0.012
	add_child(sign_label)
	_box(sign_label.position - Vector3.BACK*0.1,Vector3(0.84,0.92,0.15),"#45678c",true)
	_batch()


func loot_pool() -> String:
	return "Keine Beute eingetragen"


func parking_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for side in [-1,1]:
		for i in 6:
			var z := -8.0+i*3.1
			var points := PackedVector3Array()
			for local in [Vector3(0,0.14,13.4),Vector3(0,0.13,z),Vector3(side*8.6,0.14,z)]:
				points.append(to_global(local))
			result.append({"route":points,"yaw":global_rotation.y-side*PI/2.0})
	return result

func public_car_bays() -> Array[Transform3D]:
	var bays: Array[Transform3D] = []
	var slots := parking_slots()
	for index in [1,4,8]:
		var slot: Dictionary = slots[index]
		bays.append(Transform3D(Basis(Vector3.UP,slot.yaw),slot.route[-1]))
	return bays
