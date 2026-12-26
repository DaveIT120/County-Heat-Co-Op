extends RefCounted

const Props := preload("res://prop_mesh.gd")
const GOLD := "#d4a84e"
const IVORY := "#fff1bd"
const ONYX := "#201b29"
const FLOOR_PALETTES := [
	["#3a2531", "#762940", "#c7965c"],
	["#183536", "#244f47", "#9dba92"],
	["#292443", "#4b326c", "#b698ca"],
	["#272c37", "#553139", "#aa8f64"],
]

var _groups := {}


func exterior(site: Node3D) -> void:
	var half: Vector2 = site.footprint / 2.0
	var roof: float = 4.8 + site.storeys * site.STOREY
	for y in [0.46, 4.62, 7.98, 11.33, roof]:
		_frame(half, float(y), 0.30 if y != roof else 0.65)
	for side in [-1.0, 1.0]:
		for x in [9.6, 14.8, half.x - 0.25]:
			var at := Vector3(side * x, roof / 2.0, half.y + 0.19)
			_box(at, Vector3(0.65, roof, 0.32), GOLD)
			_box(at + Vector3(0, 0, 0.18), Vector3(0.12, roof - 0.7, 0.055), IVORY, true)
		_box(Vector3(side * (half.x + 0.18), roof * 0.5, 0), Vector3(0.32, roof, 0.8), GOLD)
		_box(Vector3(side * 5.0, 1.51, half.y + 2.16), Vector3(0.45, 3.02, 0.45), GOLD)
		_box(Vector3(side * 5.0, 0.14, half.y + 2.16), Vector3(0.69, 0.28, 0.69), ONYX)
		_box(Vector3(side * 5.0, 1.55, half.y + 2.40), Vector3(0.055, 2.72, 0.025), IVORY, true)
	_box(Vector3(0, 3.33, half.y + 1.35), Vector3(12.5, 0.42, 3.18), GOLD)
	_box(Vector3(0, 3.57, half.y + 1.35), Vector3(11.9, 0.12, 3.0), ONYX)
	_box(Vector3(0, 3.24, half.y + 2.95), Vector3(12.16, 0.09, 0.06), IVORY, true)
	_box(Vector3(0, 4.05, half.y + 0.32), Vector3(18.5, 1.25, 0.38), ONYX)
	for y in [3.48, 4.62]:
		_box(Vector3(0, y, half.y + 0.55), Vector3(18.55, 0.085, 0.10), GOLD)
	for index in range(-18, 19):
		_box(Vector3(index * 0.31, 3.40, half.y + 2.99), Vector3(0.115, 0.09, 0.06), IVORY, true)
	for tier in 3:
		var width := 15.0 - tier * 3.6
		_box(Vector3(0, roof + 0.28 + tier * 0.54, half.y - 0.48),
			Vector3(width, 0.56, 1.45), GOLD if tier != 1 else ONYX)
		_box(Vector3(0, roof + 0.49 + tier * 0.54, half.y + 0.27),
			Vector3(width - 0.20, 0.08, 0.06), IVORY, true)
	for side in [-1.0, 1.0]:
		_diamond(Vector3(side * 6.9, 4.06, half.y + 0.57), 0.68, false)
		_diamond(Vector3(side * 5.5, roof - 1.8, half.y + 0.32), 1.50, false)
	_diamond(Vector3(0, roof - 1.8, half.y + 0.32), 2.0, false)
	_light(site, Vector3(0, 3.13, half.y + 1.65), 10.0, 1.1)
	_flush(site, "CasinoFacade", 275.0)


func _frame(half: Vector2, height: float, thickness: float) -> void:
	for side in [-1.0, 1.0]:
		if height > 1.0 or side < 0:
			_box(Vector3(0, height, side * (half.y + 0.17)), Vector3(half.x * 2 + 0.58, thickness, 0.35), GOLD)
		else:
			var width := half.x - 1.35
			for wing in [-1.0, 1.0]:
				_box(Vector3(wing * (half.x + 1.35) * 0.5, height, half.y + 0.17),
					Vector3(width, thickness, 0.35), GOLD)
		_box(Vector3(side * (half.x + 0.17), height, 0), Vector3(0.35, thickness, half.y * 2 + 0.52), GOLD)
	if height > 1.0:
		_box(Vector3(0, height - thickness * 0.28, half.y + 0.36),
			Vector3(half.x * 2 + 0.36, 0.055, 0.055), IVORY, true)


