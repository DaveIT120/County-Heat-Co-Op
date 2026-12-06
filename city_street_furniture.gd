extends Node3D

const Props := preload("res://prop_mesh.gd")
var iron := Props.material("#35444a",0.35)
var timber := Props.material("#a16f4a")
var glass := Props.material("#ffdf9a")
var lenses: Array[StandardMaterial3D] = []
var phase := -1
var signals: Array[Vector2] = []


func build(roads) -> void:
	glass.emission_enabled = true
	glass.emission = Color("#ffd68c")
	for i in 6:
		lenses.append(StandardMaterial3D.new())
	for crossing in roads.crossings:
		for side in [-1,1]:
			var along: Vector2 = crossing.along * side
			_crosswalk(crossing.centre + along * float(crossing.offset),along,crossing.width,roads)
	for junction in roads.signal_junctions:
		var centre: Vector2 = junction.centre
		var east: Vector2 = junction.east
		var south: Vector2 = junction.south
		for i in 4:
			var axis := east if i%2 == 0 else south
			var approach := axis * (1 if i < 2 else -1)
			var corner := centre + approach*12.0 + approach.orthogonal()*11.0
			# Follow the curb even at oblique junctions.
			var best := INF
			var foot := Vector2.ZERO
			for x in range(-5,6):
				for z in range(-5,6):
					var trial := corner+Vector2(x,z)
					var distance := trial.distance_squared_to(corner)
					if distance < best and _on_sidewalk(trial,roads):
						best = distance
						foot = trial
			if best == INF:
				continue
			var pole := _post(foot,approach)
			Props.cylinder(pole,0.13,4.1,Vector3.UP*2.05,iron)
			Props.box(pole,Vector3(0.57,1.44,0.42),Vector3.UP*3.65,iron)
			for light in 3:
				Props.ellipsoid(pole,Vector3(0.18,0.18,0.09),Vector3(0,4.10-light*0.44,0.24),lenses[(i%2)*3+light])
			signals.append(foot)
	var serial := 0
	for frontage in roads.frontages:
		if not frontage.urban:
			continue
		serial += 1
		if serial%3 != 0:
			continue
		var side := 1 if serial%2 else -1
		var normal: Vector2 = frontage.normal*side
		var foot: Vector2 = frontage.point+normal*(frontage.radius+2.6)
		if not _on_sidewalk(foot,roads) or signals.any(func(p): return foot.distance_squared_to(p)<36.0):
			continue
		var post := _post(foot,-normal)
		Props.cylinder(post,0.19,0.46,Vector3.UP*0.23,iron)
		Props.taper(post,0.075,0.12,3.8,1,Vector3.UP*2.1,iron)
		Props.taper(post,0.31,0.18,0.62,1,Vector3.UP*4.29,glass)
		Props.taper(post,0.07,0.4,0.23,1,Vector3.UP*4.71,iron)
		var bench_axis := (-normal).orthogonal()
		if serial%12 == 0 and _on_sidewalk(foot+bench_axis*1.0,roads) and _on_sidewalk(foot+bench_axis*2.6,roads):
			var pos := Vector3(1.8,0,0)
			Props.box(post,Vector3(1.6,0.16,0.52),pos+Vector3.UP*0.5,timber)
			Props.box(post,Vector3(1.6,0.42,0.10),pos+Vector3(0,0.78,-0.24),timber)
			for s in [-1,1]:
				Props.box(post,Vector3(0.12,0.48,0.44),pos+Vector3(s*0.6,0.24,0),iron)
			Props.solid_box(post,Vector3(1.6,0.82,0.52),pos+Vector3.UP*0.41)
	for post in get_children():
		for piece in post.get_children():
			if piece is GeometryInstance3D:
				piece.visibility_range_end = 145
	_process(0)


func _post(foot: Vector2, facing: Vector2) -> StaticBody3D:
	var post := StaticBody3D.new()
	post.position = Vector3(foot.x,0,foot.y)
	post.rotation.y = atan2(facing.x,facing.y)
	add_child(post)
	Props.solid_box(post,Vector3(0.26,4.0,0.26),Vector3.UP*2)
	return post


func _on_sidewalk(p: Vector2, roads) -> bool:
	var c: Color = roads.atlas.get_pixelv(Vector2i(p.round())+Vector2i.ONE*roads.HALF)
	return c.b > 0.9 and c.r < 0.1 and c.g > 0.4


func _crosswalk(p: Vector2, along: Vector2, radius: int, roads) -> void:
	for x in range(-12,13):
		for z in range(-12,13):
			var offset := Vector2(x,z)
			var lateral := offset.dot(along.orthogonal())
			if absf(offset.dot(along)) > 1.8 or absf(lateral) > radius-1 or fposmod(lateral,2.4)>1.25:
				continue
			var pixel: Vector2i = Vector2i(p.round()+offset)+Vector2i.ONE*roads.HALF
			if roads.atlas.get_pixelv(pixel).r > 0.9:
				roads.atlas.set_pixelv(pixel,Color.MAGENTA)


func _process(_delta: float) -> void:
	var tick := int(Time.get_unix_time_from_system())%24
	var next := tick/12*3 + (0 if tick%12 < 9 else (1 if tick%12 < 11 else 2))
	if next == phase:
		return
	phase = next
	var colors := [Color("#ff4137"),Color("#ffbe36"),Color("#53df87")]
	for i in lenses.size():
		var active_axis := i/3 == phase/3
		var lit := i%3 == (2-phase%3 if active_axis else 0)
		lenses[i].albedo_color = colors[i%3] if lit else colors[i%3].darkened(0.82)
		lenses[i].emission_enabled = lit
		lenses[i].emission = colors[i%3]
