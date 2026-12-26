extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Fixture := preload("res://city_fixture.gd")
const GROW_WALL_FRACTION := 0.20


# Leave a central route to the back door and the east stair lane clear.
static func bay(size: Vector2, index: int) -> Rect2:
	var left := -size.x*0.5+0.9 if index!=1 else 1.15
	return Rect2(left,-size.y*0.5+1.35+(7.5 if index==2 else 0.0),7.2,6.0)


static func desk(size: Vector2) -> Vector3:
	return Vector3(3.6,0,size.y*0.5-3.45)


const SEAT := Vector3(0,0.61,1.05)
const DISPLAY := Vector3(0,1.30,-0.085)
const SCREEN_SIZE := Vector2(0.96,0.54)


static func _office(room: StaticBody3D, at: Vector3) -> void:
	var steel := Props.material("#263039",0.35)
	var oak := Props.material("#996846")
	var screen := Props.material("#102936")
	var accent := Props.material("#56e9c2")
	accent.emission_enabled = true
	accent.emission = accent.albedo_color
	_solid(room,Vector3(2.1,0.09,0.92),at+Vector3.UP*0.77,oak)
	for side in [-1,1]:
		_solid(room,Vector3(0.09,0.73,0.8),at+Vector3(side*0.91,0.365,0),steel)
	var chair := Props.pivot(room,at+SEAT)
	chair.name = "DeskChair"
	var fabric := Props.material("#275451")
	Props.cylinder(chair,0.055,0.40,Vector3(0,-0.35,0),steel)
	for i in 5:
		var spoke := Props.pivot(chair,Vector3(0,-0.51,0))
		spoke.rotation.y = TAU*i/5
		Props.box(spoke,Vector3(0.055,0.05,0.34),Vector3(0,0,0.17),steel)
		Props.box(spoke,Vector3(0.06,0.09,0.085),Vector3(0,-0.05,0.31),steel)
	Props.box(chair,Vector3(0.58,0.12,0.54),Vector3(0,-0.16,0),fabric)
	Props.box(chair,Vector3(0.53,0.68,0.105),Vector3(0,0.16,0.265),fabric)
	Props.box(chair,Vector3(0.43,0.19,0.10),Vector3(0,0.54,0.27),steel)
	for side in [-1,1]:
		Props.box(chair,Vector3(0.04,0.30,0.05),Vector3(side*0.30,-0.04,0.04),steel)
		Props.box(chair,Vector3(0.07,0.05,0.37),Vector3(side*0.30,0.11,0),steel)
	Props.solid_box(room,Vector3(0.61,0.52,0.56),at+Vector3(0,0.26,SEAT.z))
	Props.solid_box(room,Vector3(0.52,0.67,0.10),at+SEAT+Vector3(0,0.17,0.27))
	var pc := Props.pivot(room,at)
	pc.name = "LagerPC"
	Props.box(pc,Vector3(0.38,0.03,0.24),Vector3(0,0.83,-0.17),steel)
	Props.box(pc,Vector3(0.09,0.32,0.07),Vector3(0,0.99,-0.19),steel)
	Props.box(pc,Vector3(1.02,0.59,0.075),Vector3(0,1.3,-0.16),steel)
	Props.box(pc,Vector3(0.965,0.53,0.012),Vector3(0,1.3,-0.12),screen)
	for i in 5:
		var h := 0.045+0.026*i
		Props.box(pc,Vector3(0.118,h,0.01),Vector3(-0.34+i*0.17,1.09+h*0.5,-0.106),accent)
	var title := Label3D.new()
	title.text = "COUNTY  /  LAGER-PC"
	title.position = Vector3(0,1.42,-0.1)
	title.pixel_size = 0.0022
	title.modulate = Color("#99ffdc")
	pc.add_child(title)
	Props.box(pc,Vector3(0.24,0.5,0.48),Vector3(0.78,1.065,-0.11),steel)
	Props.box(pc,Vector3(0.16,0.014,0.01),Vector3(0.78,1.23,0.135),accent)
	Props.box(pc,Vector3(0.61,0.035,0.2),Vector3(0,0.832,0.21),steel)
	for i in 4:
		Props.box(pc,Vector3(0.56,0.008,0.023),Vector3(0,0.852,0.15+i*0.04),screen)
	Props.ellipsoid(pc,Vector3(0.05,0.038,0.08),Vector3(0.46,0.82,0.21),steel)