func interior(site: Node3D, floor_index: int, y: float, ceiling: float) -> void:
	var half: Vector2 = site.footprint / 2.0
	var palette: Array = FLOOR_PALETTES[floor_index]
	_stairwell(half, y, ceiling, site.stair_run(), site.STAIR_WIDTH, palette)
	_lighting(half,ceiling,floor_index)
	if floor_index == 0:
		# Only the ground floor has solid flooring beneath the flight.
		var under := Vector3(half.x - site.STAIR_WIDTH / 2.0, y + 0.005, 0)
		_box(under, Vector3(site.STAIR_WIDTH, 0.016, site.stair_run()), palette[0])
		_box(under + Vector3.UP * 0.014, Vector3(1.63, 0.016, site.stair_run()), "#802844")
		for side in [-1, 1]:
			_box(under + Vector3(side * 0.8, 0.024, 0), Vector3(0.033, 0.008, site.stair_run()), GOLD)
	for side in [-1, 1]:
		_box(Vector3(0, ceiling - 0.38, side * (half.y - 0.15)), Vector3(half.x * 2 - 0.4, 0.05, 0.03), GOLD)
	var width := half.x * 2.0 - 4.9
	var depth := half.y * 2.0 - 1.0
	var left := -0.75
	_box(Vector3(left, y + 0.005, 0), Vector3(width, 0.016, depth), palette[0])
	_box(Vector3(left, y + 0.019, 0), Vector3(width - 3.2, 0.016, depth - 4.0), palette[1])
	_rug_border(Vector3(left, y + 0.032, 0), Vector2(width - 3.55, depth - 4.35), palette[2])
	_rug_border(Vector3(left, y + 0.035, 0), Vector2(width - 4.05, depth - 4.85), palette[2])
	_box(Vector3(0, y + 0.034, 0), Vector3(2.7, 0.010, depth - 1.0), palette[0])
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 1.25, y + 0.044, 0), Vector3(0.065, 0.006, depth - 1.15), palette[2])
		for z in [-9.0, 0.0, 9.0]:
			if z==-9.0 and (floor_index==site.storeys or (floor_index==0 and side==1)):
				continue
			var x: float = side * (half.x - 5)
			_box(Vector3(x, y + 0.18, z), Vector3(0.73, 0.36, 0.73), GOLD)
			_box(Vector3(x, (y + ceiling) * 0.5, z), Vector3(0.573, ceiling - y - 0.55, 0.10), palette[2])
			_box(Vector3(x, ceiling - 0.22, z), Vector3(0.67, 0.18, 0.67), GOLD)
	for z in range(-12, 13, 3):
		_diamond(Vector3(0, y + 0.045, z), 0.38, true, palette[2])
	for x in [-12.0, -4.0, 4.0, 12.0]:
		for z in [-11.5, 0.8, 12.0]:
			_diamond(Vector3(x, y + 0.036, z), 0.46, true, palette[2])
	for x in [-9.0, 9.0]:
		_chandelier(Vector3(x, ceiling - 0.36, 0), 1.22 if floor_index == 2 else 0.93)
	if floor_index < site.storeys:
		_side_lounge(site, Vector3(-half.x + 1.8, y, 4.0), palette[1])
		_side_lounge(site, Vector3(-half.x + 1.8, y, -5.0), palette[1])
	match floor_index:
		0: _reception(site, Vector3(-9.0, y, 13.2), palette[1])
		1: _display_wall(Vector3(-half.x + 0.21, y, -11.8), palette)
		2:
			_reception(site, Vector3(8.5, y, 12.9), palette[1])
			_display_wall(Vector3(-half.x + 0.21, y, -11.8), palette)
		3:
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 7.5, y + 1.28, -2.79), Vector3(0.31, 2.56, 0.17), GOLD)
				_box(Vector3(side * 4.5, y + 1.72, -2.81), Vector3(1.8, 0.84, 0.105), ONYX)
				_diamond(Vector3(side * 4.5, y + 1.72, -2.73), 0.53, false)
	_flush(site, "CasinoFloorDecor%d" % floor_index, 72.0)


func _rug_border(at: Vector3, size: Vector2, tint: String) -> void:
	for side in [-1.0, 1.0]:
		_box(at + Vector3(side * size.x * 0.5, 0, 0), Vector3(0.075, 0.006, size.y), tint)
		_box(at + Vector3(0, 0, side * size.y * 0.5), Vector3(size.x, 0.006, 0.075), tint)


