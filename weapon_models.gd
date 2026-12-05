extends RefCounted

const Catalog := preload("res://weapon_catalog.gd")
const Props := preload("res://prop_mesh.gd")
const Pistol := preload("res://pistol_spec.gd")

const WOOD_STYLES := [&"lever", &"bolt", &"break", &"pump"]
const LONG_STYLES := [&"carbine", &"rifle", &"bolt", &"lever", &"pump", &"tube", &"break", &"belt", &"mounted"]


static func build(root: Node3D, id: StringName) -> Dictionary:
	var style: StringName = Catalog.weapon(id).style
	var dark := Props.material("#202629", 0.27)
	var steel := Props.material("#525d63", 0.64, 0.42)
	var warm := Props.material("#72503b", 0.04, 0.56)
	var stock_material := warm if style in WOOD_STYLES or id in [&"full_rifle", &"battle_rifle", &"marksman_rifle"] else dark
	var result: Dictionary
	var muzzle := -0.219
	var top := 0.073
	var length := 0.33
	if style == &"pistol":
		result = Pistol.build(root)
		if id == &"compact_pistol":
			root.scale = Vector3(0.94, 0.88, 0.86)
		elif id == &"heavy_pistol":
			root.scale = Vector3(1.08, 1.0, 1.14)
	elif style == &"revolver":
		var barrel := _tube(root, 0.024, 0.18, Vector3(0, 0.045, -0.15), steel)
		Props.box(root, Vector3(0.049, 0.071, 0.12), Vector3(0, 0.026, -0.025), steel)
		var grip := Props.box(root, Vector3(0.047, 0.105, 0.067), Vector3(0, -0.055, 0.015), warm)
		grip.rotation.x = 0.26
		var hinge := Props.pivot(root, Vector3(0, 0.037, -0.069))
		_tube(hinge, 0.039, 0.061, Vector3.ZERO, dark)
		for ring in range(6):
			var angle := TAU * ring / 6.0
			_tube(hinge, 0.007, 0.064, Vector3(cos(angle) * 0.025, sin(angle) * 0.025, 0), steel)
		Props.box(root, Vector3(0.025, 0.012, 0.054), Vector3(0, -0.029, -0.045), steel)
		result = {"slide": barrel, "magazine": hinge}
		muzzle = -0.245
	else:
		var is_long := style in LONG_STYLES
		length = 0.88 if is_long else 0.52
		if id == &"machine_pistol":
			length = 0.38
		elif id == &"bullpup_smg":
			length = 0.54
		elif id == &"bolt_rifle" or id == &"heavy_mg":
			length = 1.05
		var width := 0.105 if style in [&"belt", &"mounted"] else 0.079
		var rear := 0.16 if style != &"smg" else 0.095
		var receiver_center := -0.18 if style != &"bullpup" else -0.06
		var receiver := Props.box(root, Vector3(width, 0.094, length * 0.42), Vector3(0, 0.056, receiver_center), steel)
		Props.box(root, Vector3(width * 0.82, 0.018, length * 0.31), receiver.position + Vector3(0, 0.049, 0), dark)
		var stock := Props.box(root, Vector3(width * 0.84, 0.078, 0.19), Vector3(0, 0.031, rear), stock_material)
		stock.rotation.x = -0.08
		Props.box(root, Vector3(width * 0.92, 0.11, 0.023), Vector3(0, 0.028, rear + 0.096), dark)
		var handle := Props.box(root, Vector3(0.046, 0.113, 0.071), Vector3(0, -0.043, -0.008), stock_material)
		handle.rotation.x = 0.20
		var front := Props.pivot(root, Vector3(0, 0, -length * 0.25))
		Props.box(front, Vector3(width * 0.92, 0.066, length * 0.40), Vector3(0, 0.025, -length * 0.17), stock_material)
		muzzle = -length + 0.10
		var pipe_length := absf(muzzle) - length * 0.26
		for side in ([-1, 1] if style == &"break" else [0]):
			_tube(front, 0.017 if is_long else 0.014, pipe_length, Vector3(side * 0.018, 0.064, muzzle + pipe_length * 0.5 - front.position.z), steel)
		if style in [&"pump", &"tube", &"lever"]:
			_tube(front, 0.016, length * 0.48, Vector3(0, 0.015, -length * 0.25), dark)
		if style == &"pump":
			for index in range(5):
				Props.box(front, Vector3(0.080, 0.075, 0.012), Vector3(0, 0.023, -0.09 - index * 0.021), warm)
		var slide := Props.pivot(root, Vector3(width * 0.50, 0.065, receiver_center))
		Props.box(slide, Vector3(0.024, 0.022, 0.095), Vector3.ZERO, dark)
		if style == &"bolt":
			Props.box(slide, Vector3(0.054, 0.018, 0.018), Vector3(0.026, 0.004, 0.031), steel)
		var mag_at := Vector3(0, -0.038, -0.20)
		if style == &"bullpup":
			mag_at.z = 0.075
		var magazine := Props.pivot(root, mag_at)
		var stock_feed := Props.pivot(magazine, Vector3.ZERO)
		if style in Catalog.BOX_PROFILES:
			var belt := style in [&"belt", &"mounted"]
			var mag_size := Vector3(0.092, 0.110, 0.16) if belt else Vector3(0.054, 0.133, 0.086)
			var box := Props.box(stock_feed, mag_size, Vector3(0, -0.055, 0), dark)
			box.rotation.x = -0.23 if id == &"full_rifle" else -0.04
			if belt:
				for index in range(6):
					_tube(stock_feed, 0.006, 0.063, Vector3(-0.02 - 0.009 * index, 0.044, -0.015), Props.material("#ab8b50"))
			elif id == &"bullpup_smg":
				box.hide()
				Props.box(stock_feed, Vector3(0.077, 0.038, 0.32), Vector3(0, 0.15, -0.16), dark)
		if style == &"mounted":
			for side in [-1, 1]:
				var foot := Props.box(root, Vector3(0.037, 0.26, 0.048), Vector3(side * 0.11, -0.11, -0.42), dark)
				foot.rotation.z = side * 0.49
		result = {"slide": slide, "magazine": magazine, "stock_feed": stock_feed, "front": front}
		top = 0.108

	# Attachments fit a shared game socket. Internal feeds keep their stock animation.
	var feed_mount: Node3D = result.magazine
	if style not in Catalog.BOX_PROFILES:
		var mount_offset := Vector3(0, -0.046, -0.065 if style == &"revolver" else -0.19)
		feed_mount = Props.pivot(root, mount_offset)
		result.extended = Props.box(feed_mount, Vector3(0.054, 0.135, 0.073), Vector3(0, -0.051, 0), steel)
	elif not result.has("extended"):
		result.extended = Props.box(feed_mount, Vector3(0.052, 0.047, 0.062), Vector3(0, -0.128, 0), steel)
	result.feed_mount = feed_mount
	var drum := Props.pivot(feed_mount, Vector3(0, -0.078, 0.02))
	_tube(drum, 0.086, 0.071, Vector3.ZERO, dark)
	_tube(drum, 0.063, 0.076, Vector3.ZERO, steel)
	_tube(drum, 0.022, 0.081, Vector3.ZERO, dark)
	Props.box(drum, Vector3(0.051, 0.081, 0.063), Vector3(0, 0.072, -0.019), steel)
	result.drum = drum
	var quick := Props.pivot(feed_mount, Vector3.ZERO)
	Props.box(quick, Vector3(0.055, 0.115, 0.071), Vector3(0, -0.047, 0), dark)
	Props.box(quick, Vector3(0.064, 0.025, 0.082), Vector3(0, -0.108, 0), Props.material("#ab7951", 0.25))
	Props.box(quick, Vector3(0.035, 0.023, 0.044), Vector3(0, -0.127, 0.007), steel)
	result.quick_mag = quick
	if not result.has("sight"):
		var reflex := Props.pivot(root, Vector3(0, top, -0.12))
		Props.box(reflex, Vector3(0.045, 0.012, 0.041), Vector3.ZERO, dark)
		for side in [-1, 1]:
			Props.box(reflex, Vector3(0.006, 0.033, 0.037), Vector3(side * 0.020, 0.014, 0), dark)
		Props.box(reflex, Vector3(0.046, 0.006, 0.037), Vector3(0, 0.031, 0), steel)
		result.sight = reflex
	var barrel_root: Node3D = result.get("front", result.slide if style == &"pistol" else root)
	var muzzle_y := 0.042 if style == &"pistol" else 0.045 if style == &"revolver" else 0.064
	var barrel_at := Vector3(0, muzzle_y, muzzle) - (barrel_root.position if barrel_root != root else Vector3.ZERO)
	if not result.has("barrel"):
		result.barrel = Props.box(barrel_root, Vector3(0.046, 0.047, 0.068), barrel_at - Vector3.BACK * 0.021, dark)
	var scope := Props.pivot(root, Vector3(0, top + 0.048, -0.13))
	_tube(scope, 0.025, 0.232, Vector3.ZERO, dark)
	_tube(scope, 0.037, 0.071, Vector3(0, 0, -0.106), steel)
	_tube(scope, 0.029, 0.055, Vector3(0, 0, 0.101), dark)
	Props.box(scope, Vector3(0.044, 0.032, 0.116), Vector3(0, -0.026, 0), dark)
	result.scope = scope
	var compact := Props.pivot(root, Vector3(0, top + 0.032, -0.105))
	_tube(compact, 0.026, 0.120, Vector3.ZERO, dark)
	_tube(compact, 0.030, 0.027, Vector3(0, 0, -0.052), steel)
	Props.box(compact, Vector3(0.043, 0.023, 0.074), Vector3(0, -0.021, 0), dark)
	result.compact_scope = compact
	result.suppressor = _tube(barrel_root, 0.030, 0.20, barrel_at - Vector3.BACK * 0.092, dark)
	result.choke = _tube(barrel_root, 0.021, 0.047, barrel_at - Vector3.BACK * 0.016, steel)
	result.muzzle = Vector3(0, muzzle_y, muzzle - 0.027)
	show_parts(result, Catalog.factory_parts(id))
	return result


static func show_parts(model: Dictionary, parts: Dictionary) -> void:
	model.sight.visible = parts.get(&"sight") == &"dot"
	model.compact_scope.visible = parts.get(&"sight") == &"compact_scope"
	model.scope.visible = parts.get(&"sight") == &"scope"
	var magazine: StringName = parts.get(&"magazine", &"")
	model.extended.visible = magazine == &"extended"
	model.drum.visible = magazine == &"drum"
	model.quick_mag.visible = magazine == &"quick_mag"
	if model.has("stock_feed"):
		model.stock_feed.visible = magazine not in [&"drum", &"quick_mag"]
	model.barrel.visible = parts.get(&"barrel") == &"brake"
	model.suppressor.visible = parts.get(&"barrel") == &"suppressor"
	model.choke.visible = parts.get(&"barrel") == &"choke"


static func _tube(parent: Node3D, radius: float, length: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var part := Props.cylinder(parent, radius, length, at, surface)
	part.rotation.x = PI * 0.5
	return part