class Operator extends "res://crew_model.gd":
	var cycle := 0.0

	func _process(delta: float) -> void:
		var camera := get_viewport().get_camera_3d()
		if not camera or camera.global_position.distance_squared_to(global_position)>625:
			return
		cycle = fposmod(cycle+delta*0.33,1.0)
		animate(delta,Vector2.ZERO,true,-0.28,0.0,0.0,0,0.0,&"",0.0,-1.0,Vector3.ZERO,Vector2(cycle,-4))


static func furnish_owned(room: StaticBody3D, size: Vector2, equipment: Array, workers: Array) -> void:
	_office(room,desk(size))
	room.set_meta("production_only",true)
	for index in equipment.size():
		var area := bay(size,index)
		if equipment[index]=="grow":
			_grow(room,area,1)
		else:
			_lab(room,area,&"meth",index)
	update_staff(room,size,equipment,workers)


static func update_staff(room: StaticBody3D, size: Vector2, equipment: Array, workers: Array) -> void:
	var staff := room.get_node_or_null("Staff")
	if not staff:
		staff = Props.pivot(room,Vector3.ZERO)
		staff.name = "Staff"
	var colors := ["#417f78","#55769e","#a86641","#845d89","#94644f","#597769","#65728c","#9c8552","#884e5a"]
	var counts := {}
	for worker in workers.size():
		var slot: int = workers[worker]
		var model := staff.get_node_or_null(str(worker)) as Operator
		if slot<0:
			if model:
				staff.remove_child(model)
				model.queue_free()
			continue
		if not model:
			model = Operator.new()
			model.name = str(worker)
			model.npc_render = true
			model.cycle = worker*0.17
			staff.add_child(model)
			model.build(Color(colors[worker]))
		var seat: int = counts.get(slot,0)
		counts[slot] = seat+1
		var center := bay(size,slot).get_center()
		if equipment[slot]=="grow":
			var side := 1 if seat==1 else -1
			model.position = Vector3(center.x+side*0.94,0.84,center.y+(1-seat)*1.6)
			model.rotation.y = -side*PI*0.5
		else:
			model.position = Vector3(center.x-0.7+(seat-1)*0.82,0.84,center.y+1.04)
			model.rotation.y = 0.0


static func furnish_ground(room: StaticBody3D, size: Vector2, tier: int, height: float, stairs: float) -> void:
	var left := -size.x*0.5
	var right := size.x*0.5-stairs
	var aisle := (left+right)*0.5
	var opening := 2.45
	var grow_wall := size.y*GROW_WALL_FRACTION
	var liner := Props.material("#acb3a5")
	for span in [Vector2(left,aisle-opening*0.5),Vector2(aisle+opening*0.5,right)]:
		_solid(room,Vector3(span.y-span.x,height,0.19),Vector3((span.x+span.y)*0.5,height*0.5,grow_wall),liner)
	_solid(room,Vector3(opening,height-2.55,0.19),Vector3(aisle,(height+2.55)*0.5,grow_wall),liner)
	# Keep the landing, central entrance and access to both sides of the rear door clear.
	var grow_area := Rect2(left+0.65,-size.y*0.5+1.6,right-left-1.30,size.y*0.5+grow_wall-2.7)
	_grow(room,grow_area,tier)
	var storage := Rect2(left+1.1,grow_wall+0.72,right-left-2.2,size.y*0.5-grow_wall-1.6)
	_storage(room,storage)
	if tier==3:
		_entry_cover(room,grow_wall)


static func _entry_cover(room: StaticBody3D, wall: float) -> void:
	var concrete := Props.material("#757b73")
	var trim := Props.material("#3e4743")
	for side in [-1,1]:
		var at := Vector3(side*3.35,0.64,wall+4.0)
		_solid(room,Vector3(2.4,1.28,0.51),at,concrete)
		Props.box(room,Vector3(2.45,0.075,0.56),at+Vector3.UP*0.65,trim)