func _lighting(half: Vector2, ceiling: float, level: int) -> void:
	var accent: String = ["#fc685f","#33d4b8","#bb74ff","#ff9c43"][level]
	# Recessed ceiling channels stop short of the stair opening.
	for x in [-12.0,0.0,12.0]:
		var center := Vector3(x,ceiling-0.035,0)
		_box(center,Vector3(3.4,0.07,0.58),ONYX)
		_box(center-Vector3.UP*0.043,Vector3(3.22,0.024,0.39),"#ffcf85",true)
		for side in [-1,1]:
			for inset in [0.0,0.22]:
				var tint := accent if inset==0 else GOLD
				_box(center+Vector3(side*(4.4-inset),0.012,0),Vector3(0.055,0.05,26-2*inset),tint,inset==0)
				_box(center+Vector3(0,0.012,side*(13-inset)),Vector3(8.8-2*inset,0.05,0.055),tint,inset==0)
	for side in [-1,1]:
		var end := Vector3(0,ceiling-0.21,side*(half.y-0.12))
		_box(end,Vector3(half.x*2-0.42,0.15,0.10),ONYX)
		_box(end-Vector3.BACK*side*0.06,Vector3(half.x*2-0.48,0.045,0.025),accent,true)
		var wall := Vector3(side*(half.x-(0.28 if side>0 else 0.12)),ceiling-0.21,0)
		_box(wall,Vector3(0.10,0.15,half.y*2-0.34),ONYX)
		_box(wall-Vector3.RIGHT*side*0.06,Vector3(0.025,0.045,half.y*2-0.36),accent,true)


func _chandelier(at: Vector3, radius: float) -> void:
	_box(at + Vector3.UP * 0.2, Vector3(0.075, 0.39, 0.075), GOLD)
	for index in 12:
		var angle := TAU * index / 12.0
		var point := at + Vector3(sin(angle), 0, cos(angle)) * radius
		_box(point, Vector3(0.16, 0.15, 0.16), GOLD)
		_box(point - Vector3.UP * 0.15, Vector3(0.095, 0.25, 0.095), IVORY, true)
		var center := (point + at) * 0.5 + Vector3.UP * 0.04
		_box(center, Vector3(0.065, 0.045, radius), GOLD, false, Basis(Vector3.UP, angle))
	_box(at, Vector3(0.25, 0.25, 0.25), GOLD)


func _stairwell(half: Vector2, y: float, ceiling: float, run: float, width: float, palette: Array) -> void:
	var wall := half.x - 0.17
	var height := ceiling - y
	var mid := (y + ceiling) * 0.5
	var lane := half.x - width * 0.5
	var length := half.y - 0.5 - run * 0.5
	# Wrap the carpet around the opening without covering the flight below.
	_box(Vector3(half.x - (3.2 + width) / 2, y + 0.005, 0), Vector3(3.2 - width, 0.016, half.y * 2 - 1), palette[0])
	for side in [-1, 1]:
		var center := Vector3(lane, y + 0.005, side * (run + length) / 2)
		_box(center, Vector3(width, 0.016, length), palette[0])
		_box(center + Vector3.UP * 0.014, Vector3(1.63, 0.016, length), "#802844")
		for edge in [-1, 1]:
			_box(center + Vector3(edge * 0.8, 0.024, 0), Vector3(0.033, 0.008, length), GOLD)
		_diamond(center + Vector3.UP * 0.032, 0.48, true)
	_box(Vector3(wall, mid, 0), Vector3(0.05, height + 0.10, half.y * 2 - 0.3), ONYX)
	for z in range(-15, 16, 3):
		_box(Vector3(wall - 0.035, mid, z), Vector3(0.03, height - 0.35, 2.85), palette[0])
		for side in [-1, 1]:
			_box(Vector3(wall - 0.06, mid, z + side * 1.32), Vector3(0.024, height - 0.51, 0.036), GOLD)
			_box(Vector3(wall - 0.06, mid + side * (height - 0.51) / 2, z), Vector3(0.024, 0.036, 2.68), GOLD)
		for layer in 3:
			var size := 0.74 - layer * 0.21
			_box(Vector3(wall - 0.07 - layer * 0.015, mid, z), Vector3(0.02, size, size),
				[GOLD, ONYX, IVORY][layer], layer == 2, Basis(Vector3.RIGHT, PI / 4))


