extends Node3D

const Props := preload("res://prop_mesh.gd")
var iron := Props.material("#35444a",0.35)
var timber := Props.material("#a16f4a")
var glass := Props.material("#ffdf9a")
var lenses: Array[StandardMaterial3D] = []
var phase := -1
var signals: Array[Vector2] = []
var walk_lenses: Array[StandardMaterial3D] = []
var clock: Node


func build(roads) -> void:
	glass.emission_enabled = true
	glass.emission = Color("#ffd68c")
	for i in 6:
		lenses.append(StandardMaterial3D.new())
		lenses[-1].set_meta("live",true)
	for i in 2:
		walk_lenses.append(StandardMaterial3D.new())
		walk_lenses[-1].set_meta("live",true)
	for crossing in roads.crossings:
		for side in [-1,1]:
			var along: Vector2 = crossing.along * side
			var middle: Vector2 = crossing.centre + along * float(crossing.offset)
			_crosswalk(middle,along,crossing.width,roads)
			for curb in [-1,1]:
				var facing: Vector2 = along.orthogonal() * curb
				var foot: Vector2 = middle + facing*(crossing.width+2.0) + along*2.1
				if not _on_sidewalk(foot,roads):
					continue
				var post := _post(foot,-facing)
				Props.cylinder(post,0.07,2.4,Vector3.UP*1.2,iron)
				Props.box(post,Vector3(0.39,0.61,0.22),Vector3.UP*2.45,iron)
				Props.box(post,Vector3(0.17,0.13,0.05),Vector3(0,2.58,0.135),walk_lenses[0])
				Props.box(post,Vector3(0.13,0.17,0.05),Vector3(0,2.31,0.135),walk_lenses[1])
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
		var street_light := OmniLight3D.new()
		street_light.position.y = 4.12
		street_light.light_color = Color("#ffdba8")
		street_light.light_energy = 1.55
		street_light.omni_range = 14.0
		street_light.distance_fade_enabled = true
		street_light.distance_fade_begin = 65
		street_light.distance_fade_length = 25
		street_light.visible = false
		street_light.add_to_group("county_night_light")
		post.add_child(street_light)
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
	# Tausende Einzelteile (Masten, Ampeln, Bänke) zu wenigen Meshes zusammenfassen – sieht gleich aus.
	preload("res://static_merge.gd").plain(self)
	preload("res://static_merge.gd").merge(self)


func _post(foot: Vector2, facing: Vector2) -> StaticBody3D:
	var post := StaticBody3D.new()
	post.position = Vector3(foot.x,0,foot.y)
	post.rotation.y = atan2(facing.x,facing.y)
	add_child(post)
	Props.solid_box(post,Vector3(0.26,4.0,0.26),Vector3.UP*2)
	return post


func _on_sidewalk(p: Vector2, roads) -> bool:
	if roads.keep_clear.any(func(area: Rect2): return area.has_point(p)):
		return false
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
	glass.emission_enabled = is_instance_valid(clock) and clock.night
	var tick: float = clock.signal_phase() if is_instance_valid(clock) else 0.0
	var next := 0 if tick < 9.0 else 1 if tick < 11.0 else 3 if tick < 20.0 else 4 if tick < 22.0 else 6 if tick < 28.0 else 7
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
	for i in walk_lenses.size():
		var lit := (phase == 6) == (i == 1)
		var tint := Color("#6cef92") if i == 1 else Color("#ff5046")
		walk_lenses[i].albedo_color = tint if lit else tint.darkened(0.86)
		walk_lenses[i].emission = tint
		walk_lenses[i].emission_enabled = lit