static func furnish_upper_room(room: StaticBody3D, bounds: Rect2, number: int) -> void:
	var tier: int = room.get_meta("stash_tier")
	var floor_number: int = room.get_meta("stash_floor")
	var item: StringName = &"coke" if tier==3 and floor_number==2 else (&"lsd" if number%2==0 else &"meth")
	_lab(room,bounds.grow(-0.55),item,number)


static func _grow(room: StaticBody3D, area: Rect2, tier: int) -> void:
	var tray := Props.material("#363e3b")
	var soil := Props.material("#55463a")
	var light := Props.material("#ebe3dd")
	light.emission_enabled = true
	light.emission = Color("#d3b6ff")
	var top := area.end.y
	var length := area.size.y-0.58
	var center_z := (area.position.y+top)*0.5
	var half_rows := clampi(floori((area.size.x*0.5-1.6)/1.9),2,7)
	var spacing := (area.size.x*0.5-1.4)/half_rows
	var canopy: Array[Transform3D] = []
	var stalks: Array[Transform3D] = []
	var aisle := area.get_center().x
	var rng := RandomNumberGenerator.new()
	rng.seed = 19231+tier
	for side in [-1,1]:
		for row in half_rows:
			var x: float = aisle+side*(1.15+spacing*(row+0.5))
			var width := minf(1.0,spacing-0.68)
			var at := Vector3(x,0,center_z)
			_solid(room,Vector3(width,0.43,length),at+Vector3.UP*0.22,tray)
			Props.box(room,Vector3(width-0.10,0.055,length-0.10),at+Vector3.UP*0.45,soil)
			Props.box(room,Vector3(width*0.82,0.10,length-0.12),at+Vector3.UP*2.50,light)
			for end in [-1,1]:
				Props.box(room,Vector3(0.035,1.36,0.035),at+Vector3(0,3.21,end*length*0.40),tray)
			for plant in maxi(3,floori(length/0.61)):
				var position := Vector3(x+rng.randf_range(-0.15,0.15),0.50,area.position.y+0.57+plant*0.60)
				var height := rng.randf_range(1.05,1.64)
				stalks.append(Transform3D(Basis.from_scale(Vector3(0.028,height,0.028)),position+Vector3.UP*height*0.5))
				for layer in 3:
					var radius := 0.36*(1.0-float(layer)*0.18)
					for index in 5:
						var angle := index*TAU/5.0+layer*0.45+rng.randf_range(-0.25,0.25)
						var direction := Vector3(cos(angle),0,sin(angle))
						var leaf := position+Vector3.UP*height*(0.49+layer*0.23)+direction*radius*0.55
						var basis := Basis(Vector3.UP,-angle)*Basis(Vector3.BACK,0.37)
						canopy.append(Transform3D(basis*Basis.from_scale(Vector3(radius,0.025,radius*0.26)),leaf))
	var leaf_mesh := PrismMesh.new()
	leaf_mesh.material = Props.material("#416d32",0.0,0.87)
	_batch(room,leaf_mesh,canopy)
	var stem_mesh := BoxMesh.new()
	stem_mesh.material = Props.material("#59693a")
	_batch(room,stem_mesh,stalks)
	_room_light(room,Vector3(aisle,2.38,center_z),Color("#e0c3ff"))
	for side in [-1,1]:
		for stack in tier:
			_loot(room,&"weed",Vector3(aisle+side*(0.68+0.29*stack),0.60,top+0.43),side*8+stack)
		_solid(room,Vector3(1.1,0.55,0.54),Vector3(aisle+side*1.03,0.29,top+0.45),tray)