func _side_lounge(site: Node3D, at: Vector3, tint: String) -> void:
	site._box(at + Vector3(-0.15, 0.22, 0), Vector3(1.08, 0.36, 3.0), ONYX, true)
	_box(at + Vector3(0.02, 0.49, 0), Vector3(0.91, 0.20, 2.86), tint)
	_box(at + Vector3(-0.51, 0.70, 0), Vector3(0.25, 0.66, 3.05), tint)
	for side in [-1.0, 1.0]:
		_box(at + Vector3(0, 0.57, side * 1.37), Vector3(0.98, 0.25, 0.19), tint)
		_box(at + Vector3(0.02, 0.25, side * 1.48), Vector3(0.79, 0.07, 0.045), GOLD)
	site._box(at + Vector3(1.45, 0.24, 0), Vector3(0.75, 0.48, 1.45), ONYX, true)
	_box(at + Vector3(1.45, 0.49, 0), Vector3(0.81, 0.054, 1.49), GOLD)
	_box(at + Vector3(1.45, 0.53, 0), Vector3(0.70, 0.045, 1.36), "#d8c6ae")

	for side in [-1, 1]:
		for i in 2:
			var cash := at + Vector3(1.38 + i * 0.14, 0.5815, side * (0.20 + i * 0.25))
			var angle := Basis(Vector3.UP, side * (0.14 - i * 0.39))
			_box(cash, Vector3(0.18, 0.054, 0.09), "#7dba89", false, angle)
			_box(cash, Vector3(0.036, 0.058, 0.094), "#f7eadd", false, angle)

	var chair := at + Vector3(2.56, 0, 0)
	_box(chair + Vector3.UP * 0.22, Vector3(0.64, 0.38, 0.68), ONYX)
	_box(chair + Vector3.UP * 0.40, Vector3(0.74, 0.05, 0.80), GOLD)
	_box(chair + Vector3.UP * 0.49, Vector3(0.72, 0.16, 0.78), tint)
	_box(chair + Vector3(0.32, 0.78, 0), Vector3(0.15, 0.76, 0.82), tint)
	_box(chair + Vector3(0.32, 1.16, 0), Vector3(0.16, 0.028, 0.83), GOLD)
	for side in [-1, 1]:
		_box(chair + Vector3(0, 0.62, side * 0.37), Vector3(0.68, 0.32, 0.11), tint)
		_box(chair + Vector3(0, 0.78, side * 0.37), Vector3(0.69, 0.025, 0.12), GOLD)
	var chairs: Array = site.get_meta("lounge_chairs", [])
	chairs.append(chair + Vector3.UP * 0.71)
	site.set_meta("lounge_chairs", chairs)


func _reception(site: Node3D, at: Vector3, tint: String) -> void:
	site._box(at + Vector3.UP * 0.53, Vector3(5.1, 1.06, 0.97), ONYX, true)
	_box(at + Vector3.UP * 1.10, Vector3(5.36, 0.13, 1.12), GOLD)
	_box(at + Vector3(0, 0.58, 0.50), Vector3(4.85, 0.68, 0.06), tint)
	for x in [-1.55, 0.0, 1.55]:
		_diamond(at + Vector3(x, 0.58, 0.55), 0.36, false)
		_box(at + Vector3(x, 1.24, -0.10), Vector3(0.16, 0.24, 0.16), IVORY, true)


func _display_wall(at: Vector3, palette: Array) -> void:
	for z in [-1.8, 0.0, 1.8]:
		_box(at + Vector3(0, 1.69, z), Vector3(0.16, 1.18, 1.38), GOLD)
		_box(at + Vector3(0.10, 1.69, z), Vector3(0.07, 1.02, 1.22), palette[1])
		_box(at + Vector3(0.15, 1.69, z), Vector3(0.041, 0.56, 0.56), palette[2], false, Basis(Vector3.RIGHT, PI / 4.0))


func _diamond(at: Vector3, size: float, flat: bool, tint: String = GOLD) -> void:
	var axis := Vector3.UP if flat else Vector3.BACK
	var dimensions := Vector3(size, 0.009, size) if flat else Vector3(size, size, 0.071)
	_box(at, dimensions, tint, false, Basis(axis, PI / 4.0))
	if not flat:
		_box(at + Vector3.BACK * 0.047, dimensions * 0.46, IVORY, true, Basis(axis, PI / 4.0))


func _light(site: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#ffd086")
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	site.add_child(light)


func _box(at: Vector3, size: Vector3, tint: String, lit := false, basis := Basis.IDENTITY) -> void:
	var key := Vector2i(Color(tint).to_rgba32(), int(lit))
	if not _groups.has(key):
		_groups[key] = {"tint": tint, "lit": lit, "transforms": []}
	_groups[key].transforms.append(Transform3D(basis * Basis.from_scale(size), at))


func _flush(site: Node3D, name: String, distance: float) -> void:
	var root := Node3D.new()
	root.name = name
	site.add_child(root)
	var cube := BoxMesh.new()
	for group in _groups.values():
		var metal: float = 0.63 if group.tint == GOLD else 0.0
		var material := Props.material(group.tint, metal, 0.34 if metal > 0 else 0.78)
		if group.lit:
			material = material.duplicate()
			material.emission_enabled = true
			material.emission = Color(group.tint)
			material.emission_energy_multiplier = 1.7
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = group.transforms.size()
		for index in batch.instance_count:
			batch.set_instance_transform(index, group.transforms[index])
		var mesh := MultiMeshInstance3D.new()
		mesh.multimesh = batch
		mesh.material_override = material
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = 8.0
		root.add_child(mesh)
	_groups.clear()
