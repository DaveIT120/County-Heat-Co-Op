extends "res://county_building.gd"

const WIDTH := 44.0
const DEPTH := 38.0
const RISE := 3.65
const ENTRY_HEIGHT := 0.30
const DECK_COUNTS := [3,5,7]
const RUN_LENGTH := 23.0

func build_garage(number: int) -> void:
	set_meta("kind","parking")
	footprint = Vector2(WIDTH,DEPTH)
	profile = Property.make(number,"parking")
	profile.title = "County Parking %02d" % number
	add_to_group("parking_garages")
	var decks: int = DECK_COUNTS[posmod(number-1,DECK_COUNTS.size())]
	set_meta("decks",decks)
	# Match the slab at the door and taper the driveway down to the raised sidewalk.
	var approach_rise := ENTRY_HEIGHT-0.24
	var tilt := Basis(Vector3.RIGHT,atan2(approach_rise,8.0))
	var approach := Transform3D(tilt,Vector3(0,ENTRY_HEIGHT-approach_rise/2,23.0)-tilt.y*0.125)
	var size := Vector3(10,0.25,Vector2(8,approach_rise).length())
	pieces.append(Transform3D(tilt*Basis.IDENTITY.scaled(size),approach.origin))
	colors.append(Color("#484c49"))
	_solid(approach,size)
	var concrete := "#606660"
	var edge := "#38464a"
	for level in decks:
		var deck_tint := concrete if level==decks-1 else "#444b49"
		var y := ENTRY_HEIGHT+level*RISE
		# The east bay stays open above the ramp. Full-width landings connect each lap.
		_box(Vector3(-5,y-0.12,0),Vector3(34,0.24,DEPTH),deck_tint,true)
		for side in [-1,1]:
			_box(Vector3(17,y-0.12,side*(DEPTH+RUN_LENGTH)/4),Vector3(10,0.24,(DEPTH-RUN_LENGTH)/2),deck_tint,true)
			_box(Vector3(side*(WIDTH/2-0.2),y+0.48,0),Vector3(0.35,0.96,DEPTH),edge,true)
			if level > 0 or side < 0:
				_box(Vector3(0,y+0.48,side*DEPTH/2),Vector3(WIDTH,0.96,0.35),edge,true)
		for z in [-12,0,12]:
			for x in [-21,-3,21]:
				_box(Vector3(x,y+RISE/2,z),Vector3(0.65,RISE,0.65),deck_tint,true)
		for z in range(-14,15,3):
			_box(Vector3(-18.5,y+0.015,z),Vector3(5.2,0.02,0.1),"#b5ad88")
		if level < decks-1:
			var slope := Basis(Vector3.RIGHT,atan2(RISE,RUN_LENGTH))
			var pose := Transform3D(slope,Vector3(17,y+RISE/2,0)-slope.y*0.11)
			var dims := Vector3(9.8,0.22,Vector2(RUN_LENGTH,RISE).length())
			pieces.append(Transform3D(slope*Basis.IDENTITY.scaled(dims),pose.origin))
			colors.append(Color(deck_tint))
			_solid(pose,dims)
		var sign_label := Label3D.new()
		sign_label.text = "P  /  COUNTY PARKING %02d" % number if level == 0 else "P%d" % (level+1)
		sign_label.position = Vector3(0,y+2.9,DEPTH/2+0.2)
		sign_label.pixel_size = 0.023
		_box(sign_label.position-Vector3.BACK*0.15,Vector3(16,1.35,0.22),"#295c78")
		add_child(sign_label)
	_batch()


func loot_pool() -> String:
	return "Keine Beute eingetragen"


func parking_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for z in range(-13,15,3):
		var points := PackedVector3Array()
		for local in [Vector3(0,0.24,26),Vector3(0,0.30,16),Vector3(-13.2,0.30,16),Vector3(-13.2,0.30,z),Vector3(-18.15,0.32,z)]:
			points.append(to_global(local))
		result.append({"route":points,"yaw":global_rotation.y+PI/2.0,"garage":self})
	return result


func pedestrian_exit(at: Vector3, seed: int) -> PackedVector3Array:
	var local := to_local(at)
	var lane := -11.9-float(posmod(seed,3))*0.73
	var edge := -14.5+float(posmod(floori(seed/3.0),5))*1.07
	return PackedVector3Array([
		to_global(Vector3(lane,ENTRY_HEIGHT,clampf(local.z,-15.0,16.0))),
		to_global(Vector3(lane,ENTRY_HEIGHT,17.1)),
		to_global(Vector3(edge,0.24,21.5+float(posmod(seed,4))*0.65))
	])

func public_car_bays() -> Array[Transform3D]:
	var bays: Array[Transform3D] = []
	for level in int(get_meta("decks")):
		for z in [-9.5,-3.5,5.5,14.5]:
			var at := Vector3(-18.2,ENTRY_HEIGHT+level*RISE+0.08,z)
			bays.append(global_transform*Transform3D(Basis(Vector3.UP,PI/2),at))
	return bays