static func _storage(room: StaticBody3D, area: Rect2) -> void:
	var steel := Props.material("#4a5656")
	var crate := Props.material("#8d7450")
	for side in [-1,1]:
		var x: float = area.get_center().x+side*area.size.x*0.35
		var rack := Vector3(x,1.06,area.get_center().y)
		Props.box(room,Vector3(2.4,2.04,0.13),rack+Vector3.BACK*0.37,steel)
		for y in [0.24,0.89,1.57]:
			Props.box(room,Vector3(2.4,0.08,0.78),Vector3(x,y,rack.z),steel)
			for offset in [-0.71,0.05,0.78]:
				Props.box(room,Vector3(0.52,0.41,0.62),Vector3(x+offset,y+0.24,rack.z),crate)
		Props.solid_box(room,Vector3(2.4,2.13,0.79),rack)
	_room_light(room,Vector3(area.get_center().x,3.5,area.get_center().y),Color("#efe8d1"))


static func _lab(room: StaticBody3D, area: Rect2, item: StringName, number: int) -> void:
	var steel := Props.material("#8f9b9d",0.48)
	var dark := Props.material("#303941",0.2)
	var glass := Props.material("#7badae",0.12,0.18)
	var ceramic := Props.material("#b7c5c6")
	var accent := Props.material("#d2ab5d")
	var screen := Props.material("#6bc1a9")
	screen.emission_enabled = true
	screen.emission = screen.albedo_color
	var z := area.get_center().y
	var left := area.position.x+0.75
	var length := minf(4.2,area.size.y-0.24)
	var counter := Vector3(left,0.55,z)
	_solid(room,Vector3(1.32,1.08,length),counter,dark)
	Props.box(room,Vector3(1.40,0.095,length+0.08),counter+Vector3.UP*0.55,steel)
	Props.box(room,Vector3(1.38,0.27,length),Vector3(left,2.48,z),steel)
	for i in 3:
		var at := Vector3(left,1.17,z+(i-1)*length*0.28)
		Props.box(room,Vector3(0.89,0.74,0.80),at+Vector3(-0.23,0.35,0),ceramic)
		Props.box(room,Vector3(0.035,0.38,0.55),at+Vector3(0.23,0.42,0),glass)
		Props.box(room,Vector3(0.043,0.06,0.23),at+Vector3(0.25,0.14,0),screen)
		Props.cylinder(room,0.11,0.22,at+Vector3(0.49,0.13,0.13),glass)
	var center := Vector3(area.get_center().x-0.7,0,z)
	_solid(room,Vector3(2.12,0.92,1.05),center+Vector3.UP*0.46,dark)
	Props.box(room,Vector3(2.20,0.07,1.12),center+Vector3.UP*0.94,steel)
	for x in [-0.82,0.0,0.82]:
		Props.box(room,Vector3(0.43,0.11,0.39),center+Vector3(x,1.01,0.23),ceramic)
		Props.cylinder(room,0.09,0.31,center+Vector3(x,1.12,-0.28),glass)
		_loot(room,item,center+Vector3(x,1.10,0.23),number*8+roundi((x+1.0)*3.0))
	var rear := Vector3(area.position.x+2.75,0.0,area.position.y+0.48)
	for i in 2:
		var at := rear+Vector3.RIGHT*i*0.91
		Props.cylinder(room,0.34,1.48,at+Vector3.UP*0.75,steel)
		Props.ellipsoid(room,Vector3(0.34,0.21,0.34),at+Vector3.UP*1.49,steel)
		Props.box(room,Vector3(0.24,0.09,0.022),at+Vector3(0,1.11,0.344),accent)
		Props.solid_box(room,Vector3(0.66,1.53,0.66),at+Vector3.UP*0.75)
	_room_light(room,Vector3(area.get_center().x,2.77,z),Color("#cfe5ed"))


static func _loot(room: StaticBody3D, item: StringName, at: Vector3, index: int) -> void:
	if room.has_meta("production_only"):
		return
	var fixture := Fixture.new()
	fixture.position = at
	room.add_child(fixture)
	fixture.build("loose",index,"stash",item)


static func _solid(room: StaticBody3D, size: Vector3, at: Vector3, material: Material) -> void:
	Props.box(room,size,at,material)
	Props.solid_box(room,size,at)


static func _room_light(room: StaticBody3D, at: Vector3, tint: Color) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = 0.93
	light.omni_range = 9.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	room.add_child(light)


static func _batch(room: StaticBody3D, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var instance := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
	instance.multimesh = batch
	room.add_child(instance)
